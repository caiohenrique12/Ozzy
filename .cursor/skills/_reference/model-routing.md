# Model routing policy (cost vs. quality)

Goal: spend high-effort reasoning only where judgement decides the outcome, and
keep mechanical work cheap **without** fragmenting the workflow. The default
answer is one capable model per role with the right **effort**; extra models and
extra subagents are the exception, not the rule.

Skills and agents talk about **tiers**; the concrete slugs live only in
[models.md](models.md).

## Tiers are effort levels

A tier is an effort level of a role's own model, not a different vendor model.
Keeping the same model preserves prompt caching, which dominates the bill in
agentic coding (see [Measuring](#measuring)).

| Tier | Effort | Use it for | Never use it for |
|------|--------|------------|------------------|
| `cheap` | `low`, where the model exposes it | Mechanical, checkable work: searching, inventorying files and symbols, reading logs, running commands | Deciding scope, judging correctness or security, writing production code |
| `standard` | `medium` | Normal work: spec-driven implementation, first-pass review, writing the investigation note | Planning, risky changes |
| `deep` | `high` | Planning, hard debugging, review of risky changes (class `L`), the escalation retry | Anything mechanical |

**Ceiling.** `max` is never used. `xhigh` is never a default: it is allowed
only as the single escalation step above a `high` attempt that produced red
evidence, and only if the model supports it (otherwise stop and report). The
parent chat (orchestrator) stays on a Cursor model at `medium`; skills cannot
set a model (a `SKILL.md` has no `model` field), so work the orchestrator does
itself runs at whatever the user picked.

Two fixed exceptions use a different, cheaper model because they do bulk
reading with no judgement: `log-summarizer` and `browser-qa` stay on Composer
standard (see models.md).

## Task → tier

| Task | Tier | Who |
|------|------|-----|
| Search, inventory, map code for a plan | `cheap` | the planner itself; the optional `scout` only in large repositories (below) |
| Summarize logs | fixed Composer standard | `log-summarizer` |
| Browser walk-throughs | fixed Composer standard | `browser-qa` |
| Run CI / lint / tests and read the result | none (no LLM step) | the orchestrator, reading only the tail and failing sections of the saved log |
| Write commit messages and PR text | none (short output) | the orchestrator |
| Diagnose a failure (`fix` Phase 1: reproduce, read the log tail) | none (tool calls) | the orchestrator |
| Write the implementation plan | `deep` | `planner` |
| Implement a slice (AC-guided) | `standard`, escalate once | `implementer` |
| Review a diff | `standard`; `deep` for class `L` | `reviewer`. `code-review` also launches Cursor `bugbot` and `security-review` in the same message (their models, no `review-with=`) |
| Re-review after fixes | `deep` | `reviewer`, and in `code-review` the same parallel `bugbot` and `security-review` |
| Investigation note from a log summary | `standard`, escalate once | Task on the models.md alias |

Rules of thumb:

1. **No subagent for a small task.** A subagent costs a launch, a handoff and
   usually more total tokens than doing a few tool calls in place. Delegate
   only when the output volume is large (logs, browser snapshots) or the work
   needs isolation. CI output, commit messages and PR bodies stay with the
   orchestrator.
2. **Do not hand a decision to a smaller model.** A cheap model may fetch and
   inventory; deciding what matters (scope, priority, design) is `standard` or
   `deep` work. Small models tend to cover fewer edge cases and need
   supervision.
3. **Cheap only when the result is checkable** by a gate (exit code, `git diff`,
   a file that exists, the reviewer).
4. **Summaries, not transcripts.** Long outputs go to a temp file; the
   orchestrator reads the tail or the failing section, never the whole log.

### Search phase and the optional `scout`

Cursor pins one effort per agent file and documents no way to change it
mid-run, so the planner runs at its pinned effort for the whole plan. To keep
the search phase cheap anyway:

- The planner does a **budgeted** search: targeted greps for names, routes and
  tests first, reads only the files it will cite, and does not deliberate
  between searches.
- For a **large repository** the orchestrator may run the optional `scout`
  (same model as the implementer at `effort=low`) first and pass its map to the
  planner. **Criterion:** `git ls-files | wc -l` is greater than **2000**, or the
  request spans three or more top-level directories. Otherwise skip it.
- `Coverage: partial` in the scout map means the planner reads the gap itself.

## Complexity classes (deterministic, no extra LLM call)

The orchestrator classifies the change in `implement` Phase 0 from the plan
alone and records `Complexity: S | M | L` in the Issue summary.

| Class | Signals (any `L` signal wins) | Implementer | Reviewer |
|-------|-------------------------------|-------------|----------|
| `S` | ≤ 5 files to touch, no migration, ≤ 3 acceptance criteria | `standard` | `standard` |
| `M` | everything else | `standard` | `standard` |
| `L` | ≥ 15 files to touch, **or** a migration on existing data, **or** the plan touches authentication, authorization, payments, secrets, data deletion, or concurrency | `standard`, escalate on evidence | `deep` |

If the diff turns out larger or touches an `L` area the plan did not mention,
re-classify before Phase 2 and use the higher class.

## Escalation (start at the pin, one step up, on evidence)

Escalation is triggered by **evidence**, never by a feeling, and is limited to
**one** step per phase. This keeps the existing "no endless loops" rule.

The escalation target is **one effort step above the agent's pinned effort**:
`low`/`medium` → `high`; `high` → `xhigh` (only if supported, only after red
evidence). Never `max`.

| Phase | Trigger | Action | Then |
|-------|---------|--------|------|
| Implement, fix round | Evidence still red or incomplete after the one allowed resume | Relaunch once at the escalation target, passing the failing output | Still red → continue at that effort with the [auto-fix loop](quality-gates.md#auto-fix-loop-red-gates) until green or a loop stop condition |
| Review | Verdict `Confidence: low`, or the diff touches an `L` area | Rerun once at the escalation target | Do not rerun twice |
| Investigation note | The note cannot explain the log evidence | Rerun once at the escalation target | Report what is unproven |
| Search (`scout`) | `Coverage: partial` for a file the plan needs | The planner reads that file itself | — |
| CI | Never escalates: a red test goes to the `implementer`, not to a bigger model | — | — |

Escalating means the orchestrator **names the model at launch** (a launch model
overrides the file pin), so resolve the target in [models.md](models.md).

## Keeping Ozzy model-agnostic

- Skills and agents refer to **tiers and roles**, never to a vendor name.
- `models.md` is the only file that maps `role × tier` to a slug. A renamed model
  is a one-file change.
- Frontmatter `model:` must be a concrete ID or `inherit`; there is no `fast` or
  `cheap` keyword. Ozzy keeps the concrete pin in each agent file and the tier
  meaning in `models.md`. `scripts/check-skills.sh` verifies that every agent pin
  is listed in `models.md`, so they cannot drift silently.
- A `generalPurpose` fallback must be launched **on the agent's pinned model**,
  never on the parent's model, or the cost policy silently disappears.
- To run everything on one model, set `model: inherit` in the agent files or pass
  `*-with=` at launch. Claude Code users can also force one model for all
  subagents with `CLAUDE_CODE_SUBAGENT_MODEL`.

## Measuring

The cheapest-looking setting is not always the cheapest. Judge changes by
**cost per verified success**: total cost including retries, escalations and
rework, divided by changes that pass the gates. Also record, per run:

| Metric | Why it matters |
|--------|----------------|
| Output tokens, and reasoning tokens when the harness reports them | Verbose models and high effort inflate the bill and can spiral without a ceiling |
| Cache read and cache write tokens (and the cache hit rate) | In agentic coding about 94–99% of input tokens are cache reads, so list price per token alone misleads; cache writes can be 30%+ of a bill on long-TTL harnesses |
| Context size reached | Above the vendor's long-context threshold the per-token price steps up |
| Wall-clock time | Cheap but slow runs have a cost too |
| Escalations fired, fix rounds, red CI after the PR is opened | The quality side of the trade |

Take the numbers from the usage dashboard or the harness's per-request usage
rows. Tune only from measured runs, and do not generalize from one benchmark:
the Akita benchmarks cited below are one greenfield Rails task.

### Experiment: `standard` = `medium` for implementer and reviewer

The last commit of the routing change (`Experiment: default implementer and
reviewer to medium effort`) lowers the implementer and reviewer pins from `high`
to `medium`, and the investigation-note model to the matching `medium` alias. It
is a separate, revertible commit on purpose. Protocol:

1. Pick 3–5 real issues of class `S` or `M`. For each, run `/implement` twice on
   the same issue and base commit: once with the pins at `high` (revert the
   experiment commit, or pass `implement-with=` / `review-with=` for the `high`
   aliases), once at `medium`.
2. Record, per run: escalations fired, fix rounds, red CI after the PR is
   opened, reviewer verdict and its P0/P1 count, output tokens, cache
   read/write, total cost, wall-clock time.
3. Keep `medium` only if, across the runs, cost per verified success drops and
   there is no increase in fix rounds or red CI after the PR. If `medium`
   escalates in about one run in three or more, keep `high` as the default.
4. Class `L` is excluded: it starts the reviewer on `deep` regardless.

Until the experiment shows a gain, drop the commit.

## Sources

- Cursor subagents (`model: inherit` or a model ID with `[param=value]`):
  https://cursor.com/docs/subagents
- Cursor models and pricing: https://cursor.com/docs/models-and-pricing
- Claude Code subagents (`model`, `effort`, routing to a cheaper model):
  https://code.claude.com/docs/en/sub-agents
- Aider architect/editor split: https://aider.chat/2024/09/26/architect.html
- RouteLLM: https://arxiv.org/abs/2406.18665
- FrugalGPT (LLM cascade): https://arxiv.org/abs/2305.05176
- Anthropic multi-agent research system:
  https://www.anthropic.com/engineering/multi-agent-research-system
- OpenAI, optimizing agents for cost and quality:
  https://developers.openai.com/cookbook/examples/agent_optimization/optimizing_agents_for_cost_and_quality
- Akita, planner + executor does not pay in continuous coding:
  https://www.akitaonrails.com/2026/04/25/llm-benchmarks-vale-a-pena-misturar-2-modelos/
- Akita, combining models in one project:
  https://www.akitaonrails.com/2026/04/18/llm-benchmarks-parte-2-multiplos-modelos/
- Akita, effort per stage, reasoning ceiling, supervision cost:
  https://www.akitaonrails.com/2026/12/07/tentando-usar-qwen-4-35bi-num-projeto-de-engenharia-reversa-com-rea/
- Akita, real cost: cache and verbosity:
  https://www.akitaonrails.com/2026/11/20/llm-benchmark-v5-quanto-custa-ser-competente-o-suficiente/
- Akita, effort is what still matters:
  https://www.akitaonrails.com/2026/10/12/llms-agentes-competente-o-suficiente/
- Akita, fewer and better skills:
  https://www.akitaonrails.com/2026/09/17/falando-um-pouco-sobre-minhas-skills-de-ia/
