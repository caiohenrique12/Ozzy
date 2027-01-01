# Rules manifest (shared)

Used by `implement` (Phase 0), `code-review` and the `planner` / `reviewer`
subagents. Build the manifest, then **read each needed file in full**.
Reuse file contents already in your own context unless the file changed. Fresh
subagents have their own context and must load the rules they need.
Skip files that do not exist in this workspace. The rules index in
`.cursor/rules/` (if present, e.g. an `overview.mdc`) is the authoritative
list of this project's rule files. Rule file names below are common examples —
use the names this repo actually has, whatever its language or framework.

## Step A — Predict layers

From the issue plan (or changed paths, when reviewing), map intent to layers.
When uncertain, **include** the layer — an extra rule is cheaper than a
violated convention. `testing` is always included when behavior changes.

| Layer / area | Triggers |
|--------------|----------|
| `models` / data | model, entity, validation, association, enum, persistence |
| `controllers` / handlers | controller, handler, route, endpoint, resolver, REST, CRUD, request |
| `services` / domain | service, use case, business logic, orchestration, transaction |
| `queries` / data access | query object, repository, scope, filter, search, report |
| `authorization` | admin, role, permission, signed-in user |
| `jobs` | background job, worker, queue, async, scheduled task |
| notifications | email, mailer, notification, messaging |
| `migrations` | migration, column, index, schema, database |
| `views` / UI | view, template, component, partial, UI, layout, form |
| frontend | client-side JS/TS, UI components, interactivity, live updates |
| `testing` | test, spec (always when implementing behavior) |
| security | auth, CSRF, XSS, injection, unsafe input binding, secrets |
| database / performance | N+1, index, performance, query |
| project-specific | any extra rule listed in the rules index (e.g. `scraper-debugging`) |

## Step B — Always read

| File | Why |
|------|-----|
| `.cursor/rules/development-principles.mdc` | Spec-first / selective test-first, surgical changes, KISS/YAGNI, layer SRP |
| the rules index in `.cursor/rules/` (if present) | Index — confirms no rule file was missed |
| `.cursor/rules/anti-patterns.mdc` | God objects, service graveyard, hidden side effects |
| `.cursor/rules/testing.mdc` | Test framework, fixtures, no live HTTP |
| `.cursor/rules/ozzy-lessons.mdc` (if present) | Repo-local lessons from `/learn` (non-obvious gotchas; `alwaysApply: false`) |
| a CLI / environment rule (if present) | How commands run: host vs container, task-runner targets |
| `.cursor/skills/_reference/ui-component-reuse.md` (when `views` / UI or `frontend` is predicted) | Search existing shared UI components first; reuse or extend before creating new ones |
| `AGENTS.md` | CLI entry (container or host), test commands, project conventions |

After `make upgrade` / `make sync`, if the project has
`.cursor/rules/development-principles.mdc`, skim it once: when it still mandates
blanket TDD for every change, align its wording with **spec-first, selective
test-first** (Ozzy hub skills) so `implementer` is not fighting the rule on
re-read.

## Step C — Layer rules

For each predicted layer, open the matching rule file in `.cursor/rules/`.
Typical names (examples only):

| Rule file (example) | Applies to |
|---------------------|------------|
| `models.mdc` | models / entities, model tests, fixtures |
| `controllers.mdc` / `handlers.mdc` | request handlers, integration/request tests |
| `services.mdc` | services / use cases |
| `queries.mdc` | query objects / repositories |
| `authorization.mdc` / `policies.mdc` | handlers, admin paths, auth flows |
| `jobs.mdc` | background jobs / workers |
| `mailers.mdc` / `notifications.mdc` | email, notifications |
| `migrations.mdc` + `no-direct-schema-edits.mdc` | migrations, schema file |
| `views.mdc` | templates, components, presenters |
| code-style rules | source files of the project's language(s) |
| `database-performance.mdc` | models, data access, migrations |
| `security.mdc` | handlers, auth |
| frontend rules | client-side code, UI components |

De-duplicate — each file is read once.

## Output

```text
## Rules loaded
- Always-on: development-principles, rules index, anti-patterns, testing, AGENTS.md
- Lessons: ozzy-lessons.mdc (if present) | none
- Layer/topic: models, controllers, services, …
- Missing in this repo: <rule files listed above that do not exist>
- Predicted touchpoints: <dirs/files likely to change>
```


Pass this block **verbatim** to every subagent — subagents start with a clean
context and do not see the parent chat.
