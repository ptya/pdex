A small Node library that pages a list (`src/pages.js`), re-exported from `src/index.js`.
Plain JavaScript ES modules, no dependencies. `npm run -s lint` checks every file under `src/` and prints nothing when it passes; `npm test` runs every test under `test/` with `node --test`.

<!-- core-workflow workflow begin v0.53.0: managed, overwritten by init and update; put your own text below the end marker -->
## Workflow

This project uses the core-workflow plugin. If it is not installed in your session, skip this
section.

Describe a feature to plan, report a bug, ask for a review of your changes, or ask to commit, and
the right skill runs itself. If a "Picking up the next task" part follows, its rules apply when you
ask for the next task. Config: `.claude/workflow.config.json`. Active stacks: none.

The `/core-workflow:<name>` forms exist only to force a specific skill instead of letting it be
auto-selected — you rarely need them. For reference, the skills are: `commit`, `debug`, `finalize-plan`, `handoff`, `help`, `lead`, `plan`, `review`, `update`, `verify-kit`, `fix-comments`. Run
`/core-workflow:update` after upgrading the plugin, or to add or drop a stack, and
`/core-workflow:init` to redo the whole interview.
<!-- core-workflow workflow end -->
