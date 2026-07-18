# Directional Actors And Click Combat Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add true eight-direction presentation for every player weapon and enemy prototype, and make the complete visible enemy silhouette reliably clickable for authoritative shooting.

**Architecture:** Generate one 4×2 directional atlas per visual identity, process all atlases into transparent runtime cutouts, and let ActorSpritePresenter select textures from camera-projected movement or aim direction. Add a non-blocking Area3D hit proxy that forwards health and damage to its enemy parent; enable area intersections only in player primary and hitscan queries.

**Tech Stack:** Godot 4.7.1, GDScript, built-in Codex ImageGen, Pillow, NumPy, Python unittest.

---

### Task 1: Define failing directional and click-combat tests

**Files:**
- Modify: `tests/tools/test_remaster_quality.py`
- Modify: `tests/unit/test_player_visual.gd`
- Modify: `tests/unit/test_enemy_state_machine.gd`
- Create: `tools/testing/verify_click_combat.gd`

**Steps:**
1. Assert 72 directional PNGs exist, are detailed alpha cutouts and are distinct within every identity.
2. Assert presenter exposes eight-direction screen quantization and runtime asset-key switching.
3. Assert enemy scene includes a non-blocking click hit proxy that forwards damage.
4. Add a runtime reproduction that clicks a visible point outside the legacy capsule and expects ammunition and enemy health to decrease.
5. Run both test paths and confirm they fail for missing assets, APIs and hit proxy.

### Task 2: Generate and process nine directional atlases

**Files:**
- Create: `assets/generated/approved/remaster/source/directional/*.png`
- Create: `assets/generated/approved/remaster/characters/directional/*.png`
- Modify: `tools/assets/process_remaster_atlases.py`
- Modify: `assets/generated/approved/remaster/provenance.json`

**Steps:**
1. Use the current approved sprite for each identity as the subject reference.
2. Generate an exact 4×2 turntable in N, NE, E, SE / S, SW, W, NW order on flat #00ff00.
3. Crop, chroma-key, despill, trim and pad all 72 cells.
4. Run image quality tests and visually inspect representative player and enemy contact sheets.

### Task 3: Implement runtime direction switching

**Files:**
- Modify: `src/gameplay/visual/actor_sprite_presenter.gd`
- Modify: `src/gameplay/characters/player_motor.gd`
- Modify: `src/gameplay/ai/enemy_brain.gd`

**Steps:**
1. Implement screen-vector octant quantization and asset-key texture resolution.
2. Switch the player key when equipping a weapon and update facing from movement or active aim.
3. Switch the enemy key when configuring a prototype and update facing from movement or engaged target.
4. Run Godot tests and verify all directional assertions pass.

### Task 4: Fix full-silhouette click shooting

**Files:**
- Create: `src/gameplay/characters/actor_hit_proxy.gd`
- Modify: `scenes/characters/enemies/enemy_base.tscn`
- Modify: `src/gameplay/characters/player_input_source.gd`
- Modify: `src/combat/hit_scan_service.gd`

**Steps:**
1. Add an Area3D proxy covering the rendered enemy with collision layer 4 and no movement collision.
2. Forward `health_state` and `receive_damage_result` to the enemy parent.
3. Enable area intersections in primary-click and player hitscan queries.
4. Run the outside-capsule click reproduction and confirm ammunition and health both change.

### Task 5: Capture, audit, review and merge

**Files:**
- Modify: `assets/generated/approved/review/asset_review.json`
- Create: `assets/generated/approved/review/directional_combat_runtime.png`
- Create: `docs/reviews/2026-07-18-directional-actors-click-combat-evidence.md`

**Steps:**
1. Record ImageGen job IDs, prompts, output hashes and counts.
2. Capture a runtime combat frame showing actors facing different directions.
3. Run Godot, Python, content, manifest and click-combat verification.
4. Review the complete diff, fix valid findings, then fast-forward merge into `main`.
