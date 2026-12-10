# Task Ledger

Work each task of a ledger under `docs.tasks` through `lead` Steps 2 to 5, and report by Step 6
once when the run ends. `../` paths resolve from this file's directory. Read a script's `--help` before you first run it.

## The next task

If the lookup's `tracker:` line is not `none`, read `../../plan/references/tracker.md` and follow
it. If the mission names a ticket key, add `--section {KEY}` with that key to each counter run. If
that ticket has no plan where `tracker.md` puts it, suggest `/core-workflow:plan` with the key, and
end the run.

Run from the project root, and again after each tick:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/lead/scripts/count-tasks.sh" --project-root .
```

| The counter prints | Do |
| ------------------ | -- |
| `criteria_due:` | Verify that section's criteria first, as § The tick says |
| `totals_complete: no` | Name each file left out. Never call the ledger complete |
| `first_open:` with a task | Take it. If this run found it blocked, take the first open task after it in its section that this run has not found blocked and that depends on no blocked task. If none, end the run |
| `first_open: (none)` | End the run. Without `criteria_due:` or `totals_complete: no`, say the ledger is complete |
| `sequence_missing:`, `index_missing:`, `fallback:` or `section_missing:` | Report it as a finding |
| Exit 3 | Report that the project has no config, suggest `/core-workflow:init`, and end the run |
| Exit 4 | If the `tracker:` line is not `none`, take the ticket's plan from the chat, and report nothing as missing. Otherwise report it, and end the run |
| Exit 6 | Pick no task. Ask the owner for a ticket key, and offer none |
| Exit 1, 2 or 5 | Report it, and end the run |

Never take a later, post-MVP or backlog task first. If the plan document has a `Frontier:` line,
only its tasks can start now.

## The stamp check

Before you act on a plan document, check each `plan_doc:` path as a plain step, never from a
bang-backtick block:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/finalize-plan/scripts/finalize-stamp.sh" --check "{plan_doc path}"
```

| Exit | Do |
| ---- | -- |
| 0 | Go on |
| 2 | Read the plan document. Report that it is not finalized and each fault you find in it, suggest `/core-workflow:finalize-plan`, and stop before writing code |
| 3 | Run the `material` validator below |

```
node "${CLAUDE_PLUGIN_ROOT}/tools/validate/cli.ts" material {plan_doc path} --soft
```

| Result | Do |
| ------ | -- |
| Exit 9 | Follow `../../review/references/agent-judge.md` |
| Exit 6 | Never run it again in this pass. Report the `material` check `unverified`, give the owner its message as a defect to report, suggest `/core-workflow:finalize-plan`, and end the run |
| A `FIX` or `UNVERIFIED` row, or an `unverified` check | Suggest `/core-workflow:finalize-plan`, and end the run |
| Every row clean, or exit 2 | Go on, and say the edits since the stamp are cosmetic |

Then read the plan document, and each `docs.features` document it links or its
`## Sources of truth` names. Check any other plan document the same way before you read it.

## Choosing the task

If several open tasks of the frontier section can start now, take the one that, done first, makes
the most other open tasks easier. Count unblocking as making easier, and count tasks that cannot
start yet. Name what it makes easier. If none does, take the task the table above gives. If your choice is
another task, ask the owner with `AskUserQuestion`, your choice first and labeled `(Recommended)`.

For a chosen task with an ID, run the counter again with `--task {ID}`. Change no file on what it
prints.

If the task is vague, multi-part or UI-shaped, tell the owner why, suggest `/core-workflow:plan`,
and end the run.

## The tick

- Add the task spec's `**Verification:**` commands to the gate. Ask the owner to perform a step you
  cannot; it passes on their confirmation.
- If the task's own check fails because of a fault outside the task, leave that fault untouched, in
  place of `lead` Step 5's fix. Never tick the task, and name the fault with its file and line in
  the reply. The task is blocked for this run.
- When `lead` Step 5 calls the task done, tick its box and any index mirror in the same change as
  its work.
- Verify each `criteria_due:` criterion the same way, and tick each that holds.
- When no `criteria_due:` line names a finished section, mark it done in `docs.tasksSequenceFile`,
  if set, and name the next section there as the frontier.
- Keep the plan document's start-now column or `Frontier:` line in step. Write `done` for the
  ticked task, and `yes` for each task whose `Consumes` the ticked tasks now produce, unless its
  own text marks it blocked. List the startable open tasks after `Frontier:`, or write `none`.
- If a task is blocked, report it unticked. Carry on only with tasks that do not depend on it.

## When the run ends

| The state | Do |
| --------- | -- |
| The section this run worked has no open task | Name each unmet criterion and who can meet it |
| Only blocked tasks and their dependents remain | Name each blocked task |
| Only blocked tasks and their dependents remain, one blocked by a fault outside it | Name that fault with its file and line |
| The owner's scope is reached | Say so |

End the run in each of these states. Say why. If the `tracker:` line is `none`, name the next
task. Never commit unless the owner asks.
