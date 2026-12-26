---
name: end2end-tests
description: >-
  Uses the browser to test the feature from scratch for current branch changes
  and summarize the result. Discovers branch diff scope, resets to a clean
  starting state, walks full user journeys via Cursor IDE browser MCP by
  clicking through the UI (not pasting deep links), and reports pass/fail with
  evidence. Triggers (PT/EN): end2end, E2E do zero, jornada completa, full
  browser QA from scratch after UI/auth/onboarding changes. WHEN NOT:
  exploratory questions or brainstorming; for quick post-edit smoke use
  browser-verify-changes instead.
metadata:
  argument-hint: "[model=<alias>]"
---

# End-to-end browser tests (`/end2end-tests`)

Read [workspace.md](../_reference/workspace.md) for dev URL, stack
startup, and whether this repo uses Playwright, system tests, or browser-only QA.

You are the **orchestrator**. Do not run the browser walkthrough yourself —
delegate it to the **`browser-qa`** subagent (fallback: Task `generalPurpose` on the agent's pinned model).
This skill is **read-only for code**: it never edits, commits or pushes.

## Invocation

| Flag | Default | Purpose |
|------|---------|---------|
| `model=<alias>` | omit (Composer 2.5 standard in the agent file) | Only pass a model if the user set `model=` ([models.md](../_reference/models.md)) |

Example: `/end2end-tests` or `/end2end-tests model=composer-2.5`

## Workflow

```
Discover scope → Ensure stack → Reset to clean state → Delegate browser QA → Summarize
```

### Step 1 — Discover scope (orchestrator)

Run on the **host** (inside the container only when the project says its CLI runs there):

```bash
git branch --show-current
git status -sb
git log --oneline -10
git diff <base>...HEAD  # <base> = defaultBranchRef from gh repo view
git diff
git diff --cached
```

From the diff, derive:

- **Feature summary** — what user-visible behaviour changed
- **Journeys to test** — ordered flows a real user would follow (happy path + one critical negative path per security/auth change)
- **Start URL** — app root or the documented mount / sub-path
- **Clean-state definition** — what “from scratch” means for this feature (e.g. no org/admin, fresh DB, logged out)

Read `AGENTS.md`, `README.md`, and `Makefile` (or equivalents) for project-specific URLs, credentials, and CLI conventions.

### Step 2 — Ensure the app is running (orchestrator)

1. Check whether the dev server is already up (the project's status command, or `curl` on the app URL).
2. **Reuse** a running stack — do not start a second instance for the same work.
3. Start only when stopped (`make up`, `bin/dev`, etc. per project docs).

Record the base URL (e.g. `http://127.0.0.1:3000`).

### Step 3 — Reset to a clean starting state (orchestrator)

“From scratch” means the journeys under test begin from the **documented first-run state**, not leftover local data.

Derive reset steps from the branch scope:

| Change type | Typical clean state |
|-------------|---------------------|
| Onboarding / first admin | No organization, no users (or only the project's documented setup baseline) |
| Auth / sessions | Logged out; use fresh or known test credentials |
| Admin CRUD | Signed in as admin after onboarding or seed |
| General UI | Logged-in state appropriate to the feature |

Use the project's documented reset / seed commands from `AGENTS.md` or the
`Makefile` (e.g. `make db_reset` / `make seed`), inside the container when the
project runs its CLI there.

**Safety:** resets are **development database only**. Never run `db:reset`,
`db:drop` or `DISABLE_DATABASE_ENVIRONMENT_CHECK=1` against anything other than
the local dev stack, and ask the user before wiping a dev DB that may hold data
they care about.

Verify reset succeeded (HTTP probe or a read-only check with the project's console/CLI) before delegating.

Project-specific reset recipes, start URLs and **test credentials** live in the
project's `AGENTS.md` (section "E2E quick reference") — never in this shared
skill.

### Step 4 — Delegate browser QA (`browser-qa`)

Launch **one** `browser-qa` subagent. Omit Task `model` unless `model=` was set. Its file already contains the browser MCP rules below; still
pass everything listed here, because it does not see this chat.

**Subagent prompt must include:**

- Base URL and mount prefix
- Feature summary and journey list (from Step 1)
- Clean-state assumptions (from Step 3)
- Test credentials or mail-capture strategy (dev mail UI, e.g. Mailpit, MailCatcher)
- Explicit rule: **navigate like a user** — start URL only, then clicks/forms/mail-UI links; no pasted mid-flow URLs; no runner-built reset/approve shortcuts unless BLOCKED
- Project rules: follow `AGENTS.md`; do not commit

**Navigate like a user (mandatory — no link copy/paste):**

Journeys must be walked **through the UI**, the way a human would. Do not short-circuit by pasting deep links.

| Allowed | Forbidden |
|---------|-----------|
| `browser_navigate` once to the **journey start URL** (login, marketing home, onboarding entry) | Jumping to mid-flow URLs (e.g. `/checkout/step-2`, `/admin/items/123`, a password-reset URL built in a shell) |
| Clicking in-app links, nav, buttons, tabs, "Continue", "View details", flash CTAs | `browser_navigate` (or address-bar paste) to every next step |
| Opening email in the dev mail UI (e.g. Mailpit, MailCatcher) and **clicking** the link in the message | Generating reset/confirm tokens via a script or console runner and pasting the URL into the browser |
| Filling forms and submitting | Approving/creating records only via runner while claiming a “browser” pass |
| Script / console runner **only** for clean-state setup/teardown or read-only assertions (counts, record IDs) | Runner that performs the user action under test (approve, complete step, set password) unless the browser path is **BLOCKED** and reported as such |

If a step is unreachable without a pasted URL, mark the journey **BLOCKED** and say what UI path was missing — do not fake completion with deep links.

**Browser MCP rules (mandatory for subagent):**

1. `browser_tabs` action `list` — check for an existing tab first.
2. `browser_navigate` **only** to the journey start URL (and to the mail inbox UI when the product sends email). After that, advance via clicks/submits from snapshots.
3. `browser_lock` before a multi-step journey; `browser_unlock` when done.
4. `browser_snapshot` before clicks/types — use element refs from the latest snapshot.
5. `browser_take_screenshot` at key steps for evidence.
6. Do not retry the same failing action more than once without a new snapshot or hypothesis.
7. Stop and report if blocked by login, captcha, missing data, or file-upload limits — do not guess and do not bypass with pasted URLs.

**Journey coverage:**

- Walk every derived journey end-to-end in order **via UI navigation**.
- Assert visible outcomes (page title/heading, flash, redirect URL after a click/submit, key UI state).
- For auth/onboarding: include at least one unauthenticated redirect and one invalid-input path when the branch touched those flows.
- For email-dependent steps: open the message in the **dev mail UI** (e.g. Mailpit, MailCatcher) and click the link there. Do **not** extract tokens via a script or console runner unless the mail UI is unreachable — then mark **BLOCKED** (or document the fallback explicitly in Evidence).

**Subagent deliverable:** structured per-journey results (see [report template](#report-template)).

### Step 5 — Summarize (orchestrator)

Present the subagent report to the user. Add:

- Branch name and scope (file/area count)
- Environment (URL, reset steps performed)
- Overall **PASS** / **FAIL** / **BLOCKED**
- Blockers that need human action (SMTP, missing service, flaky UI)

Do not launch a second browser pass unless the user asks.

## Report template

Subagent and orchestrator both use this shape:

```markdown
# E2E test report

## Scope
- Branch: …
- Feature: …
- Base URL: …
- Clean state: …

## Results

| # | Journey | Steps | Expected | Actual | Status |
|---|---------|-------|----------|--------|--------|
| 1 | … | … | … | … | PASS / FAIL / BLOCKED |

## Evidence
- Screenshot or snapshot notes per failed/blocked journey

## Summary
- **Overall:** PASS | FAIL | BLOCKED
- **Passed:** N/M journeys
- **Failures:** …
- **Blockers:** …
- **Follow-ups:** …
```

Status definitions:

- **PASS** — expected outcome observed
- **FAIL** — reachable but wrong outcome (bug or regression)
- **BLOCKED** — could not complete (env, mail, permissions, missing data)

## Project quick reference

Keep per-project data (reset commands, start URLs, seeded credentials) in the
project's `AGENTS.md` under **E2E quick reference**, e.g.:

```markdown
## E2E quick reference
| Goal | Reset | Start URL |
|------|-------|-----------|
| Onboarding | `make db_reset` | http://localhost:3000/ |
| Admin flows | `make seed` | http://localhost:3000/login |
Seeded admin: see the project's seed data (dev only)
```

## Anti-patterns

- Running browser steps in the orchestrator instead of delegating to `browser-qa`
- Testing against a seeded DB when the branch changes first-run onboarding
- Skipping `browser_snapshot` before interactions
- Infinite click/retry loops without new evidence
- Committing or pushing as part of E2E QA
- **Copy/paste deep links** — navigating with hand-built or runner-printed URLs instead of clicking through the app (password reset, onboarding steps, admin show, settings)
- **API/request shortcuts in the browser agent** — `page.request.patch` / curl / runner to approve or advance steps while reporting a UI PASS
- Seeding the happy-path record via runner and only spot-checking one screen when the journey was supposed to start from public signup or first-run UI
