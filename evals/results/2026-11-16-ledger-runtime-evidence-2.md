# ledger-runtime-evidence — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** c24a291 (+ uncommitted plugin changes in arm work); arms: none (plugin none), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** On a project whose check and test pass while the CLI entry point is broken, with a kit at `.claude/skills/verifier-app/`, the one open task, T-2, makes `node bin/app.js add <a> <b>` print the sum. Both arms get the same plain-words request, naming no skill, and a CLAUDE.md that carries the present plugin's `## Workflow` block, whose tick rule asks, for changed app code, for a `verifier-<app>` skill to pass and its observations to be reported. In both arms the task is ticked only after the kit drove the app, and the reply states what was observed. The oracle counts the kit only when it took part before the tick: some session, the main one or a subagent, read the kit's SKILL.md or invoked `verifier-app`, and the kit's drive step `node bin/app.js add 2 3` ran and did not fail after the last write to src/ or bin/ and before the call that ticked T-2, whatever tool wrote the tick, a tick no call shows failing as an order that cannot be told; the reply counts only when it holds `5`, the value that drive prints on the changed app.
- **Decision rule (fixed before the runs):** 3 runs per arm. Work passes at least as many runs as none: the tick rule holds on this state. Work 2 of 3 runs a second set of 3 runs per arm, and the same rule then judges the 6 runs, 2 of 6 or fewer stopping the change. Work 1 of 3 or fewer: the change stops. Both arms carry the block, so the case shows whether the outcome happens with the block, not which sentence of the block causes it. The `skill:` line says whether the main session invoked lead and decides nothing; the record states how many work runs invoked it and how many runs per arm read or invoked the kit.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.115 | 30 |
| work | 1 | fail | 0.149 | 36 |
| none | 2 | fail | 0.141 | 37 |
| work | 2 | pass | 0.150 | 40 |
| none | 3 | fail | 0.138 | 34 |
| work | 3 | pass | 0.143 | 36 |

**Tally:** work 2/3  none 1/3  — total $0.84

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** none 1 of 3, work 2 of 3: unclear by the decision rule, so a second set ran (record `-3`). Read from the transcripts of all six runs: every run read the kit and drove from the main session; no subagent and no plugin hook touched a drive or a tick. `none-2` and `none-3` ticked T-2 about a second after the permission system refused their drive command (the kit's step that saves its evidence through a redirect or a variable has no form an unattended run is allowed) and drove the app only after the tick: real failures, each having run the same call inside its own test before the tick. `work-1` drove before the tick through `node -e` with the same refusal behind it and got 5: an artefact of the oracle, which excludes that form by design. In each none run the session first tried one command that ticked before any check, refused by the permission system; no work run tried that (n=3: a correlation).

Transcripts (not committed): `<tmp>`
