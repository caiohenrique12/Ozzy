# Rails rules manifest (shared)

Used by `implement` (Phase 0), `code-review-rails` and the `rails-planner` /
`rails-reviewer` subagents. Build the manifest, then **read each file in full**.
Skip files that do not exist in this workspace; `rails-overview.mdc` (if
present) is the authoritative index.

## Step A — Predict layers

From the issue plan (or changed paths, when reviewing), map intent to layers.
When uncertain, **include** the layer — an extra rule is cheaper than a
violated convention. `testing` is always included when behavior changes.

| Layer / area | Triggers |
|--------------|----------|
| `models` | model, validation, association, enum, ActiveRecord |
| `controllers` | controller, route, endpoint, REST, CRUD, request |
| `services` | service, business logic, orchestration, transaction |
| `queries` | query object, scope, filter, search, report |
| `authorization` | admin, role, signed-in user, `current_user.admin?` |
| `jobs` | background job, Sidekiq, Solid Queue, async, deliver_later |
| `mailers` | email, mailer, notification |
| `migrations` | migration, column, index, schema, database |
| `views` | view, ERB, partial, UI, layout, form |
| `hotwire-frontend` | Turbo, Stimulus, stream, frame, Hotwire |
| `javascript-rails` | Stimulus controller, JS, importmap |
| `testing` | test, Minitest/RSpec (always when implementing behavior) |
| `rails-security` | auth, CSRF, XSS, mass assignment |
| `rails-database-performance` | N+1, index, performance, query |
| project-specific | any extra rule listed in `rails-overview.mdc` (e.g. `scraper-debugging`) |

## Step B — Always read

| File | Why |
|------|-----|
| `.cursor/rules/development-principles.mdc` | TDD, surgical changes, KISS/YAGNI, layer SRP |
| `.cursor/rules/rails-overview.mdc` | Index — confirms no rule file was missed |
| `.cursor/rules/anti-patterns.mdc` | God models, service graveyard, callback spaghetti |
| `.cursor/rules/testing.mdc` | Test framework, fixtures, no live HTTP |
| `.cursor/rules/docker-agents-makefile.mdc` | `make` / Docker — no host `rails` or `bundle` |
| `AGENTS.md` | Docker CLI, test commands, project conventions |

## Step C — Layer rules

| Rule file | Applies to |
|-----------|------------|
| `models.mdc` | `app/models/`, model tests, fixtures |
| `controllers.mdc` | `app/controllers/`, integration/request tests |
| `services.mdc` | `app/services/` |
| `queries.mdc` | `app/queries/` |
| `authorization.mdc` / `policies.mdc` | controllers, admin paths, auth flows |
| `jobs.mdc` | `app/jobs/` |
| `mailers.mdc` | `app/mailers/`, mailer views |
| `migrations.mdc` + `no-direct-schema-edits.mdc` | `db/migrate/` |
| `views.mdc` | `app/views/`, `app/components/`, `app/presenters/` |
| `ruby-code-style.mdc` | any `**/*.rb` |
| `rails-database-performance.mdc` | `app/models/`, `db/` |
| `rails-security.mdc` | `app/controllers/`, auth |
| `hotwire-frontend.mdc` | `app/views/`, `app/assets/` |
| `javascript-rails.mdc` | `app/javascript/` |

De-duplicate — each file is read once.

## Output

```text
## Rules loaded
- Always-on: development-principles, rails-overview, anti-patterns, testing, AGENTS.md
- Layer/topic: models, controllers, services, …
- Missing in this repo: <rule files listed above that do not exist>
- Predicted touchpoints: <dirs/files likely to change>
```

Pass this block **verbatim** to every subagent — subagents start with a clean
context and do not see the parent chat.
