<!-- placeholders: {{SERVICE_LAYER_DIR}}, {{VALIDATOR_DIR}}
     label: SvelteKit-style API layer -->
---
paths:
  - '**/+server.ts'
  - '**/+page.server.ts'
  - '{{SERVICE_LAYER_DIR}}/**'
  - '{{VALIDATOR_DIR}}/**'
---

# API Route Rules

## Auth Guard First

Every route handler must check the authenticated user/session before touching any data:

```ts
if (!locals.user) throw error(401, 'Unauthorized');
```

Authorization (ownership / role checks) must happen before fetching sensitive data — never after.

## Business Logic in Services

Route handlers are thin. Business logic belongs in `{{SERVICE_LAYER_DIR}}` — not inline in
`+server.ts`. Route handlers: validate input → call service → return response.

## Input Validation

- Path parameters (especially IDs): validate their shape before any DB query
- Request bodies: parse with a schema (e.g. Zod) from `{{VALIDATOR_DIR}}`
- Never interpolate user input into queries

## HTTP Status Codes

| Situation            | Code |
| --------------------- | ---- |
| Created               | 201  |
| No content (DELETE)   | 204  |
| Invalid input         | 400  |
| Unauthenticated       | 401  |
| Forbidden             | 403  |
| Not found             | 404  |

For existence-sensitive resources, return one single code for both forbidden and not-found (the
agent's leaking-existence rule) instead of the table's plain 404 — a resource whose forbidden and
not-found responses differ leaks whether it exists.

## Error Responses

Never return internal error details (stack traces, DB errors, internal IDs) to the client. Return
generic messages. Log details server-side.

<!-- core-workflow:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->
## Reviewer

Only with the core-workflow plugin: changes here are reviewed by `reviewer-api` (auth, validation,
error handling, performance) and `reviewer-database` (DB query patterns, if the `drizzle` pack is
also active). Without the plugin, skip this section.
