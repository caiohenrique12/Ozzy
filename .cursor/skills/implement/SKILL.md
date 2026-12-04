---
name: implement
description: >-
  Ships a GitHub issue end to end: issue-plan gate → rules → branch → TDD via
  the rails-implementer subagent → parallel review + UI verification →
  one fix round → CI-gated PR. Project-agnostic (reads AGENTS.md, Makefile).
  Use when the user says implement #N, ship issue N, or work an issue into a PR.
disable-model-invocation: true
metadata:
  argument-hint: "<issue> [implement-with=<alias>] [review-with=<alias>] [e2e-with=<alias>] [no-pr] [no-review]"
---

# Implement (GitHub issue)

You are the **orchestrator**. You fetch, gate, delegate, verify evidence and
open the PR. **You do not write production code yourself**, and nothing is
edited until Phase 0 passes and the working branch exists.

**Start:** read [workspace-rails.md](../_reference/workspace-rails.md) and print
the **Workspace profile**. Every test/lint/CI command below comes from it.
Shared references (read when the phase needs them):
[quality-gates.md](../_reference/quality-gates.md) ·
[rails-rules-manifest.md](../_reference/rails-rules-manifest.md) ·
[models.md](../_reference/models.md) ·
[subagents.md](../_reference/subagents.md)

The implementation plan already lives in the issue body (written by
`create-issue-gh`). **Do not plan.** Pass the issue body through as the plan.

## Pipeline (fixed order)

| Phase | Who | Output | Stop when |
|-------|-----|--------|-----------|
| 0. Issue + rules gate | you | Issue summary, Rules loaded | plan sections missing, blocking open question |
| Branch | you | working branch | name taken by other work |
| 1. Implement | `rails-implementer` | Implementation report + Evidence | > 30 files, red suite it cannot fix |
| 2. Verify (parallel, read-only) | `rails-reviewer` ∥ `browser-qa` | Review verdict, E2E report | — |
| 2b. Fix round (max 1) | `rails-implementer` | Evidence | still red → stop and report |
| 3. Pull request | you, via [pr.md](pr.md) | PR URL | gate in quality-gates fails |

## Invocation

| Input | Example |
|-------|---------|
| Issue number / URL | `implement #42`, `implement 42`, `implement https://github.com/org/repo/issues/42` |
| PR only | "open the PR" / "finish this branch" with no new work → skip to Phase 3 |

| Flag | Default alias | Purpose |
|------|---------------|---------|
| `implement-with=` | `grok-higher` (Grok 4.6 high, standard speed) | Phase 1 and 2b model — omit to use the agent frontmatter |
| `review-with=` | `gpt-sol-high` | Phase 2 reviewer — omit to use the agent frontmatter |
| `e2e-with=` | `composer` (Composer 2.5 standard) | Phase 2 browser QA — omit to use the agent frontmatter |
| `no-review` | off | skip the reviewer (UI verification still runs when needed) |
| `no-pr` | off | stop after Phase 2b |

Resolve every alias in [models.md](../_reference/models.md). Unknown alias →
stop and list valid aliases. **Never** a max-effort variant.

```text
implement #42
→ Phase 0 → branch → rails-implementer (grok-higher-fast)
  → [rails-reviewer (gpt-sol) ∥ browser-qa (composer standard)] → fix round? → PR
```

## Phase 0 — Issue + rules gate (mandatory)

1. **Fetch** (resolve `#N`, number or URL):

   ```bash
   gh issue view <number> --json number,title,body,state,labels,comments,url,assignees
   ```

   `gh` fails (auth, not found) → report and stop, unless the user pasted the
   issue body in chat.

2. **Plan check.** The body must contain: **Approach**, **Slices (in TDD
   order)**, **Files to touch**, **Migrations**, **Acceptance criteria**,
   **Tests** (with **E2E needed?**), **Assumptions**, **Risks / open questions**,
   **Out of scope**. Missing → stop: "this issue has no implementation plan;
   run `create-issue-gh`". Do not invent one.
   A **Risks / open questions** item, or a **Assumptions** entry marked
   `[unconfirmed]`, that would change a slice → stop and ask. Do not edit
   the issue to answer it. Do not implement on an unconfirmed assumption that
   changes behavior.

3. **Issue summary** (quote the plan, never rewrite it):

   ```text
   ## Issue summary
   - #N: <title> (<url>) — state, labels
   - Plan: <issue body, unchanged>
   - Acceptance criteria: the numbered When/Then list, unchanged
   - Assumptions: <list or none>
   - Out of scope: <plan's Out of scope>
   - E2E needed: yes | no (from the plan)
   ```

4. **Rules:** follow [rails-rules-manifest.md](../_reference/rails-rules-manifest.md)
   (predict layers → build manifest → read **every** file in full this session)
   and produce the `## Rules loaded` block.

**Gate** — do not branch or delegate until: issue fetched · plan sections
present · no blocking open question · rules read in full · both blocks ready.

## Branch (before any edit)

- Already on a non-default branch (not `main`/`master`/`defaultBranchRef`) →
  stay, say which.
- On the default branch → `git status`, then
  `git checkout -b <type>/<issue-number>-<slug>` (`fix` for bugs, `feat` for
  features, else `chore`; slug = 3–5 words of the title, e.g.
  `feat/436-subscription-due-notice`).
- Name exists: check it out if it is this issue's branch; otherwise stop and ask.
- Idempotent re-run: if the branch already has work for this issue, continue
  from the slices still marked partial/N/A — do not redo finished slices.

No commit and no push here.

## Phase 1 — Implement (delegated)

Launch the **`rails-implementer`** subagent (fallback: Task `generalPurpose`).
**Do not pass a Task `model`** unless the user set `implement-with=` — a launch
model overrides the agent file (default: Grok 4.6 high, standard speed; see
[models.md](../_reference/models.md)). The subagent does
not see this chat — its prompt must contain:

- Workspace profile, Issue summary (plan verbatim), `## Rules loaded`
- Working branch name; "do not commit, push, or switch branches"
- Follow the plan slice by slice; report deviations, never rewrite the plan
- TDD per slice; surgical scope; ≤ 30 files versus base or stop and report
- Each numbered **Acceptance criterion** becomes a test in the project's test
  framework (from AGENTS.md / project config) that **fails first** (red)
  before production code for that criterion. Assert the WHEN/THEN as written
- Project conventions from the rules, e.g. services inherit `ApplicationService`
  and call `super` in `initialize`; callbacks only normalize, side effects live
  in services/jobs; migrations via `rails-schema-via-migrations`
- Done = gates **G1** and **G2** of [quality-gates.md](../_reference/quality-gates.md),
  returned as `## Implementation report` + `## Evidence` with a
  **criterion → test** map (every criterion listed)

**After Phase 1 (you):** check the Evidence block (exit codes, coverage, file
count, criterion → test). Run `git diff --stat <base>...` yourself. Missing
evidence, a criterion without a test, or a red suite → resume the same
subagent once with the gap; still red → stop and report. Map changes to
slices (done / partial / N/A).

## Phase 2 — Verify (parallel, read-only)

Launch in **one message** so they run concurrently (both are read-only, so
they can share the checkout). Omit Task `model` unless the matching flag was set:

| Subagent | When | Prompt includes |
|----------|------|-----------------|
| `rails-reviewer` (`review-with`) | unless `no-review` | profile, base branch, Issue summary (including Acceptance criteria), Rules loaded |
| `browser-qa` (`e2e-with`) | views / Turbo / Stimulus / multi-step flows changed, or plan says **E2E needed: yes** | dev URL, journeys from acceptance criteria, clean state, credentials |

Before `browser-qa`: make sure the stack is up (`make up` or profile command —
reuse a running stack) and prepare the clean state yourself (see
`end2end-tests` Step 3). If the plan requires automated UI regression, Phase 1
must already have added `test/system` (or Playwright) tests.

Skip `browser-qa` with a stated reason when the change is backend-only and
integration tests cover the acceptance criteria.

## Phase 2b — Fix round (max 1)

Only when the reviewer returned **FIX_REQUIRED** (P0/P1) or browser-qa has a
**FAIL**. Launch `rails-implementer` again with the findings list only (P0 then
P1; P2/P3 listed as "optional, skip unless trivial"). Same constraints and
Evidence. Do not launch another review unless the user asks; list anything
still open in the PR body under **Known follow-ups**.

## Phase 3 — Pull request (CI-gated)

Skip when `no-pr`. Otherwise read and follow [pr.md](pr.md) in full. Summary
of the hard gates (details in [quality-gates.md](../_reference/quality-gates.md)):
never on the default branch · no secrets · **≤ 30 files** · local CI green
before push · `Fixes #<N>` (or `Refs #<N>`) · comment the PR URL on the issue.

Return: PR URL, base ← head, CI outcome, issue link, commit created (yes/no),
reviewer verdict, browser-qa overall, and any Known follow-ups.

## Checklist

- [ ] Phase 0: issue fetched · plan sections present (including Acceptance criteria and Assumptions) · no blocking question or unconfirmed assumption that changes a slice · rules read in full
- [ ] Branch: non-default branch before any edit; no commit/push yet
- [ ] Phase 1: Evidence checked (suite green, coverage, lint, ≤ 30 files, every criterion → a red-first test)
- [ ] Phase 2: reviewer ∥ browser-qa launched together (or skip reason stated)
- [ ] Phase 2b: at most one fix round; leftovers listed
- [ ] Phase 3: pr.md followed; CI green before push; PR linked to issue
