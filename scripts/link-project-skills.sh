#!/usr/bin/env bash
# Replace PROJECT/.cursor/skills with a symlink to ozzy's skills tree, and
# symlink each ozzy subagent into PROJECT/.cursor/agents/ (other agents kept).
set -euo pipefail

OZZY_ROOT="${OZZY_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
SKILLS_TARGET="${OZZY_ROOT}/.cursor/skills"
PROJECT="${1:-}"

if [[ -z "$PROJECT" ]]; then
  echo "Usage: link-project-skills.sh /path/to/project" >&2
  exit 1
fi

PROJECT="$(cd "$PROJECT" && pwd)"
CURSOR_DIR="${PROJECT}/.cursor"
SKILLS="${CURSOR_DIR}/skills"
BACKUP="${CURSOR_DIR}/skills.pre-ozzy.$(date +%Y%m%d%H%M%S)"

mkdir -p "$CURSOR_DIR"

if [[ -L "$SKILLS" ]]; then
  current=$(readlink -f "$SKILLS" || true)
  if [[ "$current" == "$(readlink -f "$SKILLS_TARGET")" ]]; then
    echo "already linked: $SKILLS -> $SKILLS_TARGET"
    exit 0
  fi
  rm "$SKILLS"
elif [[ -d "$SKILLS" ]]; then
  mv "$SKILLS" "$BACKUP"
  echo "backed up existing skills -> $BACKUP"
elif [[ -e "$SKILLS" ]]; then
  echo "unexpected file at $SKILLS" >&2
  exit 1
fi

ln -sfn "$SKILLS_TARGET" "$SKILLS"
echo "linked $SKILLS -> $SKILLS_TARGET"

AGENTS_SRC="${OZZY_ROOT}/.cursor/agents"
if [[ -d "$AGENTS_SRC" ]]; then
  mkdir -p "${CURSOR_DIR}/agents"
  for f in "$AGENTS_SRC"/*.md; do
    [[ -e "$f" ]] || continue
    ln -sfn "$f" "${CURSOR_DIR}/agents/$(basename "$f")"
    echo "linked agent $(basename "$f")"
  done
fi

ROUTER="${OZZY_ROOT}/.cursor/rules/ozzy-router.mdc"
if [[ -f "$ROUTER" ]]; then
  mkdir -p "${CURSOR_DIR}/rules"
  ln -sfn "$ROUTER" "${CURSOR_DIR}/rules/ozzy-router.mdc"
  echo "linked ozzy-router.mdc"
fi
