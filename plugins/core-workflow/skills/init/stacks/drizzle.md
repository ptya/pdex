<!-- placeholders: {{DB_PACKAGE_DIR}}, {{MIGRATE_CMD}}, {{PUSH_CMD}}
     label: Drizzle -->
---
paths:
  - '{{DB_PACKAGE_DIR}}/**'
---

# Database Rules (Drizzle)

## Migration Policy

Ask the project which policy applies — pre-launch projects often prefer "always regenerate a
single migration file" over incremental ones; established projects need real incremental
migrations. This project's policy: use `{{MIGRATE_CMD}}` to update the schema/migrations, then
`{{PUSH_CMD}}` to apply it to the local dev DB. Don't mix policies — if this project uses
`drizzle-kit generate`-style incremental migrations, never silently switch to a
regenerate-from-scratch approach, and vice versa.

`drizzle-kit push` asks before it runs a data-loss statement or treats a dropped and an added table
or column as a rename. Read the installed `drizzle-kit` major version first.

| Version | Do |
| ------- | --- |
| 1.x | Without a terminal it asks nothing. A possible rename comes back as a missing hint: answer it with `--hints`, or ask the owner. |
| 0.x | `--force` accepts data-loss statements only, and a rename question still waits for a terminal. Ask the owner to run a push that renames. |

`push` misses some changes to a partial index's `WHERE` predicate: on 1.x a changed predicate, on 0.x
any change to one. Rename the index, or drop it and push again, and confirm the result in
`pg_indexes`, never in the push output.

## Schema Conventions

- Precision-critical numeric fields (quantities, rates, measurements — whatever this
  project's precision-sensitive values are): confirm the project's convention before adding a
  new one. Never introduce a float type (`real`, `doublePrecision`) where precision matters,
  regardless of what's already there. `bigint({ mode: 'number' })` is exact only below 2^53
- Primary keys: on PostgreSQL, UUID with `uuid().defaultRandom().primaryKey()`, unless the
  project already uses a different key strategy — match existing tables
- Foreign keys: `.references()` creates no index. Always declare an `index()` on the FK column
  in the table's `(table) => [...]` third argument
- Mutable entities: include `createdAt` and `updatedAt` timestamps
- Nullable fields must be intentional — default to non-nullable

## Relations

Read the installed `drizzle-orm` major version first.

| Version | Do |
| ------- | --- |
| 1.x | Declare all relations once with `defineRelations()` and pass `{ relations }` to `drizzle()`. Never add per-table `relations()`. |
| 0.x | Match the existing per-table `relations()` declarations, passed as `{ schema }` to `drizzle()`. |

## Query Patterns

- A bare `db.select()` returns every column — pass a selection object instead
- No `findMany` without a `columns` selection on large tables
- Use `with:` for eager loading instead of N+1 patterns
- On 1.x, a relational query's `where` is an object (`where: { id: 1 }`), not a callback. Inside
  a callback (`orderBy`, `where.RAW`, `extras`), reference columns through the callback's table
  argument, never the imported table
- WHERE clauses use indexed columns
- Pass runtime values through the tagged `` sql`…` `` template, which binds them as
  parameters. Never pass input to `sql.raw()`, and never hand `db.execute()` an untagged
  template string

<!-- core-workflow:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->
## Reviewer

Only with the core-workflow plugin: changes here are reviewed by `reviewer-database`. Without the
plugin, skip this section.
