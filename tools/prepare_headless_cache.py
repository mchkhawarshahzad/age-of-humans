#!/usr/bin/env python3
"""Generate .godot/global_script_class_cache.cfg for headless template builds.

The Godot editor normally generates this cache. A source-only template build
has no editor filesystem scanner, so CI/test runs create it from `class_name`
declarations. The generated .godot directory is gitignored.
"""
from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / ".godot" / "global_script_class_cache.cfg"


def scan():
    entries = []
    for directory in (ROOT / "scripts", ROOT / "tests"):
        for path in sorted(directory.rglob("*.gd")):
            text = path.read_text(encoding="utf-8")
            class_match = re.search(r"^class_name\s+([A-Za-z_][A-Za-z0-9_]*)", text, re.M)
            extends_match = re.search(r"^extends\s+([A-Za-z_][A-Za-z0-9_:\"]*)", text, re.M)
            if not class_match:
                continue
            base = extends_match.group(1) if extends_match else "RefCounted"
            rel = path.relative_to(ROOT).as_posix()
            entries.append((class_match.group(1), base, "res://" + rel))
    return entries


def main() -> int:
    entries = scan()
    seen = set()
    lines = ["list=["]
    for i, (name, base, path) in enumerate(entries):
        if name in seen:
            print(f"duplicate class_name: {name}", file=sys.stderr)
            return 1
        seen.add(name)
        lines.append("{")
        lines.append(f'"base": &"{base}",')
        lines.append(f'"class": &"{name}",')
        lines.append('"icon": "",')
        lines.append('"is_abstract": false,')
        lines.append('"is_tool": false,')
        lines.append('"language": &"GDScript",')
        lines.append(f'"path": "{path}"')
        lines.append("}" + (", " if i + 1 < len(entries) else ""))
    lines.append("]")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)} with {len(entries)} classes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
