#!/usr/bin/env python3
"""Crop imagegen remaster atlases and convert their green key to clean alpha."""

from __future__ import annotations

import json
import hashlib
import shutil
from pathlib import Path

import cv2
import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
REMASTER = ROOT / "assets/generated/approved/remaster"
SOURCE = REMASTER / "source"
ENVIRONMENT = REMASTER / "environment"
CHARACTERS = REMASTER / "characters"
DIRECTIONAL_CHARACTERS = CHARACTERS / "directional"
ACTION_CHARACTERS = CHARACTERS / "actions"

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
LOCOMOTION_SOURCE_ROWS = {
    "player_pistol": 3,
    "player_smg": 4,
    "player_shotgun": 3,
    "player_rifle": 4,
    "enemy_rummager": 2,
    "enemy_gunner": 3,
    "enemy_guard": 4,
    "enemy_hound": 4,
    "enemy_foreman": 3,
}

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
    "actions/player_pistol_locomotion_atlas.png": "exec-885298d4-e1e3-417b-8193-d7f150901d1e",
    "actions/player_smg_locomotion_atlas.png": "exec-ce68a5aa-09e0-46f6-9c0d-49a7566d840c",
    "actions/player_shotgun_locomotion_atlas.png": "exec-76e411f9-3e97-4c02-b33b-b746298ac399",
    "actions/player_rifle_locomotion_atlas.png": "exec-1026aee6-329b-4829-bfc2-362f9b2a80c1",
    "actions/enemy_rummager_walk_1_atlas.png": "exec-62d7329e-4bc4-475b-ae4e-13a54f846680",
    "actions/enemy_gunner_locomotion_atlas.png": "exec-1749a815-1152-4cdb-8608-fa999b077a02",
    "actions/enemy_guard_locomotion_atlas.png": "exec-a8b5f012-44c7-438f-bf26-997f3f648687",
    "actions/enemy_hound_locomotion_atlas.png": "exec-5f6c22b8-20b6-410a-b8fc-f5c79d1b0f1b",
    "actions/enemy_foreman_locomotion_atlas.png": "exec-2edc0bb6-2649-4575-9c8b-078ea1c53008",
    "actions/player_pistol_walk_2_atlas.png": "exec-ff2c04a2-53bb-4eb1-9b16-4ee87f7cc7c0",
    "actions/player_smg_walk_2_atlas.png": "exec-86d24681-803d-47a7-a593-8b8936afa9c4",
    "actions/player_shotgun_walk_2_atlas.png": "exec-33235955-ffc9-4eea-aee4-6f212352ba72",
    "actions/player_rifle_walk_2_atlas.png": "exec-bde06409-3d80-459d-8fd0-bc3e82aeeea4",
    "actions/enemy_rummager_walk_2_atlas.png": "exec-669ec18e-80b3-4dec-8c0d-3d128a48891e",
    "actions/enemy_gunner_walk_2_atlas.png": "exec-5d7292f9-9ded-4149-a6b4-d70eea247cab",
    "actions/enemy_guard_walk_2_atlas.png": "exec-5d4ee371-eb71-456f-a15e-65f6541dfc99",
    "actions/enemy_hound_walk_2_atlas.png": "exec-eb75d028-2bae-44b3-90e6-9f56d3edfad2",
    "actions/enemy_foreman_walk_2_atlas.png": "exec-c30c9049-70c7-47e2-a041-59f820a415d5",
    "actions/player_pistol_action_atlas.png": "exec-d302946d-bee4-4953-9054-9d5a8f0457fb",
    "actions/player_smg_action_atlas.png": "exec-0b9672f3-5d46-40a9-a1f1-9a7a282c362e",
    "actions/player_shotgun_action_atlas.png": "exec-277617fe-23d5-4f26-81ad-9c0ddb52f85a",
    "actions/player_rifle_action_atlas.png": "exec-f956dc54-22c6-4568-a597-75c03782ec07",
    "actions/enemy_rummager_action_atlas.png": "exec-85fd824f-59ee-469b-b6f5-d0369d136bc6",
    "actions/enemy_gunner_action_atlas.png": "exec-594742e4-2db0-4dff-be73-011addbd257b",
    "actions/enemy_guard_action_atlas.png": "exec-fdc10c99-7ac4-4f2a-8ebc-906dd5a99e7e",
    "actions/enemy_hound_action_atlas.png": "exec-07f31b23-3b92-4b21-922a-938e0ace687d",
    "actions/enemy_foreman_action_atlas.png": "exec-3a31a119-02ff-46a0-8644-d15d97175a5e",
    "actions/player_pistol_reload_atlas.png": "exec-de34933d-d1ca-4996-b957-c2652993d0ad",
    "actions/player_smg_reload_atlas.png": "exec-9a558945-940a-4d98-8d13-029e180f06ba",
    "actions/player_shotgun_reload_atlas.png": "exec-69b503e5-9b89-45c0-b4df-65f9e732e795",
    "actions/player_rifle_reload_atlas.png": "exec-c0bde5bc-651d-4382-bd89-b569f6f310dd",
    "actions/enemy_rummager_reload_atlas.png": "exec-bdb17ae8-987b-4f1e-8374-70688f84a138",
    "actions/enemy_gunner_reload_atlas.png": "exec-61f3d147-620a-4a0c-b4cb-950a6bbf1277",
    "actions/enemy_guard_reload_atlas.png": "exec-08f387c7-a327-45b4-a936-e50336d4458a",
    "actions/enemy_hound_reload_atlas.png": "exec-20fc131a-e007-447f-aedb-3e95a9a068db",
    "actions/enemy_foreman_reload_atlas.png": "exec-a319642b-d63a-4274-9a7e-13079bb54aa5",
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
for actor in DIRECTIONAL_ACTORS:
    locomotion_name = "enemy_rummager_walk_1_atlas.png" if actor == "enemy_rummager" else f"{actor}_locomotion_atlas.png"
    PROMPT_SUMMARIES[f"actions/{locomotion_name}"] = f"{actor} eight-direction first locomotion contact phase"
    PROMPT_SUMMARIES[f"actions/{actor}_walk_2_atlas.png"] = f"{actor} eight-direction opposite locomotion contact phase"
    PROMPT_SUMMARIES[f"actions/{actor}_action_atlas.png"] = f"{actor} eight-direction recoil or attack wind-up pose"
    PROMPT_SUMMARIES[f"actions/{actor}_reload_atlas.png"] = f"{actor} eight-direction reload or attack follow-through pose"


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
    if len(boxes) < len(names):
        raise RuntimeError(f"atlas mapping mismatch for {source_name}")
    output_dir.mkdir(parents=True, exist_ok=True)
    for name, box in zip(names, boxes):
        output = trim_and_pad(chroma_to_alpha(source.crop(box)))
        output.save(output_dir / f"{name}.png", optimize=True)


def process_subject_atlas(source_name: str, rows: int, names: tuple[str, ...], output_dir: Path):
    keyed = chroma_to_alpha(Image.open(SOURCE / source_name).convert("RGB"))
    alpha = np.asarray(keyed.getchannel("A"), dtype=np.uint8)
    component_count, _, stats, centroids = cv2.connectedComponentsWithStats(
        (alpha > 8).astype(np.uint8),
        connectivity=8,
    )
    minimum_area = max(1000, int(keyed.width * keyed.height * 0.003))
    subjects = []
    for component in range(1, component_count):
        x, y, width, height, area = stats[component]
        if area < minimum_area:
            continue
        center_x, center_y = centroids[component]
        row = min(rows - 1, int(center_y * rows / keyed.height))
        subjects.append((row, center_x, (x, y, x + width, y + height)))
    subjects.sort(key=lambda subject: (subject[0], subject[1]))
    if len(subjects) < len(names):
        raise RuntimeError(f"subject mapping mismatch for {source_name}: {len(subjects)} found")
    output_dir.mkdir(parents=True, exist_ok=True)
    for name, (_, _, box) in zip(names, subjects):
        trim_and_pad(keyed.crop(box), padding=20).save(output_dir / f"{name}.png", optimize=True)


def match_subject_height(target_path: Path, reference_path: Path, padding: int = 20):
    target = Image.open(target_path).convert("RGBA")
    reference = Image.open(reference_path).convert("RGBA")
    target_bbox = target.getchannel("A").point(lambda value: 255 if value > 8 else 0).getbbox()
    reference_bbox = reference.getchannel("A").point(lambda value: 255 if value > 8 else 0).getbbox()
    if target_bbox is None or reference_bbox is None:
        raise RuntimeError(f"cannot normalize empty action frame {target_path}")
    subject = target.crop(target_bbox)
    reference_height = reference_bbox[3] - reference_bbox[1]
    scale = reference_height / subject.height
    resized = subject.resize(
        (max(1, round(subject.width * scale)), reference_height),
        Image.Resampling.LANCZOS,
    )
    output = Image.new("RGBA", (resized.width + padding * 2, resized.height + padding * 2))
    output.alpha_composite(resized, (padding, padding))
    output.save(target_path, optimize=True)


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
        actor_output = ACTION_CHARACTERS / actor
        walk_one_directions = DIRECTIONS
        locomotion_source = f"actions/{actor}_locomotion_atlas.png"
        if actor == "enemy_rummager":
            locomotion_source = "actions/enemy_rummager_walk_1_atlas.png"
        elif actor == "player_rifle":
            walk_one_directions = (
                "south", "southeast", "east", "northeast",
                "north", "northwest", "west", "southwest",
            )
        process_subject_atlas(
            locomotion_source,
            LOCOMOTION_SOURCE_ROWS[actor],
            tuple(f"{direction}_walk_1" for direction in walk_one_directions),
            actor_output,
        )
        process_subject_atlas(
            f"actions/{actor}_walk_2_atlas.png",
            2,
            tuple(f"{direction}_walk_2" for direction in DIRECTIONS),
            actor_output,
        )
        for direction in DIRECTIONS:
            idle_path = DIRECTIONAL_CHARACTERS / f"{actor}_{direction}.png"
            match_subject_height(
                actor_output / f"{direction}_walk_1.png",
                idle_path,
            )
            match_subject_height(
                actor_output / f"{direction}_walk_2.png",
                idle_path,
            )
        process_subject_atlas(
            f"actions/{actor}_action_atlas.png",
            2,
            tuple(f"{direction}_action" for direction in DIRECTIONS),
            actor_output,
        )
        process_subject_atlas(
            f"actions/{actor}_reload_atlas.png",
            2,
            tuple(f"{direction}_reload" for direction in DIRECTIONS),
            actor_output,
        )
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
                "derivation": "connected-subject extraction, green-key soft matte, despill, locomotion scale matching, trim and transparent padding",
                "runtime_outputs": runtime_outputs,
            },
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    total = (
        1
        + len(LANDMARKS)
        + len(PROPS)
        + len(PLAYERS)
        + len(ENEMIES)
        + len(DIRECTIONAL_ACTORS) * len(DIRECTIONS) * 5
    )
    print(f"processed {total} remaster cutouts")


if __name__ == "__main__":
    main()
