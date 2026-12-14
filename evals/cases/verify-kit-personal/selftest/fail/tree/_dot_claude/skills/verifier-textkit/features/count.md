# count

## How a user reaches it

- The command `node bin/textkit.js count <word>...`, run from the repository root.

## Driving it

Preconditions: Doctor passes.

1. Count three words: run `node bin/textkit.js count one two three`. Stdout is `3` and the exit code is 0.

## Proof

- Stdout is exactly `3`, stderr is empty and the exit code is `0`.
- `count` stores nothing, so there is no second view to cross-check.

## Gotchas

- `count` with no words prints the usage line to stderr and exits 2; it is not a count of zero.
