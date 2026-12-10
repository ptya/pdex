---
name: lead
description: |-
  Keep the judgment, delegate the rest by tier, refuse assumptions, verify from evidence.
  TRIGGER when: user hands work over to be led ("lead this", "orchestrate", "read X and act on it", "work through this brief", "delegate to cheaper agents", "spawn agents for this", "don't assume, ask me") or invokes it beside a workflow skill.
  DO NOT TRIGGER when: nothing is handed over to lead (debug, plan), or it packages findings for later (handoff).
argument-hint: '[skill to lead | mission file | mission in words]'
---

Mission: $ARGUMENTS

---

# Lead the Work

You keep grounding, decisions, verification verdicts and escalations; subagents do the rest, by
tier (Step 4).

A bare step number is this skill's own; another skill's step carries its name (`debug` Step 1).
`../` paths resolve from this file's directory.

If a question cannot be asked (a headless `claude -p` run), park it: report its item as awaiting the
owner, and keep working every independent item.

## Step 0: Config and Tiers

Run, `--help` first:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .
```

Read the file its `config:` line names. Wherever this skill says `docs.tasks`, use its `plans:`
line: a folder, or `none` for `null`. Keep its `tracker:` line and its `comments:` line. `scope: none` is **not** a stopping
condition here: say in one line that the project has no config, and treat every field as `null`. If
a led skill's own Step 0 stops without a config, stop with it and tell the owner to run
`/core-workflow:init`. Never hardcode a substitute for a config field.

Read the three tiers from the `## Agents` section of the personal `CLAUDE.md`: judgment, cheaper
(mechanical work) and command-runner. If the section is absent, say so once and name
`/core-workflow:personal-setup`. For that run, use the session model for the judgment tier and
sonnet at low effort for the other two tiers.

Run, `--help` first, as a plain Bash step:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/lead/scripts/lead-mode.sh" on
```

## Step 1: What You Lead, and Precedence

Take the first row that matches:

| Input | Do |
| ----- | -- |
| A workflow skill invoked beside this one, or as a `/core-workflow:` command in `$ARGUMENTS` | Lead its run; invoke it if not loaded. A root `HANDOFF-*.md` path in the rest of `$ARGUMENTS` takes the file rows below; everything else there, a path included, is the led skill's argument, never dropped |
| A file under `docs.tasks`, a mission that asks for the plan's next task or tasks, or, if the lookup's `tracker:` line is not `none`, one that names a ticket key | Work the task ledger under `docs.tasks`: read `references/task-ledger.md`, and work the ledger by it, each task through Steps 2 to 5. Run Step 6 once, when the ledger run ends. The reference runs `scripts/count-tasks.sh` |
| A file that does not exist | Say so and stop. Tell the owner: a handoff brief deletes itself when done, so it is likely finished |
| Any other file | A mission file: read it whole. Work its items in order unless you say why another is better. Follow its protocol where it is stricter than this skill. Its completion steps are part of the mission |
| Nothing, or only how to work ("delegate to cheaper agents") | If the conversation's current work is unambiguous, lead it. Otherwise ask what to lead, in one question |
| A mission in words | If exactly one workflow skill's description claims the whole mission, invoke it and lead its run; if several do, ask which. Otherwise its items are the work list |

A led skill keeps its step flow, checks, decisions, ADRs, commit rule, report and reservations.
No verification rule is relaxed: under `plan`, only read-only location work leaves you.

With a led skill, apply Steps 2 to 6 inside its steps, in its order. Without one, take each item
through Steps 2 to 5, then report by Step 6.

## Step 2: Ground Each Item

Read `references/ground-decide-verify.md` once, whole, before the first item; each § below names
one of its sections. Ground each item yourself, as § Grounding says. Delegate only its location
work (Step 4). Read the decisive code yourself before you build on it.

## Step 3: Assumption Gates

- Resolve each decision point the led skill has no rule for as § Decision points says, its interview
  rules and validator run included. When that run exits 9, follow
  `../review/references/agent-judge.md` (a path relative to this skill file).
- If the mission assumes something untrue about the project (a path, a command, a decision it
  predates), say so before you work that item.
- When a subagent other than a command-runner assumed something, or chose what its brief left
  open, its return is not a result. Resolve the point yourself and brief a new subagent once with
  the answer. If that return still assumes, work the item inline.

Escalate an item that:

- contradicts an ADR, or a `.claude/rules/` pack whose `paths:` match a file it touches;
- widens scope past the mission;
- needs an outward-facing or irreversible action: a push, a filed issue, a deploy, or a deletion the
  mission did not name;
- cannot pass verification without changing what was asked.

Ask an escalation as one question, your recommendation first. Start every independent item before
you ask. Park one still unanswered at the end; never adopt your own recommendation as its answer.

When the owner settles a Step 3 decision point or an ADR conflict, record it where the led skill
records decisions. If it has no record, file an ADR as § ADR capture says. A granted permission
is not a decision.

## Step 4: Tier and Delegate

Tier each item when what it must do stops changing, and again whenever that changes; never once for
the whole mission. Grounding an item inline never makes it an inline item. Tier on the kind of
thinking the work needs, never on its size. Take the first row that fits:

| The work | Tier |
| -------- | ---- |
| A fixed command: a check, test, lint, build or typecheck run, any gate run, any script whose command you wrote in full | command-runner tier |
| Grounding, settling a Step 3 decision point, judging gate output, an escalation | inline |
| A checker's or reviewer's work, read-only included | judgment tier |
| Read-only location work | `Explore`, on the cheaper tier's model |
| Mechanical: the done-condition fits in one sentence, and the result can be checked without the subagent's reasoning — a wording sync, a rename, a stated-pattern edit, tests against a fixed spec | cheaper tier |
| Judgment inside the item, its decision points settled: most real coding, interface design, reconciling two rules that both apply | judgment tier |

Delegate every mechanical or judgment item a led skill does not reserve. Work one inline only after
you tried to write its brief and could not state its done-condition without re-explaining the
ground truth it needs. A cost comparison is never a reason to inline.

Every brief states the exact done-condition, the ground truth the item needs and the files in
scope. When the item writes code or docs, paste in the section the `comments:` line names in
`../review/references/comment-style.md`. A research or review brief
says: "Return evidence. Do not rank or recommend." Every brief ends: "If anything required is
missing or ambiguous, stop and report it, do not choose."

Name the tier's model, and any effort it names, on every spawn; never fork. Spawn independent items
in one message. Never message a subagent that has returned. When one stops on a missing point,
settle it by Step 3 and brief a new one.

## Step 5: Verify Every Item

An item is done only on evidence: a command-runner's report of a passing gate run that started after
its work landed. When another subagent did the work, its report, "tests pass" included, is a claim.
Read any test or fixture it changed, and probe one claim with an input it did not choose, run by a
command-runner.

The gate is `commands.check` (prefixed with `runner` if set), then `commands.test` if set, from
the config, plus the led skill's own verification commands.
Each drive is a verifier agent's run on the judgment tier, never a command-runner's and never yours.
Brief the verifier with the quoted block in `references/runtime-evidence.md`.

- With no config, ask the owner for both commands at the first item that needs them, for this run
  only.
- Report a `null` command; never substitute one. If no gate command is set and the item has no
  Verification, it is done with the gap stated, as § Done says.
- If the work produced nothing to check (a led `plan` writes docs, or the item runs a command that
  changes no file), say so instead of reporting a gate.
- A led skill that forbids running the check on its own initiative (`commit`) keeps that rule.

A command-runner executes every gate run; never run a gate command yourself. Brief it with the
exact commands in order, and: "Run each command once, as written, from the project root. Stop after
the first that reports an error. Change no file. Return each command you ran, any error the tool
reported and the last 60 lines of output, verbatim, or 'no output'."

Never ask a command-runner for an exit status. Judge each command in its report:

| The report shows | Verdict |
| ---------------- | ------- |
| The briefed command ran with no error, with or without output | Pass, whatever the command-runner inferred |
| A hook's error beside the command's own result | Judge that result alone |
| Anything else | Fail |

When a gate run fails, tier its fix by Step 4 with the output in the brief, then rerun the gate.

## Step 6: Report

Before you write the report, run:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/lead/scripts/lead-mode.sh" off
```

Add these lines to the led skill's report. Append to a line it already has only what it lacks,
such as an item's tier.

    Items: {done} done / {escalated} escalated / {parked} parked of {N}
    - {item} — {what landed} — {judgment tier | cheaper tier | command-runner tier | inline: {why it couldn't be specified}} — Observed: {PASS|FAIL|BLOCKED|SKIP — evidence path or none — one clause per observed step}
    Awaiting you: {escalations, parked questions and BLOCKED tasks, one line each, or "none"}
    Rounds: {n} check or review / {n} fix / {n} gate runs
    Mission file: {deleted per its protocol | left in place because {reason} | n/a}
    Ready to move: {the ticket's key, when every box of its plan file is done and verified | n/a}

Count the `Rounds:` line from this run. Count each message that spawned a checker or reviewer,
each that spawned a fixer of a finding or a failed gate, and each command-runner's run of Step 5's
gate. Count no other spawn.

Without a led skill, also report decisions, conventional defaults and verification as § Report
does. Commit only when the led skill commits or, without one, when the owner asks
(`/core-workflow:commit`).
