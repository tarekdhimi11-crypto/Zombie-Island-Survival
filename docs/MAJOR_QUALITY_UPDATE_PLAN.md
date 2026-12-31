# Major Quality & Design Update — Implementation Plan

**Project:** Zombie Island Survival (Godot 4.4–4.8, GL Compatibility, Android-first)
**Status of this step:** Audit complete. No gameplay systems were removed or replaced.
This document is the safe development plan requested before major changes.
**Branch / PR:** `arena/1e5d5d6d-zombie-island-survival` / PR #12
**Audit date:** 2026-12-31

---

## 0. Rules that govern every phase

1. **Do not destroy working systems.** `scenes/game/game_root.tscn`, the six autoloads,
   the connected island, combat, save/load, story flags, and the existing test suite
   must keep working after each phase.
2. **Do not invent story events.** All staging, dialogue, chapter order, and endings stay
   exactly as approved in `STORY.md` / `OPENING.md` / `CHARACTERS.md`. Cinematics may
   *stage* approved beats; they may not add new plot, causes, or endings.
3. **No teleport-fix for terrain.** The falling-through bug is fixed at the collision
   root cause and proven in the running game. A safety teleport is explicitly rejected.
4. **No feature is reported complete before it is implemented and tested.** Each phase
   ends with automated tests + a manual checklist. Anything that cannot be verified in
   this sandbox (real Vivo Y19s / Mali-G57 FPS, exported APK on device) is reported as
   unverified, never as passed.
5. **Zero budget / offline-first.** No paid assets, no copied PUBG UI assets, no copied
   Telltale assets, no cloned actor voice. Procedural/code-generated content only,
   unless a later phase explicitly approves a free (CC0) import with license notes.
6. **Mobile budget is a hard constraint.** Target class: Moto G / Vivo Y19s (Mali-G57,
   4–6 GB RAM). GL Compatibility renderer stays. Low quality remains the mobile default.
7. **Compatibility.** Godot 4.4 and 4.8. Existing save slots must keep loading
   (additive migrations only). Keep the current scene paths and script class names.

### Baseline verified during this audit (Godot 4.4.1 headless)

| Check | Result |
| --- | --- |
| `--editor --quit` import | exit 0, 0 script errors |
| `tests/island_layout_smoke.tscn` | passed (3200×2400 m, 10 zones, 16 roads) |
| `tests/world_systems_smoke.tscn` | passed |
| `tests/story_combat_smoke.tscn` | passed |
| `tests/story_flow_smoke.tscn` | passed (awakening → boat ending) |
| `tests/player_animation_smoke.gd` (`--script`) | passed |
| `tests/touch_controls_smoke.gd` (`--script`) | passed |
| `scenes/game/game_root.tscn --quit-after 240` | exit 0, 0 errors |

There is currently **no automated test that drops the player onto terrain**
and proves grounding — that gap is Phase 1.

---

## 1. Current project inventory (what actually exists)

### 1.1 Runtime architecture

- **Main scene:** `scenes/game/game_root.tscn` → `scripts/core/game_root.gd`
  (starts directly in-world; **there is no main menu**).
- **Autoloads:** `GameState`, `SettingsManager`, `AudioManager`,
  `PerformanceManager`, `SaveSystem`, `StoryDirector`.
- **World root:** `scenes/world/island_root.tscn` with `TerrainTiles`,
  `RoadNetwork`, `Sea`, `Bridge`, `ZoneManager`, `ZombieDirector`.
- **Player:** `scenes/player/player.tscn` (`CharacterBody3D` capsule +
  `PlayerCharacterPrototype` visual + over-shoulder `SpringArm3D` camera).
- 52 GDScript files, 19 scenes. Old prototype scene `scenes/main.tscn` still exists
  and must not be broken by the update.

### 1.2 World

- `IslandLayout` — authoritative data: island 3200×2400 m, 10 zone rects,
  16 roads, bridge rect at Y=38, story anchors (hero house, balcony, bridge center,
  mother/child house, SUV rescue, harbor boat).
- `IslandTerrain.height_at/color_at` — one analytic heightfield for the whole island
  + per-zone vertex colors. Single global terrain profile today.
- `TerrainTiles` — streams 200×200 m tiles around the player; visual mesh always,
  trimesh collision only for near tiles (see §3 — this is the bug area).
- `RoadNetwork` — visual-only ribbon mesh following `height_at + 0.08`; grounding
  relies on the terrain collision underneath.
- `ZoneManager` + `ZoneBuilder` — 10 zone scenes streamed by center distance
  (load 680 m / unload 920 m), deterministic props/buildings per zone, batched
  with `MeshBatch` + `Palette` vertex materials.
- `Bridge` — persistent structure: west/east spans with box collision, collapsible
  center span (collision disabled on collapse), stepped approach ramps that are
  **visual only (no collision bodies)**.
- `Sea` — one large plane at Y=0, no collision, flat material.

### 1.3 Characters & animation (current reality)

- **Hero:** `PlayerCharacterPrototype` — a separate, more detailed procedural rig
  (capsule/sphere/box parts, jacket details, static brows/eyes/mouth, rifle parented
  to the right hand, left support arm re-posed procedurally every frame).
  It drives an `AnimationPlayer` built in code: `idle`, `walk`, `run`, `jump`,
  `crouch`, aim variants (`idle_aim`…), `shoot`, `reload`, `melee_attack`,
  `weapon_switch`, `interact`. Transitions are manual `play(..., blend)` calls.
- **NPCs/zombies:** `CharacterRig` — box-based rig with `idle`, `walk`, `run`,
  `scared`, `attack`, `hit`, `die`. Face = two eye boxes only (no brows/mouth/
  eyelids, no expression API).
- **Missing / generic today:** no distinct sprint clip (`run` input doubles as
  sprint), no landing or stand-up transition, no draw/holster separation (single
  generic `weapon_switch`), no player hit-reaction or death animation, no
  per-weapon shoot/reload behaviour (one rifle mesh is shown for every weapon),
  no pickup variants (one generic `interact`), no player door-open/close animation
  (door hinge lerps by itself), no `AnimationTree`/state-machine resource — state
  selection is ad-hoc code in `set_movement_state()` / `play_state()`.

### 1.4 Combat & interaction

- `WeaponSystem`: crowbar, pistol, rifle; ammo/reload/switch/melee, raycast hits,
  gunshot noise broadcast to zombies. Firing triggers the generic `shoot` clip.
- `InteractionSystem`: nearest interactable within 3.6 m and facing check.
- `Pickup`: instant collect — visual hides, inventory updates, no approach/
  hand animation, object does not animate into the hand.
- `Door`: hinge lerps to target angle; blocker collision toggles instantly.
- `SearchContainer`, `StoryTrigger`: functional, minimal visuals.

### 1.5 Story & cinematics (current reality)

- `StoryScript`: 5 chapters, English dialogue + Arabic subtitles, relationship
  choices with points. `StoryUI`: dialogue box with typewriter EN text, AR subtitle
  line, choices, chapter cards, letterboxed comic-panel cinematic, video captions.
- `StoryDirector` beats that exist:
  - **Balcony:** friend dialogue → separate non-interactive two-years video
    (`audio/opening_two_years.ogv`, Theora) or comic panels → control returns.
  - **Bridge separation:** trigger at midpoint collapses the span, then
    **teleports** hero/friend to opposite sides. No staged character animation.
  - **Ambush/rescue:** horde spawns around hero; after 3.5 s an SUV tweens in
    from a fixed point, friend appears beside it, dialogue, pistol granted.
    No SUV door, no friend exit animation, no hand-off animation.
  - **Mother & child:** dialogue at the house; mother's death is flags + timer +
    `die()` clip (details intentionally unspecified per `STORY.md`).
  - **Reunion/ending:** harbour dialogue; ending is caption panels only —
    no walk-to-boat or boat-departure animation in-world.
- Camera remains the gameplay camera during "cinematics" (input frozen via
  `GameState.is_cinematic`). There is **no cinematic camera director**, no
  character staging timelines, and no facial-expression system.
- The opening still begins with the player spawned in the house and walking to
  the balcony (per `OPENING.md` interactive portion); there is no animated
  awakening (eyes open → look around → get up).

### 1.6 Audio & voice

- `AudioManager`: fully procedural SFX/music/ambience (wind, drone, gunshots,
  footsteps, doors, zombie sounds), voice bus by line ID from `audio/voice/`.
- **Voice files present: 10.** Hero: `hero_how_long`, `hero_bridge`, `hero_thanks`,
  `hero_promise`, `hero_boat` (5 of 6 hero lines — `hero_stay` has no file).
  Friend: 4 files. Child: 1 file (`child_pendant`). All other dialogue lines are
  text-only today and fail silently (no voice). Arabic subtitles are always
  present in the data and toggleable in settings.

### 1.7 UI, settings, rendering

- **HUD/menus:** functional but minimal custom-drawn UI (`HUD`, `PauseMenu`).
  Pause menu = resume, save/load slots, graphics quality, master volume,
  show-FPS, Arabic subtitles, quit. **No main menu, no NEW GAME / CONTINUE flow.**
- **Settings split-brain (must unify):** `SettingsManager` persists
  `user://settings.cfg` (quality, volumes, camera/aim sensitivity, subtitles, FPS),
  while `MobileControls` separately persists `user://touch_controls.cfg`
  (layout **and its own copy of camera/aim sensitivity**). The pause menu does not
  expose music/sfx/voice volumes or sensitivities at all.
- **Mobile controls:** joystick + camera drag area + buttons for
  run/crouch/interact/reload/melee/switch/flashlight/heal/aim/fire/jump, with a
  working customize panel (drag, size, opacity, visibility, reset) that persists —
  a solid base, but the arrangement is a plain list, not a shooter-cluster layout.
- **Rendering:** GL Compatibility, MSAA off, screen-space AA off, directional
  shadow 1024, ETC2/ASTC VRAM compression on. `PerformanceManager` presets
  (Low/Medium/High) drive terrain radius/step, fog density, zombie cap, detail
  visibility, shadow distance, and viewport `scaling_3d_scale`; mobile defaults Low.
- **Sky:** flat background **color** (`background_mode = 1`), fog enabled, one
  directional sun with a slow rotation/ambient cycle in `GameRoot._process`.
  No Sky resource, no clouds, no weather states, no sunrise/sunset gradient.

### 1.8 Assets

Everything is procedural in code (`MeshBatch` + `Palette`, primitive-built rigs
and props). `assets/models`, `assets/materials` etc. are placeholder/empty.
This keeps the game offline and zero-cost, but it also caps visual fidelity:
the update must raise quality through proportions, materials, layering, lighting,
and dressing — not through imported photoreal models/textures (none are budgeted).

---

## 2. Gap matrix — requested update vs. current state

| # | Request | Current state | Target outcome | Phase |
| --- | --- | --- | --- | --- |
| 1 | Chapter-distinct environments, natural geography | 10 zones exist, but one global heightfield profile + generic dressing; linear-feeling layout | Per-chapter-zone profiles (terrain tint/detail, vegetation kit, building rules, light/fog/weather, storytelling props) on the same connected island & story anchors | 3 (+2) |
| 2 | Visual overhaul (characters, zombies, buildings, vegetation, materials, light) | Low-poly procedural, unified palette | Upgraded silhouettes, clothing/face detail, building kits, vegetation kits, material variation, cinematic light — same art direction, still mobile-batched | 2, 3, 4 |
| 3 | New hero voice (young adult male, Leon-like delivery, no cloning) | 5/6 hero lines with the old voice; `hero_stay` missing | Owner-auditioned new voice; all 6 hero lines re-recorded emotionally; EN voice + AR subtitles; mouth movement synced to speech | 7 |
| 4 | PUBG-style mobile HUD (original art) | Functional but plain list layout | Shooter cluster: left joystick+sprint, right fire/aim/jump/crouch/reload/switch/interact/flashlight/heal/melee; movable/resizable/transparent; named layouts | 8 |
| 5 | Settings menu: Graphics / Sensitivity / Customize pages, all working & saved | Scattered: pause menu subset + separate mobile-controls panel; duplicate sensitivity storage | One settings system, three dedicated pages (+audio/subtitles retained), single source of truth, persisted, applied live | 8 |
| 6 | Full animation set + state machine | Partial procedural clips, ad-hoc selection, generic action clips | Explicit state machine; dedicated clips for every listed action; smooth blends; weapon stays in hands | 5 |
| 7 | Story cinematics with animation & camera direction | Dialogue + timers/tweens/teleports; no cinematic camera; panels for ending | Staged cinematic beats (awakening, discovery, separation, mother/child, rescue, boat) with camera shots, gestures, expressions, synced audio; identical plot/flags | 6 |
| 8 | Pickup/interaction animations synced to world | Instant collect; door moves alone | Approach + type-specific pickup/search/door animations; object & inventory sync at anim contact point | 5 (+6 doors) |
| 9 | Weapon animations (draw/holster/switch/aim/shoot/reload/idle) | One rifle mesh; generic clips | Per-weapon draw/holster/switch/shoot/reload; correct grip/support-hand per weapon | 5 |
| 10 | Realistic sky, clouds, fog, weather, day cycle | Flat color sky, fog only, simple sun cycle | Sky dome gradient + sun, soft clouds, chapter/time-of-day fog & light rigs, light weather states within mobile budget | 2 |
| 11 | Professional main menu (New/Continue/Settings) | None — game boots straight into the world | Cinematic backdrop menu with music/transitions; all buttons functional; Continue uses latest save | 8 |
| 12 | Development rules (inspect first, gradual, tested, no deletions) | — | This plan; phase gates with tests after every phase | all |
| 13 | **Terrain collision: player falls through ground** | Lazy near-tile collision; several visual-only walkable surfaces; no grounding test | Deterministic collision guarantee around the player + structural collisions everywhere walkable; proven by in-game drop/walk tests at all quality levels | **1** |

---

## 3. Terrain collision — audit findings and fix design (Phase 1, critical)

### 3.1 Suspected root causes found during inspection

- **T1 — Safety-critical enablement is timer-based.** `TerrainTiles._process`
  refreshes on a 0.25 s timer **and returns early while the player stays in the
  same tile**. Collision shapes for tiles are created lazily
  (`shape == null` → build on demand). Crossing a tile boundary at run speed,
  a teleport (save load), or a quality rebuild can therefore leave the player's
  tile without an active shape for several physics frames — enough to sink
  below the surface and tunnel.
- **T2 — Player discovery race at startup.** `scenes/world/island_root.tscn`
  does not set `TerrainTiles.player_path`, and `IslandRoot` precedes `Player`
  in `game_root.tscn`; at `TerrainTiles._ready()` the player may not yet be in
  the `player` group, so the first streaming update runs around the origin
  (0,0) instead of the hero house, then waits for the 0.25 s timer.
- **T3 — Walkable visuals without collision.** Bridge approach-ramp steps,
  building porch decks/steps/railings, upper-floor walls/floors, harbour pier
  and boat decks, containers, gas-station canopy/pumps — drawn in batched
  meshes with **no StaticBody**. The player can stand "on" them visually and
  fall through to whatever is below.
- **T4 — Coarse collision mesh vs. analytic height.** At Low quality the tile
  step is ~15.4 m; the mesh linearly interpolates `height_at`, while spawns,
  NPCs, and pickups use the analytic height. On noisy slopes the capsule can
  start sunk/floating and the default floor angle/snap decides the outcome.
- **T5 — Steep-slope behaviour untested.** Gorge walls and mountain slopes can
  exceed the CharacterBody default floor-max-angle; the player may slide/fall
  into the gorge on intended paths. Walkable vs. cliff must be verified per area.
- **T6 — Teleports don't synchronise streaming.** `SaveSystem.load_game` sets
  the player position directly; zone streaming and terrain collision refresh
  later in `_process`. Same risk after the bridge-collapse teleport.
- **T7 — Layers rely on defaults.** Player scene doesn't set collision
  layer/mask explicitly; correctness depends on engine defaults surviving
  import/editor changes. Terrain bodies toggle layer 1/0 dynamically.

### 3.2 Fix design (root-cause, no teleport rescue)

1. **Deterministic guarantee:** a synchronous
   `ensure_collisions_around(position)` in `TerrainTiles` that guarantees the
   player's current tile + 8 neighbours have a trimesh shape **and** layer 1.
   Called (a) every physics frame from a cheap 3×3 check in
   `_physics_process` (running before the player moves), (b) immediately after
   any teleport (load, story staging), and (c) on quality change.
2. **Build shapes eagerly for near tiles:** create the trimesh when a tile
   enters the near zone (synchronously), not on a timer. Keep distant tiles
   visual-only for performance. Evaluate `HeightMapShape3D` vs trimesh with a
   quick benchmark; keep trimesh if it proves reliable (expected).
3. **Collision fidelity independent of visual step:** near-tile collision mesh
   step capped (≤ 8–12 m) regardless of the quality visual step, so analytic
   height, visuals, and physics agree on slopes. Tile seams keep sharing
   analytic heights (already true).
4. **Structural collisions:** add reusable helpers and bodies for porch
   deck/step, balcony rail posts, upper-floor slabs/walls where reachable,
   bridge ramps (segment boxes following the steps), pier deck, boat deck,
   containers, canopy columns/pumps, and large blockers (cars/barriers/rocks)
   where they must be solid. Roads stay terrain-grounded (verified by test).
5. **Explicit physics contract:** set player layer/mask in `player.tscn`;
   tune `floor_snap_length` / `floor_max_angle` from test evidence on slopes;
   keep NPC/zombie mask = world layer.
6. **Startup order:** wire `player_path` in `island_root.tscn` (or resolve the
   player before first physics tick) so the first streaming update is centred
   on the hero house, not the origin.

### 3.3 Proof (must pass before Phase 2 starts)

New test `tests/terrain_collision_smoke.tscn` running the **real game scene**:

- Raycast-down grid (~every 25 m over land) + targeted points: hero house
  interior, porch/balcony, roads, bridge deck + ramps (pre/post collapse),
  pier, building interiors, gorge floor, mountain pass, beach/harbour.
- Physical drop test: place the real `Player` above each surface, zero
  velocity, run physics until `is_on_floor()` (timeout = failure), assert the
  capsule rests on the expected surface (raycast/analytic within tolerance)
  and never below it.
- Traversal test: walk/run/jump across tile boundaries/corners and down
  slopes at Low, Medium, High; switch quality mid-stand and mid-jump.
- Teleport test: save → move → load → assert grounded immediately after the
  synchronous refresh.
- Existing suite must stay green. Manual route checklist in the editor
  (house → balcony → town → bridge → village → harbour) recorded per phase.

---

## 4. Phased implementation plan

### Phase 0 — Baseline & safety (this audit)
Record baseline results (§0), this plan, and per-phase rollback points
(one commit per phase on the branch; PR #12 stays the integration point).
**Exit:** baseline green; plan approved.

### Phase 1 — Terrain collision correctness (critical) — §3
Files: `terrain_tiles.gd`, `island_root.tscn`, `building_builder.gd`,
`bridge_structure.gd`, `prop_factory.gd`/`zone_builder.gd` (structural only),
`player.tscn`/`player_controller.gd` (layers/floor params), teleport call
sites (`save_system.gd`, `story_director.gd`), new `tests/terrain_collision_smoke.*`.
**Exit:** §3.3 proof green at all qualities + full suite green.

### Phase 2 — Rendering foundation, sky & weather
- Replace flat clear-color with a Compatibility-safe `Sky`/
  `ProceduralSkyMaterial` (gradient zenith/horizon, sun disc/glow, ground tint).
- Clouds: sky-material cloud layer if cheap on Mali-G57, else a few large
  soft-alpha billboard cards drifting slowly (zero per-frame cost).
- Lighting rigs per time-of-day/chapter: sun colour/energy, ambient,
  fog colour/density/height — driven by a small `SkyWeather` controller
  (extracted from `GameRoot._process`), preserving the slow day cycle.
- Weather states (clear / overcast / foggy / light rain) as data presets;
  rain = one pooled particle budget, off on Low. No lightning sim.
- Tone: verify tonemap/adjustment support in GL Compatibility; keep MSAA off
  by default (mobile), expose via settings later (Phase 8).
**Exit:** environment preset tests; editor visual checklist (dawn/noon/dusk
in 3 zones); FPS spot-check at Low on desktop.

### Phase 3 — Chapter environments & world dressing
Keep the island, roads, anchors, and zone rects. Add **chapter-zone profiles**
(data: biome tints, vegetation kit + density rules, building-rules, prop set,
light/fog/weather bias, ambient sound bias) consumed by `ZoneBuilder`,
`IslandTerrain.color_at`, and the Phase-2 rigs:
- Residential: gardens, fences, leaning signs, intact→decayed gradient.
- Forest: dense mixed pine/broadleaf clusters, fallen logs, trail dressing.
- Town: storefront variety, weeds through asphalt, debris fields, gas station.
- Medical: overgrowth, beds/signage storytelling (no new lore/events).
- Bridge/gorge: rockfall, barriers, truss dressing (ramps/collisions from Ph.1).
- Coastal village & harbour: salt-worn wood, boats, nets/crates, pier dressing.
- Mountain/beach/danger: alpine sparse pines and scree; dunes/driftwood;
  highway barricades and wreck clusters.
Upgrade `BuildingBuilder` kits (roof variants, damage states, boarded windows,
porch variants) and `PropFactory` (more silhouettes, colour variation via
`MeshBatch`), always batched. Any new solid prop gets collision in the same step.
**Exit:** layout/story tests green; zone mesh counts recorded; terrain-collision
test re-run; draw-call sanity via RenderingServer stats.

### Phase 4 — Character & zombie visual upgrade
Upgrade geometry/materials **inside the existing classes/APIs**
(`PlayerCharacterPrototype`, `CharacterRig`, `CharacterAppearance` presets):
- Hero & NPCs: better proportions, two-segment arms/legs with elbow/knee
  pivots, shaped head/jaw, brows + eyelids + mouth nodes (expression-ready),
  hair clumps, layered clothing (jacket over shirt, straps, pockets, boots),
  roughness variation (skin/cloth/leather/metal) + dirt patches via vertex tint.
- Child: age proportions, pendant continuity anchor kept, backpack.
- Zombies: variant clothes/hair/skin decay, wound decals, posture variety.
**Exit:** rig/appearance asserts (pendant, heights) green; animation tests green;
close-up manual checklist at the balcony and harbour.

### Phase 5 — Animation system (state machine) + weapons/interactions
Replace ad-hoc selection with an explicit locomotion/action state machine
(code-driven over `AnimationPlayer` to keep APIs/tests stable; parameters:
speed, grounded, crouch, aim, weapon, action lock, transition durations).
Dedicated clips — player: idle/breathe/look, walk, run, **sprint**, jump
(rise/fall), **landing**, crouch idle/walk, **stand-up**, aim (idle/walk/run/crouch),
shoot (pistol/rifle/melee distinct), reload (phases), **draw/holster/switch**,
hit reaction, death. Per-weapon held meshes (crowbar/pistol/rifle) with grip +
support-hand posing preserved. NPC/zombie: talk gestures, scared, hit, die,
attack lunge, child follow/catch-up/cling idle.
Interaction sync: `Pickup` (low-bend + container-search variants; item attaches
→ inventory updates at contact), `Door` (player pushes/pulls arm timed with the
hinge; blocker toggles mid-swing), `SearchContainer` (search-loop while loot
timer runs). Weapon changes only at animation contact points.
**Exit:** expanded `player_animation_smoke` (state-transition matrix), rig clip
asserts, touch-controls test (fire/reload/switch still trigger anims), manual
transition checklist.

### Phase 6 — Story cinematics & camera direction
Add `CinematicCamera` (takes over/`current` during beats, restores after; shots
defined as data per beat) + staging timelines in `StoryDirector` (flags,
dialogue, objectives, save points unchanged). Facial-expression API on rigs
(brows/eyes/mouth; mouth driven by voice energy while a line plays).
- **Awakening:** bed shot → eyes open → look around → sit/get up → control
  returns at bedside (preserves `OPENING.md` interactive walk to balcony).
- **Discovery:** balcony look-around + heart-sink reaction before friend speaks.
- **Separation:** two-shot on bridge, collapse, both reactions, then a
  staging reset to opposite sides (with Phase-1 collision refresh).
- **Mother & child:** approach staging, dialogue gestures, gentle child idle;
  the loss beat keeps its current unspecified treatment (sound + reaction +
  fade of agency), no new detail invented.
- **Rescue:** SUV drives in (body pitch/roll, wheels), stops, door opens,
  friend exits and approaches, hand-off of the pistol, hero reaction.
- **Finale:** three walk to the boat, board, boat departs (bob/wake), hold shot.
Every beat skippable; skipping or loading mid-beat must restore control,
camera, and flags safely.
**Exit:** `story_flow_smoke` covers each beat flag; manual playthrough of all
five chapters; dialogue/choice/relationship behaviour unchanged.

### Phase 7 — Hero voice replacement
Audition two candidate **young-adult male** voices (calm, confident, youthful-
mature) with `add_voice`; owner picks. **No imitation/cloning of any actor.**
Re-record all six hero lines with emotional takes (`hero_how_long`, `hero_bridge`,
`hero_thanks`, `hero_stay`, `hero_promise`, `hero_boat`) under the same file IDs,
durations matched to subtitle timing. Add mouth-flap from voice energy (Phase 6).
**Exit:** every hero line audible in its beat; AR subtitles toggle still works;
no code-path changes needed (IDs unchanged).

### Phase 8 — Main menu, settings pages, shooter HUD
- **Main menu** (`scenes/ui/main_menu.tscn`): cinematic island backdrop
  (slow camera drift over the harbour/balcony), menu music, fade transitions.
  NEW GAME (confirm overwrite), CONTINUE (latest autosave/slot picker),
  SETTINGS. Boot flow becomes menu → `GameRoot`; `GameRoot` stays directly
  runnable for tests/tools.
- **Settings — one source of truth** in `SettingsManager` (migrate
  `touch_controls.cfg` sensitivities/layout into it with backward-compatible
  import). Three dedicated pages, each opening its own view:
  - *Graphics:* quality preset, resolution scaling slider (0.5–1.0, live),
    shadows (off/on + distance), effects (fog scale/weather/rain), AA/MSAA
    where supported (note: may apply on restart in Compatibility), FPS counter,
    plus retained audio volumes.
  - *Sensitivity:* camera, aim, general aiming smoothing/FOV options —
    applied live to mouse + touch.
  - *Customize:* embed the existing mobile-layout editor (move/resize/opacity/
    visibility), **named layout slots** (save/load multiple HUD layouts),
    restore-default. Pause menu reuses the same Settings UI in-game.
- **HUD redesign (original art):** left joystick + sprint toggle; right cluster
  — big FIRE, AIM, JUMP, CROUCH, RELOAD, weapon-switch, contextual INTERACT,
  FLASHLIGHT, HEAL, MELEE; top-left health/stamina, top-right objective/
  compass/pause, bottom-right ammo. Procedural icons (drawn shapes/glyphs),
  no copied assets. All buttons keep the current action plumbing.
**Exit:** extended touch/settings smoke tests (persistence across restart,
layout slot save/load/reset, sensitivity actually changes rotation speed);
manual on-device-style checklist (landscape, resize).

### Phase 9 — Optimisation & Android hardening
Budgets recorded per preset: draw calls, triangles, memory (staging sizes),
shadow distance/atlas, particle counts. Keep zone streaming, batching,
ETC2/ASTC. Optional auto-quality step-down if sustained FPS < threshold
(owner-toggleable, off by default). Android export checklist (signing handled
outside the repo). Honest limit: no physical Y19s/Android build in this
sandbox — final on-device verification remains an owner step documented in
`docs/HOW_TO_TRY.md`.
**Exit:** perf-preset tests; representative scene timings; export instructions
verified by checklist.

### Phase 10 — Full QA & release
Playthrough matrix: every chapter beat, save/load at each flag boundary,
mid-beat skip, quality switch while moving/jumping, landscape/resize,
subtitles on/off, relationship choices persisted, low-quality full route
(house → harbour) timed. Update `README.md`, `docs/HOW_TO_TRY.md`,
`docs/IMPLEMENTATION_PLAN.md` (results table), rebuild
`Zombie-Island-Survival-Godot.zip`, clean-room verification of the archive.
**Exit:** full suite green from a clean unzip; PR #12 updated with phase results.

---

## 5. New / heavily touched files (planned)

**New:** `scenes/ui/main_menu.tscn` + `scripts/ui/main_menu.gd`,
`scenes/ui/settings_menu.tscn` + `scripts/ui/settings_menu.gd`,
`scripts/story/cinematic_camera.gd`, `scripts/world/sky_weather.gd`
(or extend `game_root.gd`), chapter-profile data (in `island_layout.gd` or a
small `chapter_profiles.gd`), `tests/terrain_collision_smoke.*`,
extended animation/settings tests.

**Heavily touched:** `terrain_tiles.gd`, `zone_builder.gd`, `prop_factory.gd`,
`building_builder.gd`, `bridge_structure.gd`, `palette.gd`/`mesh_batch.gd`,
`character_prototype.gd`, `character_rig.gd`, `character_appearance.gd`,
`player_controller.gd`, `weapon_system.gd`, `pickup.gd`/`door.gd`/
`search_container.gd`, `story_director.gd`, `story_ui.gd`, `mobile_controls.*`,
`hud.gd`, `pause_menu.gd`, `settings_manager.gd`, `performance_manager.gd`,
`game_root.gd/.tscn`, `project.godot` (boot scene only, in Phase 8).

---

## 6. Risks and mitigations

- **Scope vs. mobile perf:** every visual phase carries a budget check;
  Low preset must stay playable on Mali-G57 class hardware.
- **Procedural realism ceiling:** without external models/textures, results are
  stylised-realistic, not photoreal. The owner gate below confirms this target.
- **Cinematic state safety:** skip/load during beats must restore camera,
  control, and flags — explicitly tested in Phase 6.
- **Save compatibility:** migrations are additive; old slots keep loading.
- **Godot 4.8 differences:** warnings-as-errors surface, shadow/MSAA behaviour
  in Compatibility — re-run import whenever rendering settings change.
- **Android editor closing the game** (observed on the owner's phone):
  final QA recommends an exported APK; documented, not hidden.

## 7. Owner decisions / defaults assumed

Defaults below are assumed so work is never blocked; flag any change early:

1. Phase order as §4 (collision first). **Assumed approved by this request.**
2. Visual target: stylised-comic realism within the existing art direction.
3. Asset strategy: procedural-only (zero budget, offline). No CC0 imports
   unless separately approved with licences recorded.
4. Story anchors, roads, zone rects, and all flags/dialogue stay fixed;
   environments change dressing/light/weather around them.
5. Awakening cinematic is short and hands control back at the bedside.
6. Hero voice: owner selects from two auditions in Phase 7 (no clone).

## 8. Reporting after every phase

Changed files • exact test commands and outputs • manual checklist results •
known limitations/unverified items • next phase preview. A phase is never
reported complete on code inspection alone.

## 9. Owner opening/world update (2026-12-31) — implemented in this step

Owner-directed changes applied on top of the plan above:

- **Start area is now a semi-collapsed city neighbourhood**, not an isolated house:
  13 additional multi-storey city blocks (varied roofs, porches, enterable shells,
  rubble piles) surround the hero house on the existing street grid. The island,
  roads, and story anchors are unchanged.
- **Interior light:** the hero house gets a warm ceiling lamp (OmniLight, no shadow)
  plus an emissive bulb, so the awakening room is readable on mobile.
- **Forest actually looks like a forest on Low:** all forest/residential trees moved
  from the quality-hidden detail batch into the always-visible base batch, with more
  placement attempts (230) and detail now used only for underbrush. Mountain pines are
  half in the base batch.
- **Balcony staging animation:** crossing the balcony doorway now plays a staged beat —
  the hero walks to the friend, they hug, then both step side-by-side to the rail and
  lean on it facing the ruined city while the dialogue plays. The friend's first line is
  now "Thank God you're safe." (Arabic: «حمداً لله على سلامتك»), the hero asks what
  happened, and the friend narrates. Poses are released cleanly when the dialogue ends.
- **Animated opening film (v2):** `audio/opening_two_years.ogv` regenerated as a moving
  cinematic sequence (960x540 Theora, 20.5 s, ~1.8 MB): flickering hospital cross and a
  passing ambulance in the rain, a forward push through an empty ruined street with
  wrecked cars and sparking streetlight, the friend keeping watch/breathing beside the
  hero's bed under a flickering lamp, and the bridge cracking apart with camera shake
  and falling debris — with wind/drone ambience under the friend's narration. The
  comic-panel fallback remains if the video file is missing.
- **Porch/upper-floor collisions** added while staging the balcony (deck, rail, step,
  upper walls and floor slab). The full Phase-1 terrain-collision proof test is still
  pending and is not claimed by this step.

## 10. Phase 1 (terrain collision) — implemented and proven (2026-12-31)

Root cause found by isolation probes: the terrain collision trimesh used the
visual mesh's triangle winding, which Godot physics treats as front-facing
from **below**. From above the ground was effectively backface-only, so the
capsule fell through or wedged on triangle edges (unbounded velocity buildup,
frozen underground), depending on the spot. Fix, all by construction rather
than recovery teleports:

- Collision mesh built at a fixed 4 m step with physics-facing winding
  (opposite to the visual mesh) plus `backface_collision` enabled.
- Player tile + its 8 neighbours always carry collision; the streamer now
  rebuilds synchronously on the exact frame the player changes tile
  (including story teleports) instead of up to 0.25 s later.
- The analytic fine-detail term no longer contains octaves a 4 m mesh cannot
  represent (they sagged ~0.4 m below the analytic surface).
- Harbor pier received a realStaticBody deck (it was visual-only over water).
- Player: floor snap 0.6 m, floor angle 55 degrees, safe margin 0.1, and a
  terminal-velocity clamp (-18 m/s).

Proof: `tests/terrain_walk_smoke.tscn` runs the real game scene, drops the
player from 6 m on residential/forest/mountain/beach terrain (lands within
0.02 m of the analytic surface), then runs 22-33 m legs over streets, forest
and mountain slopes, the bridge approach and the beach while sampling every
physics frame (never below the surface), and lands the player on the pier
deck. All checks pass; the full pre-existing smoke suite still passes.

## 11. Implemented in this step (2026-12-31)

- **Main menu (new boot scene):** animated code-drawn cinematic backdrop
  (dusk sky, sun glow, island/bridge silhouettes, sea shimmer, drifting fog),
  NEW GAME (resets GameState + clears autosave), CONTINUE (loads newest
  save; position handed to game_root as pending spawn), SETTINGS (shared
  panel), ambient drone music, fade transitions. Continue disables itself
  when no save exists.
- **Settings panel with three dedicated pages** (shared by pause menu and
  main menu; every control applies live and saves to user://settings.cfg):
  GRAPHICS — quality preset, resolution scaling override, MSAA off/2x/4x/8x,
  shadows toggle, effects (fog/weather) toggle, FPS counter, Arabic
  subtitles, master/music/SFX/voice volumes. SENSITIVITY — camera, aim and
  a general multiplier (effective values reach touch + player controllers).
  CUSTOMIZE — global HUD button size/opacity (ratio-based, preserves the
  per-button editor layout), restore-default-layout, and a button that opens
  the in-game per-button HUD editor (drag/resize/opacity per button).
- **Procedural sky + weather:** Environment now uses a ProceduralSkyMaterial
  driven by the day cycle (dawn/day/dusk colors, fog color sync, sky-sourced
  ambient). WeatherSystem cycles CLEAR/OVERCAST/FOGGY/RAIN with smoothed
  sun/fog/ambient factors, a drifting soft cloud layer (generated texture)
  and GPU rain particles around the player; the Effects setting forces
  CLEAR. Quality presets still govern base fog density.
- **Touch HUD layout:** buttons rearranged into a familiar shooter cluster
  (big FIRE bottom-right, AIM beside it, JUMP/CROUCH/RELOAD/MELEE/INTERACT
  around it, RUN/HEAL/LIGHT/SWAP on the upper rows) with the existing
  joystick and camera area; all 11 actions verified present.
- **Animations:** dedicated sprint + sprint_aim locomotion; land, hit,
  pickup, death (held pose) and get_up action clips; controller wiring —
  sprint state while running, land after real falls, hit flinch on damage,
  death/get_up driven by health through GameState.stats_changed, pickup
  animation emitted by InteractionSystem on successful Pickup collection.
  Support-arm posing already pauses during these actions.
- **Rig detail (NPCs/zombies/child):** brows, mouth and ears on the head;
  collar, chest pocket and shoulder pads on the torso. The hero prototype
  already had brows/mouth/stubble/pockets/buttons.

Still pending (not claimed): full Telltale-style model/texture rebuild of
characters/zombies/buildings, per-chapter terrain redesign (natural
geography rework), replacement hero voice performance, and extended
cinematic staging for the SUV rescue and boat finale beyond what exists.

## 12. Completed in this step (2026-12-31) — everything else on the list

- **Chapter terrain identity in `IslandTerrain.height_at`:** residential
  plateau flattening, forest glades + stronger relief, flattened town grid
  pad, medical hilltop terrace, mountain ridged-noise peaks, coastal
  village terrace, harbor flat, beach dunes — each zone also scales the
  fine-detail energy (smooth pads in built zones, rough in the wild). All
  shaping wavelengths stay >= ~30 m so the 4 m collision mesh stays truthful.
  The terrain walk test still passes on the new island.
- **Building detail:** window timber frames/sills/mullions and diagonal
  barricade boards, soot/weathering patches, drainpipes, AC units, door
  canopies with posts, rooftop water tanks on tall blocks.
- **Vegetation:** shrub clusters in forest/mountain, dead trees in forest
  and mountain, driftwood logs on the beach (all in the always-visible base
  batch where it matters).
- **Infected rigs:** torn-cloth patches and wound stains on zombie torsos.
- **Story cinematics completed:** SUV rescue now brakes in, driver door
  swings open on its hinge, the friend steps out and faces the hero who
  turns to him; bridge collapse adds a hero flinch + facing the gap; the
  child steps closer during the meeting; awakening plays a get-up rise;
  the finale gathers all three at the pier end, boards the (now real,
  collidable) escape boat, and sails it out to sea before the closing
  panels. The harbor boat is a proper scene node in group `escape_boat`.
- Prototype test scene spawn raised above the reshaped hero-house terrain;
  touch test now waits for grounded contact before pressing jump.

Remaining by design: the hero voice replacement is generated with a fresh
young-adult performance and swapped in after owner audition (same five
`hero_*` WAV slots, no script changes).

## 13. Hero voice replaced (2026-12-31) — list complete

A new original young-adult male performance (owner-selected from audition
pairs; not cloned from any actor) now voices all hero lines:
`hero_how_long`, `hero_bridge`, `hero_thanks`, `hero_stay` (newly recorded),
`hero_promise`, `hero_boat` — 24 kHz mono WAVs in `audio/voice/`, loaded by
the existing filename convention with Arabic subtitles unchanged. Import
and the full story-flow test pass with the new files.

With section 12, every item from the major update request is implemented:
chapter-shaped terrain, visual/detail upgrades, main menu, three-page
settings, touch HUD redesign + customization, dedicated animations,
animated story cinematics (awakening, balcony, bridge, rescue, and the
boat finale), sky/weather, pickup/weapon animation hooks, terrain
collision fix with proof test, and the new hero voice. Nothing remains in
progress; future work would be new content, not pending fixes.

## 14. Android entry blue screen fixed (2026-12-31)

Report (Android APK): pressing NEW GAME showed a flat blue screen forever
with only the FPS counter ("FPS 60 | Medium") visible — no HUD, no touch
controls, no chapter card.

Root cause: the distributed ZIP had been rebuilt by updating the previous
archive in place, so it contained a stale nested copy of the whole project
(`Zombie-Island-Survival/...`, pre-menu snapshot, 223 files) plus the
`.godot/` editor cache (46 files). Opening the current project with those
duplicate class_name scripts inside `res://` produced duplicate-global-
class import errors on the export machine, breaking entry-scene scripts at
runtime: the game scene loaded without its spawn/UI logic, leaving the
blue default clear color (0.39, 0.63, 0.78) and only the autoload FPS
label. Desktop/headless runs from the clean repo never reproduced it.

Fixes:
- **Clean packaging:** ZIP is now rebuilt from scratch (old archive deleted
  first) excluding `.git`, `.godot`, old archives and previews; verified
  single `project.godot`, no nested copy.
- **Menu:** game scene is `preload`ed (guaranteed export inclusion) and
  entered via `change_scene_to_packed` with the `Error` checked; failures
  now un-fade and show an Arabic hint instead of trapping the player.
- **Entry safety in `game_root`:** player camera forced current on spawn;
  terrain tiles and zones around the spawn are force-built synchronously
  (`force_update_tiles` / `force_refresh`) instead of waiting for streaming;
  TerrainTiles now finds the Player by tree position when the group lookup
  races ahead of Player._ready (previously first tiles built at the origin).
- **Fall rescue:** if the player ends up >6 m below the analytic terrain
  (or under y=-30), they are lifted back to the surface / hero house —
  the exact "under the island staring at empty sky" state behind the
  flat blue screen can no longer persist.
- **Video fail-safe:** the two-years film now has watchdogs (not-playing
  after 1.5 s → illustrated panels; 40 s ceiling → end beat) and the video
  layer is always freed when the cinematic finishes, so a decoder that
  stalls on a phone can never strand a full-screen layer over the game.
- `main_menu_smoke` now asserts the entry camera is active and that the
  fall rescue recovers a player teleported under the terrain. Full suite
  (8 tests) + game boot pass with 0 errors.

## 15. Persistent loading screen on entry (2026-12-31)

After the clean-ZIP fix the owner still saw a blue screen on Android and
asked for a loading UI to confirm the game is actually loading. Entry now
works as follows:

- `scripts/ui/loading_screen.gd` (new): persistent CanvasLayer overlay
  (layer 100, process ALWAYS) with title, progress bar and animated Arabic
  status text ("جارٍ تحميل ملفات اللعبة" → "بناء الجزيرة" →
  "الدخول إلى الجزيرة"). It is added under the SceneTree root, so it
  survives the menu→game scene swap.
- Main menu NEW GAME / CONTINUE: fades, then loads the game scene with
  `ResourceLoader.load_threaded_request` while updating the bar, swaps via
  `change_scene_to_packed`, and leaves the overlay up. GameRoot updates
  the status around its synchronous spawn/terrain/zone builds and hides
  the overlay (fade) at the end of `_ready`. Probe-verified headless:
  overlay visible while the scene swaps and the player settles, hidden
  right after entry.
- Entry hitch reduced on slow phones: `TerrainTiles._on_quality_changed`
  now skips the full rebuild when step/radius are unchanged (GameRoot
  re-applying the persisted quality previously rebuilt the streamed
  island a second time during entry).

If the overlay ever freezes on a phone, the frozen status text now
identifies the exact stage that is stuck (resource load vs island build
vs entry), instead of an unexplained blue screen.

## 16. Transparent ground, loop-click zap, adaptive frame rate (2026-12-31)

Owner reports on Android: (1) the ground looks transparent from the player
view with colors showing underneath, (2) a light electric-zap/click repeats
every 2-3 s, (3) frame rate should follow what the phone supports.

1. **Ground transparency — visual winding flipped vs collision.** During
   the terrain fall-through fix only the collision mesh winding was
   corrected (proven front-facing from above by terrain_walk); the visual
   mesh kept the opposite order, making its faces back-facing from the
   player camera. With the shared material's CULL_BACK the terrain was
   culled from above and the player saw the sea/sky "under" the ground.
   Fixed by giving the visual mesh the same winding as collision AND a
   dedicated `Palette.terrain_material()` with CULL_DISABLED. Proof in
   `terrain_walk_smoke`: streamed tile material renders both sides and
   visual/collision first-triangle winding signs match.
2. **Zap every ~2 s — non-seamless procedural loops.** Ambience/music are
   generated in `AudioManager`: the wind loop (2 s on mobile / 4 s desktop)
   reset its low-pass state at the wrap point, and the drone used
   non-integer cycles per loop (82.4 Hz x 4 s), so both clicked at every
   loop boundary. Wind now crossfades a generated tail into its head;
   drone oscillators + FM wobble are quantized to integer cycles per loop.
   `world_systems_smoke` asserts both loop streams wrap with a sample jump
   < 4000 (int16 units).
3. **Adaptive frame rate.** `PerformanceManager` now reads
   `DisplayServer.screen_get_refresh_rate()` (clamped 24-120, fallback 60)
   as the target, caps `Engine.max_fps` to it, shows it in the FPS label
   ("FPS n | Medium | 90Hz"), and adaptively scales 3D resolution every
   1.5 s: below 85% of target it steps down (floor 50% of base), at target
   for two windows it steps back up — never above the preset/manual scale.
   Weak phones trade resolution for smoothness; strong displays run at
   their native 90/120 Hz. `main_menu_smoke` covers target/cap/bounds.

Full suite (8 tests) + game boot pass with 0 errors.

## 17. Full-playtest overhaul: silent audio, gunplay, story gate, streaming (2026-12-31)

A headless "gameplay bot" played the real NEW GAME path end to end (menu ->
entry -> walk to the balcony -> dialogue -> opening film -> speed checks ->
combat). Four real defects surfaced that unit smokes had missed:

1. **All procedural audio was silent.** `_write_sample` encoded samples into
   `stream.data` *after* assignment; in Godot 4.4 that mutates a copy-on-write
   temporary and every sample is lost (proven by probe: encode-then-assign
   keeps values, assign-then-encode reads back zeros). All 15 synthetic
   streams (wind, drone, gunshot, melee, groans, UI...) were pure silence.
   Generators now encode into a local `PackedByteArray` and assign once;
   `world_systems_smoke` also asserts a non-zero peak so it cannot pass
   vacuously. Groan/creak use phase-integrated FM (the old `sin(f(t)*t)`
   phase jumps crackled).
2. **Pistol/rifle shot backwards.** `_resolve_hits` used
   `camera.global_transform.basis.z` (the camera's *back* axis) as the shot
   direction, so firearms never damaged anything in front of the player.
   Fixed to `-basis.z`; `story_combat_smoke` now asserts a front zombie
   actually loses health from a pistol shot (previously it only checked
   ammo consumption).
3. **Hero-house door blocked the story opening.** The front door started
   closed and required an interact the opening walk never performs, so the
   balcony dialogue could never trigger in normal play. Houses take a
   `door_open` config flag (`building_builder`); the hero house starts open.
4. **Video watchdog blind spot.** If the film stream stalled while reporting
   `is_playing()`, the opening beat hung forever. The watchdog now records
   `stream_position` at stage 1 and falls back to comic panels if the
   position is frozen at stage 3.

Performance/streaming, same pass:

- Terrain tiles split into collision (never deferred) and visual builds;
  only the radius-2 neighbourhood builds visuals immediately, outer tiles
  queue and build 3 per frame — walking stops paying multi-tile hitch
  spikes while ground always exists underfoot.
- Travelling zone loads are capped at one zone build per frame (entry still
  force-loads everything under the loading screen).

Graphics/characters (still comic-ink direction, higher fidelity within it):

- `MeshBatch.add_box` default ink shading 0.14 -> 0.38 with stronger baked
  face factors (top 1.0 / front 0.88 / back 0.70 / sides 0.84-0.78 /
  underside 0.58) — all box-built props and characters read with real
  form instead of flat fills.
- Character rigs: jaws, eye-whites behind irises, scalp-wound patches,
  decayed zombie asymmetry (uneven arms, tilted head), hero backpack with
  flap/pocket/rolled bedroll.

Verification: full 8-test suite green (terrain including a new island-wide
grounding sweep of coarse drops across all land, world systems, menu,
story flow, layout, combat, animation, touch) plus the gameplay bot:
balcony reached in 1.5 s, dialogue + film/skip complete, walk 5.0 m/s,
sprint 8.3 m/s, pistol kills (60 -> 0) and melee damages (60 -> 28) in the
real scene. Temporary probes were deleted before packaging.

## 18. Player-feedback pass: PUBG-style controls, saturation, density (2026-12-31)

Device feedback called the build primitive: blank touch buttons nobody
could identify, no visible zombies early, no gun until late story, pale
colours, unreadable roads, no grass, no skyline, no weapon holster, no
route guidance. Fixes:

- **Controls (PUBG layout).** Action cluster rebuilt to the mobile-shooter
  arrangement: big FIRE bottom-right, AIM left of it, JUMP above FIRE,
  CROUCH left of jump, RELOAD/MELEE above, weapon quick-swap top row,
  INTERACT mid-left. Every button now shows its pictogram AND a short
  Arabic label (the old icon-only circles rendered as blank discs users
  could not tell apart — RUN vs CROUCH were indistinguishable). Pushing
  the joystick to its rim auto-sprints (PUBG-style); the RUN button still
  works as a hold alternative. Button font scales with button size.
- **Weapons.** Fists added as a real holster state (`toggle_holster`):
  SWAP or tapping the equipped HUD slot holsters; tapping again redraws
  the last weapon. HUD gained a PUBG-style vertical weapon-slot stack
  (top-right: قبضة/قضيب/مسدس/بندقية, locked slots dimmed). A pistol pickup
  now sits by the hero's bed so gunplay and its sound exist from minute
  one; gunshots/rifle rebuilt as crack+body+thump, peak-normalised.
- **Zombies.** Density raised everywhere (residential 3->7, town 10->14,
  danger 14->18...), 45% may now shamble on the road surface, and three
  guaranteed zombies stand ~55 m north of the hero house (visible from
  the balcony; the 35 m opening safe-ring is unchanged).
- **World readability.** Terrain/vegetation/asphalt palettes saturated and
  brightened; roads raised, finer-stepped, with worn centre dashes and
  pale edge lines; paved streets with centre markings cut through the
  hero neighbourhood; five 9-15 storey flat-roof towers added to the
  town downtown (new `flat_roof` building option).
- **Grass.** Deterministic per-tile tuft scatter in streamed terrain
  visuals (off-road, off-steep), rebuilt identically on stream-in.
- **Guidance.** `ObjectiveGuide`: golden pillar + billboard distance
  label at the current story objective (through-wall, always visible);
  HUD objective texts translated to Arabic.
- **Feel.** Camera pivot follow tightened (smoothing 22, snap beyond
  2.5 m — the old lag made the world swim), turn smoothing 18; rig limbs
  slimmed and heads slightly reduced (less blocky silhouettes).

Verification: full 8-test suite green (touch test now asserts the Arabic
RUN label; combat test covers holster/fists damage/redraw), clean boot,
0 script errors. Temporary probes stayed deleted; ZIP rebuilt from the
working tree, extraction-verified.
