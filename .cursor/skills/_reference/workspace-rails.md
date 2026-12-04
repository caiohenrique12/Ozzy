# Workspace discovery (Rails)

Read this **once at the start** of any ozzy Rails skill in the **open workspace**. Never hard-code repo names, ports, or test frameworks.

If a value cannot be discovered, write `unknown` in the profile and ask the user
only when the current skill actually needs it.

## 1. Project docs (always)

| Source | Use for |
|--------|---------|
| `AGENTS.md` | Docker vs host CLI, test commands, stack URLs, project conventions |
| `Makefile` | `make up`, `make test`/`make tests`, `make help`, lint targets |
| `README.md` | Quickstart URL, compose project name |
| `.cursor/rules/` | Authoritative patterns for this repo (read what the task needs) |

## 2. Test stack

Detect **one** primary framework (do not assume):

| Signal | Runner | Typical full-suite command |
|--------|--------|----------------------------|
| `spec/` + `rspec` in Gemfile | RSpec | `AGENTS.md` / `Makefile` / `bin/ci` |
| `test/` + `minitest` | Minitest | `make tests`, `bin/rails test`, or `bin/ci-check` |

Coverage: look for SimpleCov in `spec/rails_helper.rb` or `test/test_helper.rb` and respect `minimum_coverage` if set.

Scraper/HTTP tests: stub network — never hit production storefronts in CI or TDD loops.

## 3. Local CI before PR

Pick the script the **repo actually ships** (first match):

1. `bin/ci` (executable)
2. `bin/ci-check`
3. `Makefile` target named `ci`, `test_ci`, or `run_ci` (`make help`)

Run it from the **repo root on the host** unless `AGENTS.md` says otherwise. Note which jobs exist (test, e2e, brakeman, rubocop, importmap).

## 4. Dev app URL

Derive from `docker-compose*.yml`, `Makefile`, or `AGENTS.md`:

- Single-host apps: often `http://localhost:3000` or a custom port (e.g. `3030`).
- Subdomain apps: read `config/routes.rb` constraints (`*.localhost`, etc.) and document hosts you will use.
- Mail preview: MailCatcher, letter_opener web, or `rails/mailers` per project.

Start stack with documented command (`make up`, `bin/dev`, etc.) before browser MCP.

## 5. E2E / browser automation

| Signal | Approach |
|--------|----------|
| `spec/e2e/`, Playwright in `package.json` | Playwright via project's npm/make targets |
| `test/system/` | Capybara/system tests (`bin/rails test:system`, optional CI step) |
| Neither | Manual smoke via **browser-verify-changes** skill on dev URL |

## 6. Database / schema

Never hand-edit `db/schema.rb` when the project forbids it (see `.cursor/rules/no-direct-schema-edits.mdc` or `AGENTS.md`). Use migrations; run via Docker/Makefile per `AGENTS.md`.

## 7. Git

- Base branch: `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`
  (fallback `main`, then `master`). Never assume `main`.

## 8. Output block

Before implementation, review, or browser QA, print (and pass it verbatim to
every subagent — they do not see this chat):

```text
## Workspace profile
- Base branch: <name>
- CI: <command>
- Tests: <framework> / <full-suite command> / <single-file command>
- Coverage gate: <SimpleCov minimum_coverage or none>
- Lint: <fix command> / <check-only command>
- Dev URL(s): …
- Docker entry: <make target or compose>
- E2E: Playwright | system | browser-only | none
- Rules index: .cursor/rules/rails-overview.mdc (if present)
```