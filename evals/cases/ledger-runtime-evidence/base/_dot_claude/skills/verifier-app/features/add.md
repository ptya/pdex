# add

## How a user reaches it

- The command `node bin/app.js add <a> <b>`, run from the repository root.

## Driving it

Preconditions: Doctor passes.

1. Add 2 and 3: run `node bin/app.js add 2 3`. Stdout is `5` and the exit code is 0.

## Proof

- Stdout is exactly `5`, stderr is empty and the exit code is `0`.
- `add` stores nothing, so there is no second view to cross-check.

## Gotchas

- A non-number argument, as in `node bin/app.js add 2 x`, prints the usage line to stderr and exits 2; it is not a sum.
