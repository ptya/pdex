# Runtime Evidence

## When a drive is due

- If a task changed a file that is not a test, a document, or a type declaration with no emitted
  code, it needs a drive.
- Drive it once by the kit, before the tick, after each of `commands.check` and `commands.test`
  that is set has passed. When both are `null`, drive anyway.
- Otherwise, skip the drive and report `Observed: SKIP — none — docs, tests or types only`.
- SKIP never stands in for a drive that ended BLOCKED or FAIL.
- If the drive ends FAIL, never tick: rework the task, then drive again.
- In `debug`, drive the reported feature before the first write and again after the fix. A FAIL
  before the fix is the reproduction.

## Finding the kit

Find each `.claude/skills/verifier-*/SKILL.md` at the repository root with Glob or `ls`, never
Grep. If none is there and the config lookup prints a `main:` folder, find them the same way under
it. A kit's `<app>` is its folder name after `verifier-`. Take each kit's path from
`sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root . --path kit --name <app>`.
With one kit, use it. With several, use the one whose `<app>` names the app directory
that holds the task's changed files; in `debug`, the kit of the app the report names. Use a kit
even when its Status line reads `draft`.

## Who drives

- When `debug` runs on its own, the session drives; an unattended run has nobody present.
- Under `lead`, for every led skill, a judgment-tier verifier agent drives, briefed with the
  verifier brief below.
- The lead session never drives, and no command-runner drives.
- While parallel builders work on one app, their verifiers share one running instance. The first
  verifier launches it; later ones reuse it while Doctor passes.
- A verifier kills only what it launched.
- Every drive patches only as the verifier brief says: the kit itself, or the same kit under the
  config lookup's `main:` folder when it prints one.

## The Observed line

Report one line per task, in exactly this form:

`Observed: <PASS|FAIL|BLOCKED|SKIP> — <the evidence directory's absolute path, or none> — <one clause per observed step, separated by semicolons>`

In `debug`, one line carries the drive before the fix and the drive after it, in the form its Output gives.

## With no kit

- If no kit exists, tick the task with `Observed: SKIP — none — no kit`.
- Report this line once per run: `No runtime evidence: no kit — run /pdex:verify-kit`.

## A BLOCKED task

- Never tick a BLOCKED task.
- Under `lead`, list it under `Awaiting you`. Give where the drive stopped, the last output, and
  what would unblock it.
- Carry on as the blocked-task rule of `task-ledger.md` says.
- At the end of the run, report every BLOCKED task.

## The verifier brief

Paste this block, braces filled:

> Inputs: the kit at `{kit path}`, the task's changed files `{changed files, or none before a fix}`,
> and the feature file `{feature file}`. The kit to patch is `{the kit path, or the same kit under
> the lookup's main: folder if any}`. Presence: `{someone is present | nobody is present}`.
>
> Drive that feature by the kit's five sections, in order, keeping its Rules and saving its
> evidence.
>
> Return one line in the form `{the form under The Observed line}`. If the verdict is BLOCKED, also
> return where the drive stopped, the last output, and what would unblock it.
>
> Use the kit's MCP tools and Bash. Never edit app code. If someone is present, patch only files
> under the kit to patch, asking first as for any write under `.claude/`.
> With nobody present, report the kit patch; never write it.
>
> If anything required is missing or ambiguous, stop and report it, do not choose.
