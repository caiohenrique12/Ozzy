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

**Never `max` / `xhigh` as a default.** Follow the effort ceiling and escalation
policy in [model-routing.md](model-routing.md#tiers-are-effort-levels). If the
user asks for `max`, substitute `high` and say so.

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
| `planner` | `claude-opus-5[effort=high]` | high | Short, high-judgement Spec (Mermaid, AC-ordered slices, ≤30 files). Override with `plan-with=`. |
| `implementer` | `grok-4.6[effort=medium,fast=false]` | medium (`standard`), standard speed | Experiment: starts at `medium` and escalates once to `high` on red evidence (protocol in [model-routing.md](model-routing.md)). Fast on Grok is **2×** token price ([pricing](https://cursor.com/docs/models-and-pricing)). Override with `implement-with=`. |
| `reviewer` | `gpt-5.6-sol[effort=medium]` | medium (`standard`) | Experiment: first-pass review at `medium`; class `L` and `Confidence: low` reruns use `gpt-5.6-sol[effort=high]`. A **different family** than the implementer. Fallback: `sonnet-5-high`. Override with `review-with=`. |
| `browser-qa` | `composer-2.5[fast=false]` | n/a (Composer has Fast, not a published effort ladder) | Tool-heavy UI walk; Cursor's built-in Browser subagent already uses a faster/cheaper model for noisy snapshots. Standard Composer is the cheap included-pool option (see costs below). Override with `e2e-with=` / `model=`. |
| `log-summarizer` | `composer-2.5[fast=false]` | n/a | Structured extract + redaction, not design. Same cheap pin. |
| `scout` (optional) | `grok-4.6[effort=low,fast=false]` | low (`cheap` tier) | Same model as the implementer at `low`, so the large-repo search stays cheap and in the included pool. Only for repositories over the size criterion in [model-routing.md](model-routing.md). |

## Tiers (role × tier → slug)

This table is the only place that maps tiers to slugs. Tier meanings, complexity
classes and escalation policy: [model-routing.md](model-routing.md). A tier name
(`cheap`, `standard`, `deep`, `ceiling`) is accepted anywhere a
`*-with=<alias>` flag is (for example `implement-with=deep`) and resolves by
the role the flag controls.

| Role | `cheap` (low) | `standard` (medium) | `deep` (high) | `ceiling` (xhigh, evidence only) |
|------|---------------|---------------------|---------------|----------------------------------|
| implementer | `grok-4.6[effort=low,fast=false]` (scout only) | `grok-4.6[effort=medium,fast=false]` | `grok-4.6[effort=high,fast=false]` | `grok-4.6[effort=xhigh,fast=false]` (unverified) |
| reviewer | not used | `gpt-5.6-sol[effort=medium]` | `gpt-5.6-sol[effort=high]` | `gpt-5.6-sol[effort=xhigh]` (unverified) |
| planner | not used | not used | `claude-opus-5[effort=high]` | `claude-opus-5[effort=xhigh]` (unverified) |
| log-summarizer, browser-qa | fixed: `composer-2.5[fast=false]` (Composer has no published effort ladder) | not used | not used | not used |

Aliases the skills still accept (resolve to the Task slug, including brackets):

| Alias | Task model slug | Pool* | Typical use |
|-------|-----------------|-------|-------------|
| `grok-higher` | `grok-4.6[effort=high,fast=false]` | Cursor | implement, `deep` tier (escalation) |
| `grok-4.7-high` | `grok-4.7[reasoning_effort=high,fast=false]` | Cursor | log investigation note (vps-read-only-logs, Grok step), `deep` tier |
| `grok-4.7-medium` | `grok-4.7[reasoning_effort=medium,fast=false]` | Cursor | same, `standard` tier |
| `grok-low` | `grok-4.6[effort=low,fast=false]` | Cursor | `scout`, `cheap` tier |
| `grok-medium` | `grok-4.6[effort=medium,fast=false]` | Cursor | implement, `standard` tier |
| `composer` / `composer-2.5` | `composer-2.5[fast=false]` | Cursor | browser QA, log summary (cheap) |
| `opus-high` / `opus-5-high` | `claude-opus-5[effort=high]` | Third-party | plans, deep re-review |
| `sonnet-5-high` | `claude-sonnet-5[effort=high]` | Third-party | initial review |
| `gpt-sol-high` | `gpt-5.6-sol[effort=high]` | Third-party | independent review, `deep` tier |
| `gpt-sol-medium` | `gpt-5.6-sol[effort=medium]` | Third-party | lighter review |

\* **Pool:** Cursor models (Grok, Composer) come from the plan's included usage.
Third-party models (Claude, GPT) bill at API list price — on legacy Cursor
plans, from the *Other Models* pool.

## Prices and routing policy

- Cursor list prices per 1M tokens, input / output
  ([Models & Pricing](https://cursor.com/docs/models-and-pricing)):
  Composer 2.5 standard **$0.50 / $2.50**; Composer Fast **$3 / $15** (~6×);
  Grok 4.6/4.7 standard **$2 / $6**; Grok Fast **$4 / $12** (2×).
  Claude Opus 5 **$5 / $25**; Opus 5.5 **$4 / $20**; Sonnet 5 **$2 / $10**;
  GPT-5.6 Sol **$4 / $20**; GPT-5.6 Terra **$2 / $12**; GPT-5.6 Luna **$0.20 / $1.20**.

For why to use cheaper models for simple tasks, effort defaults, escalation and
how to measure cost per verified success, see
[model-routing.md](model-routing.md).
Do not send implementation or review to a "mini"-class model without measuring
retries.

> Slugs and bracket names drift. Confirm in the Cursor model picker and
> [Models & Pricing](https://cursor.com/docs/models-and-pricing) before relying
> on a new id.
