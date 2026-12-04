---
name: browser-verify-changes
description: >-
  Verifies recent code changes in a live browser using Cursor IDE browser MCP:
  maps diffs to routes and user flows, runs against this workspace's dev stack,
  and reports pass/fail with evidence. Project-agnostic — URLs and Make targets
  come from AGENTS.md, Makefile, and compose files. Use for a quick browser
  smoke test, UI QA, or interactive UI checks after edits. For from-scratch
  journeys with a reset database use end2end-tests instead.
---

# Browser-verify current changes

**Start:** Read [workspace.md](../_reference/workspace.md) and record
**Dev URL(s)** and how to start the stack (`make up`, `bin/dev`, etc.).

This skill **does not edit code** and does not reset data. Map the diff to
checks yourself, then run the browser part in the **`browser-qa`** subagent
(keeps noisy snapshots out of the main context; see
[subagents.md](../_reference/subagents.md)). For a single quick check you may
use the browser tools directly.

## When to apply

- Manual confirmation of UI changes (not only automated tests).
- Live UI updates, toggles, forms, redirects after handler/view edits.
- Smoke-test the working tree or current branch.

## Preconditions

1. **Scope:** `git diff`, `git status`, or files the user named → routes/screens via the project's routing config or route-listing command (e.g. `make routes`, if defined).
2. **Stack running:** Use the workspace profile URL. If down, start per `AGENTS.md` / `Makefile` before browser tools.
3. **Browser automation:** If `.cursor/rules/browser-automation.mdc` exists, follow it for form submits (e.g. Enter on submit inputs).

## Hosts and ancillary services

Do **not** assume `localhost:3000`. Derive from compose port mappings and docs.

| Need | How to discover |
|------|-----------------|
| App base URL | `AGENTS.md`, `README`, compose `ports:` (when the project uses compose) |
| Subdomain apps | the project's routing config; use documented `*.localhost` hosts |
| Captured email | dev mail UI port or mail preview URLs in docs (e.g. Mailpit, MailCatcher) |
| Admin / role URLs | Routes + seeds; ask for credentials if required |

Document the **Environment** block you actually used in the report.

## Browser MCP workflow

1. Read browser tool schema before calling tools.
2. `browser_tabs` → `browser_navigate` → `browser_lock` → interact → `browser_unlock`.
3. `browser_snapshot` before structural actions; refresh refs after navigation.
4. Screenshots for visual checks; re-snapshot after async / live UI updates.
5. Follow **cursor-ide-browser** server instructions (wait strategy, no repeat-fail loops, iframe limits).

## Time budget

After ~1 minute without progress, stop long waits. Use short polls (2–5s) + snapshot. Use CDP/console/network if UI is stuck.

## What to verify

- Page loads (no 500).
- Locale/copy if translation / locale files changed.
- Forms, toggles, links — flash / toast, redirect, live UI updates.
- Authorization: which user/role you used; ask for credentials if blocked.
- Email flows when the diff touches mailers/auth.

## Output

```markdown
## Browser verification
- Scope: <files → routes/screens exercised>
- Environment: <base URL(s), how the stack was started, user/role>
| # | Check | Expected | Actual | Status (PASS/FAIL/BLOCKED) | Evidence |
- Overall: PASS | FAIL | BLOCKED
- Blockers / next step: …
```

Do not claim success without covering flows the **diff** actually affects.