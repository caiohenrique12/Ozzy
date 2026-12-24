#!/usr/bin/env bash
# ozzy-stop — Cursor `stop` hook (https://cursor.com/docs/hooks).
# Opt-in: only acts when <git-common-dir>/ozzy/active-run.json exists.
# Without that file this is an immediate no-op (ordinary chats unaffected).
#
# When an active run has incomplete gates, returns followup_message so the
# agent continues. Hard-capped at 3 continuations (hooks.json loop_limit +
# stop_continuations counter in the state file).
#
# stdin: Cursor stop payload JSON (status, loop_count, conversation_id, workspace_roots, …)
# stdout: {} | {"followup_message":"..."}
set -uo pipefail

noop() { printf '%s\n' '{}'; exit 0; }

input="$(cat || true)"
command -v python3 >/dev/null 2>&1 || noop

# Max forced continuations (must match hooks.json.example loop_limit).
MAX_CONTINUATIONS=3
# Stale run TTL (seconds). Abandoned active-run.json is removed.
ACTIVE_RUN_TTL_SECONDS=10800  # 3 hours

export OZZY_HOOK_INPUT="$input"
python3 - "$MAX_CONTINUATIONS" "$ACTIVE_RUN_TTL_SECONDS" <<'PY' || noop
import json, os, sys
from datetime import datetime, timezone

max_hook_continuations = int(sys.argv[1])
ttl_seconds = int(sys.argv[2])

def noop():
    print("{}")
    sys.exit(0)

raw = os.environ.get("OZZY_HOOK_INPUT", "")
try:
    payload = json.loads(raw) if raw.strip() else {}
except Exception:
    payload = {}

status = str(payload.get("status") or "completed").lower()
if status in ("aborted", "error"):
    noop()

hook_loop = payload.get("loop_count")
if hook_loop is not None:
    try:
        if int(hook_loop) >= max_hook_continuations:
            noop()
    except (TypeError, ValueError):
        pass

# Resolve project root: user hooks run with cwd ~/.cursor/ — use env or payload.
roots = payload.get("workspace_roots") or []
candidates = [os.environ.get("CURSOR_PROJECT_DIR", "").strip(), *(roots if isinstance(roots, list) else [])]

top = ""
for cand in candidates:
    if not cand or not os.path.isdir(cand):
        continue
    try:
        import subprocess
        r = subprocess.run(
            ["git", "-C", cand, "rev-parse", "--show-toplevel"],
            capture_output=True, text=True, timeout=5,
        )
        if r.returncode == 0 and r.stdout.strip():
            top = r.stdout.strip()
            break
    except Exception:
        continue

if not top:
    try:
        import subprocess
        r = subprocess.run(
            ["git", "rev-parse", "--show-toplevel"],
            capture_output=True, text=True, timeout=5,
        )
        if r.returncode == 0:
            top = r.stdout.strip()
    except Exception:
        pass

if not top:
    noop()

try:
    import subprocess
    r = subprocess.run(
        ["git", "-C", top, "rev-parse", "--git-common-dir"],
        capture_output=True, text=True, timeout=5,
    )
    if r.returncode != 0:
        noop()
    common = r.stdout.strip()
    if not os.path.isabs(common):
        common = os.path.join(top, common)
    state_path = os.path.join(common, "ozzy", "active-run.json")
except Exception:
    noop()

if not os.path.isfile(state_path):
    noop()

try:
    with open(state_path) as f:
        obj = json.load(f)
except Exception:
    noop()

# Optional conversation binding: only continue the run that started it.
conv = payload.get("conversation_id")
stored_conv = obj.get("conversation_id")
if stored_conv and conv and stored_conv != conv:
    noop()

# TTL on started_at — drop stale runs from aborted /implement sessions.
started = obj.get("started_at")
if started:
    try:
        s = str(started).replace("Z", "+00:00")
        started_dt = datetime.fromisoformat(s)
        if started_dt.tzinfo is None:
            started_dt = started_dt.replace(tzinfo=timezone.utc)
        age = (datetime.now(timezone.utc) - started_dt).total_seconds()
        if age > ttl_seconds:
            try:
                os.remove(state_path)
            except OSError:
                pass
            noop()
    except (ValueError, TypeError):
        try:
            os.remove(state_path)
        except OSError:
            pass
        noop()

gates = obj.get("gates") or {}
incomplete = []
for name, st in gates.items():
    s = str(st).strip().lower()
    if s in ("done", "skipped", "skip", "na", "n/a", "complete", "ok"):
        continue
    incomplete.append(name)

if not incomplete:
    print("{}")
    sys.exit(0)

continuations = int(obj.get("stop_continuations") or 0)
if continuations >= max_hook_continuations:
    print("{}")
    sys.exit(0)

obj["stop_continuations"] = continuations + 1
try:
    with open(state_path, "w") as f:
        json.dump(obj, f, indent=2)
        f.write("\n")
except Exception:
    noop()

next_step = obj.get("next_step") or ""
pending = ", ".join(incomplete)
if next_step:
    msg = (
        f"Ozzy stop hook: active run is incomplete (pending gates: {pending}). "
        f"Do not stop. Next: {next_step} "
        f"(continuation {continuations + 1}/{max_hook_continuations})."
    )
else:
    msg = (
        f"Ozzy stop hook: active run is incomplete (pending gates: {pending}). "
        f"Resume the remaining gate(s), mark them done via the project's "
        f"ozzy-run-state.sh helper, then continue. "
        f"(continuation {continuations + 1}/{max_hook_continuations})."
    )

print(json.dumps({"followup_message": msg}))
PY