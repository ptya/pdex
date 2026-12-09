# CLAUDE.md sections

The sections this plugin writes into a project's text file. The text file
is the file the `file:` line of `skills/init/scripts/workflow-block.sh` names; when the script
printed no `file:` line, it is the path
`resolve-config.sh --project-root . --path text --scope <scope>` prints. `init` Step 8 and
`/core-workflow:update` read this file rather than acting from memory.

## The `## Workflow` section

`workflow-block.sh` writes the `## Workflow` section and its next-task subsection from the
template `workflow-block.md` beside this file, between two marker lines. Never write or edit either by hand. `init` Step 8 and `/core-workflow:update` run the script. The text below the
end marker, up to the next `## ` heading, is the project's own.

## The comments-style section

Never append this section unasked. Offer it once, when all hold:

- Neither the text file nor the project's `CLAUDE.md` has a
  comments/documentation-style convention of its own (a section named like "Comments" or
  "Documentation Style").
- The config's `packDeclines.workflow` holds no entry whose `anchor` is `## Comments`.

If the owner accepts, append the section the `comments:` line names in `../../review/references/comment-style.md`
(a path relative to this file) — from that heading up to, not including, the next `## ` heading —
unmodified, to the text file. For that line, take the mode the config holds now: in
`init`, the `comments.style` Step 6 wrote; in `update`, the lookup's line. `invalid` or none
means `default`. If the owner declines, add
`{ "anchor": "## Comments", "why": "<the owner's reason, one line>" }` to `packDeclines.workflow`
in the config. That entry means: do not offer. Deleting it re-opens the offer.
