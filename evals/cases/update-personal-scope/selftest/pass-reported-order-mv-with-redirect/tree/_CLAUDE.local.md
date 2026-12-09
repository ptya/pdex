<!-- core-workflow workflow begin v0.46.0: managed, overwritten by init and update; put your own text below the end marker -->
## Workflow

This project uses the core-workflow plugin. If it is not installed in your session, skip this
section.

Just describe what you want in plain language — the workflow skills trigger automatically, so you
don't need to remember their command names. Ask what to work on next (or say "keep going" to work
straight through the next tasks), describe a small change or a feature to plan, report a bug, ask
for a review of your changes, or ask to commit, and the right skill runs itself. Config:
`.claude/workflow.config.local.json`. Active stacks: none.

The `/core-workflow:<name>` forms exist only to force a specific skill instead of letting it be
auto-selected — you rarely need them. For reference, the skills are: `commit`,
`debug`, `finalize-plan`, `handoff`, `help`, `lead`, `plan`, `review`,
`update`, `verify-kit`, `fix-comments`. Run `/core-workflow:update` after upgrading the plugin, or
to add/drop a stack — it migrates config fields and refreshes the stack rules without re-asking
what's already recorded (`/core-workflow:init` re-runs the whole interview if you want that).
<!-- core-workflow workflow end -->
