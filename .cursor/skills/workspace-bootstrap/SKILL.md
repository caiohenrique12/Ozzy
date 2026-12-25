---
name: workspace-bootstrap
description: >-
  Optional AGENTS.md keys and workspace profile fields so Ozzy quality gates
  (security, eval, mutation, diff coverage) resolve cleanly. Use when onboarding
  a repo to Ozzy or extending AGENTS.md — not a runtime skill for every task.
disable-model-invocation: true
---

# Workspace bootstrap (optional gates)

Ozzy discovers commands from [workspace.md](../_reference/workspace.md). Add
**only** what your stack needs to `AGENTS.md` (or document in the Makefile).
No Ozzy-side dependencies.

## Required baseline (every repo)

- How to run **tests**, **lint** (fix + check), **CI**, dev URL, container vs host
- See workspace.md §1–8

## Optional keys (quality gates)

Document in `AGENTS.md` under a `## Ozzy / quality gates` section (name flexible):

| Key | Purpose |
|-----|---------|
| `security_scan` | Check-only SCA/static: e.g. `bundle exec brakeman -q` + `bundle exec bundler-audit check` |
| `secrets_scan` | e.g. `gitleaks detect --source . --no-git` or diff-only recipe |
| `diff_coverage` | e.g. `bin/coverage diff <base>` — must cover **changed** lines |
| `eval` | LLM eval command when prompts/tools change; **zero tolerance** on listed invariants |
| `mutation` | Diff-scoped command, e.g. `mutineer run --paths-from-diff`; pair with `mutation_threshold` (max survivors) and `mutation_paths` (globs for critical logic only) |

Example fragment:

```markdown
## Ozzy / quality gates
- security_scan: bundle exec brakeman -q && bundle exec bundler-audit check
- secrets_scan: gitleaks detect --source . --redact
- diff_coverage: COVERAGE=true bin/ci --diff-cover main
- eval: bin/llm_eval --strict
- mutation: mutineer run --diff main --json
- mutation_threshold: 0
```

After editing `AGENTS.md`, run `make upgrade PROJECT=<path>` so skills pick up
`_reference/` changes. Full gate definitions:
[quality-gates.md](../_reference/quality-gates.md).