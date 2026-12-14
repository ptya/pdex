# `block-truncated-verify.sh` — keep a verification's exit code visible

A `PreToolUse` hook on `Bash`. It blocks a shell composition that would mask a verification
command's real exit code, such as `pnpm check | tail`. It only inspects the shape of the command
string and never runs anything itself.

## Three views of the command

The hook builds three views of the command string:

1. Heredoc bodies stripped. A body is data being written, not syntax. The strip is quote-aware, so
   a `<<WORD` mentioned in prose cannot blind it to later lines.
2. Quoted metacharacters neutralized, for the shape checks.
3. Quoted regions, path-like and option tokens, and the arguments of a lookup (`command -v tsc`,
   `which tsc`) dropped, for deciding whether a verification command is being run at all.

A shell comment counts as data in every view, so neither a keyword nor a `>` inside one changes
the verdict.

## What counts as a verification command

- A keyword counts only as the program itself, or as an argument of a listed runner (`pnpm`,
  `npm`, `yarn`, `npx`, `make`, `cargo`, `go`, `python`, `uv`, `poetry`, `pipenv` and a few
  more). So `pnpm check | tail` and `python manage.py test | tail` are blocked, while
  `grep -rn test src | head` runs.
- A runner missing from that list (`dotnet test`) is not gated.
- The third view lets `sh tests/x-check.test.sh | tail`, `grep -rn "check" . | grep -v x` and
  `git log --format=%B | head` run. The trade-off: anything named by path or by flag is not
  gated. That covers a script whose file name contains a keyword, `./node_modules/.bin/vitest`
  and `node --test`.
- A command run with `--write` or `--fix` writes files and runs no verification, so
  `npx eslint --fix src | tail` runs.
- The summarizer's `classify` holds the same list and the same view.
  [`verify-parity.test.sh`](https://github.com/ptya/pdex/blob/dev/plugins/pdex/hooks/scripts/tests/verify-parity.test.sh)
  fails the suite the moment the two disagree on any of its fixture commands.

## What counts as masking

- A redirect counts only on the command it is written on, or on a group that contains it. So
  `printf x > f && tsc -p f` runs, and so does writing a config with `cat > f <<EOF` before
  checking with it.
- A pipe through `tail`, `head`, `sed -n`, `awk` or `grep` counts the same way, so
  `pnpm check && grep x log | tail` runs.
- A redirect lets a run through only when every one of its targets is `/dev/null`.

## Quiet checks

For any command, it also blocks a line that ends in a quiet check: `grep -q`, `rg -q`, `test`,
`[ … ]`, `git diff --quiet`. The harness shows a nonzero exit from these as a silent success.
Appending `&& echo pass` makes both outcomes visible.

## Config

It reads no config field but its switch, `hooks.block-truncated-verify`.
