#!/usr/bin/env python3
"""Generate the fixed, reviewable v1 content resources from one explicit table."""

from __future__ import annotations

import pathlib


ROOT = pathlib.Path(__file__).resolve().parents[2]

ITEMS = [
    ("weapon_pistol", "旧式手枪", "weapon", (2, 1), 1.4, 1, 180),
    ("weapon_smg", "短管冲锋枪", "weapon", (2, 1), 2.2, 1, 320),
    ("weapon_shotgun", "泵动霰弹枪", "weapon", (3, 1), 3.4, 1, 420),
    ("weapon_rifle", "半自动步枪", "weapon", (3, 1), 3.8, 1, 560),
    ("ammo_light", "轻型弹药", "ammo", (1, 1), 0.02, 60, 2),
    ("ammo_shell", "霰弹", "ammo", (1, 1), 0.05, 30, 5),
    ("ammo_rifle", "步枪弹", "ammo", (1, 1), 0.03, 40, 4),
    ("med_bandage", "绷带", "medical", (1, 1), 0.2, 5, 22),
    ("med_smallkit", "小医疗包", "medical", (2, 1), 0.8, 2, 85),
    ("med_largekit", "野战医疗包", "medical", (2, 2), 1.8, 1, 210),
    ("med_armor_patch", "护甲补片", "medical", (1, 1), 0.45, 3, 70),
    ("mat_scrap", "废金属", "material", (1, 1), 0.3, 20, 12),
    ("mat_cloth", "旧布", "material", (1, 1), 0.1, 20, 9),
    ("mat_wire", "铜线", "material", (1, 1), 0.08, 20, 16),
    ("mat_circuit", "电路板", "material", (1, 1), 0.12, 10, 32),
    ("mat_fuse", "保险丝", "material", (1, 1), 0.06, 10, 38),
    ("mat_chemical", "化学剂", "material", (1, 1), 0.25, 8, 28),
    ("mat_spring", "弹簧", "material", (1, 1), 0.1, 20, 14),
    ("mat_tape", "胶带", "material", (1, 1), 0.15, 10, 18),
    ("mat_screws", "螺丝", "material", (1, 1), 0.08, 30, 8),
    ("mat_rubber", "橡胶", "material", (1, 1), 0.18, 15, 13),
    ("mat_battery", "电池", "material", (1, 1), 0.22, 10, 30),
    ("valuable_watch", "旧怀表", "valuable", (1, 1), 0.15, 1, 160),
    ("valuable_badge", "铜徽章", "valuable", (1, 1), 0.08, 1, 120),
    ("valuable_radio", "野外电台", "valuable", (2, 1), 1.2, 1, 260),
    ("valuable_figure", "陶瓷摆件", "valuable", (1, 2), 0.7, 1, 190),
    ("valuable_ration", "密封口粮", "valuable", (1, 1), 0.4, 3, 65),
    ("quest_clinic_ledger", "诊所账本", "quest", (2, 1), 0.35, 1, 0),
    ("quest_yard_keycard", "货场门卡", "quest", (1, 1), 0.04, 1, 0),
    ("quest_foreman_badge", "场主证章", "quest", (1, 1), 0.08, 1, 0),
]

WEAPONS = [
    ("weapon_pistol", "旧式手枪", "ammo_light", 24.0, 1, 360.0, 12, 18.0, 1.2),
    ("weapon_smg", "短管冲锋枪", "ammo_light", 13.0, 1, 720.0, 24, 15.0, 2.1),
    ("weapon_shotgun", "泵动霰弹枪", "ammo_shell", 10.0, 8, 75.0, 6, 12.0, 6.5),
    ("weapon_rifle", "半自动步枪", "ammo_rifle", 34.0, 1, 280.0, 10, 26.0, 0.8),
]

ENEMIES = [
    ("enemy_rummager", "翻找者", "weapon_pistol", 50.0, 0.0, 3.2, 13.0, 17.0, "melee", 14.0, 1.35),
    ("enemy_gunner", "游荡枪手", "weapon_smg", 58.0, 5.0, 3.0, 15.0, 20.0, "ranged", 0.0, 0.0),
    ("enemy_guard", "步枪守卫", "weapon_rifle", 78.0, 18.0, 2.5, 14.0, 24.0, "ranged", 0.0, 0.0),
    ("enemy_hound", "废土猎犬", "weapon_pistol", 42.0, 0.0, 4.6, 19.0, 14.0, "melee", 18.0, 1.55),
    ("enemy_foreman", "场主", "weapon_shotgun", 180.0, 45.0, 2.4, 18.0, 23.0, "ranged", 0.0, 0.0),
]

LOOT_TABLES = {
    "loot_tools": (1, 3, [("mat_scrap", 5, 1, 3), ("mat_wire", 2, 1, 2), ("mat_screws", 3, 2, 6), ("mat_tape", 1, 1, 1)]),
    "loot_medbox": (1, 3, [("med_bandage", 5, 1, 2), ("med_smallkit", 2, 1, 1), ("med_armor_patch", 2, 1, 1), ("mat_chemical", 2, 1, 2)]),
    "loot_locker": (2, 4, [("ammo_light", 5, 8, 20), ("ammo_shell", 3, 3, 8), ("ammo_rifle", 3, 5, 12), ("valuable_badge", 1, 1, 1)]),
    "loot_crate": (2, 4, [("mat_scrap", 5, 2, 5), ("mat_circuit", 2, 1, 2), ("mat_battery", 2, 1, 2), ("valuable_ration", 2, 1, 2)]),
    "loot_elite": (3, 5, [("med_largekit", 2, 1, 1), ("valuable_watch", 2, 1, 1), ("valuable_radio", 2, 1, 1), ("quest_foreman_badge", 1, 1, 1)]),
}

RECIPES = {
    "recipe_field_ammo": ("轻型弹药", 1, [("mat_scrap", 3), ("mat_spring", 1)], [("ammo_light", 12)]),
    "recipe_bandage": ("绷带", 1, [("mat_cloth", 2), ("mat_tape", 1)], [("med_bandage", 1)]),
    "recipe_fuse": ("保险丝", 1, [("mat_wire", 2), ("mat_circuit", 1)], [("mat_fuse", 1)]),
    "recipe_armor_patch": ("护甲补片", 1, [("mat_scrap", 2), ("mat_cloth", 1)], [("med_armor_patch", 1)]),
    "recipe_medkit": ("小医疗包", 2, [("med_bandage", 2), ("mat_chemical", 1)], [("med_smallkit", 1)]),
    "recipe_shells": ("霰弹", 2, [("mat_scrap", 4), ("mat_chemical", 1)], [("ammo_shell", 8)]),
}


def resource_header(script_class: str, script_path: str) -> str:
    return (
        f'[gd_resource type="Resource" script_class="{script_class}" load_steps=2 format=3]\n\n'
        f'[ext_resource type="Script" path="res://{script_path}" id="1"]\n\n'
        '[resource]\nscript = ExtResource("1")\n'
    )


def dictionary_array(entries, weighted=False):
    parts = []
    for entry in entries:
        item_id, *values = entry
        if weighted:
            weight, minimum, maximum = values
            parts.append(
                '{"item_id": &"%s", "weight": %.1f, "min_count": %d, "max_count": %d}'
                % (item_id, weight, minimum, maximum)
            )
        else:
            parts.append('{"item_id": &"%s", "count": %d}' % (item_id, values[0]))
    return "[" + ", ".join(parts) + "]"


def write(path: pathlib.Path, text: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def main():
    for item_id, name, category, grid, weight, stack, value in ITEMS:
        text = resource_header("ItemDefinition", "src/content/item_definition.gd")
        text += (
            f'id = &"{item_id}"\ndisplay_name = "{name}"\ncategory = &"{category}"\n'
            f'grid_size = Vector2i({grid[0]}, {grid[1]})\nunit_weight = {weight:.2f}\n'
            f'stack_limit = {stack}\nbase_value = {value}\n'
        )
        write(ROOT / f"content/items/{item_id}.tres", text)

    for weapon_id, name, ammo, damage, pellets, rpm, magazine, effective_range, spread in WEAPONS:
        text = resource_header("WeaponDefinition", "src/content/weapon_definition.gd")
        text += (
            f'id = &"{weapon_id}"\ndisplay_name = "{name}"\nammo_type = &"{ammo}"\n'
            f'damage = {damage:.1f}\npellets = {pellets}\nrounds_per_minute = {rpm:.1f}\n'
            f'magazine_size = {magazine}\neffective_range = {effective_range:.1f}\nspread_degrees = {spread:.1f}\n'
        )
        write(ROOT / f"content/weapons/{weapon_id}.tres", text)

    for enemy_id, name, weapon, health, armor, speed, hearing, sight, attack_mode, melee_damage, melee_range in ENEMIES:
        text = resource_header("EnemyDefinition", "src/content/enemy_definition.gd")
        text += (
            f'id = &"{enemy_id}"\ndisplay_name = "{name}"\nweapon_id = &"{weapon}"\n'
            f'max_health = {health:.1f}\narmor = {armor:.1f}\nmove_speed = {speed:.1f}\n'
            f'hearing_radius = {hearing:.1f}\nsight_range = {sight:.1f}\n'
            f'attack_mode = &"{attack_mode}"\nmelee_damage = {melee_damage:.1f}\nmelee_range = {melee_range:.2f}\n'
        )
        write(ROOT / f"content/enemies/{enemy_id}.tres", text)

    for table_id, (minimum, maximum, entries) in LOOT_TABLES.items():
        text = resource_header("LootTableDefinition", "src/content/loot_table_definition.gd")
        text += (
            f'id = &"{table_id}"\nmin_rolls = {minimum}\nmax_rolls = {maximum}\n'
            f'entries = {dictionary_array(entries, weighted=True)}\n'
        )
        write(ROOT / f"content/loot_tables/{table_id}.tres", text)

    for recipe_id, (name, level, inputs, outputs) in RECIPES.items():
        text = resource_header("RecipeDefinition", "src/content/recipe_definition.gd")
        text += (
            f'id = &"{recipe_id}"\ndisplay_name = "{name}"\nworkbench_level = {level}\n'
            f'inputs = {dictionary_array(inputs)}\noutputs = {dictionary_array(outputs)}\n'
        )
        write(ROOT / f"content/recipes/{recipe_id}.tres", text)

    print(f"generated {len(ITEMS)} items, {len(WEAPONS)} weapons, {len(ENEMIES)} enemies, {len(LOOT_TABLES)} loot tables, {len(RECIPES)} recipes")


if __name__ == "__main__":
    main()
