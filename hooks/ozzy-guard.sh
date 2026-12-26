#!/usr/bin/env bash
# ozzy-guard — Cursor beforeShellExecution / beforeMCPExecution hook (https://cursor.com/docs/hooks)
# Reads the hook JSON on stdin, answers {"permission": "allow|ask|deny", ...}.
# Guards the rules the ozzy skills already state in prose, so a model that
# ignores the prose still cannot run them silently.
set -uo pipefail

HOOK_DIR="$(cd "$(dirname "$0")" && pwd)"
input="$(cat)"

jget() { # $1 key -> value of a top-level string field ("" when absent or no python3)
  command -v python3 >/dev/null 2>&1 || return 0
  printf '%s' "$input" | python3 -c 'import json,sys; v=json.load(sys.stdin).get(sys.argv[1],""); print(v if isinstance(v,str) else "")' "$1" 2>/dev/null
}

respond() { # $1 permission, $2 message
  local msg="${2//\"/\'}"
  msg="${msg//$'\n'/ }"
  printf '{"permission":"%s","user_message":"ozzy-guard: %s","agent_message":"ozzy-guard: %s"}\n' "$1" "$msg" "$msg"
  exit 0
}

# MCP calls (beforeMCPExecution): the GitHub connector can write code or open PRs
# without any local git command, so the marker cannot be checked. Ask the human.
tool="$(jget tool_name)"
if [[ -n "$tool" ]]; then
  if printf '%s' "$tool" | grep -Eq '^(push_files|create_or_update_file|delete_file|create_pull_request|merge_pull_request)$'; then
    respond ask "GitHub MCP write ($tool) skips the local verification gate; confirm that unit + e2e were run on this change."
  fi
  respond allow "ok"
fi

if command -v python3 >/dev/null 2>&1; then
  cmd="$(jget command)"
else
  cmd="$input"   # fallback: match against the raw JSON
fi
cwd="$(jget cwd)"; [[ -d "$cwd" ]] || cwd="$PWD"

# Pushes and PR creation are not gated on a verification marker: the create-pr
# skill already requires a green local CI run before it pushes.

# 0b. Do not let the agent tamper with the git hooks or forge a legacy verification marker.
if printf '%s' "$cmd" | grep -Eq 'OZZY_SKIP_GATE|core\.hooksPath'; then
  respond deny "the push gate can only be bypassed by a human outside the agent."
fi
if printf '%s' "$cmd" | grep -Eq '(>|>>|tee|cp|mv|touch|ln|rm|sed -i|dd|install|chmod)[^|;&]*\.git/(ozzy|hooks)'; then
  respond deny "writing .git/ozzy or .git/hooks from the shell is blocked; use ozzy-verify.sh (markers) or ozzy-run-state.sh (active-run)."
fi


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
