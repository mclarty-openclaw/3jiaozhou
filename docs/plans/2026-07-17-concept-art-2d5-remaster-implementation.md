# Concept-Art 2.5D Remaster Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Replace the primitive greybox presentation with an explorable 2.5D scrapyard, detailed actor art, and original multi-layer music that visibly and audibly matches the approved concept art.

**Architecture:** Keep the current Godot gameplay, collisions, navigation and authority systems. Add a remaster presentation layer made of a map-aligned ground texture, world-anchored transparent Sprite3D landmarks/props, actor sprite overlays, and a deterministic NumPy audio composer. Generated source atlases stay auditable; cropped runtime outputs are checked into `assets/generated/approved/remaster/` and referenced by runtime scenes.

**Tech Stack:** Godot 4.7.1 Mobile renderer, GDScript, Codex imagegen, Python 3.13, Pillow, NumPy, FFmpeg/Vorbis.

---

### Task 1: Define remaster quality gates

**Files:**
- Create: `tests/tools/test_remaster_quality.py`
- Modify: `tests/unit/test_player_visual.gd`
- Modify: `tests/unit/test_enemy_state_machine.gd`
- Modify: `tests/integration/test_scrapyard_paths.gd`

**Step 1: Write the failing tests**

Assert that the remaster ground, six landmark cutouts, four player weapon sprites and five enemy sprites exist; image dimensions exceed their runtime minima; alpha cutouts contain both transparent and opaque pixels; hashes are distinct; the scrapyard scene references the presentation layer; actor scripts reference their sprite overlays; music has stereo difference, at least four occupied spectral bands and segment-to-segment RMS variation.

**Step 2: Run tests to verify failure**

Run: `python3 -m unittest tests/tools/test_remaster_quality.py -v`

Expected: FAIL because remaster assets and runtime references do not exist.

**Step 3: Add Godot reference assertions**

Require `RemasterEnvironment`, `RemasterSprite`, and weapon/enemy texture switching methods in the runtime scene tests.

**Step 4: Commit**

Run: `git add tests && git commit -m "test: define concept art remaster quality gates"`

### Task 2: Generate and process the map art

**Files:**
- Create: `assets/generated/approved/remaster/source/remaster_ground_map.png`
- Create: `assets/generated/approved/remaster/source/remaster_landmark_atlas.png`
- Create: `assets/generated/approved/remaster/source/remaster_prop_atlas.png`
- Create: `tools/assets/process_remaster_atlases.py`
- Create: `assets/generated/approved/remaster/environment/*.png`

**Step 1: Generate the ground map with imagegen**

Use the approved scrapyard key art as style reference. Generate a ground-only, orthographic 4:3 diffuse map with the approved road topology, sand, tire tracks, oil stains and scrap marks; no buildings, characters, labels or baked perspective shadows.

**Step 2: Generate landmark and prop atlases with imagegen**

Generate isolated, evenly spaced, high-isometric cutouts on flat chroma-key backgrounds. Landmark atlas: warehouse, water tower, clinic, garage, checkpoint gate, scrap pit crane. Prop atlas: wreck clusters, crates, barrels, fences, generators, lamps, pipes and dry plants.

**Step 3: Process the atlases**

Use Pillow to crop exact grid cells, remove chroma background with a soft matte, trim transparent borders, and write deterministic runtime PNGs. Do not upscale generated pixels.

**Step 4: Verify and commit**

Run: `python3 -m unittest tests/tools/test_remaster_quality.py -v`

Expected: environment image checks PASS; runtime reference checks still FAIL.

Run: `git add assets/generated/approved/remaster tools/assets/process_remaster_atlases.py && git commit -m "feat: add concept matched scrapyard art"`

### Task 3: Build the world presentation layer

**Files:**
- Create: `scenes/visual/remaster_environment.tscn`
- Create: `src/gameplay/visual/remaster_environment.gd`
- Modify: `scenes/maps/scrapyard/scrapyard.tscn`
- Modify: `src/gameplay/maps/scrapyard_controller.gd`
- Modify: `src/gameplay/characters/isometric_camera.gd`

**Step 1: Add failing runtime scene assertions**

Assert the scene contains one map-aligned ground visual, six named landmark sprites, at least twelve prop sprites and hides the legacy large greybox meshes while preserving collision nodes.

**Step 2: Implement the presentation scene**

Create world-anchored Sprite3D nodes using the processed art. Place landmarks at the layout POIs, sort by depth, add subtle local lights and attach prop clusters without changing navigation or collision.

**Step 3: Improve camera and atmosphere**

Increase the default orthographic view, add restrained fog and color correction, and keep click-ray projection consistent with the ground plane.

**Step 4: Verify and commit**

Run: `godot --headless --path . --script res://tests/run_all.gd`

Expected: all Godot suites PASS.

Run: `git add scenes src tests && git commit -m "feat: rebuild scrapyard presentation from concept art"`

### Task 4: Replace actor visuals

**Files:**
- Create: `assets/generated/approved/remaster/source/remaster_player_atlas.png`
- Create: `assets/generated/approved/remaster/source/remaster_enemy_atlas.png`
- Create: `assets/generated/approved/remaster/characters/*.png`
- Create: `src/gameplay/visual/actor_sprite_presenter.gd`
- Modify: `scenes/characters/player/player.tscn`
- Modify: `scenes/characters/enemies/enemy_base.tscn`
- Modify: `src/gameplay/characters/player_motor.gd`
- Modify: `src/gameplay/ai/enemy_brain.gd`

**Step 1: Generate the character atlases**

Use imagegen with the approved player/base key art as style reference. Create four full-body player weapon poses and five distinct full-body enemy silhouettes on flat chroma-key backgrounds.

**Step 2: Process and test alpha cutouts**

Crop and matte the atlases. Verify minimum dimensions, transparent corners and unique hashes.

**Step 3: Add runtime sprite presenters**

Overlay the new Sprite3D art, hide legacy near meshes, switch player textures on weapon selection, select enemy texture by prototype, and drive movement/fire/hit/death feedback without modifying collision or combat state.

**Step 4: Verify and commit**

Run: `godot --headless --path . --script res://tests/run_all.gd`

Expected: all suites PASS and actor reference assertions PASS.

Run: `git add assets scenes src tests && git commit -m "feat: add detailed 2d5 actor presentation"`

### Task 5: Compose full multi-layer music

**Files:**
- Create: `tools/assets/compose_remaster_music.py`
- Replace: `assets/generated/approved/audio/music/bgm_base_loop.ogg`
- Replace: `assets/generated/approved/audio/music/bgm_raid_explore_loop.ogg`
- Replace: `assets/generated/approved/audio/music/bgm_raid_combat_layer.ogg`

**Step 1: Keep the spectral tests failing**

Confirm the existing sine-drone files fail stereo-difference, occupied-band and section-variation assertions.

**Step 2: Implement the deterministic composer**

Use NumPy oscillators, harmonic instruments, ADSR envelopes, pitched percussion, filtered noise, stereo placement and short feedback reverb. Arrange separate base, exploration and combat structures with loop-safe bar boundaries. Normalize to a conservative peak and encode with FFmpeg Vorbis.

**Step 3: Render and verify**

Run: `python3 tools/assets/compose_remaster_music.py`

Run: `python3 -m unittest tests/tools/test_remaster_quality.py -v`

Expected: all image, runtime-reference and music-complexity checks PASS.

**Step 4: Commit**

Run: `git add tools/assets/compose_remaster_music.py assets/generated/approved/audio/music && git commit -m "feat: replace prototype tones with layered score"`

### Task 6: Rebuild audit records and capture game evidence

**Files:**
- Modify: `assets/manifests/asset_manifest.yaml`
- Modify: `assets/generated/approved/asset_index.json`
- Modify: `assets/generated/approved/review/asset_review.json`
- Create: `assets/generated/approved/review/remaster_overview.png`
- Modify: `tools/testing/capture_scrapyard_review.gd`

**Step 1: Update provenance**

Record imagegen job IDs/prompts for source images, local crop/matte derivation for runtime cutouts, and deterministic composer provenance for music. Recalculate hashes, dimensions, durations and file sizes.

**Step 2: Capture actual runtime views**

Capture an overview showing the concept-map relationship and a gameplay view showing actor scale, landmark density and HUD. Do not use source key art as review evidence.

**Step 3: Run complete verification**

Run sequentially:

```bash
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/run_all.gd
godot --headless --path . --script res://tools/content/validate_content.gd -- --release
python3 -m unittest discover -s tests/tools -p 'test_*.py' -v
python3 tools/assets/pipeline.py validate --release
godot --headless --path . --script res://tools/testing/run_first_sortie_simulation.gd
```

Expected: imports cleanly, Godot and Python suites PASS, manifest is valid, and ten live-input runs conclude without stuck points.

**Step 4: Review and commit**

Use the code-reviewer skill, resolve all valid findings, re-run verification, then commit:

`git commit -m "feat: complete concept art presentation remaster"`

