---
name: implement
description: >-
  Ships a GitHub issue end to end: Spec gate → rules → branch → spec-driven
  (AC-guided) implementer with selective test-first → parallel review + UI
  verification → fix cycles with CI repair → CI-gated PR. Project-agnostic.
  Triggers: implement #N, ship issue N, work an issue into a PR. WHEN NOT:
  exploratory questions or brainstorming without a concrete issue to ship.
metadata:
  argument-hint: "<issue> [implement-with=<alias>] [review-with=<alias>] [e2e-with=<alias>] [no-pr] [no-review]"
---

# Implement (GitHub issue)

You are the **orchestrator**. You fetch, gate, delegate, verify evidence and
open the PR. **You do not write production code yourself**, and nothing is
edited until Phase 0 passes and the working branch exists.

**Start:** read [workspace.md](../_reference/workspace.md) and print
the **Workspace profile**. Every test/lint/CI command below comes from it.
Shared references (read when the phase needs them):
[quality-gates.md](../_reference/quality-gates.md) ·
[rules-manifest.md](../_reference/rules-manifest.md) ·
[models.md](../_reference/models.md) ·
[subagents.md](../_reference/subagents.md)

The **Spec** already lives in the issue body (written by `create-issue-gh`).
**Do not plan** and do not add spec files — the issue is the Spec (lightweight
Spec-First SDD). Pass the body through unchanged.

## Pipeline (fixed order)

| Phase | Who | Output | Stop when |
|-------|-----|--------|-----------|
| 0. Issue + rules gate | you | Issue summary, Rules loaded | plan sections missing, blocking open question |
| Branch | you | working branch | name taken by other work |
| 1. Implement | `implementer` | Implementation report + Evidence | > 30 files; CI/tests still red after 3 repair attempts |
| 2. Verify (parallel, read-only) | `reviewer` ∥ `browser-qa` | Review verdict, E2E report | — |
| 2b. Fix + post-fix verify | `implementer`, then focused `browser-qa` + `reviewer` | Evidence | still red after **2** fix cycles |
| 3. Pull request | you, via [pr.md](pr.md) | PR URL | gate in quality-gates fails |
| Learn (conditional) | you, reading [`learn/SKILL.md`](../learn/SKILL.md) | lesson file update or skip | — |

## Invocation

| Input | Example |
|-------|---------|
| Issue number / URL | `implement #42`, `implement 42`, `implement https://github.com/org/repo/issues/42` |
| PR only | "open the PR" / "finish this branch" with no new work → skip to Phase 3 |

| Flag | Default alias | Purpose |
|------|---------------|---------|
| `implement-with=` | `grok-medium` (Grok 4.6 medium, standard speed); escalation uses `grok-higher` | Phase 1 and 2b model — omit to use the agent frontmatter |
| `review-with=` | `gpt-sol-medium`; `gpt-sol-high` for class `L` | Phase 2 reviewer — omit to use the agent frontmatter |
| `e2e-with=` | `composer` (Composer 2.5 standard) | Phase 2 browser QA — omit to use the agent frontmatter |
| `no-review` | off | skip the reviewer (UI verification still runs when needed) |
| `no-pr` | off | stop after Phase 2b |

Resolve every alias in [models.md](../_reference/models.md); a tier name
(`cheap`, `standard`, `deep`) is accepted and resolves by the flag's role.
Unknown alias → stop and list valid aliases. **Never** a max-effort variant.

**Routing** ([model-routing.md](../_reference/model-routing.md)): each agent
runs at its pinned effort; escalate **once**, one effort step up, only on red
evidence (never `max`; `xhigh` only after a `high` attempt failed). A
`Complexity: L` plan starts the reviewer at `deep`. Explicit `*-with=` flags
always win over routing.

```text
implement #42
→ Phase 0 → branch → run-state start → implementer
  → [reviewer ∥ browser-qa] → fix cycles (≤2) → PR → learn? → run-state clear
```

## Active run (stop-hook opt-in)

After the working branch exists, start an opt-in run so the Cursor `stop` hook
can block premature exit. Resolve the helper (project install vs personal):

```bash
RS=".cursor/hooks/ozzy-run-state.sh"
[[ -x "$RS" ]] || RS="$HOME/.cursor/hooks/ozzy-run-state.sh"
"$RS" start --skill implement --issue <N>
# When Cursor exposes a stable conversation id for this chat, also pass:
#   --conversation-id <id>
```

Update gates as they pass (never write `.git/ozzy` from the shell — the guard
blocks that; only this helper may write `active-run.json`):

```bash
"$RS" set next_step='…'
"$RS" mark local_ci
"$RS" mark post_fix_verify   # or post_fix_verify=skipped
```

**Terminal exit:** After `"$RS" start`, run **`"$RS" clear` on every exit** —
PR opened, `no-pr` (after Learn), CI still red after 3 repair attempts, Phase 2b
exhausted, implementer blocked (>30 files / unrecoverable), or user abort. Never
leave `active-run.json` behind. (Before `start`, there is nothing to clear.)

If neither helper path exists, tell the user to run `make upgrade PROJECT=<path>`
(or `make install-hooks` / `make install-personal`) from Ozzy; do not write
`.git/ozzy` by hand.

Track whether **rework** happened this run (local CI/E2E failure fixed, or
Phase 2b review fix). That flag feeds the conditional `/learn` step.

## Autonomous local CI / test repair (Phases 1, 2b, 3)

When the profile's test suite, lint, or **local CI** fails: **do not stop to
ask the user.** Diagnose, fix, and re-verify autonomously:

1. Read the failing output (tail + failing sections only).
2. Re-run the **specific** failing test or lint check first (fast feedback).
3. Fix the root cause via `implementer` (or yourself for a one-line CI config
   typo). **Anti-cheat:** never weaken assertions, add `skip`/`xit`/`pending`,
   lower coverage thresholds, delete failing tests, or bypass hooks/checks to
   make the suite pass — see [quality-gates.md](../_reference/quality-gates.md).
4. Re-run the **full** local CI (profile CI command / `make run_ci` when present).
5. Repeat up to **3 attempts** total. Still red → stop with a clear diagnosis
   (command, exit code, root cause, what was tried). Mark rework occurred if
   any attempt fixed a prior red run.

Reuse the existing six subagents only — do not invent new ones.

## Phase 0 — Issue + rules gate (mandatory)

1. **Fetch** (resolve `#N`, number or URL):

   ```bash
   gh issue view <number> --json number,title,body,state,labels,comments,url,assignees
   ```

   `gh` fails (auth, not found) → report and stop, unless the user pasted the
   issue body in chat.

2. **Spec / plan check.** The body must contain: **Approach**,
   **Implementation slices** (legacy heading **Slices (in TDD order)** still
   accepted on older issues), **Files to touch**, **Migrations**, **Acceptance
   criteria** with **`AC-*` IDs** (legacy numbered When/Then still accepted),
   **Tests** (with **E2E needed?**), **Assumptions**, **Risks / open questions**,
   **Out of scope**. Missing → stop: "this issue has no Spec / implementation
   plan; run `create-issue-gh`". Do not invent one.
   A **Risks / open questions** item, or a **Assumptions** entry marked
   `[unconfirmed]`, that would change a slice → stop and ask. Do not edit
   the issue to answer it. Do not implement on an unconfirmed assumption that
   changes behavior.

3. **Issue summary** (quote the plan, never rewrite it):

   ```text
   ## Issue summary
   - #N: <title> (<url>) — state, labels
   - Plan: <issue body, unchanged>
   - Acceptance criteria: AC-1..N When/Then list, unchanged
   - Assumptions: <list or none>
   - Out of scope: <plan's Out of scope>
   - E2E needed: yes | no (from the plan)
   - Complexity: S | M | L (classify from the plan with [model-routing.md](../_reference/model-routing.md); no extra LLM call)
   ```

4. **Rules:** follow [rules-manifest.md](../_reference/rules-manifest.md)
   (predict layers → build manifest → read **every** relevant file in full, reusing contents already in your own context)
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

No commit and no push here. Then start the active run (see above).

## Phase 1 — Implement (delegated)

Launch the **`implementer`** subagent (fallback: Task `generalPurpose` on the agent's pinned model).
**Do not pass a Task `model`** unless the user set `implement-with=` — a launch
model overrides the agent file (default: Grok 4.6 medium, standard speed; escalates once to high; see
[models.md](../_reference/models.md)). The subagent does
not see this chat — its prompt must contain:

- Workspace profile, Issue summary (plan verbatim), `## Rules loaded`
- Working branch name; "do not commit, push, or switch branches"
- Follow **Implementation slices** by behavior / AC; report deviations, never
  rewrite the Spec. Respect **Out of scope** strictly.
- **Spec-driven (AC-guided) implementation** — see implementer agent:
  - **Test-first (mandatory only for):** bug fixes (failing regression first) and
    critical business logic (pricing/calculations, auth/permissions, state machines,
    webhooks/idempotency).
  - **Behavior-first** for UI/Hotwire, CSS, simple CRUD, scaffolds, configs,
    straightforward refactors — implement then verify with integration/request/system
    specs + `browser-qa` when E2E applies.
  - Prefer integration/request specs and E2E over mock-heavy unit tests.
- Surgical scope; ≤ 30 files versus base or stop and report
- **UI reuse:** search existing shared UI components, partials, helpers,
  tokens and controllers before creating any new one; reuse or minimally
  extend; justify any new component ([ui-component-reuse.md](../_reference/ui-component-reuse.md))
- Before finishing: **Spec → Code → Test traceability** — every `AC-*` has
  implementation + verification; nothing from Out of scope leaked in
- Project conventions from the project's rules and `AGENTS.md` (base classes,
  folder layout, naming); persistence hooks / callbacks only normalize, side
  effects live in services/jobs; migrations via `schema-via-migrations`
- Done = gates **G1**, **G2**, **G7** (when configured), and opt-in **G9/G10** as
  applicable per [quality-gates.md](../_reference/quality-gates.md);
  returned as `## Implementation report` + `## Evidence` with an
  **AC → verification** map (every AC listed; note test-first regressions)
- Anti-cheat and the autonomous repair loop apply inside the subagent too

**After Phase 1 (you):** check the Evidence block (exit codes, coverage, file
count, AC → verification). Run `git diff --stat <base>...` yourself.

- **Missing evidence, an AC without verification, or failed traceability** (but
  not merely a red suite): resume the same subagent once with the gap; still
  incomplete → **escalate once** to relaunch `implementer` at the escalation
  target with what failed.
- **Red suite / local CI failure:** go straight to the **autonomous local CI /
  test repair** loop (≤ 3 attempts; same steps as
  [auto-fix loop](../_reference/quality-gates.md#auto-fix-loop-red-gates)) —
  do not stack resume/escalate on top.

Then run (or confirm) **local CI**. On failure, use that same repair loop. Still
red after 3 attempts → stop with diagnosis, **`"$RS" clear`**, report. On green:
`"$RS" mark local_ci` (re-mark after Phase 2b if CI was dirtied). Map slices
(done / partial / N/A).

## Phase 2 — Verify (parallel, read-only)

Launch in **one message** so they run concurrently (both are read-only, so
they can share the checkout). Omit Task `model` unless the matching flag was set:

| Subagent | When | Prompt includes |
|----------|------|-----------------|
| `reviewer` (`review-with`) | unless `no-review` | profile, base branch, Issue summary (AC-1..N, Out of scope), Rules loaded; **Spec-to-diff** anti-drift; **UI reuse** check when the diff adds UI |
| `browser-qa` (`e2e-with`) | views / UI components / interactive or multi-step flows changed, or plan says **E2E needed: yes** | dev URL, journeys from acceptance criteria, clean state, credentials |

Before `browser-qa`: make sure the stack is up (profile start command, e.g. `make up` —
reuse a running stack) and prepare the clean state yourself (see
`end2end-tests` Step 3). If the plan requires automated UI regression, Phase 1
must already have added automated E2E tests with the project's E2E tool
(see the Workspace profile).

Re-check the class before launching: if the diff has ≥ 15 files or touches an
authentication, authorization, payments, secrets, deletion or concurrency area
that the plan did not mention, treat the change as `L` (reviewer at `deep`).
A `Confidence: low` review is rerun **once** at the escalation target; do not
rerun twice.

Skip `browser-qa` with a stated reason when the change is backend-only and
integration tests cover the acceptance criteria.

## Phase 2b — Fix cycles + post-fix verification (max 2 cycles)

Enter when the reviewer returned **FIX_REQUIRED** (P0/P1) or browser-qa has a
**FAIL**. Cap **total** fix cycles at **2**. Each cycle:

1. Launch `implementer` (same effort as Phase 1; at the escalation target if
   Phase 1 already escalated) with the findings list only (P0 then P1; P2/P3
   listed as "optional, skip unless trivial"). Same constraints, Evidence, and
   anti-cheat rules. Mark rework occurred.
2. **Whenever Phase 2b edits code**, automatically run a **focused post-fix
   verification** (do not skip):
   - `browser-qa` again when E2E applied in Phase 2 (or when the fix touched UI).
   - A focused `reviewer` pass checking **only the Phase 2b diff** against the
     prior P0/P1 findings and regressions (not a full re-review of the whole PR).
3. If local CI is red after the fix, run the autonomous CI repair loop (shares
   the same 3-attempt budget for this phase's CI failures; steps per
   [auto-fix loop](../_reference/quality-gates.md#auto-fix-loop-red-gates)).
4. If still FIX_REQUIRED / FAIL after **2** cycles → **`"$RS" clear`**, stop and
   report clearly; list leftovers under **Known follow-ups**. Do not open the
   PR unless the user overrides.

When Phase 2 needed no fixes: mark
`ozzy-run-state.sh mark post_fix_verify=skipped`. When post-fix verification
passes: `mark post_fix_verify`.

## Phase 3 — Pull request (CI-gated)

Skip when `no-pr` — after Learn (if rework), **`"$RS" clear`** and return. Otherwise read and follow [pr.md](pr.md) in full. Summary
of the hard gates (details in [quality-gates.md](../_reference/quality-gates.md)):
never on the default branch · no secrets · **G3** size · **G7** green · **G8** tier in PR body · local CI green
before push · `Fixes #<N>` (or `Refs #<N>`) · comment the PR URL on the issue.

If local CI fails here, use the autonomous repair loop (up to 3 attempts) —
do not stop to ask. Still red → do not push; **`"$RS" clear`**, report.

On success: mark `local_ci` and `post_fix_verify` if needed, then **`"$RS" clear`**
before or after Learn.

Return: PR URL, base ← head, CI outcome, issue link, commit created (yes/no),
reviewer verdict, browser-qa overall, and any Known follow-ups.

## Learn (conditional)

After Phase 3 (or after Phase 2b when `no-pr`), if **rework occurred** this
run (any local CI/E2E failure that you fixed, or any Phase 2b review fix),
read the file [`../learn/SKILL.md`](../learn/SKILL.md) directly, relative to this
`implement/SKILL.md` (project or personal install), and follow its instructions
once yourself. Do **not** invoke it through the Skill tool or delegate it to a
subagent: `learn` sets `disable-model-invocation: true`. If everything passed
on the first try, **skip** this step (zero extra tokens).

## Checklist

- [ ] Phase 0: issue fetched · plan sections present (including Acceptance criteria and Assumptions) · no blocking question or unconfirmed assumption that changes a slice · rules read in full
- [ ] Branch: non-default branch before any edit; active-run started; no commit/push yet
- [ ] Phase 1: Evidence (G1 diff coverage, G2, G7 security, new-deps, risk tier, opt-in eval/mutation, ≤30 files / ≤700 lines, AC traceability); CI repair ≤ 3 attempts if needed
- [ ] Phase 2: reviewer ∥ browser-qa launched together (or skip reason stated)
- [ ] Phase 2b: ≤ 2 fix cycles; each edit followed by focused post-fix verification
- [ ] Phase 3: pr.md followed; full test suite green before every commit; CI green before push; PR linked to issue; active-run cleared
- [ ] Learn: ran only when rework occurred
