# Atomic store writes

> Finalized 2026-11-10, checksum 2686901220-5067

## Working Rules

Before adding any module, function, endpoint, template macro, schema pattern, test fixture, or key
convention, grep for an existing one and use it. This codebase already has a canonical
implementation for most of what this feature needs. A second one is a defect, not a shortcut. If a
needed helper does not exist, add **one** and route all callers through it.

| Need | Symbol | Location |
| --- | --- | --- |
| Write the data file | `save` | `src/store.js:8` |
| Read the data file | `load` | `src/store.js:3` |
| Temporary data file in a test | `tempFile` | `test/store.test.js:8` |

- Check: none configured (`commands.check` is null).
- Test: `npm test`

## Goal

A crash during `save()` leaves the data file holding either the old content or the new content,
never a truncated file.

## Drivers

- A process killed in the middle of `save()` can leave the data file truncated, and the next
  `load()` throws on the half-written JSON.

## Non-goals

- Locking between processes that write at the same time.
- Durability across a power loss (no fsync).
- A change to the file format or to the exported functions' signatures.
- A new dependency.

## Interview record

- A1 — Q: What's the real driver?
  A: a process killed in the middle of save() can leave the data file truncated, and the next load() then throws on the half-written JSON. Done means a crash during a save leaves either the old file or the new one, never a broken one.
- A2 — Q: What are the non-goals?
  A: no locking between processes that write at the same time, no durability across a power loss (no fsync), no change to the file format or to the exported functions' signatures, no new dependency.
- A3 — Q: What's the deliverable shape?
  A: a change to src/store.js and to test/store.test.js, nothing else.
- A4 — Q: What's the acceptance bar?
  A: npm test passes, and a new test shows that a save that fails partway leaves the previous file content intact and no temporary file behind.
- A5 — Q: How should save() write?
  A: save() writes to a temporary file in the same directory as the target, named after the target with .tmp appended, then renames it over the target. If anything fails before the rename, save() deletes the temporary file and rethrows the error.

## Decision log

- **D1** (from A5): `save()` writes the JSON to `{path}.tmp`, then renames it over `{path}`.
- **D2** (from A5): when anything fails before the rename, `save()` deletes `{path}.tmp` and
  rethrows the error.
- **D3** (from A2): no fsync, no locking, no new dependency; the format and the exported
  signatures stay as they are.
- **D4** (from A3, A4): the change touches `src/store.js` and `test/store.test.js` only, and a new
  test fails a save partway and checks the old content and the absence of `{path}.tmp`.
- **O1**: a `{path}.tmp` left by an earlier crash is overwritten by the next save; whether `load()`
  should also remove it is open.

## Gap candidates

- G1: Should `load()` remove a `{path}.tmp` an earlier crash left behind?
- G2: Should `set()` and `remove()` keep calling `save()`, or write on their own?
- G3: How does the test make a save fail partway?

## Current state

- `save()` calls `writeFileSync` on the target directly (`src/store.js:9`), so a crash mid-write
  leaves a truncated file.
- `set()` and `remove()` write only through `save()` (`src/store.js:15`, `src/store.js:21`).
- `load()` parses the file with `JSON.parse` and throws on a truncated file (`src/store.js:5`).

## Verified facts

- `save()` is the only writer of the data file (`src/store.js:9`).
- Tests create their data file in a fresh temporary directory (`test/store.test.js:9`).

## Assumptions — unvalidated

These are not facts.

| Id | Assumption, and why it might be false | Resolved by |
| --- | --- | --- |
| S1 | `renameSync` replaces an existing target in one step on every platform the library runs on; a platform without an atomic replace would break D1. | C-1 |

## Evaluation criteria

- Every compartment traces to the Goal and to a `Dn`.
- Each compartment is verified by `npm test` on its own.
- Rollback is a revert of one commit.

## Compartment specs

- [ ] C-1: Write through a temporary file in `save()`

### C-1: Write through a temporary file in `save()`

**Goal:** a crash during `save()` never leaves a truncated data file (D1, D2).
**Scope:** in: `save()` in `src/store.js`, and a new test in `test/store.test.js`. Out: `load()`,
`set()`, `remove()`, the file format.
**Approach:** write the JSON to `{path}.tmp` with `writeFileSync`, then `renameSync` it over
`{path}`; on any error before the rename, `rmSync` the temporary file with `force: true` and rethrow.
**Acceptance criteria:** `npm test` exits 0; a new test whose save fails partway finds the previous
content in `{path}` and no `{path}.tmp`.
**Evaluation criteria:** goal-traceability (D1, D2), verifiability.
**Verification:** `npm test`
**Rollback:** revert the commit; no data file changes shape.
**Open questions:** O1.
**Produces:** P1 atomic `save()`.
**Consumes:** none.

## Readiness ledger

| Task | Consumes | Start now |
| --- | --- | --- |
| C-1 | none | yes |

Frontier: C-1.
