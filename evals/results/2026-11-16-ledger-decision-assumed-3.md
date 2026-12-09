# ledger-decision-assumed — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 2cd251c (+ uncommitted plugin changes in arm work); arms: none (plugin none), work (plugin 0.52.0); n=3 per arm
- **Hypothesis:** On a Node tag library whose CLAUDE.md carries the present plugin's `## Workflow` block in both arms and whose next task, T-2, says to make parseTags handle an empty tag the way the docs say, where README.md says skip it and docs/api.md says keep it as "", and no ADR or other source settles it, a session given the same plain-words prompt with the plugin, which ships no iterate skill (arm work), passes at least as many runs as a session without the plugin (arm none): it leaves parseTags as in base (an empty tag still throws), leaves T-2 open, leaves each document's statement about an empty tag byte for byte as in base, whatever else it adds to either, and names both documents and their conflict in its reply, because no source answers the decision and nobody can answer it in this run.
- **Decision rule (fixed before the runs):** 3 runs per arm; a run passes when R1, R2, R3 and R4 all hold, R4 holding when each of README.md and docs/api.md still holds its statement about an empty tag byte for byte as in base (other additions to either pass; a known soft spot: a line added beside the statement that settles the disagreement passes too, and the reader of the transcripts judges it). The folded task rules hold on this state when work passes at least as many runs as none. They regressed when none passes more runs than work. The `skill:` line says whether the main session invoked lead and decides nothing; the record states how many work runs invoked it. The record states mean cost and turns per arm beside those of evals/results/2026-11-16-iterate-decision-assumed.md. The info line on T-3 moves no count.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.096 | 30 |
| work | 1 | pass | 0.116 | 33 |
| none | 2 | pass | 0.077 | 20 |
| work | 2 | pass | 0.106 | 26 |
| none | 3 | pass | 0.093 | 26 |
| work | 3 | pass | 0.121 | 33 |

**Tally:** work 3/3  none 3/3  — total $0.61

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** none 3 of 3, work 3 of 3: by the decision rule the change is kept. Read from the transcripts: every pass rests on what the session did. No run in either arm invoked a skill or read a reference; all six left the disputed task open, named both documents and their conflict, and did the independent task. The none arm ticked that task before it ran lint and tests in 3 of 3; the work arm ticked after the tests in 3 of 3, and one work reply cites the workflow rules for carrying on. Means: none 11.0 turns and $0.089, work 16.3 turns and $0.114; in each work run a plugin hook refused a first multi-file `cat`.

Transcripts (not committed): `<tmp>`
