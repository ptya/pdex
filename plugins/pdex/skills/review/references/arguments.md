# Arguments

`review` reads these flags from its ARGUMENTS. Free text that names a commit range, a worktree or a
report counts as the matching flag.

| Flag | Effect |
| ---- | ------ |
| `--worktree <dir>` | `<dir>` is the root. Run every git command with `git -C <dir>`, pass `--root <dir>` to both validators, and give reviewers absolute paths under it. Read nothing from any other checkout. |
| `--range <base>..<head>` | The change is `git diff <base>...<head>`, not the working tree. Step 1 lists its files with `--name-only`. |
| `--report [<dir>]` | Every report this skill returns, Step 2.5's included, goes to files, and only the summary below comes back. |

## `--worktree`

- Run Step 0's lookup with `--project-root <dir>` in place of `--project-root .`. Step 2's
  `--path rule` runs add to that command.
- Give each `Rule file:` line an absolute path: put `<dir>/` before a path the lookup prints relative.

## `--range`

- If `<head>` is not the commit the root has checked out, stop and ask for a worktree at `<head>`.
- Add one line to every reviewer's prompt: "Read each file's change with `git diff <base>...<head> -- <file>`, never `git diff HEAD`."
- Step 3.5 passes `--range <base>..<head>` to both validators.

## `--report`

If `<dir>` is absent, or lies inside the root's work tree, create one with `mktemp -d`. Write two
files there:

- `review.md`: the report Step 4 lays out, without the banner.
- `findings.json`: Step 3.5's findings file, one object per reported finding, with these fields:

| Field | Value |
| ----- | ----- |
| `id` | `C1`, `W1`, `S1`: severity letter, then order in the report |
| `severity` | `critical`, `warning` or `suggestion` |
| `scope` | `pre-existing` for a finding Step 3.5 tagged so, else `introduced` |
| `kind` | `comment-style`, else the reviewer's area |
| `file`, `line` | the What's location |
| `summary` | the headline |
| `fix` | the Fix |
| `reviewer` | the bare reviewer name, or `comments` for a validator row |

Hand back only this summary, with no banner:

    **Verdict** — Step 4's verdict line, by Step 4's rules.
    Critical <n> · Warnings <n> · Suggestions <n>
    ########### Critical ###########, then each Critical in full, as Step 4 lays it out
    One line per Warning outside comment-style: `<id> <file>:<line> — <six words at most>`
    Comment-style Warnings: one line per file, `<file> — <n>`
    Report: <dir>/review.md · Findings: <dir>/findings.json
    Review applied no fix. Act on a finding only under an instruction the owner gave you.

Every Critical stays in full. Count the words outside the Critical entries before you hand back. If
they pass 200, drop Warning lines from the end and add `+<n> more in the report`.
