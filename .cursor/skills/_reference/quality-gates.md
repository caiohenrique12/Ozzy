# Quality gates (shared)

One definition of "done" for every ozzy skill that writes code or opens a PR.
Commands come from the **Workspace profile** ([workspace.md](workspace.md)).

## G1 — Tests green

- Full suite command from the profile (e.g. `make tests`) exits **0**.
- **Pre-commit (every commit):** Before **every** `git commit`, run the full test suite from the Workspace profile (e.g. `make tests`) and confirm it exits `0` —
  not only before push/PR. Never create a commit while tests are red or were
  skipped to get green. If the tree changes after a green run, run the full
  suite again before committing.
- Every test passed; no new `skip`, no weakened assertions.
- **Global coverage:** if the project sets a threshold (AGENTS.md / config), the
  run meets it. Never lower thresholds or add coverage skips for new code.
- **Diff coverage:** new/changed lines in `<base>...HEAD` must be covered (use the
  profile's `diff_coverage` command when configured; otherwise assert from the
  coverage report that touched production lines are not uncovered).
- **Assertion strength:** forbid tautological tests that recompute the expected
  value with the same formula/implementation under test; assertions must check
  observable behavior or independent expectations.
- **No error swallowing:** empty or overly broad `rescue` / `except` / `catch`
  without logging or re-raise is **P1** on review. Prefer narrow handling.
- **Spec-First:** each `AC-*` has implementation + behavior verification
  (integration/request/system spec or E2E). **Selective test-first** for bug
  fixes and critical business logic only.
- Prefer integration/request specs and E2E over mock-heavy unit tests.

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

## G2 — Lint & complexity (anti-erosion)

- Autocorrect only in **write** phases: profile lint-fix command (e.g.
  `make fix_lint`).
- **Read-only** phases use **check-only** lint (never autocorrect while
  reviewing).
- Run the project's complexity / duplication rules (`rubocop`, `ruff`, etc.) as
  documented in the profile — no gradual erosion via disabled cops or broad
  `rubocop:disable` / `noqa` without justification.

## G3 — Review size

- **Files:** at most **30** changed paths versus base (tests count).
- **Lines:** at most **700** changed lines in the diff (`git diff <base>...HEAD
  --numstat`, sum additions+deletions). **Exclude** from the count: lockfiles
  (`Gemfile.lock`, `package-lock.json`, `yarn.lock`, `poetry.lock`, …),
  generated artifacts, and snapshot files — use judgment; when unsure, include.
- Exceeding **either** limit → do not run CI or push; propose a split
  (`/split-to-prs`).

```bash
git diff --name-only <base>...HEAD | wc -l
git diff <base>...HEAD --numstat | awk '!/lock|snapshot|schema\.rb/ {s+=$1+$2} END {print s+0}'
```

## G4 — Local CI

- The profile's CI command exits **0** on current `HEAD` before push or
  `gh pr create`. Save output to a temp file; read exit code, tail, failing
  sections only.

## G5 — Git safety

- **Full suite green before every commit:** Before **every** `git commit`, run the full test suite from the Workspace profile (e.g. `make tests`) and confirm it exits `0`
  (G1). A red suite → auto-fix loop, then commit only once it exits `0`.
- Never commit on the default branch. Never `--force` / `--force-with-lease`,
  `reset --hard`, `--no-verify`, or amend pushed commits unless the user asked
  for that exact action.
- Never commit secrets (`.env*`, `config/master.key`, `*.pem`, credentials,
  tokens). Stop and warn instead.
- Never hand-edit the generated schema file (see `schema-via-migrations`).

## G6 — retired (formerly Verified HEAD / push lock)

- Gate before push is **G4** (green local CI).

## G7 — Security, SCA & secrets (blocking when configured; zero-cost)

Before push/PR, run **whatever free local scanners the profile lists** (seconds,
no paid services). If none are configured, run **available** tools from the
stack when present on PATH — do not install heavy deps from Ozzy itself.

| Stack | Examples (use only if installed or in profile) |
|-------|-----------------------------------------------|
| Rails/Ruby | `brakeman`, `bundler-audit` |
| Python | `pip-audit`, `ruff check` (security rules) |
| JS/TS | `npm audit`, `yarn npm audit`, `pnpm audit` |
| Cross-stack | `gitleaks detect --source .` (or profile `secrets_scan`); optional `semgrep --config auto` |

- **Secrets on the diff:** at minimum, scan changed hunks for high-entropy tokens,
  private keys, and `.env` patterns when `gitleaks` is unavailable.
- Any finding at **high/critical** severity (or equivalent) → **block** push until
  fixed or explicitly accepted by the user in chat (not by weakening the scanner).

### New dependencies (guard)

Any **new** dependency added in `Gemfile`, `pyproject.toml`, `requirements*.txt`,
`package.json`, `go.mod`, etc. must either:

- Be named in the issue/Spec/plan, **or**
- Be justified in the PR description (why stdlib / existing deps were not enough).

Undocumented new deps → **High Risk** tier and block fast-merge.

## G8 — PR risk tier (process)

Classify every PR in the description and Evidence (reviewer confirms):

| Tier | Examples | Merge expectation |
|------|----------|-------------------|
| **Low Risk** | Copy/docs, isolated UI/CSS, small refactors not touching data/auth/money/integrations | All gates green + cross-model-family `reviewer` **APPROVE** → fast-merge *candidate* (human policy may still apply) |
| **High Risk** | DB migrations, auth/permissions, pricing/payments/billing, webhooks, secrets/infra/CI, **new dependencies**, critical business rules | **Mandatory human review** — banner at top of PR body |

Reviewer: if the diff touches High Risk signals, set tier **High** even when the
author omitted it. Flag undocumented deps as **P1**.

## G9 — Eval (opt-in)

When the profile defines an **`eval`** command (AI/LLM repos) and the diff changes
prompts, tools, or agent orchestration: run it with **zero tolerance** on critical
invariants (hallucinated prices/items, policy violations). If not configured:
`skipped — not configured`.

## G10 — Mutation (opt-in, diff-scoped)

When the profile defines **`mutation`** (command + surviving-mutant threshold):

- Scope **only** critical business-logic files **in the PR diff** (services,
  domain, pricing, idempotency helpers — never whole-repo, views, controllers,
  migrations).
- Suggested OSS tools: **mutineer** (Ruby/Rails, MIT; RSpec/Minitest; note
  `mutant` is paid for private repos) · **mutmut** (Python).
- Fails if surviving mutants exceed the configured threshold. If not configured:
  `skipped — not configured`.

## Evidence block (every write/verify subagent returns this)

Do not accept "tests pass" without evidence. Subagents end with:

```text
## Evidence
- Branch: <name> @ <short sha or "uncommitted">
- Files changed: <n> / lines ~<m> (git diff --stat <base>... | tail -1)
- Tests: <command> → exit <code>, <passed>/<total>, coverage <x%>
- Diff coverage: <command/result or "profile default — see report">
- Lint: <command> → exit <code>
- Security/SCA/secrets: <commands run> → exit <codes>; findings <none | summary>
- New dependencies: <none | list + plan/PR justification>
- UI reuse: <n/a (no UI) | reused <path> | extended <path> | new <path> — why no existing component fits>
- PR Risk Tier: Low | High — <one-line reason>
- Eval: pass | fail | skipped — not configured
- Mutation: pass | fail (N survivors) | skipped — not configured
- AC → verification:
  - AC-1: <path> (test-first | behavior-first)
  - AC-2: …
- Out of scope respected: <yes | list leakage>
- Not verified / blockers: <list or "none">
```

The orchestrator re-runs **one** cheap check itself before the next phase.

## Auto-fix loop (red gates)

**Harness-loop** (`/implement` active-run, stop hook, phased review and fix
cycles) owns phase order and when the run may exit; this loop is the shared
red-gate repair cycle inside skills (`create-pr`, `fix`, `implement`) whenever
a verification command fails.

Applies whenever a verification or CI gate is red: unit tests, e2e, browser-qa
**FAIL**, lint, typecheck, security scan, dependency audit, coverage,
`make run_ci` / the profile's CI command, or a commit hook. A red gate that can
be fixed is work to do, not a result to summarize. Inside `/implement`, the
tighter **Autonomous local CI / test repair** budget (≤ 3 attempts) and Phase
2b fix-cycle cap (≤ 2) still apply on top of this loop.

Each **fix round**:

1. **Diagnose** the root cause from the exit code and the failing sections of the
   saved log (tail only, never the whole log).
2. **Fix** the cause (the orchestrator itself for a small fix, or the
   `implementer` when the skill delegates). Keep the change surgical (respect
   **Anti-cheat** above).
3. **Commit** the fix when the step is commit-gated (the tree was already
   committed, or the gate runs on a committed `HEAD`) — only after the **full
   test suite** exits `0` (G1 pre-commit). Never commit a fix while tests are red.
4. **Re-run** the same gate. Exit 0 → continue the workflow; once green, push
   and open the PR when that is the next step. Still red → next round.

Keep a short count of rounds and of the last error, so the stop conditions can
be checked.

**Never to get green:** skip, delete or weaken a test; loosen an assertion or
lower a coverage threshold; silence, disable or relax a linter, typecheck or
security scan; `--no-verify`.

**Stop and report** (only these end the loop early):

- The **exact same error** repeats **3 consecutive times** with no progress.
- **5 fix rounds** in total (hard cap across the whole run; harness-loop may
  stop earlier).
- Diff safety (G3 / G5): the change would exceed **30 files** or **~700 lines**
  versus base, or **secrets** appear in the diff.
- External blockers or product/human decisions: missing credentials or env
  vars, an external service down, or a failure that can only be resolved by
  changing product behavior or weakening a check.

When a stop condition is hit, report the failing command, its exit code, the
root cause, the rounds tried, and which stop condition ended the loop. Do not
push or open a PR on a red gate.
