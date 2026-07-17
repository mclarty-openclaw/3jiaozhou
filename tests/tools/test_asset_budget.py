import importlib.util
import pathlib
import unittest

import yaml


ROOT = pathlib.Path(__file__).resolve().parents[2]


def load_pipeline():
    path = ROOT / "tools/assets/pipeline.py"
    spec = importlib.util.spec_from_file_location("asset_pipeline_budget", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class AssetBudgetTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.pipeline = load_pipeline()
        with (ROOT / "assets/manifests/asset_budget.yaml").open("r", encoding="utf-8") as handle:
            cls.budget = yaml.safe_load(handle)

    def test_rejects_oversized_image(self):
        entry = {"id": "portrait_player", "kind": "image", "family": "runtime_image", "budget_class": "portrait", "metrics": {"width": 4096, "height": 4096, "file_size": 1024}}
        self.assertTrue(any("dimensions" in error for error in self.pipeline.validate_budget_entry(entry, self.budget)))

    def test_rejects_missing_required_metrics(self):
        entry = {"id": "portrait_player", "kind": "image", "family": "runtime_image", "budget_class": "portrait", "metrics": {}}
        errors = self.pipeline.validate_budget_entry(entry, self.budget)
        self.assertTrue(any("missing required metric width" in error for error in errors))
        self.assertTrue(any("missing required metric height" in error for error in errors))
        self.assertTrue(any("missing required metric file_size" in error for error in errors))

    def test_rejects_model_triangles_materials_missing_lod_and_file_size(self):
        entry = {
            "id": "char_player_graytail",
            "kind": "model",
            "family": "character_model",
            "budget_class": "character_player",
            "metrics": {"triangles_lod0": 13000, "triangles_lod1": 7000, "triangles_lod2": 3000, "materials": 3, "lod_count": 1, "file_size": 99_000_000},
        }
        errors = self.pipeline.validate_budget_entry(entry, self.budget)
        self.assertTrue(any("triangles" in error for error in errors))
        self.assertTrue(any("materials" in error for error in errors))
        self.assertTrue(any("LOD" in error for error in errors))
        self.assertTrue(any("file size" in error for error in errors))

    def test_rejects_lod1_over_budget(self):
        entry = {
            "id": "enemy_rummager", "kind": "model", "family": "character_model",
            "budget_class": "character_biped_enemy",
            "metrics": {"triangles_lod0": 7000, "triangles_lod1": 999999, "triangles_lod2": 1000, "materials": 1, "lod_count": 3, "file_size": 1024},
        }
        self.assertTrue(any("LOD1 triangles" in error for error in self.pipeline.validate_budget_entry(entry, self.budget)))

    def test_uses_per_model_budget_classes(self):
        normal_enemy = {
            "id": "enemy_rummager", "kind": "model", "family": "character_model",
            "budget_class": "character_biped_enemy",
            "metrics": {"triangles_lod0": 9000, "triangles_lod1": 4000, "triangles_lod2": 1600, "materials": 1, "lod_count": 3, "file_size": 1024},
        }
        pickup = {
            "id": "model_pickup_material", "kind": "model", "family": "world_model",
            "budget_class": "pickup_proxy",
            "metrics": {"triangles_lod0": 400, "materials": 1, "lod_count": 1, "file_size": 1024},
        }
        self.assertTrue(any("LOD0 triangles" in error for error in self.pipeline.validate_budget_entry(normal_enemy, self.budget)))
        self.assertTrue(any("LOD0 triangles" in error for error in self.pipeline.validate_budget_entry(pickup, self.budget)))

    def test_rejects_audio_sample_rate_and_duration(self):
        entry = {"id": "sfx_ui_confirm", "kind": "audio", "family": "sfx", "budget_class": "sfx", "metrics": {"sample_rate": 96000, "duration": 14.0, "channels": 1, "file_size": 1024}}
        errors = self.pipeline.validate_budget_entry(entry, self.budget)
        self.assertTrue(any("sample rate" in error for error in errors))
        self.assertTrue(any("duration" in error for error in errors))


if __name__ == "__main__":
    unittest.main()
