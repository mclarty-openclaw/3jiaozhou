# Combat Readability And Clinic Beacon Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Make every ranged shot readable, confirm player hits, warn about hostile fire, and make the clinic entrance unmistakable.

**Architecture:** Keep hitscan and authoritative damage unchanged. Derive a short-lived presentation event from the accepted authority result, render it through the existing `GameplayVfx` scene, and route hit/incoming feedback through the existing HUD presenter. Build the clinic beacon as children of the real exterior portal so the visual marker and interaction point cannot drift apart.

**Tech Stack:** Godot 4.7.1, GDScript, `.tscn` resources, existing headless test harness.

---

### Task 1: Specify combat feedback and entrance alignment

**Files:**
- Create: `tests/integration/test_combat_readability.gd`
- Modify: `tests/run_all.gd`
- Modify: `tests/integration/test_clinic_interior.gd`

**Step 1: Write the failing tests**

- Require `GameplayVfx.describe_tracer()` to return a finite segment with midpoint, length, hostile/friendly color, and hit state.
- Require the VFX instance to spawn distinct friendly and hostile tracer nodes.
- Require the HUD to expose hit confirmation and incoming-fire feedback.
- Require player and enemy attack paths to publish accepted shots to the VFX group.
- Require the clinic portal to own a pulsing cross, ground marker, arrow, light, and `诊所入口 · E 进入` label at the exact portal origin.

**Step 2: Run tests to verify RED**

Run: `Godot --headless --path . --script res://tests/run_all.gd`

Expected: failures for the missing tracer API, HUD feedback, attack publication, and entrance beacon nodes.

### Task 2: Render friendly and hostile shot trajectories

**Files:**
- Modify: `src/gameplay/vfx/gameplay_vfx.gd`
- Modify: `src/gameplay/characters/player_motor.gd`
- Modify: `src/gameplay/ai/enemy_brain.gd`

**Step 1: Implement the minimum tracer renderer**

- Add `show_shot(origin, end, hostile, confirmed_hit)` to build an emissive segment, bright core, and endpoint flash.
- Use yellow/white for player fire and red/orange for hostile fire; name spawned nodes by allegiance for runtime audit.
- Auto-free the whole effect after a short, readable lifetime.

**Step 2: Publish authoritative shot results**

- For each accepted player/enemy ranged shot, use the `shot_fired.direction` and first `hit_resolved.position`; otherwise extend to effective range.
- Keep damage, spread, cadence, and collision queries unchanged.
- Preserve the existing muzzle particle/audio calls.

**Step 3: Run focused and complete tests**

Expected: the new combat suite passes and no existing combat test regresses.

### Task 3: Add hit and incoming-fire HUD feedback

**Files:**
- Modify: `scenes/ui/hud.tscn`
- Modify: `src/ui/hud_presenter.gd`
- Modify: `src/gameplay/characters/player_motor.gd`
- Modify: `src/gameplay/maps/scrapyard_controller.gd`

**Step 1: Add presentation nodes**

- Add a centered four-corner hit marker and a full-screen red damage vignette/status label.
- Add `show_hit_confirmation()` and `show_incoming_fire()` with bounded hold times.

**Step 2: Wire gameplay signals**

- Emit hit confirmation only when an authoritative `hit_resolved` event exists.
- On every accepted enemy ranged shot, show a hostile direction warning, including misses.
- Retain higher-priority actual-damage direction feedback.

**Step 3: Verify**

Expected: a confirmed player hit flashes the hit marker; hostile shots and damage remain distinguishable.

### Task 4: Make the clinic entrance unmistakable

**Files:**
- Modify: `scenes/maps/scrapyard/scrapyard.tscn`
- Modify: `src/gameplay/interaction/building_portal.gd`
- Modify: `tests/integration/test_clinic_interior.gd`

**Step 1: Add portal-owned beacon geometry**

- Add an emissive green cross above the door, a ground ring, a forward arrow, `诊所入口 · E 进入`, and a green light.
- Keep all beacon elements beneath `ClinicExteriorPortal` at local origin.

**Step 2: Add a subtle pulse**

- Pulse the marker scale/emission visibility while the exterior entrance is usable.
- Do not animate or display the same beacon for interior exit portals.

**Step 3: Verify alignment**

Expected: the scene test proves the beacon root and interaction portal have the same world origin.

### Task 5: Runtime audit, visual QA, and integration

**Files:**
- Create: `tools/testing/audit_combat_readability.gd`
- Create: `tools/testing/capture_combat_readability_review.gd`
- Create: `assets/generated/approved/review/combat_readability_runtime.png`

**Step 1: Run the runtime audit**

- Instantiate the real scrapyard, force friendly and hostile accepted shots, and assert tracer/HUD/beacon state.

**Step 2: Capture the actual game view**

- Frame the player, enemy, both tracer colors, hit feedback, and clinic beacon in one gameplay screenshot.

**Step 3: Run release checks**

Run the full Godot suite, click-combat verification, movement/shooting/AI audit, clinic audit, content validation, and Python asset tests.

**Step 4: Review and integrate**

- Review only the feature diff, fix concrete findings, commit, merge to `main`, and rerun the full suite from the main workspace.
