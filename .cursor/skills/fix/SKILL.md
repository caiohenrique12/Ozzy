---
name: fix
description: >-
  Fixes a defect the user saw in code, a review comment or a failing CI run:
  investigate the cause, decide, fix with a red-first test, then unit tests,
  then e2e, and only then push. Project-agnostic. Use when the user says fix,
  correct, "CI broke", "the build is red", "this test fails", or points at a
  bug without a planned issue (for a planned issue use implement).
metadata:
  argument-hint: "[<ci-run-url | file:line | description>] [no-push]"
---

# Fix (investigate → fix → unit → e2e → push)

You are the **orchestrator**. The rule this skill exists for: **never push a
change that has not passed the unit suite and the e2e decision on the committed
HEAD.** The rule is enforced by the push lock (`ozzy-guard.sh` +
`ozzy-verify.sh`, see [quality-gates.md](../_reference/quality-gates.md) G6), so a
skipped step shows up as a blocked push, not as a broken branch.

**Start:** read [workspace.md](../_reference/workspace.md) and print the
**Workspace profile** (unit command, e2e, lint, CI). Check the hooks exist:
`.cursor/hooks/ozzy-verify.sh` missing → tell the user to run
`make install-hooks PROJECT=<path>` from the Ozzy repo, and continue without
pushing. References:
[quality-gates.md](../_reference/quality-gates.md) ·
[rules-manifest.md](../_reference/rules-manifest.md) ·
[model-routing.md](../_reference/model-routing.md) ·
[subagents.md](../_reference/subagents.md)

No new subagent: this skill reuses `planner`, `implementer` and `reviewer`, and
adds no model call of its own (model routing: no subagent for a few tool calls).

## Flow

| Phase | Who | Output | Stop when |
|-------|-----|--------|-----------|
| 0. Branch + class | you | branch, `Complexity: S \| M \| L` | on the default branch with no way to branch |
| 1. Investigate (no edits) | you | `## Diagnosis` | cause unproven, or not reproducible |
| 2. Decide | you (`planner` only for `L` / low confidence) | fix plan, in the diagnosis | the fix means weakening a test, a threshold or a rule |
| 3. Fix | you for `S`, `implementer` for `M`/`L` | red test, then green | auto-fix loop stop condition |
| 4. Review | `reviewer` (`M`/`L` only) | verdict | `FIX_REQUIRED` left after a loop stop condition |
| 5. Full suite → commit → verify | you + `ozzy-verify.sh` | marker for HEAD | unit or e2e red after a loop stop condition |
| 6. Push | you (the hook checks) | pushed SHA | `no-push`, or the hook denies |

## Phase 0 — Branch and class

- On the default branch: `git checkout -b fix/<slug>` (3–5 words). On another
  branch (a PR branch the CI failure belongs to): stay. Never commit on the
  default branch (G5).
- Classify with [model-routing.md](../_reference/model-routing.md): `S` (≤ 5
  files, one obvious cause), `M` (everything else), `L` (≥ 15 files, migration
  on existing data, auth, authz, payments, secrets, deletion or concurrency).

## Phase 1 — Investigate (read-only; do not edit yet)

1. **Reproduce first.** A fix without a red reproduction is a guess.
   - **CI failure:** `gh run list --branch <branch> --limit 5`, then
     `gh run view <id> --log-failed > /tmp/fix-<id>.log`. Read only the tail and
     the failing sections (never the whole log, no subagent). Then run the failing
     test or command locally with the profile's single-test command.
   - **Seen in code / review comment:** read the cited code and its callers and
     tests; write the failing test (or command) that shows the defect.
   - **Production symptom:** use `vps-read-only-logs`; the `log-summarizer` is for
     that bulk reading only.
2. Cannot reproduce locally (flaky, env-only, needs secrets)? Say so and stop with
   the evidence you have. Do not edit blind and do not "fix" by retrying.
3. Print:

   ```text
   ## Diagnosis
   - Symptom: <what fails, where — log line or test name>
   - Reproduction: <command → exit code, or failing test>
   - Root cause: <file:line and why>
   - Confidence: high | medium | low
   - Fix: <smallest change that removes the cause>
   - Complexity: S | M | L
   - E2E needed: yes | no (why)
   ```

## Phase 2 — Decide

- `Confidence: low`, or `Complexity: L` → run the `planner` (deep) with the
  diagnosis, or stop and ask the user. One escalation at most.
- If the only way to go green is to **weaken the check** (delete or skip a test,
  loosen an assertion, lower a coverage threshold, silence a linter), stop and
  ask. That is a product decision, not a fix.
- **E2E needed: yes** when the diff touches views, UI components, routes, auth or
  onboarding, or a multi-step flow, or the failing job was the e2e job. Otherwise
  `no`, with the reason. When the profile has no automated e2e (`browser-only`),
  run `browser-qa` through `end2end-tests` and put its verdict in the reason.

## Phase 3 — Fix (TDD, surgical)

- Follow [rules-manifest.md](../_reference/rules-manifest.md) for the layers the
  fix touches; before editing, read the needed rule files that are not already
  in your own context.
- Red first: the reproduction from Phase 1 becomes a regression test that fails
  for the right reason. Then the smallest production change. No drive-by
  refactors; ≤ 30 files (G3).
- `S`: you edit directly. `M`/`L`: launch the `implementer` with the profile,
  the diagnosis (as the plan), the rules loaded, and "do not commit or push".
  Check its Evidence block (G1, G2); red or incomplete → resume once, then
  escalate once ([model-routing.md](../_reference/model-routing.md)), then keep
  fixing with the [auto-fix loop](../_reference/quality-gates.md#auto-fix-loop-red-gates)
  until green or a loop stop condition is hit.
- Mutating migrations or the generated schema: `schema-via-migrations`.
- UI touched: search existing shared UI components before adding a new one;
  reuse or minimally extend, and justify any new component
  ([ui-component-reuse.md](../_reference/ui-component-reuse.md)).

## Phase 4 — Review

`M` and `L` only: launch the `reviewer` (read-only; `deep` for `L`) with the
diagnosis, the diff and the rules. `FIX_REQUIRED` → fix the P0/P1 findings, then continue;
list anything still open in the final report. `S` skips review.

## Phase 5 — Commit and verify (the gate)

1. **Pre-commit gate (G1/G5):** run the full test suite from the Workspace
   profile (e.g. `make tests`) and confirm exit `0`. Red → back to Phase 3 with
   the failing output and follow the
   [auto-fix loop](../_reference/quality-gates.md#auto-fix-loop-red-gates).
   Never commit while tests are red or were skipped to get green.
2. Commit the green fix yourself (short message, why not what; no secrets).
3. Run the gate on the committed, clean tree to bind the marker to `HEAD`:

   ```bash
   .cursor/hooks/ozzy-verify.sh run --unit '<unit command from the profile>' \
     --e2e '<e2e command>'            # or: --no-e2e '<reason from Phase 2>'
   ```

   It runs the unit suite, then e2e, and writes the marker for this exact `HEAD`
   only when both exit 0 and the tree is still clean. Read only its exit code and
   the log tail it prints. `.ozzy/verify.env`, when the project has one, overrides
   the commands you pass.
4. Red → back to Phase 3 with the failing output, fix, re-run the full suite
   (exit `0`), commit and re-run the gate, following
   the [auto-fix loop](../_reference/quality-gates.md#auto-fix-loop-red-gates) until
   the gate exits 0 or a loop stop condition is hit. Any new commit
   needs a new run: the marker belongs to one SHA.
5. Also run the profile's lint check (G2) and, before opening a PR, the local CI
   (G4) via [create-pr](../create-pr/SKILL.md). A red lint or CI follows the same
   auto-fix loop.

## Phase 6 — Push

Unless `no-push`: `git push -u origin HEAD` (never `--force`, never the default
branch). If the hook denies, read its message and fix the cause; do not look for
another way to push. For a CI failure on an open PR, after the push check the new
run's status (`gh run list --branch <branch> --limit 1`); a red result starts a
new diagnosis and continues the auto-fix loop (Phase 1 → 6) until CI is green or
a loop stop condition is hit. To open a PR, follow `create-pr`.

## Final report

Diagnosis (root cause + evidence), files changed, commit SHA, gate output
(unit command → exit, e2e ran | skipped + reason), reviewer verdict, whether it
was pushed and the branch, and anything not verified.

## Rules

- No edit before a reproduction and a diagnosis; no push without the marker.
- No commit before the full test suite exits `0` on the tree being committed.
- Never skip, delete or weaken a test to get green; never `--no-verify`.
- Never write `.git/ozzy/*` or set `OZZY_SKIP_GATE`; only `ozzy-verify.sh` writes
  the marker, and only a human bypasses the gate.
- Red gates are fixed until green with the auto-fix loop; stop only on its stop
  conditions (same error 3 consecutive times with no progress, 5 fix rounds in
  total, over 30 files or secrets in the diff, external blocker or product
  decision). Model escalation: once.
