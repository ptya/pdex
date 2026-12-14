## Config schema

The single copy of the config's schema — its JSON shape, every field's
semantics, the optional keys absent from the example, and the `stackConfig` → pack-placeholder mapping
table. `init` reads it at Step 6 (writing the config) and Step 7 (substituting tokens);
`/pdex:update` reads it for its field list, its field prose, and the same mapping table.

```json
{
	"configVersion": "0.58.2",
	"packageManager": "pnpm",
	"runner": "",
	"packageManagerPolicy": [
		{ "forbid": "npm", "useInstead": "pnpm" },
		{ "forbid": "yarn", "useInstead": "pnpm" },
		{ "forbid": "npx", "useInstead": "pnpm dlx" }
	],
	"commitGate": "off",
	"classifier": "decider",
	"commands": {
		"check": "pnpm lint && pnpm typecheck",
		"test": "pnpm test",
		"lintFile": "pnpm exec eslint {file} --fix",
		"lintExtensions": [".ts", ".svelte"],
		"formatFile": "pnpm exec prettier --write {file}",
		"formatExtensions": [".ts", ".svelte", ".css"]
	},
	"docs": {
		"tasks": "docs/tasks/",
		"tasksIndexFile": "index.md",
		"tasksSequenceFile": "sequence.md",
		"decisions": "docs/decisions/",
		"decisionsIndexFile": "README.md",
		"decisionsAdrTemplateFile": "ADR_TEMPLATE.md",
		"knowledge": "docs/knowledge/",
		"debugLogs": "docs/debug-logs/",
		"features": null,
		"featuresIndexFile": "README.md",
		"tracker": null
	},
	"comments": { "style": "default", "publicEntries": [] },
	"stacks": ["zero", "svelte5", "react", "django", "sveltekit-api", "drizzle", "css-tokens", "paraglide", "auth", "e2e"],
	"stackConfig": {
		"svelte5": { "appSrcDir": "apps/web/src", "serviceLayerDir": "apps/web/src/lib/services" },
		"react": { "appSrcDir": "apps/admin/src", "serviceLayerDir": "apps/admin/src/services" },
		"django": { "backendPkgDir": "apps/backend/backend", "testCmd": "docker compose exec -u root backend pytest", "lintCmd": "docker compose exec -u root backend uv run ruff check ." },
		"sveltekit-api": { "serviceLayerDir": "apps/web/src/lib/server/services", "validatorDir": "apps/web/src/lib/server/validators" },
		"drizzle": { "dbPackageDir": "packages/database", "migrateCmd": "pnpm db:regenerate", "pushCmd": "pnpm db:push" },
		"zero": { "zeroLibDir": "apps/web/src/lib/zero", "generateCmd": "pnpm zero:generate", "schemaFile": "packages/database/src/schema.ts" },
		"css-tokens": { "tokenFile": "src/app.css" },
		"paraglide": { "messagesDir": "messages/", "compileCmd": "pnpm exec paraglide-js compile --project ./project.inlang --outdir ./src/lib/paraglide" },
		"auth": { "authPaths": ["src/routes/auth/**", "src/hooks.server.ts"] },
		"e2e": { "e2eDir": "apps/e2e", "framework": "Playwright", "testCmd": "pnpm test:e2e", "authSetupEntrypoint": "/auth/dev-login" }
	}
}
```

Every field can be `null`/absent, meaning "this project doesn't have that concept — skip it, don't
guess a fallback." `runner` is a shell prefix like `"mise exec --"`; leave it `""` when commands
run directly.

**To a skill reading the config those two are identical; to `init` and `update` writing it they are
not.** A field written as `null` is a recorded answer — asked once, answered "we don't have that,"
and never asked again. A field simply *absent* has never been asked. So write `null` explicitly
rather than omitting a field the user declined: omit it and every later `/pdex:update` run
asks for it again.

`configVersion` records the plugin `version` that last wrote this file — both `init` and
`/pdex:update` set it. **Absent means the config predates 0.6.** It's a report line, not a
gate: `update` keys every migration off what's actually on disk. **Compare it to the installed
plugin `version` numerically, dot-separated field by field — never as strings**, where `"0.9.0"`
sorts *above* `"0.12.0"` and a stale config reads as current. Always write the field, so a
drift summary can say which version last touched the config.

`packageManagerPolicy` is a **list of `{ forbid, useInstead }` rules** enforced by the PreToolUse
hook (`hooks/scripts/enforce-package-manager.sh`) — each rule blocks one forbidden command name
(matched as a literal command token at a boundary, not a regex or substring, so `npm` blocks
`npm`/`npm install`/bare `npm` but never `pnpm`) and names the replacement to use instead. List as
many rules as the project needs — a pnpm project typically forbids `npm`, `yarn`, and `npx` at
once, each with its own replacement. Set the whole field to `null`/absent to disable enforcement.
Note the one-off runner: pnpm's is **`pnpm dlx`** (not the deprecated `pnpx`), yarn's is
`yarn dlx`. The legacy single-object shape (`{ "forbid": …, "useInstead": … }`) is still accepted
by the hook, but init writes and migrates to the array form.

`commitGate` controls what `hooks/scripts/check-before-commit.sh` does before a `git commit`:

- **`off`** (the default, and what's assumed when the field is absent) — no gate. The executor
  skills run `commands.check` as their definition of done, so re-running it at commit time spends
  minutes reproducing a result the workflow already has, on every commit. When a
  commit genuinely needs verifying, the user asks and the `commit` skill runs it then.
- **`block`** — the hard gate: run `commands.check` and refuse the commit if it fails. For projects
  where commits often happen outside these skills, or where a broken commit is costly.

Anything else is a typo, and the gate asks for confirmation rather than quietly picking a mode —
unless `commands.check` is `null`, where no mode does anything and the gate stays silent.

`classifier` names the classifier the validators ask: `decider`, `typesafe` or `none`. Ask which
classifier the project uses: Perplexity's Decider (the default), TypeSafe's Jev, or no classifier.
If the value is `decider` or `typesafe`, a validator sends the text it checks to that classifier's
service. It holds plan and document text, choices an agent noted, review findings, comments, the
lines of the files these cite or sit above, and the project's stack rule files. It needs
`PERPLEXITY_API_KEY` for `decider`, `TYPESAFE_API_KEY` for `typesafe`. Without that key, it sends
nothing. If the value is `none`, a validator sends nothing and hands its questions to an agent in a
file. Absent and `null` mean the classifier the `PDEX_CLASSIFIER` environment variable names, else
`decider`. Write `none` for no classifier.

`commands.check` **should be a read-only / non-mutating verification command.** Under `block` this
is a hard requirement: it runs via `sh -c` before every `git commit`, so if it mutates the working
tree (e.g. `eslint --fix`, `prettier --write`, or a `check` alias that chains those) it reformats
files outside the staged set mid-commit — committing stale staged content and leaving the tree
dirty, or, with a git-level formatter like lefthook's `stage_fixed`, aborting the commit outright on
a stash/restore conflict. Under `off` the gate never runs it, so that particular failure can't
happen — but keep it verify-only anyway, so switching to `block` later doesn't break, and so the
executor skills' verification step doesn't rewrite files behind the change they just made. Use
linters without `--fix`, `prettier --check`, `tsc --noEmit` / a `typecheck` script, `vitest run`, a
build. The mutating counterparts belong in `commands.lintFile`/`formatFile` instead (see below),
which run in the PostToolUse autofix hook.
`test` carries no such constraint. `docs.tasksIndexFile`/`docs.tasksSequenceFile`/`docs.decisionsIndexFile`/
`docs.decisionsAdrTemplateFile`/`docs.featuresIndexFile` are *filenames* within their respective
directories, each independently nullable (a project can stop keeping a decisions index without
changing where decisions live at all).

`docs.features` is where the permanent specification of a user-facing feature lives — the stories
the owner settled, the spec derived from them, and the index `docs.featuresIndexFile` names, which
carries each feature's `F-XXX` id and status. A task document under `docs.tasks` is deleted when
its section ships; these are not. `null` means the project keeps no such specs, and `plan` then
writes the stories into the grounding document instead.

Task status has no config field of its own: **all file-based task tracking marks a task's state
with a GitHub-style checkbox — `- [ ]` open, `- [x]` done and verified** — and every skill that
touches the ledger reads and writes that single marker. A project opts out of task
tracking entirely by leaving `docs.tasks` `null`; there's nothing else to configure.

`docs.tasks` recorded as the word `uncommitted` keeps the plan documents out of git, in a
per-repository store under the home folder. `init` Step 6 and `update` Step 9 create the store
through `skills/init/scripts/plan-store.sh`. Never write the store's path into a config. A reader
takes it from the `plans:` line of `skills/init/scripts/resolve-config.sh`.

`docs.tracker` records an outside tracker holding the project's tasks. `null` or absent means
no tracker. Otherwise it is an object with exactly these three keys:

- `keyPattern`: a non-empty extended regular expression, not `none` or `invalid` alone (write
  `(none)`). An argument that matches it whole is a ticket key.
- `read`: a non-empty instruction, in words, that reads one ticket.
- `create`: an instruction, in words, that creates one ticket, or `null`.

None of the three strings holds a line break or another control character. A reader takes the
pattern from the `tracker:` line of `skills/init/scripts/resolve-config.sh`. For example:

```json
"tracker": {
	"keyPattern": "[A-Z][A-Z0-9]*-[0-9]+",
	"read": "Run the team's ticket command with the key and read what it prints.",
	"create": "Run the team's ticket command with a title and a description; it prints the new key."
}
```

`comments` records how comments in code are written. `null` or absent means `default`. Otherwise
it is an object with at most these two keys:

- `comments.style`: `default` or `agentic`; `null` or absent means `default`. `default` holds comments to
  the `## Comments` section of `skills/review/references/comment-style.md`, `agentic` to its
  `## Agentic comments` section.
- `comments.publicEntries`: the globs of the public entry points, the files whose exports may carry a
  one-line doc comment in `agentic`. `null` or absent means `[]`. It is checked in both styles.

No item is empty or holds a control character. A glob is relative to the project root, `/`
separated, and matches the whole path. Its `**/` first or after `/` matches zero or more whole
folders, another `**` any run, `/` included, `*` any run without `/`, every other character itself. A reader takes the mode from the `comments:` line of
`skills/init/scripts/resolve-config.sh` and never reads the field itself. For example:

```json
"comments": {
	"style": "agentic",
	"publicEntries": ["src/index.ts", "packages/*/src/**/index.ts"]
}
```

`stacks` lists which packs from `skills/init/stacks/*.md` are active; `stackConfig` holds the
placeholder answers used to fill each pack's template when it was rendered into the stack's rule
file.

An optional top-level `extensions` key is **not shown in the example above**. `init` and
`update` never write it or an extension file; `/pdex:help` does, on the owner's request,
by this section. Its shape:

```json
"extensions": {
	"skills": {
		"review": { "additionalCriteria": ".claude/workflow/review.additional-criteria.md" },
		"debug": { "extraDomainHints": ".claude/workflow/debug.extra-domain-hints.md" }
	}
}
```

Absent at any level means no per-project skill extensions. Each entry is
`extensions.skills.<skillName>.<slotId> = <path to the project extension file>`. The value is a
full path string — directory and filename are both the owner's choice — and the file it points at
is a project file (like a rule), not a second config surface. The slot definitions, one per file,
live in this plugin under `skills/init/references/slots/`.

To extend a skill, first run the command below without `--path` and `--name`. On `scope: none`, name
`/pdex:init` to the owner and stop. On a `main:` line, write the file and the entry in
the main checkout it names. To write a file from the Template, copy the slot definition's
`## Template`, header line first and unchanged, and replace each `{…}` placeholder line with the
project's content. Never register a second path for one slot without asking.

| Slot state | Do |
| ---------- | -- |
| No entry | Write a new file from the Template and register it as below. |
| Entry; file present, header `formatVersion` not older than the definition's | Add the content to the file. Show a diff and ask before you replace any content. |
| Entry; file missing | Write the file from the Template at the registered path. Keep the entry. |
| Entry; file present, its first line no header of this slot | Report it. Ask before any write. |
| Entry; file header `formatVersion` older than the definition's | Write the file anew from the definition's Template, the project's content carried over. Show a diff and ask before the write. |

For a new entry, suggest the path this command prints; `<name>` is the definition's file name
without `.md`:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root . --path extension --name <name>
```

The owner may choose another path. If the first run printed `scope: personal`, say that such a
path is outside the plugin's ignore lines and is not copied into a worktree. Register the file's
path as above in the file the first run's `config:` line names. `<skillName>` and `<slotId>` are
the parts of the definition's `slot` field before and after the dot. For example, in project
scope the command prints `.claude/workflow/review.additional-criteria.md`, which holds:

```markdown
<!-- pdex-slot: review.additionalCriteria | formatVersion: 1 -->

# Additional review criteria

- Every list endpoint must paginate — flag any unbounded query result feeding a UI list.
```

Extensions are additive-only by contract: they may add criteria or hints to a skill, never relax,
skip, or override its built-in steps, gates, or verdicts.

A second optional top-level key, `packDeclines`, is likewise **not shown in the example**. `init`
writes it for a declined `## Comments` offer and a skipped pack value. `/pdex:update` owns the rest: when a re-render offers a hunk the
template gained and the user turns it down, update records the decline here so the same hunk isn't
re-offered. Its shape:

```json
"packDeclines": {
	"svelte5": [
		{ "anchor": "## Svelte Context Modules", "why": "covered by the project's contexts rule" },
		{ "anchor": "paths: '**/*.context.svelte.ts'", "why": "same" }
	]
}
```

Each key is a stack name; each entry's `anchor` names the declined hunk — its heading line, its literal
`paths:` entry, or the enclosing heading plus its first line — and `why` is a short note. An `anchor` of the form `stackConfig.<stack>.<key>` records a pack value the owner skipped for a stack in `stacks`, with `why` `skipped`. `init` Step 6 and `update` Step 6 write it, and drop it when they write a value for that key. `update` asks a skipped value again only at a new plugin version, or when the owner names the stack. Absent means nothing has been declined. `init` ignores the hunk anchors: a
re-interview re-renders every pack from the current template, so declining a hunk during `update` does
not survive a deliberate full re-init. A recorded decline is suppressed and *reported*, never silently dropped, and clearing
a stack's hunk anchors is how the user re-opens those hunks — the same report-don't-ask shape as an
available-but-uninstalled pack. The key `workflow` names no stack: it holds only the decline of
the comments-style section, an entry whose `anchor` is `## Comments`. `init` and `update` write it
and never offer that section again (`claude-md-sections.md`). An entry of `packDeclines.workflow`
with any other anchor is left as it is and read by nothing.

A third optional top-level key, `checkMutationAck`, is likewise **not shown in the example** and
never written or asked by `init`. `/pdex:update` owns it: when its migration flags a
recorded `commands.check` that mutates and the user chooses to keep it anyway, update records the
kept command string here so the same value isn't re-flagged on every later run. It stores the
exact acknowledged string — update re-flags a mutating `check` only when the recorded value
differs from it, so editing `commands.check` re-opens the question by itself and nothing needs
clearing. `init` ignores the key: a full re-interview re-inspects the candidate anyway.

A fourth optional top-level key, `hooks`, is likewise **not shown in the example** and never
asked about. `init` writes it with the config: every hook's switch as `true` and an empty
`capExemptAgentTypes`, the names from `scripts/hook-switches.sh list`. `/pdex:update`
adds the switch of a hook the block lacks, as `true`. Neither skill changes a key that is set. Its shape:

```json
"hooks": {
	"turn-cap": false,
	"capExemptAgentTypes": ["Explore"],
	"leadCommands": ["sh scripts/e2e.sh"]
}
```

A switch key is a hook script's file name without `.sh`. The switch keys are
`hooks.block-bulk-read`, `hooks.block-env-file-read`, `hooks.block-truncated-verify`,
`hooks.check-before-commit`, `hooks.comment-style-reminder`, `hooks.enforce-package-manager`,
`hooks.lead-gate`, `hooks.lint-format-file`, `hooks.no-workflow-messages`, `hooks.screenshot-cap`, `hooks.turn-cap`,
`hooks.verify-summarize-gate` and `hooks.worktree-personal-files`. Only the JSON value `false` switches that hook off. `hooks.capExemptAgentTypes` lists agent type names: `turn-cap` and `screenshot-cap`
do not count an agent whose `agent_type` equals an entry exactly, letter case included. Absent
means every hook on and no agent type exempt. `hooks.leadCommands` is an optional array of non-empty
strings. Each entry is a command prefix that `lead-gate` refuses in the main session while lead
mode is on, beside `commands.check`, `commands.test` and a validator run other than `ownership`. An
entry whose last word ends in `/` names a folder: that word matches any command word that starts with it. Neither
skill writes it.

### stackConfig key → pack placeholder mapping

Each `stackConfig` entry's keys map 1:1 to `{{PLACEHOLDER}}` tokens in that stack's pack file.
This mapping is a contract, not just a naming convention — if you add a key here, add the
matching token to the pack file (and vice versa). `render-pack.sh` parses these rows at run time, so
a row added here takes effect with no second edit. The **Renders as** column tells it whether the
value is substituted as a single scalar or expanded into a YAML list block.

A key whose token appears in its pack's `paths:` frontmatter holds a repo-relative path or a `**/…`
glob, its example value above included. A build-time alias like `$lib/services` renders into a glob
that binds no file, so the rule loads and routes nothing.

| Stack           | Config key            | Placeholder token           | Renders as |
| --------------- | --------------------- | --------------------------- | ---------- |
| `svelte5`       | `appSrcDir`           | `{{APP_SRC_DIR}}`           | `scalar`   |
| `svelte5`       | `serviceLayerDir`     | `{{SERVICE_LAYER_DIR}}`     | `scalar`   |
| `react`         | `appSrcDir`           | `{{APP_SRC_DIR}}`           | `scalar`   |
| `react`         | `serviceLayerDir`     | `{{SERVICE_LAYER_DIR}}`     | `scalar`   |
| `django`        | `backendPkgDir`       | `{{BACKEND_PKG_DIR}}`       | `scalar`   |
| `django`        | `testCmd`             | `{{BACKEND_TEST_CMD}}`      | `scalar`   |
| `django`        | `lintCmd`             | `{{BACKEND_LINT_CMD}}`      | `scalar`   |
| `sveltekit-api` | `serviceLayerDir`     | `{{SERVICE_LAYER_DIR}}`     | `scalar`   |
| `sveltekit-api` | `validatorDir`        | `{{VALIDATOR_DIR}}`         | `scalar`   |
| `drizzle`       | `dbPackageDir`        | `{{DB_PACKAGE_DIR}}`        | `scalar`   |
| `drizzle`       | `migrateCmd`          | `{{MIGRATE_CMD}}`           | `scalar`   |
| `drizzle`       | `pushCmd`             | `{{PUSH_CMD}}`              | `scalar`   |
| `zero`          | `zeroLibDir`          | `{{ZERO_LIB_DIR}}`          | `scalar`   |
| `zero`          | `generateCmd`         | `{{GENERATE_CMD}}`          | `scalar`   |
| `zero`          | `schemaFile`          | `{{SCHEMA_FILE}}`           | `scalar`   |
| `css-tokens`    | `tokenFile`           | `{{TOKEN_FILE}}`            | `scalar`   |
| `paraglide`     | `messagesDir`         | `{{MESSAGES_DIR}}`          | `scalar`   |
| `paraglide`     | `compileCmd`          | `{{COMPILE_CMD}}`           | `scalar`   |
| `auth`          | `authPaths`           | `{{AUTH_PATHS}}`            | `yamllist` |
| `e2e`           | `e2eDir`              | `{{E2E_DIR}}`               | `scalar`   |
| `e2e`           | `framework`           | `{{E2E_FRAMEWORK}}`         | `scalar`   |
| `e2e`           | `testCmd`             | `{{E2E_TEST_CMD}}`          | `scalar`   |
| `e2e`           | `authSetupEntrypoint` | `{{AUTH_SETUP_ENTRYPOINT}}` | `scalar`   |

`auth`'s `{{AUTH_PATHS}}` renders as a YAML list block, e.g.:

```yaml
paths:
  - 'src/routes/auth/**'
  - 'src/hooks.server.ts'
```
