#!/usr/bin/env python3
"""Merge Ozzy hook entries into a project .cursor/hooks.json without clobbering
project-specific hooks.

Usage:
  merge-hooks-json.py EXAMPLE.json DEST.json

- For each event in EXAMPLE, upsert Ozzy entries (command basename starts with
  ozzy-) by matching on the script basename.
- Non-Ozzy entries already in DEST are kept untouched.
- Events that exist only in DEST are kept.
- DEST is created from EXAMPLE when missing.
Exits 0 always on success; prints a one-line summary.
"""
from __future__ import annotations

import json
import os
import sys


def basename_cmd(entry: dict) -> str:
    cmd = str(entry.get("command") or "")
    return os.path.basename(cmd.rstrip("/"))


def is_ozzy_entry(entry: dict) -> bool:
    return basename_cmd(entry).startswith("ozzy-")


def merge(example: dict, dest: dict | None) -> dict:
    if dest is None:
        return json.loads(json.dumps(example))  # deep copy

    out = {
        "version": dest.get("version", example.get("version", 1)),
        "hooks": {},
    }
    ex_hooks = example.get("hooks") or {}
    dest_hooks = dest.get("hooks") or {}

    # Preserve unknown top-level keys from dest (except hooks/version handled).
    for k, v in dest.items():
        if k not in ("version", "hooks"):
            out[k] = v

    all_events = list(dict.fromkeys([*dest_hooks.keys(), *ex_hooks.keys()]))
    for event in all_events:
        dest_list = list(dest_hooks.get(event) or [])
        ex_list = list(ex_hooks.get(event) or [])

        # Index existing Ozzy entries in dest by basename.
        by_name: dict[str, int] = {}
        for i, e in enumerate(dest_list):
            if is_ozzy_entry(e):
                by_name[basename_cmd(e)] = i

        for ex in ex_list:
            if not is_ozzy_entry(ex):
                continue
            name = basename_cmd(ex)
            if name in by_name:
                # Replace Ozzy entry in place (update path/options) but keep
                # non-conflicting project-only fields? Prefer example as source
                # of truth for Ozzy scripts.
                dest_list[by_name[name]] = dict(ex)
            else:
                dest_list.append(dict(ex))
                by_name[name] = len(dest_list) - 1

        out["hooks"][event] = dest_list

    return out


def main() -> int:
    if len(sys.argv) != 3:
        print("Usage: merge-hooks-json.py EXAMPLE.json DEST.json", file=sys.stderr)
        return 2
    example_path, dest_path = sys.argv[1], sys.argv[2]
    with open(example_path) as f:
        example = json.load(f)

    created = not os.path.exists(dest_path)
    dest = None
    if not created:
        with open(dest_path) as f:
            dest = json.load(f)

    merged = merge(example, dest)
    os.makedirs(os.path.dirname(os.path.abspath(dest_path)) or ".", exist_ok=True)
    with open(dest_path, "w") as f:
        json.dump(merged, f, indent=2)
        f.write("\n")

    if created:
        print(f"created {dest_path}")
    else:
        print(f"merged Ozzy hooks into {dest_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
