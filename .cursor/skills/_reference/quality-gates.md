# Quality gates (shared)

One definition of "done" for every ozzy skill that writes code or opens a PR.
Commands come from the **Workspace profile** (`workspace.md`).

## G1 — Tests green

- Full suite command from the profile (e.g. `make tests`) exits **0**.
- Every test passed; no new `skip`, no weakened assertions.
- Coverage: if the project sets a coverage threshold (see AGENTS.md / project
  config), the run meets it. Never lower the threshold or add coverage skips
  to hide new code.
- **Spec-First (issue = Spec):** when the issue has **Acceptance criteria**
  (`AC-1` … `AC-N`), each **When / Then** must have **implementation** and
  **behavior verification** (integration/request/system spec, or E2E) in the
  project's test framework (AGENTS.md / config). No AC left uncovered.
- **Selective test-first:** regression tests **must** fail before the fix for
  bug-fix slices and critical business logic (pricing/calculations, auth/permissions,
  state machines, webhooks/idempotency). Other slices are behavior-first — no
  blanket red-green-refactor requirement.
- Prefer integration/request specs and E2E over mock-heavy unit tests tied to
  implementation detail.

## Anti-cheat (hard)

Never "make green" by cheating the suite or the gates:

- Do not weaken or delete assertions, broaden matchers to hide failures, or
  replace a failing expectation with a tautology.
- Do not add `skip` / `xit` / `pending` / `omit` (or equivalent) to silence a
  failing test you introduced or broke.
- Do not lower coverage thresholds, add coverage exclusion comments for new
  code, or bypass lint/CI jobs to hide regressions.
- Do not disable hooks (`--no-verify`, `OZZY_SKIP_GATE`, removing hook
  entries) to push past a red gate.

Fix the product code or the test's legitimate expectation instead.

## Autonomous local CI / test repair

When local tests, lint, or the profile CI command fail during `implement`
(Phases 1, 2b, or 3) or equivalent write flows:

1. Diagnose from the failing output (tail + failing sections).
2. Re-run the **specific** failing test or lint check first.
3. Fix the root cause (respecting Anti-cheat).
4. Re-run **full** local CI.
5. At most **3 attempts**. Still red → stop with a diagnosis; do not ask the
   user between attempts.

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
- AC → verification:
  - AC-1: <integration/request/system spec or E2E path> (test-first | behavior-first)
  - AC-2: …
- Out of scope respected: <yes | list leakage>
- Not verified / blockers: <list or "none">
```

The orchestrator re-runs **one** cheap check itself (e.g. `git diff --stat`, or
the slice test) before moving to the next phase.
