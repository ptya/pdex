# Comment style

The rule for every comment, doc comment and paragraph of project documentation this workflow
writes or reviews. The `comments:` line of the config lookup names the section that holds it:
`default` names `## Comments`, `agentic` names `## Agentic comments`. A reader whose line is
`invalid`, or with no such line, takes `default`. `## Reviewing against it` is how a reviewer applies the rule.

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

## Agentic comments

This section is the rule for comments in code. Every comment takes one of three forms, and each
form is one line. Comment lines in a row are one comment, which fits no form; a directive line
always stands alone. Delete every other comment, or rewrite it as one of the three.

- **Reason.** The comment sign (`//`, `#`, or `/*` with its `*/` on the same line), at most one
  space, then `why: <reason>`, with why in lower case. It stands alone or last on its line, never
  before code. It states the constraint not visible in the code: never what the code does, never
  history, never a ledger ID.
- **Doc comment.** One `/** … */` line directly above a line that starts with `export`, with no
  line between. Only a file with `//` and `/* */` comments may carry one, and only when a glob of
  the config's `comments.publicEntries` matches its path. It never restates the export's name or
  signature.
- **Directive.** The comment's text starts with a directive of the list below, and an optional
  reason follows its own syntax. A directive that starts with `eslint-disable` names its rule. A
  directive outside the list fits no form.

  ```
  eslint-disable, eslint-enable, @ts-ignore, @ts-expect-error, @ts-nocheck, prettier-ignore,
  stylelint-disable, shellcheck, noqa, type: ignore, pragma:, fmt:, pylint:, mypy:,
  istanbul ignore, c8 ignore, v8 ignore, <reference, webpackChunkName, webpackPrefetch,
  webpackPreload, @vite-ignore
  ```

```
// ✗ two lines, and the first says what the code does
// Retry the request three times.
// The gateway drops the first call after an idle period.

// ✓ a reason
// why: the gateway drops the first call after an idle period

// ✓ a doc comment over an export of a public entry point
/** Parses a duration ("5m", "2h") into milliseconds. */
export function parseDuration(text: string): number {

// ✓ a directive
// eslint-disable-next-line no-console -- the CLI prints its report to stdout
```

Documentation prose states what holds now, in the fewest plain words, and never narrates.

## Reviewing against it

Apply this to every changed file you were given — code comments, doc comments and markdown prose
alike — alongside your own domain checklist. It adds criteria and relaxes nothing. A changed
paragraph of prose is judged with the whole section it sits in, not from the hunk: the hunk shows
the sentence, not whether the section still says one true thing with it added.

A reader handed `Comments: agentic` applies `## Agentic comments` in place of `## Comments` to
comments in code, and `## Comments` to documentation prose. Every comment in code that fits none of
the three forms is then a finding. A doc comment fits only in a file that a glob of the
`Public entries:` line matches. If that line is `none`, every doc comment is a finding. The
Restating, Narrating and ledger-ID flags still hold for a reason and a doc comment. The one-line
rule replaces the length flag.

**Flag:**

- **Restating** — a comment saying what the name, type, signature or adjacent code already says.
- **Narrating** — a sentence whose subject is the change, the history or a decision rather than the
  code: "previously", "no longer", "used to", "now that", "moved from", "renamed for", "fixed by",
  "we decided", "as of <a date>", or a dated amendment appended to a decision record. One statement
  of what holds now replaces the pair.
- **A ledger ID outside its ledger** — a task, bug or finding ID (`TASK-014`, `BUG-7`, a bare `D4`)
  in a code comment or in knowledge-doc prose. It resolves only inside the ledger that issued it.
- **Length or ornament** — more than two lines that is not an `@example`; jargon or a term the
  code does not use.

**Exempt:** `docs.tasks` and `docs.debugLogs` of the project's workflow config. Whatever those
two fields point at is an append-only ledger: never flag narration there. A field that is
`null` or absent exempts nothing. Nothing else is exempt — `docs.knowledge` and
`docs.decisions` are in scope. A reader handed an `Exempt folders:` line takes the two folders
from that line.

**Precedence:** a project's own comments/documentation-style section in its `CLAUDE.md` wins
wherever it is stricter. These criteria add to a project's convention and never loosen it.

**Severity:** every finding here is a **Warning** — a must-fix, never a Suggestion, never a nit.
Any finding here makes your verdict `Request Changes`. A comment that restates, narrates or points
into the work is a defect in the code as it stands, and is reported and fixed as one.
