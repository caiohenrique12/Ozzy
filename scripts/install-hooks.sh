#!/usr/bin/env bash
# Install the ozzy hooks into a project:
#   .cursor/hooks/ozzy-guard.sh, ozzy-verify.sh   (Cursor safety hook; verify script used by fix)
#   .cursor/hooks.json                            (created only when missing)
#   <git hooks dir>/pre-push                      (no-op; replaces the old push lock, only when none exists)
set -euo pipefail
OZZY_ROOT="${OZZY_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
PROJECT="${1:-}"
[[ -n "$PROJECT" ]] || { echo "Usage: install-hooks.sh /path/to/project" >&2; exit 1; }

mkdir -p "$PROJECT/.cursor/hooks"
for f in ozzy-guard.sh ozzy-verify.sh; do
  cp -f "$OZZY_ROOT/hooks/$f" "$PROJECT/.cursor/hooks/$f"
  chmod +x "$PROJECT/.cursor/hooks/$f"
done
if [[ -f "$PROJECT/.cursor/hooks.json" ]]; then
  echo "$PROJECT/.cursor/hooks.json exists — merge hooks/hooks.json.example by hand (beforeShellExecution + beforeMCPExecution)"
else
  cp "$OZZY_ROOT/hooks/hooks.json.example" "$PROJECT/.cursor/hooks.json"
  echo "created $PROJECT/.cursor/hooks.json"
fi

if git -C "$PROJECT" rev-parse --git-dir >/dev/null 2>&1; then
  hooks_dir="$(git -C "$PROJECT" rev-parse --git-path hooks)"
  [[ "$hooks_dir" = /* ]] || hooks_dir="$PROJECT/$hooks_dir"
  if [[ -n "$(git -C "$PROJECT" config --get core.hooksPath || true)" ]]; then
    echo "core.hooksPath is set: add hooks/pre-push to that directory by hand (or call it from your hook manager)"
  elif [[ -e "$hooks_dir/pre-push" ]] && ! grep -q 'ozzy-pre-push' "$hooks_dir/pre-push"; then
    echo "$hooks_dir/pre-push exists — call hooks/pre-push from it by hand"
  else
    mkdir -p "$hooks_dir"
    cp -f "$OZZY_ROOT/hooks/pre-push" "$hooks_dir/pre-push"
    chmod +x "$hooks_dir/pre-push"
    echo "installed $hooks_dir/pre-push"
  fi
else
  echo "$PROJECT is not a git repository; pre-push layer skipped"
fi
echo "Optional: copy hooks/verify.env.example to $PROJECT/.ozzy/verify.env to pin the unit/e2e commands."
