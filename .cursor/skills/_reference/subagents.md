# Multi-agent map (ozzy)

Custom subagents live in `ozzy/.cursor/agents/` and are synced next to the skills
(`make sync`, `make install-personal`). Docs:
https://cursor.com/docs/context/subagents

| Subagent | Writes? | Default model (frontmatter) | Effort / speed | Used by |
|----------|---------|-----------------------------|----------------|---------|
| `rails-planner` | no (`readonly`) | `claude-opus-5[effort=high]` | high | `create-issue-gh` |
| `rails-implementer` | yes | `grok-4.6[effort=high,fast=false]` | high, standard | `implement` Phase 1, review fixes |
| `rails-reviewer` | no (`readonly`) | `gpt-5.6-sol[effort=high]` | high; different family | `implement` Phase 2, `code-review-rails` |
| `browser-qa` | no code edits | `composer-2.5[fast=false]` | Composer standard (no effort ladder) | `browser-verify-changes`, `end2end-tests`, `implement` Phase 2 |
| `log-summarizer` | no (`readonly`) | `composer-2.5[fast=false]` | Composer standard | `audit`, `hostinger-read-only-logs` |

**Launch rule** (see [models.md](models.md)): launch **without** a Task `model`
so the frontmatter pin (model + effort) is used. Only name a model at launch
when the user passed a `*-with=<alias>` flag. Naming a model always overrides
the file. The parent chat (orchestrator) should stay on a Cursor model at
**medium** effort; it does not write production code.

Rationale and sources: [models.md](models.md) ("Why cheaper models…").

## Rules for the orchestrator (the skill)

1. **Subagents see nothing of this chat.** The prompt must carry the Workspace
   profile, Issue summary / scope, and `## Rules loaded` block verbatim.
2. **Only read-only subagents run in parallel** on the same checkout. Two
   writers on one checkout overwrite each other. Writers run one at a time
   (or each in its own worktree — ask for isolation explicitly).
3. **Fresh eyes:** the reviewer never sees the implementer's reasoning — only
   the diff, the plan and the rules. Prefer a different model family.
4. **Handoff contract:** every subagent ends with its section from
   "Handoff blocks" below. The orchestrator checks it before the next phase.
5. **Bounded loops:** at most one fix round after review (two only for
   `code-review-rails` full mode). Never loop until "perfect".
6. Subagents never commit, push, open PRs or touch GitHub — the orchestrator
   does, after the gates in `quality-gates.md`.

## Handoff blocks

**rails-planner** → either a `## Questions` block (blocking scope; parent asks
and waits) or the issue plan template (Approach … Acceptance criteria …
Assumptions … Out of scope), nothing else.

**rails-implementer** →
```text
## Implementation report
- Slices: <slice> — done | partial | N/A (one line each)
- Plan deviations: <none | what and why>
- Files: <list>
## Evidence   (see quality-gates.md, including criterion → test)
```

**rails-reviewer** →
```text
## Review
- Scope: <branch, base...head, n files>
- Acceptance criteria: C1 covered by <test> | missing | weakened …
- P0: <What — file:line — rule — How> …
- P1: …
- P2/P3: (count only unless asked)
- Verdict: APPROVE | FIX_REQUIRED
```

**browser-qa** → the report template in `end2end-tests/SKILL.md`
(per-journey PASS / FAIL / BLOCKED + evidence + Overall).

**log-summarizer** → Timeline, failing request/job, error, key lines (redacted),
gaps. No root-cause essay, no files written.
