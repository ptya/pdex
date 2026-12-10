---
description: |-
  Shorthand prompt: fix the comments in question until every claim they make is true of the code they describe.
  TRIGGER when: user says "fix the comments", "fix these comments", "make the comments truthful", "correct the comments", or asks for comment findings from a review to be fixed.
  DO NOT TRIGGER when: the code itself is wrong (use debug), or findings are to be reported, not fixed (use review).
argument-hint: '[what to fix]'
---

Run `sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .`, `--help` first, and read its `comments:` line. `invalid` or no line means `default`.

Fix the comments in question. When touching a comment, re-read it in full along with the code it describes, check every claim against that code, and if any claim is incorrect, rewrite it and check again — repeat until every claim is true. Read the section the `comments:` line names in `${CLAUDE_PLUGIN_ROOT}/skills/review/references/comment-style.md` first and hold every comment to it.

$ARGUMENTS
