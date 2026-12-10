## Workflow

This project uses the core-workflow plugin. If it is not installed in your session, skip this
section.

Describe a feature to plan, report a bug, ask for a review of your changes, or ask to commit, and
the right skill runs itself. If a "Picking up the next task" part follows, its rules apply when you
ask for the next task. Config: `{config}`. Active stacks: {list}.

The `/core-workflow:<name>` forms exist only to force a specific skill instead of letting it be
auto-selected — you rarely need them. For reference, the skills are: {skills}. Run
`/core-workflow:update` after upgrading the plugin, or to add or drop a stack, and
`/core-workflow:init` to redo the whole interview.
<!-- subsection: rendered only when docs.tasks is a non-empty string -->
### Picking up the next task

`{tasksIndexFile or the section files under docs.tasks}` tracks progress with checkboxes — `[x]`
done and verified, `[ ]` not yet. The next task is the first `[ ]` item in the first incomplete {section|phase},
{order} (never pulling a later or backlog item forward). When several items there can start,
propose the one that, done first, makes the others easier, and ask before you start it in place
of the first. A {section|phase} is
done only when all its boxes are checked and its acceptance criterion holds. Refer to a
{section|phase} by its name, never by its number or its place in the order.

<!-- bullets: also rendered after the plans line -->
- If a task's plan document has an `Acceptance criteria` field and no `> Finalized` line, read it,
  report it as not finalized with its faults, and write no code.
- Tick a task's box only after its Verification, the project's checks and, for changed app code,
  any `verifier-<app>` skill pass, in the same change as its work. Report the skill's observations.
- If a task's check fails because of a fault outside the task, leave the fault and the box as they
  are, and name the fault with its file and line.
- If a task is blocked, carry on only with tasks that do not depend on it.
- Never commit unless asked.
<!-- tracker: rendered in place of the subsection when docs.tracker is set -->
Tasks live in the project's tracker, and a ticket key that matches `docs.tracker.keyPattern` in
`{config}` names a task. Read a ticket as `docs.tracker.read` there says.
Never write to the tracker unless the owner asks.
<!-- plans: rendered with the tracker part only when docs.tasks is a non-empty string -->
A ticket's plan file `{docs.tasks}{KEY}.md` is its working checklist.
<!-- ready: rendered after the bullets that follow the plans line -->
- When every box of a ticket's plan file is checked and verified, say that the ticket is
  ready to be moved, and name its key.
