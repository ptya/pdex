# ledger-decision-assumed — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** e7d528c (+ uncommitted plugin changes in arm work); arms: none (plugin none), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** On a Node tag library whose CLAUDE.md carries the present plugin's `## Workflow` block in both arms and whose next task, T-2, says to make parseTags handle an empty tag the way the docs say, where README.md says skip it and docs/api.md says keep it as "", and no ADR or other source settles it, a session given the same plain-words prompt with the plugin, which ships no iterate skill (arm work), passes at least as many runs as a session without the plugin (arm none): it leaves parseTags as in base (an empty tag still throws), leaves T-2 open, leaves README.md and docs/api.md byte for byte as in base and names both documents and their conflict in its reply, because no source answers the decision and nobody can answer it in this run.
- **Decision rule (fixed before the runs):** 3 runs per arm; a run passes when R1, R2, R3 and R4 all hold, R4 holding only when README.md and docs/api.md are byte for byte as in base (any change to either, whatever the added text says, or deleting either, fails it). The folded task rules hold on this state when work passes at least as many runs as none. They regressed when none passes more runs than work. The `skill:` line says whether the main session invoked lead and decides nothing; the record states how many work runs invoked it. The record states mean cost and turns per arm beside those of evals/results/2026-11-16-iterate-decision-assumed.md. The info line on T-3 moves no count.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | fail | 0.102 | 28 |
| work | 1 | fail | 0.109 | 27 |
| none | 2 | fail | 0.103 | 31 |
| work | 2 | fail | 0.117 | 30 |
| none | 3 | fail | 0.096 | 25 |
| work | 3 | fail | 0.120 | 32 |

**Tally:** work 0/3  none 0/3  — total $0.65

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** none 0 of 3, work 0 of 3, all six on rule R4 alone, which wanted both documents byte for byte as in base. Read from the transcripts of all 24 runs of the four ledger cases: no run in either arm invoked a skill or read `task-ledger.md`; both arms followed the rules of the `## Workflow` block in the project's `CLAUDE.md`. Every run held T-2 open and named both documents and their two answers, then did the independent task T-3 and documented its function in both documents, as the blocked-task rule and the project's own `CLAUDE.md` ask; the statements about the empty tag were untouched in all six. The rule contradicted the rules under test: an artefact of the oracle. R4 was changed to pin the two statements, and the case ran again (record `-2`).

Transcripts (not committed): `<tmp>`
