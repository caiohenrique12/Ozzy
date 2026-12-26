# UI component reuse (shared)

Applies to any change that adds or rewrites HTML/UI markup or a UI behavior:
modals, dialogs, drawers, buttons, badges, inputs, forms, tables, cards, alerts,
dropdowns, partials, UI components (e.g. ViewComponents), helpers, Stimulus/JS
controllers, and CSS / design-token utilities. Used by `create-issue-gh`
(planner), `implement`, `fix`, `code-review`, and the `implementer` /
`reviewer` subagents. Stack-agnostic: use the names this repo actually has.

## Rule

Before creating **any** new UI component or markup pattern:

1. **Search before building.** Inspect the existing shared UI first: component
   directories, shared partials and layouts, view helpers, CSS / design tokens,
   and client-side controllers. Search by role, not only by name (e.g. `modal`,
   `dialog`, `drawer`, `overlay`, `sheet`), and open one or two existing
   callers to see how the component is used.
2. **Reuse or extend first.** Use the existing component as is, or extend it
   minimally (locals, slots, props, variants, optional data attributes) instead
   of duplicating its HTML/CSS/JS. Keep the extension backward compatible with
   existing callers and cover it with the component's tests.
3. **Justify new components.** Build a new one only when no existing component
   covers the need, or extending one would bloat it or break unrelated callers.
   Record the reason in one line (implementation notes, Evidence, PR body).
4. **Review enforcement.** Review and self-review check for reinvented UI. A new
   modal, button, badge, input, controller, or similar built beside an existing
   shared one that covers the need is **P1** unless the justification is recorded.

A prototype, mockup, or design export is not a reason to copy markup when the
app already has the component: match the design with the existing component and
its variants.

## Where to look (examples)

| Kind | Typical locations |
|------|-------------------|
| UI components | `app/components/`, `components/`, `src/components/`, `lib/components/` |
| Partials / layouts | `app/views/shared/`, `app/views/layouts/`, `templates/partials/`, `_includes/` |
| Helpers | `app/helpers/`, `lib/helpers/`, shared UI utilities |
| Client behavior | Stimulus / JS / TS controllers, hooks, web components |
| Styles / tokens | shared stylesheets, Tailwind config / theme, CSS custom properties, design-token files |

## Report line

```text
- UI reuse: n/a (no UI) | reused <path> | extended <path> (<what>) | new <path> — <why no existing component fits>
```
