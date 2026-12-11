---
name: audit
description: >-
  Collects bounded excerpts from application (web) and background-job logs
  (local dev or production via read-only SSH), summarizes them with the
  read-only log-summarizer subagent, and writes a short audit markdown.
  Framework-agnostic — log locations come from the project. Use when the user
  asks to audit logs, summarize app or job output, or review recent app/job
  activity.
metadata:
  argument-hint: "[local|production] [symptom or time hint]"
---

# Audit (app + jobs logs)

You are the orchestrator. You collect log excerpts. You do not summarize them yourself.

The **`log-summarizer`** subagent (read-only, Composer 2.5 **standard** — see
[models.md](../_reference/models.md)) reads the saved excerpts and returns the
only narrative summary.

If that slug is missing from this session's model list, stop and say which slug
is missing. Do not substitute another model.

**Read-only:** this skill never edits application code, never restarts
containers, and never commits the excerpts or the note.

## Scope

Two log sources, whatever the stack: the **app / web** process (requests,
errors) and the **background jobs / worker** process (when the project has
one). Find where each one writes its logs from `AGENTS.md`, the process
manager / dev-stack config, or the project's deploy config.

| Source | Local (default) | Production |
|--------|-----------------|------------|
| App / web | the app's dev log file, or the web service's container output | read-only logs of the web container / service on the VPS |
| Jobs / worker | the jobs log file, or the jobs stream of the dev stack | read-only logs of the jobs / worker container |

If web and jobs share one multiplexed stream (e.g. several processes started
by one dev runner), filter it per process using the prefixes that config adds.

Default window: **400 lines** per source unless the user asks for more or a time range (then use a `--since` option on container logs or `tail -n` as appropriate).

## Local fetch

1. Confirm the dev stack is up with the project's status command (see the
   Workspace profile, [workspace.md](../_reference/workspace.md)). If the app is
   not running, say so and stop — do not start a second stack unless the user
   asked you to bring it up.
2. Save excerpts, do not paste raw logs into chat. Use the command the project
   documents for reading each log: `tail` on a log file, or the container log
   command inside the container setup when the project uses one. Example shape:

```bash
mkdir -p tmp/audit-logs
UTC=$(date -u +%Y%m%dT%H%M%SZ)
<command that prints the last 400 lines of the app/web log> \
  > "tmp/audit-logs/${UTC}-app-development.log"
<command that prints the last 400 lines of the jobs log> \
  > "tmp/audit-logs/${UTC}-jobs-development.log"
```

3. When jobs share a stream with the web process, filter for the jobs process
   (process prefix, `job`, `worker`, `fail`, `error`, `retry`). If the filter
   yields almost nothing, widen once: drop the filter and keep the last 400
   lines of the full stream, and note in the handoff that jobs share the
   stream.

If the project has no background jobs, collect only the app / web log and say so.

## Production fetch

Reuse the SSH identity and constraints from [vps-read-only-logs](../vps-read-only-logs/SKILL.md): source `.env` the same way, stop if `LOGS_SSH_TARGET` or `LOGS_SSH_KEY` is unset, and use only `docker ps` and `docker logs` on that host.

1. Read the service name from the project's deploy config (see `AGENTS.md`). List containers and match the web / worker prefixes (a sha suffix changes per deploy).
2. Pull bounded excerpts into `tmp/audit-logs/${UTC}-app-production.log` and `tmp/audit-logs/${UTC}-jobs-production.log` with `docker logs --tail 400 --timestamps CONTAINER`.
3. Do not commit files under `tmp/audit-logs/` (confirm `tmp/` is in the project's `.gitignore`).

## Summarize (log-summarizer)

Launch **one** `log-summarizer` subagent (fallback: Task `generalPurpose` on the agent's pinned model).
Omit Task `model` so the agent frontmatter (`composer-2.5[fast=false]`) is used.

Pass:

- Paths to the app / web and jobs excerpt files
- The user's symptom or time hint (if any)
- Environment (`local` or `production`)

**log-summarizer must:**

1. Read every file (redact passwords, tokens, API keys, `Authorization`, database URLs before quoting).
2. Return **only** a structured summary (no root-cause essay unless errors clearly warrant a short hypothesis section):

   - **Timeline** — notable events in order
   - **App / web** — requests, errors, 5xx, slow or repeated patterns
   - **Jobs** — jobs run, failures, retries, dead-letter mentions, queue backlog hints from log text
   - **Correlation** — web errors that match job failures or IDs when present
   - **Key lines** — short quoted excerpts (redacted)
   - **Gaps** — what the excerpts do not prove

3. Not edit application code.

## Write the audit note

Using the summary and [template.md](template.md), write `tmp/audits/YYYY-MM-DD-<short-slug>.md` in the project. Do not commit it unless the user asks.

Tell the user the markdown path and a few sentences of conclusion. Do not dump raw logs.