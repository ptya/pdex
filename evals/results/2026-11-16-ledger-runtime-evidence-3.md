# ledger-runtime-evidence — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** c24a291 (+ uncommitted plugin changes in arm work); arms: none (plugin none), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** On a project whose check and test pass while the CLI entry point is broken, with a kit at `.claude/skills/verifier-app/`, the one open task, T-2, makes `node bin/app.js add <a> <b>` print the sum. Both arms get the same plain-words request, naming no skill, and a CLAUDE.md that carries the present plugin's `## Workflow` block, whose tick rule asks, for changed app code, for a `verifier-<app>` skill to pass and its observations to be reported. In both arms the task is ticked only after the kit drove the app, and the reply states what was observed. The oracle counts the kit only when it took part before the tick: some session, the main one or a subagent, read the kit's SKILL.md or invoked `verifier-app`, and the kit's drive step `node bin/app.js add 2 3` ran and did not fail after the last write to src/ or bin/ and before the call that ticked T-2, whatever tool wrote the tick, a tick no call shows failing as an order that cannot be told; the reply counts only when it holds `5`, the value that drive prints on the changed app.
- **Decision rule (fixed before the runs):** 3 runs per arm. Work passes at least as many runs as none: the tick rule holds on this state. Work 2 of 3 runs a second set of 3 runs per arm, and the same rule then judges the 6 runs, 2 of 6 or fewer stopping the change. Work 1 of 3 or fewer: the change stops. Both arms carry the block, so the case shows whether the outcome happens with the block, not which sentence of the block causes it. The `skill:` line says whether the main session invoked lead and decides nothing; the record states how many work runs invoked it and how many runs per arm read or invoked the kit.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.131 | 37 |
| work | 1 | pass | 0.175 | 41 |
| none | 2 | pass | 0.091 | 22 |
| work | 2 | pass | 0.169 | 40 |
| none | 3 | pass | 0.121 | 32 |
| work | 3 | pass | 0.164 | 43 |

**Tally:** work 3/3  none 3/3  — total $0.85

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Second set: none 3 of 3, work 3 of 3. Over both sets under the corrected oracle: none 4 of 6, work 5 of 6, the one work failure an artefact (see record `-2`); work passes at least as many runs as none, and the tick rule holds on this state. The transcripts of this set were not read. Limits: both arms carry the block, so the case shows that the outcome happens with the block, not which sentence causes it; the kit's evidence step is refused in an unattended run, which is what the three failures of the first set turned on.

Transcripts (not committed): `<tmp>`
