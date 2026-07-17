import json
import subprocess
import tempfile
import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[2]


class FirstSortieReportTests(unittest.TestCase):
    def test_ten_guided_runs_complete_and_record_required_metrics(self):
        with tempfile.TemporaryDirectory() as temp_dir:
            report_path = Path(temp_dir) / "first_sortie_10_runs.json"
            result = subprocess.run(
                [
                    "godot",
                    "--headless",
                    "--path",
                    str(PROJECT_ROOT),
                    "--script",
                    "res://tools/testing/run_first_sortie_simulation.gd",
                    "--",
                    str(report_path),
                ],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertTrue(report_path.exists(), result.stdout + result.stderr)
            report = json.loads(report_path.read_text(encoding="utf-8"))
            self.assertEqual(report["schema_version"], 3)
            self.assertEqual(report["run_count"], 10)
            self.assertEqual(len(report["runs"]), 10)
            self.assertEqual(report["completed_runs"], 10)
            self.assertGreaterEqual(report["extraction_rate"], 0.7)
            self.assertIn("instantiated scrapyard scene", report["method"])
            self.assertIn("Input actions", report["method"])
            self.assertIn("physics raycast", report["method"])
            self.assertIn("without teleporting", report["method"])
            self.assertGreater(report["average_ammo_consumed"], 0.0)
            self.assertGreater(report["average_distance_travelled"], 4.0)
            self.assertGreater(report["total_combat_hits"], 0)
            for run in report["runs"]:
                self.assertGreater(run["input_action_frames"], 0)
                self.assertGreater(run["distance_travelled"], 4.0)
                if run["death_reason"]:
                    self.assertGreater(run["player_damage_taken"], 0.0)
                else:
                    self.assertGreater(run["shots_fired"], 0)
                    self.assertGreater(run["combat_hits"], 0)
                self.assertTrue(run["enemies_active_during_combat"])
                self.assertFalse(run["used_direct_position_assignment"])
            for field in (
                "death_reasons",
                "average_backpack_value",
                "average_ammo_consumed",
                "stuck_points",
            ):
                self.assertIn(field, report)


if __name__ == "__main__":
    unittest.main()
