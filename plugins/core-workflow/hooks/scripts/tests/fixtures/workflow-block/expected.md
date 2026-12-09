<!-- core-workflow workflow begin v1.2.3: managed, overwritten by init and update; put your own text below the end marker -->
## Workflow

This project uses the core-workflow plugin. If it is not installed in your session, skip this
section.

Describe a feature to plan, report a bug, ask for a review of your changes, or ask to commit, and
the right skill runs itself. If a "Picking up the next task" part follows, its rules apply when you
ask for the next task. Config: `.claude/workflow.config.json`. Active stacks: svelte5, zero.

The `/core-workflow:<name>` forms exist only to force a specific skill instead of letting it be
auto-selected — you rarely need them. For reference, the skills are: `Zed`, `alpha`, `beta`, `aa`, `zz`. Run
`/core-workflow:update` after upgrading the plugin, or to add or drop a stack, and
`/core-workflow:init` to redo the whole interview.
<!-- core-workflow workflow end -->
<!-- core-workflow workflow begin v1.2.3: managed, overwritten by init and update; put your own text below the end marker -->
## Workflow

This project uses the core-workflow plugin. If it is not installed in your session, skip this
section.

Describe a feature to plan, report a bug, ask for a review of your changes, or ask to commit, and
the right skill runs itself. If a "Picking up the next task" part follows, its rules apply when you
ask for the next task. Config: `.claude/workflow.config.json`. Active stacks: svelte5, zero.

The `/core-workflow:<name>` forms exist only to force a specific skill instead of letting it be
auto-selected — you rarely need them. For reference, the skills are: `Zed`, `alpha`, `beta`, `aa`, `zz`. Run
`/core-workflow:update` after upgrading the plugin, or to add or drop a stack, and
`/core-workflow:init` to redo the whole interview.

### Picking up the next task

`docs/tasks/index.md` tracks progress with checkboxes — `[x]`
done and verified, `[ ]` not yet. The next task is the first `[ ]` item in the first incomplete phase,
in the order they appear in that file (never pulling a later or backlog item forward). When several items there can start,
propose the one that, done first, makes the others easier, and ask before you start it in place
of the first. A phase is
done only when all its boxes are checked and its acceptance criterion holds. Refer to a
phase by its name, never by its number or its place in the order.

- If a task's plan document has an `Acceptance criteria` field and no `> Finalized` line, read it,
  report it as not finalized with its faults, and write no code.
- Tick a task's box only after its Verification, the project's checks and, for changed app code,
  any `verifier-<app>` skill pass, in the same change as its work. Report the skill's observations.
- If a task's check fails because of a fault outside the task, leave the fault and the box as they
  are, and name the fault with its file and line.
- If a task is blocked, carry on only with tasks that do not depend on it.
- Never commit unless asked.
<!-- core-workflow workflow end -->
