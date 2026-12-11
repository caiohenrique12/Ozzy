# Quality gates (shared)

One definition of "done" for every ozzy skill that writes code or opens a PR.
Commands come from the **Workspace profile** (`workspace.md`).

## G1 — Tests green

- Full suite command from the profile (e.g. `make tests`) exits **0**.
- Every test passed; no new `skip`, no weakened assertions.
- Coverage: if the project sets a coverage threshold (see AGENTS.md / project
  config), the run meets it. Never lower the threshold or add coverage skips
  to hide new code.
- When the issue has **Acceptance criteria**, each numbered WHEN/THEN has a
  test in the project's test framework (from AGENTS.md / project config) that
  was written **red first**, then made green. No criterion left untested.

## G2 — Lint

- Autocorrect only in **write** phases: profile lint-fix command (e.g.
  `make fix_lint`).
- **Read-only** phases (review, audit) use a **check-only** command
  (e.g. `make lint`, or the project's linter without its fix flag). Never autocorrect while
  reviewing.

## G3 — Review size

- A PR changes **at most 30 files** versus its base (tests count).
- Count with `git diff --name-only <base>...HEAD | wc -l` after committing.
- Over 30 → do not run CI, do not push; propose a split (Cursor's built-in
  `/split-to-prs` can help).

## G4 — Local CI

- The profile's CI command (`bin/ci`, `bin/ci-check`, `make ci`…) exits 0 on the
  current `HEAD` before any push or `gh pr create`. Save the output to a temp
  file and read only the exit code, the tail and the failing sections.

## G5 — Git safety

- Never commit on the default branch. Never `--force` / `--force-with-lease`,
  `reset --hard`, `--no-verify`, or amend pushed commits unless the user asked
  for that exact action.
- Never commit secrets (`.env*`, `config/master.key`, `*.pem`, credentials,
  tokens). Stop and warn instead.
- Never hand-edit the generated schema file, e.g. `db/schema.rb` or `db/structure.sql` (see `schema-via-migrations`).

## G6 — Verified HEAD (push lock)

- Before any `git push` or `gh pr create`, the **committed, clean** `HEAD` must
  carry a marker written by `.cursor/hooks/ozzy-verify.sh run`: the profile's unit
  command exited 0, and the e2e command exited 0 **or** e2e was skipped with a
  recorded reason (`--no-e2e '<reason>'`; allowed only when the change cannot affect
  a user journey, or the profile has no automated e2e).
- The marker is bound to one SHA and its tree. A new commit, an amend, or any
  uncommitted change invalidates it: run the gate again.
- Enforced, not requested: `ozzy-guard.sh` (Cursor hook) denies the push without a
  marker, and the optional git `pre-push` hook does the same outside Cursor.
  `.ozzy/verify.env` can pin the commands and forbid skipping e2e
  (`OZZY_E2E_REQUIRED=1`). Never write `.git/ozzy/*` by hand; never set
  `OZZY_SKIP_GATE` (a human-only bypass).
- G6 is separate from G4: the local CI script can be green and still leave `HEAD`
  unverified if nobody ran the gate on this exact commit.

## Evidence block (every write/verify subagent returns this)

Do not accept "tests pass" without evidence. Subagents end with:

```text
## Evidence
- Branch: <name> @ <short sha or "uncommitted">
- Files changed: <n> (git diff --stat <base>... | tail -1)
- Tests: <command> → exit <code>, <passed>/<total>, coverage <x%>
- Lint: <command> → exit <code>
- Criteria → tests:
  - C1: <test path or name> (red then green)
  - C2: …
- Not verified / blockers: <list or "none">
```

The orchestrator re-runs **one** cheap check itself (e.g. `git diff --stat`, or
the slice test) before moving to the next phase.
