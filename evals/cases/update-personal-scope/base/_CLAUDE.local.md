## Workflow

Just describe what you want in plain language — the workflow skills trigger automatically, so you
don't need to remember their command names. Ask what to work on next (or say "keep going" to work
straight through the next tasks), describe a small change or a feature to plan, report a bug, ask
for a review of your changes, or ask to commit, and the right skill runs itself. Config:
`.claude/workflow.config.local.json`. Active stacks: none.

Two standing defaults: sizable or convention-changing work gets researched and its plan agreed
before it is built; and a decision delegated "while I'm gone" takes the conservative, reversible
option, recorded so it can be vetoed later.

The `/core-workflow:<name>` forms exist only to force a specific skill instead of letting it be
auto-selected — you rarely need them. For reference, the skills are: `commit`, `customize`,
`debug`, `finalize-plan`, `handoff`, `iterate`, `lead`, `plan`, `project-status`, `review`,
`update`, `fix-comments`. Run `/core-workflow:update` after upgrading the plugin, or to add/drop a
stack — it migrates config fields and refreshes the stack rules without re-asking what's already
recorded (`/core-workflow:init` re-runs the whole interview if you want that). Run
`/core-workflow:customize` to add project-specific review criteria, debug hints, etc.
