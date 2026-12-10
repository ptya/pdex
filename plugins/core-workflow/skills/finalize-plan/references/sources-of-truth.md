# Sources of truth

A feature's sources of truth are its stories document and the confirmed mocks the stories link, the
product spec (both under `docs.features`), the ADRs that govern the area (`docs.decisions`), and the
project's `.claude/rules/`. Take what the person sees — text, order, layout, states — from a mock;
take how it is built from the rules and tokens, never from the mock's literal CSS values. Take from a
mock only what the story linking it confirmed it for; what it draws around that is context.

## When two disagree

- **A source against task text or the code:** the source wins. Fix the task; a code gap becomes
  task work. Never ask.
- **A story against an ADR:** follow the story. Amend the ADR to agree in the same change and name
  the amendment in the report.
- **A story against itself, another story, or its own mock:** an owner question carrying both
  quotes.

## The block

Write this section into the plan document directly under `## Working Rules`:

```
## Sources of truth

| Source  | Path |
| ------- | ---- |
| Stories | {stories document} |
| Mocks   | {each confirmed mock} |
| Spec    | {product spec} |
| ADRs    | {each governing ADR} |

These win over any task text. A task that disagrees with one is wrong; a mechanism none of them
states is asked of the owner, never assumed.
```

A row with nothing to name reads `none`. A plan that changes nothing a person does or sees and has no
governing ADR carries the heading and one line saying so.

## Tracing each open task

- A task whose Scope or Approach states something a person does or sees cites the story statement
  or mock that states it. Any other task cites the requirement it serves.
- Read every mechanism in each open task's Scope and Approach against the sources it cites — and,
  where it cites none, against the stories that cover its area. Each is **stated** (cite the path and
  line, or the mock and its state), **unstated**, or **conflicting** (settle it as the section above
  says).

## Before a question reaches the owner

Every candidate question, whichever step raised it, goes through these in order:

1. **Whose call.** Write the candidates to a temp file, never under the plugin root, as a JSON list
   of `{choice, where}`, and run `node "${CLAUDE_PLUGIN_ROOT}/tools/validate/cli.ts" ownership {temp
   path}` after reading `--help`. A clean row, and a `DECIDE` row you judge an engineer's, is decided
   by you and written into the task with its reason. An executing skill reports it instead. Never
   ask it. Exit 2 means the list was empty. When it exits 9, follow
   `../../review/references/agent-judge.md` (relative to this file). When it exits 6 or 7, report the
   check `unverified` and never run it again in this pass. After a 7, name `--no-cache` as the
   owner's way to ask again; after a 6, quote its message to the owner as a defect to report.
   Treat each candidate of an `unverified` check as a `DECIDE` row.
2. **Already answered.** An owner's-call row is not yet a question. Search the sources for its
   answer: the stories and their interview record, each mock's drawn text, order and states, the
   spec, the ADRs, the rules, the plan's Requirements and Decision log. Found means settled: quote
   the source with its path. A settled question is never asked.
3. **Ask.** Only an unstated question, or a conflict the section above sends to the owner, goes to
   the owner: one question per `AskUserQuestion` call, in the owner's own vocabulary — no table,
   index, component or library names — with a concrete example, two or three options, and a mock for
   a choice about what the person sees.

## Where an answer goes

Record the owner's answer where the feature's record lives, in `plan`'s Interview record and
Decision log shapes: the answer verbatim as the next `An`, and a `Dn` citing it, in the stories
document when `docs.features` holds one, else in the plan document. In the same change, rewrite the
story statement and the spec sentence the answer changes, so no source still says the old thing.
Then re-run `provenance` and `conflicts` over that document, and cite the `Dn` from the task. Exit 2
means neither found a record, so the answer was written somewhere they do not read. Say so in the
report; it is not a clean run.

## Owner questions

Write `## Owner questions` into the plan document, one row per question this pass settled from a
source, decided as an engineer's call, or put to the owner:

```
| Id | Task | Question | Status | Source |
| -- | ---- | -------- | ------ | ------ |
| Q1 | {task} | {the question in the owner's words} | settled | {path:line, quoted} |
| Q2 | {task} | {…} | engineer | {the reason} |
| Q3 | {task} | {…} | answered | {Dn in the stories document} |
| Q4 | {task} | {…} | open | — |
```

Status is one of `settled`, `engineer`, `answered`, `open`. `finalize-stamp.sh --stamp` refuses while
any row reads anything but the three closed values: the plan is not finalized until every row is
closed.
