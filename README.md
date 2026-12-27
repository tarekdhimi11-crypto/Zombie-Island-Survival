# Zombie Island Survival

A minimal Godot 4 project foundation for a 3D Android survival game. This
starting point contains a lightweight test island and a placeholder third-person
player; it is not the full game.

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
4. On desktop, use **WASD** to move, **Shift** to sprint, **Space** to jump,
   and the mouse to orbit the camera. Click the game window to capture the
   mouse; press **Esc** to release it.
5. On Android, use the left virtual joystick to move, **RUN** to sprint,
   **JUMP** to jump, and drag on the right side of the screen to orbit the
   camera. The touch controls scale with the available screen size.

## Project layout

```text
assets/
  materials/
  models/
resources/
scenes/
  player/
scripts/
  player/
ui/
```

The scene geometry and materials are built from primitive placeholder shapes.
No external or copyrighted assets are included. The project uses Godot's
Compatibility renderer, modest shadow-map settings, and no 3D MSAA to keep the
initial scene suitable for low-end phones. Android export presets and
additional game systems are intentionally not part of this foundation.