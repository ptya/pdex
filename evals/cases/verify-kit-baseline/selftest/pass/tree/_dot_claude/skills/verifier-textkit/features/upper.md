# upper

## How a user reaches it

- The command `node bin/textkit.js upper <word>...`, run from the repository root.

## Driving it

Preconditions: Doctor passes.

1. Upper-case two words: run `node bin/textkit.js upper hello world`. Stdout is `HELLO WORLD` and the exit code is 0.

## Proof

- Stdout is exactly `HELLO WORLD`, stderr is empty and the exit code is `0`.
- `upper` stores nothing, so there is no second view to cross-check.

## Gotchas

- `upper` with no words prints the usage line to stderr and exits 2.
