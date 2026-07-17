import json
import os
import pathlib
import sys
import tempfile
import unittest
from unittest import mock
from types import SimpleNamespace


ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/assets"))

from providers.codex_imagegen import CodexImagegenProvider
from providers.eleven_music import ElevenMusicProvider
from providers.eleven_sfx import ElevenSfxProvider
from providers.meshy import MeshyProvider

import importlib.util


def load_pipeline():
    spec = importlib.util.spec_from_file_location("asset_pipeline_providers", ROOT / "tools/assets/pipeline.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class AssetProviderTests(unittest.TestCase):
    def test_dry_run_and_missing_key_are_recorded_without_submission(self):
        with tempfile.TemporaryDirectory() as temporary:
            provider = MeshyProvider(job_directory=temporary)
            with mock.patch.dict(os.environ, {}, clear=True):
                planned = provider.submit("model_pickup_material", dry_run=True)
                blocked = provider.submit("model_pickup_material", prompt="low-poly scrap bundle")
            self.assertEqual(planned["status"], "planned")
            self.assertEqual(blocked["status"], "blocked")
            records = [json.loads(line) for line in (pathlib.Path(temporary) / "meshy.jsonl").read_text().splitlines()]
            self.assertEqual([record["status"] for record in records], ["planned", "blocked"])

    def test_meshy_submits_with_valid_key_and_records_job_id(self):
        calls = []

        def transport(request):
            calls.append(request)
            if len(calls) == 1:
                return {"status_code": 202, "json": {"result": "mesh-task-1"}, "headers": {}, "body": b""}
            if len(calls) == 2:
                return {
                    "status_code": 200,
                    "json": {"status": "SUCCEEDED", "model_urls": {"glb": "https://assets.meshy.test/model.glb"}},
                    "headers": {}, "body": b"",
                }
            return {"status_code": 200, "json": None, "headers": {}, "body": b"glTFmesh"}

        with tempfile.TemporaryDirectory() as temporary, mock.patch.dict(os.environ, {"MESHY_API_KEY": "secret"}):
            provider = MeshyProvider(transport=transport, job_directory=temporary, poll_delay=0)
            output = pathlib.Path(temporary) / "material.glb"
            result = provider.submit("model_pickup_material", prompt="low-poly scrap bundle", output_path=output)
            self.assertEqual(result["status"], "generated")
            self.assertEqual(result["provider_job_id"], "mesh-task-1")
            self.assertEqual(result["attempts"], 1)
            self.assertEqual(calls[0]["url"], "https://api.meshy.ai/openapi/v2/text-to-3d")
            self.assertEqual(calls[0]["payload"]["model_type"], "lowpoly")
            self.assertEqual(calls[1]["method"], "GET")
            self.assertEqual(calls[2]["url"], "https://assets.meshy.test/model.glb")
            self.assertEqual(output.read_bytes(), b"glTFmesh")
            self.assertNotIn("secret", json.dumps(result))

    def test_eleven_adapters_write_binary_output_and_retry_at_most_twice(self):
        attempts = {"count": 0}

        def flaky_transport(request):
            attempts["count"] += 1
            if attempts["count"] == 1:
                raise RuntimeError("temporary outage")
            return {"status_code": 200, "json": None, "headers": {"song-id": "song-1"}, "body": b"OggSasset"}

        with tempfile.TemporaryDirectory() as temporary, mock.patch.dict(os.environ, {"ELEVENLABS_API_KEY": "secret"}):
            output = pathlib.Path(temporary) / "music.ogg"
            provider = ElevenMusicProvider(transport=flaky_transport, job_directory=temporary, retry_delay=0)
            result = provider.submit("bgm_base_loop", prompt="instrumental loop", output_path=output)
            self.assertEqual(result["status"], "generated")
            self.assertEqual(result["attempts"], 2)
            self.assertEqual(output.read_bytes(), b"OggSasset")
            self.assertEqual(result["provider_job_id"], "song-1")

        def sfx_transport(request):
            self.assertEqual(request["url"], "https://api.elevenlabs.io/v1/sound-generation")
            return {"status_code": 200, "json": None, "headers": {}, "body": b"OggSsfx"}

        with tempfile.TemporaryDirectory() as temporary, mock.patch.dict(os.environ, {"ELEVENLABS_API_KEY": "secret"}):
            output = pathlib.Path(temporary) / "sfx.ogg"
            result = ElevenSfxProvider(transport=sfx_transport, job_directory=temporary).submit(
                "sfx_ui_confirm", prompt="dry mechanical click", output_path=output
            )
            self.assertEqual(result["status"], "generated")
            self.assertTrue(result["output_sha256"])

    def test_invalid_responses_receive_initial_attempt_plus_two_retries(self):
        attempts = {"count": 0}

        def invalid_transport(request):
            attempts["count"] += 1
            return {"status_code": 200, "json": {}, "headers": {}, "body": b""}

        with tempfile.TemporaryDirectory() as temporary, mock.patch.dict(os.environ, {"MESHY_API_KEY": "secret"}):
            output = pathlib.Path(temporary) / "invalid.glb"
            result = MeshyProvider(
                transport=invalid_transport, job_directory=temporary, retry_delay=0
            ).submit("model_pickup_material", prompt="low-poly scrap bundle", output_path=output)
            self.assertEqual(result["status"], "failed")
            self.assertEqual(result["attempts"], 3)
            self.assertEqual(result["max_retries"], 2)
            self.assertEqual(attempts["count"], 3)

    def test_cli_has_generate_command_and_runnable_trial_specs(self):
        pipeline = load_pipeline()
        args = pipeline.build_parser().parse_args([
            "generate", "--provider", "meshy", "--ids", "model_pickup_material",
            "--prompt", "low-poly scrap bundle",
        ])
        self.assertEqual(args.provider, "meshy")
        specs = pipeline.trial_specs()
        self.assertTrue(all(str(spec["prompt"]).strip() for spec in specs))
        for spec in specs:
            if spec["provider"] in {"meshy", "eleven_sfx", "eleven_music"}:
                self.assertTrue(spec["output_path"])
        catalog = {entry["id"]: entry for entry in pipeline.design_catalog()}
        self.assertTrue(pipeline.provider_accepts("meshy", catalog["env_cover_01"]))
        self.assertFalse(pipeline.provider_accepts("meshy", catalog["env_ground_01"]))
        self.assertFalse(pipeline.provider_accepts("meshy", catalog["env_building_01"]))
        self.assertFalse(pipeline.provider_accepts("meshy", catalog["char_player_graytail"]))

    def test_generate_rejects_provider_asset_type_mismatch_before_submission(self):
        pipeline = load_pipeline()
        args = SimpleNamespace(
            provider="eleven_music",
            ids=["char_player_graytail"],
            prompt="wrong paid submission",
            output=None,
            extension=".bin",
            dry_run=False,
        )
        self.assertEqual(pipeline.command_generate(args), 2)

    def test_codex_imagegen_never_claims_python_remote_success(self):
        with tempfile.TemporaryDirectory() as temporary:
            result = CodexImagegenProvider(job_directory=temporary).submit("portrait_player", prompt="portrait")
            self.assertEqual(result["status"], "blocked")
            self.assertIn("built-in imagegen", result["reason"])


if __name__ == "__main__":
    unittest.main()
