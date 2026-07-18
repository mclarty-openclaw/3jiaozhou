#!/usr/bin/env python3
"""Crop imagegen remaster atlases and convert their green key to clean alpha."""

from __future__ import annotations

import json
import hashlib
import shutil
from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
REMASTER = ROOT / "assets/generated/approved/remaster"
SOURCE = REMASTER / "source"
ENVIRONMENT = REMASTER / "environment"
CHARACTERS = REMASTER / "characters"
DIRECTIONAL_CHARACTERS = CHARACTERS / "directional"

LANDMARKS = (
    "landmark_warehouse",
    "landmark_watertower",
    "landmark_clinic",
    "landmark_garage",
    "landmark_checkpoint",
    "landmark_scrappit",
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
PLAYERS = ("player_pistol", "player_smg", "player_shotgun", "player_rifle")
ENEMIES = ("enemy_rummager", "enemy_gunner", "enemy_guard", "enemy_hound", "enemy_foreman")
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
DIRECTIONAL_ACTORS = PLAYERS + ENEMIES

IMAGEGEN = {
    "remaster_ground_map.png": "exec-9732f3c0-1e5d-455b-a35d-4d24c6339638",
    "remaster_landmark_atlas.png": "exec-e60a9302-f8a6-4a8c-b29f-e91f5d250c79",
    "remaster_prop_atlas.png": "exec-f4ac87da-98f2-455a-bfb7-3e8a975c6a6a",
    "remaster_player_atlas.png": "exec-632eec7f-76e5-4cbf-8fd8-a28a6872bae4",
    "remaster_enemy_atlas.png": "exec-40d5ec44-b642-4373-8b06-683c195ddd4c",
    "directional/player_pistol_atlas.png": "exec-21005960-23fd-433b-a252-b9ce79b27d81",
    "directional/player_smg_atlas.png": "exec-61bbd56e-9925-41b8-93aa-5bbe3d821e43",
    "directional/player_shotgun_atlas.png": "exec-1ec17e15-5964-4c87-b6c2-7e01abe4dc8d",
    "directional/player_rifle_atlas.png": "exec-8bc8c43d-06d4-4a11-a874-87d6b3cb37e2",
    "directional/enemy_rummager_atlas.png": "exec-f72594d5-83a8-401e-b54f-5730fdbdaa39",
    "directional/enemy_gunner_atlas.png": "exec-71fbf0c4-3fa6-4bf1-a509-a4d8ce384f72",
    "directional/enemy_guard_atlas.png": "exec-7d682a8e-e55f-4c60-8eb9-0b4e83fbb904",
    "directional/enemy_hound_atlas.png": "exec-d7cea6f1-f203-476c-8515-64b53070fc3a",
    "directional/enemy_foreman_atlas.png": "exec-484e48d5-cca2-4876-97e3-e5bea0092864",
}
PROMPT_SUMMARIES = {
    "remaster_ground_map.png": "ground-only orthographic scrapyard map with loop roads, tire tracks, oil, gravel and scattered scrap",
    "remaster_landmark_atlas.png": "six isolated isometric scrapyard landmarks on a flat chroma background",
    "remaster_prop_atlas.png": "twelve isolated isometric wreck, crate, fence, machinery and dry-plant props",
    "remaster_player_atlas.png": "four detailed full-body Graytail weapon poses on a flat chroma background",
    "remaster_enemy_atlas.png": "five distinct full-body animal scavenger enemy prototypes on a flat chroma background",
    "directional/player_pistol_atlas.png": "Graytail pistol true eight-direction 4x2 character atlas",
    "directional/player_smg_atlas.png": "Graytail SMG true eight-direction 4x2 character atlas",
    "directional/player_shotgun_atlas.png": "Graytail shotgun true eight-direction 4x2 character atlas",
    "directional/player_rifle_atlas.png": "Graytail rifle true eight-direction 4x2 character atlas",
    "directional/enemy_rummager_atlas.png": "rummager true eight-direction 4x2 character atlas",
    "directional/enemy_gunner_atlas.png": "gunner true eight-direction 4x2 character atlas",
    "directional/enemy_guard_atlas.png": "guard true eight-direction 4x2 character atlas",
    "directional/enemy_hound_atlas.png": "quadruped hound true eight-direction 4x2 character atlas",
    "directional/enemy_foreman_atlas.png": "foreman true eight-direction 4x2 character atlas",
}


def cell_boxes(width: int, height: int, columns: int, rows: int):
    for row in range(rows):
        for column in range(columns):
            left = round(column * width / columns) + 2
            top = round(row * height / rows) + 2
            right = round((column + 1) * width / columns) - 2
            bottom = round((row + 1) * height / rows) - 2
            yield left, top, right, bottom


def chroma_to_alpha(image: Image.Image) -> Image.Image:
    rgb = np.asarray(image.convert("RGB"), dtype=np.float32)
    key = np.array([0.0, 255.0, 0.0], dtype=np.float32)
    distance = np.linalg.norm(rgb - key, axis=2)
    alpha = np.clip((distance - 24.0) / 74.0, 0.0, 1.0)
    green_dominance = rgb[:, :, 1] - np.maximum(rgb[:, :, 0], rgb[:, :, 2])
    alpha *= np.clip((115.0 - green_dominance) / 75.0, 0.0, 1.0)
    rgba = np.dstack((rgb, alpha * 255.0)).astype(np.uint8)
    fringe = (alpha > 0.0) & (alpha < 0.96)
    rgba[:, :, 1][fringe] = np.minimum(
        rgba[:, :, 1][fringe],
        np.maximum(rgba[:, :, 0][fringe], rgba[:, :, 2][fringe]),
    )
    return Image.fromarray(rgba, "RGBA")


def trim_and_pad(image: Image.Image, padding: int = 12) -> Image.Image:
    alpha = image.getchannel("A")
    bbox = alpha.point(lambda value: 255 if value > 8 else 0).getbbox()
    if bbox is None:
        raise RuntimeError("chroma processing produced an empty cell")
    cropped = image.crop(bbox)
    output = Image.new("RGBA", (cropped.width + padding * 2, cropped.height + padding * 2))
    output.alpha_composite(cropped, (padding, padding))
    return output


def process_atlas(source_name: str, columns: int, rows: int, names: tuple[str, ...], output_dir: Path):
    source = Image.open(SOURCE / source_name).convert("RGB")
    boxes = list(cell_boxes(source.width, source.height, columns, rows))
    if len(boxes) != len(names):
        raise RuntimeError(f"atlas mapping mismatch for {source_name}")
    output_dir.mkdir(parents=True, exist_ok=True)
    for name, box in zip(names, boxes):
        output = trim_and_pad(chroma_to_alpha(source.crop(box)))
        output.save(output_dir / f"{name}.png", optimize=True)


def main():
    ENVIRONMENT.mkdir(parents=True, exist_ok=True)
    CHARACTERS.mkdir(parents=True, exist_ok=True)
    shutil.copy2(SOURCE / "remaster_ground_map.png", ENVIRONMENT / "ground_map.png")
    process_atlas("remaster_landmark_atlas.png", 3, 2, LANDMARKS, ENVIRONMENT)
    process_atlas("remaster_prop_atlas.png", 4, 3, PROPS, ENVIRONMENT)
    process_atlas("remaster_player_atlas.png", 4, 1, PLAYERS, CHARACTERS)
    process_atlas("remaster_enemy_atlas.png", 5, 1, ENEMIES, CHARACTERS)
    for actor in DIRECTIONAL_ACTORS:
        names = tuple(f"{actor}_{direction}" for direction in DIRECTIONS)
        process_atlas(f"directional/{actor}_atlas.png", 4, 2, names, DIRECTIONAL_CHARACTERS)
    runtime_outputs = []
    for path in sorted((*ENVIRONMENT.rglob("*.png"), *CHARACTERS.rglob("*.png"))):
        with Image.open(path) as image:
            width, height = image.size
        runtime_outputs.append(
            {
                "path": path.relative_to(ROOT).as_posix(),
                "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
                "width": width,
                "height": height,
            }
        )
    (REMASTER / "provenance.json").write_text(
        json.dumps(
            {
                "schema_version": 1,
                "provider": "codex_imagegen",
                "jobs": IMAGEGEN,
                "prompt_summaries": PROMPT_SUMMARIES,
                "derivation": "grid crop, green-key soft matte, despill, trim and transparent padding",
                "runtime_outputs": runtime_outputs,
            },
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    total = len(LANDMARKS) + len(PROPS) + len(PLAYERS) + len(ENEMIES) + len(DIRECTIONAL_ACTORS) * len(DIRECTIONS)
    print(f"processed {total} remaster cutouts")


if __name__ == "__main__":
    main()
