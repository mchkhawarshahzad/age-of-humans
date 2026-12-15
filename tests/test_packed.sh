#!/usr/bin/env bash
# Build and test a PCK without access to the source checkout as res://.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -n "${GODOT_BIN:-}" ]]; then
    RUNTIME="$GODOT_BIN"
else
    RUNTIME="$(command -v godot4 || command -v godot || true)"
fi
if [[ -z "$RUNTIME" || ! -x "$RUNTIME" ]]; then
    echo "Set GODOT_BIN to a Godot 4.8 runtime or install godot4." >&2
    exit 1
fi
RUNTIME="$(realpath "$RUNTIME")"
python3 "$ROOT/tools/prepare_headless_cache.py"
"$RUNTIME" --headless --rendering-method dummy --audio-driver Dummy \
    --path "$ROOT" --script res://tools/pack_pck.gd

ISOLATED="$(mktemp -d)"
trap 'rm -rf "$ISOLATED"' EXIT
cd "$ISOLATED"
"$RUNTIME" --headless --rendering-method dummy --audio-driver Dummy --fixed-fps 60 \
    --main-pack "$ROOT/build/age-of-humans.pck" --scene res://tests/Tests.tscn
