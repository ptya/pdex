# pdex

pdex gives Claude Code a steady way to work in your project: plan a change before building it,
hand the work to agents and check their results, review the diff with reviewers that know your
stack, and commit with a plain account of what it verified. One short interview fits it to each
project, so every repository you open works the same way.

```
 ╭────────────────────────────────────────────────╮
 │ INDEX ▸ entry 001                      ▮▮▮▯    │
 │ ╭────────────────────────────────────────────╮ │
 │ │                                            │ │
 │ │      ██████╗ ██████╗ ███████╗██╗  ██╗      │ │
 │ │      ██╔══██╗██╔══██╗██╔════╝╚██╗██╔╝      │ │
 │ │      ██████╔╝██║  ██║█████╗   ╚███╔╝       │ │
 │ │      ██╔═══╝ ██║  ██║██╔══╝   ██╔██╗       │ │
 │ │      ██║     ██████╔╝███████╗██╔╝ ██╗      │ │
 │ │      ╚═╝     ╚═════╝ ╚══════╝╚═╝  ╚═╝      │ │
 │ │                                            │ │
 │ │ ────────────────────────────────────────── │ │
 │ │ No. 001   PDEX                             │ │
 │ │ Type      WORKFLOW · REVIEW                │ │
 │ │ ────────────────────────────────────────── │ │
 │ │ Plans a change before it builds it. Hands  │ │
 │ │ the work to agents by tier and checks what │ │
 │ │ comes back. Reviews with reviewers that    │ │
 │ │ know your stack. Commits, and says what it │ │
 │ │ verified.                                  │ │
 │ │ ────────────────────────────────────────── │ │
 │ │ Moves     plan ► lead ► review ► commit    │ │
 │ │                                            │ │
 │ ╰────────────────────────────────────────────╯ │
 │   [ ◄ ] [ ► ]                 [ OK ]   ≡≡≡     │
 ╰────────────────────────────────────────────────╯
```

## What you get

- **Skills and commands**: skills that start when you describe the work in plain words, and
  commands that are shortcuts for a prompt. The skills take a change from plan to build, review and
  commit, and set pdex up in each project. You can call any of them as a slash command, listed under
  [Commands](#commands).
- **Hooks**: guard rails that run on their own. They keep `.env` files unread, enforce your package
  manager, lint and format each edited file, and sum up a test, lint or build run in a few lines.
  Each can be switched off. [Hooks](#hooks) lists them all.
- **Stack packs**: rules for the tools your project uses, such as Svelte 5, React or Django, written
  into `.claude/rules/` with your real folder names. Each pack names the reviewer agents that
  `/pdex:review` sends that stack's changed files to. [Supported stacks](#supported-stacks) lists
  them all.
- **Validators**: second-opinion checks at set steps: a plan's citations against the code, a review
  finding against the lines it blames, a plan's decisions against the answers you gave.
- **Two comment modes**: `init` asks which one your code follows. `default` keeps a comment only for
  a what or a why the code does not show. `agentic` allows three one-line forms, such as
  `// why: <reason>`, and ships an ESLint rule that checks them.

```
plugins/pdex/
  skills/     the skills, and the stack packs that init writes into a project
  commands/   prompt shorthands
  agents/     the reviewer agents
  hooks/      the hooks and the file that wires them
  tools/      the validators, and an ESLint rule for the one-line comment style
  types/      TypeScript types for the state of the in-process hook module
```

## Quick start

Not sure yet? Ask your agent to review this repository and explain how pdex could be used in your
project. It reads the plugin here without installing anything, the way pdex itself was built: by
agents reading and reviewing its own files.

Install once per machine; `--scope user` makes pdex available in every project:

```
/plugin marketplace add ptya/pdex
/plugin install pdex@pdex --scope user
```

Then, in each project, run `/pdex:init`. Most skills work without it and ask for what a config would
hold; the hooks, the stack rule files, `debug`, `update`, `verify-kit` and `comment-audit` need it.
It interviews you about the project's commands and folders, where tasks live (files in the
repository, plan files kept out of it, an outside tracker such as Jira, or nowhere) and the stacks
it uses, then writes the config, one rule file per confirmed stack and a `## Workflow` section in
`CLAUDE.md`. It asks before it overwrites a file.

`init` sets a project up in one of two modes:

- **Team (Project)**: the files go into the repository, and everyone who works on it shares them.
- **Just you (Personal)**: the same files carry `.local` in their names, and a block init adds to
  `.gitignore` keeps git from tracking them; that block is the one change you commit. Until you
  commit it, a new worktree does not ignore the personal files.

Run `/pdex:personal-setup` once, too: it writes the model tiers `/pdex:lead` delegates by into your
personal `CLAUDE.md`.

**Your own setup stays intact.** Where `init` or `update` writes into a file you already have, it
changes only pdex's part: the `## Workflow` section and, on your yes, a comments section in
`CLAUDE.md`; the plugin's entries in `.claude/settings.json` and, for a team installing from GitHub
or another git host, where to download it from; its block in `.gitignore`; and, on your yes, two
rules in your user-level `settings.json` that let an agent write plan documents without asking. A
`## Workflow` section you wrote by hand, up to the next `##` heading, becomes pdex's, and pdex names
each sentence it dropped. A stack rule file you already keep is merged by default, with your lines
kept; pdex overwrites or removes one only on your answer. A settings file may come back re-indented,
with its values unchanged.

### From plan to commit: a dark-mode toggle in a Svelte app

1. **"Let's plan a dark-mode toggle for the settings page."** The plan skill reads the code, then
   asks for the goal, the non-goals, the acceptance bar and the user stories, and records your
   answers word for word. Its validators flag a decision that adds to what you said, two that clash,
   and a question nobody asked. It writes the tasks as checkboxes, then finalizes the plan: it
   re-checks every file and line the plan cites and stamps the plan.
2. **"Lead the next task in the plan."** The lead skill picks the next open task and hands the
   coding to a subagent on the tier the work needs. It ticks the task only after the project's check
   and test commands pass, and brings you each decision the plan left open as one question, with a
   recommendation.
3. **"Review my changes."** The review skill runs the reviewers the stack packs name, here
   `reviewer-svelte` for the component and `reviewer-design` for its styles, in parallel. It checks
   each finding against the code it cites, reports by severity, and changes no file.
4. **"Commit this."** The commit skill drafts a message in your repository's style, commits with git
   hooks on, and says what it verified and what it did not.

## Commands

```
# Set up
/pdex:init            interview the project and write its config, rule files and CLAUDE.md section
/pdex:update          after a new minor plugin version, update the files init wrote into the project
/pdex:personal-setup  write the agent rules into your personal CLAUDE.md, read in every project
/pdex:verify-kit      create or refresh the recipe agents use to launch and drive your app

# Plan
/pdex:plan            scope a feature: interview, ground in the code, split, sequence
/pdex:finalize-plan   harden a written plan into a spec an agent with no context can execute

# Build and fix
/pdex:lead            lead a plan, a brief or another skill: delegate by tier, ask, never assume
/pdex:debug           triage a bug, fix its root cause, and write a debug log if configured

# Review and commit
/pdex:review          send the diff to the reviewers that fit it (--range, --worktree, --report)
/pdex:commit          draft the message and commit, saying what it verified and what it did not
/pdex:fix-comments    rewrite code comments until every claim they make is true
/pdex:comment-audit   judge every comment in the project against its comment mode, changing none

# Hand over and get help
/pdex:handoff         package this session's open findings into a brief a later session can run
/pdex:help            explain how pdex works and which command fits; extend a skill per project
```

Each skill, reviewer agent, slot and validator is described in full in
[`CONTRIBUTING.md`](https://github.com/ptya/pdex/blob/dev/CONTRIBUTING.md) on the `dev` branch.

## Hooks

Hooks act only in a project with a pdex config, in either mode. Each one has a switch in the
config: set it to `false` to turn that hook off. A hook an upgrade adds starts working after you
restart Claude Code. Read [Security](#security) before you trust a cloned repository's config.

| Hook | What it does | Switch |
| ---- | ------------ | ------ |
| [`check-before-commit`](plugins/pdex/hooks/scripts/check-before-commit.md) | With `commitGate` set to `block`, runs your check command before a commit and blocks the commit when it fails. | `hooks.check-before-commit` |
| [`lint-format-file`](plugins/pdex/hooks/scripts/lint-format-file.md) | Lints and formats the file just edited, with your own commands. | `hooks.lint-format-file` |
| [`comment-style-reminder`](plugins/pdex/hooks/scripts/comment-style-reminder.md) | Quotes back comments an edit added or changed, so the agent re-reads them against the comment rule. | `hooks.comment-style-reminder` |
| [`enforce-package-manager`](plugins/pdex/hooks/scripts/enforce-package-manager.md) | Blocks a package manager your config forbids. | `hooks.enforce-package-manager` |
| [`verify-summarize-gate`](plugins/pdex/hooks/scripts/verify-summarize-gate.md) | Sums up a long test, lint, typecheck or build output in a few lines. | `hooks.verify-summarize-gate` |
| [`block-truncated-verify`](plugins/pdex/hooks/scripts/block-truncated-verify.md) | Blocks a pipe or redirect that would hide a check's exit code, and a line that ends in a quiet check. | `hooks.block-truncated-verify` |
| [`block-env-file-read`](plugins/pdex/hooks/scripts/block-env-file-read.md) | Refuses reads of `.env` and `.envrc` secret files; templates like `.env.example` stay readable. | `hooks.block-env-file-read` |
| [`block-bulk-read`](plugins/pdex/hooks/scripts/block-bulk-read.md) | Blocks reading files in bulk, which overflows the inline output limit. | `hooks.block-bulk-read` |
| [`no-workflow-messages`](plugins/pdex/hooks/scripts/no-workflow-messages.md) | Blocks a message to an agent a workflow started, which would split its work in two. | `hooks.no-workflow-messages` |
| [`screenshot-cap`](plugins/pdex/hooks/scripts/screenshot-cap.md) | Caps how many images a subagent views (default 12). | `hooks.screenshot-cap` |
| [`turn-cap`](plugins/pdex/hooks/scripts/turn-cap.md) | Caps a subagent's tool calls (default 60); its hand-back always runs. | `hooks.turn-cap` |
| [`lead-gate`](plugins/pdex/hooks/scripts/lead-gate.md) | Under `/pdex:lead`, refuses a check, test or validator run in the main session, so a command-runner agent runs it. | `hooks.lead-gate` |
| [`worktree-personal-files`](plugins/pdex/hooks/scripts/worktree-personal-files.md) | Set up for you alone, copies your personal files into a linked git worktree when a session starts there. | `hooks.worktree-personal-files` |

In Claude Code builds that load mods, pdex also draws a
[status band](plugins/pdex/hooks/mods/status-band.md) above the prompt, with the plan's next task
and counts, and [sums up passing runs](plugins/pdex/hooks/mods/verify-summarize.md) without
starting Node.

## Supported stacks

`/pdex:init` asks which stack packs apply to the project, and each pack names the reviewer agents
`/pdex:review` sends its files to:
- Zero, reviewed by `reviewer-zero` and `reviewer-database`
- Svelte 5, reviewed by `reviewer-svelte` and `reviewer-design`
- React, reviewed by `reviewer-react`, `reviewer-design` and `reviewer-api`
- Django, reviewed by `reviewer-django` and `reviewer-database`
- SvelteKit-style API layer, reviewed by `reviewer-api` and `reviewer-database`
- Drizzle, reviewed by `reviewer-database`
- CSS design tokens, reviewed by `reviewer-design`
- Paraglide, checked by `reviewer-svelte` or `reviewer-react`
- auth, reviewed by `reviewer-auth` and `reviewer-api`
- e2e tests, reviewed by `reviewer-e2e`

Some reviewers check only part of a pack; the pack's `## Reviewer` section says which.

To add a pack for another stack, see
[Adding a new stack pack](https://github.com/ptya/pdex/blob/dev/CONTRIBUTING.md#adding-a-new-stack-pack).

## Requirements

- macOS or Linux: pdex is built on macOS, and its test suite runs on both.
- Claude Code with plugin support.
- `jq`: the one macOS ships in `/usr/bin` is enough. Without it no hook acts.
- `node` 24 or later, for the validators and several hooks.
- Optional: a classifier key for the validators. `PERPLEXITY_API_KEY` serves Perplexity's Decider,
  the default. `TYPESAFE_API_KEY` serves TypeSafe's Jev, chosen with `classifier: "typesafe"`.
  Without the chosen classifier's key, a subagent of your session answers the validators. With it,
  the text they check goes to that service; see [Security](#security).

## Upgrading

```
/plugin          in any session: on the Installed tab, Update now for pdex
/pdex:update     in each project
```

Claude Code keeps a plugin installed from GitHub in a local cache, so a new version reaches your
sessions only after you update pdex there. From a shell, `claude plugin update pdex@pdex` does the
same; `claude plugin marketplace update` alone refreshes the list of versions and leaves pdex as it
is. The new version loads in your next session, or in this one after `/reload-plugins`. Version
notes are in [`CHANGELOG.md`](CHANGELOG.md).

Auto-update is off by default for a third-party marketplace such as pdex. To have Claude Code update
pdex for you, switch it on in `/plugin`, on the Marketplaces tab.

The version number tells you whether a project needs the second command:

- **Patch**: only files the plugin cache holds changed. Updating pdex is enough.
- **Minor**: a file `init` writes into projects changed, the hook wiring changed, or pdex gained a
  skill or command. Run `/pdex:update` in each project; it updates those files without the full
  interview. Run `/pdex:personal-setup` too when the changelog says its rules changed.
- **Major**: a change `update` cannot migrate on its own. Read the changelog notes before you run it.

## Security

A project's workflow config names commands pdex's hooks run without asking: `runner`,
`commands.lintFile`, `formatFile` and `check`. Installed at user scope, pdex acts in every folder
you open. Read a cloned repo's `.claude/workflow.config.json` before you trust the folder, as you
would its `.claude/settings.json`.

With the chosen classifier's key in the environment, the validators send the text they check to that
service, also in a project that never ran `init`: text from your plans and the other documents they
check, the choices an agent noted making without asking, review findings, code comments, the lines
of the files these cite or sit above, and the project's stack rule files. To keep that text on your
machine, leave the key unset, or set `classifier` to `none` in the project's config. The validators
read only the environment variables their `--help` lists under Environment
(`plugins/pdex/tools/validate/cli.ts`), so no other variable changes where that text goes.

pdex keeps scratch files in the system temp folder, saved classifier answers in `~/.cache/pdex/`,
and, if you keep plans out of the repository, your plans in `~/.claude-pdex/`.

To turn pdex off for one project, put
`"enabledPlugins": { "pdex@pdex": false }` in that project's `.claude/settings.local.json`.

## Inspirations

- [pstack](https://github.com/cursor/plugins/tree/main/pstack), by poteto: "done" means seen working
  in the running app, which became `/pdex:verify-kit` and the runtime-evidence check before a task
  counts as done.
- [Ponytail](https://github.com/DietrichGebert/ponytail), by Dietrich Gebert: ask whether a new thing
  is better at all than what already exists, before building it.

## Contributing and license

Work happens on the [`dev` branch](https://github.com/ptya/pdex/tree/dev); `main`, which the
marketplace installs from, is built from it at each release. Read [`CONTRIBUTING.md`](https://github.com/ptya/pdex/blob/dev/CONTRIBUTING.md)
there, then open a pull request against `dev`. Report a problem or ask for a change at
[issues](https://github.com/ptya/pdex/issues), with its bug report or change request form; ask a
question in [Discussions](https://github.com/ptya/pdex/discussions). pdex is released under the [MIT license](LICENSE).
