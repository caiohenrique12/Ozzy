---
name: code-review
description: >-
  Code review orchestrator for the current branch, independent of language
  and framework: loads this workspace's .cursor/rules and AGENTS.md, then runs review → fix → re-review → last-round
  fix with fresh-context subagents (reviewer read-only,
  implementer for fixes). Default mode edits code; pass read-only for
  findings only. Use for code review, PR review, anti-patterns, SOLID or rule
  compliance of the branch. WHEN NOT: only writing new tests, or unrelated
  feature work.
metadata:
  argument-hint: "[read-only] [review-with=<alias>] [implement-with=<alias>] [review-again-with=<alias>] [last-round-fix=<alias>]"
---

# Code Review

You are the **orchestrator** for the open workspace. You never perform
the review yourself and never edit code yourself — you delegate, check the
handoff blocks, and report.

**Start:** read [workspace.md](../_reference/workspace.md) and print
the **Workspace profile**. Shared references:
[rules-manifest.md](../_reference/rules-manifest.md) ·
[quality-gates.md](../_reference/quality-gates.md) ·
[models.md](../_reference/models.md) ·
[subagents.md](../_reference/subagents.md)

## Modes

| Mode | Phases |
|------|--------|
| default | 1 review → 2 fix → 3 re-review → 4 last-round fix (stop after 1 on `APPROVE`; skip 4 when nothing P0/P1 is left) |
| `read-only` | 1 review only, then stop. **No file is modified** (not even lint autocorrect) |

Phases always run in this order; never reorder or skip except as above.

| Flag | Default alias | Subagent |
|------|---------------|----------|
| `review-with=` | (omit → reviewer frontmatter, GPT Sol medium; high for large/risky scope) | `reviewer` |
| `implement-with=` | (omit → implementer frontmatter, Grok 4.6 medium) | `implementer` |
| `review-again-with=` | `opus-high` (recommended override: different family, high) | `reviewer` (re-review mode) |
| `last-round-fix=` | (omit → same implementer pin) | `implementer` |

Resolve aliases in [models.md](../_reference/models.md); unknown alias → stop
and list the valid ones. Using a **different model family** for review than for
fixes is intentional (fresh eyes).

```text
code-review                     → 1 → 2 → 3 → (4)
code-review read-only           → 1 only
code-review review-with=opus-5-high last-round-fix=sonnet-5-high
```

## Scope (always all branch changes — no path argument)

```bash
gh repo view --json defaultBranchRef -q .defaultBranchRef.name   # → <base>
git status
git diff
git diff --cached
git log --oneline <base>..HEAD
git diff <base>...HEAD --stat
```

Scope = uncommitted (staged + unstaged) + commits on the branch not on `<base>`.
Nothing changed → say so and stop. Then build the `## Rules loaded` block from
the **changed paths** with [rules-manifest.md](../_reference/rules-manifest.md).

## Phase 1 — Review (delegated, read-only)

Launch **`reviewer`**. Omit Task `model` unless `review-with=` was set
(a launch model overrides the agent file; see [models.md](../_reference/models.md)).
Routing ([model-routing.md](../_reference/model-routing.md)): the file pin is
the default; if the scope is ≥ 15 files or touches authentication,
authorization, payments, secrets, deletion or concurrency, launch it at `deep`.
A `Confidence: low` verdict is rerun **once** at the escalation target.
Prompt includes:
Workspace profile, `<base>`, scope summary, `## Rules loaded`, and:

- Static checks (lint, security scan, type check) **check-only**, using the
  check-only commands from the Workspace profile. Never the lint-fix /
  autocorrect command in this phase. A check that cannot run → note it and
  review code-only.
- Priority: development principles → layer boundaries → anti-patterns
  ([anti-patterns.md](anti-patterns.md)) → layer conventions → security /
  performance.
- Output: the `## Review` block (Summary + P0 / P1 / P2-P3 + Positive
  observations), each finding **What → Where (file:line) → Rule → Why → How**,
  ending with `Verdict: APPROVE | FIX_REQUIRED`.

Present the findings. `read-only` → **stop here**. `APPROVE` → stop (nothing to
fix) unless the user asked to address P2/P3.

## Phase 2 — Fix (delegated)

Launch **`implementer`** with the `implement-with` model and only the
Phase 1 findings (P0, then P1; P2/P3 only if the user asked) plus the Workspace
profile and `## Rules loaded`. Surgical fixes, TDD when adding behavior, no
commit. It returns `## Evidence` ([quality-gates.md](../_reference/quality-gates.md)
G1 + G2). Check it, then summarize `git diff --stat`.

## Phase 3 — Re-review (delegated, read-only)

Launch **`reviewer`** again (new instance, `review-again-with` model) in
re-review mode: pass the Phase 1 findings and the post-fix diff. It labels each
finding **Fixed / Still open** and lists **New issues**. No P0/P1 left → skip
Phase 4.

## Phase 4 — Last-round fix (delegated)

Launch **`implementer`** with `last-round-fix`. Fix only Phase 3
leftovers (P0 then P1). Same constraints and Evidence. No further review unless
the user asks — list anything still open.

## Final report

1. Scope (branch, `<base>...HEAD`, file count) and rules applied
2. Findings table: id · priority · status (Fixed / Still open / Won't fix) · file:line
3. Evidence from the last write phase (tests, coverage, lint)
4. Remaining items and suggested next step (`create-pr` when green)

## Review checklist (for the reviewer prompt)

- [ ] Surgical scope, KISS/YAGNI, no premature abstraction
- [ ] Layer SRP; persistence hooks / callbacks normalization-only; side effects in services/jobs
- [ ] Anti-patterns avoided; matching `.cursor/rules/` applied per path
- [ ] Tests co-located in the profile's framework; auth/admin covered when relevant
- [ ] No live network in tests; no hand-edited generated schema file; CLI run the way `AGENTS.md` documents (inside the container when the project uses one)
- [ ] Project's lint and security-scan checks (check-only) clean; no N+1; indexes present
- [ ] Authorization gate where needed (e.g. shared admin guard, middleware, policy)
