# Workspace discovery

Read this **once at the start** of any ozzy skill in the **open workspace**. Never hard-code repo names, ports, languages, frameworks, or test runners.

The project's own `AGENTS.md`, `Makefile` and `.cursor/rules/` define the stack,
the test, lint and security commands, and how the CLI runs (inside a container
or on the host). Ozzy never assumes any of them.

If a value cannot be discovered, write `unknown` in the profile and ask the user
only when the current skill actually needs it.

## 1. Project docs (always)

| Source | Use for |
|--------|---------|
| `AGENTS.md` | Container vs host CLI, test/lint/security commands, stack URLs, project conventions |
| `Makefile` / task runner | start, test, lint and CI targets; `make help` or the equivalent listing |
| `README.md` | Quickstart URL, dev stack |
| `.cursor/rules/` | Authoritative patterns for this repo (read what the task needs) |

## 2. Test stack

Use the test framework and commands the project documents (do not assume).
Signals: `AGENTS.md`, the `Makefile` / task runner, the package or dependency
manifest, and the test directories (e.g. `test/`, `tests/`, `spec/`, `__tests__/`).

| Item | Where to look |
|------|---------------|
| Framework (e.g. Jest, pytest, RSpec, go test) | `AGENTS.md`, package/dependency manifest |
| Full-suite command | `AGENTS.md`, `Makefile`, `bin/ci` or equivalent |
| Single-file / targeted command | `AGENTS.md`, `Makefile` |

Coverage: look for a coverage tool and threshold in the project's test config and respect it if set.

External/HTTP tests: stub the network — never hit production services in CI or tight test loops.

## 3. Local CI before PR

For **create-pr** Step 3, use the Makefile target when it exists:

1. **`make run_ci`** when the `Makefile` defines `run_ci` (required for create-pr; wraps `bin/ci` with the repo’s default job list and flags)
2. Otherwise `make ci`, `make test_ci`, or the target named in `AGENTS.md`
3. Otherwise `bin/ci` (executable) or `bin/ci-check`
4. Otherwise the CI command documented in `AGENTS.md`

Record the exact command in the workspace profile **CI** line (usually `make run_ci`).
Run from the **repo root on the host** unless `AGENTS.md` says otherwise. Note which jobs exist (tests, e2e, lint, security scan, type check).

## 4. Dev app URL

Derive from `AGENTS.md`, `README.md`, the `Makefile`, or compose files:

- Single-host apps: often `http://localhost:3000` or a custom port (e.g. `3030`, `5173`, `8080`).
- Subdomain apps: read the project's routing config and document hosts you will use.
- Mail preview: the dev mail UI the project documents (e.g. Mailpit, MailCatcher).

Start the stack with the documented command (`make up`, `npm run dev`, etc.) before browser MCP.

## 5. E2E / browser automation

| Signal | Approach |
|--------|----------|
| Playwright, Cypress or similar in the project config | The project's E2E target |
| Framework system / browser tests | The project's system-test command |
| Neither | Manual smoke via **browser-verify-changes** skill on dev URL |

## 6. Database / schema

Never hand-edit the generated schema file (for example `db/schema.rb`,
`db/structure.sql`, or a schema snapshot) — see
[schema-via-migrations](../schema-via-migrations/SKILL.md) and the project's
rules. Use migrations; run them with the command documented in `AGENTS.md` or
the `Makefile`, inside the container when the project uses one.

## 7. Git

- Base branch: `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`
  (fallback `main`, then `master`). Never assume `main`.

## 8. Security & optional gates (AGENTS.md)

| Profile line | Source | Gate |
|--------------|--------|------|
| Security scan / SCA | `security_scan` in AGENTS.md, or stack defaults (§8a) | **G7** |
| Secrets scan | `secrets_scan` or `gitleaks` on PATH | **G7** |
| Diff coverage | `diff_coverage` command | **G1** |
| LLM eval | `eval` command | **G9** (opt-in) |
| Mutation | `mutation` + `mutation_threshold` | **G10** (opt-in) |

If a line is absent, write `none` / `skipped — not configured`. See
[workspace-bootstrap](../workspace-bootstrap/SKILL.md) for AGENTS.md examples.

### 8a. Free local scanners (when not in AGENTS.md)

Use only if installed — never add gems/packages from Ozzy itself:

- **Ruby:** `brakeman`, `bundler-audit`
- **Python:** `pip-audit`, `ruff check`
- **JS/TS:** `npm audit` / `yarn npm audit` / `pnpm audit`
- **Any:** `gitleaks`, optional `semgrep --config auto`

## 9. Output block

Before implementation, review, or browser QA, print (and pass it verbatim to
every subagent — they do not see this chat):

```text
## Workspace profile
- Stack: <language / framework, from AGENTS.md>
- Base branch: <name>
- CI: <command>
- Tests: <framework> / <full-suite command> / <single-file command>
- Coverage gate: <global threshold or none>
- Diff coverage: <command or none>
- Lint: <fix command> / <check-only command>
- Security/SCA: <command or none>
- Secrets scan: <command or none>
- Eval: <command or none>
- Mutation: <command + threshold or none>
- Dev URL(s): …
- CLI: <host | container> — <how to run commands, if inside a container>
- E2E: <project E2E tool> | browser-only | none
- Rules index: <index file in .cursor/rules/, if present>
```
