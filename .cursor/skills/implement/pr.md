# Phase 3 — Pull request (CI-gated)

The PR mechanics are the **`create-pr`** skill
([../create-pr/SKILL.md](../create-pr/SKILL.md)); follow it in full. `implement`
adds the gates below on top. Gate definitions:
[quality-gates.md](../_reference/quality-gates.md).

```
PR Progress:
- [ ] 1. Gather git/PR context (create-pr Step 1)
- [ ] 2. Commit uncommitted shippable work — never secrets (create-pr Step 2)
- [ ] 3. Review size ≤ 30 files (G3) — over 30: stop, propose a split
- [ ] 4. Local CI: `make run_ci` when the Makefile defines it (create-pr Step 3, G4) — exit code and log tail only; red: auto-fix loop via implementer until green or a stop condition
- [ ] 5. Push only when local CI is green (create-pr Step 4)
- [ ] 6. gh pr create with Summary, Test plan, Fixes #N (create-pr Step 5)
- [ ] 7. Comment the PR URL on the issue
- [ ] 8. Return PR URL + verdicts
```

## implement-specific additions

- If `HEAD` is the default branch, stop: create the working branch first
  (see SKILL.md "Branch"). Never commit on `main`/`master`.
- Any CI failure — test job, coverage, lint, security scan, type check or
  dependency audit — is fixed (delegate to `implementer`) and CI re-run,
  following the
  [auto-fix loop](../_reference/quality-gates.md#auto-fix-loop-red-gates)
  until CI is green. Stop and report only on a loop stop condition (same error
  3 consecutive times with no progress, 5 fix rounds in total, over 30 files or
  secrets in the diff, external blocker or product decision). Never weaken a
  test, threshold, linter or scan to get green.
- PR body adds, after **Test plan**:

  ```markdown
  ## Verification
  - Review: <APPROVE | FIX_REQUIRED → fixed in <n> round(s) | skipped>
  - Browser QA: <PASS | FAIL | BLOCKED | skipped (reason)>

  ## Known follow-ups
  - <P2/P3 or still-open items, or "none">
  ```
