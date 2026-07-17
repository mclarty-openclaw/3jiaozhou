import pathlib
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[2]


class BlenderPostprocessTests(unittest.TestCase):
    def test_reports_per_lod_metrics_and_blocks_missing_meshes(self):
        source = (ROOT / "tools/assets/blender/postprocess.py").read_text(encoding="utf-8")
        for metric in ["triangles_lod0", "triangles_lod1", "triangles_lod2"]:
            self.assertIn(metric, source)
        self.assertIn("no mesh objects", source)
        self.assertIn("missing required LOD", source)
        self.assertIn("untagged mesh objects", source)
        self.assertIn("transform_apply", source)
        self.assertIn("ORIGIN_CURSOR", source)
        self.assertIn("materials.pop", source)
        self.assertIn("Asset-col", source)
        self.assertNotIn("UCX_", source)
        self.assertIn("export_scene.gltf", source)
        self.assertIn("output_path.stat().st_size", source)


if __name__ == "__main__":
    unittest.main()
