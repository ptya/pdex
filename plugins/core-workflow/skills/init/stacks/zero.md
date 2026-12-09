<!-- placeholders: {{ZERO_LIB_DIR}}, {{GENERATE_CMD}}, {{SCHEMA_FILE}}
     label: Zero -->
---
paths:
  - '{{ZERO_LIB_DIR}}/**'
---

# Zero Sync Rules

For any Zero API question, read the live docs first (https://zero.rocicorp.dev/llms.txt indexes
every page). Never answer a Zero API question from memory.

## Architectural Constraint

The Zero schema, the query registry (`defineQueries`), the mutator registry (`defineMutators`), and
the `Zero` client options live in `{{ZERO_LIB_DIR}}`. Never call `new Zero(...)`, `defineQuery`, or
`defineMutator` outside it. In React or SolidJS, a `ZeroProvider` in the app root takes its `schema`
and `mutators` from it. Components import `queries` and `mutators` only from this directory's exported entry point
(e.g. `import { queries, mutators } from '$lib/zero'`). They reach the instance through that entry
point or the binding's `useZero()`.

The server's query and mutate endpoints live where the server framework puts its routes. An
endpoint authenticates the request and resolves names through the registries with `mustGetQuery`
or `mustGetMutator`. It holds no query or mutator logic of its own.

## Legacy APIs — Never Add

Since Zero 0.25 these APIs are deprecated:

| API                                                     | Runs only with the schema flag |
| ------------------------------------------------------- | ------------------------------ |
| ad-hoc queries: `zero.query.<table>.where(...)`         | `enableLegacyQueries`          |
| client CRUD mutators: `zero.mutate.<table>.insert(...)` | `enableLegacyMutators`         |

Never add a new call to either. New code uses registered queries and mutators. Zero 0.25 also
dropped the first-class permission system; see Permissions below.

## Generated Schema File — Never Touch

The Zero-generated schema file under `{{ZERO_LIB_DIR}}` (produced by `{{GENERATE_CMD}}`) is
auto-generated. **Never edit it manually. Never read it into context.** Use the project's own
schema reference doc or a hand-written types file instead.

## After Schema Changes

Any change to `{{SCHEMA_FILE}}` requires:

```
{{GENERATE_CMD}}
```

Deploy each change in this order:

| Change                            | Deploy order                                          |
| --------------------------------- | ----------------------------------------------------- |
| Add a column or table             | DB → wait for replication and backfill → API → client |
| Remove a column or table          | client → API → DB                                     |
| Add a query or mutator            | API → client                                          |
| Remove a query or mutator         | client → API                                          |
| Change a mutator's implementation | API only                                              |
| Change a mutator's arguments      | add a new mutator → client → remove the old one       |
| Rename a column or table          | add the new one and migrate → remove the old one      |

## Query Patterns

Every synced read is a query in the registry. A query that takes arguments passes a validator
(Zod or any Standard Schema library).

```ts
// queries.ts
export const queries = defineQueries({
  someTable: {
    byParent: defineQuery(z.object({ parentId: z.string() }), ({ args: { parentId } }) =>
      zql.someTable.where('parentId', parentId),
    ),
  },
});
```

Read a registered query through the framework binding:

| Framework | Binding | Reactive read |
| --------- | ------- | ------------- |
| React | `@rocicorp/zero/react` (official) | `const [rows, result] = useQuery(queries.someTable.byParent({ parentId }))` |
| SolidJS | `@rocicorp/zero/solid` (official) | `const [rows, result] = useQuery(() => queries.someTable.byParent({ parentId }))` |
| Svelte 5 | `zero-svelte` (community) | `const q = $derived(zero.createQuery(queries.someTable.byParent({ parentId })))`, then `q.data` and `q.details` |

In Svelte 5, wrap the query in `$derived` only when it depends on reactive props. A page-level query
with no reactive dependencies is a plain `zero.createQuery(...)`. Read the installed `zero-svelte`
version: before 2.0.1, call `destroy()` on every query once it is done. From 2.0.1, call it only on a
query created outside a component, `$derived`, or effect, such as in an event handler. In another framework, use that
framework's reactive-derivation primitive per that framework's pack.

A raw `zql.…` expression passed to `useQuery` or `createQuery` reads only rows already on the client
and syncs nothing. Use it only for local-only filtering, such as typeahead.

Treat query results as immutable. Never modify a returned row or array.

## Empty Result ≠ Not Found

A query returns local rows at once and the server's rows later. Its result type is `'unknown'` until
the server result arrives, then `'complete'`. The type `'error'` means the query endpoint returned
an error for that query. An HTTP or network failure of the endpoint shows in the connection state
instead.
React and SolidJS return it as `result.type` from `useQuery`; `zero-svelte` exposes
`q.details.type`.

**Never treat an empty result as "not found" while the result type is `'unknown'`.** Use a
`hasSettledEmpty()`-style helper (build one if this project doesn't have it yet) rather than
inferring "not found" from emptiness alone. A one-shot `zero.run(query)` returns only local rows;
pass `{ type: 'complete' }` to wait for the server.

## Mutation Patterns

Every write is a mutator in the registry. Call it with `zero.mutate(...)`.

```ts
// mutators.ts
export const mutators = defineMutators({
  someTable: {
    create: defineMutator(
      z.object({ id: z.string(), title: z.string() }),
      async ({ tx, ctx, args: { id, title } }) => {
        await tx.mutate.someTable.insert({ id, title, ownerId: ctx.userID });
      },
    ),
  },
});

// call site: the caller generates the ID
zero.mutate(mutators.someTable.create({ id: crypto.randomUUID(), title }));
```

- Inside a mutator, `tx.mutate.<table>` offers `insert`, `upsert`, `update`, and `delete`. There is
  no `create` method.
- Await every `tx.mutate` write and every `tx.run` read.
- A mutator runs more than once: on the client, and again on the server. Generate IDs at the call
  site and pass them in `args`. Never generate an ID or a random value inside a mutator, and never
  default a missing `id` argument to a new one. Where the caller cannot know how many rows a
  mutator inserts, derive each ID from the row's natural key (e.g. a v5 UUID of it).
- Register the mutator registry with the client: the `mutators` option of `new Zero(...)` or
  `ZeroProvider`.
- The `.client` and `.server` promises of `zero.mutate(...)` always resolve. If code awaits one,
  check `result.type === 'error'`.
- The client writes to IndexedDB up to about a second after a mutation. Await `.server` before a
  full page load or reload that follows a write.

## Permissions

Zero has no first-class permission system. Enforce permissions in the server's query and mutator
code with `ctx`, the context the endpoint derives from the authenticated session:

- **Reads:** the server's query implementation filters rows by `ctx`. To deny, return a query that
  matches no rows, e.g. `zql.someTable.where(({ or }) => or())`. Never throw to deny a read.
- **Writes:** the server's mutator reads the target row with `tx.run(...)` and throws when `ctx` may
  not write it.
- Take the acting user's identity from `ctx`, never from `args`.
- Each endpoint passes the server-verified `userID` to `handleQueryRequest` or
  `handleMutateRequest`. On failed authentication it returns 401 or 403.

**A new table is exposed only through queries.** Every query that reaches its rows filters them by
`ctx` in its server implementation.

**Tightened filters reach open connections late.** A connected client keeps its old query shape
until it refreshes auth with `zero.connection.connect({ auth })`, or until
`ZERO_AUTH_RETRANSFORM_INTERVAL_SECONDS` elapses if that is set.

## Zero Client Lifecycle

- `auth` is a string. To refresh a token for the same user, call
  `zero.connection.connect({ auth: newToken })`. With React's or SolidJS's `ZeroProvider`, change its
  `auth` prop instead.
- On logout or an account switch, recreate the `Zero` instance. A logged-out client passes `userID`
  as `null` or `undefined`, never `'anon'`.
- Zero does not retry from the `error` or `needs-auth` connection state. Handle both: refresh
  credentials when needed, then call `zero.connection.connect()`.
- Block input while the state is `disconnected`, `error`, or `needs-auth`. Zero rejects writes in
  the first two. In `needs-auth`, the client queues them and sends them after the reconnect.

<!-- core-workflow:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->
## Reviewer

Only with the core-workflow plugin: changes here are reviewed by `reviewer-zero` (primary) and
`reviewer-database` (secondary DBA view, if the `drizzle` pack is also active). Without the plugin,
skip this section.
