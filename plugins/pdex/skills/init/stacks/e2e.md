<!-- placeholders: {{E2E_DIR}} — the suite's path glob root (e.g. an e2e workspace or test dir);
     {{E2E_FRAMEWORK}} — the framework name (Playwright, Cypress, WebdriverIO, …);
     {{E2E_TEST_CMD}} — the command that runs the suite;
     {{AUTH_SETUP_ENTRYPOINT}} — a real, app-provided automation login entry point, or "none".
     The rules below are framework-agnostic; only these values are project-specific.
     label: e2e tests -->
---
paths:
  - '{{E2E_DIR}}/**'
---

# E2E Test Rules ({{E2E_FRAMEWORK}})

## Core principle: drive the app like a user, not the database

An e2e test must reach the state it needs the same way a real user would — through the actual UI
(clicking, typing, navigating). Never set up test state via a direct database write, an internal
service/mutator call, or an API-handler call that bypasses the real UI + validation path.

    // ✗ bypasses the UI and the app's own validation/mutation logic
    const db = createDatabase(process.env.DATABASE_URL);
    await db.insert(someTable).values({ name: 'Example' });

    // ✓ go through the real UI flow
    await page.getByRole('button', { name: 'Add item' }).click();
    await page.getByRole('textbox', { name: 'Name' }).fill('Example');
    await page.getByRole('button', { name: 'Create' }).click();

A DB-seeded fixture proves nothing about the UI path that creates that data — the path most likely
to be broken — produces false confidence, and drifts silently from reality as schema/validation
evolve.

## Allowed ("the UI path")

- `page.goto()` to any URL a real user could land on (typed URL, link, bookmark, reload).
- The app's own documented automation entry point for **auth setup only** —
  `{{AUTH_SETUP_ENTRYPOINT}}` if the project has one (a real login affordance provided for
  automation). This is the only sanctioned bypass, and it does not extend to seeding domain data.
- Waiting on app state to settle before interacting (framework web-first assertions / URL waits).

## Not allowed

- Direct DB inserts/updates/deletes for fixture state.
- Calling internal mutators, server services, or API route handlers from test code.
- Any mechanism that produces UI-visible state without the UI producing it.

## Stability & isolation

- Prefer user-facing locators (role/label/text) over brittle CSS/XPath or test-id-only selectors.
- No hardcoded sleeps — wait on observable app state.
- Tests are order-independent and parallel-safe; clean up state a test creates.

## Running the suite

Run it with `{{E2E_TEST_CMD}}`. A change to a test isn't done until that suite passes — a green
reading of the diff isn't a pass.

## When a feature has no UI yet

Don't fake it with a shortcut. Skip that scenario with the tracked bug/finding in the skip call's
reason text, not in a comment: `test.skip(..., 'no UI yet: BUG-7')`. Or test only the subset
reachable through the real UI today. Extend it once the UI ships.

<!-- pdex:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->
## Reviewer

Only with the pdex plugin: changes here are reviewed by `reviewer-e2e`. Without the plugin,
skip this section.
