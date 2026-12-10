---
name: workspace-review
description: |-
  Review a change to THIS repo — the core-workflow plugin workspace — under the repo's own admissibility rule: the review unit is the contract pair rather than the diff, and every observation ends as admitted, routed, or dropped.
  TRIGGER when: reviewing changes in this repo — "review my changes", "review this change", "check the diff", "self-review", "review yourself", or before committing plugin work.
  DO NOT TRIGGER in a consuming project — this is dev-only for the plugin workspace itself. `/core-workflow:review` is the one that fans out to domain reviewer agents for application code; it has nothing to say about skills, packs, or hooks.
---

# Workspace Review

This repo's product is prose that other agents execute, so an ordinary code review here yields
unbounded wording findings and grows the very prompt it is reviewing. Every step below exists to make
the round terminate.

## Step 0: Load the rules — apply them, never restate them

Read these sections of `CONTRIBUTING.md` and follow them as written, not from memory and not from any
paraphrase in this file:

- **"Reviewing this repo: what counts as a finding"** — the three-part admissibility test and the
  routing table. This is the gate; nothing is reported without passing through it.
- **"Keeping `init` and `update` in agreement"** — the state grid and its columns.
- **"Before you start: the design invariants"** — the numbered list.
- **"A SKILL.md is a runtime prompt — rationale belongs here instead"** — where justification may live.

And `RUNTIME-PROSE.md` at the repo root: the standard new runtime prose is written to.

A rule you want to apply that isn't in one of those isn't a rule yet. Step 5 is how it becomes one.

## Step 1: Run the suite before reading anything

```
sh plugins/core-workflow/hooks/scripts/tests/run-all.sh
```

plus the `jq empty` checks from CONTRIBUTING's checklist. A failure is a defect, not a finding —
report it and stop reviewing until it is green.

**Anything the suite already covers is out of scope for the rest of this review.** Re-deriving a
covered class by reading prose is the loop itself.

## Step 1.5: Private names

Without `.claude/hooks/check-private-terms.sh`, skip this step:
`Names:` reads `not gathered — no local private-names check`.
Otherwise spawn one read-only agent on the judgment tier: "Gather the private terms as the header
of `.claude/hooks/check-private-terms.sh` says, its files by the Read tool; change and copy none.
Read `git diff --cached --text --no-textconv` whole, paths and binary file names included. Report each
added line or path that holds a term in any spelling, and each other name of a real person,
company, client, project, host or home folder: file, line, text." A hit is a defect: stop until it
is gone. Never approve a line.

## Step 2: Scope the unit — the pair, not the diff

`git status`, `git diff`, `git diff --cached`. Then, for each changed file, pull in the *unchanged*
file it holds a contract with. Every defect this repo has shipped lived in that relationship, which
diff review only samples:

| Changed | Also read |
| ------- | --------- |
| `skills/init/` | `skills/update/` — and walk the state grid in both directions |
| `skills/init/references/` | both readers: `init`'s step that loads it **and** `update`'s citation |
| `skills/init/stacks/<pack>.md` | `agents/reviewer-<pack>.md`, `references/config-schema.md`'s mapping table and example |
| any `SKILL.md` | both READMEs' skill tables, `skills/init/references/workflow-block.md`'s `## Workflow` template |
| `skills/init/references/slots/` | the consuming skill's Step 0.5 include and injection sentence |
| `hooks/scripts/` | `hooks/hooks.json`, that script's `.test.sh`, the plugin README's Hooks section |
| anything under `plugins/` | changelog `Unreleased` lines; version untouched |

## Step 3: Read as an executor, not a proofreader

Follow each skill in scope the way the agent that runs it will. At each instruction, name the file it
depends on and say what it does when that file is in each state the grid names. A finding here is
something only tracing execution reveals — reachability above all: **a repair whose detection step
never fires is unreachable and reads as correct.**

**Place new prose, don't just read it.** Where the diff adds a skill or grows one, classify each
added passage: unconditional step spine → the `SKILL.md` body; data or a procedure a second skill
also reads → `references/`, pulled in by an explicit read-instruction at the step that uses it;
deterministic mechanics → a script, on CONTRIBUTING's bundled-scripts terms. Misplacement is a routed finding. Never split a skill
that already fits the spec — loading unconditional instructions conditionally is a reliability
regression.

**Read a touched section whole, not as a hunk.** For every changed prose file, take each edited
paragraph and read the whole section it sits in: the paragraph must still say one thing, and the
section must still be true with that paragraph in it. A sentence right in the diff and wrong in its
section — a claim the rest no longer supports, a "closed set" naming a member the mechanism can't
see, an instruction the next sentence contradicts — is a finding against the section. The diff
cannot show it; only the whole can.

## Step 3.5: Run the changed step cold

Reading a skill shows what it says; running it shows what it does, and the admissibility test asks
for the second. For each plugin `SKILL.md` the diff touched, run the touched step once with a cold
agent: a fresh `general-purpose` subagent, never a fork, handed the skill's path and a project's
path and told to execute the steps literally and report what it did and would do next. Tell it
nothing of what changed or what answer is wanted; ask it to name every ambiguity it meets and to
resolve none by invention. Put `CLAUDE_PLUGIN_ROOT=<this repo>/plugins/core-workflow` in its brief:
nothing sets it outside a plugin run, and every script and validator path resolves through it.

The project is a throwaway outside the repo, built to the state the change addresses: a
`.claude/workflow.config.json` and the files that state needs. When the change moves a template,
add a control built from the previous template, so a difference has one cause. A real project only
when the user names it, and then read-only. One run per touched step and state; more only when the
first fails.

Judge the transcript, not the report: the commands it ran, the exit codes it met, where it stopped,
what it left on disk. A step it skipped, worked around, or completed against a state the skill says
to stop on is a Step 4 finding, and names its three parts by construction.

When the question is how often a step does something, or whether the change moves it, one run
cannot answer: run a case with `evals/run.sh` (CONTRIBUTING's "Run it before you believe it") and
admit nothing its result contradicts.

## Step 4: Admit, route, or drop — every observation gets a disposal

Run each observation through Step 0's admissibility test. Nothing floats. Report each as:

- **admitted** — naming the artifact, the state, and the wrong behavior, with a severity;
- **routed** — to an assertion, a grid cell, or a `CONTRIBUTING.md` note, saying which; or
- **dropped**.

**The dropped list is part of the output.** An observation you swallow silently returns as next
round's finding.

Do not find issues for issues' sake. "Nothing admissible" is a valid result and the expected one on a
small change.

## Step 5: The ratchet

Every admitted finding that is mechanically decidable ships as an **assertion in
`skills-invariants.test.sh`**, mutation-tested in both directions — not merely as a fix. One that
isn't decidable ships as a grid cell or a CONTRIBUTING note. A fix with neither is unfinished: the
class comes back next round.

## Step 6: Prose accounting

For each `SKILL.md` touched, report words before → after against its cap in the suite.

Growth is admissible only when the skill gained *instructions*. Rationale, justification, and
"this was a real bug" move to `CONTRIBUTING.md` — never deleted, and never accommodated by raising
the cap. A new skill without a cap entry fails the suite on purpose; pick its number deliberately.

Judge the growth mechanically rather than by reading. For each touched `SKILL.md` under `plugins/`
— this skill's own prose is exempt, as it is from the phrase ban — from the repo root after reading
`--help`:

```
node plugins/core-workflow/tools/validate/cli.ts narration {skill path}
```

Every `FIX` row is a sentence that explains rather than instructs: move it to `CONTRIBUTING.md`, or
keep it only where the skill must say the why to the user or needs it to pick between two paths —
and say which. A `DECIDE` row you judge yourself; exit 2 means the file has no prose. Report the
counts it printed and the count moved.

For each touched developer document — `CONTRIBUTING.md`, `README.md`,
`plugins/core-workflow/README.md`, `CLAUDE.md`, `RUNTIME-PROSE.md` — run the same way:

```
node plugins/core-workflow/tools/validate/cli.ts history {doc path}
```

Every `FIX` row recounts an event: restate it as the rule, reason or limit it produced, and leave
the event to the commit message. A `DECIDE` row you judge yourself. Report the counts.

When either validator exits 6 or 7, never run it again in this pass, and change no sentence on its
rows. Report that check not done. If it exited 7, name `--no-cache` as the owner's way to ask again;
if 6, give the owner its message as a defect to report.

## Step 7: Stop

**One round per change.** After fixes land, re-run Step 1 and re-walk Step 2's pairs — do *not*
re-read the edited prose hunting for new wording findings. That second read is the loop, and it has
never produced an admissible finding here.

Then, as your **last action of the round** — after the fixes and ratchets are in the tree — run
from the repository root:

```
sh .claude/hooks/review-stamp.sh write
```

If it exits with an error, report its message and that the round is not stamped.
Do not write the stamp by any other means.

## Output

    Suite: {pass | fail — with the failing assertion}
    Names: {none | n hits, each as file:line | not gathered — the reason}
    Unit: {changed files} + {pair files pulled in}
    Admitted: {n} — each as {severity} {artifact} / {state} / {wrong behavior}
    Routed: {n} — each with its destination (assertion | grid cell | CONTRIBUTING note)
    Dropped: {n} — one line each
    Ratchets: {assertions added, mutation-tested y/n}
    Prose: {skill: before → after / cap}, or "no SKILL.md touched"
    History: {doc: n checked, n FIX, n rewritten}, or "no developer document touched"
    Changelog line: {yes | no | not required — nothing under plugins/ changed}
    Stamp: {written | not stamped — the script's message}
