import importlib.util
import pathlib
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[2]
PIPELINE_PATH = ROOT / "tools/assets/pipeline.py"


def load_pipeline():
    spec = importlib.util.spec_from_file_location("asset_pipeline", PIPELINE_PATH)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class AssetManifestTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.pipeline = load_pipeline()

    def valid_entry(self):
        return {
            "id": "portrait_player",
            "kind": "image",
            "family": "runtime_image",
            "budget_class": "portrait",
            "purpose": "runtime_player_portrait",
            "status": "approved",
            "release": True,
            "output": "assets/generated/approved/ui/portrait_player.png",
            "license": {"basis": "original_project_asset", "redistributable": True},
            "provenance": {
                "provider": "local",
                "prompt_sha256": "b" * 64,
                "source_sha256": "a" * 64,
                "reviewer": "implementation_review",
                "review_evidence": "build/reports/asset_review.json",
            },
            "metrics": {"width": 512, "height": 512, "file_size": 1024},
        }

    def errors(self, assets, release=False):
        return self.pipeline.validate_manifest_data(
            {"schema_version": 1, "assets": assets}, release=release, check_files=False
        )

    def test_schema_rejects_duplicate_unknown_status_and_empty_license(self):
        entry = self.valid_entry()
        duplicate_errors = self.errors([entry, dict(entry)])
        self.assertTrue(any("duplicate asset id" in error for error in duplicate_errors))
        unknown = self.valid_entry()
        unknown["status"] = "maybe"
        self.assertTrue(any("unknown status" in error for error in self.errors([unknown])))
        planned = self.valid_entry()
        planned["status"] = "planned"
        self.assertTrue(any("unknown status" in error for error in self.errors([planned])))
        unlicensed = self.valid_entry()
        unlicensed["license"] = {"basis": "", "redistributable": True}
        self.assertTrue(any("license" in error for error in self.errors([unlicensed])))

    def test_release_rejects_draft_reference_and_unknown_design_id(self):
        release_entry = self.valid_entry()
        release_entry["references"] = ["ref_map_scrapyard_overview"]
        draft_reference = {
            "id": "ref_map_scrapyard_overview",
            "kind": "image_reference",
            "family": "reference",
            "budget_class": "reference_2048",
            "status": "draft",
            "release": False,
            "output": "assets/generated/draft/ref.png",
            "license": {"basis": "generated_for_project", "redistributable": True},
            "provenance": {"provider": "codex_imagegen", "source_sha256": "b" * 64},
            "metrics": {"width": 1600, "height": 900, "file_size": 1024},
        }
        self.assertTrue(any("references non-approved" in error for error in self.errors([release_entry, draft_reference], release=True)))
        unknown = self.valid_entry()
        unknown["id"] = "not_in_detailed_design"
        self.assertTrue(any("not in design catalog" in error for error in self.errors([unknown])))

    def test_release_requires_approved_redistributable_catalog_matching_assets(self):
        entries = []
        for catalog_entry in self.pipeline.design_catalog():
            if not catalog_entry["release_required"]:
                continue
            entries.append({
                "id": catalog_entry["id"],
                "kind": "vfx",
                "family": "animation",
                "budget_class": "vfx_runtime",
                "purpose": "malicious release fixture",
                "status": "planned",
                "release": False,
                "output": "assets/generated/draft/not-approved.tres",
                "license": {"basis": "original_project_asset", "redistributable": False},
                "provenance": {
                    "provider": "local", "prompt_sha256": "d" * 64, "source_sha256": "c" * 64,
                    "reviewer": "implementation_review", "review_evidence": "build/reports/review.json",
                },
                "metrics": {"file_size": 1},
            })
        errors = self.errors(entries, release=True)
        self.assertTrue(any("kind does not match design catalog" in error for error in errors))
        self.assertTrue(any("family does not match design catalog" in error for error in errors))
        self.assertTrue(any("budget class does not match design catalog" in error for error in errors))
        self.assertTrue(any("required asset is not marked for release" in error for error in errors))
        self.assertTrue(any("required release asset is not approved" in error for error in errors))
        self.assertTrue(any("required release asset is not redistributable" in error for error in errors))

    def test_release_rejects_incomplete_provenance(self):
        entry = self.valid_entry()
        entry["provenance"] = {"provider": "", "prompt_sha256": "pending", "source_sha256": ""}
        errors = self.errors([entry], release=True)
        self.assertTrue(any("provider is empty" in error for error in errors))
        self.assertTrue(any("prompt hash is invalid" in error for error in errors))
        self.assertTrue(any("source hash is invalid" in error for error in errors))
        self.assertTrue(any("reviewer is empty" in error for error in errors))
        self.assertTrue(any("review evidence is empty" in error for error in errors))

    def test_release_rejects_review_required_license(self):
        entry = self.valid_entry()
        entry["license"]["basis"] = "review_required"
        self.assertTrue(any("license still requires review" in error for error in self.errors([entry], release=True)))

    def test_schema_rejects_non_mapping_entries_and_metrics(self):
        null_entry_errors = self.pipeline.validate_manifest_data(
            {"schema_version": 1, "assets": [None]}, check_files=False
        )
        self.assertTrue(any("must be a mapping" in error for error in null_entry_errors))
        entry = self.valid_entry()
        entry["metrics"] = None
        metric_errors = self.pipeline.validate_manifest_data(
            {"schema_version": 1, "assets": [entry]}, check_files=False, budget={"classes": {}}
        )
        self.assertTrue(any("metrics must be a mapping" in error for error in metric_errors))
        entry = self.valid_entry()
        entry["provenance"] = "bad"
        entry["references"] = [{}]
        nested_errors = self.pipeline.validate_manifest_data(
            {"schema_version": 1, "assets": [entry]}, check_files=True
        )
        self.assertTrue(any("provenance must be a mapping" in error for error in nested_errors))
        self.assertTrue(any("reference ids must be strings" in error for error in nested_errors))

    def test_release_output_must_be_inside_approved_directory(self):
        entry = self.valid_entry()
        entry["output"] = "assets/generated/draft/portrait_player.png"
        errors = self.errors([entry], release=True)
        self.assertTrue(any("output must be inside assets/generated/approved" in error for error in errors))
        entry["output"] = "/tmp/external-asset.png"
        errors = self.errors([entry], release=True)
        self.assertTrue(any("output must be inside assets/generated/approved" in error for error in errors))
        entry["output"] = "assets/generated/approved/../../../project.godot"
        errors = self.errors([entry], release=True)
        self.assertTrue(any("output must be inside assets/generated/approved" in error for error in errors))

    def test_release_non_mapping_license_returns_schema_error(self):
        entry = self.valid_entry()
        entry["license"] = "bad"
        errors = self.errors([entry], release=True)
        self.assertTrue(any("license must be a mapping" in error for error in errors))

    def test_plan_contains_every_detailed_design_asset(self):
        assets = self.pipeline.design_catalog()
        counts = self.pipeline.catalog_counts(assets)
        self.assertEqual(counts["runtime_image"], 71)
        self.assertEqual(counts["character_model"], 6)
        self.assertEqual(counts["environment_module"], 95)
        self.assertEqual(counts["animation"], 25)
        self.assertEqual(counts["vfx"], 18)
        self.assertEqual(counts["music"], 3)
        self.assertEqual(counts["ambience"], 8)
        self.assertEqual(counts["sfx"], 85)
        ids = {asset["id"] for asset in assets}
        self.assertIn("ref_map_scrapyard_overview", ids)
        for poi in ["clinic", "warehouse", "garage", "watertower", "checkpoint", "scrappit"]:
            self.assertIn(f"ref_poi_{poi}", ids)
        self.assertIn("ui_minimap_scrapyard", ids)
        self.assertNotIn("ref_map_scrapyard_visual_target", ids)
        self.assertEqual(counts["derived_runtime_image"], 1)
        self.assertEqual(counts["environment_texture"], 1)


if __name__ == "__main__":
    unittest.main()
