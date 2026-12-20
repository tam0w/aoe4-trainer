#!/bin/sh
# Runs the suites on Linux in a clean user data directory.
set -eu
cd "$(dirname "$0")/.."
if [ -z "${GODOT:-}" ]; then
    if [ -x .tools/godot ]; then GODOT="$PWD/.tools/godot"; else GODOT=godot; fi
fi
data=$(mktemp -d)
trap 'rm -rf "$data"' EXIT
export XDG_DATA_HOME="$data/simchecks"
mkdir -p "$XDG_DATA_HOME"
"$GODOT" --headless --import > "$data/import.log" 2>&1 || { cat "$data/import.log"; exit 1; }
for suite in bindings practice session controls sites_match army_match economy_match detachment_match production_match workers_match field_match hud picker game_settings camera_preferences extra_hud raid_recovery authored camera_catalog army_catalog economy_catalog isolate variation training stats roster coach editor_data terrain transport combat university field_objectives charge spacing volley tactics attack_timing melee_timing siege_timing projectiles micro encirclement charge_bait reinforce live_drills input_replay; do
    status=0
    "$GODOT" --headless -s "tests/test_$suite.gd" > "$data/result.log" 2>&1 || status=$?
    cat "$data/result.log"
    if [ "$status" -ne 0 ] || grep -Eq 'SCRIPT ERROR|^ERROR:|^FAIL' "$data/result.log"; then exit 1; fi
done
