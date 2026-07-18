import hashlib
import subprocess
import unittest
from pathlib import Path

import numpy as np
from PIL import Image, ImageStat


ROOT = Path(__file__).resolve().parents[2]
REMASTER = ROOT / "assets/generated/approved/remaster"
CLINIC_INTERIOR = ROOT / "assets/generated/approved/interiors/clinic"

LANDMARKS = (
    "landmark_warehouse",
    "landmark_watertower",
    "landmark_clinic",
    "landmark_garage",
    "landmark_checkpoint",
    "landmark_scrappit",
)
ACTORS = (
    "player_pistol",
    "player_smg",
    "player_shotgun",
    "player_rifle",
    "enemy_rummager",
    "enemy_gunner",
    "enemy_guard",
    "enemy_hound",
    "enemy_foreman",
)
DIRECTIONS = (
    "north",
    "northeast",
    "east",
    "southeast",
    "south",
    "southwest",
    "west",
    "northwest",
)
ACTION_FRAMES = (
    "walk_1",
    "walk_2",
    "action",
    "reload",
)
PROPS = (
    "prop_wreck_cluster",
    "prop_crate_stack",
    "prop_barrels_tires",
    "prop_chainlink_fence",
    "prop_generator",
    "prop_yard_lamp",
    "prop_pipe_valve",
    "prop_dry_scrub",
    "prop_road_barriers",
    "prop_scrap_heap",
    "prop_guard_shack",
    "prop_tool_cart",
)


class RemasterQualityTests(unittest.TestCase):
    def test_clinic_interior_uses_detailed_formal_art_and_runtime_capture(self):
        floor_path = CLINIC_INTERIOR / "clinic_interior_floor.png"
        self.assertTrue(floor_path.exists(), floor_path)
        with Image.open(floor_path) as image:
            self.assertGreaterEqual(image.width, 1400)
            self.assertGreaterEqual(image.height, 1000)
            rgb = np.asarray(image.convert("RGB"), dtype=np.uint8)
            self.assertGreater(float(np.mean(np.std(rgb, axis=(0, 1)))), 35.0)
            sampled = rgb[::4, ::4].reshape(-1, 3)
            self.assertGreater(len(np.unique(sampled, axis=0)), 20000)
        scene = (ROOT / "scenes/interiors/clinic/clinic_interior.tscn").read_text(encoding="utf-8")
        self.assertIn("clinic_interior_floor.png", scene)
        self.assertIn("InteriorContainers", scene)
        capture_path = ROOT / "assets/generated/approved/review/clinic_interior_runtime.png"
        self.assertTrue(capture_path.exists(), capture_path)
        if capture_path.exists():
            with Image.open(capture_path) as image:
                self.assertEqual(image.size, (1280, 800))
                rgb = np.asarray(image.convert("RGB"), dtype=np.uint8)
                self.assertGreater(float(np.mean(np.std(rgb, axis=(0, 1)))), 30.0)
                sampled = rgb[::4, ::4].reshape(-1, 3)
                self.assertGreater(len(np.unique(sampled, axis=0)), 8000)

    def test_ground_map_is_detailed_and_map_sized(self):
        path = REMASTER / "environment/ground_map.png"
        self.assertTrue(path.exists(), path)
        with Image.open(path) as image:
            self.assertGreaterEqual(image.width, 1536)
            self.assertGreaterEqual(image.height, 1024)
            rgb = image.convert("RGB")
            self.assertGreater(min(ImageStat.Stat(rgb).stddev), 18.0)
            colors = rgb.resize((384, 256)).getcolors(maxcolors=384 * 256)
            self.assertIsNotNone(colors)
            self.assertGreater(len(colors), 4000)

    def test_landmarks_are_distinct_detailed_alpha_cutouts(self):
        paths = [REMASTER / f"environment/{name}.png" for name in LANDMARKS]
        for path in paths:
            self._assert_detailed_cutout(path, 320, 260)
        hashes = {hashlib.sha256(path.read_bytes()).hexdigest() for path in paths}
        self.assertEqual(len(hashes), len(paths))

    def test_actor_art_is_distinct_detailed_alpha_cutouts(self):
        paths = [REMASTER / f"characters/{name}.png" for name in ACTORS]
        for path in paths:
            self._assert_detailed_cutout(path, 220, 300)
        hashes = {hashlib.sha256(path.read_bytes()).hexdigest() for path in paths}
        self.assertEqual(len(hashes), len(paths))

    def test_every_actor_has_eight_distinct_directional_cutouts(self):
        for actor in ACTORS:
            paths = [REMASTER / f"characters/directional/{actor}_{direction}.png" for direction in DIRECTIONS]
            for path in paths:
                self._assert_detailed_cutout(path, 150, 230)
            hashes = {hashlib.sha256(path.read_bytes()).hexdigest() for path in paths}
            self.assertEqual(len(hashes), len(paths), actor)

    def test_every_actor_has_true_directional_action_frames(self):
        for actor in ACTORS:
            actor_hashes = set()
            for direction in DIRECTIONS:
                paths = [
                    REMASTER / f"characters/actions/{actor}/{direction}_{frame}.png"
                    for frame in ACTION_FRAMES
                ]
                for path in paths:
                    self._assert_detailed_cutout(path, 150, 230)
                    actor_hashes.add(hashlib.sha256(path.read_bytes()).hexdigest())
                neutral = REMASTER / f"characters/directional/{actor}_{direction}.png"
                neutral_hash = hashlib.sha256(neutral.read_bytes()).hexdigest()
                self.assertNotIn(neutral_hash, {hashlib.sha256(path.read_bytes()).hexdigest() for path in paths})
                with Image.open(paths[0]) as walk_one, Image.open(paths[1]) as walk_two, Image.open(neutral) as idle:
                    walk_one_bbox = walk_one.getchannel("A").point(lambda value: 255 if value > 8 else 0).getbbox()
                    walk_two_bbox = walk_two.getchannel("A").point(lambda value: 255 if value > 8 else 0).getbbox()
                    idle_bbox = idle.getchannel("A").point(lambda value: 255 if value > 8 else 0).getbbox()
                    self.assertIsNotNone(walk_one_bbox, paths[0])
                    self.assertIsNotNone(walk_two_bbox, paths[1])
                    self.assertIsNotNone(idle_bbox, neutral)
                    walk_one_height = walk_one_bbox[3] - walk_one_bbox[1]
                    walk_two_height = walk_two_bbox[3] - walk_two_bbox[1]
                    idle_height = idle_bbox[3] - idle_bbox[1]
                    self.assertLessEqual(max(walk_one_height, walk_two_height, idle_height) - min(walk_one_height, walk_two_height, idle_height), 2, actor)
            self.assertGreaterEqual(len(actor_hashes), 24, actor)

    def test_prop_art_is_a_complete_distinct_cutout_set(self):
        paths = [REMASTER / f"environment/{name}.png" for name in PROPS]
        for path in paths:
            self._assert_detailed_cutout(path, 200, 200)
        hashes = {hashlib.sha256(path.read_bytes()).hexdigest() for path in paths}
        self.assertEqual(len(hashes), len(paths))

    def test_runtime_references_remaster_visuals(self):
        scrapyard = (ROOT / "scenes/maps/scrapyard/scrapyard.tscn").read_text(encoding="utf-8")
        player = (ROOT / "scenes/characters/player/player.tscn").read_text(encoding="utf-8")
        enemy = (ROOT / "scenes/characters/enemies/enemy_base.tscn").read_text(encoding="utf-8")
        controller = (ROOT / "src/gameplay/maps/scrapyard_controller.gd").read_text(encoding="utf-8")
        self.assertIn("remaster_environment.tscn", scrapyard)
        self.assertIn("RemasterEnvironment", scrapyard)
        self.assertIn("RemasterSprite", player)
        self.assertIn("actor_sprite_presenter.gd", player)
        self.assertIn("RemasterSprite", enemy)
        self.assertIn("actor_sprite_presenter.gd", enemy)
        self.assertIn("hide_legacy_visuals", controller)

    def test_enemy_movement_has_one_physics_step(self):
        enemy = (ROOT / "src/gameplay/ai/enemy_brain.gd").read_text(encoding="utf-8")
        physics_process = enemy.split("func _physics_process", 1)[1].split("\nfunc ", 1)[0]
        self.assertEqual(physics_process.count("move_and_slide()"), 1)
        self.assertEqual(physics_process.count("weapon.advance(delta)"), 1)

    def test_runtime_capture_is_a_detailed_remaster_frame(self):
        path = ROOT / "assets/generated/approved/review/scrapyard_remaster_runtime.png"
        self.assertTrue(path.exists(), path)
        with Image.open(path) as image:
            self.assertEqual(image.size, (1280, 800))
            rgb = np.asarray(image.convert("RGB"), dtype=np.uint8)
            self.assertGreater(float(np.mean(np.std(rgb, axis=(0, 1)))), 30.0)
            sampled = rgb[::4, ::4].reshape(-1, 3)
            self.assertGreater(len(np.unique(sampled, axis=0)), 12000)
        legacy = ROOT / "assets/generated/approved/review/scrapyard_runtime.png"
        if legacy.exists():
            self.assertNotEqual(hashlib.sha256(path.read_bytes()).digest(), hashlib.sha256(legacy.read_bytes()).digest())

        overview = ROOT / "assets/generated/approved/review/remaster_overview.png"
        self.assertTrue(overview.exists(), overview)
        with Image.open(overview) as image:
            self.assertEqual(image.size, (1280, 800))
            rgb = np.asarray(image.convert("RGB"), dtype=np.uint8)
            sampled = rgb[::4, ::4].reshape(-1, 3)
            self.assertGreater(len(np.unique(sampled, axis=0)), 7000)

        directional = ROOT / "assets/generated/approved/review/directional_combat_runtime.png"
        self.assertTrue(directional.exists(), directional)
        with Image.open(directional) as image:
            self.assertEqual(image.size, (1280, 800))
            rgb = np.asarray(image.convert("RGB"), dtype=np.uint8)
            sampled = rgb[::4, ::4].reshape(-1, 3)
            self.assertGreater(len(np.unique(sampled, axis=0)), 10000)

        actions = ROOT / "assets/generated/approved/review/actor_actions_runtime.png"
        self.assertTrue(actions.exists(), actions)
        with Image.open(actions) as image:
            self.assertEqual(image.size, (1280, 800))
            rgb = np.asarray(image.convert("RGB"), dtype=np.uint8)
            sampled = rgb[::4, ::4].reshape(-1, 3)
            self.assertGreater(len(np.unique(sampled, axis=0)), 10000)

    def test_music_has_stereo_arrangement_and_section_variation(self):
        for name in ("bgm_base_loop", "bgm_raid_explore_loop", "bgm_raid_combat_layer"):
            path = ROOT / f"assets/generated/approved/audio/music/{name}.ogg"
            samples = self._decode_audio(path)
            self.assertGreater(float(np.mean(np.abs(samples[:, 0] - samples[:, 1]))), 0.003, name)
            mono = samples.mean(axis=1)
            windows = np.array_split(mono, 8)
            rms = np.array([np.sqrt(np.mean(window * window)) for window in windows])
            self.assertGreater(float(np.std(rms) / max(np.mean(rms), 1e-6)), 0.045, name)
            spectrum = np.abs(np.fft.rfft(mono[: min(len(mono), 262144)]))
            frequencies = np.fft.rfftfreq(min(len(mono), 262144), 1.0 / 22050.0)
            occupied = 0
            for low, high in ((35, 100), (100, 300), (300, 1000), (1000, 4000), (4000, 9000)):
                band = spectrum[(frequencies >= low) & (frequencies < high)]
                occupied += int(float(np.sum(band)) > float(np.sum(spectrum)) * 0.012)
            self.assertGreaterEqual(occupied, 4, name)

    def _assert_detailed_cutout(self, path: Path, minimum_width: int, minimum_height: int):
        self.assertTrue(path.exists(), path)
        with Image.open(path) as image:
            self.assertEqual(image.mode, "RGBA", path)
            self.assertGreaterEqual(image.width, minimum_width, path)
            self.assertGreaterEqual(image.height, minimum_height, path)
            alpha = np.asarray(image.getchannel("A"), dtype=np.uint8)
            self.assertLess(int(alpha[0, 0]), 16, path)
            self.assertGreater(float(np.mean(alpha > 220)), 0.06, path)
            self.assertGreater(float(np.mean(alpha < 16)), 0.12, path)
            rgb = np.asarray(image.convert("RGB"), dtype=np.uint8)
            opaque_pixels = rgb[alpha > 220]
            self.assertGreater(float(np.mean(np.std(opaque_pixels, axis=0))), 22.0, path)

    def _decode_audio(self, path: Path) -> np.ndarray:
        result = subprocess.run(
            [
                "ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error",
                "-i", str(path), "-t", "30", "-ac", "2", "-ar", "22050",
                "-f", "f32le", "pipe:1",
            ],
            check=True,
            capture_output=True,
        )
        return np.frombuffer(result.stdout, dtype=np.float32).reshape(-1, 2)


if __name__ == "__main__":
    unittest.main()
