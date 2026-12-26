# Multi-agent map (ozzy)

Custom subagents live in `ozzy/.cursor/agents/` and are synced next to the skills
(`make sync`, `make install-personal`). Docs:
https://cursor.com/docs/context/subagents

`bugbot` and `security-review` are Cursor product subagents. They have no file
under `.cursor/agents/`. Launch them with no Task `model`. Their prompt is the
fixed shape in [code-review/SKILL.md](../code-review/SKILL.md) (repository path
and diff mode only). They do not receive the rules block.

| Subagent | Writes? | Default model (frontmatter) | Effort / speed | Used by |
|----------|---------|-----------------------------|----------------|---------|
| `planner` | no (`readonly`) | `claude-opus-5[effort=high]` | high | `create-issue-gh`, `fix` (class `L` or low confidence) |
| `implementer` | yes | `grok-4.6[effort=medium,fast=false]` | medium (`standard`); high on escalation | `implement` Phase 1, review fixes, `fix` (class `M`/`L`) |
| `reviewer` | no (`readonly`) | `gpt-5.6-sol[effort=medium]` | medium (`standard`); high for class `L`; different family | `implement` Phase 2, `code-review`, `fix` (class `M`/`L`) |
| `bugbot` | no (Cursor built-in) | Cursor assigns it | n/a | `code-review` phases 1 and 3, parallel with `reviewer` |
| `security-review` | no (Cursor built-in) | Cursor assigns it | n/a | `code-review` phases 1 and 3, parallel with `reviewer` |
| `browser-qa` | no code edits | `composer-2.5[fast=false]` | Composer standard (no effort ladder) | `browser-verify-changes`, `end2end-tests`, `implement` Phase 2 |
| `log-summarizer` | no (`readonly`) | `composer-2.5[fast=false]` | Composer standard | `audit`, `vps-read-only-logs` |
| `scout` (optional) | no (`readonly`) | `grok-4.6[effort=low,fast=false]` | low (`cheap`) | `create-issue-gh`, only in large repositories |

**Launch rule** (see [models.md](models.md)): launch **without** a Task `model`
so the frontmatter pin (model + effort) is used. Only name a model at launch
when the user passed a `*-with=<alias>` flag. Naming a model always overrides
the file. The parent chat (orchestrator) should stay on a Cursor model at
**medium** effort; it does not write production code.

Rationale and sources: [models.md](models.md) ("Why cheaper models…").
Tier policy, complexity classes and escalation: [model-routing.md](model-routing.md).

## Rules for the orchestrator (the skill)

1. **Subagents see nothing of this chat.** The prompt must carry the Workspace
   profile, Issue summary / scope, and `## Rules loaded` block verbatim.
2. **Only read-only subagents run in parallel** on the same checkout. Two
   writers on one checkout overwrite each other. Writers run one at a time
   (or each in its own worktree — ask for isolation explicitly). `code-review`
   launches `reviewer`, `bugbot`, and `security-review` in one message.
3. **Fresh eyes:** the reviewer never sees the implementer's reasoning — only
   the diff, the plan and the rules. Prefer a different model family.
4. **Handoff contract:** every subagent ends with its section from
   "Handoff blocks" below. The orchestrator checks it before the next phase.
5. **Bounded loops:** a red verification or CI gate is fixed until green with
   the [auto-fix loop](quality-gates.md#auto-fix-loop-red-gates), which ends only
   on its stop conditions. Review findings follow the fix rounds of the calling
   skill (two rounds only for `code-review` full mode). Never loop until
   "perfect" on optional P2/P3 items.
6. **Right-sized effort, escalate on evidence:** each agent runs at the effort
   pinned in its file; the orchestrator escalates **once**, one effort step up,
   on red evidence or low reviewer confidence
   ([model-routing.md](model-routing.md)). Do not spawn a subagent for a task
   that is a few tool calls (CI output, commit messages, PR bodies stay with the
   orchestrator). A `generalPurpose` fallback runs on the agent's pinned model,
   never the parent's.
7. Subagents never commit, push, open PRs or touch GitHub — the orchestrator
   does, after the gates in `quality-gates.md`.

## Handoff blocks

**planner** → either a `## Questions` block (blocking scope; parent asks
and waits) or the issue plan template (Approach … Acceptance criteria …
Assumptions … Out of scope), nothing else.

**implementer** →
```text
## Implementation report
- Slices: <slice> — done | partial | N/A (one line each)
- Plan deviations: <none | what and why>
- Files: <list>
## Evidence   (see quality-gates.md: AC → verification, G7 security, G8 risk tier, G9/G10)
```

**reviewer** →
```text
## Review
- Scope: <branch, base...head, n files>
- Acceptance criteria: C1 covered by <test> | missing | weakened …
- P0: <What — file:line — rule — How> …
- P1: …
- P2/P3: (count only unless asked)
- Verdict: APPROVE | FIX_REQUIRED
- Confidence: high | medium | low   (low = could not verify a P0/P1 area; triggers one rerun at the escalation target)
```

**bugbot** → a markdown table with columns Severity, Location (`file:line`),
Finding, or the line `Bugbot found no bugs`. An empty diff is one sentence and
no table.

**security-review** → the same table, or the line `Security review found no issues`.

**browser-qa** → the report template in `end2end-tests/SKILL.md`
(per-journey PASS / FAIL / BLOCKED + evidence + Overall).

**scout** → the `## Scout map` block (Coverage, Owners, Callers, Tests,
Related rules, Surprises). `Coverage: partial` means the planner must read the
gap itself.

**log-summarizer** → Timeline, failing request/job, error, key lines (redacted),
gaps. No root-cause essay, no files written.
