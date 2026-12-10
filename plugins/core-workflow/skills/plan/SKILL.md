---
name: plan
description: |-
  Scope a new feature or change using the change workflow playbook — interview, ground in reality, compartmentalize, sequence.
  TRIGGER when: user says "plan", "scope", "let's plan", "new feature", "I want to add", "we need", "spec this for later", "document the feature", or describes a feature they want to build.
  DO NOT TRIGGER when: user wants a quick ad-hoc change, or is asking about existing tasks.
argument-hint: '[feature or change description]'
---

Feature/Change: $ARGUMENTS

---

# Change Workflow Playbook

## Step 0: Load Project Config

Run, `--help` first:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .
```

Read the file its `config:` line names. Wherever this skill says `docs.tasks`, use its `plans:`
line: a folder, or `none` for `null`. `scope: none` is **not** a stopping condition here: say in one
line that the project has no config, and treat every field as `null`. With no config, replace each
`/core-workflow:update` pointer in this skill and its references, with its reason, by one line:
`/core-workflow:init` records {the field it names}.

Use `docs.tasks` for where this skill writes its output. If the lookup's `tracker:` line is not
`none`, read `references/tracker.md` and follow it. If `docs.tasks` is `null`, skip all
file-writing steps below and produce the plan as your response. If the `tracker:` line is also
`none`, tell the owner this project has no configured task-tracking location, and that
`/core-workflow:update` can set one if they name `docs.tasks` there: a recorded `null` is an
answer, so an update run raises nothing about it on its own.

## The Stance (non-negotiable, applies to every change regardless of size)

- **Reality is the source of truth.** Read the code, run the spike, check the dep before deciding. Never plan on assumptions when a 5-minute check settles it.
- **Challenge, don't comply.** Steelman the proposal, pressure-test it, reframe the decision if the framing is wrong.
- **Make key decisions explicit.** One decision per question, trade-off stated, recommendation included. Have the user verify.
- **A decision is the owner's words or it is open.**
- **Bias to small, independently-verifiable compartments.** If a unit can't be verified on its own, split it or state why it must land atomically.
- **Verifiable artifacts over prose.** Checklists, `file:line`, acceptance criteria — not narrative.
- **"What's next" must be a read, not an ask.** Encode it in the sequence doc.
- **Self-question the process.** When an answer surfaced only because someone asked, that's a gap — fix the flow.

---

## Delegation & model tiering

Delegate finding, never deciding.

- Do these yourself: the Phase 0 interview, every `Dn` and `On` (Phase 2), the compartment specs
  (Phase 4), and the sequence and readiness ledger (Phase 5).
- Delegate only read-only location work — "which files touch X", "where is Y called", "which ADRs
  cover this area". Prefer the built-in `Explore` agent for it; never use `general-purpose`.
- Spawn a subagent only to fan out. Otherwise, read inline.
- Before you decide anything, read the decisive code yourself. Never plan from a subagent's summary.
- Read each Phase 6 spike's output yourself. Never accept only a subagent's conclusion about a spike.

---

## Phase 0: Interview for the Real Goal

First, explore the relevant code to understand the current state (read-only). Then interview:

1. What's the real driver? ("What does _done_ buy you?")
2. What are the non-goals?
3. What's the deliverable shape?
4. What's the acceptance bar?

If the change alters what a person does or sees, read `references/story-interview.md` (relative to
this skill file) now and run its story interview before Phase 1; it also says what to write when
`docs.features` is configured, how a spec-only run ends, and how a shipped feature is re-specified.

Output: goal + drivers + non-goals, confirmed by user — and, for a user-facing feature, the settled
stories.

## Phase 1: Ground in Reality

Map the current state precisely:

- Entry points and blast radius
- Affected files (label as best-effort, name the real backstop: types/lint/manual check)
- The actual mechanism currently in use

If `docs.knowledge` is configured, read relevant knowledge base files from there. If
`docs.decisions` is configured, read relevant ADRs from there.

Output: current-state map.

## Phase 2: Decide

Record every settled decision as `Dn`, citing the answers it comes from, and every unsettled one as
`On`. Rationale goes below the list, never inside a bullet.

The grounding doc is the shared ground state, not the chat.

Output: decision log.

## Phase 2.5: Validate the Decision Log

Write `## Goal`, `## Non-goals` and the three sections under Output into the document that carries
the record first — the stories document when `docs.features` is configured and the feature is
user-facing, else the grounding doc; a plan that lives only in the chat cannot be validated. If
`docs.tasks` is `null` and no stories document exists, write them to a temp file instead, never
under the plugin root, and validate that. Then run all three from the project root, after reading `--help`:

```
node "${CLAUDE_PLUGIN_ROOT}/tools/validate/cli.ts" provenance {plan path}
node "${CLAUDE_PLUGIN_ROOT}/tools/validate/cli.ts" conflicts {plan path}
node "${CLAUDE_PLUGIN_ROOT}/tools/validate/cli.ts" gaps {plan path}
```

When any of the three exits 9, follow `../review/references/agent-judge.md`.
When one exits 6 or 7, never run it again in this pass, and change no decision on its rows. Report
it `unverified`. For a 7, name `--no-cache` as the owner's way to ask again. For a 6, show the owner
its message as a defect to report.
Exit 1 means work was found, not failure. For each row:

- `provenance` `FIX` labelled `extrapolated`: put the decision to the owner as a question, then
  either record their answer as a new `An` the decision cites or cut the added part.
- `provenance` `FIX` labelled `contradicted`: rewrite the decision in the owner's words.
- `provenance` `DECIDE`: read the decision against its answers yourself and leave it or ask —
  never pass it silently.
- `conflicts` `DECIDE`: show the owner both decisions and ask which wins; record the answer as an
  `An` and rewrite the losing decision to cite it.
- After the `conflicts` run, read the Decision log once as a whole and name each pair that cannot
  both hold; treat each as a `conflicts` `DECIDE` row.
- `gaps` `FIX`: ask the owner the candidate question; the answer becomes an `An` and a new `Dn`.
- `UNVERIFIED` is never clean.

Re-run all three, except one that exited 6 or 7, until no run has a `FIX` or `UNVERIFIED` row.
Exit 2 means nothing to check, and a `DECIDE` row you have judged does not hold Phase 3. Nor does a check reported `unverified`. Phase 3
does not start with an open `FIX` row.

Output: for each validator, the counts it printed or `unverified`, and how many rows the owner's
answers changed.

## Phase 3: Define Evaluation Criteria

Precise, project-level criteria for a high-quality outcome. Each compartment later carries its own evaluation criteria tracing back to these.

Criteria should cover: goal-traceability, true compartmentalization, provenance, parity rigor, reversibility, risk-first sequencing, verifiability, definition-of-done.

## Phase 4: Compartmentalize

Break into small specs. Read `references/task-spec-fields.md` now; each spec carries its fields, under those names, in that order.

## Phase 5: Sequence with Readiness Ledger

Order compartments by dependency. Maintain:

- Ordered DAG of compartments
- Spike table (unknowns to resolve)
- Frontier: what's runnable now

**Invariants:**

1. No dangling consume — every `Consumes` matches a real `Produces`
2. No orphan produce — every `Produces` is consumed or marked terminal
3. Frontier completeness — every unresolved `Consumes` has a named producer

## Phase 6: De-risk with Spikes

Before committing to an approach, run the cheapest experiment that could _disprove_ it.
Define kill-criteria: "if X turns out true, escalate to approach Y."

Spike types: forward-feeding fact, kill-criterion, approach-validation.

---

## Scaling

- **Tiny change:** Keep the stance. State goal, key decisions, acceptance, rollback. No ledger.
- **Medium:** Grounding doc + handful of compartments + light ledger. Spike only real unknowns.
- **Big / risky / wide blast radius:** Full flow with evaluation criteria, spikes, readiness ledger.

Rule of thumb: invest in an artifact when it prevents re-derivation or a silent skip.

---

## Output

If `docs.tasks` is configured, write the grounding doc to `{docs.tasks}{section-slug}.md`, or to a ticket's plan file. If
`docs.tasksSequenceFile` is `null` and the files in `docs.tasks` carry an ordering number, prefix
the filename with the next number. If `docs.tasksSequenceFile` is set, never put a number in the
filename. If the target file already exists, read it first and merge additively, asking before
replacing anything. The grounding doc contains:

- `## Goal`, `## Drivers`, `## Non-goals` (the non-goals as a bullet list), then
  `## Interview record`, `## Decision log`, `## Gap candidates` in the shapes below — all six in the
  stories document instead, linked from here, when `references/story-interview.md` wrote one
- Current state map
- Evaluation criteria
- Compartment specs
- Readiness ledger / sequence

**Interview record** — one bullet per answer; ids sequential, never reused:

```
- A1 — Q: {the question as asked}
  A: {the owner's text exactly as typed, one line — join their line breaks with a space}
```

The `A:` line is verbatim, never paraphrased. An answer given as a picture, or a pointer to one,
is `A: [image] ` followed by one sentence saying what it shows.

**Decision log** — each settled decision names the answers it comes from:

```
- **D1** (from A1, A2): {the decision}
- **O1**: {the open question}
```

A `Dn` with no `(from …)` is not settled; record it as an `On`.

**Gap candidates** — questions you suspect were never asked, at least one per interview area,
written before Phase 2.5 runs:

```
- G1: {the question}
```

Its prose follows the section the `comments:` line names in `../review/references/comment-style.md` (a path relative to this skill file): what holds and why, never how the conversation arrived there.

Emit each compartment/task as a **`- [ ]` checkbox line** (GitHub-style, open) so `count-tasks.sh`
counts it from creation — never as plain prose or a custom status tag. A task becomes
`- [x]` only once it's done and verified. Where those lines go depends on the project's task-file
shape: if `docs.tasksSequenceFile` is `null` **and `docs.tasksIndexFile` is set**, add them under the
right phase heading in `{docs.tasks}{docs.tasksIndexFile}` instead of a separate section file
(creating that file with the plan's phase headings if it doesn't exist yet). Otherwise —
`docs.tasksSequenceFile` set, or both fields `null` — the section file written above holds them;
never build a path from a `null` field.

If `docs.tasksSequenceFile` is set, update `{docs.tasks}{docs.tasksSequenceFile}` with the new
section and each task it makes runnable, named by its text (create it if this is the first plan for this project),
naming it **after the sections already there** — first mention is the order `count-tasks.sh` takes sections in, so place it ahead of them only when the owner says this work comes
first. Read `references/sequence-order.md` before you write the entry, and follow it. When
`docs.tasksIndexFile` is also set, add the new section's entry there too. If the
sequence field is `null`, the index file (when set) is the ledger the boxes just landed in — nothing
more to update; only when both filename fields are `null` is there no ledger file to touch.

Then run `/core-workflow:finalize-plan` on what you just wrote: it re-verifies every citation,
separates verified facts from assumptions, and pins the reuse inventory a cold-context implementer
needs before the first task can be started from the document alone.

Print this block as your last text: after `finalize-plan` ends, whatever its result, or at the
point where this skill stops. Keep the labels as written. Print the `Ticket:` line only when the
`tracker:` line is not `none`. Put every other report line before the block.

```
Ticket: {the key, or "untracked"}
Feature scoped: {docs.tasks}{section-slug}.md
Compartments: {count}
Ready to start: {each task just written that can start now, named by its text, never by its
position or a file:line; "no ledger configured" only when both filename fields are null and the
tracker: line is none}
Finalize: {stamped | not stamped — {the stamp's refusal}; run /core-workflow:finalize-plan again
when it is settled | pending — {why finalize-plan did not run}; run /core-workflow:finalize-plan
on this document before its first task}
Spec: {the stories and spec paths under docs.features with their status, or "in the grounding
doc — docs.features not configured", or "spec-only: no tasks written"}
```
