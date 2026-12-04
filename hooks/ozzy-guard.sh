#!/usr/bin/env bash
# ozzy-guard — Cursor beforeShellExecution hook (https://cursor.com/docs/hooks)
# Reads {"command": "..."} on stdin, answers {"permission": "allow|ask|deny", ...}.
# Guards the rules the ozzy skills already state in prose, so a model that
# ignores the prose still cannot run them silently.
set -uo pipefail

input="$(cat)"
if command -v python3 >/dev/null 2>&1; then
  cmd="$(printf '%s' "$input" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("command",""))' 2>/dev/null)"
else
  cmd="$input"   # fallback: match against the raw JSON
fi

respond() { # $1 permission, $2 message
  local msg="${2//\"/\'}"
  printf '{"permission":"%s","user_message":"ozzy-guard: %s","agent_message":"ozzy-guard: %s"}\n' "$1" "$msg" "$msg"
  exit 0
}

# 1. Never hand-edit the generated schema from the shell (schema-via-migrations).
#    db/schema.rb and db/structure.sql are examples of generated schema files.
if printf '%s' "$cmd" | grep -Eq '(>|>>|tee|sed -i|perl -pi)[^|;&]*db/(schema\.rb|structure\.sql)'; then
  respond deny "the schema is only changed by running migrations (schema-via-migrations)."
fi

# 2. Read-only production logs: only docker ps / docker logs over the logs SSH user.
if printf '%s' "$cmd" | grep -Eq 'LOGS_SSH'; then
  if printf '%s' "$cmd" | grep -Eq 'docker (exec|run|stop|start|restart|rm|rmi|kill|inspect|compose|cp)|sudo|rm -'; then
    respond deny "only 'docker ps' and 'docker logs' are allowed on the logs host."
  fi
fi

# 3. Destructive git: ask the human first.
if printf '%s' "$cmd" | grep -Eq 'git push[^;&|]*(--force|--force-with-lease|[[:space:]]-f([[:space:]]|$))'; then
  respond ask "force push requested."
fi
if printf '%s' "$cmd" | grep -Eq 'git reset --hard|--no-verify|git clean -[a-z]*f'; then
  respond ask "destructive git command (reset --hard / clean -f / --no-verify)."
fi

# 4. Database wipes outside the dev stack.
if printf '%s' "$cmd" | grep -Eq 'db:(drop|reset|purge|schema:load)' \
   && printf '%s' "$cmd" | grep -Eq '(RAILS_ENV|NODE_ENV|APP_ENV|ENVIRONMENT)=production|DISABLE_DATABASE_ENVIRONMENT_CHECK'; then
  respond ask "database wipe with production env / environment check disabled."
fi

respond allow "ok"
