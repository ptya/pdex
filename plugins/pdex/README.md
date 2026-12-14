# pdex

Plan/review/debug/commit workflow, plus stack-specific rule packs (Zero,
Svelte 5, React, Django, a SvelteKit-style API layer, Drizzle, CSS design tokens, Paraglide, auth,
e2e tests),
installed per project via `/pdex:init`.

## Requirements

- Claude Code with plugin support.
- `jq`. Without it no hook acts.
- `node` 24 or later. The validators run on it, and so do `turn-cap`, `screenshot-cap`,
  `no-workflow-messages`, `lead-gate` and `verify-summarize-gate`, which do nothing without it.
- Optional: `PERPLEXITY_API_KEY` in the environment, for the validators' default classifier,
  Perplexity's Decider; or `TYPESAFE_API_KEY`, for TypeSafe's Jev with `classifier` set to
  `typesafe` in the config. Without the classifier's key, or with `classifier` set to `none`, a
  validator hands its questions to a judgment-tier subagent of your own session, which answers them
  (see [Validators](#validators)).

## Quick start

```
/plugin marketplace add ptya/pdex
/plugin install pdex@pdex --scope user
```

The marketplace tracks the repository's default branch, `main`, built from `dev` at each release.

Then, in any project:

```
/pdex:init
```

`init` asks the scope first, and has no default. Project scope is for the team: the config, the
rule files and the `CLAUDE.md` sections are tracked, and `.claude/settings.json` gains the
`enabledPlugins` entry and, for a marketplace on GitHub or another git address, the reference a
teammate's Claude Code downloads the plugin from. Personal scope is for you alone: the same files
carry `.local` in their names and are gitignored, `.claude/settings.json` is not touched, and
`.gitignore`, the one tracked file that changes, gains the lines that ignore them. Commit
`.gitignore`: until it is committed, a new worktree does not ignore the personal files.

`/pdex:update` works in either scope: it finds the config the way every skill does and
writes only what that scope allows. In personal scope it repairs a partial or missing ignore block
and reminds you to commit `.gitignore`; in project scope it adds the download reference when it is
missing. In a linked worktree whose config is the main checkout's, it says so and asks you to run it
there.

The `## Workflow` section of the text file (`CLAUDE.md` in project scope, `CLAUDE.local.md` in
personal scope) is a managed block between two marker lines:
`init` and `update` write it whole, from the template, every time. Put a workflow note of your own
below the end marker; text between the markers is overwritten.

`init` asks where tasks live: in local files under `docs.tasks`, in an outside tracker, or nowhere.
For a tracker, the config's `docs.tracker` holds how a ticket key looks and, in words, how a ticket
is read and how one is created; the plugin calls no tracker itself. A ticket key is then the task:
the planning skills and the rules for working a plan's tasks read the ticket as the config says and
keep one local plan file per ticket when `docs.tasks` is set. The ticket stays the only status, and
no skill writes to the tracker unless you ask. The `## Workflow` block then holds a tracker part in
place of the next-task part, with the task rules after it only when `docs.tasks` is set. `update`
never asks about a tracker and reports nothing about the field; a broken one shows when the config
lookup prints `tracker: invalid` and exits 4.

`init` also asks how comments in code are written, and records the answer as `comments`: `style`
`default` holds them to the `## Comments` section of `skills/review/references/comment-style.md`;
`agentic` to its `## Agentic comments` section, where each comment in code is one line: a reason
starting `why: `, a `/** … */` doc comment over an export in a public entry file, or a tool
directive. `publicEntries` lists the public entry files as globs relative to the project root (`**`
crosses folders, also none as `/**/` or leading `**/`; `*` stays in one). An absent field means
`default`. `update` never asks about it; a broken one shows when the config lookup prints
`comments: invalid` and exits 4.

Without `init`, a user-scope install still runs `commit`, `handoff`, `plan`, `finalize-plan`, `review`,
`lead`, `help` and `personal-setup` in any project, and the repo carries no trace of the plugin: `plan` answers in the chat, `review` infers
the stacks from the project's dependencies, `lead` asks for its check/test commands, and `personal-setup`
reads no project config at all. No hook acts in a repository without a config in either scope.

`skills/init/references/config-schema.md` documents every config field. How to add a new stack
pack is in the repository's
[`CONTRIBUTING.md`](https://github.com/ptya/pdex/blob/dev/CONTRIBUTING.md#adding-a-new-stack-pack)
on the `dev` branch.

## Skills

| Skill    | Purpose                                                              |
| -------- | --------------------------------------------------------------------- |
| `init`   | Ask the scope (project or personal), interview a project, and write the config + rules |
| `update` | Migrate an initialized project onto the installed plugin version      |
| `plan`   | Scope a new feature: interview → ground → compartmentalize → sequence; a user-facing feature is specified stories-first, one story at a time, into the permanent spec under `docs.features` |
| `finalize-plan` | Harden a written plan into a spec a zero-context agent can execute |
| `review` | Fan out to reviewer sub-agents for the current diff, a commit range (`--range`) or another worktree (`--worktree`); `--report` writes the report to files and returns a short summary |
| `comment-audit` | Judge every comment in the project's tracked source files against the config's comment mode and bring the comments section of the text file to the mode; judgment-tier agents judge the comments in batches cut by file, the verdicts go to a findings file `COMMENT-AUDIT-<date>.md`, and no comment changes |
| `debug`  | Triage + fix a bug, optionally write a debug log; with a verification kit, observes the failure in the running app before the fix and the fix after it |
| `verify-kit` | Create or refresh a project's verification kit: the per-app launch-and-drive recipe under `.claude/skills/verifier-<app>/`; create proves it once, refresh checks every feature file against source and drives every feature live |
| `commit` | Draft and make a commit                                               |
| `handoff` | Package this session's open findings into a self-destructing brief for a later cold-context session |
| `help` | Answer how the plugin works and which skill takes a request, from the plugin's own files; write a slot extension and its config entry on request |
| `lead` | Modifier: run another skill (or a supplied brief) as the responsible lead — tiered delegation, assumption gates, escalation; with a verification kit, a verifier agent drives the app before each tick |
| `personal-setup` | Write the agent rules into the personal `CLAUDE.md` between two markers, and report user-scope enablement |

Project-state writes don't overlap: `init` creates from an interview, `update` migrates what exists
(new config fields, re-rendered packs, hook wiring) without re-asking recorded answers; the owner, or `help` on the owner's request, writes
the config's `extensions` key and the files it points at. Everything else only reads the config.
`update`'s one exception to "never re-ask": a recorded value the plugin later made a rule about, which
was therefore never held to it — today a `commands.check` that mutates the working tree, and a
`stackConfig` value whose rendered `paths:` glob matches no file. It also keeps a run repeatable:
a declined field is recorded as `null` (an answer, not a gap), a declined pack hunk is recorded in
`packDeclines`, and an uninstalled stack pack is *reported*, never offered — so an up-to-date project
finishes with no questions rather than answering the same ones every time.
A config's `configVersion` records the plugin version that last wrote it; absent means pre-0.6. It's a
report line, not a gate — `update` keys every check off what's actually on disk, so a hand-edited rule
file or a stale install is caught whatever the stamp says.

## Commands

A command is a prompt shorthand: a prompt saved word for word so it need not be typed by hand —
no steps, no config. Invoke it as `/pdex:<name>`.

| Command | Prompt |
| ------- | ------ |
| `fix-comments` | Fix the comments in question; re-read each with its code and rewrite until every claim is true |

## Slots

Skills can be extended per project through typed, **additive-only** slots: the content lives in
the consuming project (a file registered under `extensions.skills.<skill>.<slotId>` in the
config), while its format lives here, one slot definition per file in `skills/init/references/slots/`.
To extend a skill, ask `/pdex:help`, or write the extension file by hand in the form the extensions section of
`skills/init/references/config-schema.md` gives, with a worked example. Shipped slots:

| Slot                        | Consuming skill | What it adds                                              |
| --------------------------- | --------------- | ---------------------------------------------------------- |
| `review.additionalCriteria` | `review`        | Extra project criteria appended to every reviewer prompt   |
| `debug.extraDomainHints`    | `debug`         | Extra routing hints for a bug's root-cause domain          |
| `commit.messageConvention`  | `commit`        | Project commit-message convention applied when drafting it |
| `finalize-plan.reuseInventory` | `finalize-plan` | Project-pinned reusables added to a finalized plan's Working Rules |

A slot may only add criteria, hints, or checks — it can never relax, skip, or override a skill's
built-in steps, gates, or verdicts; content that tries is ignored and noted in the skill's output.
With no `extensions` block in a project's config, every skill behaves exactly as before.

## Agents

`reviewer-auth`, `reviewer-api`, `reviewer-database`, `reviewer-design`, `reviewer-django`,
`reviewer-e2e`, `reviewer-react`, `reviewer-svelte`, `reviewer-zero` — all read-only (`Read, Grep, Glob, Bash`), all `model: sonnet`. Each reads its
stack's rule file in the consuming project (if present) for that project's real directory names
before reviewing. `review` looks each stack's rule file up with `resolve-config.sh --path rule` and
names it on a `Rule file:` line of the reviewer's brief; with none named, a reviewer lists
`.claude/rules/` with Glob or `ls` and reads each file whose name begins with a stack name the agent gives, then a
dot. No reviewer names the file or finds it with Grep: a personal-scope rule file is gitignored and
carries `.local` in its name, and Grep does not list a gitignored file.

The `review` skill that launches them is itself pinned `model: opus`: a `context: fork` skill runs on
`general-purpose` unless it names an `agent:`, and that inherits the calling session's model, so an
unpinned orchestrator would route files, propose the fan-out and aggregate verdicts on whatever the
user happened to be running.

When an allowlist of models blocks an agent's pinned model, Claude Code runs the agent on the
inherited model and shows a warning.

Every reviewer's prompt also carries `skills/review/references/comment-style.md` — the comment-style
rule (future-facing, short, plain, never redundant, never narrating) plus how to review against it,
injected by `review` Step 3 so one file binds every agent, with its ledger exemptions read from
`docs.tasks`/`docs.debugLogs`, and with a `Comments:` line that names the project's comment mode.
The section of the same file that the config lookup's `comments:` line names (`## Comments` by
default, `## Agentic comments` for `agentic`) is what every writing skill reads before it writes,
and what `init` offers to append to the text file of the scope (the project's `CLAUDE.md` in
project scope) when the project has no comments convention of its own. Changed files no reviewer covered get that pass from `review` itself.

Those are the filenames, and the bare names the stack packs' `## Reviewer` sections route to. Shipping
inside this plugin, they *register* namespaced — `pdex:reviewer-svelte` — which is the form
`review` Step 3 launches them under.

A project may name its own reviewer agent beside these in a rule file's `## Reviewer` paragraph:
`review` launches it, by its bare name, when its file is `.claude/agents/<name>.md` in the project.

## Validators

`plan`, `finalize-plan`, `review` and `update` run checks from `tools/validate/` at named steps,
backed by a classifier, Perplexity's Decider by default or [TypeSafe's Jev](https://docs.typesafe.ai):
citations against the source they point at (`citations`), task specs against machine-checkable acceptance (`specs`), review findings against the
code they accuse (`findings`), added comments against the code they sit above (`comments`), a
template's text against a project's rule file that may already restate it (`restatement`), and a
plan's decision log three ways — each decision
against the owner's verbatim answers it cites (`provenance`), every pair of decisions against each
other (`conflicts`), and each question the planner suspects was never asked against the goal and
the decisions (`gaps`). `lead` puts every choice an agent would otherwise settle
alone through `ownership` — the owner's call becomes a question, an engineer's proceeds. Two more
run only in this repo's own [review skill](https://github.com/ptya/pdex/blob/dev/.claude/skills/workspace-review/SKILL.md): `narration` judges each sentence of a skill as instruction
or explanation, and `history` each sentence of a developer document as a statement of the system or
a recounted event. `finalize-plan` stamps the document it finishes with a checksum
(`skills/finalize-plan/scripts/finalize-stamp.sh`); a session working a plan's tasks reads a plan that was never
finalized, reports it and its faults, and builds nothing from it. Under `lead`, when a plan changed
since its stamp, `material` judges each change — an implementer would build differently, or
cosmetic — before work proceeds. Ledger status is not a change: the ticks, the
**start now** column and the `Frontier:` line a tick updates after each task leave the stamp
fresh. The status band shows the stamp state of the frontier's plan document. When a shipped feature is re-specified,
`dispositions` checks each shipped behavior's disposition — re-affirmed, changed, removed — against
the story statements it cites.

**They need `node` 24+ and a classifier: Perplexity's Decider by default, with
`PERPLEXITY_API_KEY` in the environment, TypeSafe's Jev, with `TYPESAFE_API_KEY`, or a judgment-tier
subagent of your own session that answers the questions a run hands over.** The validators ask through one port, `tools/validate/classifier.ts`;
`PDEX_CLASSIFIER` names another adapter, either a name under `tools/validate/adapters/` or
the path of a module that exports `adapter`. The config's `classifier` field names the adapter,
`decider`, `typesafe` or `none`, and a validator reads it from the nearest config at or above its
`--root` folder; a value the config sets wins over `PDEX_CLASSIFIER`, and with the field
absent or `null` the variable applies, and with neither set, `decider`. A config `classifier`
naming no adapter exits 8, and the skill reports the check not done. `none` sends nothing,
whether or not a key is set, and gives the outcome of a missing key. Without the classifier's key a validator asks nothing and hands its questions to
an agent: when an item needs the classifier, the run writes every question it would have sent to
one JSON file under the temp folder, in `pdex-handover/`, named from the validator and its
input, so the same run names the same file. It prints one line that names that file and the answers
file to write, the same path ending `.answers.json`, and says to run the same command again with
`--answers <that file>`; then it exits 9, with or without `--soft`. A hand-over removes an answers
file left at that path first, because a subagent cannot overwrite a file it may not read; a file it
cannot remove stops the run with exit 3 and names it. Under `--json` the line goes to stderr and
stdout stays empty. Without the key nothing else is printed, except that `conflicts` with more than 40
decisions also prints its "will be slow" warning to stderr; `--out` is not written. A rejected key,
a classifier that gives no answer after its retries, or any other classifier error, such as a 4xx
reply other than 401, 408 and 429, a 501 or 505, or a body that is not JSON, hands over the same way, and an answer
the classifier gave before it failed is kept and its item not handed over. Such a run prints more
on the hand-over line's stream: above that line, one line naming the failure, `KEY REJECTED: …`,
`CLASSIFIER UNREACHABLE: …` or `CLASSIFIER ERROR: …`, and above that, a `conflicts` run without
`--json` prints its header line. The agent rates
each answer `certain`, `probable` or `uncertain`, which the run reads as 0.99, 0.7 and 0.45. A run
given `--answers` sends nothing and judges the answers as a classifier's: floors, `FIX` and
`DECIDE`, the controls and exit 7, `--json`, `--out` and the exit codes. It reuses kept answers and
keeps none of the agent's. An answers file that lacks an item, holds an unknown one or a misshaped
answer, or that is missing or not JSON, exits 10 and names the item or the file. An agent's
answers are measured against the classifier's on one pack only; the repository's [`CONTRIBUTING.md`](https://github.com/ptya/pdex/blob/dev/CONTRIBUTING.md#hand-over),
outside the plugin folder, holds the numbers. On exit 9 a skill answers by one procedure, in `skills/review/references/agent-judge.md`:
it starts one subagent on the judgment tier, which reads the hand-over file and writes the answers
file, and runs the same command again with `--answers`; on exit 7 or 10 from that run it runs the
command again without `--answers`, which hands over afresh, starts one fresh subagent with the same
brief on the new files and runs once more. Answers belong to one hand-over: after the text the
validator reads changes, the skill runs the command without `--answers` and starts over. A skill
reports a handed-over check as `unverified` only when no subagent can be started or the answers failed twice;
an `unverified` check is named in the skill's report, never called clean or `verified` — a
verification step that quietly passes is worse than none.
An adapter returns its answers in the order of the items it was given and owns its own timeouts; the
port sets none. A pack with control items (`tools/validate/controls/`) judges them on every run;
when one no longer gets its calibrated verdict the run withholds every verdict and exits 7, which
is a calibration defect to report to the plugin's repository, not something the document's author can correct. No skill
stops on a missing key: without one, each check costs a subagent instead of a stopped run. `update`'s
check only ever removes redundant hunks from what it shows you, so a check it reports `unverified`
leaves every hunk offered.

## ESLint rule

`tools/eslint/agentic-comments.mjs` is an ESLint plugin with one rule, `agentic-comments`, for a
project whose config sets `comments.style` to `agentic`. It reports every comment in a file ESLint
lints that fits none of the three forms of `## Agentic comments` in
`skills/review/references/comment-style.md`: a `why: ` reason, a one-line `/** … */` doc comment
directly above an `export` in a public entry file, or a tool directive of the closed list (an
`eslint-disable` names its rule). It judges what the comment-style reminder hook judges, through the
same tests as `hooks/scripts/comment-forms.awk`. It needs ESLint 9 or 10 with a flat config, imports
nothing and has no autofix.

Ask `/pdex:help` to set up the comment lint rule, or have a session run the script it
runs; Claude Code sets `CLAUDE_PLUGIN_ROOT` there, not in your own shell:

```
sh "${CLAUDE_PLUGIN_ROOT}/tools/eslint/install-rule.sh" --project-root <dir> [--dest <path>]
```

It writes the rule file into the project without its comments (default
`eslint/agentic-comments.mjs`), and run again after a plugin update it refreshes the copy.
`--dest` moves only the folder: the file is always named `agentic-comments.mjs`, the name `--check`
finds. An existing file at the dest that is no copy of the rule is never replaced: the script
refuses it. It never edits a lint config; it prints what to add to one:

```
rule: written eslint/agentic-comments.mjs
mode: agentic
config: eslint.config.js
lines:
import agentic from './eslint/agentic-comments.mjs';
{ plugins: { local: agentic }, rules: { 'local/agentic-comments': ['error', { publicEntries: ["src/index.ts"] }] } }
```

`rule:` is `written`, `updated` or `unchanged`; `mode:` is the config's comment mode (`none` without
a config), and the rule is for `agentic`; `config:` names the root's `eslint.config.*` file, or
`none`. The import goes into that file and the object into the flat config array it exports.
`help` adds the lines only to an ES-module config of an `agentic` project; for a CommonJS config
(`.cjs`, or `module.exports`) it shows them, since the rule file is an ES module. The
project's own parser and `files` settings decide which files the rule lints. `publicEntries` holds
the config's `comments.publicEntries` (`[]` in any other mode): `**` crosses folders, also none as
`/**/` or leading `**/`; `*` does not cross. The globs match the path relative to the
folder ESLint runs in, so run ESLint from the project root. `--help` gives the exits.

The rule file's line 1, `const VERSION = '<x.y.z>';`, is its stamp and the plugin's `meta.version`:
the plugin version at which the written copy last changed. [`eslint-rule.test.sh`](https://github.com/ptya/pdex/blob/dev/plugins/pdex/hooks/scripts/tests/eslint-rule.test.sh)'s checksum covers
that copy. With `--check`
the script writes nothing and prints one line for each tracked file named `agentic-comments.mjs`
(without a git repository, the default dest alone): `rule: current <path>`, `rule: stale <path>
<its VERSION or unknown> <the plugin's VERSION>`, or the one line `rule: absent`. A copy stored
under another name is not found.
`/pdex:update` runs the check and names each stale copy
with both versions; `/pdex:help` refreshes it, with `--dest` for a copy in another folder.

Both judge a block comment with code after it on its line (`f(/* x */ 1)`) alike: it fits only as a
directive. Where the rule and the hook differ: a comment after a quote
the hook cannot pair is seen by the rule alone; a comment-like line inside a template literal is seen
by the hook alone. The hook reads lines, so a regex literal holding `//` or `/*`, a template
literal's closing line, a string continued by a backslash and a shebang holding `//` are read
differently; ESLint's reading is the right one there. ESLint applies a bare `/* eslint-disable */`
from the comment on and a bare `// eslint-disable-line` to its line, the rule's own report on that
comment included, so the hook names both and the rule names neither. An `eslint-disable-next-line`
that names `local/agentic-comments`, or names no rule, silences the rule for the next line, as for
any rule; the hook names that line all the same.

## Hooks

Wired via `hooks/hooks.json` using `${CLAUDE_PLUGIN_ROOT}`. Every hook finds the config through
`skills/init/scripts/resolve-config.sh`, in either scope: the project config, else the personal
one, and in a linked worktree the personal config of its main checkout. No hook acts in a
repository without a config in either scope. Without `jq` a hook does nothing. Each hook has a
switch, `hooks.<file name without .sh>`, and set to `false` it switches that hook off.
`/pdex:init` writes every switch into the config as `true`, and `/pdex:update`
adds the switch of a hook shipped since, so the config's `hooks` block lists what can be switched off.
A limit: a repository adopted in project scope has no per-person hook switch. Its committed config
wins over a personal one, so it decides each hook for everyone who works in it.
A project's config names commands the hooks run without asking; the repository README's
[Security](../../README.md#security) section says what that means for a cloned repository.
A hook no-ops when a field it needs is absent. In a project with a config, the lookup and the switch
read add about 10 to 15 ms to each hook call that reaches them; in a project without one a hook
starts one `sh` and stops. A hook that prefixes a command with `runner` first checks that the
runner's first word is installed (with no `runner`, the command's own): the commit gate blocks
the commit when it is not, since a check that cannot run is a failed check, and every other such
hook exits 0 and does nothing.

- `check-before-commit.sh` — the commit gate, controlled by top-level `commitGate` (`off` default
  | `block`). `off` does nothing: the executor skills already run `commands.check` as their
  definition of done, so gating every commit on a re-run repeats work the workflow has already
  done. `block` runs `commands.check` from the project root and blocks the commit (exit 2) if it
  fails, relaying the tail of its output to stderr so the failures are actually visible; a project
  root it cannot enter blocks too. `block` needs a check that finishes within Claude Code's hook
  time limit (10 minutes by default): a check killed at the limit lets the commit through. An
  unrecognized value asks rather than silently picking a mode — except when `commands.check` is
  `null`, where no mode does anything and the gate stays silent. It resolves `commit` in subcommand position rather than
  substring-matching, and ignores quoted text and heredoc bodies, so `rg "git commit" docs/`,
  `git help commit`, `git commit --help` and a heredoc that *documents* `git commit` don't trigger
  it, while `git -C "$(pwd)" commit` and `git -c core.hooksPath="…" commit` still do.
  `hooks.check-before-commit` set to `false` switches it off.
- `lint-format-file.sh` — file-scoped lint/format autofix via `commands.lintFile`/`formatFile`.
  `hooks.lint-format-file` set to `false` switches it off.
- `comment-style-reminder.sh` — quotes back, as PostToolUse context on `Edit`/`Write`/`MultiEdit`,
  every code comment the edit added or changed, so the writing agent re-reads it against the
  `## Comments` section of `skills/review/references/comment-style.md` while the context that
  produced it is still live. That is its default mode. It reads the mode from the config's
  `comments` through `skills/init/scripts/comments.jq`; under `"style": "agentic"` it stays silent
  on a block that fits one of the three one-line forms of the `## Agentic comments` section and
  quotes every other one, up to 20, asking to delete each or rewrite it as one of the three. An
  invalid `comments` means default mode. The forms and the list of tool directives live in
  `hooks/scripts/comment-forms.awk`; without that file the hook does nothing. Each block is quoted with the code it annotates (the line a trailing
  comment sits on, or the lines under a leading one, read from the edited file), because
  "restates the code" and "contradicts the code" cannot be judged from the comment alone. It judges
  nothing — the offending text is the mechanism, not a restated rule — and it is advisory, never
  a gate: always exit 0, and silent when no comment changed, comparing as text against the
  pre-edit `old_string` so a moved or re-indented comment is not raised again. Deliberately
  missed: comments written through Bash (`sed`, a heredoc) — don't read a quiet hook as a clean
  run; comments on lines whose quotes don't balance or that exceed 1000 characters; markdown
  files (the rule's prose half belongs to review). Two costs: trimming a comment makes it new
  text, so the hook raises the trimmed version once more (cheap, and it stops there); and the
  quoted text is the tool payload, while `lint-format-file.sh` in the same PostToolUse group may
  rewrap that line on disk — read the file again before an immediately-following edit whose
  `old_string` targets text quoted here. A freshly added hook only loads after a CLI restart.
  `hooks.comment-style-reminder` set to `false` switches it off.
- `enforce-package-manager.sh` — blocks a forbidden exec command per `packageManagerPolicy`: the
  name as a command, also behind `VAR=value` words, or as any word after `sudo`, `env`, `exec`,
  `xargs`, `time` or `nohup` in the same command; otherwise never as an argument, so `which npm`
  and `grep -rn npm src` run.
  `hooks.enforce-package-manager` set to `false` switches it off.
- `verify-summarize-gate.sh` + `verify-summarize.mjs` — compresses verbose test/lint/typecheck/
  build output into a short summary. Stands down where the mod below runs the same summarizer
  in-process. It summarizes only what a command runs — quoted text, heredoc bodies, comments,
  paths, filenames and options name no tool — and a chain only when every command in it is a
  verification run or prints nothing (`cd`, `export`, `set`), so `pnpm test && git diff --stat`
  keeps its diff. An exit code, when present, decides pass or fail over any failure text; an exit 0
  whose output says it failed is left whole. Acts only in a project with a config, found by
  `skills/init/scripts/resolve-config.sh`; `hooks.verify-summarize-gate` set to `false` switches
  it off. Reads config otherwise only for the optional `runner` prefix. Without `jq` or `node`
  (with `runner` set, its first word in place of `node`) it exits 0 and does nothing
- `block-truncated-verify.sh` — blocks shell compositions that would mask a verification
  command's real exit code. It reads no config field but its switch, `hooks.block-truncated-verify`
  — it only inspects the shape of the command string, never runs anything itself. It builds three views of that
  string: heredoc bodies stripped (data being written, not syntax — and the strip is quote-aware, so
  a `<<WORD` mentioned in prose can't blind it to later lines), quoted metacharacters
  neutralized for the shape checks, and quoted regions, path-like and option tokens, and the
  arguments of a lookup (`command -v tsc`, `which tsc`) dropped for deciding whether a verification
  command is being run at all. A shell comment counts as data in every view, so neither a keyword
  nor a `>` inside one changes the verdict. A redirect counts only on the command it is written on,
  or on a group that contains it, so `printf x > f && tsc -p f` runs, and so does writing a config
  with `cat > f <<EOF` before checking with it. A pipe through `tail`, `head`, `sed -n`, `awk` or
  `grep` counts the same way, so `pnpm check && grep x log | tail` runs. The last view lets
  `sh tests/x-check.test.sh | tail`, `grep -rn "check" . | grep -v x` and
  `git log --format=%B | head` run, with the trade-off that anything named by
  *path* or by *flag* isn't gated (not a script whose filename contains a keyword, not
  `./node_modules/.bin/vitest`, not `node --test`). A command run with `--write` or `--fix`
  writes files and runs no verification, so `npx eslint --fix src | tail` runs. A keyword counts only as the program itself or
  as an argument of a listed runner (`pnpm`, `npm`, `yarn`, `npx`, `make`, `cargo`, `go`, `python`,
  `uv`, `poetry`, `pipenv` and a few more), so `pnpm check | tail` and `python manage.py test | tail`
  are blocked while `grep -rn test src | head` runs; a runner missing from that list (`dotnet test`)
  isn't gated. The summarizer's `classify` holds the same list and the same view, and
  [`verify-parity.test.sh`](https://github.com/ptya/pdex/blob/dev/plugins/pdex/hooks/scripts/tests/verify-parity.test.sh) fails the suite the moment the two disagree on any of its fixture
  commands. A redirect lets a run through only when every one of its targets is `/dev/null`. It
  also blocks, for any command, a
  line that ends in a quiet check — `grep -q`, `rg -q`, `test`, `[ … ]`, `git diff --quiet` —
  because the harness shows a nonzero exit from these as a silent success; appending
  `&& echo pass` makes both outcomes visible.
- `block-env-file-read.sh` — refuses `Read`/`Grep`/`Bash` attempts to read the contents of
  `.env`/`.envrc` secret files (committed templates like `.env.example` stay readable). It reads
  no config field but its switch, `hooks.block-env-file-read`. See `block-env-file-read.md` for what it stops and the known bypasses.
- `block-bulk-read.sh` — blocks reading files in bulk, which overflows the inline output limit.
  On `Bash` it blocks a `cat`, `head`, `tail` or `sed -n` that names two or more files, or any
  `CLAUDE.md`, or a `CLAUDE.local.md` unless its path is certain and no file is there (those load
  automatically as memory; a path is never certain in a command that holds `cd`, `pushd`, `popd`
  or `eval` as a command word anywhere, when it holds `$`, `*`, `?`, `[` or `{`, or when it starts
  with `~` and is no `~/` path; a `~/` path in a command naming `HOME` is never certain, and must
  otherwise hold no file in `HOME` nor in a folder named `~`), unless its output is piped or redirected to a
  file: `cat a b | grep x` and `cat a b > c` run. On `Read` it blocks a whole read of a saved
  overflow file (a path with a `/tool-results/` segment); a read with `offset` or `limit` runs. It
  never blocks a single-file read (`cat a.ts`, `sed -n '1,40p' a.ts`, `tail -n 20 x.log`), a command
  named only inside a heredoc body, quoted text or a comment, `git cat-file`, or any other program.
  Each refusal states only the rule it enforces; the text-file one names the file read (`CLAUDE.md`
  or `CLAUDE.local.md`) and says to use the `Read` tool to
  edit one or to read one outside the working directory, and never to read one back after
  an Edit succeeds. It only scans the command, never runs it, and reads no config field but its
  switch, `hooks.block-bulk-read`.
- `no-workflow-messages.sh` + `no-workflow-messages.mjs` — blocks a `SendMessage` to an agent a
  workflow spawned, since the message resumes a copy next to the workflow's own check and re-fix.
  An agent counts as workflow-spawned when `<session>/subagents/workflows/*/agent-<to>.jsonl`
  exists; the `to` forms `a123`, `a123 [434fb6]`, `agent-a123` and ` A123 ` all name the same agent.
  Acts only in a project with a config, found by `resolve-config.sh`;
  `hooks.no-workflow-messages` set to `false` switches it off. Reads config otherwise only for the
  optional `runner` prefix. Without `jq` or `node` (with `runner` set, its first word in place of
  `node`) it exits 0 and does nothing.
- `screenshot-cap.sh` + `screenshot-cap.mjs` — blocks a subagent's view (a `Read` of a
  `.png`/`.jpg`/`.jpeg`/`.webp`/`.gif`) past `PDEX_SCREENSHOT_CAP` images (default 12),
  since each stays in its context for every later turn. A subagent is a payload with `agent_id`;
  the main session is never capped, nor is an agent whose `agent_type` equals an entry of
  `hooks.capExemptAgentTypes` exactly, letter case included (empty by default). Views are counted
  per session and agent in slot files under `pdex-screenshot-cap/` in the temp dir,
  claimed atomically, so parallel reads cannot overshoot. Acts only in a project with a config,
  found by `resolve-config.sh`; `hooks.screenshot-cap` set to `false` switches it off. Reads config
  otherwise only for the optional `runner` prefix. Without `jq` or `node` (with `runner` set, its
  first word in place of `node`) it exits 0 and does nothing.
- `turn-cap.sh` + `turn-cap.mjs` — blocks a subagent's tool calls past
  `PDEX_TURN_CAP` (default 60), since its context grows with every turn. The variable
  counts only as a positive whole number; any other set value prints one stderr line and the cap
  is 60. Every call before the cap counts; the hand-back call (`SubagentHandback`) always runs and
  never counts, before the cap, at it and after it. Past the cap, `Edit`, `Write` and `MultiEdit`
  still run for 5 more calls; every other tool, and every tool once those 5 are used, is blocked,
  and a blocked call spends none of the 5. The refusal is one stderr line: the cap is reached, hand
  back now with what is done and what is left, the hand-back still runs, how many `Edit` or `Write`
  calls are left, and the switch. The call that takes the cap minus 10 (the 51st at the default;
  none for a cap of 10 or less) runs and prints one JSON object on stdout whose `additionalContext`
  says how many calls are left, to finish the current step, and that the report still goes
  through at the cap; no other call prints on stdout. A subagent is a payload with
  `agent_id`, workflow-spawned agents included; the main session is never capped, and a
  main-session payload that does not mention `agent_id` never starts Node. An agent whose
  `agent_type` equals an entry of `hooks.capExemptAgentTypes` exactly, letter case included, is
  not counted (empty by default). Calls are counted per session and agent in slot files under
  `pdex-turn-cap/` in the temp dir, claimed atomically, so parallel calls cannot
  overshoot. Acts only in a project with a config, found by `resolve-config.sh`;
  `hooks.turn-cap` set to `false` switches it off. Reads config otherwise only for the optional
  `runner` prefix. Without `jq` or `node` (with `runner` set, its first word in place of `node`) it
  exits 0 and does nothing.
- `lead-gate.sh` + `lead-gate.mjs` — while lead mode is on in a session, refuses (exit 2) a
  main-session Bash command that runs the config's `commands.check` or `commands.test`, an entry of
  `hooks.leadCommands` (an optional array of command prefixes; an entry whose last word ends in `/`
  matches any command word that starts with that word, so it names a folder of scripts), or the plugin's validator (`node`, a
  path ending `tools/validate/cli.ts`, and a word other than `--help` or `-h`). The validator's `ownership` run passes, because the lead reads its answer at a decision point. The refusal tells
  the lead to hand the command to a command-runner, and there is no per-command bypass. Lead mode
  is a marker file per session under `pdex-lead/` in the temp dir. The hook creates it
  when the main session's command is exactly `sh <dir>/skills/lead/scripts/lead-mode.sh on`, with
  the path quoted or not, alone or beside the same script's `--help` call joined by `&&`, `;`, `&`
  or a newline (never by `||` or `|`), and removes it on `off`; the `lead` skill runs the first at its Step 0
  and the second before its Step 6 report. An empty `session_id` writes no marker. A subagent's
  call always runs and changes no mode. Each simple command of the Bash command is split as
  `lib-verify-summarize.mjs` splits it, with quoted text kept as text, and is heavy when its words,
  leading `VAR=value` words, shell prefix words (`if`, `{`, `time`) and the `runner` prefix dropped, begin with the words of one of those
  commands; so `npm testing` runs where `npm test` is refused, and a command named only in a quoted
  argument, a heredoc body or a comment runs. Text inside `$( )` or backticks is not parsed, so a
  heavy command written there runs. One behind a wrapper outside the shared prefix-word list
  (`env`, `exec`, `nohup`), or behind a prefix word with an option (`time -p`), runs too. A `commands.check` or `commands.test` that is not one simple
  command matches nothing. Any error lets the command run: an unreadable config, a payload that is
  not JSON, a `leadCommands` that is not an array of non-empty strings. A call whose payload carries a
  string `agent_id` passes after only `cat`. A main-session call starts only `sh` and `cat` when no
  session has a marker and its text does not contain `lead-mode.sh`; otherwise it also starts `jq`
  and `node`. A check or test command that is itself compound (`cd app && pnpm test`) is never
  matched. Under a `runner` that changes the temp folder, such as a container, the marker is not
  found and every command runs. Acts only in a
  project with a config, found by `resolve-config.sh`; `hooks.lead-gate` set to `false` switches
  it off, and then `lead-mode.sh` changes no mode either. Reads config otherwise only for
  `commands.check`, `commands.test`, `hooks.leadCommands` and the optional `runner` prefix. Without
  `jq` or `node` (with `runner` set, its first word in place of `node`) it exits 0 and does nothing.
- `worktree-personal-files.sh` — on `SessionStart` and `SubagentStart`, in a linked git worktree
  of a repository adopted in personal scope, copies the personal files from the main checkout into
  the worktree, since a new worktree holds only tracked files. The files are those of every line of
  `skills/init/scripts/scope-files.tsv` (or the file `PDEX_SCOPE_FILES` names) whose
  fourth field is `copy`: the personal path with `<name>` as any name, and for a path ending in `/`
  every regular file below that folder. A file git does not ignore in the main checkout, a tracked
  one included, is never copied, and neither is a symbolic link. When any file is missing in the
  worktree or differs, every one is copied, through a temp file and a rename, keeping its mode and
  modification time; otherwise nothing is written. A file that exists only in the worktree stays.
  It prints one stderr line per worktree file it replaced, and one notice when a copy is not ignored
  in the worktree, because the branch has no committed `.gitignore` with the personal ignore block.
  On `SessionStart`, when it copied an instruction file (the kinds `text` and `rule`), it prints one
  JSON object whose `additionalContext` holds each such file's path and content, since the session
  loaded its instructions before the file was there. The main checkout's version wins: an edit made
  to a copy inside a worktree lasts until the next session start or subagent start there. It acts only when the
  config lookup for the payload's `cwd` reports personal scope and a `main:` folder;
  `hooks.worktree-personal-files` set to `false` switches it off. It always exits 0; without `jq`
  or `git` it does nothing.

### The function-hook mod

`hooks.json` also names one hooks module, `hooks/mods/register.tsx` — a
[Claude Code mod](https://claude.com/resources/articles/claude-code-mods) that runs in-process
where Claude Code loads mods, beside the shell hooks above, which stay the floor everywhere else:

- **Verification summaries, in-process.** The same summarizer as `verify-summarize.mjs`
  (`hooks/scripts/lib-verify-summarize.mjs` is the shared half), run on the Bash result with no
  Node process. A failing run reaches the model whole, as it does without the mod, and so does a
  result the tool marked with a return-code interpretation (a nonzero exit it read as no error):
  the mod condenses passing runs only. It makes a summary only where the gate does: it runs
  `verify-summarize-gate.sh --acts` (no stdin, the project from `CLAUDE_PROJECT_DIR` or the
  working directory; exit 0 when the hook is to act, 1 when it is to stop, prints nothing) once a
  summary would be made, so it acts only in a project with a config and
  `hooks.verify-summarize-gate` set to `false` switches it off; a gate that cannot be run leaves
  the result unchanged. Before the
  first Bash call runs it sets `PDEX_VERIFY_MOD=1`, and the shell gate stands down on
  that, so no output is summarized twice.
- **The status band.** Two rows above the prompt: the counts of the frontier unit
  `count-tasks.sh` names on its `frontier:` lines, its next
  task (or due success criterion), the finalize stamp of its plan document, the overall count and
  the uncommitted file count. It runs `count-tasks.sh`, with no config argument so a personal config serves too, and `finalize-stamp.sh --check` after every turn and every 30 seconds, and never counts on its
  own. Shown only where `count-tasks.sh` counts (a config with `docs.tasks` set and `docs.tracker` `null` or absent); **Hide** holds
  until the frontier, the next item or the stamp changes. Its `git status` runs with
  `--no-optional-locks`, so it never holds the index lock against a commit.
  Each session's band follows that session's own work: once its main loop runs a
  `count-tasks.sh --task <id>` or `--section <name>` lookup (`lead`'s task-ledger rules run one on the task they
  pick), the band shows that task or section in place of the frontier, with the sequence's
  next item at the end of the second row. Parallel sessions working different tasks each show
  their own. When the looked-up item is done, or the id is ambiguous or missing, the band goes
  back to the frontier. Where a section is a heading (the single-index ledger), a task's band
  row has no section counts.

Run the hook regression suite manually (not wired as a runtime hook — see
[`hooks/scripts/tests/run-all.sh`](https://github.com/ptya/pdex/blob/dev/plugins/pdex/hooks/scripts/tests/run-all.sh)'s own comment for why). It needs a clone of the `dev` branch, where the tests
live; run it from that clone's `plugins/pdex/`:

```
sh hooks/scripts/tests/run-all.sh
```
