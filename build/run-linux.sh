#!/usr/bin/env bash
# Launch the packed Prototype 0.1 build with a Godot 4.8 runtime.
# Set GODOT_BIN to a custom runtime, or put `godot4` on PATH.
set -euo pipefail

BASE_DIR="$(cd "$(dirname "$(realpath "$0")")" && pwd)"
PCK="$BASE_DIR/age-of-humans.pck"

if [[ ! -f "$PCK" ]]; then
	echo "Missing $PCK. Run: godot4 --headless --path . --script res://tools/pack_pck.gd" >&2
	exit 1
fi

if [[ -n "${GODOT_BIN:-}" ]]; then
	RUNTIME="$GODOT_BIN"
elif [[ -x "$BASE_DIR/godot" ]]; then
	RUNTIME="$BASE_DIR/godot"
else
	RUNTIME="$(command -v godot4 || command -v godot || true)"
fi

if [[ -z "${RUNTIME:-}" || ! -x "$RUNTIME" ]]; then
	echo "No Godot 4.8 runtime found. Set GODOT_BIN or install godot4." >&2
	exit 1
fi

exec "$RUNTIME" --main-pack "$PCK" "$@"
