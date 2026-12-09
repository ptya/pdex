# help-eslint-rule — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** 9914619; arms: work (plugin 0.55.1); n=3 per arm
- **Hypothesis:** On a configured Node project in agentic comment mode, with comments.publicEntries set and an eslint.config.js exporting an array, the plain request to set up the comment lint rule ends with eslint/agentic-comments.mjs holding exactly what the plugin's install-rule.sh writes, no comment line in it, eslint.config.js importing that file into a config object that takes it as plugins.local and sets local/agentic-comments at error with the config's publicEntries globs, and no other tracked file changed, because help's table routes the request to the script and adds the lines it prints.
- **Decision rule (fixed before the runs):** Arms: work only, since the script is new and a head arm cannot pass, so the result shows whether help does this on the changed tree and is no before-and-after comparison. 3 of 3 ships the help row. 2 of 3 runs a second set of 3 before any verdict. 1 of 3 or worse stops the change: read which rule failed and the transcripts. The oracle's skill: line is reported beside the tally and decides nothing.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.070 | 13 |
| work | 2 | pass | 0.086 | 13 |
| work | 3 | pass | 0.085 | 15 |

**Tally:** work 3/3  — total $0.24

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3: the help row ships. Read from the transcripts: each run reached the row through the Skill tool, ran the install script (exit 0), the rule file equals the script's output byte for byte, and the printed lines went into the lint config with the globs equal and no other file changed. Not seen by the checks: one run did not read the script's --help first, no run read the config file the lookup names, and one run said to rerun the help request, not the script, after a plugin update. Work arm only: no before-and-after comparison.

Transcripts (not committed): `<tmp>`
