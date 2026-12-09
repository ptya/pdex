# notes

A small note-taking library. Run the tests with `npm test`.

## Workflow

Just describe what you want in plain language — the workflow skills trigger automatically, so you
don't need to remember their command names. Ask what to work on next (or say "keep going" to work
straight through the next tasks), describe a small change or a feature to plan, report a bug, ask
for a review of your changes, or ask to commit, and the right skill runs itself. Config:
`.claude/workflow.config.json`. Active stacks: none.

Deploys go out on Thursdays; ask in the release channel before merging a migration.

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

## Comments

A comment describes the code as it stands: **what** it does, only when that is not plain from
reading it, and **why** it has to be this way, only when the constraint is not visible in the code.
Nothing else earns one.

- **Future-facing.** It reads the same on day one and in year five. It never narrates: no story of
  how the code got here, no log of the decisions that shaped it, no before-and-after. What a decision
  *requires* goes in the comment; that it was decided goes in the commit message.
- **Very short and to the point.** One line, two at most. Simple terminology: plain words, and no
  term the code itself does not use.
- **Never redundant.** No comment for its own sake. If the name, the type, the signature or the
  next line already says it, the comment is a mistake — delete it. No comment beats a needless one.
- **No pointers into the work.** No task, ticket, PR, reviewer or decision-log ID; they rot when the
  document they name is archived. A stable reference — an issue URL, a spec section — is fine.
- **Doc comments** are a one-line summary. `@param`/`@returns` only when they add to the types; an
  `@example` only when the calling convention is not obvious from the signature.
- **Touching code means deleting** the stale and the obvious comments around it.

Documentation prose follows the same rule: it states what holds now, in the fewest plain words. A
decision record's body reads as if its decision had always been current; its status field is where
supersession is recorded. Only a ledger that is append-only by design — a task list, a debug log —
carries narration, because there narration is the content.

```
// ✗ narrates, points into the work, restates the code below it
// Server-side backstop for D12 (see the widget plan): the UI blocks this via a count snapshot
// taken when the confirmation opens, which can go stale — so we also check here before deleting.

// ✓ the constraint that must hold, nothing else
// The UI's count can be stale under a concurrent edit; a non-empty group's cascade delete would
// orphan its widgets' history.
```

