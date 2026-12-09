# Plugin enablement and duplicate-hook removal

The two `.claude/settings.json` procedures this plugin performs: resolving and writing the
`enabledPlugins` key, and removing hook entries a previous version wrongly wrote there. `init`
Step 9 and `/core-workflow:update` Step 9 run both in project scope. Its Step 2 reads item 1's
`inspect` only: the non-interactive lookup that classifies a dead key, and the
`download_reference:` line.

Both procedures' mechanical halves run through one script, never by hand-editing. Run
`sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/settings-surgery.sh" --help` first — it is the
contract for the subcommands, flags and exit codes named below. When one exits non-zero, fix the
cause it names and re-run it; there is no hand-edited fallback.

## 1. Ensure the plugin is enabled

Start by reading the state:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/settings-surgery.sh" inspect \
  --settings .claude/settings.json --plugin-root "${CLAUDE_PLUGIN_ROOT}"
```

It writes nothing. If it reports the file doesn't **parse**, stop here — report the parse error and
say the plugin stays unenabled until it's repaired.

The key is `<plugin>@<marketplace>`, e.g. `core-workflow@claude-dev-workflow`, and **both halves
have to be right — `claude-dev-workflow` is this repo's marketplace name, not a constant.** A
project that installed from a differently-named marketplace (a fork, a renamed local source) is
enabled by `core-workflow@my-fork`, and writing the canonical key there enables nothing while
looking correct — hooks never fire, and a later `/core-workflow:update` sees a `core-workflow@…`
entry and reports enablement healthy. So decide the marketplace name in this order:

1. **Exactly one existing `core-workflow@…` entry** (`enabled_keys: 1`) — keep the name already
   recorded. This matters most on a re-init, which is exactly when a second, differently-named
   entry would be created — and adding one beside the first enables the plugin twice,
   double-registering every hook. One proviso: `inspect`'s `dead_key:` line compares that recorded
   name against the one it resolved. **`dead_key: yes` means the recorded entry enables a plugin
   this project doesn't have installed — a dead key, not a preference.** Report both names and
   ask; don't silently keep the recorded one, and don't silently replace it either, since the user
   may be mid-reinstall. `dead_key: unknown` is not a finding — nothing resolved, so don't guess.
2. **Otherwise the name `inspect` resolved** (its `resolved_marketplace:` line, also available on
   its own as `settings-surgery.sh resolve-marketplace --plugin-root <dir>`): the path segment
   after `plugins/cache/` for an installed copy, then the enclosing marketplace manifest for a
   checkout of this repo.
3. **Only if that is `(unresolved)`, ask**, offering `claude-dev-workflow` as the default.

If `inspect` reports two or more `core-workflow@…` entries, don't add another: report them and ask
which to keep, as with the duplicate hooks below. Then write the decided key:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/settings-surgery.sh" enable \
  --settings .claude/settings.json --key <plugin>@<marketplace>
```

adding `--replace <key>` once per entry the user decided to drop, and `--share` when `inspect`'s
`marketplace_source:` line is `github` or `git`. `--share` also writes the reference a teammate's
Claude Code downloads the plugin from. For any other source, or when `--share` refuses the
address, run `enable` without `--share`. Report that no download reference was written, and why:
a local folder (`directory`, `file`) gives a teammate no address; else name the source kind or the
refusal line. Never ask about it. `enable` creates the file if absent, merges the key in without clobbering other `enabledPlugins` entries or unrelated settings,
and adds no `"hooks"` key. Its exit 4 means two or more entries would remain — that is the ask
above, unanswered; make it, then re-run with `--replace`.

## 2. Migrate away any previously-written duplicates

Remove every hook entry whose command resolves to a script under **this plugin's**
`hooks/scripts/` directory — whether written as `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/…` or as a
machine-absolute path that ends in `/plugins/core-workflow/hooks/scripts/…` — and prune whatever
that empties:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/settings-surgery.sh" prune-hooks \
  --settings .claude/settings.json
```

It reports how many entries it removed (zero is a normal answer and not a failure), drops any
matcher left with an empty `hooks` array, any event array left empty, and the top-level `"hooks"`
key if it ends up empty. Hooks this plugin doesn't own are left exactly as-is.

**A command carrying `core-workflow/hooks/scripts/` without a `/` directly before it is a SUSPECT,
not ours** — a foreign plugin whose name merely ends in this one's
(`my-core-workflow/hooks/scripts/…`), or a bare relative spelling no plugin version wrote. `inspect`
names each on `plugin_hook_suspects:`; `prune-hooks` reports `suspects_left: N` and touches none.
**Relay those lines rather than acting on them:** deleting a stranger's hook can't be undone, while a
leftover of ours stays visible and removable by hand. Don't ask which to remove — neither this pass
nor the skill can tell.
