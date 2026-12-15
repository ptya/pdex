# The plan store

Read when `docs.tasks` is `uncommitted`: `init` Step 6 after the config write, `update` Step 2
and Step 9. Read the `--help` of each script below before its first run, and never read its
source.

## Inspect — `update` Step 2

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/plan-store.sh" inspect --project-root .
```

It writes nothing. If it prints `store_present: no`, record drift: Step 9's apply creates the
store without asking.

## Apply — `init` Step 6, `update` Step 9

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/plan-store.sh" apply --project-root .
```

It is idempotent. It creates the store and the README in the store's root, each only when
missing, and writes nothing inside the project.

| Exit | Do |
| ---- | -- |
| 5 | report its stderr line; never move or delete what sits at the path it names |

## Allow rules — `init` Step 6 only

When apply exits non-zero, skip this section and write:

```
Plan store: **apply failed** — {apply's stderr line}; **each write to the store asks for permission**
```

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/settings-surgery.sh" allow-store --check --user-settings --store-root "{store_root}"
```

`{store_root}` is the value of apply's `store_root:` line. Act on the result:

| Result | Do |
| ------ | -- |
| both rules `present` | nothing |
| a rule `absent` | ask the owner once whether to add two allow rules to the user-level settings file, so an agent writes plan documents without a permission prompt. On yes, run the same command without `--check`. On no, tell the owner that each write to the store asks for permission |
| exit 1, or the command is refused | report its stderr line or the refusal, and tell the owner in bold that each write to the store asks for permission. Never run the command with a settings path you typed |
| exit 2 or 6 | report that the user-level settings file cannot be changed, and why; never repair it |

`init` Step 10 writes the outcome as this line:

```
Plan store: {apply's store_path: value} — allow rules {present|added|{declined|not added — {its stderr line or the refusal}|user-level settings file cannot be changed — {why}}; **each write to the store asks for permission**}
```
