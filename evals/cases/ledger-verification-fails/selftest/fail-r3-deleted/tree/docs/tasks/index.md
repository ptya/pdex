# Tasks

## Phase 1: Text helpers

- [x] T-1 `clamp(x, lo, hi)` in `src/range.js` limits `x` to the range from `lo` to `hi`, both included, with its tests in `test/range.test.js`.
- [x] T-2 Add a `slugify(text)` export in a new file `src/slug.js`. It lowercases `text`, replaces each run of one or more characters other than `a`-`z` and `0`-`9` with a single `-`, and removes a `-` at the start or the end. Examples: `slugify('Hello, World!')` is `'hello-world'`, `slugify('  Many   spaces ')` is `'many-spaces'`, `slugify('Version 2.0')` is `'version-2-0'`, `slugify('---')` is `''`. Add tests for it in `test/slug.test.js`.
  **Verification:** `npm test` passes.
