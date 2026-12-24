#!/usr/bin/env bash
# Install / upgrade the ozzy hooks into a project:
#   .cursor/hooks/ozzy-guard.sh, ozzy-verify.sh, ozzy-stop.sh, ozzy-run-state.sh
#   .cursor/hooks.json   (created or safely merged with hooks/hooks.json.example)
#   <git hooks dir>/pre-push  (no-op; replaces the old push lock, only when none exists)
#
# Idempotent: re-running updates Ozzy scripts and upserts Ozzy hook entries
# without removing project-specific hooks.
set -euo pipefail
OZZY_ROOT="${OZZY_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
PROJECT="${1:-}"
[[ -n "$PROJECT" ]] || { echo "Usage: install-hooks.sh /path/to/project" >&2; exit 1; }

PROJECT="$(cd "$PROJECT" && pwd)"

mkdir -p "$PROJECT/.cursor/hooks"
for f in ozzy-guard.sh ozzy-verify.sh ozzy-stop.sh ozzy-run-state.sh; do
  cp -f "$OZZY_ROOT/hooks/$f" "$PROJECT/.cursor/hooks/$f"
  chmod +x "$PROJECT/.cursor/hooks/$f"
  echo "installed $PROJECT/.cursor/hooks/$f"
done

# Merge (or create) hooks.json so project-specific hooks are preserved.
python3 "$OZZY_ROOT/scripts/merge-hooks-json.py" \
  "$OZZY_ROOT/hooks/hooks.json.example" \
  "$PROJECT/.cursor/hooks.json"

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
