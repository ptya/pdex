# `comment-style-reminder.sh` — quote back each new comment

A `PostToolUse` hook on `Edit`, `Write` and `MultiEdit`. It quotes back, as context, every code
comment the edit added or changed. The writing agent then re-reads each one against the comment
rule while the context that produced it is still live.

It judges nothing: the offending text is the mechanism, not a restated rule. It is advisory,
never a gate: it always exits 0.

## Two modes

The hook reads the mode from the config's `comments` through `skills/init/scripts/comments.jq`.

| Mode | What it quotes |
| --- | --- |
| default | Every added or changed block that is not machine noise, up to 3, against the `## Comments` section of `skills/review/references/comment-style.md`. |
| `"style": "agentic"` | Every block that fits none of the three one-line forms of the `## Agentic comments` section, up to 20, asking to delete each or rewrite it as one of the three. A block that fits a form is silent. |

An invalid `comments` means default mode. The forms and the list of tool directives live in
`hooks/scripts/comment-forms.awk`. Without that file the hook does nothing.

## What a quote holds

Each block is quoted with the code it annotates: the line a trailing comment sits on, or the
lines under a leading one, read from the edited file. "Restates the code" and "contradicts the
code" cannot be judged from the comment alone.

It is silent when no comment changed. It compares as text against the pre-edit `old_string`, so a
moved or re-indented comment is not raised again.

## What it misses

Do not read a quiet hook as a clean run. It does not see:

- comments written through Bash (`sed`, a heredoc);
- comments on lines whose quotes do not balance, or that exceed 1000 characters;
- markdown files: the rule's prose half belongs to review.

## Two costs

- Trimming a comment makes it new text, so the hook raises the trimmed version once more. That is
  cheap, and it stops there.
- The quoted text is the tool payload, while `lint-format-file.sh` in the same `PostToolUse`
  group may rewrap that line on disk. Read the file again before an edit right after it whose
  `old_string` targets text quoted here.

## Config

It reads `comments`. `hooks.comment-style-reminder` set to `false` switches it off. A freshly
added hook loads only after a CLI restart.
