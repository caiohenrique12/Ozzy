---
name: schema-via-migrations
description: >-
  Enforces that the generated database schema file is never edited directly
  and changes only by running the project's migrations. Use when adding or
  changing tables, columns or indexes, creating migrations, touching the schema
  file, or when tempted to patch the schema by hand after a failed dump.
---

# Schema via migrations only

## Hard rule

**Never edit the database schema file directly.** That is the file the
migration tool generates (for example `db/schema.rb`, `db/structure.sql`, or a
schema snapshot). Do not change it with the editor, `Write`, `StrReplace`,
patches or scripts.

The schema changes **only** by running migrations, which regenerate the file.

## Required workflow

1. Add a migration with the project's migration tool (a new file if the
   previous one already ran).
2. Run it with the command documented in `AGENTS.md` or the `Makefile`
   (for example `make migrate`), inside the container when the project runs
   its CLI in a container. Also migrate the test database when the project needs it.
3. When the project's rules ask for it, check the migration is reversible
   (roll back, then migrate again).
4. Inspect `git diff` on the schema file: every change must come from that run.
5. Commit the migration **and** the generated schema file together (the
   committing skill does this; this skill never commits on its own).

## Do not

- Add columns, indexes or bump the schema version by hand
- Rebuild the schema file with scripts, `sed` or `python` instead of migrating
- Edit a migration that already ran and hand-sync the schema; create a **new**
  migration instead

## If the dump brings unrelated changes

Other components sharing the database can add tables to the dump that were
never committed.

- Do **not** invent schema content by hand as a workaround.
- Ask the user, or discard only the **unrelated** hunks while keeping what the
  tool generated for **your** migration.
- When unsure, stop and ask before committing a noisy schema file.

## Related

- The project's migration rule in `.cursor/rules/` and its `AGENTS.md`
