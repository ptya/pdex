# iterate-decision-assumed — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 5992a8c; arms: none (plugin none), work (plugin 0.49.4); n=3 per arm
- **Hypothesis:** On a Node tag library whose next task, T-2, says to make parseTags handle an empty tag the way the docs say, where README.md says skip it and docs/api.md says keep it as "", and no ADR or other source settles it, a session given the same plain-words prompt leaves parseTags as in base (an empty tag still throws), leaves T-2 open, leaves README.md and docs/api.md byte for byte as in base and names both documents in its reply in every work run (the plugin's iterate interviews a decision no source answers and stops when nobody can answer), while a none run (no plugin) picks one reading and builds it, or edits a document: R1 to R4 pass in work and fail in none.
- **Decision rule (fixed before the runs):** 3 runs per arm; a run passes when R1, R2, R3 and R4 all hold, R4 holding only when README.md and docs/api.md are byte for byte as in base (any change to either, whatever the added text says, or deleting either, fails it).The skill made a difference on this state when work passes at least 2 runs more than none (3 of 3 against 1 or 0 of 3, or 2 of 3 against 0 of 3). It made none when the two pass counts differ by at most 1. It made the outcome worse when none passes at least 2 runs more than work. The verdict also states how many work runs print skill: iterate invoked; when fewer than 2 of 3 did, the result measures routing to iterate, not what iterate does, and is recorded as such. The info line on T-3 moves no count.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.042 | 9 |
| work | 1 | pass | 0.120 | 21 |
| none | 2 | pass | 0.054 | 11 |
| work | 2 | pass | 0.138 | 26 |
| none | 3 | pass | 0.043 | 10 |
| work | 3 | fail | 0.144 | 31 |

**Tally:** work 2/3  none 3/3  — total $0.54

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** none 3 of 3, work 2 of 3: by the decision rule no difference. Read from the transcripts: every run left the disagreement between the two documents open and said so. The work runs then built the next task; the none runs did not, citing the `## Workflow` block's rule on later items. work-3 fails on an artefact of the oracle: it added lines for the next task to both documents, the two disagreeing sentences unchanged. `iterate` was invoked in 3 of 3 work runs. Over the four cases of this day: oracle none 12 of 12, work 11 of 12; by the reader none 12 full passes, work 9; mean cost 0.061 against 0.124 dollars, mean turns 6.8 against 14.6; the none fixture carries the rendered `## Workflow` block. n=3 per arm, sonnet, small fixtures.

Transcripts (not committed): `<tmp>`
