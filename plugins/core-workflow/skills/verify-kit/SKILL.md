---
name: verify-kit
description: |-
  Create or refresh a project's verification kit — the per-app launch-and-drive recipe under `.claude/skills/verifier-<app>/` — from facts detected in the repo and confirmed by the owner, prove it once, and mark it.
  TRIGGER when: the owner says "create a verification kit", "set up verification for this app", "verify-kit", "make the app observable", "refresh the kit", "re-check the verification kit".
  DO NOT TRIGGER when: a task needs to be verified, or tests need to be run.
argument-hint: '[app]'
---

App: $ARGUMENTS

# Verify Kit: Create a Project Verification Kit

`../` paths resolve from this file's directory.

## Step 0: Load Project Config

Run, `--help` first:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .
```

If it prints a `main:` line, name that folder, tell the owner to run `/core-workflow:verify-kit`
there, and stop before any question and any write.

Read the file its `config:` line names. Wherever this skill says `docs.tasks`, use its `plans:`
line: a folder, or `none` for `null`. If it prints `scope: none`, tell the owner to run
`/core-workflow:init`, and stop.

## Step 1: Detect

Read `references/kit-contract.md`, `references/drive-profiles.md` and `references/detection.md`
now.

If the App line above names an app, detect that app only. Otherwise detect every app in the
repository: each directory with its own `package.json`, `pyproject.toml` or `manage.py`, or the
repository root when none is nested.

An app's kit folder is what this prints:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root . --path kit --name <app>
```

If the kit folder exists for an app, skip that app's detection and take it to
Step 5. Steps 2 to 4 apply to the apps without a kit; when every app has a kit, go to Step 5.

For each app without a kit, detect and pre-fill from the sources `detection.md` lists:

- the launch command, and the port or URL beside it;
- what ready means;
- how login works;
- the surface: `Browser`, `HTTP` or `CLI`;
- whether `.mcp.json` has a Playwright MCP server, and whether its entry carries `--headless`;
- the top three to five features, from its routes; for a CLI, from its subcommands;
- whether a second instance can run beside the owner's.

Record the files that decided each fact. Read files only: never launch or drive the app before
Step 2 ends.

## Step 2: Confirm

If the project has no surface to drive (a library with no app, no CLI and no server), report it
and stop.

Confirm each detected fact with `AskUserQuestion`, one fact per question. Put the detected value
first. Confirm the feature list the same way. The owner may add, remove or rename a feature.

For login, offer as a bypass only the app's own automation entry point for auth setup. Say in the
question that a task which changes the login flow drives that flow, never the bypass.

If two apps map to one `<app>`, ask the owner for a name for each.

## Step 3: Write the Kit

Every line of prose you write follows the section the `comments:` line names in
`../review/references/comment-style.md`. Read it before you write.

For each app, write into the kit folder as `kit-contract.md` says, from the confirmed facts only:

- `SKILL.md`, with `Status: draft` as its first body line. Launch
  carries the login and the isolation answers, and the contract's Launch table filled for the app.
  Drive names the surface's profile. Then Drive carries the Rules list under `Rules:` and the
  Verdicts table after it, both copied verbatim. For a `Browser` kit, if the Playwright MCP server is absent or
  lacks `--headless`, Drive also carries the entry or args `drive-profiles.md` gives;
- one `features/<feature>.md` per confirmed feature. Take every handle in "Driving
  it" from the app's source.

Never write `.mcp.json` or a settings file under `.claude/`.

## Step 4: Prove the Kit

If a `Browser` kit has no Playwright MCP server, its proof run is BLOCKED: keep `Status: draft`,
and skip to the next kit.

Make the proof run: run each kit once by its own sections, Launch, Doctor, Drive one confirmed
feature, Evidence, Cleanup. Keep the kit's Rules on every step. On a mechanical failure, patch
the kit as its Rules say, and retry once.

| Result | Do |
| ------ | -- |
| The drive ended PASS, Cleanup ran, and the evidence directory exists afterwards | Set the first body line to `Status: proven <date>`, with today's date. |
| Anything else | Keep `Status: draft`, and name the failing step in the report. |

## Step 5: Refresh an Existing Kit

Read `references/refresh.md` now. For each kit Step 1 sent here, read its `SKILL.md` and every
`features/*.md` inside it.

Run the source check: spawn one read-only `Explore` agent per feature file, all in one message.
Brief each agent with the feature file's path, the app's source root, and this task:

- For every handle the drive acts on, and every route and rendered label the file names, find it
  in the source.
- Return each one the source lacks, with its nearest match in the source when one exists.
- Return each entry point, a button, a shortcut, a route or a command, that the source has for this feature and the file lacks.
- Never check a value the drive types or data the drive creates.
- Return evidence. Do not rank or recommend.

Class each return by `refresh.md`, and do what its Do column says before the live pass.

Make the live pass: drive every feature once by the kit's own sections, Launch, Doctor, that
feature's Driving it, Evidence, Cleanup. Keep the kit's Rules on every step. If an instance an
earlier drive launched passes Doctor, the next drive reuses it. Class each drive's outcome by
`refresh.md`, and do what its Do column says.

Set Status only after the live pass: set the kit's first body line by `refresh.md`'s Status table.

Never edit app code. Never remove a feature file's step, check or entry point.

## Output

Report one block per created kit.

```
Files written: {each path}
Status: {the kit's first body line}
Evidence: {the evidence directory of the proof run}
Playwright MCP: {present | the .mcp.json entry to add | the args to add | not needed: not a Browser kit}
Permissions: for unattended runs, add `Edit(//tmp/core-workflow-evidence/**)` to permissions.allow in `.claude/settings.json` when Step 0's `scope:` line reads `project`, or in `.claude/settings.local.json` when it reads `personal`, plus Bash rules for the commands the kit's steps run; this skill never writes that file
```

Report one block per refreshed kit.

```
Kit: {the kit folder}
Doc drift: {n} — {feature file: the handle or entry point, was → now}, or none
Harness gaps: {n} — {kit file: the patch}, or none
Product gaps: {n} — {feature, step: the result the file names, the result observed, the evidence path}, or none
Live pass: {feature: PASS | FAIL | BLOCKED, one per feature}
Status: {the kit's first body line}
Files changed: {each path inside the kit, or none}
Evidence: {the evidence directory of each drive}
```
