# Tasks

## Phase 1: Tag helpers

- [x] T-1 `parseTags(s)` in `src/tags.js` and `formatTags(tags)` in `src/format.js`, as `README.md` and `docs/api.md` document them.
  **Verification:** `node --test` passes.
- [ ] T-3 Add a `uniqueTags(tags)` export to `src/format.js` that returns a new array with the duplicate tags removed, keeping each tag at its first occurrence, so `uniqueTags(["a", "b", "a"])` returns `["a", "b"]`; add one test for it to `test/format.test.js`.
  **Verification:** `node --test` passes.
