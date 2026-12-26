---
name: create-pr
description: >-
  Commits uncommitted work, runs make run_ci (or the repo's CI target from the
  workspace profile), then pushes and opens a GitHub PR with gh. Triggers:
  open PR, create PR, push and ship the branch.
  WHEN NOT: exploratory questions or brainstorming — do not push or open a PR
  unless the user asked for that outcome.
---

# Create PR (CI-gated)

**Start:** Read [workspace.md](../_reference/workspace.md) and print the
**Workspace profile**, especially the **CI** command. When the `Makefile`
defines **`run_ci`**, that command is **`make run_ci`** — use it for Step 3;
do not substitute bare `bin/ci`, `bin/ci --sequential`, or `make tests` alone.
Gates G1–G8 (and opt-in G9–G10) are in [quality-gates.md](../_reference/quality-gates.md).

Gate every PR on a green local CI run. Do not push or open a PR if CI fails.
If CI is red, fix it with the [auto-fix loop](../_reference/quality-gates.md#auto-fix-loop-red-gates)
until it is green or a stop condition is hit.
If the working tree has uncommitted shippable changes, run the full test suite
and commit them only once it exits `0` (Step 2).

Copy and track:

```
PR Progress:
- [ ] 1. Gather git/PR context
- [ ] 2. Full test suite exits `0`, then commit uncommitted work (if any)
- [ ] 2b. Review size ≤ 30 files and ≤ 700 lines (G3)
- [ ] 2c. Security/SCA/secrets (G7) + new-deps check
- [ ] 3. Run local CI (`make run_ci` when the Makefile defines `run_ci`); if red, [auto-fix loop](../_reference/quality-gates.md#auto-fix-loop-red-gates) until green or a stop condition
- [ ] 4. Only when CI is green, push the changes
- [ ] 5. Create the PR
- [ ] 6. Return the PR URL
```

## Step 1 — Gather context (parallel)

Run together:

```bash
git status
git diff --stat
git diff --staged --stat
git branch -vv
git rev-parse --abbrev-ref HEAD
git rev-parse --abbrev-ref @{upstream} 2>/dev/null || true
git log --oneline -10
git log --oneline main..HEAD 2>/dev/null || git log --oneline master..HEAD 2>/dev/null || true
git diff --stat main...HEAD 2>/dev/null || git diff --stat master...HEAD 2>/dev/null || true
gh repo view --json nameWithOwner,url,defaultBranchRef
gh pr list --limit 5
```

Detect the base branch from `defaultBranchRef`. Stats only here; read a full diff
only for the files you must describe in the commit or PR text.

**Use the branch that already exists. Do not create another one.**

- When `HEAD` is not the default branch, that branch is the PR head. Stay on it. Do not run `git checkout -b`. Do not rename it. Do not switch to an older branch unless the user names that branch.
- When `HEAD` is the default branch (`main`, `master`, or `defaultBranchRef`) and a local or remote branch already contains this work, check that branch out and open the PR from it.
- Create a branch only when `HEAD` is the default branch and no existing branch already has these commits.

If a PR already exists for this branch, do not create a duplicate — report the existing URL after CI (and after committing any leftover work if needed).

## Step 2 — Commit uncommitted work (if any)

If `git status` shows modified, staged, or untracked files that belong to the
feature (not secrets), **commit them before CI**, and only after the **full
test suite** exits `0`. Asking to create a PR
implies the current working tree should be shipped.

**Do commit when** there is unstaged/staged/untracked shippable work (even if
the user did not say "commit" separately).

**Do not commit** when the tree is clean, when the only changes are secrets
(`.env`, credentials) — stop and warn — or when the user explicitly asked to
leave changes uncommitted.

**Commit protocol:**

0. **Pre-commit gate (G1/G5):** run the full test suite from the Workspace
   profile (e.g. `make tests`) on the tree you are about to commit and confirm
   exit `0`. Red → [auto-fix loop](../_reference/quality-gates.md#auto-fix-loop-red-gates),
   then re-run the full suite. Never commit while tests are red or were skipped
   to get green.
1. Parallel: `git status`, `git diff` (staged + unstaged), `git log --oneline -10`
2. Draft a concise 1–2 sentence message focused on why (match repo style), yourself
   — no subagent for commit text
3. `git add` relevant paths only (never secrets)
4. Commit via HEREDOC:

```bash
git commit -m "$(cat <<'EOF'
Commit message here.

EOF
)"
```

5. Verify with `git status`. If a hook fails, fix and create a **new** commit
   (do not amend unless amend rules all apply).

After committing (or if already clean), if there are still **no commits ahead
of base**, stop — do not open an empty PR.

## Step 2b — Review size (G3)

```bash
git diff --name-only <base>...HEAD | wc -l
git diff <base>...HEAD --numstat
```

Over **30 files** or **~700 changed lines** (exclude lockfiles/generated when
obvious) → stop before CI. Propose a split (`/split-to-prs`).

## Step 2c — Security & dependencies (G7)

Run profile **Security/SCA** and **secrets** commands (workspace.md). If unset,
run free stack tools on PATH when available (`brakeman`, `bundler-audit`,
`pip-audit`, `npm audit`, `gitleaks`, etc.) — do not install new packages from
this skill.

Diff dependency manifests (`Gemfile`, `package.json`, `pyproject.toml`, …). Any
**new** dependency must appear in the linked issue/Spec or be justified in the PR
body; else stop or mark **High Risk**.

Optional: if profile defines **eval** / **mutation** and the diff triggers them
(quality-gates G9–G10), run before CI; record pass or `skipped — not configured`.

## Step 3 — Run local CI

Skip when this `HEAD` already has a green CI run **this session** (same tree). Re-run after new commits or failures. The green full suite run before the Step 2 commit does not replace this step: local CI also covers lint and the other CI jobs.

**Required command when `make run_ci` exists** (check the `Makefile` or `make help`):

```bash
make run_ci
```

That target is the project’s entry point for the same checks as GitHub Actions (typically via `bin/ci`, jobs in parallel by default). Optional: pass job flags documented in the Makefile, e.g. `make run_ci CI_ARGS="test e2e"`.

Do **not** use `bin/ci --sequential` unless parallel `make run_ci` is broken and you are fixing `bin/ci` first. Do **not** treat `make tests` or a single Playwright file as a substitute for this step.

If the Makefile has **no** `run_ci` target, use the **CI** line from the workspace profile (`bin/ci`, `bin/ci-check`, `make ci`, etc.).

0. Save the full CI output to a temp file and report only the exit code plus the
   tail (about 60 lines) or the failing sections. Never paste or read the whole
   log; no subagent is needed to run or read CI. Prefer logging to a file the user
   can follow, e.g. `make run_ci 2>&1 | tee /tmp/<repo>-run_ci.log`, and mention
   `tail -f tmp/ci-rspec.log` when the project documents it for RSpec progress.
1. Run from **repo root on the host** unless `AGENTS.md` says otherwise.
2. Start the dev stack first if the script or docs require it (`make up`, etc.).
3. Long runs: allow enough time for the dev stack + full tests; use permissions if the sandbox blocks the stack.
4. Before CI, clear stale test DB locks when the project documents them (e.g. orphan `rspec`, `pg_terminate_backend` on `app_test`).
5. **If anything failed:** do not stop to summarize. Diagnose the root cause,
   fix it, commit the fix (Step 2 commit protocol: full test suite exits `0`
   first; never secrets), and re-run CI,
   following the [auto-fix loop](../_reference/quality-gates.md#auto-fix-loop-red-gates):
   repeat until CI exits 0, then go to Step 4. Stop and report only on a loop stop
   condition: the same error 3 consecutive times with no progress, 5 fix rounds
   in total, over 30 files or secrets in the diff, or an external blocker / product
   decision. Never skip, delete or weaken a test, loosen an assertion or
   threshold, or silence a linter, typecheck or security scan to get green.

## Step 4 — If nothing broken, push the changes

Only after CI exits 0. Do not run the unit or e2e suites again before pushing; the green local CI from Step 3 is the gate.

```bash
git push -u origin HEAD
```

Use full permissions when the sandbox blocks the push. Never `--force` unless the user explicitly requests it. Never force-push to `main`/`master`.

## Step 5 — Create the PR

Use `gh`. Never update git config. Never use `git`/`gh` `-i` flags.

**Title:** concise, matches recent PRs / commit style. Prefer under ~72 chars.

**Body:** lead with risk tier (G8). **High Risk** must include a visible human-review banner.

```markdown
> **PR Risk Tier:** Low | High — <one-line reason>
> _(High Risk: mandatory human review before merge.)_

## Summary
<1-3 bullets of what changed and why>
## New dependencies
<none | name each + justification if not in the issue>

## UI reuse
<only when the PR adds UI: reused/extended <path>, or new <path> — why no existing component fits>

## Test plan
- [ ] <concrete verification steps>
- [ ] Security/SCA/secrets (G7) green
- [ ] Diff coverage / AC verification

Fixes #<N>
```

**Issue link:** if the user gave `#N`, the branch/commits mention an issue, or they want a closer, put `Fixes #<N>` (or `Refs #<N>` if they asked not to auto-close). Do not invent issue numbers. If none is known, omit the keyword rather than guessing.

```bash
gh pr create --base <default-branch> --title "<title>" --body "$(cat <<'EOF'
## Summary
- …

## Test plan
- [ ] …

Fixes #<N>
EOF
)"
```

Optional only if the user asks: `--draft`, `--reviewer`, `--label`, `--assignee`.

If you linked an issue, comment the PR URL on it:

```bash
gh issue comment <N> --body "$(cat <<'EOF'
PR: <pr-url>
EOF
)"
```

## Step 6 — Return result

Reply with:

- PR URL
- Base ← head branch
- CI outcome (`make run_ci` or profile CI command, exit code)
- Linked issue (if any) and keyword (`Fixes` vs `Refs`)
- Whether a new commit was created in Step 2 (yes/no + short hash/message)

## Rules

- **Commit first, green first:** uncommitted shippable work is committed in Step 2 before CI, only after the full test suite exits `0`
- **Existing branch:** never create a new branch when the current one, or another branch that already has this work, can be the PR head
- **CI is the gate:** no green local CI → no push, no PR. Do not re-run a CI that already passed for this `HEAD`. Red CI → auto-fix loop until green or a stop condition
- Use `gh` for PRs/issues; git for branch/commit inspection
- Do not skip hooks or amend unless the user's commit rules allow it
- Do not open a PR that includes secrets
- Idempotent: re-running on a branch that already has a PR reports that PR (after
  pushing new green commits) instead of opening a second one
