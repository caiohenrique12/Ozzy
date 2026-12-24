#!/usr/bin/env bash
# ozzy-run-state — safe writer for <git-common-dir>/ozzy/active-run.json.
# Agents must not write .git/ozzy directly (ozzy-guard blocks that). Use this
# script instead so the stop hook can opt into an implement/fix run.
#
# Usage:
#   ozzy-run-state.sh start [--skill NAME] [--issue N] [--conversation-id ID] [GATE=STATUS ...]
#   ozzy-run-state.sh set KEY=VAL [KEY=VAL ...]   # update gates / fields
#   ozzy-run-state.sh mark GATE[=done] [...]      # mark gate(s) done (default)
#   ozzy-run-state.sh status                     # print JSON or "none"
#   ozzy-run-state.sh clear                      # remove active-run.json
#
# Exit: 0 ok · 1 error · 2 usage · 3 not a git repo
set -uo pipefail

die() { echo "ozzy-run-state: $*" >&2; exit "${2:-1}"; }

cmd="${1:-}"; [[ -n "$cmd" ]] || die "usage: ozzy-run-state.sh start|set|mark|status|clear" 2
shift || true

# User-level hooks run with cwd ~/.cursor/; project agents use CURSOR_PROJECT_DIR.
top=""
if [[ -n "${CURSOR_PROJECT_DIR:-}" ]] && git -C "$CURSOR_PROJECT_DIR" rev-parse --show-toplevel >/dev/null 2>&1; then
  top="$(git -C "$CURSOR_PROJECT_DIR" rev-parse --show-toplevel)"
elif git rev-parse --show-toplevel >/dev/null 2>&1; then
  top="$(git rev-parse --show-toplevel)"
fi
[[ -n "$top" ]] || die "not inside a git repository (set CURSOR_PROJECT_DIR to the project root)" 3
cd "$top" || exit 3
common="$(cd "$(git rev-parse --git-common-dir)" && pwd)"
mdir="$common/ozzy"
state="$mdir/active-run.json"

mkdir -p "$mdir"

case "$cmd" in
  status)
    if [[ -f "$state" ]]; then cat "$state"; else printf '%s\n' 'none'; fi
    exit 0
    ;;
  clear)
    rm -f "$state"
    echo "cleared"
    exit 0
    ;;
  start)
    skill="implement"
    issue=""
    conversation_id=""
    pairs=()
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --skill)
          skill="${2:-}"; [[ -n "${2:-}" ]] || die "--skill needs a value" 2
          shift 2
          ;;
        --issue)
          issue="${2:-}"; [[ -n "${2:-}" ]] || die "--issue needs a value" 2
          shift 2
          ;;
        --conversation-id)
          conversation_id="${2:-}"; [[ -n "${2:-}" ]] || die "--conversation-id needs a value" 2
          shift 2
          ;;
        *=*)
          pairs+=("$1"); shift
          ;;
        *)
          die "unknown start arg: $1" 2
          ;;
      esac
    done
    command -v python3 >/dev/null 2>&1 || die "python3 required" 1
    python3 - "$state" "$skill" "$issue" "$conversation_id" "${pairs[@]}" <<'PY'
import json, datetime, sys
path, skill, issue, conversation_id = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
pairs = sys.argv[5:]
gates = {"local_ci": "pending", "post_fix_verify": "pending"}
for p in pairs:
    if "=" not in p:
        continue
    k, v = p.split("=", 1)
    if k.startswith("gate."):
        k = k[5:]
    gates[k] = v
obj = {
    "skill": skill or "implement",
    "issue": int(issue) if issue and str(issue).isdigit() else (issue or None),
    "conversation_id": conversation_id or None,
    "started_at": datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
    "gates": gates,
    "stop_continuations": 0,
    "next_step": "complete local CI (G4) and mark local_ci=done",
}
open(path, "w").write(json.dumps(obj, indent=2) + "\n")
print(path)
PY
    exit 0
    ;;
  set|mark)
    [[ -f "$state" ]] || die "no active-run.json; run start first"
    [[ $# -gt 0 ]] || die "$cmd needs KEY=VAL or GATE arguments" 2
    command -v python3 >/dev/null 2>&1 || die "python3 required" 1
    mode="$cmd"
    python3 - "$state" "$mode" "$@" <<'PY'
import json, sys
path, mode = sys.argv[1], sys.argv[2]
args = sys.argv[3:]
with open(path) as f:
    obj = json.load(f)
gates = obj.setdefault("gates", {})
for a in args:
    if "=" in a:
        k, v = a.split("=", 1)
    else:
        k, v = a, "done"
    if mode == "mark" and ("=" not in a or v == ""):
        v = "done"
    if k == "stop_continuations":
        try:
            obj["stop_continuations"] = int(v)
        except ValueError:
            obj["stop_continuations"] = v
    elif k in ("skill", "issue", "phase", "next_step", "conversation_id"):
        obj[k] = int(v) if k == "issue" and str(v).isdigit() else v
    else:
        gate = k[5:] if k.startswith("gate.") else k
        gates[gate] = v
obj["gates"] = gates
with open(path, "w") as f:
    json.dump(obj, f, indent=2)
    f.write("\n")
print(json.dumps(obj, indent=2))
PY
    exit 0
    ;;
  *)
    die "unknown command: $cmd (start|set|mark|status|clear)" 2
    ;;
esac
