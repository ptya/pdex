# pdex

A Claude Code marketplace that holds one plugin, `pdex`: one place for the plan/review/debug/commit
workflow, generic hooks, and stack-specific rule packs (the full list is
under "Bootstrap a project" below) — installed once per project via a short
interview instead of hand-copying `.claude/` scaffolding into every new repo.

The skills and hooks are generic. What differs per project — doc paths, check/test commands, package
manager, stack rule content — lives in one config per project, `.claude/workflow.config.json`,
which every skill and hook finds through the same lookup (a personal
`.claude/workflow.config.local.json` serves in its place), and in a library of stack packs that the
`init` skill installs into a project's own `.claude/rules/` only for the stacks that project
confirms it uses.

## Requirements

- Claude Code with plugin support.
- `jq`. Without it no hook acts.
- `node` 24 or later. The validators run on it, and so do `turn-cap`, `screenshot-cap`,
  `no-workflow-messages`, `lead-gate` and `verify-summarize-gate`, which do nothing without it.
- Optional: `PERPLEXITY_API_KEY` in the environment, for the validators' default classifier,
  Perplexity's Decider; or `TYPESAFE_API_KEY`, for TypeSafe's Jev with `classifier` set to
  `typesafe` in the config. Without the classifier's key, or with `classifier` set to `none`, a
  validator hands its questions to a judgment-tier subagent of your own session, which answers them
  (the plugin `README.md`'s Validators section).

## Setup (once per machine)

```
/plugin marketplace add <owner>/<repo>
/plugin install pdex@pdex --scope user
```

The marketplace tracks the repository's default branch, `main`, built from `dev` at each release.
`--scope user` makes the plugin available in every project, not just the one you're in when you
install it.

## Bootstrap a project (once per project)

In any project's Claude Code session:

```
/pdex:init
```

This asks the scope first, project or personal, then interviews you about the project — package
manager, check/test commands, doc/task-tracking conventions (tasks live in local files, in an
outside tracker the config says how to read, or nowhere), how comments in code are written (the
default rule, or one-line agentic forms), and which of this plugin's
stack packs apply (Zero, Svelte 5, React, Django, a SvelteKit-style API layer, Drizzle, CSS design
tokens, Paraglide, auth, e2e tests) — and, in project scope, writes:

- `.claude/workflow.config.json` — the project's config, which every skill and hook finds through
  the lookup
- `.claude/rules/<stack>.md` — one file per confirmed stack, filled in with this project's actual
  directory names and commands
- A `## Workflow` section in the project's `CLAUDE.md`, a managed block between two marker lines
  that `init` and `update` rewrite whole; put your own workflow notes below the end marker
- An `enabledPlugins` entry in `.claude/settings.json` and, for a marketplace on GitHub or another
  git address, the download reference a teammate's Claude Code fetches the plugin from (hooks come from the enabled plugin's
  `hooks/hooks.json` automatically — nothing hook-related is written into `settings.json`)

In personal scope it writes the gitignored personal counterparts of the first three, adds their
lines to `.gitignore`, and leaves `.claude/settings.json` alone.

It's safe to re-run — it asks before overwriting anything — but once a project is initialized,
`/pdex:update` is the cheaper way to add a stack, fill in a command, or pick up a plugin
upgrade: it migrates from the answers already in the config instead of re-asking them (see
[Upgrading](#upgrading)).

**Important:** stack detection from `package.json`/lockfiles is a pre-fill hint only. `init`
always asks about every available stack pack and every command, even on a brand-new repo with no
`package.json` yet — it never skips a question just because nothing was auto-detected.

## Upgrading

Two steps, and the first is easy to forget: Claude Code serves a plugin installed from GitHub out
of a local cache, so a new version reaches a session only after you refresh it. In any session:

```
/plugin marketplace update pdex
```

Then, in each project that already ran `init`, in either scope:

```
/pdex:update
```

It diagnoses the drift and reports it before asking anything: config fields a newer version added,
stack rules rendered from an older template (your `.claude/rules/` copies never change on their own),
legacy config shapes, a missing or duplicated `enabledPlugins` entry, a missing download reference,
a `## Workflow` block from an older template, and in personal scope a partial or missing ignore block in
`.gitignore`. A `## Workflow` section written before the markers existed is replaced by the marked
block, and each sentence it held that the block does not is listed; paste back below the end
marker only the ones you wrote, since old plugin wording needs nothing. It re-asks nothing the config already records — with one exception, named in the plugin `README.md`'s "Skills" — and a project
that's already current exits without a single question.

Two things it reports rather than asks, so that stays true run after run. **Stack packs you haven't
installed** are listed, not offered — say the word and it adopts one. And a question you answer with
"we don't have that" is **recorded as `null`**, which is an answer: it won't come back next time. Only
an explicit "skip, I'll decide later" leaves a field unanswered and re-asked.

`configVersion` in the config records which plugin version last wrote it, and shows up in that
summary. It's a report line, not a gate: the checks themselves read what's on disk, so a hand-edited
rule file or a stale cache is caught whatever the stamp says. `/pdex:init` remains the full
re-interview — use it when you actually want every question again.

Version notes are in [`CHANGELOG.md`](CHANGELOG.md).

## Using it day to day

```
/pdex:plan     scope a new feature (interview → ground → compartmentalize → sequence)
/pdex:finalize-plan    harden a written plan into a spec a fresh, zero-context agent can execute
/pdex:review    fan out to the relevant reviewer sub-agents for your current diff
                         (--range <base>..<head>, --worktree <dir>, --report [<dir>]: a commit range, another checkout, report to files + short summary)
/pdex:fix-comments    fix the comments in question until every claim they make is true of the code
/pdex:comment-audit    judge every comment in the project against the config's comment mode into a findings file, changing none; bring the comments section of CLAUDE.md to the mode
/pdex:debug     triage and fix a bug, write a debug log (if configured); with a verification kit, observes the failure in the running app before the fix and the fix after it
/pdex:verify-kit    create or refresh the per-app verification kit that launches and drives the app; create proves it once, refresh re-checks every feature against source and live
/pdex:commit    draft and make a commit
/pdex:handoff    bundle this session's open findings into a disposable brief another session can execute
/pdex:help    how the plugin works and which skill takes a request; writes a slot extension on request
/pdex:lead    run another skill, or a brief, as the lead — tiered delegation, no assumptions, escalate instead of guessing; with a verification kit, a verifier agent drives the app before each tick
/pdex:personal-setup    write the plugin's agent rules into your personal CLAUDE.md, and check user-scope enablement
/pdex:update    migrate this project onto a newer plugin version (see Upgrading)
```

Slots extend a skill per project — the content lives in your project as a file `/pdex:help`
writes on request, or you write by hand, from the slot's definition and register in the project's config, and it's additive only: a slot adds criteria, hints or
conventions the consuming skill applies, and can never relax its built-in gates or verdicts. See the
plugin `README.md` for the shipped slot list.

See [`CONTRIBUTING.md`](https://github.com/ptya/pdex/blob/dev/CONTRIBUTING.md) for the full contributor guide — design invariants, how
to add a skill/pack/agent/hook, and what you (and anyone else who installed this plugin) must do
after changing anything here.

## Adding a new stack pack later

1. Add `plugins/pdex/skills/init/stacks/<name>.md` — YAML frontmatter with a `paths:`
   glob list (using `{{PLACEHOLDER}}` tokens for anything project-specific), the actual rule
   content, and a `## Reviewer` section naming which agent(s) review it.
2. If it needs a dedicated reviewer agent, add `plugins/pdex/agents/reviewer-<name>.md`.
3. That's it — `init` discovers new stack-pack files automatically (it lists the `stacks/`
   directory rather than hardcoding names), and `review` finds the reviewer for each stack the
   project's config lists by reading the `## Reviewer` section of that stack's rendered rule file,
   whose path the config lookup prints. In a project that already ran `init`,
   `/pdex:update` lists the new pack and renders it when asked. Add the changelog line
   [CONTRIBUTING's "Publishing a change"](https://github.com/ptya/pdex/blob/dev/CONTRIBUTING.md#publishing-a-change) asks for; what a project that installed the plugin does to see
   the change is its ["What CONSUMERS need to do"](https://github.com/ptya/pdex/blob/dev/CONTRIBUTING.md#what-consumers-need-to-do).

## Security

A project's workflow config names commands pdex's hooks run without asking: `runner`,
`commands.lintFile`, `formatFile` and `check`. Installed at user scope, pdex acts in every folder
you open. Read a cloned repo's `.claude/workflow.config.json` before you trust the folder, as you
would its `.claude/settings.json`; to turn pdex off for one project, set `pdex@pdex` to `false` in
that project's `.claude/settings.local.json`.

## Repo layout

Entries marked dev-only are on the [`dev` branch](https://github.com/ptya/pdex/tree/dev) only.

```
.claude-plugin/marketplace.json      — the marketplace definition
plugins/pdex/
  .claude-plugin/plugin.json         — the plugin manifest
  skills/
    init/                            — the bootstrap/interview skill + stack-pack library
      stacks/*.md
      references/*.md                — config schema, CLAUDE.md templates, plugin-enablement
                                        procedure — loaded on demand by init AND update
      references/slots/*.md          — the slot definitions: a slot's contract, injection point and template
    update/                          — migrate an initialized project onto this plugin version
    review/
      references/comment-style.md    — the comment-style rule: every writer reads it, every reviewer prompt carries it
      references/arguments.md        — review's --range, --worktree and --report flags, read only when passed
    plan/
      references/story-interview.md  — the stories-first interview for a user-facing feature, read at Phase 0
    finalize-plan/ commit/ debug/ handoff/ lead/
    help/                            — answers how the plugin works; writes a slot extension on request
    personal-setup/                  — writes the plugin's agent rules into the personal CLAUDE.md
    verify-kit/                      — creates or refreshes a project's per-app verification kit
    comment-audit/                   — judges the project's comments against the config's comment mode
                                        into a findings file, and brings the comments section of
                                        CLAUDE.md to the mode
      scripts/                       — list-comments.sh (the comments the mode names),
                                        comments-section.sh (the section's state and its rewrite) and
                                        count-findings.sh (checks a findings file against the list, counts it)
  commands/                          — prompt shorthands: a saved prompt, verbatim, no steps
  agents/                            — reviewer-* sub-agent definitions
  tools/validate/                    — classifier-backed checks a skill runs at a named step
    packs/*.json                     — one per validator: its questions, floors and outcome map
    controls/*.json                  — known items a pack must still judge as calibrated; a miss
                                       withholds the run's verdicts
  tools/eslint/
    agentic-comments.mjs             — an ESLint rule for the agentic comment forms, as the
                                       comment-style reminder judges them
    install-rule.sh                  — writes the rule into a project without its comments and
                                       prints the flat-config lines that load it
  hooks/
    hooks.json                       — wiring, using ${CLAUDE_PLUGIN_ROOT}, and the mod's module
    scripts/                         — the actual hook shell/node scripts
      tests/                         — this plugin's own regression suite (dev-only, not wired
                                        as a runtime hook — run manually with run-all.sh)
    mods/                            — the function-hook mod: in-process verify summaries and
                                        the status band (dev-only tests/ run by mods.test.sh)
  types/index.d.ts                   — the mod's state contract (plugin.json `types`)
tools/skill-usage.sh                 — dev-only: which skills actually ran, through which
                                        channel, and which never ran at all
```
