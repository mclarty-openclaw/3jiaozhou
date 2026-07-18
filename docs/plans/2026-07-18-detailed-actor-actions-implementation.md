# Detailed Actor Actions Implementation Plan

> **For Codex:** implement each task test-first and keep the visible sprite as the source of truth for action evidence.

**Goal:** Add true multi-frame eight-direction locomotion and visible combat actions for every player weapon and enemy prototype.

**Architecture:** Extend `ActorSpritePresenter` into a small priority-based frame player. Player and enemy controllers only report motion and authoritative action events. Generate auditable ImageGen atlases, then crop/key them through the existing Pillow pipeline.

**Tech Stack:** Godot 4.7.1, GDScript, Codex ImageGen, Python 3.13, Pillow, NumPy, OpenCV, unittest.

### Task 1: Define failing animation contracts

- Modify `tests/tools/test_remaster_quality.py` to require four action cutouts for every actor and direction.
- Modify player/enemy unit suites to require motion/action presenter APIs and controller triggers.
- Add a static guard proving the enemy controller performs one `move_and_slide()` per movement branch.
- Run the focused tests and retain the expected failures.

### Task 2: Generate and process action art

- Generate authored locomotion, opposite-stride, attack/recoil and reload/follow-through atlases for each actor key, using the approved directional atlas as identity reference.
- Extend `tools/assets/process_remaster_atlases.py` with connected-subject extraction, green-key cleanup, locomotion scale matching and provenance recording.
- Run the remaster quality suite and visually inspect representative player, ranged enemy and hound contact sheets.

### Task 3: Implement the visible action player

- Add cached frame resolution, locomotion timing, action priority and deterministic inspection APIs to `ActorSpritePresenter`.
- Keep directional hysteresis and remove the old moving bob as the primary locomotion cue.
- Run presenter-focused Godot tests.

### Task 4: Wire player and enemy events

- Report player/enemy motion every physics frame.
- Trigger visible fire, reload, melee, hit and death states only after the corresponding authoritative result succeeds.
- Keep the enemy controller to one physics movement step and one weapon-clock advance per frame.
- Run player, enemy, fire-flow and click-combat tests.

### Task 5: Runtime evidence and release regression

- Add a headless audit that samples actual visible frame paths during motion, fire, reload, melee, hit and death.
- Capture a runtime review image showing representative actions.
- Run editor import, all Godot/Python suites, content/manifest validation, click combat, movement/shooting/AI audit and ten first-sortie simulations.
- Review the final diff, commit, and merge the branch into the current project without touching user-owned untracked documents.
