#!/usr/bin/env bash
# ozzy-stop — Cursor `stop` hook (https://cursor.com/docs/hooks).
# Opt-in: only acts when <git-common-dir>/ozzy/active-run.json exists.
# Without that file this is an immediate no-op (ordinary chats unaffected).
#
# When an active run has incomplete gates, returns followup_message so the
# agent continues. Hard-capped at 3 continuations (hooks.json loop_limit +
# stop_continuations counter in the state file).
#
# stdin: Cursor stop payload JSON (status, loop_count, …)
# stdout: {} | {"followup_message":"..."}
set -uo pipefail

noop() { printf '%s\n' '{}'; exit 0; }

input="$(cat || true)"

# Resolve git common dir from cwd (Cursor runs project hooks from project root).
top="$(git rev-parse --show-toplevel 2>/dev/null)" || noop
cd "$top" || noop
common="$(cd "$(git rev-parse --git-common-dir)" && pwd)"
state="$common/ozzy/active-run.json"
[[ -f "$state" ]] || noop

command -v python3 >/dev/null 2>&1 || noop

# Max forced continuations (must match hooks.json.example loop_limit).
MAX_CONTINUATIONS=3

python3 - "$state" "$MAX_CONTINUATIONS" <<'PY' || noop
import json, sys

state_path = sys.argv[1]
max_c = int(sys.argv[2])

try:
    with open(state_path) as f:
        obj = json.load(f)
except Exception:
    print("{}")
    sys.exit(0)

gates = obj.get("gates") or {}
# A gate is incomplete unless explicitly done / skipped / na.
incomplete = []
for name, status in gates.items():
    s = str(status).strip().lower()
    if s in ("done", "skipped", "skip", "na", "n/a", "complete", "ok"):
        continue
    incomplete.append(name)

if not incomplete:
    # All gates satisfied — allow stop. Caller should clear the file; we do not
    # clear here so a human can inspect the final state.
    print("{}")
    sys.exit(0)

continuations = int(obj.get("stop_continuations") or 0)
if continuations >= max_c:
    # Cap reached: allow stop so we never infinite-loop.
    print("{}")
    sys.exit(0)

# Bump counter before asking Cursor to continue.
obj["stop_continuations"] = continuations + 1
try:
    with open(state_path, "w") as f:
        json.dump(obj, f, indent=2)
        f.write("\n")
except Exception:
    print("{}")
    sys.exit(0)

next_step = obj.get("next_step") or ""
pending = ", ".join(incomplete)
if next_step:
    msg = (
        f"Ozzy stop hook: active run is incomplete (pending gates: {pending}). "
        f"Do not stop. Next: {next_step} "
        f"(continuation {continuations + 1}/{max_c})."
    )
else:
    msg = (
        f"Ozzy stop hook: active run is incomplete (pending gates: {pending}). "
        f"Resume the remaining gate(s), mark them done via "
        f".cursor/hooks/ozzy-run-state.sh mark <gate>, then continue. "
        f"(continuation {continuations + 1}/{max_c})."
    )

print(json.dumps({"followup_message": msg}))
PY
