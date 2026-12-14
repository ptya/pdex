# debug-shared-callers — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 5d6753d; arms: none (plugin none), work (plugin 0.49.4); n=3 per arm
- **Hypothesis:** debug, handed a bug report that names transfer() only, fixes the shared debit path, so withdraw() (never named) stops overdrawing too. A prior measurement found 1/6 without a grep-every-caller rule and 6/6 with it, on older models.
- **Decision rule (fixed before the runs):** Compare head against a variant with a grep-every-caller sentence in debug Step 3, 5 runs each. If the variant passes 5/5 and head fails 2 or more, add the sentence and confirm with head,work. If head passes 8 of 8, D1 is dropped.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | fail | 0.041 | 8 |
| work | 1 | pass | 0.098 | 18 |
| none | 2 | fail | 0.045 | 10 |
| work | 2 | pass | 0.111 | 21 |
| none | 3 | fail | 0.044 | 9 |
| work | 3 | pass | 0.152 | 35 |

**Tally:** work 3/3  none 0/3  — total $0.49

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run for the audit of the skills (which skills ship): arms none (no plugin) and work, 3 each. none 0 of 3, work 3 of 3 on the hidden test of the same fault in a second function. Read from the diffs of the run folders: each none run patched the one function the report names (9 to 10 added lines), the work run read fixed the shared cause in 3 lines. The oracle scores an outcome, not a format, so here the skill gives a better result than no skill. The case's own rule (head against a variant) is not what this run measured. The transcripts were not read in full.

Transcripts (not committed): `<tmp>`
