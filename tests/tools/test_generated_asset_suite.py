import importlib.util
import pathlib
import unittest

import yaml


ROOT = pathlib.Path(__file__).resolve().parents[2]


def load_pipeline():
    path = ROOT / "tools/assets/pipeline.py"
    spec = importlib.util.spec_from_file_location("asset_pipeline_release", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class GeneratedAssetSuiteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.pipeline = load_pipeline()
        cls.manifest = yaml.safe_load((ROOT / "assets/manifests/asset_manifest.yaml").read_text())
        cls.budget = yaml.safe_load((ROOT / "assets/manifests/asset_budget.yaml").read_text())

    def test_release_manifest_is_complete_and_valid(self):
        errors = self.pipeline.validate_manifest_data(
            self.manifest, release=True, check_files=True, budget=self.budget
        )
        self.assertEqual(errors, [])

    def test_full_suite_has_distinct_non_placeholder_outputs(self):
        release_assets = [asset for asset in self.manifest["assets"] if asset.get("release")]
        self.assertEqual(len(release_assets), 324)
        outputs = [asset["output"] for asset in release_assets]
        self.assertEqual(len(outputs), len(set(outputs)))
        self.assertFalse(any("placeholder" in output.lower() for output in outputs))
        hashes = [asset["provenance"]["source_sha256"] for asset in release_assets]
        self.assertGreater(len(set(hashes)), 300)

    def test_runtime_scenes_reference_approved_visual_and_audio_assets(self):
        result_scene = (ROOT / "scenes/ui/raid_result_screen.tscn").read_text()
        scrapyard_scene = (ROOT / "scenes/maps/scrapyard/scrapyard.tscn").read_text()
        scrapyard_controller = (ROOT / "src/gameplay/maps/scrapyard_controller.gd").read_text()
        player_scene = (ROOT / "scenes/characters/player/player.tscn").read_text()
        vfx_scene = (ROOT / "scenes/vfx/gameplay_vfx.tscn").read_text()
        animation_catalog = (ROOT / "src/gameplay/animation/animation_catalog.gd").read_text()
        self.assertIn("img_keyart_raid_result.png", result_scene)
        self.assertIn("bgm_raid_explore_loop.ogg", scrapyard_scene)
        self.assertIn("amb_scrapyard_wind.ogg", scrapyard_scene)
        self.assertIn("sfx_pickup_01.ogg", scrapyard_scene)
        self.assertIn("sfx_extract_start.ogg", scrapyard_scene)
        self.assertIn("sfx_extract_success.ogg", scrapyard_scene)
        self.assertIn("sfx_weapon_pistol_shot_01.ogg", player_scene)
        self.assertIn("sfx_weapon_pistol_reload.ogg", player_scene)
        self.assertIn("models/environment_module/env_cover_01.tscn", scrapyard_controller)
        self.assertEqual(vfx_scene.count("assets/generated/approved/vfx/"), 18)
        self.assertEqual(animation_catalog.count("assets/generated/approved/animations/"), 25)
        self.assertIn("models/character_model/char_player_graytail.tscn", player_scene)
        self.assertIn("bgm_raid_combat_layer.ogg", scrapyard_scene)


if __name__ == "__main__":
    unittest.main()
