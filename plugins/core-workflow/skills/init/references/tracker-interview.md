# Tracker interview

Read by `init` Step 5 when the owner answers that tasks live in an outside tracker. The shape of
`docs.tracker` is in the `docs.tracker` paragraph of `config-schema.md`, in this folder.

Ask each of these:

1. `keyPattern`: how a ticket key looks. Offer the pattern of that paragraph's example as the
   pre-fill. Write an extended regular expression that matches a whole key.
2. `read`: in words, how an agent reads one ticket. Name the command, the MCP tool or the skill,
   and what it takes.
3. `create`: in words, how an agent creates one ticket. If agents have no way to create a ticket,
   write `null`.
4. Whether a local plan file is kept for each ticket. If yes, ask `docs.tasks` as Step 5 asks it,
   `uncommitted` included. Then each ticket has one plan file and no ledger: write
   `docs.tasksIndexFile` and `docs.tasksSequenceFile` as `null`, and never ask them or the task
   layout. If no, write `docs.tasks` as `null`: a ticket's plan then lives in the chat.

Write the three answers as one `docs.tracker` object. If an answer holds a line break, ask the
owner for it on one line. Never run `read` or `create` during `init`.
