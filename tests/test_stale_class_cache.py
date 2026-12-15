#!/usr/bin/env python3
"""Run the full suite with an older global cache missing AssetTextures.

The project is copied to a temporary directory; neither the checkout nor an
existing editor cache is modified. Set GODOT_BIN to a Godot 4.8 executable.
"""
from __future__ import annotations

import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent


def main() -> int:
    binary = os.environ.get("GODOT_BIN") or shutil.which("godot4") or shutil.which("godot")
    if not binary:
        print("Set GODOT_BIN to a Godot 4.8 executable.", file=sys.stderr)
        return 1
    resolved = shutil.which(binary)
    if not resolved:
        print(f"Godot executable not found: {binary}", file=sys.stderr)
        return 1
    binary = str(Path(resolved).resolve())

    with tempfile.TemporaryDirectory(prefix="aoh-stale-cache-") as temp:
        project = Path(temp)
        shutil.copy2(ROOT / "project.godot", project / "project.godot")
        for folder in ("scripts", "scenes", "tests", "tools", "data", "assets", "localization"):
            shutil.copytree(
                ROOT / folder,
                project / folder,
                ignore=shutil.ignore_patterns("__pycache__", "*.gd.uid", "*.import"),
            )
        subprocess.run(
            [sys.executable, str(project / "tools/prepare_headless_cache.py")],
            cwd=project,
            check=True,
        )
        cache = project / ".godot/global_script_class_cache.cfg"
        text = cache.read_text(encoding="utf-8")
        # The generator writes each class as one {...}, block. Remove exactly
        # the AssetTextures block to represent a checkout updated since import.
        pattern = r'\{\n(?:(?!\n\}).)*?"class": &"AssetTextures",(?:(?!\n\}).)*?\n\}, ?\n'
        text, count = re.subn(pattern, "", text, flags=re.DOTALL)
        if count != 1:
            print("Could not construct the stale class-cache fixture.", file=sys.stderr)
            return 1
        cache.write_text(text, encoding="utf-8")
        # The full suite exercises save/load. Isolate XDG user data and keep a
        # sentinel at the normal save path to detect accidental overwrites.
        data_home = project / "xdg-data"
        sentinel = data_home / "godot/app_userdata/Age of Humans/saves/prototype_01.json"
        sentinel.parent.mkdir(parents=True)
        sentinel.write_text("real-save-sentinel", encoding="utf-8")
        preferences = sentinel.parent.parent / "preferences.json"
        preferences.write_text('{"locale":"es","sentinel":true}', encoding="utf-8")
        env = os.environ.copy()
        env["XDG_DATA_HOME"] = str(data_home)
        env["XDG_CONFIG_HOME"] = str(project / "xdg-config")
        env["XDG_CACHE_HOME"] = str(project / "xdg-cache")
        command = [
            binary,
            "--headless",
            "--rendering-method",
            "dummy",
            "--audio-driver",
            "Dummy",
            "--fixed-fps",
            "60",
            "--path",
            str(project),
            "res://tests/Tests.tscn",
        ]
        try:
            result = subprocess.run(
                command, cwd=project, text=True, stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT, timeout=120, check=False, env=env
            )
        except subprocess.TimeoutExpired:
            print("Timed out running the stale-cache suite.", file=sys.stderr)
            return 1
        if sentinel.read_text(encoding="utf-8") != "real-save-sentinel":
            print("The suite modified the normal save file.", file=sys.stderr)
            return 1
        if preferences.read_text(encoding="utf-8") != '{"locale":"es","sentinel":true}':
            print("The suite modified the player's preferences.", file=sys.stderr)
            return 1
        test_saves = sentinel.parent.parent / "test_saves"
        if test_saves.exists() and any(test_saves.iterdir()):
            print("The suite left temporary save files behind.", file=sys.stderr)
            return 1
        if result.returncode or "SCRIPT ERROR" in result.stdout or "failures: 0" not in result.stdout:
            print(result.stdout, file=sys.stderr)
            return 1
        summary = re.search(r"=== TEST SUMMARY ===\s*checks: (\d+)\s*failures: 0", result.stdout)
        if not summary or int(summary.group(1)) < 1:
            print(result.stdout, file=sys.stderr)
            return 1
        print(f"Stale-cache suite: {summary.group(1)} checks, 0 failures")
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
