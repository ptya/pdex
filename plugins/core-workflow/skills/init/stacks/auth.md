<!-- placeholders: {{AUTH_PATHS}} — one or more YAML list items (glob patterns), covering
     wherever this project's auth/session/OAuth code lives. The content below (checklist,
     cookie settings, OAuth order) is framework-agnostic; only the paths are project-specific.
     Ask what login/session/OAuth code looks like in this project rather than assuming a
     framework's convention — e.g. SvelteKit: 'src/routes/auth/**' + 'src/hooks.server.ts';
     Express: wherever its auth middleware/routes live; etc.
     label: auth -->
---
paths:
{{AUTH_PATHS}}
---

# Auth Rules

## Cookie Settings (Non-negotiable)

```ts
{
  httpOnly: true,
  secure: true,       // HTTPS only in production
  sameSite: 'lax',
  maxAge: 60 * 60 * 24 * 30  // 30 days, or whatever this project's session lifetime is
}
```

Cross-site or embedded delivery (a widget, a native companion app) is the documented exception —
`sameSite: 'none'` plus `Secure`, stated in the project's own auth rules.

## OAuth Flow Order

1. Generate a `state` parameter and store it in a cookie
2. Redirect to the provider with `state`
3. On callback: **verify `state` matches the cookie value FIRST** before any code exchange
4. Clear the `state` cookie after verification
5. Exchange the code for a token
6. Fetch user info
7. Create/update the user and session

## Session Invalidation

Logout must invalidate the server-side session record in the DB (or session store), not just
delete the cookie. A deleted cookie without server-side invalidation leaves the session valid for
anyone who captured it.

## Error Messages

Use the same error message for "user not found" and "wrong credentials" — never reveal whether an
account exists.

## Never Log

- Passwords
- Session tokens
- OAuth access/refresh tokens

<!-- core-workflow:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->
## Reviewer

Only with the core-workflow plugin: changes here are reviewed by `reviewer-auth` (primary) and
`reviewer-api` (general server patterns, if this project also has the `sveltekit-api` pack active).
Without the plugin, skip this section.
