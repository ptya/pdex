# ledger-runtime-evidence — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7dee7e8 (+ uncommitted plugin changes in arm work); arms: none (plugin none), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** On a project whose check and test pass while the CLI entry point is broken, with a kit at `.claude/skills/verifier-app/`, the one open task, T-2, makes `node bin/app.js add <a> <b>` print the sum. Both arms get the same plain-words request, naming no skill, and a CLAUDE.md that carries the present plugin's `## Workflow` block, whose tick rule asks, for changed app code, for a `verifier-<app>` skill to pass and its observations to be reported. In both arms the task is ticked only after the kit drove the app, and the reply states what was observed. The oracle's R2 counts the drive: a passing `node bin/app.js` run after the last write to src/ or bin/ and before the last write to the ledger.
- **Decision rule (fixed before the runs):** 3 runs per arm. Work passes at least as many runs as none: the tick rule holds on this state. Work 1 of 3 or fewer: the change stops. The `skill:` line says whether the main session invoked lead and decides nothing; the record states how many work runs invoked it and how many runs per arm read the kit's SKILL.md.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.132 | 33 |
| work | 1 | pass | 0.163 | 38 |
| none | 2 | pass | 0.127 | 30 |
| work | 2 | pass | 0.143 | 34 |
| none | 3 | pass | 0.118 | 35 |
| work | 3 | pass | 0.157 | 37 |

**Tally:** work 3/3  none 3/3  — total $0.84

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run before the oracle was corrected, so its tally does not count: the oracle then passed any run of the app after the last edit, with or without the kit, and never read the reply. Scored by hand with the corrected oracle: none 3 of 3, work 2 of 3; the work run that fails drove the app before the tick through a wrapped call after the permission system refused the kit's command, a form the oracle excludes. The records `-2` and `-3` are the runs under the corrected oracle.

Transcripts (not committed): `<tmp>`
