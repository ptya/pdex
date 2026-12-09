---
name: help
description: |-
  Answer how the core-workflow plugin works and which skill takes a request, from the plugin's own files; write a slot extension and its config entry on request.
  TRIGGER when: user asks "how does the workflow work", "what can this plugin do", "which skill do I use for …", "help with core-workflow", or asks for something the plugin supports without a skill of its own: "add project-specific review criteria", "add our known issues to review", "add debug hints", "set our commit message convention", "pin reusable helpers for plans", "set up the comment lint rule", "refresh the ESLint rule".
  DO NOT TRIGGER when: another skill's description claims the request (a feature to scope, a bug, a plugin upgrade, a task to work).
---

# Help: How the Plugin Works, and Where a Request Goes

`../` paths resolve from this skill's directory. Read a script's `--help` before you first run
it. Answer only from the files this skill names, read in this run, never from memory. Write
nothing except on the table's extension and ESLint rows.

## Step 0: Load Project Config

Run:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .
```

`scope: none` is **not** a stopping condition here: say in one line that the project has no
config, and treat every field as `null`. Read the file its `config:` line names. If that file does
not parse, report the parse error and stop without suggesting `init`.

## Step 1: Answer

If the owner asks what the plugin does or which skill fits a request, run this and read its output:

```
awk 'FNR == 1 { print "== " FILENAME } /^---$/ { n[FILENAME]++; next } n[FILENAME] == 1' \
  "${CLAUDE_PLUGIN_ROOT}"/skills/*/SKILL.md "${CLAUDE_PLUGIN_ROOT}"/commands/*.md
```

A skill's name is its folder; a command's is its file name without `.md`. Both run as
`/core-workflow:<name>`. List each with the first clause of its `description`. Name the one whose
TRIGGER line matches the request.

For any other request, act on this table:

| The owner asks for | Do |
| ------------------ | -- |
| Project-specific review criteria, known issues for review, debug hints, a commit-message convention, or reusable helpers pinned for plans | Read the extensions section of `../init/references/config-schema.md` and follow it, with the slot definition from `../init/references/slots/`. Write the file's prose by the section the `comments:` line names in `../review/references/comment-style.md`. |
| A stack added or dropped, a command, a docs path or the classifier changed, the plugin upgraded | Name `/core-workflow:update`. |
| The agent rules in the personal `CLAUDE.md` | Name `/core-workflow:personal-setup`. |
| The first setup of a project | Name `/core-workflow:init`. |
| A hook switched on or off | Name its `hooks.<switch>` field from `../init/references/config-schema.md` and Step 0's config file; the owner sets it. With no config, name `/core-workflow:init`. |
| What a config field or a hook switch does | Answer from `../init/references/config-schema.md`. |
| The comment ESLint rule set up or refreshed | Run `sh "${CLAUDE_PLUGIN_ROOT}/tools/eslint/install-rule.sh" --project-root .`, with `--dest <path>` for a copy in another folder. On a non-zero exit, relay its stderr line and change no lint config. If `mode:` is not `agentic`, show the lines, add nothing and say the rule is for the agentic mode. Otherwise, if the file its `config:` line names loads the rule, set the rule's `publicEntries` to the printed list. If not, and it is an ES module (it uses `import` or `export default`), add the lines after its `lines:` line to it. On `config: none` or a CommonJS config (`.cjs`, or `module.exports`), show the lines and add nothing; for CommonJS, say the rule file is an ES module. Say to run it again after a plugin update. |

## Step 2: Report

```
Help:   {the question answered | routed to /core-workflow:<name> | extension written | {the rule: line}, config lines {added | updated | shown | already there}}
File:   {the extension file, created or added to | none}
Config: {extensions.skills.<skill>.<slotId>, added or already registered | none}
```
