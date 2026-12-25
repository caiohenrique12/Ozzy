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
CURSOR_DIR="${PROJECT}/.cursor"
DEST="${CURSOR_DIR}/skills"

mkdir -p "$CURSOR_DIR"

if [[ -L "$DEST" ]]; then
  rm "$DEST"
elif [[ -e "$DEST" && ! -d "$DEST" ]]; then
  echo "unexpected file at $DEST" >&2
  exit 1
fi

mkdir -p "$DEST"

if [[ "$LINK" -eq 1 ]]; then
  for d in "$SRC"/*/; do
    name=$(basename "$d")
    ln -sfn "$d" "${DEST}/${name}"
    echo "linked ${name}"
  done
elif command -v rsync >/dev/null 2>&1; then
  rsync -a --delete "$SRC/" "$DEST/"
  echo "rsynced skills -> ${DEST}"
else
  # Fallback when rsync is unavailable (still idempotent: wipe dest skills first).
  find "$DEST" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
  cp -a "$SRC"/. "$DEST"/
  echo "copied skills (cp -a) -> ${DEST}"
fi


if [[ -d "$AGENTS_SRC" ]]; then
  AGENTS_DEST="${PROJECT}/.cursor/agents"
  mkdir -p "$AGENTS_DEST"
  for f in "$AGENTS_SRC"/*.md; do
    [[ -e "$f" ]] || continue
    name=$(basename "$f")
    agent_dest="${AGENTS_DEST}/${name}"
    if [[ -L "$agent_dest" || ( -e "$agent_dest" && ! -f "$agent_dest" ) ]]; then
      rm -f "$agent_dest"
    fi
    if [[ "$LINK" -eq 1 ]]; then
      ln -sfn "$f" "$agent_dest"
      echo "linked agent ${name}"
    else
      cp -f "$f" "$agent_dest"
      echo "copied agent ${name}"
    fi
  done
fi
