# Anti-pattern examples (code-review)

Loaded on demand by the reviewer when flagging architecture issues. Cite the
project's `development-principles` and `anti-patterns` rules when they exist.
These are generic principles; names are illustrative — use the real ones from
the diff and express examples in the project's own language.

## Hidden side effect in a persistence hook → service / domain object

**Bad:** a model/entity lifecycle hook (after save, after create, a signal, a
listener) sends email, enqueues a job, or calls an external API.

**Good:** an explicit service or domain object owns the use case. It persists,
then triggers the side effect. Hooks only normalize data on the record itself.

## Fat request handler → service

**Bad:** a controller, route handler or resolver orchestrates several steps
(business rules, persistence, notifications, external calls).

**Good:** the handler parses and validates input shape, calls one service /
domain object, and maps the result to a response.

## Query logic in the request handler → data layer

**Bad:** filtering, joins, sorting or raw queries are built inside the
controller / handler or the view.

**Good:** query logic lives in the data layer (repository, query object, or
the model's query API) and is tested there.

## N+1 queries → load related data up front

**Bad:** a loop over a collection issues one query per item for a related
record.

**Good:** the data layer loads the related records in one go (eager load,
join, or a batched query) and the loop reads what is already loaded.

## Missing authorization gate

**Bad:** an admin or privileged path returns or changes protected data without
an authorization check.

**Good:** a shared authorization check (guard, middleware, policy, or base
handler) runs before the privileged action.

## Tests written after the code, or skipped

**Bad:** behavior is implemented first and tests are added later, skipped, or
weakened to pass.

**Good:** each acceptance criterion gets a test that fails first (red), then
the minimal code makes it pass.

## Reinvented UI component → reuse or extend the existing one

**Bad:** a new modal, dialog, drawer, button, badge, input, partial, or
client-side controller is written from scratch while a shared component that
covers the need already exists in the repo.

**Good:** the existing component is rendered as is, or extended minimally
(locals, slots, props, variants) without breaking its current callers. A new
component appears only when none fits, with the reason recorded.
