#!/usr/bin/env bash
# Validate ozzy skills and subagents:
# - every SKILL.md has frontmatter with `name` (== folder name) and `description`
# - every .cursor/agents/*.md has `name` and `description`
# - relative markdown links inside skills point to existing files
set -uo pipefail

OZZY_ROOT="${OZZY_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0

frontmatter() { awk 'NR==1 && $0!="---"{exit} NR>1 && $0=="---"{exit} NR>1{print}' "$1"; }

check_file() { # $1 file, $2 expected name (or empty)
  local f="$1" expected="$2" fm name
  fm="$(frontmatter "$f")"
  if [[ -z "$fm" ]]; then echo "FAIL $f: missing frontmatter"; fail=1; return; fi
  name="$(printf '%s\n' "$fm" | sed -n 's/^name:[[:space:]]*//p' | head -1)"
  if [[ -z "$name" ]]; then echo "FAIL $f: missing name"; fail=1; fi
  if [[ -n "$expected" && "$name" != "$expected" ]]; then
    echo "FAIL $f: name '$name' != folder '$expected'"; fail=1
  fi
  if ! printf '%s\n' "$fm" | grep -q '^description:'; then
    echo "FAIL $f: missing description"; fail=1
  fi
}

while IFS= read -r f; do
  check_file "$f" "$(basename "$(dirname "$f")")"
  dir="$(dirname "$f")"
  # relative links: [text](path) excluding http(s), anchors and mailto
  while IFS= read -r link; do
    target="${link%%#*}"
    [[ -z "$target" ]] && continue
    [[ -e "$dir/$target" ]] || { echo "FAIL $f: broken link -> $link"; fail=1; }
  done < <(grep -o '](\([^)]*\))' "$f" | sed 's/^](//; s/)$//' | grep -Ev '^(https?:|#|mailto:)' || true)
done < <(find "$OZZY_ROOT/.cursor/skills" -name SKILL.md -not -path '*/_reference/*' | sort)

for f in "$OZZY_ROOT"/.cursor/agents/*.md; do
  [[ -e "$f" ]] || continue
  check_file "$f" "$(basename "$f" .md)"
done

# every agent `model:` pin must appear in the models.md defaults table, so the
# frontmatter and the policy cannot drift apart silently
models_md="$OZZY_ROOT/.cursor/skills/_reference/models.md"
for f in "$OZZY_ROOT"/.cursor/agents/*.md; do
  [[ -e "$f" ]] || continue
  pin="$(frontmatter "$f" | sed -n 's/^model:[[:space:]]*//p' | head -1)"
  [[ -z "$pin" || "$pin" == "inherit" ]] && continue
  if ! grep -qF "\`$pin\`" "$models_md"; then
    echo "FAIL $f: model pin '$pin' not listed in _reference/models.md"; fail=1
  fi
done

if [[ $fail -eq 0 ]]; then echo "ok: skills and agents valid"; fi
exit $fail
