---
name: learn
description: >-
  Records a durable, repo-local lesson after real rework (CI/E2E failure fixed
  or review fix). Prefer deterministic enforcement over prose. Use at the end
  of /implement when rework occurred, or when the user says /learn.
disable-model-invocation: true
metadata:
  argument-hint: "[optional: what went wrong]"
---

# Learn (repo-local lessons)

Capture **one non-obvious gotcha** so the next run in **this repository** does
not repeat it. Prefer tests, linters, and hooks over new prose. Skip entirely
when nothing non-obvious was learned.

## When to run

| Trigger | Run? |
|---------|------|
| End of `/implement` after a local CI/E2E failure was fixed | yes |
| End of `/implement` after a Phase 2b review fix | yes |
| End of `/implement` when everything passed first try | **no** (zero extra tokens) |
| User invokes `/learn` manually | yes (if there is a real lesson) |

## Hard rules (2026)

1. **Deterministic first.** If the mistake can be caught by a test, lint rule,
   schema check, or hook, prefer that — do **not** write a bullet that restates
   what the check already enforces. **After Phase 3 / PR push:** do not commit
   new tests or lint on the shipped branch; record the lesson in prose or list
   a **Known follow-up** issue/PR for the enforcement change.
2. **Non-obvious only.** Record repo gotchas or repeated mistakes. Never write
   issue summaries, PR narratives, secrets, tokens, credentials, or personal data.
3. **No duplicates of shared principles.** Do not restate rules already in
   `development-principles.mdc`, `testing.mdc`, or other always-on project rules.
4. **Strict per-repo isolation.** Write **only** inside the active project
   repo. Never write to `~/.cursor/`, a global inbox, or another repository.

## Where to write (pick one)

| Destination | Use when |
|-------------|----------|
| Matching layer file under `.cursor/rules/` (e.g. `models.mdc`) | The lesson is specific to that layer and the file already exists |
| `.cursor/rules/ozzy-lessons.mdc` | Cross-cutting or no matching layer file. Create if missing with the frontmatter below |
| Root `AGENTS.md` | Repo-wide command / env / CLI gotcha. Keep `AGENTS.md` concise (**≤ 100 lines**); prune or refuse if over budget |

### `ozzy-lessons.mdc` template (create only when needed)

```markdown
---
description: Ozzy-captured repo lessons (non-obvious gotchas); loaded via rules-manifest when present — not alwaysApply
globs:
alwaysApply: false
---

# Ozzy lessons

- …
```

- Cap at **15 bullets**. Before adding a 16th, consolidate or prune the weakest
  / obsolete entries in the same edit.
- Set `globs` when the lesson is path-scoped. Empty `globs` with
  `alwaysApply: false` does **not** auto-load the file; `implement` / review
  still pick it up because [rules-manifest.md](../_reference/rules-manifest.md)
  lists `ozzy-lessons.mdc` under Always read when present.

## Procedure

1. State the lesson in one sentence: what failed, why it was non-obvious, what
   to do instead.
2. Prefer a deterministic check **only while the branch is not yet pushed** (Phases
   1–2b). If you can add a failing test or lint before push, do that and **skip**
   the prose bullet. After push, propose enforcement as follow-up instead.
3. Otherwise append **one** bullet to the chosen file. No essays, no code dumps.
4. If `.cursor/skills/_reference/rules-manifest.md` is present in this repo's
   Ozzy install, ensure `ozzy-lessons.mdc` is discoverable (it is listed under
   Always read when present — do not edit the hub copy from a consumer repo
   unless this *is* the Ozzy hub).
5. Report: `Learn: skipped` | `Learn: enforced via <test/lint>` |
   `Learn: recorded in <path>`.

## Anti-patterns

- "Remember to run tests" / "Follow TDD" / anything already in always-on rules
- Pasting CI logs or stack traces into a rule file
- Global or cross-repo "memory" files outside this project
