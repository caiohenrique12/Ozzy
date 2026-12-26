---
name: code-review
description: >-
  Code review orchestrator for the current branch, independent of language
  and framework: loads this workspace's .cursor/rules and AGENTS.md, then runs review → fix → re-review → last-round
  fix. Each review phase launches three read-only subagents in parallel:
  reviewer, Cursor Bugbot, and Cursor Security Review. The implementer
  applies fixes. Default mode edits code; pass read-only for findings only.
  Use for code review, PR review, anti-patterns, SOLID or rule compliance of
  the branch. WHEN NOT: only writing new tests, or unrelated feature work.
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
| default | 1 review (reviewer ∥ bugbot ∥ security-review) → 2 fix → 3 re-review (same three, in parallel) → 4 last-round fix (stop after 1 on `APPROVE`; skip 4 when nothing P0/P1 is left) |
| `read-only` | 1 review only, then stop. **No file is modified** (not even lint autocorrect) |

Phases always run in this order; never reorder or skip except as above.

| Flag | Default alias | Subagent |
|------|---------------|----------|
| `review-with=` | (omit → reviewer frontmatter, GPT Sol medium; high for large/risky scope) | `reviewer` only. Bugbot and Security Review keep Cursor's own models |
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

## Phase 1 — Review (parallel, read-only)

Launch **`reviewer`**, **`bugbot`**, and **`security-review`** in **one message**
so they run concurrently. All three are read-only and share the checkout. Do
not wait for one to finish before starting the others. `run_in_background: false`.

| Subagent | Task `description` | `model` |
|----------|--------------------|---------|
| `reviewer` | short review title | omit unless `review-with=` was set |
| `bugbot` | exactly `Bugbot` | omit. Cursor assigns it |
| `security-review` | exactly `Security Review` | omit. Cursor assigns it |

`review-with=` never applies to Bugbot or Security Review. A launch `model` on
those two overrides Cursor's own pin, so leave it unset.

### `reviewer` prompt

Workspace profile, `<base>`, scope summary, `## Rules loaded`, and:

- Static checks (lint, security scan, type check) **check-only**, using the
  check-only commands from the Workspace profile. Never the lint-fix /
  autocorrect command in this phase. A check that cannot run → note it and
  review code-only.
- Priority: development principles → layer boundaries → anti-patterns
  ([anti-patterns.md](anti-patterns.md)) → layer conventions → security /
  performance.
- When an issue / Spec was passed: **Spec-to-diff (anti-spec-drift)** — verify
  each `AC-*` is satisfied by the diff and covered by behavior tests; flag
  out-of-scope additions and brittle mock-heavy unit tests (see `reviewer` agent).
- Output: the `## Review` block (Summary + P0 / P1 / P2-P3 + Positive
  observations), each finding **What → Where (file:line) → Rule → Why → How**,
  ending with `Verdict: APPROVE | FIX_REQUIRED`.

Routing ([model-routing.md](../_reference/model-routing.md)): the file pin is
the default; if the scope is ≥ 15 files or touches authentication,
authorization, payments, secrets, deletion or concurrency, launch the reviewer
at `deep`. A `Confidence: low` verdict reruns **only the reviewer** once at the
escalation target. Do not relaunch Bugbot or Security Review for that.

### Bugbot and Security Review prompts

These two compute the diff themselves. Do not paste the diff into the prompt.
Use this shape and nothing else:

```text
Full Repository Path: <absolute path of this repository>
Diff: branch changes
```

`Diff: branch changes` matches this skill's scope (commits on the branch plus
staged and unstaged edits). Use `uncommitted changes` only when the user asked
to review the dirty tree and the branch has no commits of its own. Add
`Base Branch: <name>` only when `<base>` is not the repository default. Bugbot
may take `Custom Instructions:` when the user gave review instructions.
Security Review uses the same shape. It has no `natural language` diff.

If `bugbot` or `security-review` is missing from the Task `subagent_type` list,
record that source as `unavailable` and continue with the others. Do not review
that slice yourself.

A failed launch is retried **once**. If the error is a wrong prompt shape, fix
the shape and retry. If Bugbot could not compute the diff, retry once with
`Diff: natural language`, no `Base Branch`, and a `Change Description` (one
block per file: `<path> (added|modified|deleted|renamed)` plus bullets). If the
same failure remains, record the blocker and continue with the subagents that
returned.

### Merge

Wait until all three have returned or been recorded as unavailable.

Map each Bugbot and Security Review severity onto the reviewer scale:

| Their severity | Priority |
|----------------|----------|
| critical, high | P0 |
| medium | P1 |
| low, info, nit | P2 |
| missing or unrecognized | P1 |

Tag every finding with its source: `reviewer`, `bugbot`, or `security-review`.

The phase verdict is `FIX_REQUIRED` when the reviewer says `FIX_REQUIRED` or any
mapped finding is P0 or P1. It is `APPROVE` when the reviewer says `APPROVE`,
Bugbot reports no bugs, and Security Review reports no issues. P2-only extras
stay `APPROVE` unless the user asked to address them. An `unavailable` or
failed source does not by itself force `FIX_REQUIRED`; name it in the report.

Present one section per source, then the merged list. `read-only` → **stop
here**. `APPROVE` → stop (nothing to fix) unless the user asked to address
P2/P3.

## Phase 2 — Fix (delegated)

Launch **`implementer`** with the `implement-with` model and the merged
Phase 1 findings (P0, then P1, from all three sources; P2/P3 only if the user
asked). Each finding keeps its source tag. Also pass the Workspace
profile and `## Rules loaded`. Surgical fixes; **selective test-first** only for
bugs and critical business logic; otherwise behavior-first verification, no
commit. It returns `## Evidence` (G1 + G2 + G7 fields per
[quality-gates.md](../_reference/quality-gates.md)). Check it, then summarize
`git diff --stat` and line count.

## Phase 3 — Re-review (parallel, read-only)

Launch the same three again, in **one message**, as new instances. Same prompt
rules as Phase 1, with these differences:

- **`reviewer`** (`review-again-with`): re-review mode. Pass the merged Phase 1
  findings and the post-fix diff. It labels each **Fixed / Still open** and
  lists **New issues**.
- **`bugbot`** and **`security-review`**: the same fixed prompt as Phase 1.
  They recompute the diff. They do not receive the Phase 1 findings (their
  prompt shape has no slot for them).

Reconcile each Bugbot and Security Review table with that source's Phase 1 rows:

- Same location and the same finding → **Still open**
- Phase 1 row absent from the new table → **Fixed**
- Row that was not in Phase 1 → **New issue** (map severity the same way)

No P0/P1 left across the three sources → skip Phase 4. A source that is
`unavailable` on this pass keeps its Phase 1 rows **Still open**.

## Phase 4 — Last-round fix (delegated)

Launch **`implementer`** with `last-round-fix`. Fix only Phase 3
leftovers (P0 then P1, any source). Same constraints and Evidence. No further review unless
the user asks — list anything still open.

## Final report

1. Scope (branch, `<base>...HEAD`, file count) and rules applied
2. Findings table: id · source (`reviewer` / `bugbot` / `security-review`) · priority · status (Fixed / Still open / Won't fix) · file:line
3. Evidence from the last write phase (tests, coverage, lint)
4. Remaining items and suggested next step (`create-pr` when green)

## Review checklist (for the reviewer prompt)

- [ ] **Spec-to-diff:** each `AC-*` satisfied; no out-of-scope leakage; G1 diff coverage; no tautology / error swallowing
- [ ] **G8 risk tier** set; undocumented new deps → High + P1
- [ ] Surgical scope, KISS/YAGNI, no premature abstraction
- [ ] **UI reuse:** new UI markup/components/controllers reuse or extend existing shared ones; a reinvented component beside an existing equivalent is P1 unless justified ([ui-component-reuse.md](../_reference/ui-component-reuse.md))
- [ ] Layer SRP; persistence hooks / callbacks normalization-only; side effects in services/jobs
- [ ] Anti-patterns avoided; matching `.cursor/rules/` applied per path
- [ ] Tests co-located in the profile's framework; auth/admin covered when relevant
- [ ] No live network in tests; no hand-edited generated schema file; CLI run the way `AGENTS.md` documents (inside the container when the project uses one)
- [ ] Project's lint and security-scan checks (check-only) clean; no N+1; indexes present
- [ ] Authorization gate where needed (e.g. shared admin guard, middleware, policy)

## Orchestrator checklist

- [ ] Phase 1: `reviewer` ∥ `bugbot` ∥ `security-review` launched in one message (or `unavailable` stated)
- [ ] Merged list tags a source on every finding; severities mapped before the fix
- [ ] Phase 3: the same three launched together; Bugbot and Security Review rows reconciled to Fixed / Still open / New
