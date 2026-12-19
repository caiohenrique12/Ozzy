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

## G6 — retired (formerly Verified HEAD / push lock)

- Removed. `create-pr` no longer runs `ozzy-verify.sh` after the local CI, and
  neither the Cursor hook nor the git `pre-push` hook blocks `git push` or
  `gh pr create` for a missing verification marker.
- The gate before a push or `gh pr create` is G4: the local CI command green on
  the current `HEAD`. Do not rerun the unit or e2e suites just to write a marker.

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

## Auto-fix loop (red gates)

Applies whenever a verification or CI gate is red: unit tests, e2e, browser-qa
**FAIL**, lint, typecheck, security scan, dependency audit, coverage,
`make run_ci` / the profile's CI command, `ozzy-verify.sh`, or a commit hook.
A red gate that can be fixed is work to do, not a result to summarize.

Each **fix round**:

1. **Diagnose** the root cause from the exit code and the failing sections of the
   saved log (tail only, never the whole log).
2. **Fix** the cause (the orchestrator itself for a small fix, or the
   `implementer` when the skill delegates). Keep the change surgical.
3. **Commit** the fix when the step is commit-gated (the tree was already
   committed, or the gate runs on a committed `HEAD`).
4. **Re-run** the same gate. Exit 0 → continue the workflow; once green, push
   and open the PR when that is the next step. Still red → next round.

Keep a short count of rounds and of the last error, so the stop conditions can
be checked.

**Never to get green:** skip, delete or weaken a test; loosen an assertion or
lower a coverage threshold; silence, disable or relax a linter, typecheck or
security scan; `--no-verify`.

**Stop and report** (only these end the loop early):

- The **exact same error** repeats **3 consecutive times** with no progress.
- **5 fix rounds** in total (hard cap across the whole run).
- Diff safety (G3 / G5): the change would exceed **30 files** versus base, or
  **secrets** appear in the diff.
- External blockers or product/human decisions: missing credentials or env
  vars, an external service down, or a failure that can only be resolved by
  changing product behavior or weakening a check.

When a stop condition is hit, report the failing command, its exit code, the
root cause, the rounds tried, and which stop condition ended the loop. Do not
push or open a PR on a red gate.
