---
name: update
description: |-
  Migrate a project that already ran init onto the installed plugin version — reconciles new config fields, re-renders stale stack packs, and repairs hook wiring without re-asking anything the config already records.
  TRIGGER when: user says "update the workflow", "migrate my config", "I upgraded the plugin", "refresh the stack rules", or asks what went stale after a plugin version bump.
  DO NOT TRIGGER when: the project has never been initialized — no config — which is `/core-workflow:init`; or the user wants project-specific review criteria, debug hints, or a commit-message convention, which is `/core-workflow:help`.
---

# Update: Migrate a Project onto the Installed Plugin Version

Migrate, don't re-interview. Answers already in the config stay answered. The only recorded value it
re-opens on its own initiative is a `commands.check` that mutates (Step 2 finds it, Step 4 asks);
anything else recorded changes only when the user names it (Step 5).

**Read the schema and the pack list, don't assume them.** Config fields come from
`../init/references/config-schema.md`; available packs come from listing `../init/stacks/`.

`../` paths are relative to **this skill file inside the plugin** (`..` is the plugin's `skills/`,
`../..` the plugin root). The project's own files are written with no prefix (`.claude/…`,
`CLAUDE.md`).

Run each script `--help` first, as a plain Bash step, never in a bang-backtick injection block.

## Step 0: Preflight

Run the lookup:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .
```

Act on its lines; a config that does not parse still prints a `scope:` line.

| The lookup prints | Do |
| ----------------- | -- |
| `scope: none` | Tell the owner to run `/core-workflow:init`; stop. |
| A `main:` line | Say that the config is the main checkout's, name the `main:` folder, and tell the owner to run `/core-workflow:update` there. Stop, writing nothing. |
| `scope: project` or `scope: personal`, no `main:` line | Continue. |

That scope is **the scope of this run**, and the config is the file the `config:` line names. Pass
that path wherever a command takes `--config`. A stack's rule file is the path
`resolve-config.sh --project-root . --path rule --name <stack>` prints; the rule folder is the
folder that holds the rule files. The text file is the file a `workflow-block.sh` `file:` line
names (Steps 2 and 8); with no such line, the path
`resolve-config.sh --project-root . --path text --scope <the scope of this run>` prints. On
an `ignored:` line from the lookup, say in one line that the personal config is ignored.

Read the config and the rule folder's listing. In project scope also read `.claude/settings.json`;
in personal scope read nothing in it. Then run:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/validate-config.sh" \
  --config <config> --plugin-root "${CLAUDE_PLUGIN_ROOT}" \
  --stacks-dir "${CLAUDE_PLUGIN_ROOT}/skills/init/stacks"
```

Its report lines carry Steps 2 and 3 as well; keep them. Then respond to what you find:

| What you find | Response |
| ------------- | -------- |
| A non-zero exit, **no report lines** | The script refused to run and named why (exit 5: it could not read its schema reference). Relay that and stop — every row below reads a report never printed. |
| `config_parses: no` | Report its quoted `jq:` error; stop. **Never** say "run init" — that discards answers they typed. (The rule folder and, in project scope, `.claude/settings.json`: absent is normal, unparseable is Step 2's to record, neither stops.) |
| Valid, `stacks` non-empty, but the rule folder missing or empty | Partial install. Say so and continue; Step 2 records it, this run finishes it. |
| Project scope: valid, but `.claude/settings.json` has no `core-workflow@…` entry, or more than one (match that prefix — the marketplace half varies by install) | No hook of this plugin's has ever fired here, or every one is registered twice. Say so and continue; Step 2 records it, Step 9 fixes it. |
| `version_relation: newer` | The installed plugin is behind the project — most likely a stale cache. Say so, point at `/plugin marketplace update <marketplace>`, and stop; re-rendering packs from older templates rolls the project backwards. Continue only if the user asks, and then never lower the stamp and treat every template-side difference as suspect. |

## Step 1: Read what Step 0 didn't

Additive — don't re-read Step 0's files. Step 0's report already carries `config_version:` and
`installed_version:`. In project scope, note `enabledPlugins` and any `"hooks"` block from the
`settings.json` already in hand. If `docs.tasksSequenceFile` is set, read
`{docs.tasks}{docs.tasksSequenceFile}` too.

## Step 2: Compute drift — ask nothing, write nothing

Record every signal here, including the ones Step 0 already diagnosed — Step 3's stop decision reads
this list and nothing else.

- **Version.** The report's `version_relation:`, **informational only** — every check
  below reads disk state and runs regardless.
- **Missing schema fields.** The report's `missing_field:` lines: it diffs
  `../init/references/config-schema.md`'s field list against this config, keeps a `null` value
  **recorded, not missing** (the answer "this project doesn't have that concept"), and gates a
  nested key on its parent concept being configured, as `init`
  Step 5 gates the same questions — a `field_gated:` line, not a question. Its
  `fields_not_counted:` are `configVersion` (Step 6 writes it), `docs.tracker`, `comments.style` and `comments.publicEntries` (`init` asks them) and `stacks`/`stackConfig` (the pack
  bullet below and Steps 4–5); `packDeclines`, `checkMutationAck`, `hooks` and `extensions` aren't
  schema fields: Step 7 owns the first, Step 4 the second, the owner the rest. None is ever asked.
- **Hook switches.** Run `sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/hook-switches.sh" check --config <config>`. `missing:` is drift, never a question; its hook stays on. `unknown:` is a Step 3 line, never drift. On a non-zero exit, relay its line; leave `hooks` alone.
- **Pack drift.** For each active stack, render the template **to a scratch file** with the same
  script `init` Step 7 uses:

  ```
  sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/render-pack.sh" <stack> \
    --config <config> \
    --template "${CLAUDE_PLUGIN_ROOT}/skills/init/stacks/<stack>.md" \
    --out <scratch path> --check-paths --project-root . --format
  ```

  **Keep each render — Step 7 reuses it**; keeping it
  means keeping the *file*, not its text in context. Two states have no pair to compare and are
  settled without one: an active stack with **no rendered copy** (the rule folder missing,
  or just that file) is drift, which Step 7 renders; and a render that **exited 4** wrote no scratch
  file until Step 4 answers its tokens. Skip the run below for both. A render that exits 5 or 8 is
  not drift: the installed plugin is damaged. Read
  `${CLAUDE_PLUGIN_ROOT}/skills/init/references/rendered-packs.md`; Step 3 lists the stack as its
  first section says, and you skip the run below for that stack.

  Then take each template *not* in `stacks`:
  - **No rendered copy** — an available pack. Step 3 lists it; Step 4 does **not** ask about it.
  - **A rendered copy exists** — an **orphaned rule**. Report it as live-but-unlisted (its rules
    still load by path match; `review` no longer covers it) — a Step 3 line,
    never a question. Reconciling — re-adding the stack, or deleting the file — is a Step 5
    request by name. Never resolve it by inference.

  A file in the rule folder that is no template's rule file is the project's own rule — leave it
  alone and don't report it (Step 7 still reads it as context).

  For every other active stack, classify what the template gained:

  ```
  node "${CLAUDE_PLUGIN_ROOT}/tools/validate/cli.ts" restatement <rule file> \
    --rendered <scratch path> --soft
  ```

  It judges the template's runs against the project's **whole** copy; exit 2 means only formatting
  differed. When it exits 9, follow `../review/references/agent-judge.md` (relative to this skill
  file). When it exits 6, never run it again in this pass: treat every hunk as gained and give the
  owner its message as a defect. A `FIX` row is **template-gained**, the drift this skill
  delivers. A clean row is a **restatement**: already required at equal or greater specificity, so
  not a gain — count them for Step 3. Treat `DECIDE` and `UNVERIFIED` rows and an `unverified` check
  as gained. A **project-only** hunk never
  appears: it is absent from the template, not gained by it.

  **A previously-declined hunk is not drift either.** `packDeclines` records what the user turned down
  at Step 7, keyed by anchor; drop any gained hunk whose anchor is recorded for this stack, and count
  how many you dropped for Step 3. A `packDeclines` key other than `workflow` that names no stack in
  `stacks` is stale — record it here; Step 6 clears it.

  **A pack is drift only when template-gained hunks exist.** Don't report any other pack, and don't
  put it to Step 7. Two states are drift whatever the hunks say: a
  project copy **missing `## Reviewer` or its guard comment** (a broken machine contract — `review`
  parses it), and one whose rendered `paths:` match nothing (next bullet).
- **Placeholder tokens with no recorded answer** — the render's exit 4, which names each one with the
  `stackConfig` key that feeds it.

  **A rendered glob matching no file is that same failure minus the visible token**, and that is the
  render's exit 7. Report every entry it lists as unbound; Step 4 re-asks the tokens its `re-ask:`
  line names.
- **A stack with no template.** The report's `stack_no_template:` lines — a pack renamed
  or dropped between versions. A Step 3 report line, not a question; resolving it is a Step 5
  request, and never delete a rule file on that inference.
- **Slot extensions.** Report each file under `extensions.skills` that is missing or whose
  `formatVersion` header is older than its definition's in `../init/references/slots/`. Never
  recreate or unregister one. For either repair, name `/core-workflow:help`.
- **Old `packageManagerPolicy` shapes.** The report's `legacy_policy:` verdict, with a
  `legacy_policy_shape:` line naming each: the single-object form, a `forbid` packing a regex
  alternation, or a `useInstead` of the deprecated `pnpx`.
- **A recorded `commands.check` that mutates.** Skip this check when `checkMutationAck` equals the
  recorded `commands.check` — the user already kept exactly this value (Step 4 records it); a
  differing or absent ack re-opens it. Otherwise follow the recorded value into what it actually runs,
  per `init` Step 4 — including where that step tells you to **stop**, and to say what you didn't
  inspect. Any `--fix`, `--write`, or a script chaining into one mutates.
- **Plugin enablement** (project scope only). `.claude/settings.json`'s `enabledPlugins`, classified by the report-only
  `inspect` run in `../init/references/plugin-enablement.md` item 1. Three findings: **no** entry;
  **more than one**; and its `dead_key: yes`, resolved from the two **non-interactive** lookups
  only, never that item's ask. On `dead_key: unknown`, record no finding. A `settings.json` that
  doesn't **parse** is itself the finding: report it and don't classify past it.
- **Duplicate hook registrations** (project scope only). That same run's `plugin_hook_entries` count: `"hooks"` entries whose
  command resolves to a script under **this plugin's** `hooks/scripts/`.
- **The download reference** (project scope only). That same run's `download_reference: absent` is
  drift; `present`, `differs` and `none` are not.
- **The ignore block** (personal scope only). Run
  `sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/personal-ignore.sh" inspect --project-root .`.
  `block: partial` and `block: absent` are drift. `committed: no` is never drift; Step 3 reports it.
  On a non-zero exit, relay its line as a Step 3 line, never drift; Step 9 runs no `apply`.
- **The plan store.** When `docs.tasks` is `uncommitted`, run
  `../init/references/plan-store.md` § Inspect and record what it calls drift.
- **The `## Workflow` block.** Run
  `sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/workflow-block.sh" check --project-root .`. Its
  `file:` line names the text file. `state: absent`, `state: stale` and `state: unmarked` are
  drift. `state: broken` is a Step 3 line that relays the `broken:` line; never repair it in this
  run. Each `duplicate:` line is a Step 3 line. On a non-zero exit, relay its line.
- **The comments-style section.** Read the text file and the project's `CLAUDE.md` with the `Read`
  tool, never through a Bash command. A missing section **due an offer** under the condition in
  `../init/references/claude-md-sections.md` is drift; a project it is not offered to is never
  drift here. Absence is the only state to detect: don't diff it or re-render it.
- **The ESLint rule copy.** Run
  `sh "${CLAUDE_PLUGIN_ROOT}/tools/eslint/install-rule.sh" --check --project-root .`. Each
  `rule: stale` line is a Step 3 line, never drift: name its path, both versions and
  `/core-workflow:help` as the refresh. Report nothing for `rule: current` and `rule: absent`. On a
  non-zero exit, relay its line.

## Step 3: Report the drift, then stop if there is none

A compact summary of Step 2, grouped by the step that would act on each item. Include
available-but-not-installed packs as a single line (`available, not installed: <names>`), and any
suppressed declines as one more (`previously declined: <n> hunk(s) in <stacks>`). Add a line for each
stack the damaged plugin could not render (`<stack>: not rendered — plugin damaged`). If the
sequence file holds a numbered order list as `../plan/references/sequence-order.md` defines it, add
`sequence file: numbered order list — /core-workflow:plan offers to convert it to bullets;
the text file's next-task subsection states the order rule`. On Step 2's `committed: no`, add
`commit .gitignore`. Show these
lists on every exit below, and never ask about them. A no-op run must be cheap and must ask nothing.

"Nothing drifted" means exactly **"Step 2's list came back empty"** — no other condition.

- **Nothing drifted, and `configVersion` equals the installed `version`** — say "already current at
  `<version>` — nothing to migrate{, N previously-declined hunk(s) still suppressed}" and stop, writing
  nothing.
- **Nothing drifted, but `configVersion` is older or absent** — go straight to Step 6 for a
  `configVersion`-only write, then Step 10; skip Steps 4, 5, 7, 8 and 9. Ask nothing: a restamp isn't
  a decision the user makes.
- **Nothing drifted, but `configVersion` is *newer*** — write nothing at all. Say the stamp stays
  where it is: the installed plugin is behind this project, and a restamp here would lower it.

Every stopping case above is off when the user came here to change something specific — Step 5 handles
that even with no drift at all.

## Step 4: Ask only about what's genuinely new or changed

Every question here offers three answers, and the difference between the last two decides whether it
comes back:

- **a value**;
- **`null`** — "this project doesn't have that concept." Step 6 records it, and it is never asked
  again;
- **skip for now** — nothing is recorded, so Step 2 raises it again next run.

Default a decline to `null`; record "skip" only when the user says the answer is still coming.

Then ask about:

- **Each missing schema field**, with its default and what it controls from
  `../init/references/config-schema.md`'s prose.
  Where `init`'s interview step carries *procedure* that schema file doesn't, follow that step rather
  than improvising a thinner question: `packageManagerPolicy`'s default is **derived** from
  `packageManager` by the table in `init` Step 4, and `commands.check` must be read-only — inspect the
  candidate and everything it chains into, and offer a verify-only alternative if it mutates. For
  `commitGate`, say plainly that a config predating it means the pre-commit check no longer runs at
  all, and that `block` restores the old behavior exactly.
- **A recorded `commands.check` that mutates**, if Step 2 found one. Offer the same two ways out
  `init` Step 4 does — a read-only command already in `scripts`, or one the user names — and keep
  `null` valid. Say concretely what the current one does: it rewrites files behind each executor
  skill's verification, and under `commitGate: "block"` it does that mid-commit, committing stale
  staged content or aborting the commit outright. Leaving it is the user's call, not a default —
  and it converges: Step 6 records the kept command string as `checkMutationAck`, so Step 2 stops
  flagging it until `commands.check` itself changes.
- **`stackConfig` placeholder values** for stacks being added this run, plus any token Step 2 found
  unanswered on an already-active stack, plus every token Step 2's `re-ask:` line
  named — ask those for the path form, per `init` Step 3. The placeholder question is
  the exception to the three answers above: a glob can't use a `null`, so offer a value or "skip"
  per `init` Step 3 (a frontmatter token needs a real path — `null` isn't offered). Never re-ask a
  placeholder that has a recorded answer and renders to a glob that binds files.

  **For that last kind, read the stack's rule file before asking.** If the corresponding `paths:`
  entry there binds files, offer the path it implies as the recommended default and say it's what the rule already uses; a different answer silently churns that
  pack's `paths:` block on the next render.

**Don't offer available-but-not-installed packs here**. They are one line in Step 3's report; adopting one is
a Step 5 request.

## Step 5: On-demand changes the user asks for

What the user *asks* for, as opposed to what Step 2 found.

**A field they name.** Setting `docs.tasks` on a project that answered "we don't track tasks", filling
in a `null` `commands.check`, switching `commitGate`, adopting a pack Step 3 listed as available,
re-opening hunks Step 3 reported as previously declined (clear that stack's `packDeclines` entry, so
Step 7 offers them again). Change exactly what they name, leave every other recorded answer alone, and
let Step 6 write it. Two knock-ons:

- **Field-specific rules still apply** — filling in `commands.check` means inspecting the candidate
  for mutation exactly as Step 4 does.
- **Dependants come with it.** Setting `docs.tasks` brings the nested filename fields Step 2's gate
  skipped into scope. Clearing a directory field to
  `null` does the reverse: clear its filename fields (`docs.tasksIndexFile`/`docs.tasksSequenceFile`;
  `docs.featuresIndexFile`) in the same write — a filename under a directory the config no longer
  names is unreachable and is never asked again.

**A stack to add or drop.** Adding routes into that pack's placeholder questions (`init`'s per-stack
placeholder step, same rules) and Step 7 renders it. Dropping removes it from
`stacks`/`stackConfig`/`packDeclines` and asks before deleting the stack's rule file — and says what keeping the file means, because it
isn't "nothing": its rules still load by the changed file's path, so they
keep binding implementation, while `review` iterates `stacks` and stops covering them.

**Relay any hook advisory** `init`'s hooks step attaches to a pack — a hook the user must wire
themselves, which this plugin never writes. Relay it whenever a pack is added, however
it was adopted.

## Step 6: Write the config

Merge by default, show the diff, ask before overwriting — the same semantics `init` uses. Apply Step
2's `packageManagerPolicy` migration as part of that diff. Set `configVersion` to the installed
`version`, unless the recorded one is already newer (Step 0's last row) — never lower it. Carry
`extensions` and `hooks` verbatim, and `packDeclines` minus each key Step 2 called stale. Write `checkMutationAck` when Step 4's keep-it answer set it;
carry an existing one verbatim (it self-invalidates when `commands.check` changes).

Write **every** field resolved this run, including ones resolved to a default or to `null`.

To the carried `hooks`, add each of Step 2's `missing:` names as `true` and, on `exempt: absent`,
`capExemptAgentTypes` as `[]`. Change no set key.

When the diff holds only `configVersion`, switches or both (Step 3's restamp-only path included),
show and write it without asking.

## Step 7: Refresh the rendered packs

Use the renders Step 2 already wrote, and only the packs Step 2 called drift. A pack Step 2 could
not render (its exit 4) gets its render now — same command, its tokens answered at Step 4 and
written at Step 6. Ask before writing each
one — but when several drifted, **ask once**: one multi-select carrying every file and its per-file
choice, not a question per pack.

Read `${CLAUDE_PLUGIN_ROOT}/skills/init/references/rendered-packs.md` now, and follow its
"When the project already has the file" section for every file you write.

**Check a template-gained hunk against what the project already has before offering it** — the
project's own rule files and the
other active packs. A gained section duplicating an existing rule at the same scope is a bad merge:
name the overlap in the offer rather than presenting it as pure gain. Keep an accepted hunk's text
**verbatim**.

**Record every declined hunk** under `packDeclines.<stack>` — a per-file "keep as-is" in the batched
ask declines every gained hunk in that file, and each gets its own record: its anchor — the heading line, the literal
`paths:` entry, or for a hunk under neither, the enclosing heading plus the hunk's first line — and a
few words on why. The anchor is what Step 2 matches next run, so pick the form that will still name
this hunk then. Write it back with Step 6's config semantics.

## Step 8: The text file

When Step 2 called the `## Workflow` block drift, run:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/workflow-block.sh" apply --project-root .
```

Run it also when this run changed `stacks` or a `docs.tasks*` field, after Step 6 wrote the
config. Relay its `result:` line and each `duplicate:`, `dropped:` and `retired:` line. After a
`dropped:` line, tell the owner once that the old section held the sentence and the block does not.
Say that one they still want goes below the end marker. A `retired:` line is earlier plugin
wording and needs nothing. Ask nothing; never write either kind back. On a non-zero exit, relay its line. Never write or edit the section by hand.

**The comments-style section** — if Step 2 found it due, offer it as
`../init/references/claude-md-sections.md` says, never append it unasked; a yes appends it to the
text file. Record a no under `packDeclines.workflow` as that file says, written as Step 7 writes a
pack decline. Leave an existing convention untouched. **Append-only:** never re-render or diff it;
Step 10 names only the append. If the owner wants the current wording, that's a Step 5 request.

## Step 9: Settings, the ignore block and the plan store

**Project scope.** Ensure the `enabledPlugins` entry for this plugin in `.claude/settings.json` —
**read `../init/references/plugin-enablement.md` item 1 and follow it as written**, both its file
handling and its ordered resolution of the `<plugin>@<marketplace>` key. When Step 2's
`download_reference:` was `absent`, `enable` runs with `--share` as item 1 says.

**Repair, not just prevention.** If two or more `core-workflow@…` entries are present, the plugin is
enabled twice right now and every one of its hooks is registered twice. Report both keys, ask which to
keep, then remove the other — not adding a third is not a fix.

Never write this plugin's hooks into `settings.json`. Run that same file's item 2 on any `"hooks"`
block: it removes only this plugin's entries.

**Personal scope.** Read and write nothing in `.claude/settings.json`. When Step 2 found the ignore
block partial or absent, run:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/personal-ignore.sh" apply --project-root .
```

Relay its lines, then run it again with `inspect` instead of `apply`. If either run fails, relay
its line.

In both scopes: if `docs.tasks` is `uncommitted`, run `../init/references/plan-store.md` § Apply.

## Step 10: Summary

```
Scope:     {project|personal}
Config:    {config} — configVersion {old|absent} → {new}; fields added: {list|none}{; changed on request: {list}}{; commands.check replaced — the recorded one mutated}
Rules:     {rule file} — {merged|overwritten|unchanged|added|kept, user declined|not rendered — plugin damaged (exit {5|8})}{; N hunk(s) declined, recorded}
CLAUDE.md: {text file} — ## Workflow {created|appended|updated from v{old}|unchanged|converted, N sentence(s) dropped|not written — {the script's line}}{; ## Comments appended|; ## Comments declined, recorded in packDeclines.workflow|; ## Comments not offered}
Hooks:     {personal scope: from your own install of the plugin, settings.json not read or written|enabledPlugins {added as {key}|already present|N duplicate entries resolved, kept {key}|dead key {old} → {key}|dead key {old} kept, user declined}{; removed N duplicate plugin hook entries}{; download reference {added|present|kept, differs from the known source}|; no download reference written — {reason}}}
Extensions: {{N slot file(s) stale — {path} ({definition}), …; rewrite: `/core-workflow:help`}{; N missing — {path}, …}|current|none registered}
Available: {packs not installed, or "none" — adopt one by asking}
Declined:  {N hunk(s) suppressed from packDeclines ({stacks}) — re-open by asking|none}
Left as-is: {fields skipped for now, anything the user chose not to migrate}
Ignore:    {added {patterns}|already complete|not written — {its line}}{; commit .gitignore}
```

Write the `Ignore:` line in personal scope only.

Then state any **behavior change** the user now lives with — a flipped default is the headline, not a
footnote. Name the setting, what changed, and the value that restores the old behavior.

If the repository root has no `.claude/skills/verifier-*/SKILL.md` and the project ships something
to drive (an app, a CLI or a server), offer `/core-workflow:verify-kit` in one line. Never run it,
and never open or write a kit.
