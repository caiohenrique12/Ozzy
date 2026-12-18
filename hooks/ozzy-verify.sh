#!/usr/bin/env bash
# ozzy-verify — writer of the "verified HEAD" marker. It no longer gates `git push`;
# only the fix skill still runs it.
#
#   ozzy-verify.sh run [--unit CMD] [--e2e CMD | --no-e2e REASON]
#       Needs a clean tree. Runs the unit command, then the e2e command (or records
#       why e2e is skipped). Only when everything exits 0, and the tree and HEAD are
#       unchanged, it writes <git-common-dir>/ozzy/verified-<HEAD sha>.
#   ozzy-verify.sh check [--clean] [SHA]
#       Exit 0 when SHA (default HEAD) has a valid marker; --clean also needs a clean tree.
#   ozzy-verify.sh status
#       Print the marker of HEAD, if any.
#
# Commands come from the project's Workspace profile (passed by the skill as args).
# A project can pin them in .ozzy/verify.env (committed), which then WINS over args,
# so an agent cannot swap in `true`:
#   OZZY_UNIT_CMD=make test
#   OZZY_E2E_CMD=make e2e
#   OZZY_E2E_REQUIRED=1        # optional: refuse --no-e2e
#
# Exit codes: 0 ok · 1 command failed / no valid marker · 2 usage or missing command ·
#             3 dirty tree · 4 tests changed the tree or HEAD.
set -uo pipefail

die() { echo "ozzy-verify: $*" >&2; exit "${2:-2}"; }

top="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not inside a git repository" 2
cd "$top" || exit 2
common="$(cd "$(git rev-parse --git-common-dir)" && pwd)"
mdir="$common/ozzy"

is_clean() { [[ -z "$(git status --porcelain --untracked-files=all 2>/dev/null)" ]]; }
tree_of() { git rev-parse --verify -q "$1^{tree}" 2>/dev/null; }
conf_get() { # $1 key -> value from .ozzy/verify.env (no sourcing, quotes stripped)
  [[ -f .ozzy/verify.env ]] || return 0
  sed -n "s/^$1=//p" .ozzy/verify.env | head -1 | sed -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'\$/\1/"
}
marker_field() { sed -n "s/^$2=//p" "$1" | head -1; }

check() {
  local clean=0 sha=""
  while [[ $# -gt 0 ]]; do
    case "$1" in --clean) clean=1 ;; *) sha="$1" ;; esac; shift
  done
  sha="$(git rev-parse --verify -q "${sha:-HEAD}^{commit}")" || { echo "unknown revision" >&2; return 1; }
  local f="$mdir/verified-$sha"
  [[ -f "$f" ]] || { echo "no verification marker for ${sha:0:10}" >&2; return 1; }
  [[ "$(marker_field "$f" sha)" == "$sha" ]] || { echo "marker does not match ${sha:0:10}" >&2; return 1; }
  [[ "$(marker_field "$f" tree)" == "$(tree_of "$sha")" ]] || { echo "marker tree does not match ${sha:0:10}" >&2; return 1; }
  [[ "$(marker_field "$f" unit_exit)" == "0" ]] || { echo "marker records a failed unit run" >&2; return 1; }
  if (( clean )) && ! is_clean; then
    echo "working tree is dirty (uncommitted changes after verification of ${sha:0:10})" >&2; return 1
  fi
  return 0
}

tail_log() { echo "--- last 60 lines of $1 ---"; tail -n 60 "$1"; }

run() {
  local unit_arg="" e2e_arg="" skip_reason="" have_skip=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --unit) unit_arg="${2:-}"; shift ;;
      --e2e) e2e_arg="${2:-}"; shift ;;
      --no-e2e) skip_reason="${2:-}"; have_skip=1; shift ;;
      *) die "unknown argument: $1" 2 ;;
    esac; shift
  done
  is_clean || die "working tree is dirty; commit (or discard) the changes first, the marker is bound to a commit" 3

  local unit e2e required
  unit="$(conf_get OZZY_UNIT_CMD)"; [[ -n "$unit" ]] || unit="$unit_arg"
  e2e="$(conf_get OZZY_E2E_CMD)";   [[ -n "$e2e" ]]  || e2e="$e2e_arg"
  required="$(conf_get OZZY_E2E_REQUIRED)"
  [[ -n "$unit" ]] || die "no unit command: pass --unit '<cmd>' or set OZZY_UNIT_CMD in .ozzy/verify.env" 2
  if [[ -z "$e2e" ]]; then
    [[ "$required" == "1" ]] && die "OZZY_E2E_REQUIRED=1 but no e2e command is configured" 2
    (( have_skip )) && [[ -n "$skip_reason" ]] || die "no e2e command: pass --e2e '<cmd>' or --no-e2e '<reason>' (the reason is recorded)" 2
  elif (( have_skip )); then
    [[ "$required" == "1" ]] && die "OZZY_E2E_REQUIRED=1: --no-e2e is not allowed" 2
    [[ -n "$skip_reason" ]] || die "--no-e2e needs a reason" 2
    e2e=""
  fi

  local sha tree
  sha="$(git rev-parse HEAD)"; tree="$(tree_of HEAD)"
  mkdir -p "$mdir" || exit 2
  rm -f "$mdir/verified-$sha"

  local log="$mdir/last-unit.log" rc
  echo "ozzy-verify: unit  → $unit"
  bash -c "$unit" >"$log" 2>&1; rc=$?
  if (( rc != 0 )); then tail_log "$log"; echo "ozzy-verify: FAILED unit (exit $rc); no marker written" >&2; exit 1; fi

  local e2e_status="skipped" e2e_note="$skip_reason"
  if [[ -n "$e2e" ]]; then
    log="$mdir/last-e2e.log"
    echo "ozzy-verify: e2e   → $e2e"
    bash -c "$e2e" >"$log" 2>&1; rc=$?
    if (( rc != 0 )); then tail_log "$log"; echo "ozzy-verify: FAILED e2e (exit $rc); no marker written" >&2; exit 1; fi
    e2e_status="ran"; e2e_note="$e2e"
  else
    echo "ozzy-verify: e2e   skipped — $skip_reason"
  fi

  [[ "$(git rev-parse HEAD)" == "$sha" ]] || die "HEAD moved while verifying; no marker written" 4
  is_clean || die "the test run changed the working tree (ignore generated files); no marker written" 4

  local tmp="$mdir/.tmp-$$"
  {
    echo "sha=$sha"
    echo "tree=$tree"
    echo "branch=$(git rev-parse --abbrev-ref HEAD)"
    echo "time=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "unit_cmd=$unit"
    echo "unit_exit=0"
    echo "e2e=$e2e_status"
    echo "e2e_note=$e2e_note"
  } >"$tmp" && mv "$tmp" "$mdir/verified-$sha"
  echo "ozzy-verify: VERIFIED ${sha:0:10} (unit ok, e2e $e2e_status)"
}

case "${1:-}" in
  run) shift; run "$@" ;;
  check) shift; check "$@" ;;
  status)
    sha="$(git rev-parse HEAD)"
    if [[ -f "$mdir/verified-$sha" ]]; then cat "$mdir/verified-$sha"; else echo "no marker for ${sha:0:10}"; exit 1; fi ;;
  *) sed -n '2,22p' "$0"; exit 2 ;;
esac
