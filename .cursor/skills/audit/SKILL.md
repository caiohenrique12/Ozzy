---
name: audit
description: >-
  Collects bounded excerpts from Rails and Sidekiq logs (local Docker dev or
  production containers via read-only SSH), summarizes them with the read-only
  log-summarizer subagent, and writes a short audit markdown. Use when the user
  asks to audit logs, summarize Rails or Sidekiq output, or review recent
  app/job activity.
metadata:
  argument-hint: "[local|production] [symptom or time hint]"
---

# Audit (Rails + Sidekiq logs)

You are the orchestrator. You collect log excerpts. You do not summarize them yourself.

The **`log-summarizer`** subagent (read-only, Composer 2.5 **standard** — see
[models.md](../_reference/models.md)) reads the saved excerpts and returns the
only narrative summary.

If that slug is missing from this session's model list, stop and say which slug
is missing. Do not substitute another model.

**Read-only:** this skill never edits application code, never restarts
containers, and never commits the excerpts or the note.

## Scope

| Source | Local (default) | Production |
|--------|-----------------|------------|
| Rails | `log/development.log` in `web` | `docker logs` on `<kamal-service>-web-*` |
| Sidekiq | Foreman `jobs:` stream from `docker compose logs web` | `docker logs` on `<kamal-service>-jobs-*` or worker container |

Local dev may run Sidekiq inside `web` via the project's `Procfile.dev` (`jobs:`); check it first. There is no separate Sidekiq log file; use compose logs filtered to the jobs process (lines containing `jobs.` or `Sidekiq`).

Default window: **400 lines** per source unless the user asks for more or a time range (then use `--since` on compose logs or `tail -n` as appropriate).

## Local fetch

Set `COMPOSE` to the compose command from the Workspace profile
([workspace-rails.md](../_reference/workspace-rails.md)), e.g.
`COMPOSE="docker compose -f docker-compose.dev.yml"`.

1. Confirm the stack is up: `$COMPOSE ps`. If `web` is not running, say so and stop — do not start a second stack unless the user asked you to bring it up.
2. **Rails file log** (save, do not paste raw log into chat):

```bash
mkdir -p tmp/audit-logs
UTC=$(date -u +%Y%m%dT%H%M%SZ)
$COMPOSE exec -T web tail -n 400 log/development.log \
  > "tmp/audit-logs/${UTC}-rails-development.log"
```

3. **Sidekiq / jobs stream**:

```bash
$COMPOSE logs web --tail 800 --timestamps 2>&1 \
  | rg -i '(^|\|)\s*jobs\.|sidekiq|jid=|fail|error|retry' \
  | tail -n 400 \
  > "tmp/audit-logs/${UTC}-sidekiq-jobs.log"
```

If the filter yields almost nothing, widen once: drop the `rg` filter and keep the last 400 lines of full `web` compose logs into `tmp/audit-logs/${UTC}-sidekiq-jobs.log`, and note in the handoff that Sidekiq shares the Foreman multiplexed stream.

## Production fetch

Reuse the SSH identity and constraints from [hostinger-read-only-logs](../hostinger-read-only-logs/SKILL.md): source `.env` the same way, stop if `LOGS_SSH_TARGET` or `LOGS_SSH_KEY` is unset, and use only `docker ps` and `docker logs` on that host.

1. Read Kamal service name from `config/deploy.yml` (`service:`). List containers and match `<service>-web-*` / worker prefixes (sha suffix changes per deploy).
2. Pull bounded excerpts into `tmp/audit-logs/${UTC}-rails-production.log` and `tmp/audit-logs/${UTC}-sidekiq-production.log` with `docker logs --tail 400 --timestamps CONTAINER`.
3. Do not commit files under `tmp/audit-logs/` (confirm `tmp/` is in the project's `.gitignore`).

## Summarize (log-summarizer)

Launch **one** `log-summarizer` subagent (fallback: Task `generalPurpose`).
Omit Task `model` so the agent frontmatter (`composer-2.5[fast=false]`) is used.

Pass:

- Paths to the Rails and Sidekiq excerpt files
- The user's symptom or time hint (if any)
- Environment (`local` or `production`)

**log-summarizer must:**

1. Read both files (redact passwords, tokens, API keys, `Authorization`, database URLs before quoting).
2. Return **only** a structured summary (no root-cause essay unless errors clearly warrant a short hypothesis section):

   - **Timeline** — notable events in order
   - **Rails** — requests, errors, 5xx, slow or repeated patterns
   - **Sidekiq** — jobs run, failures, retries, dead/set mentions, queue backlog hints from log text
   - **Correlation** — web errors that match job failures or IDs when present
   - **Key lines** — short quoted excerpts (redacted)
   - **Gaps** — what the excerpts do not prove

3. Not edit application code.

## Write the audit note

Using the summary and [template.md](template.md), write `tmp/audits/YYYY-MM-DD-<short-slug>.md` in the project. Do not commit it unless the user asks.

Tell the user the markdown path and a few sentences of conclusion. Do not dump raw logs.