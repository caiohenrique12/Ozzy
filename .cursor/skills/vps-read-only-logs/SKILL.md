---
name: vps-read-only-logs
description: >-
  Reads Docker logs on a VPS over a read-only SSH user, summarizes them with
  the log-summarizer subagent, and writes an investigation markdown with Grok.
  Use when the user asks to read production logs, VPS or server logs,
  container logs, or to explain a production error from docker logs.
metadata:
  argument-hint: "[app] [web|jobs|proxy|redis|...] [symptom]"
---

# VPS read-only logs

You are the orchestrator. You fetch logs. You do not summarize them and you do not write the investigation note.

1. **`log-summarizer`** (Composer 2.5 standard, frontmatter) reads the log and summarizes it.
2. **Grok** (`grok-4.7-medium`, standard speed; Fast is 2× and opt-in only) writes the markdown that explains the problem, a simulation to replicate the bug or observe the behavior, and a possible solution.

Aliases live in [models.md](../_reference/models.md).

If either slug is missing from this session's Task model list, stop and say which slug is missing. Do not substitute another model.

## SSH

Host and key come from the environment. There are no built-in defaults (no
host, IP, user, or key path). Source the first file that exists, without
printing it:

```bash
# 1) ./.env in the open workspace, else 2) the Ozzy repo root .env
if [ -f ./.env ]; then
  ENV_FILE=./.env
elif [ -f "${OZZY_ROOT}/.env" ]; then
  ENV_FILE="${OZZY_ROOT}/.env"
fi
if [ -n "${ENV_FILE:-}" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$ENV_FILE"
  set +a
fi

if [ -z "${LOGS_SSH_TARGET:-}" ] || [ -z "${LOGS_SSH_KEY:-}" ]; then
  echo "LOGS_SSH_TARGET and LOGS_SSH_KEY are unset. Copy .env.example to .env (in the project or the Ozzy repo) and fill them in, or export them. Then retry."
  exit 1
fi

LOGS_SSH=(ssh -i "$LOGS_SSH_KEY" -o IdentitiesOnly=yes -o BatchMode=yes "$LOGS_SSH_TARGET")

"${LOGS_SSH[@]}" "docker ps --format '{{.Names}} {{.Status}}'"
```

`OZZY_ROOT` is the directory that holds this skill kit when it is not the open workspace. If neither file exists and the variables are not already exported, stop and ask — do not invent a host, user, IP, or key path.

Allowed remote commands are only `docker ps` and `docker logs`. No `sudo`. No `docker exec`, `run`, `stop`, `rm`, `inspect`, or `compose`.

If SSH says the key is locked or `Permission denied (publickey)`, stop and tell the user to run `ssh-add "$LOGS_SSH_KEY"` on their machine. Never read, print, copy or ask for the private key.

## Fetch

1. Run `docker ps` and pick the container for the user's app and role. Take the default service name from the project's deploy config (see `AGENTS.md`); default role `web`.
2. Names may include a deploy sha or suffix. Match prefixes like `<service>-web-`, `<service>-worker-` / `jobs-`, the reverse proxy container, and accessory containers named in the deploy config.
3. Pull a bounded excerpt, default 400 lines:

```bash
"${LOGS_SSH[@]}" "docker logs --tail 400 --timestamps CONTAINER"
```

4. Save stdout and stderr to `/tmp/vps-read-only-logs/<utc-timestamp>-<container>.log`. Do not commit this file. Do not paste the raw log into the chat.

## log-summarizer, then Grok

Launch the two subagents one after the other (the second needs the first's
summary). Pass the log path and the user's symptom. Do not pass SSH keys or
host details.

**`log-summarizer`**: launch **without** a Task `model`. Read the log file. Return only a summary: timeline, the failing request or job, the error and stack, the lines that matter (quoted, redacted), and what the log does not prove. No root-cause essay. No markdown file.

**Grok** (Task `generalPurpose`, `model: grok-4.7-medium`; escalate once to
`grok-4.7-high` only if the note cannot explain the log evidence): read that summary and the application code it points at. Write `tmp/log-investigations/YYYY-MM-DD-<short-slug>.md` in the current project using [template.md](template.md). The note must explain the problem, include a simulation that shows how to replicate the bug or how to observe the behavior, and give a possible solution. Do not edit application code.

Redact passwords, tokens, API keys, `Authorization` headers, and database URLs before they are written. Quote log lines; do not invent lines that are not in the file.

Tell the user the markdown path and the conclusion in a few sentences. Do not dump the raw log.
