#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: sync-to-project.sh PROJECT_DIR [--link]

Copy (default) or symlink the full ozzy .cursor/skills tree into PROJECT_DIR/.cursor/skills,
and each ozzy subagent (.cursor/agents/*.md) into PROJECT_DIR/.cursor/agents/
(project-only agents with other names are left untouched).

Environment:
  OZZY_ROOT  Override hub location (default: parent of scripts/)
EOF
}

OZZY_ROOT="${OZZY_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
SRC="${OZZY_ROOT}/.cursor/skills"
AGENTS_SRC="${OZZY_ROOT}/.cursor/agents"
LINK=0
PROJECT=""

for arg in "$@"; do
  case "$arg" in
    --link) LINK=1 ;;
    -h|--help) usage; exit 0 ;;
    *)
      if [[ -z "$PROJECT" ]]; then
        PROJECT="$arg"
      else
        echo "Unknown argument: $arg" >&2
        usage
        exit 1
      fi
      ;;
  esac
done

if [[ -z "$PROJECT" ]]; then
  usage
  exit 1
fi

PROJECT="$(cd "$PROJECT" && pwd)"
DEST="${PROJECT}/.cursor/skills"
mkdir -p "$DEST"

if [[ "$LINK" -eq 1 ]]; then
  for d in "$SRC"/*/; do
    name=$(basename "$d")
    ln -sfn "$d" "${DEST}/${name}"
    echo "linked ${name}"
  done
else
  rsync -a --delete "$SRC/" "$DEST/"
  echo "rsynced skills -> ${DEST}"
fi

if [[ -d "$AGENTS_SRC" ]]; then
  AGENTS_DEST="${PROJECT}/.cursor/agents"
  mkdir -p "$AGENTS_DEST"
  for f in "$AGENTS_SRC"/*.md; do
    [[ -e "$f" ]] || continue
    name=$(basename "$f")
    if [[ "$LINK" -eq 1 ]]; then
      ln -sfn "$f" "${AGENTS_DEST}/${name}"
      echo "linked agent ${name}"
    else
      cp -f "$f" "${AGENTS_DEST}/${name}"
      echo "copied agent ${name}"
    fi
  done
fi
