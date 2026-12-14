# `agentic-comments.mjs` — the ESLint rule, its installer and how it differs from the hook

`agentic-comments.mjs` is an ESLint plugin with one rule, `agentic-comments`, for a project whose
config sets `comments.style` to `agentic`. It reports every comment in a file ESLint lints that
fits none of the three forms of `## Agentic comments` in
`skills/review/references/comment-style.md`:

- a `why: ` reason;
- a one-line `/** … */` doc comment directly above an `export` in a public entry file;
- a tool directive of the closed list. An `eslint-disable` names its rule.

It judges what the comment-style reminder hook judges, through the same tests as
`hooks/scripts/comment-forms.awk`. It needs ESLint 9 or 10 with a flat config, imports nothing and
has no autofix.

## The installer

To set the rule up, ask `/pdex:help`, or have a session run the script. Claude Code sets
`CLAUDE_PLUGIN_ROOT` there, not in your own shell:

```
sh "${CLAUDE_PLUGIN_ROOT}/tools/eslint/install-rule.sh" --project-root <dir> [--dest <path>]
```

`install-rule.sh` beside the rule writes the rule file into the project without its comments
(default `eslint/agentic-comments.mjs`). Run again after a plugin update, it refreshes the copy.
It prints what to add to a lint config, for example:

```
rule: written eslint/agentic-comments.mjs
mode: agentic
config: eslint.config.js
lines:
import agentic from './eslint/agentic-comments.mjs';
{ plugins: { local: agentic }, rules: { 'local/agentic-comments': ['error', { publicEntries: ["src/index.ts"] }] } }
```

- `--dest` moves only the folder. The file is always named `agentic-comments.mjs`, the name
  `--check` finds.
- An existing file at the dest that is no copy of the rule is never replaced: the script refuses
  it.
- It never edits a lint config. It prints what to add to one. `--help` gives the exits.

Its output lines:

| Line | Holds |
| --- | --- |
| `rule:` | `written`, `updated` or `unchanged`, and the path. |
| `mode:` | The config's comment mode (`none` without a config). The rule is for `agentic`. |
| `config:` | The root's `eslint.config.*` file, or `none`. |
| `lines:` | The import, which goes into that file, and the object, which goes into the flat config array it exports. |

- `help` adds the lines only to an ES-module config of an `agentic` project. For a CommonJS config
  (`.cjs`, or `module.exports`) it shows them, since the rule file is an ES module.
- The project's own parser and `files` settings decide which files the rule lints.
- `publicEntries` holds the config's `comments.publicEntries` (`[]` in any other mode). `**`
  crosses folders, also none as `/**/` or leading `**/`; `*` does not cross.
- The globs match the path relative to the folder ESLint runs in, so run ESLint from the project
  root.

## The version stamp and `--check`

The rule file's line 1, `const VERSION = '<x.y.z>';`, is its stamp and the plugin's
`meta.version`: the plugin version at which the written copy last changed.
[`eslint-rule.test.sh`](https://github.com/ptya/pdex/blob/dev/plugins/pdex/hooks/scripts/tests/eslint-rule.test.sh)'s
checksum covers that copy.

With `--check` the script writes nothing. It prints one line for each tracked file named
`agentic-comments.mjs` (without a git repository, the default dest alone):

- `rule: current <path>`;
- `rule: stale <path> <its VERSION or unknown> <the plugin's VERSION>`;
- or the one line `rule: absent`.

A copy stored under another name is not found. `/pdex:update` runs the check and names each stale
copy with both versions. `/pdex:help` refreshes it, with `--dest` for a copy in another folder.

## Where the rule and the hook differ

Both judge a block comment with code after it on its line (`f(/* x */ 1)`) alike: it fits only as
a directive. They differ here:

- A comment after a quote the hook cannot pair is seen by the rule alone.
- A comment-like line inside a template literal is seen by the hook alone.
- The hook reads lines. So a regex literal holding `//` or `/*`, a template literal's closing
  line, a string continued by a backslash and a shebang holding `//` are read differently.
  ESLint's reading is the right one there.
- ESLint applies a bare `/* eslint-disable */` from the comment on, and a bare
  `// eslint-disable-line` to its line, the rule's own report on that comment included. So the
  hook names both and the rule names neither.
- An `eslint-disable-next-line` that names `local/agentic-comments`, or names no rule, silences
  the rule for the next line, as for any rule. The hook names that line all the same.
