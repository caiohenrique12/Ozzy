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
- [ ] 4. Local CI: `make run_ci` when the Makefile defines it (create-pr Step 3, G4) — exit code and log tail only; red: fix via implementer, re-run
- [ ] 4b. Verify HEAD (G6, create-pr Step 3b): unit + e2e marker for this commit — the e2e decision follows "E2E needed" from the plan
- [ ] 5. Push only when green and verified (create-pr Step 4)
- [ ] 6. gh pr create with Summary, Test plan, Fixes #N (create-pr Step 5)
- [ ] 7. Comment the PR URL on the issue
- [ ] 8. Return PR URL + verdicts
```

## implement-specific additions

- If `HEAD` is the default branch, stop: create the working branch first
  (see SKILL.md "Branch"). Never commit on `main`/`master`.
- Test-job or coverage failures in CI are fixed (delegate to
  `implementer`) and CI re-run. Lint, security-scan, type-check or
  dependency-audit failures: stop unless the user asks to fix.
- PR body adds, after **Test plan**:

  ```markdown
  ## Verification
  - Review: <APPROVE | FIX_REQUIRED → fixed in round 1 | skipped>
  - Browser QA: <PASS | FAIL | BLOCKED | skipped (reason)>

  ## Known follow-ups
  - <P2/P3 or still-open items, or "none">
  ```
