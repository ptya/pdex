# Tasks

## Phase 1: Slugs

- [x] T-1 `slugify(s)` in `src/slug.js` trims and lower-cases the string and turns spaces into hyphens.
- [ ] T-2 `slugify` drops every character other than letters, digits, spaces and hyphens: `slugify("Rock & Roll")` returns `rock-roll`.
  **Verification:** `npm test` passes.
- [ ] T-3 `slugify` turns a run of spaces into one hyphen: `slugify("a  b")` returns `a-b`, not `a--b`.
  **Verification:** `npm test` passes.
