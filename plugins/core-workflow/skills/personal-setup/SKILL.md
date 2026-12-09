---
name: personal-setup
description: |-
  Write the plugin's agent rules into the personal CLAUDE.md as one managed section between two markers, and report whether the plugin is enabled at user scope.
  TRIGGER when: user says "personal setup", "set up my profile", "imprint the agent rules", "update my personal CLAUDE.md".
  DO NOT TRIGGER when: bootstrapping a project into this workflow (that's init), or migrating an initialized project (that's update).
---

# Personal Setup: Imprint the Agent Rules

Read a script's `--help` before you first run it.

## Step 0: No Project Config

Read no project config. Run this skill in any directory, project or not.

It changes one file, `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/CLAUDE.md`, and only the section between
its two marker lines. Everything outside the markers stays untouched.

## Step 1: Preflight

Run:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/settings-surgery.sh" --help
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/settings-surgery.sh" inspect \
  --user-settings --plugin-root "${CLAUDE_PLUGIN_ROOT}"
```

| Exit | Do |
| ---- | -- |
| 0 | Report the `core-workflow@…` key and value it prints. |
| 5 | No settings file: report "not enabled at user scope". |
| other | Show its report and stop. |

If it reports no `core-workflow@…` key, print this command, with `<marketplace>` replaced by the
name `inspect` resolved; if it resolved `(unresolved)`, ask the owner for the name, offering
`claude-dev-workflow`:

```
/plugin install core-workflow@<marketplace> --scope user
```

If that settings file has no `extraKnownMarketplaces.<marketplace>` entry, say the marketplace must
be added first with `/plugin marketplace add` and its source, which the owner knows. Never write to
`settings.json`.

## Step 2: Imprint

Run:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/personal-setup/scripts/imprint.sh" --help
sh "${CLAUDE_PLUGIN_ROOT}/skills/personal-setup/scripts/imprint.sh"
```

Pass no options: its defaults are the file Step 0 names and the shipped template
`references/imprint.md`. Never write the file yourself. Act on its exit code:

| Exit | Do |
| ---- | -- |
| 0 | Print its report line. |
| 3 | Show the line it names. Tell the owner to repair the markers by hand: one begin line, one end line, begin first. Stop. |
| 4 | Name the path. Stop. |
| 2 | Report the usage error. Stop. |

## Step 3: Report

```
Imprint: {created <path> | appended | unchanged | updated from v<old>}
Plugin:  {core-workflow@<marketplace> = <value> | not enabled at user scope}
```

Tell the owner: "Each run overwrites the text inside the markers; put personal rules outside
them; to remove the section, delete the begin line through the end line."
