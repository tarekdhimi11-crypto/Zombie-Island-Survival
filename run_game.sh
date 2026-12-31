#!/usr/bin/env bash
# One-command desktop launch: generate the script class cache if missing, then run.
set -e
cd "$(dirname "$0")"
GODOT="${GODOT:-godot}"
if [ ! -f .godot/global_script_class_cache.cfg ]; then
  echo "First run: importing project and building script class cache..."
  "$GODOT" --headless --path . --editor --quit
fi
exec "$GODOT" --path .
