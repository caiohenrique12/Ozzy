# Phase 3 — Pull request (CI-gated)

The PR mechanics are the **`create-pr`** skill
([../create-pr/SKILL.md](../create-pr/SKILL.md)); follow it in full. `implement`
adds the gates below on top. Gate definitions:
[quality-gates.md](../_reference/quality-gates.md).

```
PR Progress:
- [ ] 1. Gather git/PR context (create-pr Step 1)
- [ ] 2. Commit uncommitted shippable work — never secrets (create-pr Step 2)
- [ ] 3. Review size ≤ 30 files and ≤ 700 lines (G3) — over either: stop, split
- [ ] 3b. Security/SCA/secrets (G7) + new-dependency justification
- [ ] 4. Local CI: `make run_ci` when defined (G4); opt-in eval/mutation (G9–G10)
- [ ] 5. Push only when local CI is green (create-pr Step 4)
- [ ] 6. gh pr create with Summary, Test plan, Fixes #N (create-pr Step 5)
- [ ] 7. Comment the PR URL on the issue
- [ ] 8. Return PR URL + verdicts
```

## implement-specific additions

- If `HEAD` is the default branch, stop: create the working branch first
  (see SKILL.md "Branch"). Never commit on `main`/`master`.
- Test or diff-coverage failures: fix via `implementer` and re-run CI. **G7**
  security/SCA/secrets failures: stop unless the user accepts risk in chat.
  PR body must include **PR Risk Tier** (G8) per create-pr.
- PR body adds, after **Test plan**:

  ```markdown
  ## Verification
  - Review: <APPROVE | FIX_REQUIRED → fixed in round 1 | skipped>
  - Browser QA: <PASS | FAIL | BLOCKED | skipped (reason)>

  ## Known follow-ups
  - <P2/P3 or still-open items, or "none">
  ```
