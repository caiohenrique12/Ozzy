---
name: rails-schema-via-migrations
description: >-
  Enforces that db/schema.rb is never hand-edited and is updated only by
  running Rails migrations in Docker. Use when adding/changing database
  columns, creating migrations, touching db/schema.rb, db/migrate, or when
  tempted to patch schema.rb directly after a failed dump.
---

# Rails schema via migrations only

## Hard rule

**Never update `db/schema.rb` directly.** Do not use the editor, `Write`, `StrReplace`, or patches on `db/schema.rb`.

Schema updates happen **only** by running migrations (Docker `web` service), which let Rails dump the schema.

## Required workflow

1. Add or change a migration under `db/migrate/` (new file if the previous one already ran).
2. Apply it in Docker, using the project's Makefile target when it has one
   (`make migrate`, see `AGENTS.md`), otherwise:
   - `docker compose exec web bin/rails db:migrate`
   - For tests when needed: `docker compose exec web bin/rails db:migrate RAILS_ENV=test`
   - Check it is reversible when the rule asks: `db:rollback` then `db:migrate`
3. Inspect `git diff db/schema.rb` — it must come from that migrate/dump.
4. Commit the migration **and** the migrate-generated `db/schema.rb` together
   (the committing skill does this — this skill never commits on its own).

## Do not

- Manually insert columns, indexes, or bump `version:` in `db/schema.rb`
- Reconstruct `schema.rb` with scripts/`python`/`sed` as a substitute for migrate
- Edit an already-ran migration and hand-sync schema — create a **new** migration instead

## If migrate dumps unrelated noise

Solid Queue (and similar) may share the primary DB; a dump can add tables not previously committed.

- Do **not** invent schema content by hand as a workaround.
- Ask the user, or discard only **unrelated** dump hunks while keeping the lines Rails generated for **your** migration.
- When unsure, stop and ask before committing a noisy `schema.rb`.

## Related

- Project rule: `.cursor/rules/migrations.mdc`
- CLI must run inside Docker (`AGENTS.md`)
