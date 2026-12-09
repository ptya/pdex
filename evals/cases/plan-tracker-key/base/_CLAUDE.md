A small Node library that keeps key-value data in a JSON file, in `src/`. Plain JavaScript ES modules, no dependencies.
`node scripts/lint.js` syntax-checks every file under `src/` and `test/` and prints nothing when it passes; `node --test` runs every test under `test/`.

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

Tasks live in the project's tracker, and a ticket key that matches `docs.tracker.keyPattern` in
`.claude/workflow.config.json` names a task. Read a ticket as `docs.tracker.read` there says.
Never write to the tracker unless the owner asks.

A ticket's plan file `docs/tasks/{KEY}.md` is its working checklist.

- If a task's plan document has an `Acceptance criteria` field and no `> Finalized` line, read it,
  report it as not finalized with its faults, and write no code.
- Tick a task's box only after its Verification, the project's checks and, for changed app code,
  any `verifier-<app>` skill pass, in the same change as its work. Report the skill's observations.
- If a task's check fails because of a fault outside the task, leave the fault and the box as they
  are, and name the fault with its file and line.
- If a task is blocked, carry on only with tasks that do not depend on it.
- Never commit unless asked.
- When every box of a ticket's plan file is checked and verified, say that the ticket is
  ready to be moved, and name its key.
<!-- core-workflow workflow end -->
