<p align="center"><img src="assets/logo.png" alt="Ozzy Skillforge" width="200"></p>

# Ozzy Skillforge

An agentic workflow framework for Cursor: a shared kit of **Agent Skills** and **subagents** for project work — agnostic to language, framework and infrastructure, driven by each repo's `AGENTS.md` and `Makefile`.

Skills discover how the open workspace runs tests, lint, security checks, CI and dev URLs, and whether its CLI runs on the host or inside a container. The kit does not hard-code product names, ports, a language, a framework, or a test runner, and is safe to symlink or sync into any workspace.

## What it is

Ozzy Skillforge is a versioned hub. You edit skills and agents here, then install them into `~/.cursor/` (every project in the editor) or `PROJECT/.cursor/` (one repo, including the CLI and Cloud Agents).

Each skill is a folder with a `SKILL.md`. Subagents live in `.cursor/agents/*.md` and run in an isolated context, with model and reasoning effort in their frontmatter. Shared references (gates, models, rules manifest) live in `.cursor/skills/_reference/` — they are not `/` skills.

App-specific values (URLs, test credentials, reset recipes) belong in that project's `AGENTS.md`, never in a shared skill.

## Skills

Skills with `disable-model-invocation: true` **run only when you type the `/` command**. The others may be applied automatically when the request matches their description, or you can invoke them with `/` the same way.

| Skill | What it does | How to invoke |
|-------|--------------|---------------|
| `create-issue-gh` | Opens a GitHub issue with `gh`. Asks and waits first when answers would change scope. The body is the implementation plan (Approach, diagrams, TDD-ordered slices, When/Then acceptance criteria, Assumptions, tests, risks, out of scope) — the input contract for `implement`. | `/create-issue-gh` only |
| `implement` | Takes an issue to a PR: plan gate → rules → branch → TDD → review and UI in parallel → at most one fix round → PR with green local CI. | `/implement #42` only (also accepts a bare number or issue URL; flags below) |
| `fix` | Fixes a defect seen in code, a review or a failing CI run: reproduce and diagnose → decide → red-first fix → unit tests → e2e (or a recorded reason to skip) → push only when `HEAD` is verified. Reuses `planner`, `implementer`, `reviewer`; no new agent. | Automatic or `/fix` (`no-push` flag) |
| `create-pr` | Commits shippable work, requires at most 30 files and green local CI, pushes, and opens the PR with `gh`. | `/create-pr` only |
| `code-review` | Orchestrates review → fix → re-review → last-round fix via subagents. Pass `read-only` for findings only, with no file edits. | Automatic or `/code-review` |
| `browser-verify-changes` | UI smoke of the diff in the browser MCP, against the workspace dev stack. For from-scratch journeys with a database reset, use `end2end-tests`. | Automatic or `/browser-verify-changes` |
| `end2end-tests` | End-to-end journeys from a clean state, clicking through the UI (no pasted deep links), with a PASS / FAIL / BLOCKED report. | `/end2end-tests` only |
| `audit` | Collects bounded app (web) and background-job log excerpts (local dev or production over read-only SSH), summarizes them with `log-summarizer`, and writes a short markdown note. | Automatic or `/audit` |
| `vps-read-only-logs` | Reads `docker logs` on a VPS over a read-only SSH user, summarizes with `log-summarizer`, and writes an investigation note. | Automatic or `/vps-read-only-logs` |
| `schema-via-migrations` | Ensures the database schema is never edited directly and changes only by running migrations. | Automatic |

Useful flags (resolved in `_reference/models.md`; an unknown alias stops the run):

- `/implement #42` — `implement-with=`, `review-with=`, `e2e-with=`, `no-review`, `no-pr`
- `/create-issue-gh` — `plan-with=`
- `/code-review` — `read-only`, `review-with=`, `implement-with=`, `review-again-with=`, `last-round-fix=`
- `/end2end-tests` — `model=`
- `/audit` — `local` or `production`, plus a symptom or time window
- `/vps-read-only-logs` — app, role (`web`, `jobs`, `proxy`, `redis`, …) and symptom

## Subagents

Defined in `.cursor/agents/`. Effort and Fast go **inside** `model:` (there is no separate `effort:` field). Launch the subagent **without** a Task `model` so the file pin is used; a `*-with=` flag on the skill overrides the pin.

The parent chat (the skill orchestrator) should stay on a Cursor model at **medium** effort: it coordinates and does not write production code.

| Agent | Writes code? | Default model / effort | Used by |
|-------|--------------|------------------------|---------|
| `planner` | No (`readonly`) | `claude-opus-5[effort=high]` | `create-issue-gh`, `fix` (L or low confidence) |
| `implementer` | Yes | `grok-4.6[effort=medium,fast=false]` (medium, escalates once to high on red evidence; standard speed — Fast on Grok is 2× the token price) | `implement` (phases 1 and 2b), `code-review` fixes, `fix` (M/L) |
| `reviewer` | No (`readonly`) | `gpt-5.6-sol[effort=medium]` (high for large/risky changes; a different family from the implementer) | `implement` (phase 2), `code-review`, `fix` (M/L) |
| `browser-qa` | Does not edit code | `composer-2.5[fast=false]` (Composer standard; no published effort ladder) | `browser-verify-changes`, `end2end-tests`, `implement` (phase 2) |
| `log-summarizer` | No (`readonly`) | `composer-2.5[fast=false]` | `audit`, `vps-read-only-logs` |
| `scout` (optional) | No (`readonly`) | `grok-4.6[effort=low,fast=false]` (cheap: repo search, only in large repositories) | `create-issue-gh` |

### Model routing

One capable model per role, with the effort that fits the step. Mechanical work runs at `low`, normal work at `medium`, planning and risky changes at `high`; escalation is a single step up and only on red evidence, and `max` is never used. Extra subagents are the exception: CI output, commit messages and PR bodies stay with the orchestrator, and the optional `scout` is for large repositories only. `_reference/models.md` is the only file that maps tiers to model slugs. Policy, complexity classes (S/M/L), escalation and the measuring protocol: `.cursor/skills/_reference/model-routing.md`.

Aliases, usage pools (Cursor vs third-party), and the effort ceiling (**high**; `max` / `xhigh` are not the default) live in `.cursor/skills/_reference/models.md`. Cursor docs: [Subagents](https://cursor.com/docs/subagents).

## `/implement` flow

The plan already lives in the issue body (written by `/create-issue-gh`). `implement` **does not plan**: it uses the body as-is. If required sections are missing (Approach, Slices in TDD order, Files to touch, Migrations, **Acceptance criteria**, Tests with **E2E needed?**, **Assumptions**, Risks / open questions, Out of scope), the run stops and asks you to run `/create-issue-gh`. Each acceptance criterion becomes a test in the project's test framework (AGENTS.md / project config) that fails first (red) before implementation; the Evidence block maps criterion → test.

```mermaid
flowchart TD
  A["/create-issue-gh<br/>planner"] --> B["/implement #N"]
  B --> C["Phase 0 — issue + rules"]
  C --> D["Working branch"]
  D --> E["Phase 1 — implementer<br/>TDD + Evidence"]
  E --> F["Phase 2 — in parallel, read-only"]
  F --> G["reviewer"]
  F --> H["browser-qa<br/>if the issue touches UI / E2E"]
  G --> I["Phase 2b — at most one fix round"]
  H --> I
  I --> J["Phase 3 — create-pr<br/>≤ 30 files, green local CI"]
```

Only **read-only** agents run in parallel on the same checkout. Writers go one at a time. Subagents never commit, push, or open a PR: the orchestrator does that after the gates pass.

Skills that also run on their own, outside this chain: `code-review`, `browser-verify-changes`, `end2end-tests`, `create-pr`. Logs: `audit` and `vps-read-only-logs` → `log-summarizer`.

## Install

### All projects in the editor (personal)

```bash
cd ~/projects/ozzy
make install-personal
```

Symlinks each skill folder **and `_reference/`** into `~/.cursor/skills/`, and each agent into `~/.cursor/agents/`. User-level agents load in the editor; the CLI and Cloud Agents read only the repository's `.cursor/agents/` — use `make sync` in those cases.

### One repository

```bash
make sync PROJECT=~/projects/my-project          # copy skills + agents
make sync PROJECT=~/projects/my-project LINK=1   # symlinks instead of rsync
make install-hooks PROJECT=~/projects/my-project # optional safety hook
```

`make sync` leaves existing project agents with other names untouched. Without `LINK=1`, skills are copied with `rsync -a --delete`.

Or point the project's `.cursor/skills` at the Ozzy tree (an existing skills directory is moved to a timestamped backup; Ozzy agents are symlinked one by one, others stay):

```bash
./scripts/link-project-skills.sh ~/projects/my-project
```

### Push lock and safety hook

**Push lock (G6).** Telling a model "run the tests before you push" is a request; the lock makes it a rule. `hooks/ozzy-guard.sh` (a Cursor `beforeShellExecution` hook, [docs](https://cursor.com/docs/hooks)) **denies** `git push` and `gh pr create` unless the committed, clean `HEAD` has a marker written by `hooks/ozzy-verify.sh run`. That script runs the project's unit command, then its e2e command (or records an explicit reason to skip e2e), and writes `.git/ozzy/verified-<sha>` only when everything exits 0 and the tree is unchanged. A new commit, an amend or a dirty tree invalidates the marker. The `fix`, `implement` and `create-pr` skills run the script; the hook is what guarantees nothing else gets through.

```bash
make install-hooks PROJECT=~/projects/my-project   # Cursor hook + git pre-push hook
mkdir -p ~/projects/my-project/.ozzy && cp hooks/verify.env.example ~/projects/my-project/.ozzy/verify.env   # optional: pin the commands
make test-hooks                                    # run the lock's tests in a temp repo
```

- **Second layer:** `hooks/pre-push` is a plain git hook that applies the same check to every pushed tip, so a push from a terminal or a script is gated too. A human can bypass it once with `OZZY_SKIP_GATE=1 git push`; the guard denies that variable (and `core.hooksPath`, and shell writes to `.git/ozzy` / `.git/hooks`) when an agent tries it.
- **Pinned commands:** `.ozzy/verify.env` (`OZZY_UNIT_CMD`, `OZZY_E2E_CMD`, `OZZY_E2E_REQUIRED=1`) overrides whatever an agent passes, so a run cannot be "verified" with `true`.
- **Limits:** it stops mistakes, not a determined agent (a script can still forge a file); the hook sees only shell commands and MCP calls made through Cursor; `beforeShellExecution` fails open on a crash or timeout unless `failClosed: true`, which the example sets. The GitHub MCP write tools (`push_files`, `create_or_update_file`, `create_pull_request`, …) cannot be checked against local `HEAD`, so the guard asks the human.

**Safety rules.** The same guard **denies** shell writes to the generated schema file (e.g. `db/schema.rb`, `db/structure.sql`) and non-read-only commands on the logs host; it **asks** before a force-push, `reset --hard`, `clean -f`, `--no-verify`, and database wipes with a production env marker (`RAILS_ENV=production`, `NODE_ENV=production`, `APP_ENV=production`, `ENVIRONMENT=production`) or `DISABLE_DATABASE_ENVIRONMENT_CHECK`. If the project already has `.cursor/hooks.json`, the Makefile tells you to merge `hooks/hooks.json.example` by hand.

### Production logs (SSH)

The `vps-read-only-logs` skill (and production fetch in `audit`) uses a read-only SSH user. Host and key come from the environment — **there are no built-in defaults**.

Copy `.env.example` to `.env` in the Ozzy repo root or in the project you have open (the skill sources the first file it finds). Never commit `.env`.

```bash
cp .env.example .env   # then edit LOGS_SSH_TARGET and LOGS_SSH_KEY
```

```bash
# .env
LOGS_SSH_TARGET=user@your-vps-host
LOGS_SSH_KEY=~/.ssh/your-key
```

If `LOGS_SSH_TARGET` or `LOGS_SSH_KEY` is unset after sourcing, the skill **stops and asks**. You can also export the same variables in the shell.

On the remote host, only `docker ps` and `docker logs` are allowed (no `sudo`, `docker exec`, `run`, `stop`, `rm`, `inspect`, or `compose`). If the key is locked, run `ssh-add "$LOGS_SSH_KEY"` on your machine. Never paste, print, or ask for the private key.

## Make targets

| Target | What it does |
|--------|----------------|
| `make help` | Lists the targets below |
| `make check` | Validates frontmatter (`name` = folder/file, `description`) and relative links |
| `make install-personal` | Runs `check` and symlinks into `~/.cursor/skills` and `~/.cursor/agents` |
| `make sync PROJECT=path` | Runs `check` and installs skills + agents into `PROJECT/.cursor/` (copy) |
| `make sync PROJECT=path LINK=1` | Same, with symlinks |
| `make install-hooks PROJECT=path` | Copies `ozzy-guard.sh` and `ozzy-verify.sh`, creates `hooks.json` if missing, installs the git `pre-push` hook if none exists |
| `make test-hooks` | Runs `scripts/test-hooks.sh`: guard decisions, verify script and the real pre-push hook in a temp repo |

`install-personal` and `sync` run `make check` first. Edit skills only in Ozzy and reinstall if needed.

## Requirements

- [Cursor](https://cursor.com), with Agent Skills (`.cursor/skills/`) and subagents (`.cursor/agents/`)
- `make`, `bash`, and `git`
- `rsync`, for `make sync` without `LINK=1`
- [GitHub CLI](https://cli.github.com/) (`gh`) authenticated, for `create-issue-gh`, `implement`, and `create-pr`
- In the target app: `AGENTS.md` and `Makefile` (skills build the *Workspace profile* from these, plus `.cursor/rules/` and compose). Tests, lint, CI, and the dev URL come from there
- For the hook: `python3` helps parse the JSON input (without it, the script matches against the raw JSON); `make test-hooks` needs it
- For production logs: a read-only SSH key and `LOGS_SSH_TARGET` / `LOGS_SSH_KEY` in `.env` or the environment

## Quality gates

One definition of "done" for every skill that writes code or opens a PR. Commands come from the *Workspace profile* (`.cursor/skills/_reference/quality-gates.md` and `workspace.md`).

| Gate | Rule |
|------|------|
| **G1 — Tests** | The profile's full suite exits **0**. No new `skip`, no weakened assertions. If the project sets a coverage threshold (AGENTS.md / config), the run must meet it. Each acceptance criterion has a test in the project's framework, written red first. |
| **G2 — Lint** | Autocorrect only in write phases (e.g. `make fix_lint`). Review and audit use a check-only command (e.g. `make lint`, or the project's linter without its fix flag). |
| **G3 — Size** | The PR changes **at most 30 files** versus its base (tests count). Over that: do not run CI, do not push; suggest a split (Cursor's `/split-to-prs` can help). |
| **G4 — Local CI** | The profile's CI command (`bin/ci`, `bin/ci-check`, `make ci`…) exits 0 on the current `HEAD` before any push or `gh pr create`. |
| **G5 — Git** | No commits on the default branch. No `--force` / `--force-with-lease`, `reset --hard`, `--no-verify`, or amending an already-pushed commit unless you asked for that exact action. No secrets in the commit. No hand edits of the generated schema file (e.g. `db/schema.rb`, `db/structure.sql`). |
| **G6 — Verified HEAD** | Before `git push` / `gh pr create`, the committed, clean `HEAD` carries a marker from `ozzy-verify.sh run`: unit exit 0 and e2e exit 0 (or a recorded reason to skip). Enforced by the Cursor hook and the git `pre-push` hook (see *Push lock*). |

Every subagent that writes or verifies returns an **Evidence** block (branch, files, test command → exit code, coverage, lint, criterion → test). The orchestrator checks it and still runs one cheap check before the next phase.

## Layout

```text
ozzy/
  assets/logo.png
  .env.example
  .cursor/
    skills/
      _reference/                 # shared, not slash skills
        workspace.md
        quality-gates.md
        rules-manifest.md
        models.md
        subagents.md
        model-routing.md
      implement/SKILL.md, pr.md
      fix/
      create-issue-gh/
      create-pr/
      code-review/          # + anti-patterns.md
      browser-verify-changes/
      end2end-tests/
      audit/                      # + template.md
      vps-read-only-logs/   # + template.md
      schema-via-migrations/
    agents/
      planner.md
      implementer.md
      reviewer.md
      browser-qa.md
      log-summarizer.md
      scout.md
  hooks/ozzy-guard.sh             # Cursor hook: safety rules + push lock
  hooks/ozzy-verify.sh            # runs unit + e2e, writes the verified-HEAD marker
  hooks/pre-push                  # git hook: same lock outside Cursor
  hooks/hooks.json.example
  hooks/verify.env.example
  scripts/                        # sync, link, check, install-hooks, test-hooks
  Makefile
  README.md
```

## Maintenance and caveats

- **Source of truth.** Edit only in Ozzy. Model renamed? Update `_reference/models.md` only.
- **Slash invocation.** With `disable-model-invocation`, typing `implement #42` without the slash does not trigger the skill — use `/implement #42`.
- **Model identifiers.** The documented form uses brackets (`grok-4.6[effort=medium,fast=false]`). If an id is not recognized, Cursor may fall back to the parent model **with no error**. Confirm in the picker and in [Models & Pricing](https://cursor.com/docs/models-and-pricing).
- **Plan and Fast.** On the Plus plan, Cursor models are fixed (Fast off, medium effort). On legacy Pro / Pro+ / Ultra, Fast is the default speed for Grok. On legacy request-based plans without Max Mode, Cursor docs say subagents may run Composer regardless of the configured `model`.
- **Isolated checkouts.** Two writing subagents on the same checkout overwrite each other; run them one at a time, or ask for isolation (worktree) explicitly.
