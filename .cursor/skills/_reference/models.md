# Model aliases and reasoning effort (single source of truth)

Every ozzy skill resolves `*-with=<alias>` flags **here**. Update this file when
Cursor renames a model — not each skill.

## How to set effort in Cursor

There is **no** separate `effort:` field in `.cursor/agents/*.md` frontmatter.
The documented fields are `name`, `description`, `model`, `readonly`, and
`is_background` ([Subagents](https://cursor.com/docs/subagents)).

Effort (and Fast) go **inside `model:`**, as bracket parameters — the same
`id=value` pairs as the Cursor SDK:

| Example | Effect |
|---------|--------|
| `claude-opus-5[effort=high]` | Claude reasoning effort `high` |
| `composer-2.5[fast=false]` or `composer-2.5[]` | Composer **standard** (not Fast) |
| `composer-2.5` | Composer **Fast** is the product default |

Parameter **names depend on the model**. Staff on the Cursor forum (Nov 2026):
Grok 4.6 uses `effort`; Grok 4.7 uses `reasoning_effort`. Prefer the documented
bracket form over inventing a new `-high` slug.

**Launch rule:** if the parent **names a model** when starting the subagent,
that launch model **overrides** the agent's frontmatter
([forum staff reply](https://forum.cursor.com/t/subagent-model-frontmatter-ignores-reasoning-effort-grok-4-6-always-runs-high/178268)).
Therefore:

- Agents with a **fixed** default (`browser-qa`, `log-summarizer`, and the
  default pins below) must be launched **without** a Task `model`, so the
  frontmatter is used.
- A `*-with=<alias>` flag **does** name a model at launch and overrides the pin.
  Resolve the alias in the table (including brackets) before launching.

**Never `max` / `xhigh` as a default.** OpenAI reserves `xhigh`/`max` for cases
where evals show a clear gain
([Reasoning models](https://developers.openai.com/api/docs/guides/reasoning)).
`xhigh` is allowed only as the single escalation step after a `high` attempt
produced red evidence ([model-routing.md](model-routing.md)); `max` is never
used. If the user asks for `max`, substitute `high` and say so. Unbounded
reasoning can also spiral on long sessions, so prefer a reasoning budget where
the harness offers one.

**Plan caveats** ([Models & Pricing](https://cursor.com/docs/models-and-pricing),
[Grok 4.7](https://cursor.com/docs/models/grok-4-7),
[Grok 4.6](https://cursor.com/docs/models/grok-4-6)):

- On **Plus**, Cursor models are fixed (Fast off, effort medium). Choosing
  effort/Fast needs Premium or higher (or a matching legacy plan).
- On **legacy Pro/Pro+/Ultra**, Fast is the default speed for Grok.
- Cursor may fall back if the model is blocked, not on the plan, or (legacy
  request-based) needs Max Mode and it is off.

## Recommended defaults (ozzy agents)

| Agent | Default `model:` (frontmatter) | Effort / speed | Why |
|-------|--------------------------------|----------------|-----|
| Orchestrator (the skill, parent chat) | whatever you pick in the UI; prefer Cursor model, **medium** | medium | Coordinates, does not write production code. OpenAI calls `medium` the balanced default for agentic work. |
| `planner` | `claude-opus-5[effort=high]` | high | Short, high-judgement plan (Mermaid, TDD slices, ≤30 files). OpenAI: `high` for deep planning. Anthropic: `high` thinks on most requests that benefit from it. Override with `plan-with=`. |
| `implementer` | `grok-4.6[effort=medium,fast=false]` | medium (`standard`), standard speed | Experiment: starts at `medium` and escalates once to `high` on red evidence (protocol in [model-routing.md](model-routing.md)). Fast on Grok is **2×** token price ([pricing](https://cursor.com/docs/models-and-pricing)). Override with `implement-with=`. |
| `reviewer` | `gpt-5.6-sol[effort=medium]` | medium (`standard`) | Experiment: first-pass review at `medium`; class `L` and `Confidence: low` reruns use `gpt-5.6-sol[effort=high]`. A **different family** than the implementer. Fallback: `sonnet-5-high`. Override with `review-with=`. |
| `browser-qa` | `composer-2.5[fast=false]` | n/a (Composer has Fast, not a published effort ladder) | Tool-heavy UI walk; Cursor's built-in Browser subagent already uses a faster/cheaper model for noisy snapshots. Standard Composer is the cheap included-pool option (see costs below). Override with `e2e-with=` / `model=`. |
| `log-summarizer` | `composer-2.5[fast=false]` | n/a | Structured extract + redaction, not design. Same cheap pin. |
| `scout` (optional) | `grok-4.6[effort=low,fast=false]` | low (`cheap` tier) | Same model as the implementer at `low`, so the large-repo search stays cheap and in the included pool. Only for repositories over the size criterion in [model-routing.md](model-routing.md). |

## Tiers (role × tier → slug)

Skills and agents speak in **tiers**; this table is the only place that maps
them to slugs. A tier is an **effort level of the role's own model**
(`cheap` = `low`, `standard` = `medium`, `deep` = `high`), which keeps prompt
caching intact. Policy, complexity classes and escalation:
[model-routing.md](model-routing.md). A tier name (`cheap`, `standard`, `deep`,
`ceiling`) is accepted anywhere a `*-with=<alias>` flag is (for example
`implement-with=deep`) and resolves by the role the flag controls. `ceiling` is
the single escalation step above `high`: use it only after red evidence, only if
the picker lists it for that model, never as a default. `max` is never used.

| Role | `cheap` (low) | `standard` (medium) | `deep` (high) | `ceiling` (xhigh, evidence only) |
|------|---------------|---------------------|---------------|----------------------------------|
| implementer | `grok-4.6[effort=low,fast=false]` (scout only) | `grok-4.6[effort=medium,fast=false]` | `grok-4.6[effort=high,fast=false]` | `grok-4.6[effort=xhigh,fast=false]` (unverified) |
| reviewer | not used | `gpt-5.6-sol[effort=medium]` | `gpt-5.6-sol[effort=high]` | `gpt-5.6-sol[effort=xhigh]` (unverified) |
| planner | not used | not used | `claude-opus-5[effort=high]` | `claude-opus-5[effort=xhigh]` (unverified) |
| log-summarizer, browser-qa | fixed: `composer-2.5[fast=false]` (Composer has no published effort ladder) | not used | not used | not used |

Aliases the skills still accept (resolve to the Task slug, including brackets):

| Alias | Task model slug | Pool* | Typical use |
|-------|-----------------|-------|-------------|
| `grok-higher` / `grok-4.6-high` | `grok-4.6[effort=high,fast=false]` | Cursor | implement, `deep` tier (escalation) |
| `grok-higher-fast` / `grok-4.6-high-fast` | `cursor-grok-4.6-high-fast` | Cursor | implement when you explicitly want Fast (2×) |
| `grok-4.7-high` | `grok-4.7[reasoning_effort=high,fast=false]` | Cursor | log investigation note (vps-read-only-logs, Grok step), `deep` tier |
| `grok-4.7-medium` | `grok-4.7[reasoning_effort=medium,fast=false]` | Cursor | same, `standard` tier |
| `grok-4.7-high-fast` | `grok-4.7-high-fast` | Cursor | same, Fast (2×); explicit opt-in only |
| `grok-4.5-high-fast` / `grok-fast` | `cursor-grok-4.5-high-fast` | Cursor | quick fixes (legacy alias) |
| `grok-low` / `grok-4.6-low` | `grok-4.6[effort=low,fast=false]` | Cursor | `scout`, `cheap` tier |
| `grok-medium` / `grok-4.6-medium` | `grok-4.6[effort=medium,fast=false]` | Cursor | implement, `standard` tier |
| `composer` / `composer-2.5` | `composer-2.5[fast=false]` | Cursor | browser QA, log summary (cheap) |
| `composer-2.5-fast` | `composer-2.5` | Cursor | Fast Composer (product default, ~6× token price vs standard) |
| `opus-high` / `opus-5-high` | `claude-opus-5[effort=high]` | Third-party | plans, deep re-review |
| `opus-5.5-high` | `claude-opus-5-5-high` | Third-party | issue plan (legacy slug; prefer bracket form if the picker lists it) |
| `sonnet-5-high` | `claude-sonnet-5[effort=high]` | Third-party | initial review |
| `fable-5-high` | `claude-fable-5[effort=high]` | Third-party | review |
| `codex` | `gpt-5.3-codex` | Third-party | alt. implementer |
| `gpt-sol` / `gpt-sol-high` | `gpt-5.6-sol[effort=high]` | Third-party | independent review, `deep` tier |
| `gpt-sol-medium` | `gpt-5.6-sol[effort=medium]` | Third-party | lighter review |

\* **Pool:** Cursor models (Grok, Composer) come from the plan's included usage.
Third-party models (Claude, GPT) bill at API list price — on legacy Cursor
plans, from the *Other Models* pool.

## Why cheaper models for simple tasks (and the catch)

Yes, there is a real gain — **when the task is simple and quality is measured**.

Documented price / quality signals (verify on the live pages; numbers move):

- Cursor list prices per 1M tokens, input / output
  ([Models & Pricing](https://cursor.com/docs/models-and-pricing)):
  Composer 2.5 standard **$0.50 / $2.50**; Composer Fast **$3 / $15** (~6×);
  Grok 4.6/4.7 standard **$2 / $6**; Grok Fast **$4 / $12** (2×).
  Claude Opus 5 **$5 / $25**; Opus 5.5 **$4 / $20**; Sonnet 5 **$2 / $10**;
  GPT-5.6 Sol **$4 / $20**; GPT-5.6 Terra **$2 / $12**; GPT-5.6 Luna **$0.20 / $1.20**.
- [Artificial Analysis on Composer 2.5](https://artificialanalysis.ai/articles/cursor-composer-2-5-coding-agent-index)
  (20 May 2026): Coding Agent Index **62**, third place, at **$0.07** (standard)
  / **$0.44** (Fast) per task vs Claude Opus 4.7 max **$4.10** and GPT-5.5 xhigh
  **$4.82** (~10–60× more) for a 3–4 point gain. Fast is ~30% quicker and ~6×
  the per-task cost of standard.
- [Aider polyglot](https://aider.chat/docs/leaderboards/) (updated 20 Nov 2025):
  GPT-5 **high** 88.0% / **$29.08**, **medium** 86.7% / **$17.69**, **low**
  81.3% / **$10.37**. Going high→medium saved ~39% cost for 1.3 pp; medium→low
  saved more but dropped 5.4 pp. A cheap weak model can be a false economy:
  `gpt-4o-mini` scored **3.6%** (cheap, almost useless on that bench).
- OpenAI: lower effort → fewer reasoning tokens and lower latency; `medium` is
  the "well-balanced point on the pareto curve"; use `xhigh` only when evals
  justify it
  ([Reasoning models](https://developers.openai.com/api/docs/guides/reasoning)).
  xAI: `low` for "latency-sensitive agentic use and simple tool calling";
  `high` (default on Grok 4.5+) for "very challenging problems"
  ([Reasoning](https://docs.x.ai/developers/model-capabilities/text/reasoning)).
  Anthropic: `low` "minimizes thinking" / skips it on simple tasks; `high`
  thinks on most useful requests; thinking tokens are billed as output
  ([Thinking, steering and cost](https://platform.claude.com/docs/en/build-with-claude/thinking-steering-and-cost)).

**Catch — cheap + fail can cost more than a stronger first pass:**

- OpenAI cookbook: measure **cost per verified success**, including retries and
  rework. Illustrative: $0.02/ticket at 50% success = **$0.04 per success**;
  $0.03/ticket at 90% = **~$0.033 per success**. "Spend capability where it
  protects quality"
  ([Optimizing agents for cost and quality](https://developers.openai.com/cookbook/examples/agent_optimization/optimizing_agents_for_cost_and_quality)).
- Anthropic: multi-agent systems typically use **~4×** the tokens of a single
  agent chat and **~15×** a plain chat; in later testing, **3–10×** a
  single-agent approach. Token usage alone explained **80%** of BrowseComp
  variance. Use a strong lead + cheaper subagents when the task's value pays
  for it — and not for tightly coupled coding work
  ([Multi-agent research system](https://www.anthropic.com/research/multi-agent-research-system),
  [When to use multi-agent systems](https://claude.com/resources/articles/building-multi-agent-systems-when-and-how-to-use-them)).
- Claude Code docs: "Control costs by routing tasks to faster, lower-cost
  models like Haiku" ([Subagents](https://code.claude.com/docs/en/sub-agents)).
  Cursor already does this for the built-in **Explore** subagent ("uses a
  faster model by default")
  ([Subagents](https://cursor.com/docs/subagents)).

Practical rule for ozzy: one capable model per role, with the effort that fits
the step ([model-routing.md](model-routing.md)). Keep **planner** at `high`
(short, judgement-heavy, third-party). Start **implementer** and **reviewer** at
`medium` (experiment) and escalate once to `high` on evidence. Keep Grok at **standard
speed** (included pool, avoid 2× Fast unless you need the latency). Keep
**browser-qa** and **log-summarizer** on **Composer standard** (included pool,
much cheaper per token). Do not send implementation or review to a "mini"-class
model without measuring retries, and do not add subagents for work the
orchestrator can do in a few tool calls.

> Slugs and bracket names drift. Confirm in the Cursor model picker and
> [Models & Pricing](https://cursor.com/docs/models-and-pricing) before relying
> on a new id.
