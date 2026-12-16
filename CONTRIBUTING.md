# Contributing to pdex

This guide is for anyone who changes pdex: an outside contributor, the maintainer or an agent. It
starts with setup, how a change lands and where things are. Then come the design invariants, which
apply to every change, a section for each kind of change, and a checklist at the end. To report a
problem or ask for a change, open an issue at https://github.com/ptya/pdex/issues with its bug
report or change request form. An issue says what and why; how is settled when the work starts.
Ask a question or talk through an idea at https://github.com/ptya/pdex/discussions.

The repository is a Claude Code plugin marketplace (`.claude-plugin/marketplace.json`) with one
plugin, `pdex`, in `plugins/pdex/`.

## Set up a clone

1. Clone the repository and check out `dev`. All work happens on `dev`; `main` is built from it
   and takes no pull requests.

   ```
   git clone --branch dev https://github.com/ptya/pdex.git
   ```

2. Install the dev dependencies at the repository root. The suite fails without them.

   ```
   npm install
   ```

3. Enable the commit checks, once per clone:

   ```
   git config core.hooksPath .githooks
   ```

4. Install the plugin from your clone, so that a session reads your edits live. A marketplace
   added by a local path is a `directory` source, served from the working tree:

   ```
   /plugin marketplace add /absolute/path/to/your/clone
   /plugin install pdex@pdex --scope user
   ```

5. Have `jq` (the one macOS ships is fine) and a Node that runs `.ts` files directly.
6. Have `claude` on `PATH` and logged in. `mods.test.sh` runs `claude plugin validate` and
   `claude plugin test`; without the binary it skips. `claude plugin test` refuses while Claude
   Code's cached rollout switch for mods is off: start `claude` once with network access.
7. Only for a paid eval run (`evals/run.sh <case>`): coreutils `timeout` or `gtimeout` on `PATH`
   (stock macOS has neither), and a `claude setup-token` token ("Run it before you believe it").

## How a change lands

1. Create a branch from `dev`.
2. Find the section for your change below. The invariants and the checklist apply to every change.
3. Edit. Shipped files are under `plugins/pdex/`; everything else is dev-only.
4. Run the suite and the JSON checks ("Checklist before calling a change done").
5. If a shipped file changed, add its changelog lines under `## Unreleased` ("Publishing a
   change"). Never change the version.
6. If a skill file changed, run `/workspace-review` and the skill's eval case, or state the waiver
   in the commit message ("The dev-only check that asks for a review", "Run it before you believe
   it"). A skill file is any file under `plugins/pdex/skills/`: a `SKILL.md`, a reference, a
   bundled script, a slot definition or a stack pack.
   - The review check, `.claude/hooks/check-workspace-review.sh`, takes every path under that
     folder that the commit adds, changes or deletes.
   - The eval check, `.claude/hooks/check-eval-record.sh`, takes every such path inside a skill's
     folder (`plugins/pdex/skills/<name>/`) and asks for the record of a case that names
     `<name>`: a case of `init` for a stack pack. Its one exemption is a `configVersion`-only
     edit of `config-schema.md`.
7. Commit with the hooks enabled, and open a pull request against `dev`.

Every change reaches `dev` through a pull request, the maintainer's included. The green suite is
the gate: no review approval is required, and only the maintainer merges. The CI suite has no
`claude` binary, so `mods.test.sh` skips there. Before merging a change to a mod
(`plugins/pdex/hooks/mods/`, `.claude/skills/workspace-review-band/`), the maintainer runs the
suite locally with `claude` on `PATH`.

## Where things are

```
.claude-plugin/marketplace.json   the marketplace definition
plugins/pdex/                     the plugin
  .claude-plugin/plugin.json      the manifest; it holds the version
  skills/<name>/                  one folder per skill: SKILL.md, plus references/ or scripts/
    init/stacks/                  the stack packs
    init/references/              config schema and templates, read by init and update
    init/references/slots/        the slot definitions
  commands/                       prompt shorthands
  agents/                         the reviewer agents
  hooks/hooks.json                the hook wiring and the mod's module
  hooks/scripts/                  the hook scripts
  hooks/scripts/tests/            the suite; run-all.sh runs every *.test.sh there
  hooks/mods/                     the function-hook mod: verify summaries and the status band
  tools/validate/                 the validators: packs/ (one per validator) and controls/
  tools/eslint/                   the ESLint rule for agentic comments and its installer
  types/index.d.ts                the mod's state contract
evals/                            behavioural cases, their runner and result records
tools/                            dev tools: skill-usage.sh, ci/run-suite.sh, release/ (version, builds main)
.github/workflows/                suite.yml (the pull-request check), release.yml (release on a tag),
                                  forms.yml (issue forms to main)
.claude/                          this repository's own config, dev hooks and dev skills
.githooks/                        the commit checks
RUNTIME-PROSE.md                  the standard runtime prose follows
```

`main` holds `.claude-plugin/`, `plugins/pdex/` without any `tests` folder or `*.test.*` file,
the issue forms in `.github/ISSUE_TEMPLATE/`, `README.md`, `LICENSE`, `CHANGELOG.md`, `RUNTIME-PROSE.md` and a short `CONTRIBUTING.md` note.
Everything else is dev-only.

`/workspace-review` reads four sections of this guide as its procedure:

- "Reviewing this repo: what counts as a finding"
- "Keeping `init` and `update` in agreement"
- "Before you start: the design invariants"
- "A SKILL.md is a runtime prompt — rationale belongs here instead"

Tracked files cite other sections by name too. A heading is a contract: rename one only together
with its citations.

`.githooks/pre-commit` and `.githooks/commit-msg` first run `<git common dir>/local-hooks/<hook>`
when that file is executable, and stop when it fails. A clone without one runs the shared checks
alone. I keep a private-names check there; nothing in the repository needs it.

## Before you start: the design invariants

Each invariant names a defect class that returns whenever the invariant is ignored. None is a style
preference. Code and tests cite them by number.

1. **One config file per project, and one lookup for it: `resolve-config.sh`.** New code asks
   `plugins/pdex/skills/init/scripts/resolve-config.sh` for the config. It never names
   the file, adds a second lookup or hardcodes a fallback. The config's file name in each scope is
   a line of the scope list (invariant 11). The schema is
   `plugins/pdex/skills/init/references/config-schema.md`.
2. **Directories and the filenames inside them are both configurable.** Never hardcode a filename
   (`index.md`, `sequence.md`, `README.md`, `ADR_TEMPLATE.md`), even inside a configurable
   directory. Add a `docs.<thing>File` field to the schema. The suite runs
   `grep -rnE "\}(README|index|sequence|ADR_TEMPLATE)\.md" plugins/pdex/skills/`; run it
   yourself on any change to a skill that writes documents.
3. **Stack packs stay framework-honest.** If a pack's `paths:` follow one framework's file naming
   (SvelteKit's `hooks.server.ts`), parameterize the paths with a `{{PLACEHOLDER}}` or name the
   pack after the framework (`sveltekit-api`). Never label a pack "generic, no substitution
   needed" when it assumes one framework.
4. **No domain-specific business content in a stack pack.** A pack reads the same for any project
   on its stack. Generalize or cut what fits one kind of app ("money fields" in a database pack).
   Check the pack and its paired reviewer agent together: they drift apart when one is edited
   alone.
5. **The `## Reviewer` heading in each stack pack is a machine-parsed contract.**
   `/pdex:review` reads it verbatim from the stack's rule file, at the path
   `resolve-config.sh --path rule --name <stack>` prints, to decide which agents to launch. Keep
   the guard comment directly above it and the heading text exact. The paragraph under it opens
   with `Only with the pdex plugin:` and ends with `Without the plugin, skip this
   section.`, in the pack and in the render (asserted for every pack). A project-scope rule file
   is tracked, so agents without the plugin read it; the two phrases tell such an agent the
   paragraph does not apply.
6. **Never splice an externally-influenced value into a string handed to `sh -c`.** A spliced path
   is a shell-injection hole. To run a config-driven command against a file path, build the
   command as positional parameters (`set -- $runner; for word in $cmd; do ...; done; "$@"`).
   Never `sed`-substitute the path into a command string. The pattern is in
   `plugins/pdex/hooks/scripts/lint-format-file.sh`.
7. **Never write a bang immediately before a backtick in any markdown file**, not even to warn
   against it. Write **bang-backtick** in words. Claude Code runs bang-backtick substitutions in a
   `SKILL.md` before the model sees it, as a raw text scan that ignores code spans; the shell
   reports `command not found` and the skill fails to load. Backticking the bare bang is no
   escape: its closing backtick completes the sequence. The suite scans every `*.md` in the
   repository.
8. **A script that writes a project file writes it formatter-stable**: in the shape the project's
   formatter leaves unchanged. The format hook runs on Edit and Write only, so a file a script
   writes from Bash is never formatted, and the next `commands.check` fails on a file nobody
   edited.
   - In Markdown a script writes, surround each block with blank lines. A line directly after a
     `>` line is a lazy continuation that a formatter pulls into the quote.
     `finalize-stamp.sh --stamp` writes its stamp as its own block (`finalize-stamp.test.sh`).
   - Where no fixed shape fits every formatter config, the script runs the project's formatter.
     `render-pack.sh --format` runs `commands.formatFile` with the pattern of invariant 6
     (`render-pack.test.sh`), because quote style, indentation and print width inside a pack's
     code fences are project settings.
   - Exception: `settings-surgery.sh` writes `.claude/settings.json` in `jq`'s two-space shape and
     runs no formatter. Claude Code rewrites that file in that shape on every permission grant.
9. **A skill that relies on the personal `## Agents` section** (the block
   `/pdex:personal-setup` writes into the owner's `~/.claude/CLAUDE.md`) states what it
   does when that section is absent and names `/pdex:personal-setup`.
   `personal-setup.test.sh` asserts that such a skill names it.
10. **What can be checked mechanically is checked mechanically; prose carries only judgment.** A
    behaviour a script, a hook or a test can decide is never left to a model reading prose. A
    script resolves a path, a test asserts a shape, a hook is a gate, and a `SKILL.md` tells the
    model what to decide, never what to compute. The defect class: an instruction each reader
    fulfils differently, which no review round converges and no rewording fixes. Three
    consequences bind every change:
    - A review finding that is mechanically decidable becomes an assertion, not only a fix.
    - A change that adds runtime prose states why no script or test can carry it.
    - When cold runs follow an instruction inconsistently, move it into a script. Do not reword
      it first.
11. **The files of each scope are one list, `scope-files.tsv`, and a guard holds its readers to
    it.** `plugins/pdex/skills/init/scripts/scope-files.tsv` has one line per kind: the
    kind's project-scope path, its personal-scope path, and whether a linked worktree gets a copy.
    No skill, agent, script or hook spells a personal file name: a reader asks
    `resolve-config.sh --path <kind>`. The ignore lines (`personal-ignore.sh`) and the worktree
    copy (`worktree-personal-files.sh`) read the list, so a new line reaches them with no code
    change. One ignore line covers every kind under `.claude/` whose file name holds `.local.`,
    so a new kind there leaves the ignore lines as they are. Every kind in the list is asked for
    somewhere, and every kind asked for is in the list. The defect class: a file of one scope
    that the ignore lines, the worktree copy or a reader does not know. `scope-files.test.sh`
    asserts all of this; Claude Code's own local settings file and that one ignore line,
    `.claude/**/*.local.*`, are the names allowed.

## Adding or changing a skill

A change to a skill file needs a `/workspace-review` round ("Reviewing this repo: what counts as a
finding") and a run of the skill's eval case ("Run it before you believe it").

### What counts as a skill

- A skill is something a human invokes: by slash command, or by a prompt that matches its
  `description`. An agent may invoke it too.
- A skill that only other skills invoke is no skill. Its procedure becomes a `references/` file,
  read at the step that uses it. A skill no human uses is dropped.
- The rule covers the shipped skills, the dev skills under `.claude/skills/` and the
  `plugins/pdex/commands/` entries.
- `tools/skill-usage.sh` counts each skill's and command's runs in the local transcripts, typed
  and model-invoked apart, and lists the skills that never ran. It cannot tell a model call that
  another skill asked for from one a human prompt caused, so judge such a skill by hand.
- No skill reads another skill's `SKILL.md`. Skills share procedure only through a file under one
  skill's `references/`, which each reader names at the step that uses it (asserted).

### The shipped skills

The front page's command list gives each skill one line. This table is the fuller roster, and the
suite holds both to the skills folder.

| Skill | Purpose |
| ----- | ------- |
| `init` | Ask the scope (project or personal), interview the project, and write the config, the rule files and the text file's sections |
| `update` | Migrate an initialized project onto the installed plugin version: new config fields, re-rendered packs, hook wiring, without re-asking recorded answers |
| `plan` | Scope a new feature: interview, ground, compartmentalize, sequence. A user-facing feature is specified stories first, one story at a time, into the permanent spec under `docs.features` |
| `finalize-plan` | Harden a written plan into a spec a zero-context agent can execute, and stamp it |
| `review` | Run reviewer agents over the current diff, a commit range (`--range`) or another worktree (`--worktree`); `--report` writes the report to files and returns a short summary |
| `comment-audit` | Judge every comment in the project's tracked source files against the comment mode, in batches cut by file, and bring the text file's comments section to the mode. The verdicts go to `COMMENT-AUDIT-<date>.md`; no comment changes |
| `debug` | Triage and fix a bug, optionally with a debug log; with a verification kit, see the failure in the running app before the fix and the fix after it |
| `verify-kit` | Create or refresh a project's verification kit: the per-app launch-and-drive recipe under `.claude/skills/verifier-<app>/`. Create proves it once; refresh checks every feature file against source and drives every feature live |
| `commit` | Draft and make a commit, and say what was verified and what was not |
| `handoff` | Package this session's open findings into a self-destructing brief for a later session |
| `help` | Answer how the plugin works and which skill takes a request, from the plugin's own files; write a slot extension and its config entry on request |
| `lead` | Run another skill, or a brief, as the responsible lead: tiered delegation, assumption gates, escalation. With a verification kit, a verifier agent drives the app before each tick |
| `personal-setup` | Write the agent rules into the personal `CLAUDE.md` between two markers, and report whether the plugin is enabled at user scope |

### Adding a new skill

1. Create `plugins/pdex/skills/<name>/SKILL.md`.
2. Start with "Step 0: Load Project Config": run `resolve-config.sh`, read the file its `config:`
   line names (invariant 1), and with no config tell the user to run `/pdex:init` and
   stop. Stopping is the default. Eight skills go on without a config, and the suite asserts the
   list by name:
   - `commit`: `git commit` works in an uninitialized project, and refusing it is worse than
     committing without the verification notice.
   - `handoff`: it is needed in repositories `init` never touches. Every field it reads has an
     absent branch.
   - `plan`, `finalize-plan`, `review`, `lead`: the plugin must work from a user-scope install in a
     project that never ran `init`. They treat a missing config as every field `null`. `plan`
     answers in the chat when `docs.tasks` is `null`. `review` infers `stacks` from the dependency
     table of `init` Step 1, routes on the unrendered pack templates and marks those reviewers
     `inferred`. `lead` stops with a led skill whose own Step 0 stops, and asks for its gate
     commands at the first item that needs them.
   - `help`: a question about the plugin needs no config. An extension request stops by
     `config-schema.md`'s extensions section.
   - `personal-setup`: it reads no project config and runs in any directory.

   Such a run leaves no trace of the plugin in the repository, except a handoff brief it is asked
   to write. Add a ninth only for a skill that
   is useful with no config at all, and update the asserted list.
3. A config that is present and does not parse: a skill that writes the config (`init`, `update`,
   `help`, each at its Step 0) stops, because a merge computed from a partial read drops the
   project's other keys. A reading skill needs no rule for it until a run shows it misbehaving
   (`handoff` has one: it goes on as if every field were `null` and says so).
4. Every project-specific value is a config field, never hardcoded prose. The rule the suite pins
   in these words: "add it to config-schema.md AND to init's interview steps so it actually gets
   asked". Every skill but the writers reads only, and treats `null` like absent ("Who writes
   project state"). Then decide what `update` needs:
   - A plain new field (`commitGate`, `classifier`) needs nothing: `update` asks about any schema
     field a config lacks.
   - A field the plugin writes without asking (`configVersion`, `packDeclines`), or one another
     step owns (`stacks`), needs a carve-out in the missing-fields list of `update` Step 2 and its
     key in the matching list in `skills-invariants.test.sh`. Without it the owner is asked for a
     value they do not supply, or asked twice.
   - A field that flips a default needs `update` Step 4 to say what changed and which value
     restores the earlier behaviour (`commitGate` is the worked example). An older config keeps the
     earlier behaviour only by lacking the field, so the flip otherwise ships silently.
   - A new constraint on an existing field ("`commands.check` must be read-only") needs a check on
     the recorded value in `update` Step 2, because every recorded value predates the rule. This
     is the only reason `update` re-opens a recorded answer.
5. Ask for a `null` location only when the run needs it: in the step that uses it, conditioned on
   the item that needs it, never in Step 0 (`handoff` Step 2 is the worked example). A Step 0 ask
   interrogates every project that declined the field, on every run. Say how the user stops being
   asked. If that is `/pdex:update`, also say to name the field there: a `null` is a
   recorded answer that `update` never raises on its own (asserted).
6. A skill that writes code or project documentation names, at the step that writes, the section
   of `../review/references/comment-style.md` that the lookup's `comments:` line names ("The
   comment-style rule"). A skill that writes neither goes into `comment_style_exempt` in
   `skills-invariants.test.sh` with its reason. The suite fails a skill that does neither, and an
   exempt skill that cites.
7. Add the skill to the front page's command list (`README.md`) and to the table in "The shipped
   skills" (the suite checks both).
8. Add a `skill_budget` entry in `skills-invariants.test.sh`, a little above the file's real word
   count. A skill with no entry has a cap of `0` and fails.
9. Add an eval case that names the skill ("Run it before you believe it").
10. Add its changelog line ("Publishing a change").

A skill only this repository needs goes in `.claude/skills/<name>/`, never under
`plugins/pdex/skills/`. `/workspace-review` is the worked example. Of the rules above only
two bind it: a `dev_skill_cap` entry in the suite, and a name equal to its directory. Repo-wide
invariants (7 among them) bind it too. It has no entry in the front page's command list or in
"The shipped skills", and reads no workflow config.

### A SKILL.md is a runtime prompt — rationale belongs here instead

- The skill says what to do; this guide says why. Every word of a `SKILL.md` is paid on each
  invocation and competes with the instructions for the model's attention.
- A skill keeps a reason in two cases only: the model must say it to the user, or the model needs
  it to choose between two paths.
- The suite bans, in every file a run loads, phrases whose only use is narration: this guide's
  name, the suite's name, a numbered invariant, a review round, a defect once shipped, an "as of
  0.N". The `narration` validator judges what that assertion can only pattern-match.
- Prose about a project's state is allowed ("previously declined", "a config that predates 0.6",
  "a stack no longer in `stacks`"): it is the vocabulary of a migrating skill.
- Two places are exempt because their subject is this repository: a bundled script's source (a
  skill runs it through `--help` and never reads it) and the dev skills.
- The suite caps each `SKILL.md`'s word count. When a cap trips, move prose here. Do not delete
  it. Raise a cap only when the skill gained real instructions, and say so in the commit message.
  A justification appended to a runtime file enlarges what the next review reads, so the file
  grows without bound.
- This guide and every document in the repository follow the documentation rule of
  `plugins/pdex/skills/review/references/comment-style.md`: each rule, its reason and its
  limits in the present tense, with no account of how a rule arrived. History belongs in the
  commit message. The suite holds narration markers at zero in the dev docs, and the `history`
  validator judges the rest at review time.

### The runtime prose standard and its ratchet

Runtime prose follows `RUNTIME-PROSE.md`, the standard at the repository root. It is a controlled
language: one instruction per sentence, the condition first, a table for exit codes, no reasons,
one term per concept, a short list of normative words, each rule once, no description of what a
script computes. Its term for the person who decides is *owner*, as in the machine contracts
(`## Owner questions`, the `ownership` validator's `owner` rows). The standard is its own file
because it has two readers: this section and `/workspace-review` Step 0.

`plugins/pdex/hooks/scripts/tests/prose-ratchet.mts` counts each checkable rule per
runtime file and reads its word lists and glossary from the standard. `prose-ratchet.test.sh`
compares the counts with `prose-ratchet.baseline` in the same folder.

- A count that rises fails. Rewrite the new prose.
- A count that falls also fails, until you record it:
  `node plugins/pdex/hooks/scripts/tests/prose-ratchet.mts --lower`. That command never
  raises a count, so a gain cannot be spent again.
- Raise a count only by editing the baseline by hand, in the commit that justifies it. The one
  allowed case is a new block the suite asserts identical across files, which the shared-run
  count cannot tell from a copied rule.
- The ratchet is not an absolute check: existing prose is rewritten when it is touched, never in
  one sweep.
- `plugins/pdex/hooks/scripts/tests/fixtures/prose-ratchet/canary/` breaks every metric
  once (`--canary` measures those files alone). A new metric gets its canary violation in the same
  change.
- The `narration` validator is the standard's judgment half. It runs at `/workspace-review`
  Step 6, not in the suite.
- If a rewritten rules or guidance section misbehaves, suspect rule 4 or rule 6 of the standard
  first.

### The size ceiling, and where a skill's prose goes

Every skill, shipped or dev-only, stays under 500 lines and about 5,000 tokens (about 3,750 words
here), the ceiling of the agent-skills spec
(https://blog.memoryplugin.com/what-are-agent-skills/#what-makes-a-skill-good). The suite holds the
ceiling above the per-skill caps and on the cap table itself. `update` alone is over it,
held at its present number: pay it down, never raise it. No new skill is exempt.

The ceiling drives placement:

- **The body** holds the skill's unconditional step spine, every decision it makes, and whatever
  only this skill reads.
- **`references/`** holds shared data and shared procedures. Each file is named by an explicit
  read-instruction at the step that uses it, has a `reference_cap` entry in the suite and is
  named in its owning `SKILL.md`.
- **A script** holds deterministic mechanics: a step whose output is computed, not judged
  (`render-pack.sh` is the model case). A script is earned by a fully computable step.

The anti-split rule:

- Never split a skill that fits for size. A spine that loads on a condition is a reliability
  regression. Extraction for size is only for a skill over the ceiling, and it moves only a
  passage a second reader shares.
- One exception: a skill at the ceiling may keep a single-reader passage in `references/` when
  the step that uses it reads it unconditionally, at a fixed point. `init`'s
  `comments-interview.md` is that case.
- A passage a second skill reads moves into `references/` at any size, and the step that used it
  opens with an unconditional read.
- A step whose procedure a second skill reads keeps its heading and its own passages in
  `SKILL.md`.
- A conditional load of conditional content is fine: `plan` reads its story procedure on one
  branch only.
- The `## Step 0.5: Load Project Slot Extensions` block stays duplicated in each skill that has
  it, and the suite compares the copies whole. It is unconditional instruction, so `references/`
  is closed to it; it computes nothing, so a script is closed to it.

### Shared references of `init` and `update`

`plugins/pdex/skills/init/references/` holds what `init` and `update` both need. Each
skill names a file at the step that needs it. `plugins/pdex/skills/init/references/config-schema.md`
documents every config field.

| File | Holds |
| ---- | ----- |
| `config-schema.md` | the JSON example, each field's meaning, the optional keys, the `stackConfig` to placeholder table |
| `claude-md-sections.md` | the sections of the text file: the `## Workflow` block and the comments-style offer |
| `workflow-block.md` | the `## Workflow` template; only `workflow-block.sh` reads it |
| `plugin-enablement.md` | the ordered `<plugin>@<marketplace>` resolution and the duplicate-hook removal |
| `rendered-packs.md` | what a damaged plugin's render exit means, and the merge into an edited rule file |
| `plan-store.md` | the two `plan-store.sh` calls and the allow rules of `init` |
| `tracker-interview.md` | the tracker questions; `init` Step 5 reads it on a tracker answer only |
| `comments-interview.md` | the comment-mode questions; `init` Step 5 reads it on every run, and `update` never asks the field |

- `references/` never holds a skill's own step spine or its decisions about what to write.
- **The anti-drift rule.** A skill that needs the config schema or the stack list carries no copy.
  `update` reads the field list from `config-schema.md`, lists
  `plugins/pdex/skills/init/stacks/` for packs and reads slot definitions from
  `plugins/pdex/skills/init/references/slots/`. Two copies drift apart.
- `init` Step 6 sweeps the schema for fields its interview never asked. Do not add a suite check
  that `init` names every field: it would force a copy of the schema into `init`.
- `update` never paraphrases how `init` does something. Where an interview step carries a rule
  the schema lacks (`packageManagerPolicy` derived from `packageManager`; `commands.check`
  inspected for mutation), `update` points at that step. The suite asserts that `update` cites
  `../init/references/*` and never `../init/SKILL.md`.
- A step citation is a contract. The suite resolves each `` `<skill>` Step N ``,
  `` `plan` Phase N `` and `` `<skill>`'s <Heading> section `` citation in every citing file, this
  guide included. After renumbering a skill, run the suite.
- A state-grid row names a file both skills read, never text inside one skill's prose. The shared
  files stop the two skills disagreeing about the field list, a template's sentences or the
  marketplace lookup order. What to do with them stays the state grid's job.

### Bundled scripts: invoked as a black box

A bundled script lives under a skill's `scripts/` folder (two live under
`plugins/pdex/tools/eslint/`). Its `--help` is its contract: flags, output lines and exit
codes. This guide holds only the rules a change to a script must keep.

**Rules for every script**

- **Invocation.** A skill runs `--help` first and never reads the source into context. Callers
  always invoke through `sh`; the exec bit is never trusted. Never invoke a script from a
  bang-backtick block (invariant 7): a script the block cannot find fails the whole skill's
  activation (github.com/anthropics/claude-code/issues/12178).
- **Errors.** A script gives each failure its own exit code and a message that names the config
  key, token or template line at fault. The skill fixes and re-runs. It has no prose fallback: "do
  it by hand if the script fails" brings back the paraphrase risk the script removes.
- **Paths.** A cross-skill call goes through `${CLAUDE_PLUGIN_ROOT}`. Never write state under it:
  the root changes with each plugin update, so every output path is the project's, passed as an
  argument. Quote the path word and every argument that holds the placeholder:
  `sh "${CLAUDE_PLUGIN_ROOT}/skills/<name>/scripts/<file>.sh" --flag …`. Claude Code substitutes
  the placeholder as text, so an install path with a space splits an unquoted word. A backticked
  bare path that only names a file to read stays unquoted. The suite flags the unquoted form in
  every plugin `.md`.
- **The user-level settings path.** A call that needs it passes `--user-settings`, and the script
  derives the path. A headless session refuses a command holding a default-value expansion such
  as `${CLAUDE_CONFIG_DIR:-$HOME/.claude}`, and a model that types the path by hand writes to the
  default folder. The suite holds that no skill line names `settings.json` with
  `CLAUDE_CONFIG_DIR`, `HOME/.claude` or `~/.claude`.
- **Data from prose.** A script reads its data from the reference prose at run time and resolves
  that file from its own directory. `validate-config.sh` reads the field list from the JSON
  example of `config-schema.md` (one level into each object, except `stackConfig`);
  `render-pack.sh` reads the key to token mapping from that file's table. An empty read makes
  every check pass, so the suite asserts that the script names the file, that the table has the
  `Renders as` column, and each script's test pins the missing-reference exit.
- **Parity where duplication is unavoidable.** `update` may not cite `init/SKILL.md`, so it
  carries the renderer call literally, and the suite compares the two calls as one command.
- **Runtime floor.** Every script under a skill's `scripts/` and every hook entry point is POSIX
  `sh` plus `jq`: each must start at once and never fail for a missing runtime. Not Python. Five
  hooks pipe the payload to a Node `.mjs` worker (`verify-summarize-gate.sh`, `screenshot-cap.sh`,
  `no-workflow-messages.sh`, `turn-cap.sh`, `lead-gate.sh`), and filter in `sh` first where they
  can, so most Bash calls start no Node. `plugins/pdex/tools/validate/` is the second
  tier, Node and TypeScript: it runs at a named step, makes concurrent network calls and needs its
  transport stubbed in tests.
- **`check_scripts_dir`** in the suite runs for every plugin and dev skill. It asserts: each
  `scripts/<file>.sh` pointer in the `SKILL.md` resolves; the owning skill names each script at
  the step that runs it; each script parses under `sh -n`; each has a test file, whose name
  `script_test_file()` derives (`<script>.sh` gives `<script>.test.sh`).
  - A file whose name starts with `_` is a library. It needs no pointer and no test of its own,
    and a script beside it must source it.
  - A script that lands before the step that runs it is listed in `SCRIPTS_NOT_YET_NAMED` and
    leaves the list in the change that names it.
  - A script a person runs by hand is listed in `SCRIPTS_RUN_BY_HAND`, and its `SKILL.md` does not
    hold its name: a name in the skill reads to an agent as a step to run.
- A script that reads a document has tests for the document missing and for it present and
  unparseable. The unparseable branch is the one that degrades silently.

**One definition, many callers**

| Definition | Decides | Callers |
| ---------- | ------- | ------- |
| `resolve-config.sh` | the config, its scope, the plans folder, the `tracker:` and `comments:` lines, and each kind's path from `scope-files.tsv` | every skill but `personal-setup` and, through `lib-hook-config.sh`, every hook |
| `tracker.jq` | what a valid `docs.tracker` is | the lookup, `validate-config.sh`, `count-tasks.sh` |
| `_tracker-pattern.sh` | the test of a key pattern (`grep -E`, the pattern as one argument) | the same three |
| `comments.jq` | what a valid `comments` field is | the lookup, `validate-config.sh`, `comment-style-reminder.sh`, `list-comments.sh`, `install-rule.sh` |
| `_repo-key.sh` | the per-repository key | the lookup, `plan-store.sh` |
| `comment-forms.awk` | the comment scan | the reminder hook, `list-comments.sh` |
| `hook-switches.sh` | the hook switch names, derived from the scripts that source `lib-hook-config.sh` | `init` Step 6 (`list`), `update` Step 2 (`check`) |

- None of the callers holds a rule of its own. A new caller sources or runs the definition.
- For an invalid `docs.tracker` or `comments` field the lookup prints `tracker: invalid` or
  `comments: invalid`, names the fault on stderr, prints every other line and exits 4. A reader
  that needs only the config still gets it.
- With no config the lookup prints `comments: default`. It never prints `publicEntries`: a caller
  that needs the globs runs `comments.jq` itself.
- The evidence project key of
  `plugins/pdex/skills/verify-kit/references/kit-contract.md` names the main-worktree
  path the plan-store key starts from. The plan store appends the project's path below that top.
  So two apps in one repository share an evidence root and never a plan store.

**What each script owns**

- `validate-config.sh` computes what a config is and writes nothing. The merge both skills
  perform is a conversation, so it stays in the skills.
- `render-pack.sh` substitutes a pack's tokens, strips its authoring comment and checks its
  rendered `paths:`. Its exit 7 (rendered, and a `paths:` entry binds nothing) is a conversation
  the skill owns, never a hard failure.
- `settings-surgery.sh` holds the deterministic halves of the two `settings.json` procedures of
  `plugin-enablement.md`, which holds every call once for both skills. Its `allow-store` call
  adds the two plan-store allow rules to the user-level settings file: it refuses a store root a
  rule cannot name, follows a symbolic link, keeps the file's mode, and writes nothing when both
  rules are there.
- `plan-store.sh` creates the per-repository plan store under the home folder for a project whose
  `docs.tasks` is `uncommitted`. It is idempotent, writes nothing inside the project and never
  moves or deletes anything. Its one refusal, a path of the wrong kind in the way, is the calling
  skill's conversation.
- `hook-switches.sh` writes nothing. The skills write the config's `hooks` block with Edit or
  Write, so the format hook formats it (invariant 8).
- `personal-ignore.sh` reports and writes the block of `.gitignore` that ignores the personal
  files, and says whether `.gitignore` is committed.
- `workflow-block.sh` owns the `## Workflow` section of the text file. It renders the section
  from `workflow-block.md` and the config, between a begin marker that carries the plugin version
  and an end marker. A section rendered by hand varies between runs; a script gives every project
  with one config the same bytes. The project's own text sits below the end marker, so a replace
  never judges which lines are the project's. Rule files keep the judged merge
  (`rendered-packs.md`), because projects edit inside them.
- `plugins/pdex/skills/comment-audit/scripts/` holds `list-comments.sh` (one row per
  comment block the mode names, or with `--all` every block the noise test keeps),
  `comments-section.sh` (reads and replaces the comments section of a text file, with the
  plugin's text read from `comment-style.md` at each run and no copy held) and
  `count-findings.sh` (checks the findings file against the list it runs itself, so the session
  keeps no list file). `count-findings.sh` does not check that an outcome agrees with its cause.
- `plugins/pdex/tools/eslint/install-rule.sh` writes the ESLint rule into a project,
  without its comments. `check_scripts_dir` does not see it; `install-rule.test.sh` is its test.
  - It edits no lint config: it prints the lines, and the agent that runs it adds them.
  - It replaces only a file that holds the rule's name, `pdex-agentic-comments`, so a
    project's own file is never replaced. It refuses a destination that is absolute, holds `..`
    or a character outside `A-Za-z0-9._/-`, has another base name, is a symbolic link or no
    regular file, or lies outside the project root.
  - `--check` writes nothing and reports each tracked copy as `current`, `stale` or `absent`.
    `update` Step 2 runs it. `init` and `update` never write the copy.
  - Line 1 of the rule file, `const VERSION = '<x.y.z>';`, is the stamp. Its value is the plugin
    version at which the installed copy last changed, not the plugin's version: a stamp that
    moved with every release would make every `update` flag every copy.
  - `eslint-rule.test.sh` holds a checksum of the installed copy. When the copy changes, record
    the new checksum and set `VERSION` to the `plugin.json` version, the last release's; the
    release's `next-version.sh --write` moves it to the new version. An edit to a comment alone
    moves nothing.

**`init` writes in one scope**

- Every path `init` and `update` write comes from
  `resolve-config.sh --path <kind> --scope <scope>` or from a script's `file:` line. `init`'s
  skill file and its references name no config or rule file (asserted).
- `personal-ignore.sh` takes its patterns from the personal column of `scope-files.tsv`: one
  pattern, `.claude/**/*.local.*`, for every kind under `.claude/` whose file name holds
  `.local.`, and the kind's own pattern for any other kind. A new kind is ignored with no change
  to the script or the skill, and a new kind of the first sort leaves `.gitignore` as it is.
  `init/references/config-schema.md` tells the owner what a hand-chosen extension path misses;
  a change to these patterns re-reads that sentence.
- Personal scope changes one tracked file, `.gitignore`. It reads and writes nothing in
  `.claude/settings.json` and never writes the project's `CLAUDE.md`.
- The download reference (`settings-surgery.sh enable --share`) is written only for a `github` or
  `git` marketplace source: a local folder gives a teammate no address.
- `update` writes only what the config's scope allows. In personal scope it repairs a partial or
  missing ignore block and reminds the owner to commit `.gitignore`: until it is committed, a new
  worktree does not ignore the personal files. In project scope it adds a missing download
  reference. In a linked worktree whose config is the main checkout's, it names the main checkout,
  tells the owner to run it there, and writes nothing.
- The scope question has no default: no fact in the repository tells which scope the owner wants.
  So an eval prompt that runs `init` unattended names the scope ("Scope: project.").

### Who writes project state

- `init` creates project state from a full interview: the config, the rule files, the sections of
  the text file; in project scope the `enabledPlugins` entry and its download reference; in
  personal scope the ignore block; the plan store, and on a yes its two allow rules in the
  user-level settings file.
- `update` migrates the same files to a newer plugin version without re-asking what the config
  records. It creates a missing plan store and never touches the user-level settings file.
- The config's `extensions` key and the files it points at are the project's own. The owner
  writes them, or `help` on the owner's request, by `config-schema.md`'s extensions section.
- `comment-audit` replaces the comments-style section of the text file, on the owner's command
  only, and writes nothing else `init` writes. Its findings file is a disposable work list, like
  the handoff brief.
- Every other skill only reads the config. Never add another writer: extend one of these.
- The rule covers the config, the rule files, `CLAUDE.md`, `settings.json`, the plan store and its
  allow rules. The task ledger, debug logs and ADRs are written by the executor skills too
  (`plan`, `lead`, `debug`, `handoff` Step 2). A verification kit is `verify-kit`'s own artifact
  class.

### Rosters and derived lists

- Name the rule, not the roster. Never write a sentence that states a property of the skills and
  then lists them: it goes wrong silently when the next skill ships.
- The suite bans the pattern in every file a run loads: three or more backticked skill names
  joined by `,` `;` `/`, "and" or "or", as bare names or as `/pdex:` commands. The check
  is a shape filter. A roster rewritten as a bullet list or a table gets past it, and so does one
  that keeps a wrapped line's indentation; do not write either.
- An enumeration closed by an invariant (the two state writers) is allowed. Write it without a
  backticked list of skill names.
- The commands a project's `CLAUDE.md` lists are a `{skills}` token that `workflow-block.sh`
  fills by listing the skills and commands folders.
- Each stack pack declares its `label:` inside its `<!-- placeholders: … -->` comment, which the
  render strips. The suite reads the labels to check the front page's pack list.
- The lists a person reads stay hand-written. The suite checks coverage only: every skill and
  command in the front page's command list, every pack in its Supported stacks list and every
  wired hook in its Hooks table; every skill, command, agent, slot and validator in its table in
  this guide.

### Design reasons kept out of `update` and `init`

`update`:

- Step 2 is the only place drift is recorded, and Step 3 stops the run when Step 2's list is
  empty. A check that reports elsewhere disables its own repair on the project that needs it.
- A decline is recorded as `null`, and an uninstalled pack is listed, not offered. Absence cannot
  be told from never asked, so a project that declined would be asked forever.
- The comments-style section is append-only: it holds no substituted value, and a diff against
  the template cannot be told from the project's own rewording.
- Drift that Step 2 records and a change the user names in Step 5 are each a whole reason for a
  run, so Step 3's stops do not apply when the user came to change something.
- Step 5 relays a pack's hook advisory whenever a pack is added: Step 9 wires no hook, so an
  advisory not relayed then is lost.
- Step 2 renders into a `mktemp -d` folder outside the project: a scratch file inside it shows in
  `git status`, can be committed, and is read by the project's own tools. Step 7 acts on its own
  render's exits by Step 2's table, so the two renders of one pack cannot be handled apart.
- A kept mutating `check` converges: Step 6 records it as `checkMutationAck`, and Step 2 stops
  flagging it until `commands.check` changes. A re-asked path token defaults to the rule's own
  glob, because a different answer churns the pack's `paths:` block on the next render.
- A no-op run must be cheap and ask nothing; a restamp is no decision the owner makes.
- `update` re-opens a recorded value on its own only in the grid's stale cases; anything else
  recorded changes only when the user names it (Step 5). Step 0 never says "run init" on a config
  that does not parse: a re-init discards the answers the owner typed. A `checkMutationAck` that
  differs from `commands.check` re-opens the check, so a changed command is inspected again.
- A project-only hunk never reaches Step 2's classification: it is absent from the template, not
  gained by it. A hunk decline's anchor is matched next run, so it names the hunk in a form the
  next template still holds.
- Step 4's `null` is never asked again; a skip is. A skipped pack value is recorded so that it is
  asked once per plugin version (see `packDeclines` below the grid).
- Step 2's render exits 1, 2 and 6 are a Step 3 line, not drift: no Step 4 answer fixes them, so
  as drift they would come back on every run. Exit 6 writes a file that is not usable as a rule,
  so it is never landed.
- Re-opening declined hunks (Step 5) clears only hunk anchors: a skipped value's anchor is no
  hunk, and clearing it would ask that value again on the next run at the same version.
- Step 2 calls a pack drift for unbound paths only on `paths checked: 0 bound / <m> unbound`
  with a `re-ask:` token: with `re-ask: none` Step 4 has nothing to ask, and the drift would
  return on every run.
  A partly-bound pack is common (a TypeScript-only React project binds no `**/*.jsx`), and as
  drift it would never reach "already current".
- Step 0 stops on `version_relation: newer`: packs rendered from older templates roll the project
  backwards.
- Two `pdex@…` keys enable the plugin twice and register each hook twice, so Step 9 removes one;
  not adding a third is no fix.

`init`:

- A full re-init the owner chooses is taken at face value: it is the one run where re-asking the
  stack list is the point. On a config that does not parse it is a legitimate fix.
- Step 3 asks a `paths:` token in path form for one answer: the pack's prose reads correctly with
  the path too.
- A repository with no `package.json`, or one with no `dependencies` or `scripts`, is a normal
  case for Step 1.
- A mutating `check` rewrites the tree behind the change just made, and under
  `commitGate: "block"` it breaks the commit. Step 4 inspects the named script and the scripts it
  references in the same manifest, and stops there.
- A `null` command makes the skills that would run it skip the step and say so. `runner` is asked
  like every field: a field left unwritten is one `update` asks for later.
- Section files with no ledger is a real shape and also what a skipped question looks like, so
  `init` confirms it.
- Step 6 skips a key whose parent the project declined, and writes `configVersion` on every run
  so `update` can report which version last wrote the config.
- Step 10 states the commit gate even at its default: it decides whether every `git commit` pays
  for a verification run.
- A wrong marketplace name fails silently, so `plugin-enablement.md` asks for an unresolved name:
  a question is cheap next to hooks that never fire.
- A skipped placeholder leaves its stack's rule file unwritten: no pack template holds a fallback
  phrase, and an empty value or a placeholder word renders a wrong rule. `update` asks it again
  once per plugin version: asked on every run, a value the team has not decided keeps the project
  from "already current".
- `lintFile` and `formatFile` run in the edit hook's autofix, not in the commit gate, so a
  mutating command is right for them.
- A detected `docs/` folder is only a pre-fill: it may hold something unrelated. The sequence file
  and the index file are independent: a project can have either alone.

## Adding a prompt shorthand

A prompt the owner would otherwise type by hand goes in
`plugins/pdex/commands/<name>.md`, not under the skills folder. A user invokes it as
`/pdex:<name>`.

| Command | Prompt |
| ------- | ------ |
| `fix-comments` | Fix the comments in question; re-read each with its code and rewrite until every claim is true |

- The file holds the owner's prompt verbatim and a frontmatter `description` with its TRIGGER
  lines. Nothing else: no steps, no scope table.
- The skill rules do not apply to a command, and no runtime-prose rule rewords it. The shorthand
  is worth having only while it says what the owner would have typed.
- The suite enforces: no headings, at most 200 words, relative paths that resolve from the
  commands folder, an entry in the front page's command list and a row in the table below.
- A command reads no config. One exception: `fix-comments` runs the lookup
  (`resolve-config.sh --project-root .`, named through `${CLAUDE_PLUGIN_ROOT}`, because a command
  body carries no path to its own file) and reads one line, `comments:`. A command has no Step 0
  to learn the comment mode from. An `invalid` line or no line means `default`.
- A command that needs a step is a skill: move it and apply every skill rule.
- A command needs no eval case.
- Adding a command is a minor version bump: the `{skills}` list includes the commands folder, and
  `update` carries the name into each project's `CLAUDE.md`.

## Adding a new stack pack

**Have an agent write the pack, not your hand.** Ask it to model the new pack on the existing ones
in `plugins/pdex/skills/init/stacks/`, then hold its work to the steps below.

1. Add `plugins/pdex/skills/init/stacks/<name>.md`.
   - Its authoring comment lists its `{{PLACEHOLDER}}` tokens, or `none` once you have verified it
     needs no substitution ([invariant 3](#before-you-start-the-design-invariants)), and holds a
     `label:` line: the name the front page lists the pack under. The render strips the comment.
   - Its YAML frontmatter holds a `paths:` glob list in which no entry subsumes another
     (asserted). A match is a boolean OR, so a subsumed glob adds nothing, and it costs: the
     render's exit 7 fires per unbound entry, and `update` Step 2 counts an entry that binds
     nothing as drift. A pack's own conventions can leave a narrower glob empty in a correct
     project.
   - It holds the guard comment and the `## Reviewer` heading with its paragraph
     ([invariant 5](#before-you-start-the-design-invariants)).
   - Its body is the rules themselves, with a `{{PLACEHOLDER}}` token for anything
     project-specific, such as a directory name or a command.
2. A pack that needs a dedicated reviewer gets one in `plugins/pdex/agents/reviewer-<name>.md`, in the shape of
   the existing agents:
   - `model: sonnet`, `tools: [Read, Grep, Glob, Bash]`.
   - The same Output Format skeleton: the verdict line and three severity headings, no copy of
     the finding shape.
   - A `## Scope` that opens with the rule-file paragraph every reviewer carries word for word,
     then says what to take from the `<name>` rule file: the project's real directory names.
   - No agent, and no skill but `init` and `update`, names a file under `.claude/rules/`: a
     personal-scope rule file is gitignored and carries `.local` in its name, and Grep does not
     list a gitignored file. The suite asserts the paragraph and the ban.
3. Add the stack's `stackConfig` example and its config-key to token row to `config-schema.md`.
   The mapping table is a documented contract. A token used in `paths:` has an example value that
   is a real repository-relative path, never a build-time alias such as `$lib/…`: an alias
   renders into a glob that matches nothing (asserted for frontmatter tokens).
4. Register the pack nowhere. `init` lists the stacks folder, and `review` reads the `## Reviewer`
   section of each installed pack's rendered rule file, whose path the config lookup prints.
   Neither hardcodes pack names or a reviewer table. In a project that already ran `init`,
   `/pdex:update` lists the new pack as available and renders it when asked.
5. Add the pack's `label:` to the front page's Supported stacks list (asserted).
6. A pack is rendered into projects, so the change is a minor version bump. Add its changelog line
   ("Publishing a change"); "What CONSUMERS need to do" says how a project that installed the
   plugin sees the change.

### The shipped reviewer agents

`review` runs these read-only reviewers. Each installed stack pack's `## Reviewer` section names
the reviewer for its files. Every reviewer also gets the comment rule of
`plugins/pdex/skills/review/references/comment-style.md` ("The comment-style rule").

| Agent | Reviews |
| ----- | ------- |
| `reviewer-api` | Server route handlers, load functions, server-side services and request validators: auth guards, input validation, error handling, HTTP semantics |
| `reviewer-auth` | Authentication routes, sessions, OAuth flows and security middleware: session security, CSRF, cookie settings |
| `reviewer-database` | Schema definitions, migrations and query patterns, from a DBA's view, in any stack |
| `reviewer-design` | CSS and component styles: design tokens, `!important`, accessibility, responsive design |
| `reviewer-django` | Django and DRF code: views, serializers, URLs, OpenAPI schema, service layer, data access, logging, tests |
| `reviewer-e2e` | End-to-end tests: real UI paths, locators, waits, test isolation |
| `reviewer-react` | React: rules of hooks, effects and state, context providers, client services, accessibility |
| `reviewer-svelte` | Svelte 5: component patterns, client services, real-time-sync queries in components |
| `reviewer-zero` | The whole Zero sync setup: queries, mutators, their endpoints and permissions, schema, client lifecycle |

A new agent gets a row here (asserted).

### Reviewer names are bare in the packs

- A reviewer's name is bare (`reviewer-<name>`, the file name) wherever a reviewer is decided:
  the pack sections, the `reviewer-api` rule of `review` Step 2, the **Reviewers run** line of
  Step 4. The suite asserts both halves.
- It is prefixed `pdex:` only where one is launched, `review` Step 3. Agents register
  under the prefix, and a bare `subagent_type` errors with *unknown agent*.
- Do not add the prefix to a pack: `## Reviewer` text is rendered into projects, so a prefix
  there reaches nobody until they run `update`, and `review` would have to accept both forms. Do
  not add a second launch site.
- A project's rule file may name an agent the plugin does not ship. When
  `.claude/agents/<name>.md` exists in the project, `review` gives that agent the stack's files
  and launches it by its bare name. When no such file exists, `review` treats the stack's coverage
  as unknown and asks. No config key holds this routing.
- `review` looks each stack's rule file up with `resolve-config.sh --path rule` and names it on a
  `Rule file:` line of the reviewer's brief. With none named, a reviewer lists `.claude/rules/`
  with Glob or `ls` and reads each file whose name begins with a stack name the agent gives, then
  a dot.
- When an allowlist of models blocks an agent's pinned `model: sonnet`, Claude Code runs the agent
  on the inherited model and shows a warning. `review` itself pins `model: opus`: a
  `context: fork` skill runs on `general-purpose` unless it names an `agent:`, and that inherits
  the calling session's model.
- Every reviewer returns the format's `## Nothing to report` line as its one no-op result. Do not
  reintroduce per-agent `Checklist Results`, `Positive Notes` or "no relevant changes" blocks
  ("The finding format").

### Rulings on the shipped packs and agents

Each of these is settled. Do not file it as a defect.

- `svelte5`'s `{{APP_SRC_DIR}}/lib/{components,stores}/**` globs assume SvelteKit's layout. Read
  the pack name as covering SvelteKit conventions; that satisfies invariant 3. The same holds for
  `react`'s broad `{{APP_SRC_DIR}}/**`, which over-matches on purpose.
- A pack rule addressed to the executor has no reviewer checkbox, and that is not drift. `e2e`'s
  "a change to a test isn't done until that suite passes" and the search-before-writing rules of
  `react` and `svelte5` need a command run or a whole-tree search; a reviewer reads a diff.
- `reviewer-database` is the cross-stack database reviewer. Its citations of the `drizzle` rule
  file are examples, its `## Scope` accepts "or an equivalent database rule file" (`django`
  routes model and migration changes to it), and its checklist hedges every naming convention.
  Do not add a per-ORM branch: the pack a project installed is the file it reads.
- `drizzle` branches on the installed major version, because projects run 0.x or 1.x. Relational
  Queries v2 exists only on 1.x, so the `## Relations` table keys on version.
  `uuid().defaultRandom()` is scoped to PostgreSQL. The reviewer's string-built-SQL row flags the
  untagged template and `sql.raw()`, never a tagged `` sql`…${x}` ``, which Drizzle binds as a
  parameter.
- Every API name in `drizzle` and in `reviewer-database` comes from a live docs page
  (orm.drizzle.team). Check the live docs, not memory, before changing one. The `push` table and
  the partial-index line come from drizzle-kit's source, because the docs name only `--force`:
  re-read that source for the installed release before changing either line.
- Three `zero` lines rest on package source, because the docs are silent or disagree: "block
  input" for all three connection states, the IndexedDB delay, and the `zero-svelte` query
  lifetime. Re-check each against the installed release before changing it.
- `django` calls services in instance form (`FooService().method(...)`), in the pack and in the
  reviewer alike. Its tenant-scope rule says "the tenant key (`company_id`, or whatever this
  project's tenant column is)" and pins no column name: a Django project need not be
  multi-tenant. Migrations are routed in prose, not by a glob: `paths:` claims every `.py` under
  the backend package. The Migrations section says they are generated, never hand-edited, and
  reviewed by `reviewer-database` only; `reviewer-django` drops them. The pack never calls them
  out of review scope: `review` drops a file a rule file puts there, and then no reviewer runs the
  data-loss checks (asserted).

## Adding a new slot (skill-extension point)

A slot lets a project extend a workflow skill additively. Its content lives in the project, never
in the plugin. Invariant 4 binds slot templates and examples as it binds packs.

| Slot | Consuming skill | What it adds |
| ---- | --------------- | ------------ |
| `review.additionalCriteria` | `review` | Extra project criteria appended to every reviewer prompt |
| `debug.extraDomainHints` | `debug` | Extra routing hints for a bug's root-cause domain |
| `commit.messageConvention` | `commit` | Project commit-message convention applied when drafting it |
| `finalize-plan.reuseInventory` | `finalize-plan` | Project-pinned reusables added to a finalized plan's Working Rules |

- The project's file is registered under `extensions.skills.<skill>.<slotId>` in the config. Its
  format is the slot definition in `plugins/pdex/skills/init/references/slots/`.
- To extend a skill, the owner asks `/pdex:help`, or writes the file by hand in the form the
  extensions section of `config-schema.md` gives, with a worked example.
- A slot only adds. It never relaxes, skips or overrides a skill's own steps, gates or verdicts;
  content that tries is ignored and noted in the skill's output.
- With no `extensions` block, every skill behaves as it ships.

Adding a slot needs no change to `init` or `update`: `help` reads `config-schema.md`'s extensions
section, which names `plugins/pdex/skills/init/references/slots/`, and `update`'s
stale-slot check reads that folder by path. If a slot needs an edit to either skill, the slot
definition is wrong.

1. Add `plugins/pdex/skills/init/references/slots/<skill>.<slot-dashed>.md`.
   `<slot-dashed>` is the slot id's part after the dot, in dashes (`additionalCriteria` gives
   `additional-criteria`). It has frontmatter (`slot`, `consumingSkill`, `formatVersion`,
   `summary`) and four sections: `## Contract` (the additive-only boundary), `## Injection point`
   (the named step of the consuming skill), `## Template`, and a domain-neutral `## Example`.
2. If the consuming skill lacks the `## Step 0.5: Load Project Slot Extensions` block, copy it
   verbatim from `review` or `debug`, directly after "Step 0: Load Project Config". Only the
   `extensions.skills.<skill>` key changes. A skill needs the block once.
3. Add one injection sentence at the target step ("If Step 0.5 loaded a `<skill>.<slotId>`
   extension, …"). That sentence and the definition file are the only per-slot artifacts. The
   owner writes the extension file and its config entry, or `help` does on request.
4. Add the slot's row to the table above (asserted), add the slot's kind of request to
   `help`'s TRIGGER line and to the extension row of its table, and add the changelog line.

### Bumping a slot's `formatVersion`

`update`'s slot check reports a project file whose header is older than its definition, and
`init` names it on a re-run. The owner rewrites it. So a bump needs no change to either skill. In
one change:

1. Bump `formatVersion` in the definition's frontmatter and in its Template and Example header
   lines.
2. Update the recognized-version note ("(current: 1)") in every consuming skill's Step 0.5 block,
   identically in every copy. The set is plugin-wide.
3. Keep every version ever shipped in the recognized set. Step 0.5's warn-and-continue is for
   versions the plugin never shipped, so a project file not yet migrated keeps working.
4. Add the changelog line. The table in "Which digit" makes it a major: the owner must rewrite
   the file by hand.

## Adding or editing a hook

### Hook mechanics you must know

Claude Code documents none of these in one place.

- **Blocking is `exit 2` plus the reason on stderr**, which the model reads and acts on. `exit 0`
  never blocks. Any other nonzero code is a hook error, not a block.
- **Read stdin once.** Stdin is a pipe. A hook that reads more than one field buffers first
  (`input=$(cat)`) and runs `printf '%s' "$input" | jq -r '…'` per field.
- **Quoted text and heredoc bodies in a command string are data.** A hook that reasons about
  `.tool_input.command` strips both first. Otherwise a commit message that mentions `pnpm check`
  reads as a pipe, and a heredoc body with a `git commit` example reads as a commit.
  - Every hook that scans a command string (`block-truncated-verify.sh`,
    `check-before-commit.sh`, `enforce-package-manager.sh`, `block-bulk-read.sh`) carries the
    same `heredoc_strip`-then-quote-scan pass. Copy it; do not re-derive it.
    `hooks-wiring.test.sh` holds the copies identical.
  - The heredoc scan is quote-aware: a `<<WORD` in prose otherwise sets a delimiter that never
    arrives and drops every later line. `<<<` is a herestring: step over it.
  - `commandSegments` in `lib-verify-summarize.mjs` is the same view in JS.
    `verify-parity.test.sh` holds the two to one fixture, where each intended difference is a row
    with its reason. A hook that reads commands in JS calls `commandSegments` and carries no
    second splitter. `lead-gate.mjs` calls it with `{ quoted: true }`, which keeps a quoted
    region as text of its word and leaves an unquoted `$( )` or backtick span unparsed.
- **The harness hides some exit codes.** A nonzero exit from `grep`, `rg`, `test`, `[` and
  `git diff` shows as `(Bash completed with no output)`. So a failing `grep -q` that ends a line
  reads as a pass. `block-truncated-verify.sh` blocks a quiet command that ends the line and
  suggests `&& echo pass`. Never `; echo "exit $?"`: it turns the exit into 0. When the harness
  changes, measure again with a bare `grep -q` for a string that is absent.
- **`PreToolUse` input differs per tool**: `.tool_input.command` (Bash), `.tool_input.file_path`
  (Read, Edit, Write), `.tool_input.path` and `.tool_input.pattern` (Grep). A script that matches
  several tools branches on `.tool_name`. Worked example: `block-env-file-read.sh`.
- **A subagent's `PreToolUse` stdin carries `agent_id`**; the main session's does not.
  `screenshot-cap`, `turn-cap` and `lead-gate` gate on it. A workflow-spawned agent carries it
  too.
- **A workflow-spawned agent's transcript** is at
  `<session>/subagents/workflows/<wf>/agent-<id>.jsonl`, and a subagent's `transcript_path` is
  the main session's. `no-workflow-messages` decides on that layout.
- The last two are undocumented by Claude Code: measure them again when the harness changes.

### The rules

- **Wiring.** Hook scripts live in `plugins/pdex/hooks/scripts/` and are wired in
  `plugins/pdex/hooks/hooks.json` as one double-quoted word:
  `"command": "\"${CLAUDE_PLUGIN_ROOT}/hooks/scripts/x.sh\""`. A plugin root with a space stays
  one word. Not exec form (`args`): the shell hooks are the floor for runtimes that may not know
  it, and `settings-surgery.sh` recognizes a copied hook by its `.command` string only.
- **Mode.** `chmod 755` every wired script. `hooks.json` executes scripts directly, so a missing
  executable bit fails every tool call with "Permission denied" while the script's own test (run
  as `sh <path>`) passes. `hooks-wiring.test.sh` asserts mode, existence, shebang and quoting.
- **Config.** Every hook wrapper sources `lib-hook-config.sh` and never names the config or the
  lookup. It calls `hook_config`, exits 0 on a nonzero return, then reads `HOOK_CONFIG` and
  `HOOK_RUNNER`. It takes project values from that file with `jq` and hardcodes no command or
  path.
  - No wrapper is exempt. So no hook acts in a repository without a config, the guards included:
    a project opts into the workflow per repository.
  - The switch is `hooks.<name>`, the wrapper's file name without `.sh`. Only the JSON value
    `false` stops the hook. A config `jq` cannot read leaves the hook on with no runner, so a
    broken config never silences a guard.
  - Name the switch in `config-schema.md` and in the hook's row of the front page's Hooks table
    (asserted). A new hook needs no entry in a list of switches: `update` adds the switch to a
    project's config.
  - `init` writes every switch as `true`. A repository adopted in project scope has no per-person
    switch: its committed config wins over a personal one, so it decides each hook for everyone.
  - The lookup finds the project config, else the personal one, and in a linked worktree the
    personal config of its main checkout.
  - A hook does nothing when a field it needs is absent.
  - Before a command that `runner` may prefix, the wrapper calls `hook_runner_ready <command>`.
    On a nonzero return the commit gate (`check-before-commit.sh` under `block`) blocks with
    exit 2 and names the missing word: a check that cannot run is a failed check. Every other
    wrapper exits 0: a machine without Node must not fail every tool call.
  - `hook_runner_ready` counts only an executable regular file, never a builtin, keyword or
    function. So a config value never runs `exit` or `eval` in the hook's shell.
  - The wrapper runs `set -f` before it expands `$HOOK_RUNNER` unquoted.
  - In a project with a config, the lookup and the switch read add about 10 to 15 ms to each
    hook call that reaches them. In a project without one, a hook starts one `sh` and stops.
  - `hook-config.test.sh` holds what the library decides. `skills-invariants.test.sh` holds that
    every hook script sources it and names neither the config, `resolve-config.sh` nor
    `command -v`.
- **Build a wrapper change in a private copy of the repository.** Copy it in only when `sh -n`
  and its test pass. A `directory` install runs the wrappers live from your working tree in every
  open session, and a shell syntax error exits 2: a wrapper broken mid-edit blocks every matching
  tool call, your own included.
- **Commands from config.** Follow invariant 6 for anything that builds a command from config
  and a file path. If a hook builds a command from external input, its test attempts an injection
  (a file name with a space, `;`, backticks) and asserts no side effect, not only exit 0.
  Pattern: `lint-format-file.test.sh`.
- **Tests.** Add `plugins/pdex/hooks/scripts/tests/<name>.test.sh`, in the shape of an
  existing test. `run-all.sh` discovers it. `_lib.sh` gives `check`, `assert_exit` (Bash
  payloads), `assert_exit_with_project` (also sets `$CLAUDE_PROJECT_DIR`), `assert_hook_json`
  (any hook input; use it for a hook that branches on `.tool_name`) and `report_and_exit`. Extend
  `_lib.sh`; do not copy private helpers into a new test.
- **Mutation-test any assertion you add**: break the thing on purpose and confirm the assertion
  fails. An assertion that reports green while it checks nothing is worse than none.
  - Put the fixture in the state the assertion names.
  - When a mutation does not fail, suspect the mutation first: a `sed` whose replacement holds
    its own delimiter, a `grep -v` that matches no line and a clean fixture each void it. Delete
    by line number when a pattern will not bite.
  - Never put a command substitution earlier in an argument list than the `$?` you record: it
    resets `$?` to 0. The suite greps itself for that shape.
- **Spec file and front page.** The hook's full specification is
  `plugins/pdex/hooks/scripts/<name>.md` beside the script, in the shape of
  `block-env-file-read.md`: what it does or blocks, what it misses, what it reads from the
  config, its switch. The Hooks section of the front page, `README.md`, states the rules every
  hook shares once, and gives each hook one table row: its name linked to the spec file, what it
  does in one line, its switch. The suite asserts each row's name and switch.
- **This repository's config.** Decide the new switch there in the same change ("This
  repository's own workflow config").

Two hooks have limits a change must keep:

- `turn-cap` blocks a subagent's tool calls past `PDEX_TURN_CAP` (default 60). Past the
  cap, `Edit`, `Write` and `MultiEdit` run for 5 more calls, so the agent can write its notes; a
  blocked call spends none. The hand-back call (`SubagentHandback`) always runs and takes no
  slot: a cap that refuses the hand-back loses the report. The call at the cap minus 10 carries a
  warning as `additionalContext`; the suite pins its JSON and text.
- `lead-gate` refuses a main-session command that runs `commands.check`, `commands.test`, an
  entry of `hooks.leadCommands` or the validator CLI while the session's lead-mode marker exists.
  `lead-mode.sh on` and `off` create and remove the marker. The `ownership` validator run passes,
  because the lead reads its answer at a decision point.
  - The refusal has no per-command bypass. A project turns the hook off with `hooks.lead-gate`.
  - It stops a habit; it is no sandbox. Text inside `$( )` or backticks is not parsed. A command
    behind a wrapper outside the shared prefix-word list (`env`, `exec`, `nohup`), or behind a
    prefix word with an option (`time -p`), runs. A compound check command (`cd app && pnpm
    test`) is never matched. Under a `runner` that changes the temp folder, the marker is not
    found.
  - A prefix matches on whole words. A `leadCommands` entry whose last word ends in `/` matches
    any word that starts with it.

### The function-hook mod

`hooks.json` names one module under `modules`: a mod (TypeScript loaded in-process) in
`plugins/pdex/hooks/mods/`, which carries the verify summaries and the status band
(https://claude.com/resources/articles/claude-code-mods). A `modules` change is a minor version
bump; an edit under the mods folder alone is a patch.

- **The shell hooks stay the floor.** A command hook that a mod takes over from stands down only
  on a signal the mod sends, never on the assumption that the mod is there. Codex, an older
  Claude Code and a session with mods off run the command hooks alone.
- The signal is `PDEX_VERIFY_MOD=1`, which the mod sets with `$.env.set` before its
  first `next(e)` on a Bash call. The command hooks run inside `next(e)`; set later, the first
  output is summarized twice. Accepted gap: the variable outlives the mod, so output goes
  unsummarized for the rest of a session that disables the plugin.
- A test that runs the gate unsets `PDEX_VERIFY_MOD` first: a suite run from a
  mod-enabled session inherits it.
- The module ships inside this plugin, not as a separate plugin. It is known to load only on
  Claude Code 2.1.29x; Codex is untested. An older Claude Code may refuse a `hooks.json` with
  `modules` or a `plugin.json` with `types`.
- Logic both runtimes need lives in one `.mjs` with no Node API (`lib-verify-summarize.mjs`),
  with a `.d.mts` beside it. The module environment has no Node, no DOM and no `import()`.
- **The band computes nothing the skills compute.** It runs the scripts the skills run and parses
  their documented lines. It takes the frontier unit from the `frontier:` line of
  `count-tasks.sh`, because a heading's text can repeat.
- A band's background git call carries `--no-optional-locks`: a plain `git status` may take
  `.git/index.lock` and fail an agent's `git add` or `git commit`.
- The session's focus is the last `count-tasks.sh --task` or `--section` call of the main loop,
  read from the Bash command and kept in `$.state`. The band never matches an edited file to a
  unit: that is a second ledger reader. A subagent's lookup moves nothing. `task-ledger.md`
  § Choosing the task makes the `--task` call on the task it picks; cutting that call removes the
  band's focus.
- A mod hook on a gating site carries `.catch`. A hook that only observes or rewrites output
  answers `.catch(($, e, next) => next(e))`, which replays the call.
- `claude plugin validate` refuses: one event registered twice without a matcher, even from two
  files; a function that calls `on` and returns a value; `$` passed into any function but one
  declared at the top of the same file. So each file registers its own events, and one file owns
  `session.start`.
- A band starts from whichever event reaches it first, never from `session.start` alone: a
  mid-session `/reload-plugins` may raise none. A band answers `AbovePrompt` alone and never
  wraps `next(e)`: a tree that fails validation draws nothing. Two bands on the site take turns.
- For `claude plugin test`: every `$` call a test answers from beneath returns `{ value }` or
  `{ deny }`; a band test answers `ui.render` for the engine's own band; `mods.test.sh` tests a
  copy without the tools folder, whose `node:test` files are no mod's tests.
- The test kit does not hold a `tool.call` answer to the tool's output schema; the engine does.
  Check a new answer shape in a live session (`/reload-plugins`) before it ships.
- A Bash result carries no exit code, only `isError`. No hook answer replaces a failing run's
  output and keeps it a failure, so the verify mod passes a failing run's output through whole.
  A summarized failure would reach the model as a success. Measure again, by reading `is_error`
  from the transcript, when the engine changes.

### The dev-only check that asks for a review

`/workspace-review` is the gate for skill prose. Three dev-only scripts under `.claude/hooks/`
make it fire.

- **The stamp.** `review-stamp.sh write` is the last action of `/workspace-review`, after fixes
  land. It writes `.claude/.workspace-review-stamp`: a first line `workspace-review 1`, then
  `<blob hash><TAB><path>` for each file under `plugins/pdex/skills/` that the working
  tree holds and git does not ignore. Each hash equals the blob a later `git add` stages; a
  symbolic link's hash is that of its link text. A hand `touch` passes nothing. Outside the
  repository root, or when git fails, the script writes nothing and exits 1, and the review
  reports the round unstamped.
- **The commit check.** `check-workspace-review.sh`, run by `.githooks/commit-msg`, takes each
  path under the skills folder that the index changes against `HEAD`. An added or changed path
  passes when the stamp holds it with the staged blob's hash; a deleted path passes when the
  stamp has no line for it. It compares content, never file time: part of a reviewed change
  staged alone passes, and an edit after the review is refused.
- **The waiver.** A commit-message line that opens `review: not run <reason>` waives the check.
- **The reminder.** `remind-workspace-review.sh`, wired at `Stop` in `.claude/settings.json`,
  asks when the index stages skill files the commit check would refuse. It never asks twice for
  the same staged content: it records a key per content in `.claude/.workspace-review-asked`
  (trimmed to its newest 100 lines past 200). A per-turn ask would be answered without a review
  and costs a model call at full context. When it cannot record the key it does not ask. It
  never gates.
- **The commit is the gate.** A git hook reads the staged paths from git and parses nothing; a
  `PreToolUse` gate would have to parse a command string. It also sees a change staged and
  committed within one turn.
- The scripts live at the repository root because only `plugins/pdex/` ships. Their
  test, `dev-workspace-hook.test.sh`, lives in the suite and no-ops where the root check is
  absent: a check nothing runs is not a ratchet. `DEV_HOOKS_FROM=<folder>` runs it against copies
  in `<folder>/dot-claude/` and `<folder>/dot-githooks/`, the form in which an agent hands over
  files it may not edit.
- **The band.** `.claude/skills/workspace-review-band/` is a dev-only mod that lists files the
  stamp does not cover, in the working tree and in commits after the stamp. It is advisory. Its
  tests run in `mods.test.sh`. It differs from the commit check in three places: it hashes the
  working-tree file, not the staged blob; a symbolic link always shows; the old path of a staged
  rename never shows.

### This repository's own workflow config

`.claude/workflow.config.json` at the repository root is tracked, dev-only and written by hand.
`init` and `update` never write it. The plugin's hooks read it in a session opened here.

- On: `turn-cap`, `block-bulk-read`, `comment-style-reminder`, `screenshot-cap`,
  `block-env-file-read`, `no-workflow-messages` and `lead-gate`.
- Off, because this repository has no check command, no lint or format command and no
  package-manager policy: `check-before-commit`, `lint-format-file` and
  `enforce-package-manager`.
- Off, because the suite's output is not what the summarizer matches: `verify-summarize-gate` and
  `block-truncated-verify`.
- Off, because this repository is adopted in project scope: `worktree-personal-files`.
- `hooks.leadCommands` names the test folder and `evals/run.sh`, so a leading main session hands
  the suite and the evals to a command-runner. `commands.check` and `commands.test` stay `null`.
- `dev-repo-config.test.sh` holds the config valid and complete: no missing field, a boolean
  switch for every hook, no unknown switch, an existing path in every `leadCommands` entry.
- A new hook needs its switch decided in this config, and named in this section in backticks, in
  the same change.

## The validators

`plugins/pdex/tools/validate/` holds the validators. A validator is a check on what an
agent just produced. A skill runs it at a named step, and a classifier answers it: Perplexity's
Decider by default, or TypeSafe's Jev (https://docs.typesafe.ai). A bare file name in this section
is a file in that folder.

| Validator | Asks | Run by |
| --------- | ---- | ------ |
| `citations` | each `file:line` a plan cites, against the source at that location | `finalize-plan` |
| `specs` | whether a task spec has machine-checkable acceptance criteria and a runnable verification command | `finalize-plan` |
| `findings` | a review finding, against the code it accuses | `review` |
| `comments` | each comment a diff added, against the code it sits above | `review` |
| `restatement` | whether a template's text is already carried by a project's pack | `update` |
| `provenance` | whether each `Dn` of a decision log says what the owner's cited `An` say | `plan` |
| `conflicts` | whether each pair of `Dn` can hold at once | `plan` |
| `gaps` | whether each `Gn` the planner suspects was never asked is settled or out of scope | `plan` |
| `ownership` | whose call each choice was that an agent settled without asking | `finalize-plan`, `lead` |
| `narration` | whether each sentence of a skill instructs or explains | `/workspace-review` |
| `history` | whether each sentence of a developer document states the system or recounts an event | `/workspace-review` |
| `material` | whether an implementer would build differently on each run a finalized plan gained or lost | `lead` |
| `dispositions` | whether the cited statements support each disposition of a re-specification | `plan` |

A classifier key is optional: without one, a judgment-tier subagent of the user's own session
answers ("Hand-over"). A new validator gets a row here (asserted).

### Adding or changing a validator

A validator is a pack plus an extractor.

- The pack, `plugins/pdex/tools/validate/packs/<id>.json`, is data: the questions, the
  option-to-outcome map, the confidence floor.
- Its controls, `plugins/pdex/tools/validate/controls/<id>.json`, are items with a known
  outcome.
- Its `collect()` arm in `cli.ts` picks the extractor.
- An extractor (`plugins/pdex/tools/validate/extract/*.ts`) turns an artifact into items
  that each carry only the evidence the question needs. A classifier loses accuracy as the state
  grows with anything the question does not use.
- Validators that read one artifact share one extractor: `decisions.ts` serves `provenance`,
  `conflicts` and `gaps`; `sentences.ts` serves `narration` and `history`; `choices.ts` serves
  `ownership`. `diff.ts` and `source.ts` are helpers, not extractors.
- A new validator is a pack, an extractor (new or shared), a `collect()` arm, a `--help` line,
  fixtures, and a row in the table above, with the skill that runs it.

**Dependencies and tests**

- The folder imports no package. Nothing runs `npm install` on a plugin served from
  `~/.claude/plugins/cache`. The adapters send requests through `request.ts` with Node's built-in
  `fetch`. The suite asserts that no file here imports a package and that no `node_modules`
  folder exists under the plugin, because the authoring scans skip `node_modules`.
- `typescript`, `eslint-9` and `eslint-10` are dev dependencies at the repository root and never
  ship. `tsc --noEmit` runs in the suite, because Node strips types without checking them.
  `tsconfig.json` sets `erasableSyntaxOnly`: a parameter property or an enum typechecks and then
  fails at run time.
- `eslint-9` and `eslint-10` test `plugins/pdex/tools/eslint/agentic-comments.mjs` on
  both majors. ESLint 10 lacks `context` methods that ESLint 9 has, so only a run on each shows
  the rule keeps to what both share.
- The assertions live in `node:test`. `validate-tools.test.sh` and `eslint-rule.test.sh` in the
  suite are the seams, so `run-all.sh` stays the one entry point. `validate-tools.test.sh` pins
  the node suite's assertion floor: a test file that stops being discovered is otherwise
  invisible.
- To run the node tests alone, run
  `node --test <repo>/plugins/pdex/tools/validate/tests/*.test.ts` from a folder outside
  the repository. Node reads a folder argument as a module path, and this repository's config
  names a classifier that wins over `PDEX_CLASSIFIER`.
- Tests never reach the network. Each adapter takes an injected `fetch`, and the CLI tests run
  with `PERPLEXITY_API_KEY` and `TYPESAFE_API_KEY` unset.
- Every test that runs the CLI points `XDG_CACHE_HOME` at a temp directory (asserted in
  `packs.test.ts`). Otherwise a suite run after a live run reads real answers.

### Thresholds, questions, stability

- `gate.ts` owns every threshold. No skill restates one. A gate you cannot write an assertion
  against is not a gate.
- A Choice's options are the actions the caller would take (`keep` / `delete` / `fix`). Never
  split such a judgment into "is it accurate" Nouls: they overlap. Never give a Choice a
  catch-all option: a general "is this spec ready?" with an `underspecified`
  option passes no clean spec, while two narrow Nouls separate cleanly.
- One crisp observable per question. What code can compute exactly stays in code: a missing file
  and an out-of-range line never reach the model.
- One floor per pack serves both classifiers.
- **Pack wording is judged by a labelled set, never by reading.** A sentence that reads vague is
  no evidence against a pack. Judge a rewrite by three uncached runs per arm (`--no-cache`): a
  cached re-run agrees with itself. A row near a floor lands on either side of it by the run.
- The labelled sets for `ownership`, `provenance`, `conflicts` and `citations` come from real
  sessions and are the maintainer's; they are not in the repository. A pull request that edits one
  of those packs runs the pack's tests and controls, says that the labelled-set run is open, and
  the maintainer runs it before merging. The other packs are judged on the labelled fixtures of
  their pack tests. `restatement` has no labelled set.
- A pack edit that moves verdicts also moves the controls. Exit 7 on a pack under test is the
  drift catch working.
- `plan` Phase 2.5 reads the decision log once as a list after the pairwise `conflicts` run. The
  two find different conflicts: pairwise finds a clash of two decisions, a list read finds one
  that needs the whole log in view.

### Answer cache

- `cache.ts` keys each answer by the model asked, its questions and the item's state. Decider's
  answers never mix with Jev's.
- The CLI keeps answers under `$XDG_CACHE_HOME/pdex/validate` (`~/.cache` when unset),
  outside every project. Nothing prunes the folder; deleting it costs only requests.
- A re-run asks only about changed items. A run whose items are all cached needs no API key.
- The floor and the verdict map are not in the key, so a changed floor re-gates kept answers.
- Only an answer the gate accepted is cached: a cached malformed answer would fail every later
  run.
- `--no-cache` asks again. Calibration uses it, because a kept answer is one draw.

### Control items

- A pack's controls file holds a few items in the extractor's state shape, each with the outcome
  it must get: at least one `pass` and one of the other kind. `packs.test.ts` holds each file to
  that shape.
- Every run judges the controls beside the real items, through the same cache.
- A control with another outcome means model drift or a moved floor, never a fault in the
  document under check. The run prints the controls that missed, withholds every verdict, lists
  the rows under `UNVERIFIED` and exits 7. Under `--soft` the real rows turn `unverified`.
- Exit 7 has one rule, `validator-exits.md`'s row, which every step that runs a validator points
  to: never run the validator again in that pass, act on no row of its output, report the check
  not done, as `unverified`, and name `--no-cache` as the owner's way to ask again (asserted; the
  dev-only `workspace-review` carries the rule itself). Without it, the generic "fix and re-run"
  row applies, and the pass runs the validator again and again: the document's author cannot fix
  a missed control. Exit 7 is a calibration defect, for the user to report at the repository's
  issues.
- Exit 6 (a bad pack, or a classifier answer of the wrong shape) has that rule in the same file,
  except that the owner gets the run's message as a defect to report in place of `--no-cache`.
  Exit 6 is a plugin or classifier defect, which the document's author cannot fix and a cached
  answer never causes, since only an answer the gate accepted is cached.
- A `--soft` run never exits 7. On a run given `--answers`, exit 7 goes to a fresh subagent
  ("Hand-over"); that rule comes first. The behaviour cases are
  `evals/cases/finalize-controls-missed` and `evals/cases/review-controls-missed`.
- Draw controls by a rule fixed before the draw: a firm label, the pack's verdict equal to it in
  three uncached runs, two per outcome with the steadiest confidence. `conflicts` takes the first
  two compatible pairs by id that held in every run, and one labelled conflict.
- A real plan's specs are a client's text (invariant 4), so the `specs` controls are two specs
  written to fail and two of this repository's own. `restatement` draws from pairs built out of
  the rendered packs: a rule reworded is a restatement, a rule deleted is a gain.
- `comments` has no controls. A known-bad control needs a comment three blind readers call wrong.

### Per-validator rules

**`comments`**

- The floor is 0.5 for an action and 0.3 for `keep`; `minConfidenceToPass` lowers the floor only
  for an answer that maps to pass. `review` reports `FIX` rows as Warnings unread, so the action
  floor buys precision. A single 0.5 floor would return the cheap `keep` answers as `DECIDE`,
  past the 20 `DECIDE` rows beyond which `review` judges none.
- Accepted risk: a `keep` between 0.3 and 0.5 on a comment that needs changing.
- The code window stays at 8 lines. A wider window does not raise precision, and a pack that
  tells the model its window is cut off passes rows that need changing.

**`citations`**

- The path pattern accepts `(`, `)`, `[`, `]`, `+` and a leading dot: route trees name
  directories `(app)`, `[id]`, `+page`, and config lives under `.claude/`. A bracket or link text
  around a bare citation is trimmed. Prose before a path (`loader(`) is cut at the last bracket
  the path does not close.
- The claim is the sentence that holds the citation, joined across wrapped lines. The paragraph and
  sentence rules live in `plugins/pdex/tools/validate/extract/sentences.ts`, shared with
  `narration`; never add a second copy.
- A citation standing as its own sentence takes the sentence before it into the claim. A labelled
  `Key: value` line and a hard break each end the block. A table row is judged whole.
- A comma list (`<file>:6,15`) is one item per line. A range (`<file>:36-40`) is one item
  whose window spans the lines.
- A sentence is cut into clauses at a semicolon, and at a comma only when it cites two or more
  locations. Each clause keeps the line's label run (`Scope: In:`); a separator inside a code
  span does not cut; a clause that only points takes the clause before it.
- An alias prefix (`@/`, `~/`) and a link whose text cites a bare file name stay "no such file".
  The executor reads the raw text, so the citation text must be a path from the root.
- A claim written as the change ("export `X` on … line at `<file>:182`") fails, because the
  source cannot carry it. The fix is the document's: cite the present state. A cited line more
  than the window away from what it names fails. "Has no caller" is a claim no window can show.

**`specs`**

- A block is a spec when its own text carries Acceptance criteria. A heading whose marker sits
  only in its child specs (`## Tasks`) is a container.
- A heading with no task id inside one that has an id (`#### Verification` under `### C-1: …`)
  is part of that task.
- The task id is `plan`'s `C-3:` shape, so a `## Phase 1` container splits into its tasks.
- A run that finds no spec says why under "nothing to check". `finalize-plan` Step 7 treats
  exit 2 as the plan's scale, and the explanation lets the agent reshape a plan whose criteria
  sit in list items.

**The decision-log validators (`provenance`, `conflicts`, `gaps`)** share
`plugins/pdex/tools/validate/extract/decisions.ts`. It parses `## Goal`, `## Non-goals`,
`## Interview record` (`- A1 — Q: …` / `A: …`), `## Decision log` (`- **D1** (from A1, A2): …`) and
`## Gap candidates` (`- G1: …`).

- It reads those headings at any depth. A stories document may keep its record under `###`, and a
  record read as empty exits 2 and leaves every decision unvalidated. Exit 2 after an answer is
  recorded is not a clean run.
- Headings inside fenced examples are blanked. Goal and Non-goals come from the shallowest depth
  they appear at, so a task's own `#### Goal` never merges into the document's.
- `plan`'s Output section names those headings; `decisions.test.ts` asserts the skill names every
  heading the extractor reads. The contract is the pair.
- A bullet's wrapped lines are the decision's text. So `plan` Phase 2 puts rationale below the
  list: rationale inside a bullet is judged as if the owner had to have said it.
- A `Dn` with no `(from …)`, and one that cites an `An` the record lacks, fail in code.
- `provenance` is a Choice, `recorded` / `extrapolated` / `contradicted`: leave it, put the added
  part to the owner, rewrite in the owner's words. Its state is one decision and the answers it
  cites, each beside its question: an answer without its question reads as an extrapolation. Its
  floor is 0.3, calibrated on
  `plugins/pdex/tools/validate/tests/fixtures/plan-recurrence.md`. A false `FIX` costs one
  owner question; a false pass ships a decision the owner never made. A row near the floor lands
  as `FIX` or `DECIDE` by the run, so `plan` Phase 2.5 keeps a reader for each.
- `conflicts` is pairwise, n(n−1)/2 items of `{a, b}`, never the whole log in one state. The
  header prints the pair count, and past forty decisions the run warns first. Its Noul reads each
  decision as a requirement on the product. A conflict is `review`, never `fail`: which decision
  wins is the owner's call. Its `true` criterion names different situations as compatible; its
  `false` criterion names the kept-versus-severed case.
- `gaps` is two Nouls under `mode: "all"`, `answered` and `outside_scope`. The item fails only
  when both miss. Not one Choice: the item is fine if either absolute condition holds. The
  `answered` Noul's note says a rule stated for one situation does not settle a neighbouring one.
  Its floor is 0.75, so a candidate the model is unsure about goes to the owner. The planner
  writes the candidates, at least one per interview area, before the validator runs: a classifier
  judges text and cannot invent the question nobody asked.
- To review a skill change against its spec with the three: in a scratch document outside the
  repository, write the spec's instructions as `An`, each sentence the change added as a `Dn`
  that cites the instruction it implements, and the reviewer's suspicions as `Gn`.

**`findings`**

- A finding's `code` state is each distinct location its What names, up to three, each a window
  under a `// path` line. A finding with one location keeps the bare window. A cross-file defect
  cannot be seen in one window.
- `plugins/pdex/tools/validate/tests/fixtures/findings-cross/` holds twelve labelled
  findings.
- The question keeps the singular "the location it cites".

**`ownership`**

- It checks the promise "Never resolve a real design decision by assumption"
  (`plugins/pdex/skills/lead/references/ground-decide-verify.md` § Decision points). An
  agent that wants to keep moving calls a design decision a default, so the judgment must come
  from outside the agent.
- The pack is one Choice, `owner` / `engineer`. Its state is the choice's text alone: the agent's
  own "why" argues for its classification and moves the answer.
- It runs before the defaults are built on. A question after the build is an assumption already
  made.
- Its floor is 0.3: a false `owner` costs one question, a false `engineer` ships an assumption.
  Calibration is the ten labelled choices in
  `plugins/pdex/tools/validate/tests/fixtures/choices.json`.
- The state carries no quote from a project document: the classifier cannot tell a settling quote
  from an implying one. § Decision points settles such rows from the sources.

**`narration`**

- The pack is one Choice per sentence, `instructs` / `explains`, over the sentence alone.
  `plugins/pdex/tools/validate/extract/sentences.ts` keeps frontmatter, headings, tables,
  fences and indented blocks out, hands a list item the sentence that introduces its list, and does
  not split after `e.g.`, `i.e.`, `etc.`, `vs.` or `cf.`.
- Only the dev skill consumes it, so the "every pack is invoked" assertion scans
  `.claude/skills/` too.
- An `explains` row is a sentence to move here or to justify by name, never one deleted on the
  number. The two reasons a skill may keep stay the reviewer's call.
- Rationale older than the change under review is a sweep of its own, never a rider on an
  unrelated change. `update` goes first in that sweep.

**The finalize stamp and `material`**

- `plugins/pdex/skills/finalize-plan/scripts/finalize-stamp.sh --stamp` writes
  `> Finalized <date>, checksum <cksum>` under the plan's title; `--check` tells fresh from stale
  from unstamped. The stamp is state in the artifact, so a plan written on any path is caught
  when it is unfinalized.
- The stamp holds a checksum, not a commit: the finalized text is uncommitted when stamped. It
  uses POSIX `cksum`, which keeps the script on the runtime floor.
- On stale, `material` recovers the finalized text from git (the oldest commit with the stamp
  line), diffs it against the document and asks of each hunk whether an implementer would build
  differently. Each item is one hunk with both sides. Whitespace-only hunks are cosmetic in code.
  A finalized text that was never committed is `material` without a model call.
- `material` runs `--soft`: its answer without the model, "run the pass", is costly and never
  wrong.
- Ledger status is cosmetic in code: a checkbox flip, a cell of the **start now** column, and a
  `Frontier:` line with its wrapped lines. The tick rewrites all three. Everything beside them is
  judged: a note the tick adds, a changed `Consumes` cell, an `Owner questions` Status, a
  `## Frontier` section, a column under any other header. A block on a task belongs in the task's
  own text (`finalize-plan` Step 9).
- The stamp's checksum applies the same ledger rule, so a tick-only plan reads `fresh`. The rule
  lives twice, in `unledgered()` and in the script's `ledger_sum` awk, because the script cannot
  call Node. `material.test.ts` holds them to one answer. The awk gives the same checksum under
  BSD awk, BusyBox and mawk.
- The status band and `finalize-plan` Step 1 read `--check`, never `material`: `--check` stays
  on the runtime floor.
- A stamp over the raw lines, the format before the ledger rule, is accepted as fresh while those
  lines are unchanged.

**`restatement` and `--soft`**

- `update` Step 2 uses `restatement` to tell a rule the template gained from one the project's
  copy states in its own words. The pack has two options; low confidence and an `UNVERIFIED` row
  fall through to "offer it".
- A false gain puts a redundant hunk to the owner, who declines, and `packDeclines` remembers. A
  false restatement drops a shipped rule silently. So the floor can only remove noise.
- `--soft` turns a transport failure into an `unverified` verdict per item, and does nothing
  else. A bad pack or a malformed answer still throws.
- Give `--soft` only to a check whose caller has a correct answer without the model. Never give
  it to a check whose purpose is verification: a `citations` run whose classifier call fails
  exits nonzero.

**`dispositions`**

- The extractor turns each disposition into one fixed sentence per kind ("the statements keep
  this behavior exactly as described", "…alter part of it", "…say it no longer exists"), and the
  Noul asks whether the cited statements make it true.
- A `new` row is skipped. A row that cites no statement, or has an unknown disposition, is
  decided in code.
- The fixture is `plugins/pdex/tools/validate/tests/fixtures/stories-respec.md`.

### Always on

- There is no `enabled` flag. Thresholds live in the packs; the key is in the environment:
  `PERPLEXITY_API_KEY` for Decider, `TYPESAFE_API_KEY` for Jev.
- The config's `classifier` names an adapter file under
  `plugins/pdex/tools/validate/adapters/`: `decider`, `typesafe` or `none`. The suite
  holds the adapter files equal to the values the schema offers.
- `selectAdapter` in `classifier.ts` runs `resolve-config.sh --config-only` for the `--root`
  folder and then each parent. With a cache, it runs before the cache is read, as the cache key
  names the model the adapter asks. Without one, the lookup runs only when an item is left to ask;
  with `--answers` as well, `configuredClassifier` runs it alone and `PDEX_CLASSIFIER` is not read.
  A value the config sets wins over `PDEX_CLASSIFIER`; absent or `null`, the variable applies, then
  `decider`.
  A module path is accepted from the variable only: a path in a tracked config is one person's.
  `PDEX_CLASSIFIER` names an adapter under `adapters/`, or the path of a module that exports
  `adapter`. `none` sends nothing, whether or not a key is set, and gives the outcome of a
  missing key.
- An adapter returns its answers in the order of the items it was given and owns its own
  timeouts. The port, `classifier.ts`, sets none.
- `update`'s `restatement` check only removes redundant hunks from what it shows the owner, so a
  check it reports `unverified` leaves every hunk offered.
- A config `classifier` naming no adapter stops the run with exit 8, "the project config stops
  this check": the skill reports the check not done and tells the owner to fix the value, never
  re-runs it and never changes the config's `classifier` value; a skill whose job writes other
  config fields, such as `update`, still writes them. A `PDEX_CLASSIFIER` naming no adapter stops it with 64,
  as any usage fault. A config that is not one JSON object and a failed lookup stop it too. All of
  them stop before anything is sent, and `--soft` softens none of them.
- No config switches the checks off. A run with no classifier hands its questions over and
  exits 9, so every check is answered by a classifier or by an agent.
- A rejected key, a classifier still unreachable after its retries, an HTTP error other than
  401, 408, 429 and a 5xx (501 and 505 count as such an error: a retry gets the same reply), a
  200 whose body is not JSON, or an error the classifier throws that is no `ExitError` hands over
  the same way, with or without `--soft`. The line above `HANDED OVER:` names what happened
  (`FAILURE_LABELS` in `jev.ts`): `KEY REJECTED: …` when the service refused the key (401);
  `CLASSIFIER UNREACHABLE: …` when no answer came after the retries (no connection, a time-out,
  408, 429 or a 5xx other than 501 and 505); `CLASSIFIER ERROR: …` for the other HTTP errors, a
  body that is not JSON, and a thrown error. The skill quotes the line in its report: the check is
  done and the owner learns the classifier failed. Nothing remembers the failure; each run tries
  the key again.
- A 200 whose JSON has the wrong shape is a broken answer: the run exits 6, with no label and no
  hand-over.
- An answer the classifier returned before a run fails, with exit 9 or exit 6, is kept once the
  gate accepts it, so the next run does not ask it. On exit 9 its item is left out of the
  hand-over: the `--answers` run reuses kept answers, so its answers file must hold exactly the
  items handed over. An answer that could not be kept is handed over.
- No skill stops on a missing, rejected or unreachable key: it costs one subagent per check. A
  check is `unverified` only when no subagent can start or the answers fail twice. The skill then
  names it in its report, never calls it clean, and goes on.
- Every skill that runs a validator says what exit 2 means (asserted). Empty input is the common
  case and is no failure.
- A hook no-ops when it cannot run. A verification step that cannot verify exits nonzero and
  says why. Nothing prints "verified" for something it did not check.

### Hand-over

- With no classifier (`none`, or an adapter without its key), `handover.ts` writes the questions
  to a file under `os.tmpdir()/pdex-handover/`, named by a hash of the validator and of
  what picks its items, and stops with exit 9. `--soft` does not change that.
- Before it writes, it removes an answers file left at that path: a subagent cannot overwrite a
  file it may not read. A file it cannot remove or write stops the run with exit 3.
- `--answers` is a `Classifier` over the agent's file, so floors, controls, reports and exit
  codes need no code of their own. An item's id hashes its questions and state, so answers for
  other questions or another input match nothing and exit 10. Answers from an agent are never
  cached.
- The certainty words stand for probabilities: `certain` 0.99, `probable` 0.7, `uncertain` 0.45.
  `certain` and `probable` clear every floor up to 0.65, and `uncertain` misses a 0.5 floor
  whichever way a Noul leans: check a floor you add or raise against the three. A pack question
  that is neither choice nor noul stops the hand-over with exit 6.
- A skill answers exit 9 by one procedure,
  `plugins/pdex/skills/review/references/agent-judge.md`: one judgment-tier subagent
  reads the hand-over file, follows it, writes the answers file and reads nothing else; then the
  same command runs with `--answers`.
- Every skill and reference that runs a validator points to
  `plugins/pdex/skills/review/references/validator-exits.md` for exits 6, 7, 8 and 9 (asserted),
  from the section that runs it; that file's exit 9 row points to `agent-judge.md`. None
  restates either. A caller keeps its own rows for its normal results (0, 1, 2, 3, 10), its "any
  other nonzero: fix and re-run" row, and what an `unverified` check does in its own report.
- The brief forbids reading anything but the hand-over file: the control items sit in it
  unmarked, and a subagent that reads the controls folder answers them by lookup.
- The calling session reads neither file and changes no text the validator reads until the
  answered run ends. A session that reads the hand-over file takes the control items for another
  document's text; an edit during the answering makes the answered run exit 10.
- The reference says what such an item is: an item about another text is a check item, and
  never a reason to report `unverified` (asserted). Without that sentence a session meets the
  items in the subagent's reply and reports every check `unverified`.
- On exit 7 or 10 from the answered run, the step runs the command without `--answers`, starts
  one fresh subagent on the new files and never messages the first: an agent that missed a
  control does not mark its own work. A second exit 7 or 10, or no subagent, reports the check
  `unverified`.
- For those two exits the reference's table replaces the calling step's own rows, which are
  written for a classifier's run. Its count of first and second time is per text.
- A step that waits for a clean run, or acts row by row, needs a rule for an `unverified` check.
  The reference's default: the wait ends and no later step is held back. A step that must do
  otherwise says so beside its call.
- The reference names `run_in_background` and its value. A subagent call that leaves it unset can
  start in the background, and a headless session then ends its turn before the answered run.
- Two overlapping runs of one validator on one input share a hand-over path. The retry bounds
  the damage.
- `plan` prints its report block as its last text, after the finalize pass. A session writes no
  report between two tool calls, so the block's `Finalize:` line carries the pass's outcome.
- An agent's answers are measured against labels on `citations` only.
- The hand-over line names the hand-over file and the answers file to write, the same path ending
  `.answers.json`, and says to run the same command again with `--answers <that file>`. One
  validator on one input names the same file on every run. Under `--json` the line goes to stderr
  and stdout stays empty.
- A run without the key prints nothing else and writes no `--out`, except that `conflicts` with
  more than 40 decisions also prints its "will be slow" warning to stderr. A run handed over after
  a classifier failure prints the failure line above the hand-over line, on the same stream, and
  a `conflicts` run without `--json` prints its header line above that.
- A run given `--answers` sends nothing. It judges the answers as a classifier's: floors, `FIX` and
  `DECIDE`, the controls and exit 7, `--json`, `--out` and the exit codes. It reuses kept answers.
- An answers file that lacks an item, holds an unknown one or a misshaped answer, or that is
  missing or not JSON, exits 10 and names the item or the file.
- Answers belong to one hand-over. After the text the validator reads changes, the skill runs the
  command without `--answers` and starts over.
- `evals/cases/plan-no-classifier/` measures the path; `handover.test.ts` runs every pack through
  it.

## Keeping `init` and `update` in agreement

`init` and `update` write the same files. A change to what one writes is a change to both. The
suite cannot catch a disagreement, and a careful re-read does not find one: walk the grid.

- When you touch anything `init` creates, check for each artifact that `update` has a defined
  answer for each state the artifact can be found in.
- On a change that spans both skills, review the pair, not the diff. These defects live between a
  changed file and an unchanged one.
- A new config field also follows step 4 of "Adding a new skill".
- A behaviour in a state the grid does not cover is a new grid cell plus the skill change it
  implies.

### The grid

The columns are project states: **absent**; **present & current**; **stale** (the template moved
on); **hand-edited since**; **no longer backed** by the config. A step is `update`'s unless a cell
names `init`.

A project is adopted in one scope, project or personal. Both skills take every path from
`resolve-config.sh --path <kind> --scope <scope>` or from a script's `file:` line. Each table
opens with a **Scopes** line. Where it gives a personal path, the same rows apply there.

**A config field**

Scopes: project, `.claude/workflow.config.json`; personal, the `--path config` file (gitignored).
The same line holds for every config key below.

| State | `update` does |
| ----- | ------------- |
| absent | Step 4 asks, offering value, `null` or skip, and records a decline as `null`. A placeholder question offers value or skip only: a glob cannot be `null`. A placeholder token with no recorded answer (the render's exit 4) is in this state, and so is a stack in `stacks` with no `stackConfig` entry (exit 3): Step 4 asks each key the mapping table in `config-schema.md` lists for it. A skipped placeholder leaves the stack's rule file unwritten, in `init` as in `update`, and both reports say `not rendered — values missing: <names>`. The skip is recorded as the `packDeclines` anchor `stackConfig.<stack>.<key>`, for a stack in `stacks`: while `version_relation:` is `equal`, Step 3 shows that line and Step 4 does not ask that key (other missing keys are still asked); a new plugin version, or the owner naming the stack (Step 5, then Step 7 renders it), asks again. Step 6 of either skill drops the anchor when it writes a value for the key; a second skip keeps it |
| present & current | leaves it. `null` is a recorded answer |
| stale | migrates legacy shapes (single-object `packageManagerPolicy`, regex-alternation `forbid`, `pnpx`). Re-opens a recorded value only when a constraint changed. There are two: (a) a mutating `commands.check`, where a "keep it" answer is recorded as `checkMutationAck` and not raised again until the value changes; (b) a `stackConfig` value whose every rendered `paths:` entry binds nothing, in a render whose `paths checked:` line reads `0 bound / <m> unbound`, re-asked with the project's own rendered entry as the default, or with no default when the template gained the entry. A skip there keeps the value and is recorded as an absent key's skip, so it is asked again only at a new version |
| hand-edited since | leaves it unless the user names it (Step 5) |
| no longer backed | clears the dependants of a cleared parent: `docs.tasks` set to `null` leaves its file-name fields unreachable, and a stack dropped from `stacks` leaves a `packDeclines` entry that would suppress hunks on re-adoption. `init` Step 6 and `update` clear them in the same write. A reading skill treats a file name under a `null` parent as unset |

For (b), a sibling entry bound by the same token counts as the token answered. The renderer's
`re-ask:` line decides, so no unbound entry is put to the user as a question it cannot pose.

**The `hooks` key in the config** (`init` Step 6 writes it and `update` Step 6 completes it; the
names come from `hook-switches.sh`; neither skill asks)

| State | `update` does |
| ----- | ------------- |
| absent | Step 2 records every switch as missing, which is drift. Step 6 writes the block: every hook `true` and `capExemptAgentTypes: []`. Until then every hook is on |
| present & current | carries it through, `leadCommands` included |
| stale | a missing switch is drift, and Step 6 adds it as `true`. A boolean key that names no hook is an `unknown:` line in Step 3: never drift, never removed. For a `hooks` value that is no object, `hook-switches.sh check` refuses, and `update` relays its line |
| hand-edited since | every set key stays: both skills add keys and change none |
| no longer backed | the `unknown:` case |

**The `classifier` key in the config** (`init` Step 6 asks it; `update` Step 4 asks it when
absent, through the missing-field check)

| State | `update` does |
| ----- | ------------- |
| absent | Step 2 reports `missing_field: classifier`. Step 4 offers `decider` (the default), `typesafe` or `none`. Until answered, `PDEX_CLASSIFIER` applies, then `decider` |
| present & current | leaves it. `null` is a recorded answer and means `PDEX_CLASSIFIER`, then `decider`, to a validator. "No classifier" is the value `none` |
| stale | never re-opened. `validate-config.sh` prints `classifier: invalid (<value> — valid: <names> or null)`, the names being the adapter files; Step 2 makes it a Step 3 line and never edits the value. With the adapters folder missing it prints `classifier: unchecked (adapters folder not found)`, also a Step 3 line. A value that names no adapter stops each validator run with exit 8 and a line that names the config and the value. The owner fixes it |
| hand-edited since | leaves it: the config's value wins over the variable |
| no longer backed | an adapter removed from the plugin: the stale case |

**The `docs.tracker` key in the config** (written by `init` Step 5 alone, through
`tracker-interview.md`; `validate-config.sh` lists it on `fields_not_counted:`)

| State | `init` does | `update` does |
| ----- | ----------- | ------------- |
| absent | Step 5 asks where tasks live. An outside tracker writes the object; local files and "not tracked" write `null` | nothing: no `missing_field:`, no question. Absent reads as no tracker |
| present & current | a re-run asks again; Step 6's merge keeps or replaces the object | carries it through |
| stale (invalid by `tracker.jq`, or a pattern `grep -E` rejects) | Step 5's answer replaces it | nothing: no drift, no question, no line. The fault shows where the lookup runs: it exits 4, `count-tasks.sh` exits 6, `workflow-block.sh` exits 4. The owner fixes it |
| hand-edited since | as present & current | carries it through |
| no longer backed | no such state: a tracker with `docs.tasks` `null` keeps each ticket's plan in the chat | — |

**The `comments` key in the config** (written by `init` Step 5 alone, as its last question,
through `comments-interview.md`; `validate-config.sh` lists `comments.style` and
`comments.publicEntries` on `fields_not_counted:`)

| State | `init` does | `update` does |
| ----- | ----------- | ------------- |
| absent | Step 5 asks `default` or `agentic`, and for `agentic` the globs of the public entry points. Step 6 writes one object, `publicEntries` `[]` for none | nothing. Absent means `default` to every reader |
| present & current | a re-run asks again with each recorded value as the default; a `default` answer keeps a recorded list | carries it through |
| stale (invalid by `comments.jq`) | Step 5's answer replaces it | nothing. The lookup prints `comments: invalid` and exits 4; the reminder hook runs in default mode. The owner fixes it |
| hand-edited since | as present & current | carries it through |
| no longer backed | no such state: a list kept under `default` is valid and unused | — |

**A stack's rule file**

Scopes: project, `.claude/rules/<stack>.md`; personal, the `--path rule --name <stack>` file
(gitignored).

| State | `update` does |
| ----- | ------------- |
| absent | renders it (Step 7) when the stack is active and its render exits 0 or 7. An uninstalled pack is a Step 3 line, never a question: no decline is recorded for it. A placeholder skipped at Step 4 (or at `init` Step 3) leaves it absent, and the report says `not rendered — values missing: <names>`; at the installed version, a stack whose every missing value is skipped is that Step 3 line, never drift. A render that exits 1, 2 or 6 is a Step 3 line relaying its message |
| paths partly bound (`paths checked: <n> bound / <u> unbound`, `n` and `u` above 0) | a Step 3 line naming the unbound entries; never drift, never a question, even when a `re-ask:` token is named |
| no path bound (`paths checked: 0 bound / <m> unbound`), a `re-ask:` token named whose key is not skipped | stale: drift, and Step 4 re-asks the tokens the `re-ask:` line names |
| no path bound, `re-ask: none` (every unbound entry literal), or every named token skipped | a Step 3 line; never drift: Step 4 would have nothing to ask, and the pack would never reach "already current" |
| present & current | leaves it |
| stale | merges. Several drifted packs get one batched ask |
| hand-edited since | project-only hunks are no drift: kept, never overwritten by default. Neither is a restatement of a rule the copy pins, nor a hunk in `packDeclines` |
| no longer backed | an orphaned rule: it still loads by path match, while `review`, which iterates `stacks`, no longer covers it. A Step 3 line names the split coverage; Step 5 reconciles it by name. Never an ask: it would fire forever on a project that keeps the orphan on purpose. `review`'s directory-exclusion pass still honours the orphan's "never review" notes |

**The `## Workflow` block** (rendered and written by `workflow-block.sh` between a begin and an
end marker; `init` Step 8 runs `apply`, `update` Step 2 runs `check` and Step 8 runs `apply`)

Scopes: project, the root `CLAUDE.md`, or `.claude/CLAUDE.md` when that file holds the section and
the root file holds neither a marker nor a heading; personal, the `--path text` file (gitignored).
Neither skill writes the project's `CLAUDE.md` in personal scope. The states are the ones
`workflow-block.sh check` prints. The substituted values are the script's, defined in its
`--help`. The text below the end marker is the project's own.

| State | `init` does | `update` does |
| ----- | ----------- | ------------- |
| `absent` (no file; or no marker, no heading and no open fence at the end) | `apply` creates the file or appends the block | Step 2 records drift; Step 8 writes as `init` does |
| `current` (the span equals the render byte for byte) | `apply` writes nothing | not drift. Step 8 runs `apply` when the run changed `stacks` or a `docs.tasks*` field |
| `stale` (any line but the begin marker differs from the render) | `apply` replaces the span | drift; Step 8 replaces the span. An edit between the markers is overwritten, as the begin marker says |
| `unmarked` (no marker; one or more `## Workflow` headings) | `apply` replaces every such section by one block at the place of the first, and prints each sentence the block does not hold: `retired:` when it matches `workflow-retired.txt`, else `dropped:`. The skill relays each line, tells the owner once to paste a wanted `dropped:` sentence below the end marker, and never writes either kind back | drift; Step 8 does as `init` does and asks nothing |
| a target that cannot be written or is a symbolic link | `apply` writes nothing, exit 6; the skill relays the line and goes on | reports it; the block stays drift |
| `broken` (any other marker arrangement, or a fence never closed that an append would land in) | `apply` writes nothing, exit 5; relayed | a Step 3 line; never drift, never repaired |
| a `duplicate:` heading (a `## Workflow` heading outside the span) | the section it starts is the project's and stays; relayed | a Step 3 line; never drift |
| a tracker project | `apply` renders the tracker part in place of the next-task part. The plans line, the five next-task bullets and a sixth ready-to-move bullet follow only when `docs.tasks` is a non-empty string | as `init`. Setting or removing `docs.tracker`, or `docs.tasks` in a tracker project, makes the block `stale`. A changed key pattern changes no line |
| an invalid `docs.tracker` | `check` and `apply` write nothing and exit 4; relayed | Step 2 relays the line; never drift |

- The begin marker's version is the version that last changed the block's text. An upgrade that
  changes no line leaves the block `current`. A newer template, a changed config value and a
  changed skill list each make it stale.
- **A change that removes or rewords a sentence of `workflow-block.md` adds the earlier sentence
  to `plugins/pdex/skills/init/scripts/workflow-retired.txt` in the same change.** Write
  each value that differs between projects as `{*}`. A `` `{*}` `` with a backtick on both sides
  matches only a list of backticked names; write any other backticked value so that the wildcard
  does not touch both backticks.
- A line that starts with three backticks and holds a backtick after them is an inline code span
  and opens no fence in the script's scan.
- `evals/cases/update-workflow-block` and `evals/cases/update-personal-scope` measure `update`
  here.

**The comments-style section** (the section of `comment-style.md` that the lookup's `comments:`
line names, offered by the condition in `claude-md-sections.md`)

Scopes: the file the `workflow-block.sh` `file:` line names; else the `--path text` file.

| State | `init` does | `update` does | `comment-audit` does |
| ----- | ----------- | ------------- | -------------------- |
| absent, due an offer | offers once. A yes appends; a no is recorded under `packDeclines.workflow` with the anchor `## Comments` | Step 2 records drift; Step 8 offers as `init` does | writes nothing and reports `section: absent` |
| absent, not due (the project's own convention, or a recorded decline) | no offer | never drift | as above |
| present & current | leaves it | leaves it | leaves it |
| the plugin's text of the other mode | leaves it: it is a section named like "Comments" | leaves it | `comments-section.sh --write` replaces it with the current mode's text |
| stale, or hand-edited | leaves it | append-only: never re-rendered or diffed. New wording is a Step 5 request | `section: edited`: the session compares it in intent. Differing rules are overwritten (`--force`) only on the owner's yes. On a no, or a refused write, the report gives the whole section to add by hand |
| more than one section heading | leaves it | leaves it | writes nothing; `section: multiple` |

The decline anchor is `## Comments` in both modes: it names the offer, not the heading appended.
Both skills' summaries name an append, which adds about 30 lines to the text file.

**An `enabledPlugins` entry**

Scopes: project, `.claude/settings.json`; personal: none.

| State | `update` does |
| ----- | ------------- |
| absent | adds it, resolving the `@<marketplace>` half by the ordered lookup of `plugin-enablement.md` item 1, never assuming the canonical name |
| present & current | leaves it |
| stale | a dead key (its marketplace half names nothing installed): reports both names and asks. Step 2 records it from `inspect`'s non-interactive lookups only, and nothing on `dead_key: unknown` |
| no longer backed | matches `pdex@` by prefix, never adds a second, and repairs a pair by asking which to keep |

**A `"hooks"` block in `settings.json`**

Scopes: project, `.claude/settings.json`; personal: none.

| State | `update` does |
| ----- | ------------- |
| absent | never writes one |
| hand-edited since | leaves non-plugin hooks alone |
| no longer backed | removes entries that resolve to this plugin's hook scripts and prunes emptied levels |

**The `extraKnownMarketplaces` entry** (the download reference, written with the `enabledPlugins`
entry by `settings-surgery.sh enable --share`)

Scopes: project, `.claude/settings.json`; personal: none.

| State | `init` does | `update` does |
| ----- | ----------- | ------------- |
| absent | `enable --share` adds it for a `github` or `git` source. Otherwise `enable` runs without it and Step 10 says why none was written | `download_reference: absent` is drift; Step 9 adds it as `init` does |
| present & current | no write | leaves it |
| stale, or hand-edited | an entry that differs from the known source is kept and reported | never changed; `differs` is no drift |
| no longer backed | the marketplace is now a local folder or unlisted: `--share` refuses and the entry stays | the entry stays |

**The ESLint rule copy** (written by `install-rule.sh`; `help` writes and refreshes it on the
owner's request)

Scopes: each tracked file named `agentic-comments.mjs`, in both scopes.

| State | `init` does | `update` does |
| ----- | ----------- | ------------- |
| absent | nothing; its comment questions point an `agentic` project with an `eslint.config.*` file to `help` | reports nothing |
| present & current | nothing | reports nothing |
| stale, or hand-edited (`--check` compares bytes) | nothing | a Step 3 line with the path, both versions and `help` as the refresh. Never drift, and it writes nothing |
| no longer backed (the mode is no longer `agentic`) | nothing | as above: `--check` does not read the mode |
| under another name, or untracked | nothing | not found |

**The plan store** (under the home folder, only when `docs.tasks` is `uncommitted`)

Scopes: one store in both scopes, keyed by the main worktree plus the project's path below the
repository top. A linked worktree shares the main checkout's store.

| State | `update` does |
| ----- | ------------- |
| absent | creates it silently (Step 9, `plan-store.sh apply`): the recorded `docs.tasks` is the answer |
| present & current | leaves it |
| hand-edited since | a file where the store, its parent or its root belongs: `apply` exits 5, and `update` reports the line |
| no longer backed | `docs.tasks` moved away: the store stays, since it may hold open plans |

Only `init` offers the two allow rules. `init` Step 10's `Plan store:` line repeats their outcome,
because a headless run's reply is its final message only.

**The ignore block in `.gitignore`** (a comment line and the patterns `personal-ignore.sh`
derives from `scope-files.tsv`; written by `personal-ignore.sh apply`, by `init` after every other
write and by `update` Step 9)

Scopes: personal, the project root's `.gitignore`; project: none, but for the last row. The
states are the ones `personal-ignore.sh inspect` prints.

| State | `init` does | `update` does |
| ----- | ----------- | ------------- |
| absent | `apply` appends the block, creating `.gitignore` if needed | drift; Step 9 writes as `init` does |
| complete | nothing | not drift |
| partial | `apply` rewrites the first block as every pattern it held or no line held, in list order | drift; Step 9 repairs it |
| partial: holds retired lines (an older block's line for a kind the one `.local.` pattern covers) | `apply` deletes them from every block and rewrites the first block as in the row above | drift; Step 9 repairs it |
| hand-edited (a pattern changed, or covered only by a broader pattern) | `apply` adds the exact pattern; every line the owner wrote stays | as `init` |
| not committed | Step 10 tells the owner to commit `.gitignore`: until then a new worktree does not ignore the personal files | a Step 3 line on every exit; never drift |
| project scope chosen, and the block is present | Step 9 runs `personal-ignore.sh remove`; on `written: yes`, Step 10 says to commit `.gitignore` | does not look: it runs the script in personal scope only |

In project scope `init` removes the block because a team's verification kit is tracked at the
kit's path, and a kept block ignores it.

**A registered extension file** (the file an `extensions.skills.<skill>.<slotId>` entry names;
neither skill writes the file or the entry)

| State | `init` does | `update` does |
| ----- | ----------- | ------------- |
| current | nothing | reports nothing |
| stale `formatVersion` | a re-run's Step 10 names it | Step 2 reports it and never rewrites it; the `Extensions:` line names `help` |
| missing file | nothing | Step 2 reports it; never recreated, never unregistered |
| no entry | Step 10 names `help` as the way to add one | the `Extensions:` line says `none registered` |
| no slot header, or another slot's | nothing | reports nothing. The consuming skill's Step 0.5 warns and goes on with built-in behaviour |

**Repository states**

| State | `init` does | `update` does |
| ----- | ----------- | ------------- |
| both config files in one repository | reads the project config; Step 0 says the personal one is ignored | the same |
| a linked worktree whose personal config is the main checkout's | Step 0 names the `main:` folder, tells the owner to run `init` there, and stops before any question | Step 0 names the folder, says to run `update` there, and stops |

- Both stop there because `worktree-personal-files.sh` overwrites the worktree's personal files
  with the main checkout's at the next session or subagent start. `verify-kit` stops there too.
- In such a worktree, `resolve-config.sh --path <kind>` without `--scope` prints the main
  checkout's absolute path for a file the worktree lacks, so a reader such as `review` reads the
  main checkout's rule file. With `--scope`, which every writer passes, it prints the path
  relative to the worktree.

**`docs.features`**: set while the directory is absent, `plan` creates it, as it does
`docs.tasks`.

### Rules around the grid

- **Every cell that asks is also reachable without asking.** Check what the next run does after
  a "no". `update`'s value is that a current project finishes silently; an ask on a state a
  project can stay in forever destroys that.
- **The step that acts on a cell must be reachable.** `update` Step 2 is the only place drift is
  recorded, and Step 3 stops on "Step 2's list is empty", never on a hand-kept exception list. A
  check added elsewhere goes into Step 2 too. When adding a check, ask "what does the user see on
  run two, after answering?", not "does it detect the state?".
- **Drift means template-gained hunks, never "any diff".** Step 2 classifies hunks as
  template-gained, project-only or formatting-only. Two states are drift whatever the hunks say: a
  copy that lost `## Reviewer` or its guard comment (invariant 5), and a copy whose rendered
  `paths:` bind nothing (`paths checked: 0 bound / <m> unbound`) while its `re-ask:` line names a
  token. A partly-bound copy, or one with `re-ask: none`, is a Step 3 line.
- **A restatement is not a gain.** Step 2 tests it on normative content, not on shared lines: a
  template's generic phrase and a project's concrete pinning share no lines. It is a judgment, so
  no assertion holds it. A per-pack version marker would not replace it: a marker says that a
  template changed, not how.
- **A declined hunk is recorded so a pack converges.** `packDeclines` holds, by anchor, each
  declined pack hunk under its stack's key, and a declined comments-style offer under `workflow`.
  - Step 2 drops a gained hunk whose anchor is recorded, and calls stale a key other than
    `workflow` that names no active stack.
  - Step 3 reports the count on every exit: a project with declines sits on the "already
    current" exit for good.
  - Step 5 clears a stack's hunk anchors when the user re-opens its hunks by name, and its whole
    entry when the user drops the stack.
    Step 6 writes the config without the stale keys.
  - Steps 7 and 8 write a decline outside the config step, because it is not known until the
    offer is made.
  - An anchor `stackConfig.<stack>.<key>` is a skipped pack value, not a hunk. `init` Step 6 and
    `update` Step 6 write it for a stack in `stacks` and drop it when they write a value for the
    key. `update` asks it again only
    when `configVersion` differs from the installed version or the owner names the stack, so a
    project that keeps a value open still reaches "already current" (the first rule above).
  - `init` never reads the hunk anchors: a full re-interview renders every pack from the template.
    `init` Step 6 clears a dropped stack's entry; `init` Step 8 reads `workflow` for the
    `## Comments` anchor only.
- **`## Workflow` is replaced whole; a pack is merged.** Both skills run the same
  `workflow-block.sh apply` and neither asks. No `packDeclines` entry exists for the block.
- **Keep two easy-to-miss cells filled**: the orphaned rule file, and the prefix-versus-literal
  `enabledPlugins` key (a fork's marketplace name enables the plugin twice and registers every hook
  twice, most often on a re-init, so init keeps a name already recorded; or the canonical key
  is written for a marketplace nobody installed).
- **A re-asked path token offers the answer on disk.** Step 4 reads the rendered rule first and
  offers the glob it uses: the project has usually fixed the rule by hand and left the config
  behind.
- **A rendered `paths:` glob that matches nothing is as broken as a leftover `{{TOKEN}}`.** Two
  guards, both needed: `init` Step 3 asks frontmatter tokens in path form and Step 7 checks each
  rendered glob (`render-pack.sh --check-paths`, exit 7, which `update` Step 2 reports from its
  scratch render); and the suite asserts that no schema example feeding a `paths:` token starts
  with `$`. A prose token may carry an alias.
- **A rendered pack has one procedure**, `rendered-packs.md`, read by `init` Step 7 and `update`
  Steps 2 and 7. `render-pack.sh` exits 5 and 8 mean a damaged plugin: report it, never edit it.
  Exit 6 stays "fix and re-run", because a config value can cause it. A stack the damaged plugin
  could not render is not drift: Step 3 lists it on every exit, and Step 2 never also records it.
  Step 3's empty-list stop cannot hold a state that is both not drift and recorded.
- **Both skills render through the project's formatter** (`render-pack.sh --format`). The
  formatter runs on a copy inside `.claude/rules/`, never at `--out`, so `update`'s scratch render
  gets the installed file's config. A formatted install diffed against an unformatted render puts
  every reformatted line to the restatement judge.
- **The `commands.check` mutation check is bounded** (`init` Step 4): the named script and what
  it references in the same manifest. A `--fix` or `--write` flag, or a `:fix` name, is the
  signal. Say what was not inspected.
- **When `settings.json` does not parse**, both skills write nothing there and say what stays
  broken, as `update` Step 0 does for an invalid config.
- **`review` and `debug` read rule files by the config's `stacks`; a session loads each
  `.claude/rules/` file by path match.** A stack dropped from the config keeps its rules and
  loses its reviewer. When editing `update`, check the consuming skill.
- **`configVersion` is a report line, never a gate.** `update` keys every check off disk state.
  A config with no `configVersion` predates 0.6 and reads `version_relation: absent`.
- **`init` Step 0** announces an existing install and points at `update`. It never switches
  silently: the user may want the full re-init. On an unparseable config it names both ways
  forward. A full re-init keeps every later step's diff-and-ask: the Step 0 redirect is the fast
  path, not what makes a re-run safe.
- **`init` Step 9 never writes hooks into a project's `settings.json`.** Claude Code loads an
  enabled plugin's `hooks.json` itself, so a copy runs each hook twice. The `zero` pack's
  schema-regenerate hook is an advisory, never wired: it is tied to one project's schema path.
- **The `## Workflow` section names the plugin before any command** and tells an agent without
  it to skip the section. The next-task subsection sits inside that section and has no opening
  of its own, so it names no `/pdex:` command. No rendered template outside that
  section names one (asserted).
- **The comments-style section lives in the text file, not in a pack**: it is tied to no file
  path. Its detection is a heuristic list of heading names, so it is offered, never appended
  unasked.
- **Config stays JSON.** `jq` is the hooks' only parser.
- **`packageManager` is recorded and runtime-inert.** It only derives `packageManagerPolicy` and
  pre-fills a re-interview. An unknown key in a project's config (`commands.dev`) is harmless:
  `update` flags missing fields, not extra ones.
- **`docs.decisionsIndexFile` set while the file is absent**: `debug` Step 1b and `plan` both
  treat the failed read as "no ADRs". The settled answer for both is to list `docs.decisions`, as
  the `null`-index branch does.
- **`commit`'s gate checks the working tree, not the staged subset.** If that bites, the fix is
  wording on `commit`'s Verification line, not a second check run.
- **The decision profile lives in the plugin, not in machine-local memory.** `lead` carries
  "briefs forbid ranking; verdicts stay with the orchestrator" and "probe a subagent's claim with
  an input it did not choose". The agent rules that `personal-setup` writes
  (`plugins/pdex/skills/personal-setup/references/imprint.md`) carry the two conduct
  defaults: research gates building, and a delegated decision takes the conservative, reversible
  option, recorded so the owner can veto it.

## The three task-file shapes — every task-reading skill handles all three

`docs.tasksSequenceFile` and `docs.tasksIndexFile` are each nullable, so there are three shapes.

| Shape | Fields | Ledger |
| ----- | ------ | ------ |
| **multi-section** | `tasksSequenceFile` set, `tasksIndexFile` set or `null` | the sequence file names the active sections, in its order of first mention; section files under `docs.tasks` hold the boxes |
| **single-index** | `tasksSequenceFile` `null`, `tasksIndexFile` set | `{docs.tasks}{docs.tasksIndexFile}` is the ledger, grouped by phase headings |
| **section files only** | both `null` | no ledger file; the `.md` files directly in `docs.tasks`, in file-name order |

- A skill that reads or writes the ledger names all three shapes. No grep finds a miss: check a
  change to task-reading logic against every row, and test it on the section-files-only shape. A
  skill that branches on the sequence file alone builds a path from a `null` file name there and
  answers "no tasks".
- In the section-files-only shape there is no recursion into subdirectories, and a file with no
  checkbox is a section with zero tasks. Per-phase subdirectories would be a new grid state.
- `docs.tasks` `null` is a fourth state: the project tracks no tasks in files. With no tracker,
  every task-reading skill says so and skips.
- A tracker project (the lookup's `tracker:` line holds a pattern) is a state of its own,
  whatever `docs.tasks` holds ("A project whose tasks live in an outside tracker").
- **A file-name field is a name, not a path.** Always interpolate it under its directory:
  `{docs.tasks}{docs.tasksIndexFile}`, `{docs.decisions}{docs.decisionsAdrTemplateFile}`
  (asserted). A bare field resolves to the repository root.

**Order**

- In the multi-section shape the sequence file's order of first mention is the task order.
  `plugins/pdex/skills/lead/scripts/count-tasks.sh` computes `first_open:` in it. The
  other shapes sort file names bytewise.
- The sequence file has three writers. `plan` adds a mention, after the sections already named: a
  mention added earlier makes the new section the frontier. The tick and `finalize-plan` Step 8
  rewrite entries in place.
- Position is the only order. `plan` writes a bullet list, never numbers an entry, and names
  sections instead of citing their place. The suite bans "lowest-numbered" in runtime files. The
  counter accepts a numbered list and ignores the numbers.
- The file's format stays the project's. `plan` converts a numbered list, asking first, at the
  moment it would insert into it. `update` only reports one: converting would make it a ledger
  writer. The order rule and the conversion live in
  `plugins/pdex/skills/plan/references/sequence-order.md`.
- `plan`'s file-name prefix applies only when there is no sequence file. `plan` names each
  startable task by its text, never as "the first box" or a `file:line` (asserted).
- `finalize-plan` Step 8 keeps the `- [ ]` boxes where `plan` put them and adds no second
  checklist. It updates `{docs.tasks}{docs.tasksSequenceFile}`, whose frontier names tasks that
  its Steps 5 and 7 renumber and rename.

**Success criteria**

- A box under a `Success criteria` heading, at any depth and in any case, is a done-gate, not a
  task. `count-tasks.sh` keeps it out of every task count and reports it on `criteria_counts:`
  and `criteria_open:`.
- A criterion gates a unit: in the single-index shape the heading its Success criteria heading
  sits under; in the other shapes its file.
- `criteria_due:` names the criteria frontier, and `frontier:` the unit the next item sits in.
  `task-ledger.md` reads those lines; prose cannot compute them.
- `task-ledger.md` verifies the unmet criteria when a section's last task ticks, and completes
  the section only when both counts are full. A criterion only the owner can check is asked
  about, not retried.

**Finding a task**

- A task is found by its id through `count-tasks.sh --task <id>`, never by prose. It searches
  every `.md` in `docs.tasks` and ranks a heading that starts with the id above a box that
  mentions it.
- The index mirror is reported as `task_mirror:`, and `lead` ticks that box too.
- A lookup that could not read a file prints `totals_complete: no` before `task_missing:`.
  Without it a tracked task reads as untracked and gets a duplicate box.
- For a plan that tracks status without boxes, a heading that starts with the id reports
  `task_unboxed:` with its line, so the box goes under that heading.

### The next task, the frontier and the stamp gate

These rules live in `plugins/pdex/skills/lead/references/task-ledger.md` and, in short,
in the `## Workflow` block. The two state one rule, for a session with `lead` and one without, so
a change to the next-task rule is a minor version bump.

- When several tasks can start, one question picks: "which task, completed first, makes all the
  other tasks easier to do?" The model answers it from the plan's `Produces`, `Consumes` and
  parallel-work notes. It is a question, not a ranking procedure; a script that counts consumers
  is the next step only if the prose picks wrong in the field.
- The reference counts tasks that cannot start yet among "the other tasks", and counts unblocking
  as making easier.
- The session asks when its choice is not `first_open:`. When no task eases another it takes
  `first_open:` without a question.
- `finalize-plan` does not rank the `Frontier:` line: a ranking goes stale after one tick.
- § The tick marks a completed section done in the sequence file and names the next, in the same
  uncommitted change. A frontier left stale by a session without `lead` is cosmetic: readers take
  the first incomplete section.
- § The tick keeps the plan's start-now column and `Frontier:` line current: `done` for the
  ticked task, `yes` for each task it unblocks. The stamp and `material` read these as ledger
  status.
- § The stamp check runs before § Choosing the task and before any act on a plan document. The
  counter's `plan_doc:` lines name what to gate on. A stale plan must never choose the task.
- § The tick adds the task spec's own `**Verification:**` to the gate, beside `commands.check`. A
  manual step there goes to the owner. The config commands can pass without looking at the task.
- A plan with task specs and no finalize stamp is read and reported with its faults, and nothing
  is built.
- A blocked task lets only tasks that do not depend on it go on.
- A fault outside the task is left, the task is not ticked, and the fault is named with file and
  line.
- The block makes the owner's request the condition for working the next task: a session reads
  the block on any request.
- The end row of `task-ledger.md` names the section the run worked.

### A project whose tasks live in an outside tracker

`docs.tracker` records the tracker. `plugins/pdex/skills/plan/references/tracker.md`
holds the procedure. `init` Step 5 is the one place the field is asked.

- The tool that talks to the tracker stays outside the plugin. The plugin ships no client, holds
  no credential and calls no service.
- `read` and `create` are instructions in words, not commands: the tool differs per setup. The
  key pattern is the one value that is matched, through `_tracker-pattern.sh`.
- A ticket key is then the task. The planning skills read the ticket as the config's `read`
  says, and keep one local plan file per ticket when `docs.tasks` is set.
- The ticket is the only status. A plan file's boxes are the ticket's working checklist. A skill
  only says, with the key, that the ticket is ready to be moved. No skill writes to the tracker
  unless the owner asks.
- A missing `tracker:` line reads as no tracker to every skill. So the lookup prints `invalid`
  for a malformed field instead of omitting the line, and `none` and `invalid` are words a
  `keyPattern` cannot be.
- In a tracker project, `count-tasks.sh` without `--section` counts nothing, prints
  `tracker: <pattern>` alone and exits 6. With `--section {KEY}` it counts that ticket's plan
  file. For an invalid field it prints `tracker: invalid` alone and exits 6 on every run.
- `update` never asks the field and reports nothing about it. A project that ran `init` before
  the field existed keeps working.

## The comment-style rule: one dedicated file, three kinds of reader

`plugins/pdex/skills/review/references/comment-style.md` is the whole rule for comments
and documentation prose: future-facing, never narrating, very short, simple terms, never
redundant. It is its own file because it has readers in three positions, and each loads only it.

It holds two rules. The config's `comments.style` picks one: `## Comments` is the default, and
`## Agentic comments` allows a code comment in three one-line forms only. Documentation prose
keeps the default rule in both modes. A reader learns the mode from one line: a skill from the
lookup's `comments:` line, a reviewer from the `Comments:` line `review` appends, the reminder
hook from `comments.jq`. An `invalid` line or no line means `default`.

- **Writers.** Every writing skill names the section, with an explicit read-instruction, at the
  step that writes: a long run has diluted its `CLAUDE.md` by then. `lead` pastes the section
  into a subagent's brief, since the subagent runs no lookup. The suite asserts the citation for
  every shipped skill not in `comment_style_exempt`. Exempt: `commit` (its message is the home
  for narration), `init` and `update` (they render the template), `personal-setup` (its script
  copies bytes). `handoff` is not exempt. A word cap raised for the citation says so in its
  table comment.
- **Reviewers.** `review` Step 3 appends the whole file to every reviewer prompt, then
  `Comments: <mode>`, and in agentic mode `Public entries: <globs>` or `none`. The no-reviewer
  branch of Step 2.5 applies the same pass. `review` owns the file; writers cite across with
  `../review/references/comment-style.md`. `review` applies the rule itself to files no reviewer
  received: the files most likely to narrate are the ones no pack claims.
- **Projects.** A project's `CLAUDE.md` gets the section by pointer through
  `claude-md-sections.md`, sliced from its heading to the next `## `, never as a copy. A project
  with its own convention keeps it, and the stricter of the two wins at review time.

More rules:

- The exemption is a config lookup, whatever `docs.tasks` and `docs.debugLogs` point at, never a
  literal path list. `docs.knowledge` and `docs.decisions` stay in scope. Narration in a plan
  document is `finalize-plan`'s job, at its Step 10.
- Every comment-style finding is a must-fix Warning and forces `Request Changes`. The suite pins
  the wording in the rule and in the aggregation of `review` Step 4: a suggestion is triaged as
  a nit and dropped.
- Under `Comments: agentic` a reviewer reports every code comment that is none of the three
  forms. The Restating, Narrating and ledger-ID flags still hold for a `why:` reason and a doc
  comment. A doc comment is allowed only in a file a `Public entries:` glob matches.

### The agentic mode: three forms, one implementation

Under `"style": "agentic"` a comment block in code is one line in one of three forms:

1. A reason: the comment sign (`//`, `#`, or `/*` with its `*/` on the same line, a JSX
   `{/* … */}` included), at most one space, `why: ` and at least one more character. It is a
   whole line or the last thing on a code line.
2. A doc comment: one `/** … */` line, in the c family only, in a file a `comments.publicEntries`
   glob matches, with a line that starts with the word `export` directly under it.
3. A tool directive of the closed list, with a reason allowed after its own syntax. An
   `eslint-disable` form that names no rule fits no form.

- A directive line is a block of its own and ends the block before it.
- A block of two `why:` lines fits no form: a prefix per line would let a paragraph through.
- A carriage return at a line's end is white space. A line that starts with `#` and an
  exclamation mark is no comment. A separator line fits no form.

**One scan.** `plugins/pdex/hooks/scripts/comment-forms.awk` is the one implementation:
the comment family per file extension, the excluded folders (`node_modules`, `dist`), block
grouping, the trailing test, the default mode's noise test, the three forms and the doc-comment
check. Callers load it with `awk -f` and pick an entry point with `-v CF_MAIN`: `hook` or `list`.
Its directive expression is the only copy, and the default mode's noise test calls it too. A glob
is matched in awk against the whole path (`**` crosses `/`, `*` does not), never as a shell
pattern or an unescaped regular expression.

**The ESLint mirror.** `plugins/pdex/tools/eslint/agentic-comments.mjs` ports the awk's
tests line for line. `agentic-comments.md` beside it holds the installer's output, `--check` and
where the rule and the reminder hook read differently.

- A change to a form, the directive list, the glob or the block grouping changes both files in
  one change. `agentic-comments.test.mjs` beside the rule holds a parity test on ESLint 9 and 10
  and compares the two directive lists.
- The same file holds the known gaps as cases, each with what the awk and the rule say.
- The rule reads only `context.sourceCode`, `context.filename`, `context.cwd` and
  `context.options`, which both majors share, and never a syntax tree node. So a project's own
  parser changes nothing.
- `help` alone runs `install-rule.sh` to write; `update` runs only `--check`. The interview
  reference of `init` and the report of `comment-audit` point an `agentic` project with an
  `eslint.config.*` file to `/pdex:help`; `comment-audit` only when git tracks no
  `agentic-comments.mjs`.
- `help` adds the printed lines only to an ES-module config. For `none` or a CommonJS config it
  shows them. When the mode is not `agentic` it adds nothing and says the rule is for `agentic`.

**The reminder hook**

- In default mode it prints byte for byte what it prints with no `comments` field.
- In agentic mode a block that fits a form is silent. Every other block is quoted with its
  anchor, up to 20 (against 3 in default mode), then one line counts the rest. It still exits 0.
- A doc comment whose next line neither the file nor the payload shows is silent. A false fire
  is what makes an advisory hook ignored.
- An invalid `comments`, a failed `jq` or a missing filter means default mode. The hook never
  reports a config fault; the lookup's exit 4 does.
- Without `comment-forms.awk` the hook prints nothing and exits 0.
- Cost per edit: one `jq` and one `awk`; a file in a comment family adds one `sh` that runs the
  filter. Keep it there.

**Limits**

- There is no doc form outside the c family. `module.exports`, a decorator line or a blank line
  between a doc comment and its export fits no form.
- The `comments` validator does not know the forms. In both modes it judges each added comment
  for truth and value.
- A file path spelled through a symbolic link, under a root given without one, keeps its
  absolute path: `publicEntries` never matches it.

### `comment-audit`: where it stops, what it reports, who judges

- **A missing config stops it, and so does an invalid `comments`.** Its verdicts delete and
  rewrite comments across a project once applied, so the mode must be one the owner chose.
- **It writes no absent section.** The offer in `claude-md-sections.md` decides that, and
  `update` makes it. It replaces a section that is the other mode's text byte for byte, and asks
  before it overwrites an edited one.
- **It changes no comment.** Its writes are the comments section and the findings file. Every
  verdict reaches the code through a change the owner chooses. The closing question names no
  skill that applies the findings.
- **Only the judgment tier judges, and no agent edits.** Batches are cut by file. The brief
  carries the rule's section and the globs, because the agent runs no lookup.
- **Truth first, form second.**
  `plugins/pdex/skills/comment-audit/references/audit-brief.md` tests every claim
  against the code before any rule of the mode applies. A false comment rewritten into an allowed
  form passes every form test.
- **Every comment is judged**, in agentic mode too: Step 2 runs `list-comments.sh --all`.
- **A fact the code does not show is never marked for deletion**: a constraint, a unit, an order
  that must hold, the cause of a workaround. In agentic mode its verdict is a rewrite into a form.
- **A claim about an outside system** is kept, with the cause `unverified`, and listed for the
  owner.
- **The findings file** holds one verdict per listed comment (`delete`, `rewrite`, `keep`) with
  its cause, and a `rewrite` carries the exact new text. It is
  `COMMENT-AUDIT-<YYYY-MM-DD>.md` in the folder the owner names, else the project root. A run
  never overwrites one; a second run on one day adds `-2`. It has no `docs.<thing>File` field and
  no row in `scope-files.tsv`.
- **The counts are a script's.** `count-findings.sh` checks the file against the list. A row
  that is missing, doubled or names no listed comment is a fault the session fixes before it
  reports.
- **The audit runs no validator.** `review` Step 3.5 runs `comments` on the change that applies
  the findings.

## The finding format: one shape for the finder and the reporter

`plugins/pdex/skills/review/references/finding-format.md` is the shape every reviewer
returns and `review` Step 4 reports: a one-sentence headline, **What** (artifact, line, the wrong
thing), **Why** (the concrete consequence), **Fix**. `review` injects the file into every
reviewer prompt. No agent carries a copy; the suite greps the labels out of the agents folder.

- A finding whose Why cannot be written concretely is not a finding. That is the filter; no
  confirmed-or-plausible verification step is added.
- Zero findings is a complete review. The format never makes a clean reviewer produce a page: no
  checklist transcript, no positive notes. The agents' `- [ ]` checklists are procedure, never
  output. The report is closed to its sections.
- Suggestion is the nit bucket. A nit still needs a Why.
- The finder always supplies the exact fix. The reporter copies a fix of two lines or fewer, else
  one summarizing line. A fix that would decide something the user owns names the choice.
- Agents review the file list they are given. `git status` filtered by `## Scope` is the fallback
  only for an agent launched outside the skill (asserted).
- Each agent file carries exactly one pinned read-only sentence, and no second copy elsewhere.
- The banner asks the relaying agent for the report in full, with at most one line added.
  `review` runs as a fork, and the caller's harness tells it to summarize a subagent's report.
  The banner says who it is for and where the report starts, and a `=====` line splits it from
  the report. The suite pins that the ask is made; nothing can enforce the relay.
- The banner and the closing line of a `--report` summary also tell the caller not to act on the
  findings: a `file:line` with a prescribed fix reads as a work list.
- Layout is part of the contract (`## Layout`): `########### Category ###########` lines,
  `...........` between numbered findings, a blank line before each of the four parts, one
  optional five-line **Notes** section. Periods, not dashes: a `---` line under text makes a
  setext heading.

## `review`: fan-out, hand-back and the bundled skill

- **`review` launches its fan-out without asking.** The reviewer list and its reasons go in the
  **Reviewers run** line. Asks that gate correctness stay: a stack whose rule file is missing, a
  pack without its `## Reviewer` heading, an agent neither the plugin nor the project has. The
  suite pins the absence of the stop. If fan-out cost needs a brake, use a deterministic
  threshold, never a judgment.
- A skill that asks the owner mid-run never runs as `context: fork`: the fork ends at the
  question, and the answer lands in a session that lacks the skill's later steps. The suite pins
  that no forked skill asks. `debug` runs in the session for that reason.
- **`review` hands back once**, and waits on reports, not timers. Step 3 says how to wait (end
  the turn with one line; each report arrives as a message), forbids timers, and stops every task
  the fork started before it returns (asserted). A timer left running wakes the fork after
  hand-back, and it resends the full report. No eval case can show this: `claude -p` runs a
  fork's children in the foreground.
- `review` launches only the reviewers Step 2.5 kept: no helper reviewers, no `fork` agents, no
  re-review rounds, no judge agents for validator rows. A reviewer's file list is split only past
  40 files. The only exception is each subagent `agent-judge.md` starts for a handed-over check,
  the fresh one after failed answers included (asserted): a review without a classifier key would
  otherwise lose both machine checks.
- Each validator runs once, in the foreground, as one plain command with `--out`. A run that
  exits 0, 1 or 2 is final. A re-run is a second, different answer, and a redirect or a chained
  command is refused by permission checks.
- Over 20 `DECIDE` rows, `review` judges none. The count and the JSON path go in **Notes**.
- The `findings` validator marks a finding on a line the change did not add `outside the diff`.
  The lead decides from the Why whether it is `[pre-existing]`; when the Why cannot tell, it
  stays untagged and blocking. It is a tag, never a fourth severity. The cases are
  `evals/cases/review-preexisting` and `evals/cases/review-untouched-consumer`.
- `--range`, `--worktree` and `--report` are read from
  `plugins/pdex/skills/review/references/arguments.md` only when the arguments carry
  one. Free text that names a range or a worktree counts as the flag.
- `--worktree <dir>` reroots the whole review. Step 0 reads `arguments.md` before the lookup, so
  the lookup and each `--path rule` run take `--project-root <dir>`, and each `Rule file:` path is
  absolute (asserted). Reviewers need no extra diff line: the `--worktree` row's `git -C <dir>`
  rule reaches them, and `evals/cases/review-worktree` (a SessionStart hook builds the worktree,
  as no fixture can hold one) passes on both arms.
- `--report` is opt-in, and its folder is never inside the work tree. The summary carries each
  Critical whole and one line per Warning.
- `context: fork` does not inherit the caller's conversation. The Agent tool's
  `subagent_type: "fork"` is a different mechanism.
- `review` pins `model: opus`: a forked skill otherwise inherits the session's model, and Steps
  2, 2.5 and 4 are judgment. `review` is the only forked skill.
- The bundled `/code-review` and `/pdex:review` coexist. Nothing suppresses, shadows or
  wraps the bundled one. A plain review request in a plugin session reaches ours
  (`evals/cases/review-routing`). Revisit only on a run that shows the bundled skill taking one.
  Three alternatives stay out: a `skillOverrides` entry, a project skill named `code-review` that
  delegates, and calling the bundled skill as one more finder.

## The verification kit

A verification kit is one app's launch-and-drive recipe: a `SKILL.md` and one
`features/<feature>.md` per feature, in the folder `resolve-config.sh --path kit --name <app>`
prints. The contract is `plugins/pdex/skills/verify-kit/references/kit-contract.md`. The
gate that uses a kit is `plugins/pdex/skills/lead/references/runtime-evidence.md`.

- **The folder** is `.claude/skills/verifier-<app>/` in both scopes, from the `kit` row of
  `scope-files.tsv`. `verify-kit`'s body and its `kit-contract.md` and `refresh.md` take it from
  the lookup and name no such path (asserted).
- **Invariant 2 does not apply to that path.** `.claude/skills/` is Claude Code's project-skill
  directory, and `verifier-` is the prefix its bundled `verify` skill looks for. These are the
  host's conventions, so no config field carries them. They are undocumented internals: check
  them against the installed Claude Code before relying on them.
- **A kit is never named `verify`.** A project skill of that name shadows the bundled skill and
  runs before every commit.
- **Shape.** The frontmatter has `name: verifier-<app>`. The first body line is `Status: draft`
  or `Status: proven YYYY-MM-DD`.
- **Evidence** goes under `/tmp/pdex-evidence/<project key>/<app>/<run-id>/`. A kit and
  a debug log write the literal `<project key>`, and each drive works the key out: a resolved key
  holds the writer's home-folder path. The suite holds that no `SKILL.md` and no reference holds
  `/Users/` or `/tmp/pdex-evidence/-`.
- **A run finds a kit by Glob or `ls`, never Grep**, which skips gitignored files.
- **Writers.** `verify-kit` creates a kit (detect, confirm with the owner, write, prove once) and
  refreshes one. A task's drive may patch a mechanical failure inside the kit: files in the kit
  only, never a step, a check or an entry point removed, never app code. It asks first. With
  nobody present it reports the patch and does not write it.
- In a linked worktree on the main checkout's personal config, the drive patches the kit under
  the `main:` folder. A project-scope worktree patches its own tracked kit.
- A run finds kits at the root first. With none there and a `main:` line from the lookup, it
  globs under that folder: a personal kit is gitignored, so a linked worktree never checks it out.
  The glob supplies each `<app>`, and `resolve-config.sh --path kit --name <app>` the kit's path
  (asserted).
- `update` never reads or writes a kit. Its Step 10 offers `verify-kit` when none exists. Every
  skill that `init`'s close offers, `update` Step 10 offers too (asserted by name; a skill
  `update` must not offer gets a named exemption).
- **A refresh writes little.** The source check edits a feature file only for a renamed handle,
  route or label. It reports a missing entry point and never rewrites a Proof or Gotchas
  sentence: only a rename converges across runs. Status changes only after the live pass.
- **Open.** A refresh never re-syncs the sections a kit copies from the contract. Before a
  change to `kit-contract.md`, to `drive-profiles.md` or to what `verify-kit` writes ships, ask
  the maintainer how existing kits get it, and record the answer here.

| State | What happens | Owner |
| ----- | ------------ | ----- |
| absent | the task ticks with `Observed: SKIP — none — no kit`, and the run reports `No runtime evidence: no kit — run /pdex:verify-kit` once | the owner, by running `verify-kit` |
| present | the gate uses it, `draft` or `proven` | the gate |
| stale | a drive patches a mechanical failure; a refresh checks every feature file against the source and drives every feature | the drive; `verify-kit` Step 5 |
| hand-edited | the owner's edit stands | the owner |

## `lead` as modifier

`lead` runs beside another skill, so it states which rule wins. `lead` Step 1 keeps every rule of
a led skill, its reservations included. Two rules of `lead` apply inside every led skill:

1. **Implementation.** Step 4 tiers it.
2. **Gate runs.** Step 5 hands every run of `commands.check`, `commands.test` and a task's
   Verification commands to a command-runner, with the same commands and the same pass condition.
   Only the owner may change this rule. "Verification is mine" does not mean "I run the
   commands": the runner runs, the lead judges. `evals/cases/lead-ledger` scores it.

Nothing else moves: decisions, ADR capture, the verdict on every gate run, the commit rule and
the final report stay with the driver. A delegation rule a led skill has wins over Steps 4 and 5.
When a skill gains one, check it against them: two delegation rules with no stated winner make
the model pick one, invisibly.

- **Write each override as a named exception, never as a general test.** Step 1 restates `plan`'s
  own rule ("under `plan`, only read-only location work leaves you"). A general test such as "the
  narrower rule loses", or a gap-filler such as "Step 4 tiers work a led skill assigns to no
  one", hands `plan`'s reserved phases to a cheaper tier.
- The sentence "Delegate every mechanical or judgment item a led skill does not reserve" gives
  the tier rows a default direction. Its "does not reserve" clause must stay.
- **A runtime-evidence drive is a verifier agent's run.** Step 5 hands each drive to a
  judgment-tier verifier, briefed by the quoted block at the end of `runtime-evidence.md`, never
  to a command-runner and never to the lead session.
- **Step references.** `lead` declares its step-reference convention once, near the top; a new
  modifier skill copies that line. With a led skill, `lead`'s Steps 2 to 6 apply inside the led
  skill's steps, in its order; `lead` never restates a led skill's flow.
- **References.** Step 2 reads
  `plugins/pdex/skills/lead/references/ground-decide-verify.md` whole. The ledger rules
  live in `task-ledger.md`, which Step 1 reads only for a file under `docs.tasks`.
  `ground-decide-verify.md` carries no ledger mechanics (asserted).
- **Models.** The tier table names no model. Each tier's model comes from the `## Agents` section
  of the owner's personal `CLAUDE.md`. Never copy that section into the skill. The one model
  `lead` names is Step 0's fallback when the section is absent (invariant 9).
- The tier table's axis is the kind of thinking the work needs, not the work type. Every checker
  and reviewer takes the judgment tier, in a row above `Explore`'s.
- **Input.** Step 1 resolves its input through a table, first match wins. A path beside a led
  skill is that skill's argument. Only a root `HANDOFF-*.md` is a mission file. A mission in
  words is led through a skill only when exactly one skill's description claims the whole
  mission; else the lead asks. Routing goes through descriptions, not a roster.
- **Briefs.** The lead carries ground truth into each brief. An agent whose brief omits a needed
  convention invents one, and that is the lead's defect.
- **Why tiering waits for spec-freeze, and why inline needs a failed attempt.** Step 4 tiers an
  item when what it must do stops changing, and re-tiers it when that changes. Grounding an item
  inline never makes it an inline item. The tier table has no inline row: inline is reachable
  only after the lead tried to write the brief and could not state a falsifiable done-condition.
  Not a "the brief costs more than the work" test: the party that holds all the context makes
  that comparison, so it reads true exactly when it is false. The report's `inline: {why}` field
  enforces the rule, and the suite asserts the field.
- **Evidence.** A command-runner runs exactly the briefed commands and changes no file, so its
  verbatim output is evidence. A subagent's "tests pass" about its own work is a claim: the lead
  reads any test or fixture that subagent changed and probes one claim with an input it did not
  choose.
- In `lead`, "gate" means the verification gate only. The plan-document stamp is a
  "finalize-stamp check" and the `ownership` run a "validator run". One gate run that starts
  after several items landed covers all of them.
- **Step 5 never asks the command-runner for an exit status.** The Bash tool shows an exit code
  only on failure, so the runner can only infer it, and a lead that reads "inferred" re-runs the
  gate itself. For the same reason Step 3's assumption gate exempts a command-runner. The judge
  table: a briefed command that ran with no error passes, with or without
  output; a hook's error beside the command's result is not that result; every other report
  fails. `evals/cases/lead-command-runner` measures the wording.
- **`lead` never forks.** The Agent tool ignores a model override on a fork.
- Step 3 starts every independent item before it asks an escalation: a question blocks the lead
  while subagents run. A question that cannot be asked (headless) parks. A granted permission is
  not a decision and is never filed.
- Step 6 appends the tier to the led skill's own per-item line; it adds no second line.
- Step 6's `Rounds:` line is the run's own count: a skill has no path to its session's log.
  `plugins/pdex/skills/lead/scripts/agent-time.sh` measures a session's logs by a path a
  person gives it. No skill names it. "Round" has three definitions that give different numbers:
  the `Rounds:` line's, `agent-time.sh`'s (its `--help`) and the `lead-rounds` oracle's (its top
  comment).
- An open question about how `lead` behaves is a case for `evals/run.sh` before it is a reason
  for more prose.

## `plan` and `finalize-plan`: one document, two passes

`plan` runs the planning conversation. `finalize-plan` is a separate, mechanical pass over the
document it leaves. It stays re-runnable: after any round that changes the document materially,
and on a document the session never wrote. It is not a seventh `plan` phase: it would be paid on
every small change and be unreachable from a cold context.

### Stories-first specification, and where its record lives

A change to what a person does or sees is specified from the owner's own stories, one at a time,
each statement acknowledged. The procedure is
`plugins/pdex/skills/plan/references/story-interview.md`, read at `plan` Phase 0 on that
branch only.

- For such a feature the Interview record, Decision log and Gap candidates go in the stories
  document under `docs.features`: a task document is deleted when its section ships.
  `provenance`, `conflicts` and `gaps` run over the stories document; the finalize stamp and
  `material` over the task document.
- `docs.features` and `docs.featuresIndexFile` follow invariant 2. The names `F-XXX_<slug>.md`,
  `F-XXX_<slug>_user-stories.md` and `F-XXX_<slug>_mocks/` are a convention of the reference, not
  config.
- The reference states the two placements a planner cannot infer: `## Drivers` goes in the
  stories document beside Goal and Non-goals, and the spec and the index row are written at
  Output.
- With the owner absent, the agent stops at the `plan` Phase 2.5 gate; it neither cuts nor
  invents. The re-run condition holds Phase 3 on a `FIX` row only.
- The spec's status is one value in three places: the index, the stories document and the spec.
  All three move together.
- The interview includes implementer-side gap candidates (step 5 of the reference). Tasks are not
  traced again at `plan` Phase 4.

### Sources of truth: why `finalize-plan` and `lead` read the stories and mocks

A finalized plan leaves its executor no product questions. A question the stories, a confirmed
mock or an engineer's call settles is not asked again. The rule is
`plugins/pdex/skills/finalize-plan/references/sources-of-truth.md`, read by
`finalize-plan` Step 2.5 and by `ground-decide-verify.md` § Decision points.

- Every piece of that reference must change the outcome of a cold run.
- "When two disagree" settles source-against-task and story-against-ADR conflicts without the
  owner.
- The question order stays: whose call, then already answered, then ask.
- "Where an answer goes" puts an owner's answer into the stories document as an `An`/`Dn` and
  amends the story sentence. § Decision points takes only the question order from the reference:
  its ADR capture already records each interviewed decision.
- No validator judges "do the sources answer this question": no floor separates the cases.
- `finalize-plan` Step 7 leads with the harness task: a criterion with no harness gets a task
  that builds the harness.

### The stamp gate fails closed

A row of the owner-questions table stamps only when its Status cell, found by its column header,
stripped of emphasis and case-folded, reads `settled`, `engineer` or `answered`. A table with no
Status column refuses whole. A gate that looks for `open` misses every unusual spelling of it.

### One field block for the task specs

`plan` and `finalize-plan` both read the one field block in
`plugins/pdex/skills/plan/references/task-spec-fields.md` (`plan` Phase 4,
`finalize-plan` Step 7). No skill carries a second field vocabulary or a near-synonym field name.

### Counts, and the reuse-inventory slot

- `finalize-plan` Steps 2, 4 and 6 each report a count or a named artifact, and the suite asserts
  those fields. The count is the only evidence that separates the real pass from a cheap one.
- The project's must-reuse list is a slot. Its rows are merged into what the discovery sweep
  finds, never used in its place, and each pinned `file:line` is verified like any citation.

## Reviewing this repo: what counts as a finding

`/workspace-review` runs this section. It is the review tool for a change to skills, packs and
hooks; `/pdex:review` is for application code. It lives in `.claude/skills/`, so it
travels with a clone and never ships. It reads this section and carries no copy of it. The suite
caps its prose. Its procedure: run the suite first, so covered classes stay out of scope; review
the contract pair; give every observation a disposal; one round per change.

**Admissibility.** A finding against a skill counts only if it names all three:

1. an artifact: a config field, a rule file, a `CLAUDE.md` section, a `settings.json` key;
2. a project state the artifact can be found in: a column of the state grid;
3. the wrong thing the skill does in that state.

Admissible: "a declined field is re-asked on every run, forever". Not admissible: "these lines
exceed 100 columns". Prose reviewed as prose never converges, and a wording finding changes
nothing a project would notice. An observation that cannot fill all three goes where the table
says, never into the runtime file: a review that may only edit the runtime file grows the prompt
on every round.

| Observation | Goes to |
| ----------- | ------- |
| Mechanically decidable (a missing heading, two lists that disagree, a citation that does not resolve) | an assertion in `skills-invariants.test.sh`, mutation-tested |
| A behaviour in a state the grid does not cover | a new grid cell and the skill change it implies |
| Two files that state one rule and agree, where the paraphrase is already in the tree | a note in this guide; it is a maintenance risk, not a defect |
| Two files that state one rule, where the change under review adds the paraphrase | admissible: it breaks the anti-drift rule, and is cheapest to collapse now |
| Wording, emphasis, redundancy, line length | nothing; drop it |

The age of the prose decides between the two paraphrase rows: a paraphrase is admissible while it
is new text in an unshipped change, and not once both paragraphs have agreed in the tree for a
release.

**The unit of prose review is the section, not the hunk.** Re-read each edited paragraph inside
its whole section and ask whether the section still says one true thing. A sentence that is right
in the diff can be wrong in place. The instruction lives in `/workspace-review` Step 3 and in the
comment-style rule; the suite pins one phrase in both.

**The cold run.** `/workspace-review` Step 3.5 runs the changed step with a cold agent: reading
cannot show what a skill does.

- Cold means a fresh subagent, never a fork. A fork knows what the skill means.
- The agent is told nothing of what changed or what answer is wanted, and is asked to name
  ambiguities, not to resolve them.
- The run uses a throwaway project. When the change edits a template, it also uses a control
  fixture.
- The brief sets `CLAUDE_PLUGIN_ROOT` (asserted): every script path resolves through it.
- The transcript is the evidence. The agent's report is a claim.

## Run it before you believe it — `evals/`

A claim about what a skill does is a hypothesis until a run shows it. A rule added to close a gap
that does not exist costs words against a cap for good and changes nothing. Two questions, two
tools:

- "Does the changed step execute, and where does it stop or work around?": one cold run
  (`/workspace-review` Step 3.5), judged by its transcript.
- "Does the skill do X in state Y, how often, and does a change move it?":
  `evals/run.sh <case>`, n runs per arm, an oracle scores each.

Run a case before you do any of these:

- add an instruction because a model does not do X unprompted;
- report a wrong behaviour you read and did not see, when a fixture can show it;
- raise a word cap because of how the skill behaves;
- delete a rule because a current model does it anyway.

### The eval record a skill change carries

- **A change to a skill's runtime prose lands with a run of that skill's case.** A cut that
  leaves the `work` arm green removed dead weight; a cut that turns it red removed a needed
  instruction.
- Every skill has at least one case that names it. A skill without one gets its case before
  its next prose change, with the `head` arm as the baseline. A commit that touches a skill
  carries the result record of the run, or a message line `eval: not run <reason>`.
- A case runs once per change, on the final tree, after the review and its fixes. A run made
  before a later edit measures a text that does not ship.
- A paid run needs a token and money. A contributor without them writes `eval: not run <reason>`
  and says so in the pull request; the maintainer decides whether to run the case before merging.
- `.claude/hooks/check-eval-record.sh` (dev-only) fails when a file under a skill's folder
  changed and the same change adds or modifies no `evals/results/*.md` whose first line,
  `# <case> — <date>`, names a case of that skill. `.githooks/commit-msg` runs it on the index
  and blocks. `.githooks/pre-commit` runs it with `--notice` and only announces. `run-all.sh`
  runs it on the working tree, where a non-empty `EVAL_NOT_RUN` stands in for the message line.
  It compares the index with `HEAD`, so an amend or a merge is judged by what it adds.
- A `configVersion`-only edit of `config-schema.md` needs no record. A file under the commands
  folder needs no case.
- `evals.test.sh` fails on a case with no valid `skill` field (a skill folder's name, or
  `hooks`), and on a skill no case names unless `UNCOVERED_ALLOWED` lists it. A listed name that
  a case names fails too, so the list only shrinks. The suite runs the oracles' selftests and no
  paid run.

### What a case holds

A case is `evals/cases/<name>/`:

| Part | Holds |
| ---- | ----- |
| `case.json` | skill, prompt, model, arms, allowed tools, **hypothesis**, **decision** |
| `base/` | the project, committed in each run's fresh git repository |
| `change/` (optional) | laid on top uncommitted; new files stay untracked |
| `hidden/` (optional) | for the oracle only |
| `oracle.sh` | exit 0 pass, 1 fail, anything else broken |
| `selftest/pass/`, `selftest/fail/` | samples the oracle must tell apart |

- `evals/run.sh --help` owns the flags. `--max-usd` (default 10) stops new runs once the spend
  is reached.
- The oracle gets four arguments: the run's directory, its final reply, the stream transcript,
  and a copy of the session log (subagent files included). Its environment holds `RUN_DIR`,
  `CASE_DIR`, `EVAL_PROFILE` and `EVAL_MODEL` (the `--model` value, else the case's `model`, else
  `sonnet`). An oracle that judges the model reads `EVAL_MODEL`.
- A question a hook can answer is judged from the session log, never from the stream's silence:
  the stream omits what a `PostToolUse` hook told the agent.
- Fixtures store `.claude/` as `_dot_claude/`, and `CLAUDE.md` and the personal-scope text file
  with a leading `_`. The runner renames them. Under their real names they would load into every
  session in this repository (asserted).
- A headless session refuses writes under the project's `.claude/`. A case whose skill writes
  there sets `approveProjectClaudeDir`.

### The rules of a run

- **Fix the bar before the runs.** Write `hypothesis` and `decision` first. The runner refuses a
  case with uncommitted changes. `--draft` runs it anyway and writes nothing under
  `evals/results/`.
- **An oracle proves it can fail before money is spent.** It passes `selftest/pass` and fails
  `selftest/fail`; the runner checks before the first run, and `evals.test.sh` checks every case.
  A sample folder's `model` file sets the `EVAL_MODEL` its oracle gets.
- **Where the product is code, score what the code does**: a hidden test, or a test the agent
  wrote, run against its change and against the code before it. Grep the reply only where the
  reply is the product.
- **A run counts only if the plugin under test loaded.** The runner reads the loaded plugin's
  path from the session's init line and marks a mismatch `invalid`.
- **Each run is isolated from the machine.**
  - It gets a throwaway `HOME` and a `CLAUDE_CONFIG_DIR` inside it, so no user-scope plugin, hook
    or setting loads. Auto memory is off. It gets a fresh fixture copy with no history.
  - The home's `CLAUDE.md` is what the arm's own
    `plugins/pdex/skills/personal-setup/scripts/imprint.sh` writes. Arm `none` gets
    none. `--profile <dir>` puts a copy of the folder in its place.
  - The session gets none of the caller's `CLAUDE_*` or `CLAUDECODE*` variables but the three the
    runner sets, and none of `GIT_AUTHOR_*`, `GIT_COMMITTER_*`, `GIT_CONFIG_GLOBAL`, `ZDOTDIR`.
  - A throwaway home has no login. Every run needs a `claude setup-token` token, in
    `CLAUDE_CODE_OAUTH_TOKEN` or in the file `EVALS_OAUTH_TOKEN_FILE` names (default
    `~/.claude/evals-oauth-token`), which must grant group and others nothing. The runner hands
    the token only to the command that starts `claude`, and never writes, prints or records it.
  - The project's own `CLAUDE.md` and `.claude/` still load, as for a consumer.
- **Two arms measure what differs between them.** `head` (the plugin as committed) against
  `work` (the working tree) measures your change. `none` has no plugin and no personal file. A
  case that measures the personal section itself runs with `--profile`. Arms interleave run by
  run, so drift hits each the same. When `--arms` differs from the case's `arms`, the record says
  so.
- **n is small, so only a large difference is a result** (5/5 against 1/5). One arm alone at 3/3
  is not "always". "A model does this unprompted" needs 8 of 8 before an instruction is cut or
  withheld. A result short of the case's bar is unclear and runs more. No percentages.
- **Keep every result, a null result too**, in `evals/results/<date>-<case>.md`: the rule it was
  judged by, the per-run table, the cost, and its `Verdict:` line, filled in the same commit. A
  record's `seconds` are wall time.
- **What a model does unprompted keeps only its report line.** The runtime-evidence gate and
  `debug`'s repro step carry their report lines and no drive rules, as their cases prescribe for
  a head arm at the bar.
- A behaviour a case keeps confirming, and that is mechanically decidable, becomes an assertion.

## Publishing a change

A contributor never changes the version. A change under `plugins/pdex/` adds its lines,
written for a consumer, under the `## Unreleased` heading at the top of `CHANGELOG.md`. A change to
the dev docs, the dev tools at the repository root or a `tests` folder needs none.

- On `dev` the first heading of `CHANGELOG.md` is `## Unreleased`, empty or not; in a release
  commit it is the `plugin.json` version (asserted), and only until the tag `v<version>` exists
  (asserted; the suite workflow fetches the tags).
- The version lives in `"version"` of `plugins/pdex/.claude-plugin/plugin.json`. The
  marketplace entry holds no `version` key (asserted). `configVersion` in the config example of
  `config-schema.md`, the stamp `init` writes into a project, equals it (asserted).
- The ESLint rule's `VERSION` stamp moves only when the rule's installed copy changes. On `dev` a
  changed copy carries the last release's version; the release sets the new one (asserted).

The maintainer releases from an up-to-date `dev`:

1. `tools/release/next-version.sh` prints the next version, its reason ("Which digit") and the
   next commands, the release commit's message lines included.
   - `--minor` forces at least a minor, for a change the digit rule cannot see.
   - `--version <x.y.z>` sets the version, such as 1.0.0; it must be greater than the current one.
2. `tools/release/next-version.sh --write`, with the same options, writes the version into the
   files its `--help` lists and renames `## Unreleased` to `## <version>`. It refuses a missing
   or empty `## Unreleased`.
3. Commit that on a branch with the printed message, merge its pull request into `dev`, tag the
   merge commit `v<version>` and push the tag. "Building `main`" takes it from there.
4. Open a pull request to `dev` that adds an empty `## Unreleased` above `## <version>`. Once the
   tag exists, the suite refuses a `CHANGELOG.md` whose first heading is a tagged version, so no
   later change lands its lines under a released heading.

### Which digit

The digit tells a human whether a project must run `/pdex:update`. Nothing in the plugin
branches on it: `update` decides staleness by drift, never by comparing versions. A project whose
`configVersion` only lags takes `update`'s restamp-only path.

| Digit | When | Consumer does |
| ----- | ---- | ------------- |
| **patch** | only files a project gets from the cache changed: skills, agents, references, hook scripts, slot templates, the mods folder. A behaviour change inside a skill, however large, is a patch | update the plugin (`/plugin`'s Installed tab) and run `/reload-plugins` |
| **minor** | something `init` writes into a project changed: a stack pack, a `config-schema.md` field or default, `claude-md-sections.md`, `workflow-block.md`, `hooks.json` (its `modules` list included) or the settings wiring, `imprint.md`, a new command, a new skill folder | run `/pdex:update`; for a changed imprint, `/pdex:personal-setup` |
| **major** | `update` cannot migrate it unattended: a removed or renamed skill, config field or slot; a slot `formatVersion` | read the notes and act by hand before `update` |

- A change that touches two rows takes the higher digit.
- A shipped version's digit is never reclassified: projects are stamped with it.
- `next-version.sh` decides the digit from the committed changes since the latest `v*` tag
  reachable from `HEAD` (`--since <ref>` picks another start; with no tag, the whole history).
  Minor when a file in its `rendered=` list changed, else patch. The list holds seven paths: the
  stacks folder, `config-schema.md`, `claude-md-sections.md`, `workflow-block.md`, `hooks.json`,
  the slots folder and `imprint.md`.
- Its exemptions: a `configVersion`-only edit of the schema, and slot-template wording (only a
  `formatVersion` line counts). Any other edit of `config-schema.md` counts, wording included.
- It cannot see the settings wiring, which lives in skill prose, a new command or a new skill
  folder: for a release that holds such a change, the maintainer passes `--minor`.
- Before 1.0.0 nothing is major: a major row ships as a minor. From 1.0.0 the maintainer passes
  `--major`.

### Building `main`

`main` is built from `dev` by the release workflow on a version tag. Between releases, only its
issue forms follow `dev`. It takes no pull requests.

- `.github/workflows/release.yml` runs `dev`'s copy of `tools/release/` on a `v*` tag, never the
  tag's, with a read-only token. `publish-main.sh` refuses a tag not on `dev`, unequal to
  `plugin.json`'s version, or not greater than `main`'s version by numeric `X.Y.Z` order; a
  version not in `X.Y.Z` form is refused. It builds the tag with the `build-main.sh` beside
  itself and pushes the build as one `main` commit.
  It pushes over the deploy key in the `release` environment's secret `RELEASE_DEPLOY_KEY`:
  `main`'s ruleset lets only deploy keys write it, and `dev`'s lets none. The environment admits
  `v*` tags and, for `forms.yml`, the `dev` branch. It waits for the owner's approval of each run, and the `release tags` ruleset
  lets only repository admins create, move or delete a `v*` tag.
- `.github/workflows/forms.yml` runs `dev`'s copy of `tools/release/publish-forms.sh` when a push
  to `dev` changes `.github/ISSUE_TEMPLATE/`, the workflow or the script. GitHub reads the forms from `main` only, and a forms
  change needs no version. The script commits `dev`'s forms on top of `main` and changes no other
  path. It uses the `release` environment but its own concurrency group, since GitHub cancels a
  pending run when another joins the group. `release.yml` runs the same script after each release.
- `.github/workflows/suite.yml` runs `tools/ci/run-suite.sh`, which reruns each failed file alone.
- `tools/release/build-main.sh` builds the tree. It copies only files git tracks, from the
  working tree, with their modes: the marketplace file, `plugins/` without any folder named
  `tests` or any file named `*.test.*`, `.github/ISSUE_TEMPLATE/`, `README.md`, `LICENSE`, `CHANGELOG.md`,
  `RUNTIME-PROSE.md`, and `tools/release/CONTRIBUTING-main.md` as `CONTRIBUTING.md`. GitHub reads
  the issue forms from the default branch only, so they ship on `main`.
- An untracked or ignored file never reaches the output. The script refuses an output folder
  that is not empty and a source below the top of its work tree.
- `release-build.test.sh` holds the top-level list, the absence of `tests` folders and
  `*.test.*` files, and the byte-identity of every other tracked plugin file. A new file that must reach `main` changes the
  script and that test together.

## What CONSUMERS need to do

What a session reads depends on the marketplace's source type in
`~/.claude/plugins/known_marketplaces.json`.

- A `directory` source is served from that folder's working tree. An edit needs no refresh, and a
  version bump changes nothing a session reads.
- A `git` or `github` source is copied into `~/.claude/plugins/cache` at install time. A
  published change reaches such a project only when the installed plugin is updated: `/plugin`,
  the Installed tab's "Update now", or `claude plugin update pdex@pdex` from a shell. The new
  version loads in the next session or after `/reload-plugins`. `claude plugin marketplace update`
  from a shell refreshes the listing only. Auto-update is off by default for a third-party
  marketplace; `/plugin`'s Marketplaces tab switches it on. If an update does not pick the version
  up, reinstall: `/plugin uninstall pdex@pdex`, then `/plugin install pdex@pdex --scope user`.
- An update changes a stack pack's template only. A project's rendered rule file changes when
  `/pdex:update` runs there: it renders each pack from the template with the recorded
  `stackConfig` answers, diffs, asks per file, and picks up new config fields.
  `/pdex:init` re-asks the whole interview.
- No documented command shows which version a session has cached. Look in
  `~/.claude/plugins/cache/pdex/pdex/`.

## Checklist before calling a change done

1. Run the suite. A green suite covers every mechanically checkable invariant.

   ```
   sh plugins/pdex/hooks/scripts/tests/run-all.sh
   ```

2. Validate every JSON file you touched:

   ```
   jq empty .claude-plugin/marketplace.json
   jq empty plugins/pdex/.claude-plugin/plugin.json
   jq empty plugins/pdex/hooks/hooks.json
   ```

3. Walk the state grid by hand if the change touches what `init` or `update` writes ("Keeping
   `init` and `update` in agreement"). The suite does not cover it.
4. Add the changelog lines under `## Unreleased` ("Publishing a change"). Never change the
   version.
5. If the change adds or grows a skill, do the placement pass ("The size ceiling, and where a
   skill's prose goes"). The suite checks the numbers; placement is yours.
6. If the change adds or moves a bundled script, do the script pass ("Bundled scripts: invoked
   as a black box"): `--help` is the interface, the owning skill names the script and has no
   by-hand fallback, the script has its test file, and data it needs from prose is read from that
   prose.
7. If a review reports something mechanically decidable, add the assertion, not only the fix, and
   mutation-test it. Otherwise the next review finds the same class again. A finding that is not
   mechanically decidable becomes a grid cell.
8. If the change adds an instruction because of how a model behaves, or removes one because a
   model does it anyway, run the case first ("Run it before you believe it"): commit the case,
   run it, commit the result with its `Verdict:`.
9. If a skill file changed (any file under `plugins/pdex/skills/`, stack packs and
   references included), run `/workspace-review` on the finished change, or write the
   `review: not run <reason>` line. Commit the eval record of a case that names the file's skill
   (`init` for a stack pack), or write the `eval: not run <reason>` line. Step 6 of "How a change
   lands" says which paths each check takes. Before you report anything about a skill, apply
   "Reviewing this repo: what counts as a finding".
10. Commit on your branch and open a pull request against `dev`.
