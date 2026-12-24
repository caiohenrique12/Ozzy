#!/usr/bin/env bash
# Test the ozzy hooks in a throwaway git repo (no network, nothing outside $TMPDIR).
# Covers: ozzy-guard.sh, ozzy-verify.sh, ozzy-stop.sh, ozzy-run-state.sh,
# hooks.json merge, and the real pre-push hook.
set -uo pipefail
OZZY_ROOT="${OZZY_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
command -v python3 >/dev/null 2>&1 || { echo "test-hooks needs python3"; exit 2; }

T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
git init -q --bare "$T/remote.git"
git init -q -b main "$T/repo" && cd "$T/repo" || exit 2
git remote add origin "$T/remote.git"
bash "$OZZY_ROOT/scripts/install-hooks.sh" "$T/repo" >/dev/null
printf '.cursor/\n' >> .git/info/exclude        # installed files are not project changes
echo one > a.txt && git add a.txt && git commit -qm one
G=.cursor/hooks/ozzy-guard.sh; V=.cursor/hooks/ozzy-verify.sh
S=.cursor/hooks/ozzy-stop.sh; R=.cursor/hooks/ozzy-run-state.sh

pass=0; fail=0
ok()  { pass=$((pass+1)); printf 'PASS  %s\n' "$1"; }
bad() { fail=$((fail+1)); printf 'FAIL  %s (%s)\n' "$1" "$2"; }
perm() { # $1 command -> permission from the guard
  python3 -c 'import json,sys; print(json.dumps({"command":sys.argv[1],"cwd":sys.argv[2],"sandbox":False}))' "$1" "$PWD" \
    | "$G" | python3 -c 'import json,sys; print(json.load(sys.stdin)["permission"])'
}
mcp() { python3 -c 'import json,sys; print(json.dumps({"tool_name":sys.argv[1],"tool_input":"{}","mcp_server_name":"github"}))' "$1" | "$G" \
    | python3 -c 'import json,sys; print(json.load(sys.stdin)["permission"])'; }
expect() { # $1 label, $2 expected, $3 actual
  [[ "$2" == "$3" ]] && ok "$1" || bad "$1" "expected $2, got $3"; }
stop_out() { # stdin payload optional via $1 file; default minimal completed
  local payload="${1:-}"
  if [[ -n "$payload" ]]; then
    cat "$payload" | "$S"
  else
    printf '%s\n' '{"status":"completed","loop_count":0}' | "$S"
  fi
}
has_followup() {
  python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if d.get("followup_message") else 1)'
}
no_followup() {
  python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if not d.get("followup_message") else 1)'
}

# --- guard: no push lock ---------------------------------------------------------
# Pushes and PR creation are gated by the create-pr skill's green local CI,
# not by a verification marker.
expect "push without marker is allowed"            allow "$(perm 'git push origin main')"
expect "push with -c/-C options, no marker"       allow "$(perm "git -C . -c credential.helper='!gh auth git-credential' push -u origin HEAD")"
expect "bash -c wrapper, no marker"               allow "$(perm "bash -c 'git push'")"
expect "gh pr create without marker is allowed"   allow "$(perm 'gh pr create --title x --body y')"
echo dirty >> a.txt
expect "push with a dirty tree is allowed"        allow "$(perm 'git push origin HEAD')"
git checkout -q -- a.txt
expect "force push without a marker still asks"   ask   "$(perm 'git push --force origin HEAD')"
mv .cursor/hooks/ozzy-verify.sh "$T/verify.bak"
expect "push allowed when ozzy-verify.sh is missing" allow "$(perm 'git push -u origin HEAD')"
mv "$T/verify.bak" .cursor/hooks/ozzy-verify.sh

# --- guard: things that must keep working --------------------------------------
for c in 'git status' 'git log --oneline -5' 'git commit -m "docs: run git push later"' 'git diff main...HEAD' \
         'git pull --ff-only' 'git push --dry-run origin HEAD' 'git push origin --delete old-branch' 'ls -la' 'make test' 'gh pr view 3'; do
  expect "non-push allowed: $c" allow "$(perm "$c")"
done
expect "force push with lease still asks"         ask   "$(perm 'git push --force-with-lease origin HEAD')"

# --- guard: anti-forge -----------------------------------------------------------
expect "OZZY_SKIP_GATE from the agent is denied"  deny  "$(perm 'OZZY_SKIP_GATE=1 git status')"
expect "writing a marker by hand is denied"       deny  "$(perm 'echo sha=x > .git/ozzy/verified-abc')"
expect "editing .git/hooks is denied"             deny  "$(perm 'rm .git/hooks/pre-push')"
expect "changing core.hooksPath is denied"        deny  "$(perm 'git config core.hooksPath /dev/null')"
# run-state helper itself is allowed (command string does not write .git/ozzy inline)
expect "ozzy-run-state.sh invocation is allowed"  allow "$(perm '.cursor/hooks/ozzy-run-state.sh start --skill implement')"

# --- guard: MCP ---------------------------------------------------------------------
expect "MCP push_files asks"                      ask   "$(mcp push_files)"
expect "MCP create_pull_request asks"             ask   "$(mcp create_pull_request)"
expect "MCP read tool is allowed"                 allow "$(mcp get_file_contents)"

# --- verify script -------------------------------------------------------------------
"$V" run --unit 'true' --no-e2e 'reason' >/dev/null; expect "verify run on clean tree exits 0" 0 "$?"
"$V" check --clean; expect "check --clean passes after run" 0 "$?"
echo x >> a.txt; "$V" run --unit true --no-e2e r >/dev/null 2>&1; expect "verify refuses a dirty tree (exit 3)" 3 "$?"
git checkout -q -- a.txt
git commit -q --allow-empty -m three
"$V" run --unit 'exit 1' --no-e2e r >/dev/null 2>&1; expect "failing unit writes no marker (exit 1)" 1 "$?"
"$V" check >/dev/null 2>&1; expect "…and check fails" 1 "$?"
"$V" run --unit true >/dev/null 2>&1; expect "missing e2e decision is a usage error (exit 2)" 2 "$?"
"$V" run --unit true --e2e 'exit 1' >/dev/null 2>&1; expect "failing e2e writes no marker (exit 1)" 1 "$?"
"$V" run --unit true --e2e true >/dev/null 2>&1; expect "unit + e2e green → marker" 0 "$?"
grep -q '^e2e=ran' "$(git rev-parse --git-common-dir)/ozzy/verified-$(git rev-parse HEAD)"; expect "marker records e2e=ran" 0 "$?"
git commit -q --allow-empty -m four
"$V" run --unit 'echo gen > generated.log' --no-e2e r >/dev/null 2>&1; expect "tests that dirty the tree write no marker (exit 4)" 4 "$?"
rm -f generated.log
mkdir -p .ozzy; printf 'OZZY_UNIT_CMD=exit 1\n' > .ozzy/verify.env; git add .ozzy; git commit -qm conf
"$V" run --unit true --no-e2e r >/dev/null 2>&1; expect "project verify.env wins over --unit true" 1 "$?"
printf 'OZZY_UNIT_CMD=true\nOZZY_E2E_REQUIRED=1\n' > .ozzy/verify.env; git add .ozzy; git commit -qm conf2
"$V" run --no-e2e 'skip' >/dev/null 2>&1; expect "OZZY_E2E_REQUIRED=1 forbids --no-e2e (exit 2)" 2 "$?"
git rm -q -r .ozzy && git commit -qm noconf

# --- real pre-push hook --------------------------------------------------------------
# The installed pre-push hook no longer blocks pushes that have no marker.
git push -q origin HEAD:refs/heads/work >/dev/null 2>&1; expect "pre-push allows a push without a marker" 0 "$?"
git commit -q --allow-empty -m five
git push -q origin HEAD:refs/heads/work >/dev/null 2>&1; expect "pre-push allows the next tip without a marker" 0 "$?"
git push -q origin --delete work >/dev/null 2>&1; expect "branch deletion still works" 0 "$?"

# --- hooks.json install contents -----------------------------------------------------
python3 - <<'PY'
import json, sys
h=json.load(open(".cursor/hooks.json"))
events=h.get("hooks") or {}
ok = (
  any("ozzy-guard.sh" in (e.get("command") or "") for e in events.get("beforeShellExecution", []))
  and any("ozzy-stop.sh" in (e.get("command") or "") for e in events.get("stop", []))
  and (events.get("stop") or [{}])[0].get("loop_limit") == 3
)
sys.exit(0 if ok else 1)
PY
expect "hooks.json includes guard + stop (loop_limit 3)" 0 "$?"

# --- hooks.json merge preserves project hooks ----------------------------------------
python3 - <<'PY'
import json
path=".cursor/hooks.json"
h=json.load(open(path))
h.setdefault("hooks", {}).setdefault("afterFileEdit", []).append(
  {"command": ".cursor/hooks/project-format.sh"}
)
# Simulate an older Ozzy stop without loop_limit to ensure upsert updates it
h["hooks"]["stop"] = [{"command": ".cursor/hooks/ozzy-stop.sh"}]
json.dump(h, open(path,"w"), indent=2)
PY
bash "$OZZY_ROOT/scripts/install-hooks.sh" "$T/repo" >/dev/null
python3 - <<'PY'
import json, sys
h=json.load(open(".cursor/hooks.json"))
hooks=h["hooks"]
has_project = any(
  (e.get("command") or "").endswith("project-format.sh")
  for e in hooks.get("afterFileEdit", [])
)
stops = hooks.get("stop") or []
ozzy_stops = [e for e in stops if "ozzy-stop.sh" in (e.get("command") or "")]
ok = has_project and len(ozzy_stops) == 1 and ozzy_stops[0].get("loop_limit") == 3
sys.exit(0 if ok else 1)
PY
expect "merge keeps project hooks and upserts ozzy-stop" 0 "$?"

# --- run-state + stop hook -----------------------------------------------------------
out="$(stop_out)"; printf '%s' "$out" | no_followup
expect "stop is no-op without active-run.json" 0 "$?"

"$R" start --skill implement --issue 42 >/dev/null
[[ -f "$(git rev-parse --git-common-dir)/ozzy/active-run.json" ]]
expect "run-state start writes active-run.json" 0 "$?"

out="$(stop_out)"
printf '%s' "$out" | has_followup
expect "stop followups when gates pending" 0 "$?"
printf '%s' "$out" | grep -q 'local_ci'
expect "followup mentions pending gate" 0 "$?"

# Cap at 3 continuations (script counter; loop_limit in hooks.json is separate)
"$R" clear >/dev/null
"$R" start --skill implement >/dev/null
for i in 1 2 3; do
  out="$(stop_out)"
  printf '%s' "$out" | has_followup || { bad "continuation $i should follow up" "no followup"; break; }
done
# After 3 bumps, stop_continuations == 3 → next stop is no-op
out="$(stop_out)"
printf '%s' "$out" | no_followup
expect "stop caps at 3 continuations" 0 "$?"

"$R" clear >/dev/null
"$R" start --skill implement >/dev/null
"$R" mark local_ci post_fix_verify >/dev/null
out="$(stop_out)"
printf '%s' "$out" | no_followup
expect "stop no-op when all gates done" 0 "$?"

"$R" clear >/dev/null
"$R" start --skill implement >/dev/null
"$R" set next_step='run make run_ci then mark local_ci' >/dev/null
"$R" mark local_ci >/dev/null
"$R" mark post_fix_verify=skipped >/dev/null
out="$(stop_out)"
printf '%s' "$out" | no_followup
expect "skipped post_fix_verify counts as complete" 0 "$?"
"$R" clear >/dev/null
expect "run-state clear removes active-run" 0 "$?"
[[ ! -f "$(git rev-parse --git-common-dir)/ozzy/active-run.json" ]]
expect "active-run.json gone after clear" 0 "$?"

# stop honors aborted status (user pressed stop)
"$R" start --skill implement >/dev/null
out="$(printf '%s\n' '{"status":"aborted","loop_count":0}' | "$S")"
printf '%s' "$out" | no_followup
expect "stop no-op on status aborted" 0 "$?"
out="$(printf '%s\n' '{"status":"error","loop_count":0}' | "$S")"
printf '%s' "$out" | no_followup
expect "stop no-op on status error" 0 "$?"
"$R" clear >/dev/null

# stale active-run TTL removes file and no-ops
"$R" start --skill implement >/dev/null
state_file="$(git rev-parse --git-common-dir)/ozzy/active-run.json"
python3 - "$state_file" <<'PY'
import json, datetime, sys
p = sys.argv[1]
with open(p) as f:
    d = json.load(f)
d["started_at"] = "2020-01-01T00:00:00Z"
with open(p, "w") as f:
    json.dump(d, f, indent=2)
    f.write("\n")
PY
out="$(stop_out)"
printf '%s' "$out" | no_followup
[[ ! -f "$state_file" ]]
expect "stale active-run TTL clears file and no-ops" 0 "$?"

# missing started_at clears stale run
"$R" start --skill implement >/dev/null
python3 - "$state_file" <<'PY'
import json, sys
p = sys.argv[1]
with open(p) as f:
    d = json.load(f)
del d["started_at"]
with open(p, "w") as f:
    json.dump(d, f, indent=2)
    f.write("\n")
PY
out="$(stop_out)"
printf '%s' "$out" | no_followup
[[ ! -f "$state_file" ]]
expect "missing started_at clears active-run" 0 "$?"

# personal-hook cwd: resolve repo via CURSOR_PROJECT_DIR / workspace_roots
"$R" start --skill implement >/dev/null
out="$(cd /tmp && env CURSOR_PROJECT_DIR="$T/repo" printf '%s\n' "{\"status\":\"completed\",\"loop_count\":0,\"workspace_roots\":[\"$T/repo\"]}" | "$T/repo/$S")"
printf '%s' "$out" | has_followup
expect "stop resolves repo from CURSOR_PROJECT_DIR outside project cwd" 0 "$?"
"$R" clear >/dev/null

# workspace_roots only (no CURSOR_PROJECT_DIR)
"$R" start --skill implement >/dev/null
out="$(cd /tmp && printf '%s\n' "{\"status\":\"completed\",\"loop_count\":0,\"workspace_roots\":[\"$T/repo\"]}" | "$T/repo/$S")"
printf '%s' "$out" | has_followup
expect "stop resolves repo from workspace_roots outside project cwd" 0 "$?"
"$R" clear >/dev/null

export CURSOR_PROJECT_DIR="$T/repo"
"$R" start --skill implement >/dev/null
out="$(cd /tmp && env CURSOR_PROJECT_DIR="$T/repo" "$T/repo/$R" status)"
printf '%s' "$out" | grep -q implement
expect "run-state status works via CURSOR_PROJECT_DIR" 0 "$?"
"$R" clear >/dev/null
unset CURSOR_PROJECT_DIR

# conversation binding: different conversation_id is no-op
"$R" start --skill implement --conversation-id conv-a >/dev/null
out="$(printf '%s\n' '{"status":"completed","loop_count":0,"conversation_id":"conv-b","workspace_roots":[]}' | "$S")"
printf '%s' "$out" | no_followup
expect "stop no-op when conversation_id mismatches" 0 "$?"
"$R" clear >/dev/null

# Idempotent upgrade path (sync not required here; install-hooks twice is enough)
bash "$OZZY_ROOT/scripts/install-hooks.sh" "$T/repo" >/dev/null
bash "$OZZY_ROOT/scripts/install-hooks.sh" "$T/repo" >/dev/null
[[ -x .cursor/hooks/ozzy-stop.sh && -x .cursor/hooks/ozzy-run-state.sh ]]
expect "install-hooks idempotent and installs stop+run-state" 0 "$?"

echo; echo "$pass passed, $fail failed"
[[ $fail -eq 0 ]]
