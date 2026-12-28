# Zombie Island Survival

A Godot 4 project foundation for a 3D Android survival game. It contains a
lightweight test island and an articulated, detailed low-poly player graybox
with control-driven animations; it is not a finished realistic character asset
or the full game.

## Requirements

- Godot 4.0 or newer (Godot 4.x recommended)
- The Compatibility renderer, selected in the project settings for broad
  Android device support

## Open and run

1. Install and launch the Godot 4 editor.
2. Choose **Import**, select this folder's `project.godot`, and import the
   project.
3. Open the project, then press **F6** to run the test scene or **F5** to run
   the configured main scene.
4. Use **WASD** to move, **Space** to jump, and the mouse to orbit the camera.
   Click the game window to capture the mouse; press **Esc** to release it.
5. On touch devices, use the on-screen virtual joystick and action buttons.
   Drag the right side of the screen to rotate the camera. Open **Customize
   Controls** to move, resize, hide, restore, and adjust each control separately.
6. Run the touch-input smoke test with
   `godot --headless --path . --script res://tests/touch_controls_smoke.gd`.
7. Run the character-animation smoke test with
   `godot --headless --path . --script res://tests/player_animation_smoke.gd`.
8. Run the island-layout smoke test with
   `godot --headless --path . --script res://tests/island_layout_smoke.gd`.

For a step-by-step guide to running the project, its tests, and reviewing the
proposed island design, see [docs/HOW_TO_TRY.md](docs/HOW_TO_TRY.md).

## Project layout

```text
assets/
  materials/
  models/
docs/                 # Proposed island design and top-down schematic
resources/
scenes/
  player/
  ui/
  world/
    island_map.tscn   # Graybox prototype (unchanged by the design PR)
    zones/            # One scene per island zone (see docs/ISLAND_DESIGN.md)
scripts/
  player/
  ui/
  world/
    island_layout.gd  # Island layout data (single source of truth)
    zone_manager.gd   # Zone streaming (load/unload by distance)
    zones/            # Zone scene base script
tests/
ui/
```

The player prototype adds layered clothing, facial features, articulated arms,
hand attachments, and a two-handed rifle pose using procedural low-poly
geometry. It remains a graybox rather than a production-quality realistic
character: no suitable externally licensed character model or animation pack is
included in this repository. No copyrighted third-party assets are included.
The project uses Godot's Compatibility renderer, modest shadow-map settings,
and no 3D MSAA to keep the scene suitable for low-end phones.