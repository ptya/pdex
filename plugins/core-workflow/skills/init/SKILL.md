---
name: init
description: |-
  Bootstrap this workflow plugin into the current project — asks the scope (project or personal), interviews the project for its conventions, writes the config, renders the confirmed stack packs into rule files, and wires up hooks/CLAUDE.md.
  TRIGGER when: user says "init", "bootstrap", "set up the workflow here", or installs this plugin in a new project for the first time.
  Safe to re-run any time for a full re-interview — always asks before overwriting existing files.
  DO NOT TRIGGER when: the project already has a config and the goal is to pick up a plugin upgrade (new fields, refreshed stack packs) — that's /core-workflow:update, which migrates without re-asking recorded answers.
---

# Init: Bootstrap the Workflow in This Project

`init` creates the config, the rule files, the `CLAUDE.md` sections and, in project scope, the
`enabledPlugins` entry, from an interview. `update` migrates those files. Who writes an extension
file and the config's `extensions` key: the extensions section of `references/config-schema.md`.
Keep the config JSON.

The config's full shape — every field and what it controls, the optional keys the example omits,
and the `stackConfig` → pack-placeholder mapping table — lives in `references/config-schema.md`
(relative to this skill file). Read it where the steps below say to; never reproduce a field or a
mapping row from memory.

## Step 0: The scope, and an existing install

Run each script below `--help` first, as a plain Bash step, never from a bang-backtick injection
block. Run the lookup:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .
```

If it prints a `main:` line, say that the config is in the main checkout and name that folder.
Tell the owner to run `/core-workflow:init` there, and stop before any question and any write.

Act on its `scope:` line; a config that does not parse still prints one.

| `scope:` | Do |
| -------- | -- |
| `none` | Ask the scope question, before any other question and before any write. |
| `project` or `personal` | An existing install: run `validate-config.sh` below. A full re-init keeps this scope and asks no scope question. |

The scope question has exactly these two options and no default:

- "Personal: only you; the files are gitignored, and `.gitignore` gains the lines."
- "Project: the team, tracked files."

The answer, or the scope of the existing config, is **the scope of this run**. Take every path
this skill writes from the lookup or a script's `file:` line, never from memory:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root . \
  --path <kind> [--name <stack>] --scope <the scope of this run>
```

Kind `config` gives the config, `rule` with `--name <stack>` a stack's rule file, and `text` the
text file.

On an existing install the config is the file the lookup's `config:` line names. Read, merge and
write that file, pass it wherever a command takes `--config`, and never write a second config.

On an existing install, run, with `--config` set to the lookup's `config:` path:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/validate-config.sh" \
  --config <config> --plugin-root "${CLAUDE_PLUGIN_ROOT}"
```

Absent and unparseable are its own two exits, not failures; fix anything else it names and re-run.

On `config_present: yes`, say so. Name the scope, and the `config_version:` it reports (or
"pre-0.6" when absent) alongside `installed_version:`. If the lookup printed an `ignored:` line,
say in one line that the personal config is ignored. Point the owner at
`/core-workflow:update`. Offer
an explicit override in the same breath ("full re-init" re-asks everything); take it at face
value if they choose it.

On `config_parses: no` the report stops there and so do you: say that it's
corrupt, quoting its `jq:` line, and give both ways forward rather than picking one: a full re-init,
which re-asks everything, or repairing the JSON by hand, then `/core-workflow:update`.

On a full re-init, keep every diff-and-ask that a step below names.

## Step 1: Inspect the project (hints only, never a gate)

Try to read, in this order, and note what you find — **but treat all of this purely as a
pre-fill hint for Step 2/3's questions, never as a reason to skip asking them.** If detection
finds nothing, ask the full question set with no pre-fill.

- `package.json` — `dependencies`/`devDependencies` (for stack guesses), `scripts` (for command
  guesses), `packageManager` field. If absent, skip this file entirely, note "no package.json yet,"
  and move on — do not error, do not stop.
- Lockfile presence (`pnpm-lock.yaml`, `package-lock.json`, `yarn.lock`, `bun.lockb`) — package
  manager guess.
- `pyproject.toml` / `requirements*.txt` / a `manage.py` — a Python backend and its dependencies.
- `.mise.toml` / `.tool-versions` — whether a `runner` prefix like `mise exec --` is in play.
- Existing `docs/` folder structure, existing root `CLAUDE.md`, existing `.claude/` directory.
- Local workflow-customization artifacts (a hint for Step 10's extension line,
  never a gate): a project-local `.claude/skills/` or `.claude/agents/` overlapping this plugin's,
  a `.claude/directives/` directory, or a curated known-issues / recurring-bugs doc.

Map dependency names to stack-pack guesses (pre-fill only):

| Dependency                         | Stack pack     |
| ----------------------------------- | -------------- |
| `@rocicorp/zero`                    | `zero`         |
| `svelte` at major version 5         | `svelte5`      |
| `react` (any version)               | `react`        |
| `django` + `djangorestframework`, or a `manage.py` | `django`   |
| SvelteKit + any server routes       | `sveltekit-api`|
| `drizzle-orm`                       | `drizzle`      |
| a CSS custom-property/token file, or `tailwindcss` | `css-tokens` |
| `@inlang/paraglide-js`              | `paraglide`    |
| any login/session/OAuth code        | `auth`         |
| an e2e framework dep (`@playwright/test`, `cypress`, `webdriverio`, …) | `e2e` |

## Step 2: Confirm stacks — always ask the full list

Regardless of what Step 1 found, present **every** stack pack that exists under
`skills/init/stacks/` (read that directory — don't hardcode the list here) and ask the user to
confirm which apply to this project. Use
detected dependencies to pre-select the likely answers (via `AskUserQuestion` defaults/labels
noting "detected" where applicable), but the question must always be asked — never silently
decide "no package.json ⇒ no stacks" or "dependency not found ⇒ skip asking."

Also ask an open-ended "anything else stack-specific I should know, or another convention not
covered by an existing pack?" — free text, recorded as a note even if no pack matches it yet (that
note is for the human, not written into config).

## Step 3: Per-stack placeholder answers

For each confirmed stack, read `skills/init/stacks/<stack>.md` (relative to this skill file) and
find its `{{PLACEHOLDER}}` tokens. Ask the user for each one, pre-filling a suggested value from
Step 1's detection where plausible (e.g. if `package.json` names the workspace directory), but
always ask — don't silently accept a guess. If the user doesn't know yet or hasn't decided, accept
"skip" and leave that value as a generic fallback phrase already present in the template — except
a token that appears in the pack's `paths:` frontmatter, which has no fallback that can bind
files: for those, take a real path or a `**/…` glob, or leave the stack out of `stacks` for now.

**A token that appears inside a pack's `paths:` frontmatter needs a real repo-relative path, not a
build-time alias** like `$lib/zero`. Ask those tokens in path form: `apps/web/src/lib/zero`, or a
`**/lib/zero` glob when the layout varies.

## Step 4: Commands

Ask for `check` and `test` commands. Pre-fill suggestions from `package.json`'s `scripts`
and the detected package manager/runner — but if `package.json` has no `scripts` yet (or doesn't
exist), don't skip the question: ask plainly, and accept "not yet decided — leave null" as a valid
answer for either.

**`check` has a constraint the others don't: it must be read-only / non-mutating** — no `--fix`,
`--write`, or a script that chains those, directly or transitively. See
`references/config-schema.md`'s note on `commands.check`. So when pre-filling `check` — from `package.json` scripts or from an
existing config's recorded value — **inspect the
candidate script before proposing it** — the named script plus the scripts it directly references in
that same manifest. **Stop there**, a workspace-wide `-r run lint` included. The signals are a `--fix`/`--write` flag or a
`:fix`-suffixed script name; when the chain leaves that manifest, say what you didn't inspect rather
than reporting the whole chain clean. When there is no manifest at all, nothing can be inspected:
ask what `check` runs, and say that is why you are asking. Do **not** silently record a mutating one.
If the obvious script (often literally named `check`) mutates:

- (a) offer a read-only command you can see in `scripts` instead — e.g. the same linter without
  `--fix`, `prettier --check`, `tsc --noEmit` or a `typecheck` script, `vitest run` — or
- (b) ask the user for a verify-only command, stating plainly why (it must not rewrite the files it
  is checking).

`null` remains valid if there's no read-only option and the user hasn't got one. This constraint
applies to `check` only — `test` is unconstrained.

Also confirm `runner`, the shell prefix every command runs behind (`"mise exec --"` and friends) —
pre-filled from Step 1's `.mise.toml`/`.tool-versions` detection, `""` when commands run directly.
Ask it like the rest.

### The commit gate

Ask which `commitGate` mode this project wants, presenting `off` as the default — and when
re-initing a config that predates the field, say first that this project's commits used to run
`commands.check` and that `block` is what restores that:

- **`off`** — the commit gate does nothing. Right for anyone working through this workflow's own
  skills, since they already verify before reporting a task done; asking to commit then costs
  nothing. The `commit` skill still runs `check` when the user's request asks it to.
- **`block`** — run `check` before every commit and refuse on failure. Choose this when commits are
  often made outside the workflow skills, or when a broken commit is genuinely costly.

Write the answer as a top-level `commitGate` string. If `commands.check` is `null` there is nothing
to gate either way — record `off` and don't belabor the question.

Also ask about `commands.lintFile`/`formatFile` (+ their extension lists) — ask plainly like the
other commands, `null` is valid; a detected linter/formatter is a pre-fill hint, never the gate
on asking. These *are* meant to mutate —
they run in the PostToolUse Edit/Write autofix hook, not the commit gate — so `--fix`/`--write` are
correct here, unlike in `check`.

### Package manager and its enforcement policy

Confirm the project's `packageManager` (pre-fill from Step 1's lockfile/`packageManager`-field
detection; ask if nothing was detected). Then **derive** the default `packageManagerPolicy` from it
— don't hardcode a fixed pair, and never write the deprecated `pnpx`:

| `packageManager` | Derived default rules (`forbid` → `useInstead`)                       |
| ---------------- | -------------------------------------------------------------------- |
| `pnpm`           | `npm` → `pnpm`, `yarn` → `pnpm`, `npx` → `pnpm dlx`                   |
| `yarn`           | `npm` → `yarn`, `pnpm` → `yarn`, `npx` → `yarn dlx`                   |
| `npm`            | `pnpm` → `npm`, `yarn` → `npm`                                        |

Present the derived list via `AskUserQuestion` and let the user confirm it, edit it (add/remove
rules or change a replacement), or disable enforcement entirely (write `null`). `null` is a valid
answer. Write the result as the array form shown in `references/config-schema.md`. The one-off-runner
replacement is the current form for that manager (`pnpm dlx`, `yarn dlx`) — never `pnpx`.

## Step 5: Doc/task-tracking conventions

Ask where (if anywhere) this project tracks: task/section docs, ADRs/decisions, a knowledge base,
debug logs. Offer "we don't track this" as a first-class answer for each — set that field to
`null`, don't invent a path. If the project already has a `docs/` structure, show what you found
as the pre-filled suggestion, but still ask (a project might have `docs/` for something unrelated).

Ask first where tasks live: local files, an outside tracker, or not tracked. If an outside tracker,
read `references/tracker-interview.md` and follow it. Otherwise write `docs.tracker` as `null`.

Offer `uncommitted` as the `docs.tasks` answer for plans that never reach git. The documents
then live in a per-repository store under the home folder, outside the repository. Step 6 creates
it.

If `docs.tasks` is configured and `docs.tracker` is `null`, ask what the sequence-ledger file and
the section-index file are called (`docs.tasksSequenceFile`, `docs.tasksIndexFile`) — pre-fill
`sequence.md`/`index.md` as the common-convention suggestion, but always ask, and accept "we don't
have one" as `null` for either independently (a project can have a sequence file with no separate
index, or vice versa).

Tasks are tracked as **GitHub-style checkboxes** in these files: `- [ ]` for an open task, `- [x]`
for one that's done and verified. Three file shapes are all valid; don't force a ledger file on a
project that doesn't want one. If `docs.tracker` is `null`, ask the project's shape and set its
fields:

- **(a) Multi-section** — one file per section under `docs.tasks`, plus a `docs.tasksSequenceFile`
  frontier ledger that names the active sections and what's runnable next.
- **(b) Single-index** — one phased checklist living in `docs.tasksIndexFile`, with
  `docs.tasksSequenceFile` left `null`. That index file *is* the task ledger; there's no separate
  frontier file.
- **(c) Section files only** — task files under `docs.tasks` and no ledger file of either kind, so
  **both** filename fields are `null`. The reading skills enumerate the directory in filename order.
  Never nudge the owner out of it, but confirm it is deliberate.
Likewise, if `docs.decisions` is configured, ask what indexes it (`docs.decisionsIndexFile`),
pre-filling `README.md`, `null` if there isn't one, and whether ADRs are drafted from a template
file (`docs.decisionsAdrTemplateFile`), pre-filling `ADR_TEMPLATE.md`, `null` if there isn't one.

Ask where the permanent specs of user-facing features live (`docs.features`) — the stories and
spec that outlive a task file — `null` if the project keeps none; when configured, ask what indexes
it (`docs.featuresIndexFile`), pre-filling `README.md`, `null` if there isn't one.

Last, follow `references/comments-interview.md`.

## Step 6: Write the config

Read `references/config-schema.md` (relative to this skill file) now for the full schema and field
semantics before writing the file — every field this run resolved goes in the shape it documents.
Then check that list against what Steps 2–5 asked, and ask now for anything it names that they
didn't cover: a field a newer version added has no interview step of its own. Skip what this skill writes or derives rather than asks
(`configVersion` below, `packageManagerPolicy` from Step 4), and any key whose parent concept this
project declined.

Create the config's folder if absent. If the config already exists, show the diff between old
and new and ask before overwriting — merge by default (keep prior answers for anything not
re-asked this run) rather than clobbering. One exception to "keep": when a parent was answered
`null` this run or a stack left `stacks`, clear its dependent keys — the `docs.*File` names under
a `null` parent, the dropped stack's `stackConfig` and `packDeclines` entries — in the same write,
and show that in the diff.

Always write `configVersion` set to the installed plugin `version` (read it from
`.claude-plugin/plugin.json` at this plugin's root — two levels up from this skill file, not a
project path).

Before the write, run (`--help` first, as a plain Bash step):

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/hook-switches.sh" list
```

Write a `hooks` object holding each name it prints as `true`, and `capExemptAgentTypes` as `[]`.
Keep every key an existing `hooks` object already sets. Never ask about a switch. If it exits
non-zero, relay its line and write no `hooks` key.

If `docs.tasks` is `uncommitted`, read `references/plan-store.md` and follow its § Apply
(`scripts/plan-store.sh`) and § Allow rules after the write.

**Migrate a legacy `packageManagerPolicy`** as part of this diff-and-merge: if the existing config
has the old single-object shape (`{ "forbid": …, "useInstead": … }`) or a `forbid` value that
packs multiple names into a regex alternation (e.g. `"(npm|yarn|npx)"`), rewrite it into the new
array of one-name-per-rule `{ forbid, useInstead }` objects — splitting an alternation into a
separate rule per name — and, while you're at it, replace a `pnpx` replacement with `pnpm dlx`.
Show this in the diff like any other change.

**Surface a missing `commitGate` on a re-run.** A config written before this field existed has no
`commitGate`, and the gate treats absent as `off` — a real behavior change. Step 4's gate question
carries that disclosure at ask time; write whichever mode the user picked there, never a silent
default.

## Step 7: Render the stack packs into rule files

Render every pack with `skills/init/scripts/render-pack.sh`. Never substitute a pack by hand. Read
its `--help` first, unless it is already in context.

Never create the rule file's folder; the render does. Then, for each confirmed stack, run:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/render-pack.sh" <stack> \
  --config <config> \
  --template "${CLAUDE_PLUGIN_ROOT}/skills/init/stacks/<stack>.md" \
  --out <rule file> --check-paths --project-root . --format
```

If the stack's rule file exists, set `--out` to a scratch path, read
`${CLAUDE_PLUGIN_ROOT}/skills/init/references/rendered-packs.md`, and land the render as its
"When the project already has the file" section says.

| Exit | Do |
| ---- | -- |
| 0 | Relay the lines it prints. Do not restate them. |
| 4 | It lists each Step 3 placeholder with no answer, with its `stackConfig` key. Ask for each, record the answers, and run it again. |
| 7 | The render is written, but a `paths:` entry binds no tracked file. Report each unbound entry. Offer once to fix the tokens its `re-ask:` line names, or to keep the globs as written. Keep the render in both cases. |
| 5 or 8 | The installed plugin is damaged. Read `rendered-packs.md` (path above) and do what its "When the installed plugin is damaged" section says. |
| other | Fix what the message names, and run it again. |

On a re-init, for each pack template whose stack was not confirmed this run, test whether the
stack's rule file exists. For each that exists, ask: keep or remove. Tell the owner that a kept file still
loads by path match, and that `review` does not cover it. Report the answer
in Step 10.

## Step 8: CLAUDE.md

After Step 6's write, run the renderer of `references/workflow-block.md`, which you never read or edit:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/workflow-block.sh" apply --project-root .
```

Relay its `result:` line and every `duplicate:`, `dropped:` and `retired:` line. If it exits non-zero, relay its line and go on.
Never write, edit or merge the `## Workflow` section by hand, and never edit between its markers.
On a `dropped:` line, tell the owner once: the old section held these sentences, the block does not,
and one they still want goes below the end marker. A `retired:` line, earlier plugin wording, needs nothing. Ask nothing; never write either kind back.

Then follow the comments-style section of `references/claude-md-sections.md`. Its file is the
one the `file:` line names; with no `file:` line, the lookup's `text` path. Read that file and the project's `CLAUDE.md` with the `Read` tool, never through Bash. In personal scope, never write the project's `CLAUDE.md`.

## Step 9: Hooks, or the ignore block

In personal scope, read and write nothing in `.claude/settings.json`. Run, after every other write:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/personal-ignore.sh" apply --project-root .
```

Relay its lines, then run it again with `inspect` in place of `apply`. On `committed: no`, Step 10
tells the owner to commit `.gitignore`. If either run fails, relay its line.

In project scope, never copy, merge, or reference `hooks/hooks.json` into the project's
`.claude/settings.json`. Do exactly these three things:

1. **Ensure the plugin is enabled** — write the `enabledPlugins` entry, resolving the
   `<plugin>@<marketplace>` key rather than assuming it.
2. **Migrate away any previously-written duplicates** — strip `"hooks"` entries resolving to this
   plugin's own `hooks/scripts/`.
3. **Remove the personal ignore block** — run:

   ```
   sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/personal-ignore.sh" remove --project-root .
   ```

   On `written: yes`, Step 10 names its `removed:` lines and tells the owner to commit
   `.gitignore`. On `written: no`, Step 10 writes `no personal ignore block`. If it fails, relay its line.

Read `references/plugin-enablement.md` now and follow both procedures as written — item 1's file
handling, ordered marketplace-name resolution and download reference, item 2's removal-and-prune
pass. Both procedures' mechanical halves run through
`scripts/settings-surgery.sh`, invoked exactly as that file gives it; every ask it names stays
yours. Fix what a non-zero exit names and re-run — never hand-edit `settings.json` instead.

If `zero` is an active stack, do **not** auto-wire a schema-regenerate-on-edit hook.
Instead tell the owner: "Your `zero.md` pack notes the schema-regenerate command; add a
PostToolUse hook yourself in `.claude/settings.json` if you want it to run automatically on schema
edits, using your actual schema file path." In personal scope, say "your untracked local settings
file" in place of `.claude/settings.json`.

## Step 10: Summary

Report what was created/updated/skipped:

```
Scope:   {project|personal}{ — kept from the existing config}
Config:  {config} (created|updated) — configVersion {installed version}
Rules:   {rule file} — {created|merged|unchanged|updated|skipped, existing kept|removed — stack not confirmed|kept, unconfirmed stack|not rendered — plugin damaged (exit {5|8})}
CLAUDE.md: {the file: line's file} — {## Workflow created|appended|updated from v{old}|unchanged|converted, {n} sentence(s) dropped|not written — {its line}}{; ## Comments appended|; ## Comments declined, recorded in packDeclines.workflow|; ## Comments not offered}
Hooks:   {personal scope: from your own install of the plugin, settings.json not read or written|provided by the enabled plugin (hooks/hooks.json), none written to settings.json; enabledPlugins {added as {key}|already present|N duplicate entries resolved, kept {key}|dead key {old} → {key}|dead key {old} kept, user declined|not written — settings.json does not parse}{; removed N duplicate plugin hook entries from a prior init, if any}{; download reference {added|present|kept, differs from the known source}|; no download reference written — {reason}}}
Switches: {n written | all present} in the config's `hooks` block; `false` switches that hook off
Stacks:  {list}
Not tracked: {docs categories set to null}
Commands left null: {list, or "none"}
Commit gate: {off|block} — {"the check does not run at commit time" | "commands.check runs before every git commit"}
Classifier: {decider|typesafe|none} — {"validators send the text they check to {Perplexity|TypeSafe}" | "validators send nothing; each check is handed to an agent"}
Ignore:  {added {patterns}|already complete|personal ignore block removed from .gitignore — {its removed: lines}|not written — {its line}|no personal ignore block}{; commit .gitignore}
Plan store: {the line `references/plan-store.md` gives}
```

Write `Ignore:` in both scopes, `Plan store:` if `docs.tasks` is `uncommitted`. Add
`; commit .gitignore` on `inspect`'s `committed: no` or `remove`'s `written: yes`. State the
commit gate even at its default.

Then close by pointing at slot extensions in one line, advisory only. Tell the owner: a project
adds review criteria, debug hints and the like as an extension file, which `/core-workflow:help`
writes on request. If Step 1 detected customization artifacts, name
them in that line. On a re-run, never change a registered extension file; name each whose
`formatVersion` header is older than its definition's.

If the project has an app, a CLI or a server to drive, also offer `/core-workflow:verify-kit`,
advisory only, never auto-run; if it has none, say nothing of it.
