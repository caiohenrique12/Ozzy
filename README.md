<p align="center"><img src="assets/logo.png" alt="Ozzy Skillforge" width="200"></p>

# Ozzy Skillforge

An agentic workflow framework for Cursor: a shared kit of **Agent Skills** and **subagents** for project work — agnostic to language, framework and infrastructure, driven by each repo's `AGENTS.md` and `Makefile`.

Skills discover how the open workspace runs tests, lint, security checks, CI and dev URLs, and whether its CLI runs on the host or inside a container. The kit does not hard-code product names, ports, a language, a framework, or a test runner, and is safe to symlink or sync into any workspace.

## What it is

Ozzy Skillforge is a versioned hub. You edit skills and agents here, then install them into `~/.cursor/` (every project in the editor) or `PROJECT/.cursor/` (one repo, including the CLI and Cloud Agents).

Each skill is a folder with a `SKILL.md`. Subagents live in `.cursor/agents/*.md` and run in an isolated context, with model and reasoning effort in their frontmatter. Shared references (gates, models, rules manifest) live in `.cursor/skills/_reference/` — they are not `/` skills.

App-specific values (URLs, test credentials, reset recipes) belong in that project's `AGENTS.md`, never in a shared skill.

## Skills

With `.cursor/rules/ozzy-router.mdc` (`alwaysApply: true`, installed by `make sync` / `make upgrade`), the agent routes by **intent** from natural-language requests — slash commands are optional. Skills with `disable-model-invocation: true` cannot be auto-invoked through the Skill tool (`learn`, `workspace-bootstrap`); you can type their `/` command. After rework, `/implement` reads and follows `learn/SKILL.md` directly without invoking the Skill tool.

| Skill | What it does | How to invoke |
|-------|--------------|---------------|
| `create-issue-gh` | Opens a GitHub issue with `gh`. The body **is the Spec** (lightweight Spec-First SDD): Approach, diagrams, AC-ordered implementation slices (selective test-first), `AC-1`… When/Then criteria, Assumptions, tests, risks, out of scope — input contract for `implement`. | Automatic (e.g. *create issue*, *file a ticket*) or `/create-issue-gh` |
| `implement` | Issue → PR: Spec gate → rules → branch → AC-guided implement (selective test-first) → review + UI in parallel → fix cycles + CI repair → PR → conditional `/learn`. | Automatic (e.g. *implement #42*, *ship issue*) or `/implement #42` (flags below) |
| `learn` | Records one non-obvious, **repo-local** lesson after real rework (CI/E2E or review fix). Prefers tests/hooks over prose. Skipped when everything passed first try. | `/learn` (or read directly by `implement` when rework occurred) |
| `fix` | Fixes a defect seen in code, a review or a failing CI run: reproduce and diagnose → decide → red-first fix → unit tests → e2e (or a recorded reason to skip) → push only when `HEAD` is verified. Reuses `planner`, `implementer`, `reviewer`; no new agent. | Automatic or `/fix` (`no-push` flag) |
| `create-pr` | Commits shippable work only after the full test suite exits 0; G3 size, G7 security/SCA/secrets, G8 risk tier in body; green local CI; pushes and opens PR with `gh`. | Automatic (e.g. *open PR*, *create PR*) or `/create-pr` |
| `workspace-bootstrap` | Documents optional `AGENTS.md` keys for security, diff coverage, eval, and mutation gates. | `/workspace-bootstrap` when onboarding a repo |
| `code-review` | Orchestrates review → fix → re-review → last-round fix via subagents. Pass `read-only` for findings only, with no file edits. | Automatic or `/code-review` |
| `browser-verify-changes` | UI smoke of the diff in the browser MCP, against the workspace dev stack. For from-scratch journeys with a database reset, use `end2end-tests`. | Automatic or `/browser-verify-changes` |
| `end2end-tests` | End-to-end journeys from a clean state, clicking through the UI (no pasted deep links), with a PASS / FAIL / BLOCKED report. | Automatic (full E2E from scratch) or `/end2end-tests` |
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

The **Spec** lives in the issue body (written by `/create-issue-gh`). `implement` **does not plan**: it uses the body as-is (no external SDD toolkit). Required sections: Approach, **Implementation slices**, Files to touch, Migrations, **Acceptance criteria** (`AC-*`), Tests with **E2E needed?**, **Assumptions**, Risks, Out of scope — otherwise run `/create-issue-gh`. Work is **AC-guided** with **selective test-first** (bugs and critical business logic only); other work is behavior-first with integration/request specs and E2E. Evidence maps **AC → verification** and confirms nothing from Out of scope leaked in.

```mermaid
flowchart TD
  A["/create-issue-gh<br/>planner"] --> B["/implement #N"]
  B --> C["Phase 0 — issue + rules"]
  C --> D["Working branch + active-run"]
  D --> E["Phase 1 — implementer<br/>Spec-driven + CI repair ≤3"]
  E --> F["Phase 2 — in parallel, read-only"]
  F --> G["reviewer"]
  F --> H["browser-qa<br/>if the issue touches UI / E2E"]
  G --> I["Phase 2b — ≤2 fix cycles<br/>+ focused post-fix verify"]
  H --> I
  I --> J["Phase 3 — create-pr<br/>≤ 30 files, green local CI"]
  J --> K["/learn if rework occurred"]
```

Only **read-only** agents run in parallel on the same checkout. Writers go one at a time. Subagents never commit, push, or open a PR: the orchestrator does that after the gates pass. The Cursor `stop` hook (`ozzy-stop.sh`) opts in via `active-run.json` so an `/implement` run cannot exit while local CI or post-fix verification is still pending (max 3 continuations).

Skills that also run on their own, outside this chain: `code-review`, `browser-verify-changes`, `end2end-tests`, `create-pr`, `learn`. Logs: `audit` and `vps-read-only-logs` → `log-summarizer`.

## Install

### All projects in the editor (personal)

```bash
cd ~/projects/ozzy
make install-personal
```

Symlinks each skill folder **and `_reference/`** into `~/.cursor/skills/`, and each agent into `~/.cursor/agents/`. Also installs/merges Ozzy hook scripts into `~/.cursor/hooks/` and upserts Ozzy entries in `~/.cursor/hooks.json`. User-level agents load in the editor; the CLI and Cloud Agents read only the repository's `.cursor/agents/` — use `make sync` / `make upgrade` in those cases.

### One repository

```bash
make sync PROJECT=~/projects/my-project          # copy skills + agents
make sync PROJECT=~/projects/my-project LINK=1   # symlinks instead of rsync
make install-hooks PROJECT=~/projects/my-project # safety + stop hooks (merged)
```

`make sync` leaves existing project agents with other names untouched. Without `LINK=1`, skills are copied with `rsync -a --delete`.

Or point the project's `.cursor/skills` at the Ozzy tree (an existing skills directory is moved to a timestamped backup; Ozzy agents are symlinked one by one, others stay):

```bash
./scripts/link-project-skills.sh ~/projects/my-project
```

### Upgrade an existing project (idempotent)

When Ozzy gains new skills or hooks, apply the new version in one command:

```bash
make upgrade PROJECT=~/projects/my-project          # rsync skills/agents + merge hooks
make upgrade PROJECT=~/projects/my-project LINK=1   # symlink skills/agents + merge hooks
```

`upgrade` runs `sync` then `install-hooks`. Hook install **safely merges** Ozzy entries (`ozzy-guard`, `ozzy-stop`, …) into an existing `PROJECT/.cursor/hooks.json` without removing project-specific hooks. Re-run anytime; it is idempotent. After upgrading a consumer repo, skim `.cursor/rules/development-principles.mdc` if present and align blanket-TDD wording with Ozzy’s spec-first / selective test-first skills.

For the personal (global) install, re-run `make install-personal` after pulling Ozzy — it refreshes skill/agent symlinks and merges hooks into `~/.cursor/hooks.json`.

### Safety and stop hooks

`hooks/ozzy-guard.sh` is a Cursor hook ([docs](https://cursor.com/docs/hooks)) that guards the rules the skills already state in prose. `hooks/ozzy-stop.sh` is a `stop` hook that, when an opt-in `<git-common-dir>/ozzy/active-run.json` exists (written only via `ozzy-run-state.sh`), returns a `followup_message` until required gates are marked complete — capped at **3** continuations (`loop_limit` + state counter). Without `active-run.json`, the stop hook is a no-op. Personal hooks resolve the repo via `CURSOR_PROJECT_DIR` or `workspace_roots` from the stop payload (cwd is often `~/.cursor/`). Stale runs expire after **`OZZY_STOP_TTL_SECONDS`** (default **14400**, 4 hours).

```bash
make install-hooks PROJECT=~/projects/my-project   # Cursor hooks + git pre-push hook
make upgrade PROJECT=~/projects/my-project         # preferred: skills + hooks together
make test-hooks                                    # run the hook tests in a temp repo
```

**Push lock removed (G6 retired).** The guard used to deny `git push` and `gh pr create` unless `HEAD` had a marker written by `hooks/ozzy-verify.sh run`, which reran the unit and e2e suites after the local CI had already passed. Pushes are no longer gated on that marker: `create-pr` requires a green local CI run before it pushes. `hooks/pre-push` is kept as a no-op so projects that installed the old lock can replace it by rerunning `make install-hooks`. `hooks/ozzy-verify.sh` is kept only for the `fix` skill's own unit + e2e gate.

**Safety rules.** The same guard **denies** shell writes to the generated schema file (e.g. `db/schema.rb`, `db/structure.sql`), raw writes under `.git/ozzy` or `.git/hooks` (use `ozzy-verify.sh` / `ozzy-run-state.sh` instead), and non-read-only commands on the logs host; it **asks** before a force-push, `reset --hard`, `clean -f`, `--no-verify`, and database wipes with a production env marker (`RAILS_ENV=production`, `NODE_ENV=production`, `APP_ENV=production`, `ENVIRONMENT=production`) or `DISABLE_DATABASE_ENVIRONMENT_CHECK`.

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
| `make install-personal` | Runs `check`, symlinks into `~/.cursor/skills` and `~/.cursor/agents`, installs/merges personal hooks |
| `make sync PROJECT=path` | Runs `check` and installs skills + agents into `PROJECT/.cursor/` (copy) |
| `make sync PROJECT=path LINK=1` | Same, with symlinks |
| `make upgrade PROJECT=path` | Idempotent: `sync` + `install-hooks` (skills, agents, guard/stop/run-state; merges `hooks.json`) |
| `make upgrade PROJECT=path LINK=1` | Same, with symlinked skills/agents |
| `make install-hooks PROJECT=path` | Copies `ozzy-guard.sh`, `ozzy-verify.sh`, `ozzy-stop.sh`, `ozzy-run-state.sh`; creates or **merges** `hooks.json`; installs the git `pre-push` hook if none exists |
| `make test-hooks` | Runs `scripts/test-hooks.sh`: guard, verify, stop/run-state, hooks merge, and pre-push in a temp repo |

`install-personal`, `sync`, and `upgrade` run `make check` first. Edit skills only in Ozzy and re-run `upgrade` / `install-personal` on consumers.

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
| **G1 — Tests** | Full suite exits 0 **before every `git commit`** (not only before push/PR); suite green; **diff coverage** on changed lines; no tautological tests or error swallowing; each `AC-*` verified; selective test-first for bugs/critical logic. |
| **G2 — Lint** | Lint + complexity/duplication checks (check-only in review). |
| **G3 — Size** | **≤ 30 files** and **≤ ~700 changed lines** (lockfiles/generated excluded when obvious). Over either → split before CI. |
| **G7 — Security** | Free local SCA/secrets scanners from profile or PATH (`brakeman`, `bundler-audit`, `pip-audit`, `npm audit`, `gitleaks`, …). New deps must be in Spec or justified in PR. |
| **G8 — Risk tier** | **Low** vs **High** in PR body; High = mandatory human review (migrations, auth, money, webhooks, new deps, …). |
| **G9–G10** | Opt-in **eval** (LLM) and **diff-scoped mutation** (`mutineer` / `mutmut`) when configured in `AGENTS.md`. |
| **G4 — Local CI** | The profile's CI command (`bin/ci`, `bin/ci-check`, `make ci`, `make run_ci`…) exits 0 on the current `HEAD` before any push or `gh pr create`. On failure during `/implement`, repair autonomously (specific failing check → fix → full CI) up to **3** attempts. |
| **G5 — Git** | Full test suite exits 0 before every commit. No commits on the default branch. No `--force` / `--force-with-lease`, `reset --hard`, `--no-verify`, or amending an already-pushed commit unless you asked for that exact action. No secrets in the commit. No hand edits of the generated schema file (e.g. `db/schema.rb`, `db/structure.sql`). |
| **G6 — retired** | Formerly *Verified HEAD*: a marker from `ozzy-verify.sh run` before `git push` / `gh pr create`. Removed; the gate before a push is G4 (green local CI). |

Evidence blocks include security/SCA, new dependencies, PR risk tier, and opt-in eval/mutation status — see `quality-gates.md`.

## Layout

```text
ozzy/
  assets/logo.png
  .env.example
  .cursor/
    rules/
      ozzy-router.mdc             # alwaysApply intent router (synced into consumer repos)
    skills/
      _reference/                 # shared, not slash skills
        workspace.md
        quality-gates.md
        rules-manifest.md
        ui-component-reuse.md
        models.md
        subagents.md
        model-routing.md
      implement/SKILL.md, pr.md
      learn/SKILL.md
      workspace-bootstrap/SKILL.md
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
  hooks/ozzy-guard.sh             # Cursor hook: safety rules
  hooks/ozzy-verify.sh            # runs unit + e2e, writes the verified-HEAD marker
  hooks/ozzy-stop.sh              # Cursor stop hook: incomplete active-run → followup
  hooks/ozzy-run-state.sh         # safe writer for active-run.json under .git/ozzy/
  hooks/pre-push                  # git hook: no-op kept to replace the old push lock
  hooks/hooks.json.example
  hooks/verify.env.example
  scripts/                        # sync, link, check, install-hooks, merge-hooks-json, test-hooks
  Makefile
  README.md
```

## Maintenance and caveats

- **Source of truth.** Edit only in Ozzy. Model renamed? Update `_reference/models.md` only. Propagate with `make upgrade PROJECT=…` or `make install-personal`.
- **Intent routing.** After `make upgrade`, `ozzy-router.mdc` routes common phrases to skills; `/implement` and friends still work. `learn` and `workspace-bootstrap` keep `disable-model-invocation: true`; `/implement` follows `learn/SKILL.md` directly after rework.
- **Model identifiers.** The documented form uses brackets (`grok-4.6[effort=medium,fast=false]`). If an id is not recognized, Cursor may fall back to the parent model **with no error**. Confirm in the picker and in [Models & Pricing](https://cursor.com/docs/models-and-pricing).
- **Plan and Fast.** On the Plus plan, Cursor models are fixed (Fast off, medium effort). On legacy Pro / Pro+ / Ultra, Fast is the default speed for Grok. On legacy request-based plans without Max Mode, Cursor docs say subagents may run Composer regardless of the configured `model`.
- **Isolated checkouts.** Two writing subagents on the same checkout overwrite each other; run them one at a time, or ask for isolation (worktree) explicitly.
