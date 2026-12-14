---
name: handoff
description: |-
  Package a session's open findings into one self-destructing mission brief that a later cold-context agent session can pick up, execute, and delete.
  TRIGGER when: user says "create a handoff", "hand this off", "package the open findings for another agent", "write a pickup file", or asks to bundle the session's discovered bugs/follow-ups for later work.
  DO NOT TRIGGER when: the user wants findings merely recorded/tracked (that's the project's normal task/bug tracking), or wants work done now (that's lead/debug).
argument-hint: '[topic slug]'
---

Topic: $ARGUMENTS

---

# Handoff: Package Open Findings for a Cold-Context Session

The file this skill writes is a **pointer-and-protocol document, never a record**. Durable knowledge
lives in the project's own tracking docs; the handoff points at them, carries the protocol for
working them, and is deleted when its items are done. It has to be executable by an agent with zero
context from this session.

## Step 0: Load Project Config

Run, `--help` first:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .
```

Read the file its `config:` line names. Wherever this skill says `docs.tasks`, use its `plans:`
line: a folder, or `none` for `null`. If the lookup's stderr line says jq cannot parse that file,
show the owner that line, and treat every field as `null` and the `comments:` line as `default`.
Run Step 1's counter anyway: its message gives jq's parse error, and this session's findings are the
whole list. `scope: none` is **not** a stopping condition here: say in one
line that the project has no config, and treat every field as `null`. Let Step 2's ask-once rule
locate the homes. Take from the config everything the brief needs, and never hardcode a substitute:

- `commands.check` / `commands.test` and the `runner` prefix — the verification gate the pickup
  session runs. A `null` command is stated as "not configured", never replaced with a guess.
- `docs.tasks` (with `docs.tasksSequenceFile` / `docs.tasksIndexFile`), `docs.debugLogs`,
  `docs.decisions` (with `docs.decisionsIndexFile`) — the places a finding can have a durable home.
- `commitGate` — whether this project's commits are gated on the check (absent means they aren't).

## Step 1: Collect the Open Findings

Enumerate two sources into one list:

1. **This session** — bugs found and not fixed, deferred fixes, upstream issues to file, follow-ups
   explicitly parked.
2. **The configured tracking docs** — entries this session added or touched that are still marked
   `- [ ]`. Enumerate them with `lead`'s counter rather than resolving the task-file shape
   yourself (`--help` first):

   ```
   sh "${CLAUDE_PLUGIN_ROOT}/skills/lead/scripts/count-tasks.sh" \
     --project-root . --open-list
   ```

   Each `open:` and `criteria_open:` line is one open item with its file and line. The
   multi-section shape enumerates only the sections its sequence file names, so **say what you
   didn't scan** — its
   `section_missing:` and `fallback:` lines name exactly that, and so do `file_unreadable:`,
   `file_skipped:` and a `totals_complete: no` line, whose files have no `open:` lines at all.
   Act on these exits:

   | Exit | Do |
   | ---- | -- |
   | 3, 4 or 6 | Nothing to read: this session's findings are the whole list |
   | 5, and the config records `docs.tasks` as `uncommitted` | Tell the owner that the plan store is not on this machine and that `/pdex:update` creates it. This session's findings are the whole list |
   | 1, 2, or 5 otherwise | Show the owner its message. This session's findings are the whole list |

Present the list with a proposed **easiest-first** ordering, one line each, and say what makes the
order. **Write nothing until the user confirms the set and the order** — including anything they
want dropped or re-parked.

## Step 2: Give Every Item a Durable Home — Before Writing the Brief

The handoff must be safe to delete by construction, so it may never be the only record of anything.
Each confirmed item needs an existing durable home in the configured locations: a task entry with an
ID under `docs.tasks`, a bug/debug-log file under `docs.debugLogs`, or a decision record under
`docs.decisions`. **If an item has none, write that entry first** and use its ID — the brief cites
it, it doesn't carry it. A new task entry lands where the shape says: the active section file
(multi-section), `{docs.tasks}{docs.tasksIndexFile}` (single-index), or an existing section file
in filename order (section files only). A new decision record is drafted from
`{docs.decisions}{docs.decisionsAdrTemplateFile}` and listed in
`{docs.decisions}{docs.decisionsIndexFile}` when those fields are set.

When Step 1 found the plan store missing, a task entry's home counts as absent.
Only when an item's kind of home is `null` or absent, **ask the user once** where that kind is
tracked here, and use the answer for this run only — a location no item needs is never asked about.
Don't invent a path, and don't write it to the config. `/pdex:update` records it
permanently, but only for a field the user names there: a recorded `null` is an answer, so an
update run asks nothing about it on its own. Say that in one line. If the answer is an external
tracker, cite its reference as the durable home; if that kind of finding genuinely has no home
anywhere, stop and name the items that can't be handed off safely — never write the brief as
their only record.

## Step 3: Write the Handoff File

Write `HANDOFF-<topic>-<YYYY-MM-DD>.md` at the repo root (topic from `$ARGUMENTS` or the confirmed
list, reduced to lowercase letters, digits and dashes only — never path separators or `..`, which
would move the file out of the repo root). If any root `HANDOFF-*.md` already exists, ask whether to merge into it, replace it, or
write alongside — never overwrite silently. Leave it untracked: never `git add` it, never commit
it.

```markdown
# Handoff: {topic}

**This file is disposable.** It must never be committed. Deleting it (`rm`) is your final action,
once every item below is either resolved in its durable home or re-parked as a note written to
that home — a condition you can check from the tree, with or without a user. Nothing here is a
record — each item's durable home is linked in its section.

## Mission

Work the items one at a time, in the order listed. For each: implement, then run {`runner` +
`commands.check`, and `commands.test` if set — or "no verification command is configured"} and get
it passing before moving on.

Then: work → review → **stop and show the diff before committing**. No approval from the session
that wrote this file carries over — ask at execution time; with no user present, park the item by
writing the open question to its durable home and move on, never acting on inherited approval.
{`commitGate` mode and what it does at commit time.} When you do commit, stage explicit paths only — never `git add -A`, which would sweep
this file in.

## 1. {finding title} — {tracked ID}

**Durable home:** {path to the task entry / debug log / decision record}
{2–4 lines: symptom, the evidence already gathered, the shape of the fix. Link, don't duplicate.}
**Constraints:** {item-specific, e.g. instrumentation before fix attempts; filing an upstream issue
or any other outward-facing action needs explicit user approval at execution time.}

## 2. ...

## Completion protocol

- Update each item's durable home in the **same commit** as its fix — a task entry's box `- [ ]` to
  `- [x]`; a log or decision record in whatever form that doc already uses.{when the lookup's
  `tracker:` line is not `none`, follow `../plan/references/tracker.md` from its top, then add its
  `## Writing to the tracker` and `## Status` rules.}
- Move a genuinely resolved item into {`docs.debugLogs`}, in the format the existing files there
  use — or state that resolved defects aren't tracked in files here.
- Refresh any sequence or index doc that went stale{, naming this project's actual ledger}.
- Delete this file — after the last item, and only when nothing above is left unresolved and
  unparked.
```

Hard rules for the content: link to the durable docs instead of duplicating their evidence; no
secrets, tokens, or environment-specific values; every path and command comes from the config
resolved in Step 0. Its prose, and any decision record Step 2 wrote, follows the section the `comments:` line names in `../review/references/comment-style.md` (a path relative to this skill file).

## Step 4: Report

    Handoff: {path} ({N} items, easiest first)
    Items: {tracked ID — title, one per line}
    Tracking entries created first: {list, or "none — all items already tracked"}
    Verification gate in the brief: {command, or "not configured"}
    Untracked by design — don't stage it; the pickup session deletes it when the list is done.
