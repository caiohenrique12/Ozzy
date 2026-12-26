---
name: create-issue-gh
description: >-
  Creates a GitHub issue with gh whose description is a lightweight Spec-First
  plan (the issue is the Spec): approach, diagrams, AC-ordered implementation
  slices with selective test-first, AC-1..N When/Then criteria, assumptions,
  tests, risks, out of scope. Asks clarifying questions first when answers
  would change scope.
  Triggers: open issue, create issue, file a ticket, plan as a GitHub issue.
  WHEN NOT: exploratory questions or brainstorming — do not file an issue
  unless the user asked to create one.
metadata:
  argument-hint: "<what to build> [plan-with=<alias>]"
---

# Create GitHub issue (plan as the description)

**Start:** Read [workspace.md](../_reference/workspace.md) and print
the **Workspace profile** (the plan must use this repo's test framework).

File one GitHub issue with `gh`. The issue **description is the Spec** (lightweight
Spec-First SDD — no external SDD toolkit, no `.specify/` markdown sprawl). Do not
write a plan file in the repo, a chat-only plan, or a comment that holds the plan.
Clarifying questions whose answers would change scope are asked **before** the
plan is written (stop and wait). Anything still unknown is listed in the issue
under **Assumptions**, marked unconfirmed. Residual risks stay under **Risks /
open questions**.

Copy and track:

```
Issue Progress:
- [ ] 1. Capture the request
- [ ] 2. Check for an existing issue
- [ ] 3. Open questions — stop and wait when answers change scope
- [ ] 3b. (large repos only) scout maps the code
- [ ] 4. planner writes the plan
- [ ] 5. Create the issue from that plan
- [ ] 6. Return the issue URL
```

## Step 1 — Capture the request

Restate the behavior the user asked for. The title and plan must match that request. Do not add scope they did not ask for.

Title rules (same as the project's `.cursor/rules/git-commits.mdc`, if present, and recent issues):

```
<type>(<optional-scope>): <imperative description>
```

- Lowercase type: `feat`, `fix`, `refactor`, `perf`, `test`, `chore`, `docs`.
- Imperative description, no trailing period, under 72 characters.
- `feat` for user-facing behavior, `fix` for a bug.

## Step 2 — Check for an existing issue

```bash
gh issue list --limit 20 --state open --search "<short keywords>"
```

If an open issue already covers the same behavior, return its URL and stop. Create a new issue only when the user still wants one after seeing the duplicate.

## Step 3 — Open questions (stop and wait)

Before launching the planner, list questions whose **answers would change
scope** (who can do it, which roles, data, edge cases, out of scope, UX that
the request left open). Do not invent answers.

- If any such question is still unanswered, **stop and ask the user**. Do not
  launch `planner` and do not file the issue until they reply.
- After the answers (or if there were no blocking questions), collect leftovers
  that do not block the plan into a provisional **Assumptions** list, each marked
  `[unconfirmed]`. Pass the answers and that list to the planner verbatim.

## Step 3b — optional scout (large repositories only)

By default the `planner` does its own budgeted search. Run the **`scout`**
subagent (read-only, foreground, omit Task `model`) first only when
`git ls-files | wc -l` is above **2000** or the request spans three or more
top-level directories; pass its `## Scout map` to the planner. Otherwise skip.
Policy: [model-routing.md](../_reference/model-routing.md).

## Step 4 — planner writes the plan

Do not write the plan yourself. Launch the **`planner`** subagent
(read-only; fallback: Task `generalPurpose` on the agent's pinned model) in the **foreground** and wait for
it. File the issue only after it returns the plan.

| Parameter | Value |
|-----------|--------|
| subagent | `planner` |
| model | omit (uses frontmatter `claude-opus-5[effort=high]`) unless `plan-with=<alias>` — then resolve in [models.md](../_reference/models.md) |

If a named slug is not in the session's available models, stop and say so.
Do not substitute silently. Do not pass a Task `model` when using the default —
a launch model overrides the agent file.

The subagent does not see this chat. Its prompt must include:

- The user's requested behavior, verbatim
- The `## Scout map` from Step 3b, only when it ran. The planner **verifies** the files it relies on and reads any gap the map reports as `Coverage: partial`
- The title draft from Step 1
- The **Workspace profile** (stack, test framework, how the CLI runs)
- Answers from Step 3 and the provisional **Assumptions** list
- **Read-only** — explore the repo, then return the plan. No file edits, no commits, no `gh issue create`
- If exploring the repo surfaces a **new** question whose answer would change
  scope, the subagent must return only a `## Questions` block (no plan). Stop,
  ask the user, and relaunch the planner with the answers. Do not file yet
- Reuse the existing flow (services, jobs, UI updates). Name real paths, classes/modules, and tests
- UI work: search existing shared UI components, partials, helpers, tokens and controllers; plan to reuse or minimally extend them, and name them in **Files to touch**. A new component needs a one-line reason (see [ui-component-reuse.md](../_reference/ui-component-reuse.md))
- Look at the model, service, controller, and job that already own this behavior, and the tests beside those layers
- **Implementation slices** ordered by behavior / acceptance criteria; surgical
  scope. Mark `test-first` only for bug-fix or critical-business-logic slices
  (regression repro, pricing/auth/state machines/webhooks/idempotency) — not
  blanket red-green-refactor on every slice
- Models / entities persist; request handlers (controllers, routes, resolvers) orchestrate input/output; services or domain objects hold business logic; jobs enqueue and delegate; query logic lives in the data layer
- Side effects (jobs, mail, APIs) belong in services, not persistence hooks / model callbacks
- Migrations run with the project's migration command (inside the container when the project uses one). Never plan a hand-edit of the generated schema file
- The plan fits **one PR of ≤ 30 files**; otherwise split into numbered PRs under **Approach** and detail only PR 1
- Tests use the project's test framework and paths from AGENTS.md / project config — never assume a runner or directory
- Include **two** Mermaid diagrams (GitHub renders fenced `mermaid` in issue bodies). Use real paths, classes, services, jobs, and HTTP routes from the repo — no placeholder boxes like `ServiceA`
  - **Flowchart** (`flowchart TD` or `flowchart LR`): main control path after the change — branches, guards, redirects, job enqueue, or slice order. If the repo already has Mermaid docs (e.g. under `docs/`), match their style
  - **Sequence diagram** (`sequenceDiagram`): one critical request/async path — actor(s), controller, service(s), job, DB, or external API. Keep participants to what the slice actually touches
- Keep node labels short (under ~50 characters). Prefer `participant Foo as Readable name` when the identifier is opaque
- Fill **Acceptance criteria** with explicit IDs **`AC-1`**, **`AC-2`**, … in
  testable **When … / Then …** format — each must be assertable in a behavior
  test (integration/request/system or E2E). No vague "should work".
- Anything still unknown goes under **Assumptions**, each line marked
  `[unconfirmed]`. Do not silently guess those into Approach or Slices.
  Residual risks (not unanswered scope) stay under **Risks / open questions**.
- Return **only** the plan in the template below, with every section filled. Write `none` when a section does not apply.

```text
## Spec (implementation plan)

The GitHub issue body **is** the Spec. No separate spec files.

### Approach
<2–5 sentences: chosen approach and why it fits the existing code>

### Diagrams

#### Control flow (flowchart)
```mermaid
flowchart TD
  ...
```

#### Request path (sequence)
```mermaid
sequenceDiagram
  ...
```

### Implementation slices
Ordered by behavior / AC (not blanket TDD). Note **test-first** only when the
slice is a bug fix or critical business logic; otherwise behavior-first
(integration/request specs + E2E as needed).
1. **<slice name>** — satisfies: AC-1, AC-2 — layer: <models|controllers|…>
   - Test strategy: `behavior-first` | `test-first` (reason if test-first)
   - Verification: `<integration/request/system spec or E2E path>` — <what it proves>
   - Code: `<code path>` — <what changes>
2. …

### Files to touch
| Path | Action | Why |
|------|--------|-----|

### Migrations
<none | migration name + columns/indexes, run via the profile's migration command (e.g. make migrate)>

### Acceptance criteria
Explicit IDs, observable and testable **When … / Then …** scenarios:
- **AC-1** — **When** <precondition / action> **Then** <observable outcome>
- **AC-2** — …

### Tests
- Framework (from AGENTS.md / project config): <types and paths; map each AC-* to verification — prefer integration/request specs and E2E over mock-heavy unit tests>
- E2E needed? <yes/no + reason>

### Assumptions
- [unconfirmed] <assumption that was not answered>
  (or `none` if every input was confirmed)

### Risks / open questions
- <risk or residual question that does not block the slices>

### Out of scope
- <explicitly excluded work>
```

If the subagent returned `## Questions` instead of this template, go back to
Step 3 (ask, wait, relaunch). Do not file a partial plan.

Use the returned plan as the issue description. Do not rewrite it.

## Step 5 — Create the issue

Use `gh`. The body **is** the plan from Step 4. Do not save the plan anywhere else.

Request full network permission when the sandbox blocks `gh`.

```bash
gh issue create --title "<type>(<scope>): <imperative description>" --body "$(cat <<'EOF'
<plan returned in Step 4, unchanged>
EOF
)"
```

Do not pass `--label`, `--assignee`, or `--milestone` unless the user asks.

## Step 6 — Return the issue URL

Before filing, check the returned plan has every section heading that
`implement` Phase 0 requires (Approach, **Implementation slices**,
Files to touch, Migrations, **Acceptance criteria** with `AC-*` IDs, Tests with
**E2E needed?**, **Assumptions**, Risks / open questions, Out of scope). Missing →
send it back to the same subagent once; do not patch it yourself.

Reply with the issue URL, one sentence on what the plan schedules, and the next
step (`/implement #<N>`). Do not paste the full plan again.

## Rules

- Ask blocking scope questions and **wait** before planning or filing
- `planner` writes the plan, including **both** Mermaid diagrams and
  **Acceptance criteria**. The parent agent files it and does not rewrite it
- The plan lives only as the GitHub issue description
- Do not create a markdown plan file, a branch, or a commit
- Do not implement the work
- One issue per request. Do not file a duplicate of an open issue
