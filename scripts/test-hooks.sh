#!/usr/bin/env bash
# Test the ozzy push lock in a throwaway git repo (no network, nothing outside $TMPDIR).
# Covers: ozzy-guard.sh decisions, ozzy-verify.sh run/check, and the real pre-push hook.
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

# --- guard: push lock ----------------------------------------------------------
expect "push without marker is denied"            deny  "$(perm 'git push origin main')"
expect "push with -c/-C options, no marker"       deny  "$(perm "git -C . -c credential.helper='!gh auth git-credential' push -u origin HEAD")"
expect "bash -c wrapper, no marker"               deny  "$(perm "bash -c 'git push'")"
expect "gh pr create without marker is denied"    deny  "$(perm 'gh pr create --title x --body y')"

"$V" run --unit 'true' --no-e2e 'unit-only test repo' >/dev/null || bad "verify run (setup)" "exit $?"
expect "valid marker allows push"                 allow "$(perm 'git push -u origin HEAD')"
expect "valid marker allows gh pr create"         allow "$(perm 'gh pr create --title x --body y')"

echo dirty >> a.txt
expect "dirty tree with a valid marker is denied" deny  "$(perm 'git push origin HEAD')"
echo new > untracked.txt
git checkout -q -- a.txt
expect "untracked file is also dirty"             deny  "$(perm 'git push origin HEAD')"
rm -f untracked.txt
expect "clean again is allowed"                   allow "$(perm 'git push origin HEAD')"
expect "force push with a valid marker still asks" ask  "$(perm 'git push --force origin HEAD')"

git commit -q --allow-empty -m two
expect "marker for another SHA is denied"         deny  "$(perm 'git push origin HEAD')"

# --- guard: things that must keep working --------------------------------------
for c in 'git status' 'git log --oneline -5' 'git commit -m "docs: run git push later"' 'git diff main...HEAD' \
         'git pull --ff-only' 'git push --dry-run origin HEAD' 'git push origin --delete old-branch' 'ls -la' 'make test' 'gh pr view 3'; do
  expect "non-push allowed: $c" allow "$(perm "$c")"
done
expect "force push without a marker is denied"    deny  "$(perm 'git push --force origin HEAD')"   # unverified → deny first

# --- guard: anti-forge -----------------------------------------------------------
expect "OZZY_SKIP_GATE from the agent is denied"  deny  "$(perm 'OZZY_SKIP_GATE=1 git status')"
expect "writing a marker by hand is denied"       deny  "$(perm 'echo sha=x > .git/ozzy/verified-abc')"
expect "editing .git/hooks is denied"             deny  "$(perm 'rm .git/hooks/pre-push')"
expect "changing core.hooksPath is denied"        deny  "$(perm 'git config core.hooksPath /dev/null')"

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
git push -q origin HEAD:refs/heads/work >/dev/null 2>&1; expect "pre-push blocks an unverified push" 1 "$?"
"$V" run --unit true --no-e2e 'pre-push test' >/dev/null
git push -q origin HEAD:refs/heads/work >/dev/null 2>&1; expect "pre-push allows the verified tip" 0 "$?"
git commit -q --allow-empty -m five
git push -q origin HEAD:refs/heads/work >/dev/null 2>&1; expect "pre-push blocks the new unverified tip" 1 "$?"
OZZY_SKIP_GATE=1 git push -q origin HEAD:refs/heads/work >/dev/null 2>&1; expect "human bypass OZZY_SKIP_GATE=1 works" 0 "$?"
git push -q origin --delete work >/dev/null 2>&1; expect "branch deletion is not gated" 0 "$?"

echo; echo "$pass passed, $fail failed"
[[ $fail -eq 0 ]]
