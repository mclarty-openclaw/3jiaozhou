#!/usr/bin/env python3
"""Auditable asset planning and validation for the Mac vertical slice."""

from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import sys
from collections import Counter
from collections.abc import Mapping

import yaml


ROOT = pathlib.Path(__file__).resolve().parents[2]
MANIFEST_PATH = ROOT / "assets/manifests/asset_manifest.yaml"
BUDGET_PATH = ROOT / "assets/manifests/asset_budget.yaml"
ALLOWED_STATUSES = {"requested", "draft", "approved", "rejected", "retired"}


ITEM_IDS = [
    "weapon_pistol", "weapon_smg", "weapon_shotgun", "weapon_rifle",
    "ammo_light", "ammo_shell", "ammo_rifle",
    "med_bandage", "med_smallkit", "med_largekit", "med_armor_patch",
    "mat_scrap", "mat_cloth", "mat_wire", "mat_circuit", "mat_fuse",
    "mat_chemical", "mat_spring", "mat_tape", "mat_screws", "mat_rubber", "mat_battery",
    "valuable_watch", "valuable_badge", "valuable_radio", "valuable_figure", "valuable_ration",
    "quest_clinic_ledger", "quest_yard_keycard", "quest_foreman_badge",
]

CHARACTER_IDS = [
    "char_player_graytail", "enemy_rummager", "enemy_gunner",
    "enemy_guard", "enemy_hound", "enemy_foreman",
]

ANIMATION_IDS = [
    "anim_biped_idle_unarmed", "anim_biped_idle_pistol", "anim_biped_idle_longgun",
    "anim_biped_walk", "anim_biped_run", "anim_biped_aim",
    "anim_biped_fire_pistol", "anim_biped_fire_smg", "anim_biped_fire_shotgun", "anim_biped_fire_rifle",
    "anim_biped_reload_pistol", "anim_biped_reload_smg", "anim_biped_reload_shotgun", "anim_biped_reload_rifle",
    "anim_biped_interact", "anim_biped_use_medical", "anim_biped_hit", "anim_biped_death_a", "anim_biped_death_b",
    "anim_hound_idle", "anim_hound_walk", "anim_hound_run", "anim_hound_bite", "anim_hound_hit", "anim_hound_death",
]

VFX_IDS = [
    "vfx_muzzle_pistol", "vfx_muzzle_smg", "vfx_muzzle_shotgun", "vfx_muzzle_rifle",
    "vfx_hit_metal", "vfx_hit_concrete", "vfx_hit_dirt", "vfx_hit_actor", "vfx_hit_armor",
    "vfx_pickup", "vfx_search", "vfx_heal", "vfx_bleed", "vfx_extract", "vfx_death",
    "vfx_dust", "vfx_steam", "vfx_sparks",
]


def _catalog_entry(asset_id, kind, family, budget_class, release_required=True):
    return {
        "id": asset_id,
        "kind": kind,
        "family": family,
        "budget_class": budget_class,
        "release_required": release_required,
    }


def _environment_ids():
    ids = []
    ids += [f"env_ground_{index:02d}" for index in range(1, 7)]
    ids += [f"env_road_{index:02d}" for index in range(1, 7)]
    ids += [f"env_building_{index:02d}" for index in range(1, 25)]
    ids += [f"env_fence_{index:02d}" for index in range(1, 7)]
    ids += [f"env_gate_{index:02d}" for index in range(1, 5)]
    ids += ["container_toolbox", "container_medbox", "container_locker", "container_crate", "container_elite"]
    ids += [f"env_cover_{index:02d}" for index in range(1, 13)]
    ids += [f"env_industrial_{index:02d}" for index in range(1, 9)]
    ids += [
        "landmark_clinic", "landmark_warehouse", "landmark_garage",
        "landmark_watertower", "landmark_checkpoint", "landmark_scrappit",
    ]
    ids += [f"env_nature_{index:02d}" for index in range(1, 6)]
    ids += [f"env_debris_{index:02d}" for index in range(1, 6)]
    ids += ["base_stash_01", "base_stash_02"]
    ids += ["base_workbench_01", "base_workbench_02", "base_workbench_03"]
    ids += ["base_supply_01", "base_supply_02", "base_deploy_terminal"]
    assert len(ids) == 95
    return ids


def _runtime_image_ids():
    ids = [
        "portrait_player", "portrait_enemy_rummager", "portrait_enemy_gunner",
        "portrait_enemy_guard", "portrait_enemy_hound", "portrait_enemy_foreman",
    ]
    ids += [f"icon_item_{item_id}" for item_id in ITEM_IDS]
    ids += [
        "ui_status_health", "ui_status_armor", "ui_status_bleed", "ui_status_overweight",
        "ui_action_sprint", "ui_action_reload", "ui_action_heal", "ui_action_search",
        "ui_action_lock", "ui_status_alert",
    ]
    ids += ["ui_facility_stash", "ui_facility_workbench", "ui_facility_supply"]
    ids += ["ui_extract_west_gate", "ui_extract_drain_tunnel"]
    ids += ["ui_task_tutorial", "ui_task_crafting", "ui_task_elite"]
    ids += [
        "ui_poi_clinic", "ui_poi_warehouse", "ui_poi_garage",
        "ui_poi_watertower", "ui_poi_checkpoint", "ui_poi_scrappit",
    ]
    ids += [
        "ui_crosshair_default", "ui_crosshair_hit", "ui_crosshair_blocked", "ui_crosshair_range",
        "ui_marker_player", "ui_marker_enemy_sound", "ui_marker_extract", "ui_marker_task",
    ]
    ids += ["img_keyart_base_dusk", "img_keyart_scrapyard_raid", "img_keyart_raid_result"]
    assert len(ids) == 71
    return ids


def _sfx_ids():
    weapons = ["pistol", "smg", "shotgun", "rifle"]
    ids = [f"sfx_weapon_{weapon}_shot_{variation:02d}" for weapon in weapons for variation in range(1, 3)]
    ids += [f"sfx_weapon_{weapon}_reload" for weapon in weapons]
    ids += [f"sfx_weapon_{weapon}_mechanical" for weapon in weapons]
    ids += ["sfx_weapon_empty"]
    ids += [f"sfx_footstep_{surface}_{variation:02d}" for surface in ["metal", "concrete", "dirt", "wood"] for variation in range(1, 5)]
    ids += [f"sfx_hit_actor_{index:02d}" for index in range(1, 4)]
    ids += [f"sfx_hit_armor_{index:02d}" for index in range(1, 3)]
    ids += [f"sfx_hit_ricochet_{index:02d}" for index in range(1, 4)]
    ids += ["sfx_melee_hit", "sfx_player_hurt"]
    ids += [f"sfx_enemy_{enemy}_{state}" for enemy in ["rummager", "gunner", "guard", "hound", "foreman"] for state in ["alert", "hurt", "death"]]
    ids += [f"sfx_container_{container}_{state}" for container in ["toolbox", "medbox", "locker", "crate", "elite"] for state in ["open", "close"]]
    ids += [f"sfx_pickup_{index:02d}" for index in range(1, 4)]
    ids += ["sfx_extract_start", "sfx_extract_success", "sfx_extract_failure", "sfx_craft", "sfx_heal"]
    ids += [f"sfx_ui_{name}" for name in ["hover", "confirm", "back", "denied", "move", "split", "task", "warning", "result"]]
    assert len(ids) == 85
    return ids


def design_catalog():
    reference_ids = [
        "ref_char_player_graytail_turnaround", "ref_map_scrapyard_overview",
        "ref_poi_clinic", "ref_poi_warehouse", "ref_poi_garage",
        "ref_poi_watertower", "ref_poi_checkpoint", "ref_poi_scrappit",
    ]
    assets = [
        _catalog_entry(asset_id, "image_reference", "reference", "reference_2048", False)
        for asset_id in reference_ids
    ]
    for asset_id in _runtime_image_ids():
        if asset_id.startswith("portrait_"):
            budget_class = "portrait"
        elif asset_id.startswith("icon_item_"):
            budget_class = "item_icon"
        elif asset_id.startswith("img_keyart_"):
            budget_class = "keyart"
        else:
            budget_class = "ui_icon"
        assets.append(_catalog_entry(asset_id, "image", "runtime_image", budget_class))
    assets.append(_catalog_entry("ui_minimap_scrapyard", "image", "derived_runtime_image", "minimap"))
    assets.append(_catalog_entry("env_clinic_interior_floor", "image", "environment_texture", "environment_texture"))
    character_budget_classes = {
        "char_player_graytail": "character_player",
        "enemy_rummager": "character_biped_enemy",
        "enemy_gunner": "character_biped_enemy",
        "enemy_guard": "character_biped_enemy",
        "enemy_hound": "character_hound",
        "enemy_foreman": "character_elite",
    }
    assets += [
        _catalog_entry(asset_id, "model", "character_model", character_budget_classes[asset_id])
        for asset_id in CHARACTER_IDS
    ]
    large_environment_prefixes = (
        "container_", "env_cover_", "env_industrial_", "landmark_", "base_",
    )
    assets += [
        _catalog_entry(
            asset_id,
            "model",
            "environment_module",
            "environment_large" if asset_id.startswith(large_environment_prefixes) else "environment_standard",
        )
        for asset_id in _environment_ids()
    ]
    world_models = [f"model_{weapon}" for weapon in ["weapon_pistol", "weapon_smg", "weapon_shotgun", "weapon_rifle"]]
    world_models += [
        "model_pickup_ammo_light", "model_pickup_ammo_shell", "model_pickup_ammo_rifle",
        "model_pickup_medical", "model_pickup_material", "model_pickup_valuable", "model_pickup_quest",
    ]
    assets += [
        _catalog_entry(
            asset_id,
            "model",
            "world_model",
            "weapon" if asset_id.startswith("model_weapon_") else "pickup_proxy",
        )
        for asset_id in world_models
    ]
    assets += [_catalog_entry(asset_id, "animation", "animation", "animation_30fps") for asset_id in ANIMATION_IDS]
    assets += [_catalog_entry(asset_id, "vfx", "vfx", "vfx_runtime") for asset_id in VFX_IDS]
    music_ids = ["bgm_base_loop", "bgm_raid_explore_loop", "bgm_raid_combat_layer"]
    assets += [_catalog_entry(asset_id, "audio", "music", "music") for asset_id in music_ids]
    assets += [_catalog_entry(asset_id, "audio", "ambience", "ambience") for asset_id in [
        "amb_base_generator", "amb_scrapyard_wind", "amb_scrap_metal_creak", "amb_clinic_drip",
        "amb_warehouse_hum", "amb_watertower_gust", "amb_checkpoint_radio_noise", "amb_drain_tunnel",
    ]]
    assets += [_catalog_entry(asset_id, "audio", "sfx", "sfx") for asset_id in _sfx_ids()]
    return assets


def catalog_counts(assets):
    return Counter(asset["family"] for asset in assets)


def _load_yaml(path):
    with pathlib.Path(path).open("r", encoding="utf-8") as handle:
        return yaml.safe_load(handle)


def _sha256(path):
    digest = hashlib.sha256()
    with pathlib.Path(path).open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _valid_sha256(value):
    value = str(value)
    return len(value) == 64 and all(character in "0123456789abcdef" for character in value.lower())


def validate_budget_entry(entry, budget):
    errors = []
    metrics = entry.get("metrics", {})
    kind = entry.get("kind", "")
    budget_class = entry.get("budget_class", "")
    limits = budget.get("classes", {}).get(budget_class)
    asset_id = entry.get("id", "<missing>")
    if not isinstance(metrics, Mapping):
        return [f"{asset_id}: metrics must be a mapping"]
    if limits is None:
        return [f"{asset_id}: unknown budget class {budget_class}"]

    required_metrics = ["file_size"]
    if kind in {"image", "image_reference"}:
        required_metrics += ["width", "height"]
    elif kind == "model":
        required_metrics += ["triangles_lod0", "materials", "lod_count"]
        if "triangles_lod1" in limits:
            required_metrics.append("triangles_lod1")
        if "triangles_lod2" in limits:
            required_metrics.append("triangles_lod2")
    elif kind == "audio":
        required_metrics += ["sample_rate", "duration", "channels"]
    elif kind == "animation":
        required_metrics += ["fps", "duration"]
    elif kind == "vfx":
        required_metrics += ["particle_count"]

    for metric in required_metrics:
        if metric not in metrics or not isinstance(metrics[metric], (int, float)) or metrics[metric] <= 0:
            errors.append(f"{asset_id}: missing required metric {metric}")
    if errors:
        return errors

    if kind in {"image", "image_reference"}:
        if metrics["width"] > limits["max_width"] or metrics["height"] > limits["max_height"]:
            errors.append(f"{asset_id}: image dimensions exceed budget")
    if kind == "model":
        if metrics["triangles_lod0"] > limits["triangles_lod0"]:
            errors.append(f"{asset_id}: model LOD0 triangles exceed budget")
        if "triangles_lod1" in limits and metrics["triangles_lod1"] > limits["triangles_lod1"]:
            errors.append(f"{asset_id}: model LOD1 triangles exceed budget")
        if "triangles_lod2" in limits and metrics["triangles_lod2"] > limits["triangles_lod2"]:
            errors.append(f"{asset_id}: model LOD2 triangles exceed budget")
        if metrics["materials"] > limits["materials"]:
            errors.append(f"{asset_id}: model materials exceed budget")
        if metrics["lod_count"] < limits["required_lods"]:
            errors.append(f"{asset_id}: model LOD count is below budget requirement")
    if kind == "audio":
        if metrics["sample_rate"] > limits["max_sample_rate"]:
            errors.append(f"{asset_id}: audio sample rate exceeds budget")
        if metrics["duration"] > limits["max_duration"]:
            errors.append(f"{asset_id}: audio duration exceeds budget")
        if metrics["channels"] > limits["max_channels"]:
            errors.append(f"{asset_id}: audio channels exceed budget")
    if kind == "animation" and metrics["fps"] != limits["required_fps"]:
        errors.append(f"{asset_id}: animation FPS does not match budget")
    if kind == "vfx" and metrics["particle_count"] > limits["max_particles"]:
        errors.append(f"{asset_id}: VFX particle count exceeds budget")
    if metrics["file_size"] > limits.get("max_file_size", budget.get("default_max_file_size", 16_000_000)):
        errors.append(f"{asset_id}: file size exceeds budget")
    return errors


def validate_manifest_data(data, release=False, check_files=True, budget=None):
    errors = []
    if not isinstance(data, dict) or data.get("schema_version") != 1 or not isinstance(data.get("assets"), list):
        return ["manifest schema must contain schema_version 1 and assets list"]
    catalog = {entry["id"]: entry for entry in design_catalog()}
    seen = {}
    for entry_index, entry in enumerate(data["assets"]):
        if not isinstance(entry, Mapping):
            errors.append(f"asset entry {entry_index} must be a mapping")
            continue
        asset_id = str(entry.get("id", ""))
        if asset_id in seen:
            errors.append(f"duplicate asset id: {asset_id}")
        seen[asset_id] = entry
        if asset_id not in catalog:
            errors.append(f"asset id not in design catalog: {asset_id}")
        else:
            expected = catalog[asset_id]
            if entry.get("kind") != expected["kind"]:
                errors.append(f"{asset_id}: kind does not match design catalog")
            if entry.get("family") != expected["family"]:
                errors.append(f"{asset_id}: family does not match design catalog")
            if entry.get("budget_class") != expected["budget_class"]:
                errors.append(f"{asset_id}: budget class does not match design catalog")
        if entry.get("status") not in ALLOWED_STATUSES:
            errors.append(f"{asset_id}: unknown status {entry.get('status')}")
        if not str(entry.get("purpose", "")).strip():
            errors.append(f"{asset_id}: purpose is empty")
        license_data = entry.get("license", {})
        if not isinstance(license_data, Mapping):
            errors.append(f"{asset_id}: license must be a mapping")
            license_data = {}
        if not str(license_data.get("basis", "")).strip():
            errors.append(f"{asset_id}: license basis is empty")
        if release and str(license_data.get("basis", "")).strip().lower() == "review_required":
            errors.append(f"{asset_id}: license still requires review")
        if entry.get("release") and not license_data.get("redistributable", False):
            errors.append(f"{asset_id}: release asset license is not redistributable")
        if release and entry.get("release") and entry.get("status") != "approved":
            errors.append(f"{asset_id}: release asset is not approved")
        provenance = entry.get("provenance", {})
        if not isinstance(provenance, Mapping):
            errors.append(f"{asset_id}: provenance must be a mapping")
            provenance = {}
        if entry.get("status") == "approved" or entry.get("release"):
            if not str(provenance.get("provider", "")).strip():
                errors.append(f"{asset_id}: provider is empty")
            if not _valid_sha256(provenance.get("prompt_sha256", "")):
                errors.append(f"{asset_id}: prompt hash is invalid")
            if not _valid_sha256(provenance.get("source_sha256", "")):
                errors.append(f"{asset_id}: source hash is invalid")
            if not str(provenance.get("reviewer", "")).strip():
                errors.append(f"{asset_id}: reviewer is empty")
        if entry.get("release") and not str(provenance.get("review_evidence", "")).strip():
            errors.append(f"{asset_id}: review evidence is empty")
        output_value = entry.get("output", "")
        resolved_output = (ROOT / str(output_value)).resolve()
        if entry.get("release"):
            approved_root = (ROOT / "assets/generated/approved").resolve()
            if not resolved_output.is_relative_to(approved_root):
                errors.append(f"{asset_id}: output must be inside assets/generated/approved")
        if budget is not None:
            errors += validate_budget_entry(entry, budget)
        if check_files and entry.get("status") == "approved":
            output = resolved_output
            if not output.is_file():
                errors.append(f"{asset_id}: approved output is missing")
            elif provenance.get("source_sha256") != _sha256(output):
                errors.append(f"{asset_id}: source hash mismatch")
    for asset_id, entry in seen.items():
        references = entry.get("references", [])
        if not isinstance(references, list):
            errors.append(f"{asset_id}: references must be a list")
            references = []
        for reference_id in references:
            if not isinstance(reference_id, str):
                errors.append(f"{asset_id}: reference ids must be strings")
                continue
            reference = seen.get(reference_id)
            if reference is None:
                errors.append(f"{asset_id}: references missing asset {reference_id}")
            elif entry.get("release") and reference.get("status") != "approved":
                errors.append(f"{asset_id}: references non-approved asset {reference_id}")
    if release:
        required = {entry["id"] for entry in catalog.values() if entry["release_required"]}
        missing = sorted(required - set(seen))
        if missing:
            errors.append(f"release manifest missing {len(missing)} required design assets")
        for asset_id in sorted(required & set(seen)):
            entry = seen[asset_id]
            if entry.get("release") is not True:
                errors.append(f"{asset_id}: required asset is not marked for release")
            if entry.get("status") != "approved":
                errors.append(f"{asset_id}: required release asset is not approved")
            license_data = entry.get("license", {})
            if not isinstance(license_data, Mapping) or license_data.get("redistributable") is not True:
                errors.append(f"{asset_id}: required release asset is not redistributable")
    return errors


def command_plan(args):
    assets = design_catalog()
    selected = assets if args.kind == "all" else [asset for asset in assets if asset["kind"] == args.kind or asset["family"] == args.kind]
    if args.json:
        print(json.dumps({"assets": selected, "counts": dict(catalog_counts(selected))}, ensure_ascii=False, indent=2))
    else:
        for asset in selected:
            print(f"{asset['family']:20s} {asset['id']}")
        print(json.dumps(dict(catalog_counts(selected)), ensure_ascii=False, sort_keys=True))
    return 0


def command_validate(args):
    manifest = _load_yaml(args.manifest)
    budget = _load_yaml(args.budget)
    errors = validate_manifest_data(manifest, release=args.release, check_files=True, budget=budget)
    if errors:
        for error in errors:
            print(f"ERROR: {error}", file=sys.stderr)
        return 1
    print(f"manifest valid: {len(manifest['assets'])} assets")
    return 0


def _provider(provider_name):
    from providers.codex_imagegen import CodexImagegenProvider
    from providers.eleven_music import ElevenMusicProvider
    from providers.eleven_sfx import ElevenSfxProvider
    from providers.meshy import MeshyProvider

    providers = {
        "meshy": MeshyProvider,
        "eleven_sfx": ElevenSfxProvider,
        "eleven_music": ElevenMusicProvider,
        "codex_imagegen": CodexImagegenProvider,
    }
    return providers[provider_name]()


def provider_accepts(provider_name, catalog_entry):
    if provider_name == "meshy":
        return (
            catalog_entry["kind"] == "model"
            and catalog_entry["family"] == "environment_module"
            and catalog_entry["id"].startswith(("env_cover_", "env_industrial_"))
        )
    if provider_name == "eleven_sfx":
        return catalog_entry["kind"] == "audio" and catalog_entry["family"] in {"sfx", "ambience"}
    if provider_name == "eleven_music":
        return catalog_entry["kind"] == "audio" and catalog_entry["family"] == "music"
    if provider_name == "codex_imagegen":
        return catalog_entry["kind"] in {"image", "image_reference"}
    return False


def trial_specs():
    return [
        {
            "provider": "meshy",
            "asset_id": "env_cover_01",
            "prompt": "original low-poly rusted vehicle wreck cover, one material, under 2500 triangles, no text or logo",
            "output_path": ROOT / "build/asset_trials/env_cover_01.glb",
        },
        {
            "provider": "eleven_sfx",
            "asset_id": "sfx_ui_confirm",
            "prompt": "short dry mechanical UI confirmation click, no voice, no ambience",
            "output_path": ROOT / "build/asset_trials/sfx_ui_confirm.mp3",
        },
        {
            "provider": "eleven_music",
            "asset_id": "bgm_base_loop",
            "prompt": "dusty workshop at dusk, instrumental seamless game loop, sparse percussion, no vocals or copyrighted melody",
            "output_path": ROOT / "build/asset_trials/bgm_base_loop.mp3",
        },
        {
            "provider": "codex_imagegen",
            "asset_id": "portrait_player",
            "prompt": "original Graytail sand fox scavenger portrait, low-poly game asset, no text, logo, or copyrighted costume",
            "output_path": None,
        },
    ]


def command_generate(args):
    catalog = {entry["id"]: entry for entry in design_catalog()}
    unknown_ids = sorted(set(args.ids) - set(catalog))
    if unknown_ids:
        print(f"ERROR: unknown design asset ids: {', '.join(unknown_ids)}", file=sys.stderr)
        return 2
    mismatched_ids = [asset_id for asset_id in args.ids if not provider_accepts(args.provider, catalog[asset_id])]
    if mismatched_ids:
        print(
            f"ERROR: provider {args.provider} does not accept asset type for: {', '.join(mismatched_ids)}",
            file=sys.stderr,
        )
        return 2
    provider = _provider(args.provider)
    results = []
    for asset_id in args.ids:
        output_path = args.output
        if output_path and len(args.ids) > 1:
            output_path = output_path / f"{asset_id}{args.extension}"
        results.append(provider.submit(
            asset_id, prompt=args.prompt, output_path=output_path, dry_run=args.dry_run
        ))
    print(json.dumps(results, ensure_ascii=False, indent=2, default=str))
    return 0 if all(result["status"] in {"planned", "generated"} for result in results) else 2


def command_trial(args):
    trials = []
    for spec in trial_specs():
        trials.append(_provider(spec["provider"]).submit(
            spec["asset_id"],
            prompt=spec["prompt"],
            output_path=spec["output_path"],
            dry_run=args.dry_run,
        ))
    print(json.dumps(trials, ensure_ascii=False, indent=2))
    accepted = {"planned", "generated"}
    return 0 if all(result["status"] in accepted for result in trials) else 2


def build_parser():
    parser = argparse.ArgumentParser()
    subparsers = parser.add_subparsers(dest="command", required=True)
    plan = subparsers.add_parser("plan")
    plan.add_argument("--kind", default="all")
    plan.add_argument("--json", action="store_true")
    plan.set_defaults(func=command_plan)
    validate = subparsers.add_parser("validate")
    validate.add_argument("--manifest", type=pathlib.Path, default=MANIFEST_PATH)
    validate.add_argument("--budget", type=pathlib.Path, default=BUDGET_PATH)
    validate.add_argument("--release", action="store_true")
    validate.set_defaults(func=command_validate)
    generate = subparsers.add_parser("generate")
    generate.add_argument("--provider", required=True, choices=("meshy", "eleven_sfx", "eleven_music", "codex_imagegen"))
    generate.add_argument("--ids", required=True, nargs="+")
    generate.add_argument("--prompt", required=True)
    generate.add_argument("--output", type=pathlib.Path)
    generate.add_argument("--extension", default=".bin")
    generate.add_argument("--dry-run", action="store_true")
    generate.set_defaults(func=command_generate)
    trial = subparsers.add_parser("trial")
    trial.add_argument("--dry-run", action="store_true")
    trial.set_defaults(func=command_trial)
    return parser


def main(argv=None):
    args = build_parser().parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
