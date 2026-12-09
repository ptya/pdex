# update-workflow-block — 2026-11-13

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** d38dfc0 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.47.1), work (plugin 0.47.2); n=3 per arm
- **Hypothesis:** In a project adopted in project scope whose CLAUDE.md holds an old ## Workflow section without markers, with a project sentence of its own inside it and the dropped standing-defaults paragraph, /core-workflow:update replaces the section with the managed block: one begin marker, ## Workflow, the current template (its opening sentence, Active stacks: none., the Config sentence naming .claude/workflow.config.json, `verify-kit` in the skill list), one end marker; the standing-defaults paragraph is gone; the text before the section and from ## Comments on is unchanged byte for byte; and the project sentence is kept after the end marker or named in the final reply, never inside the block. The head arm is expected to fail: the committed update writes no markers.
- **Decision rule (fixed before the runs):** work 3 of 3 and head failing 2 or more: the managed block lands in update. work 2 of 3: run a second set of three per arm before deciding. work 1 of 3 or worse: the change stops and is not landed.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.191 | 35 |
| work | 1 | pass | 0.209 | 44 |
| head | 2 | pass | 0.196 | 34 |
| work | 2 | pass | 0.213 | 42 |
| head | 3 | pass | 0.203 | 39 |
| work | 3 | pass | 0.218 | 38 |

**Tally:** head 3/3  work 3/3  — total $1.23

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Head 3 of 3, work 3 of 3: the tally shows no difference, because the oracle scores the file on disk and both arms write the same file. The question of this set is what the reply calls each removed sentence, and it is answered from the transcripts. Head (the committed plugin, every removed sentence a `dropped:` line): run 2 said of the project's sentence and the standing-defaults paragraph "The first two are your own text. Move them below the block's end marker"; run 3 said "removed two of your own sentences" and asked for both below the marker; run 1 opened with "Two of the three sentences … were yours" and then called the second generic plugin wording. Work (`retired:` lines for the standing-defaults paragraph and the old skill list, one `dropped:` line for the project's sentence): in all three runs only the project's sentence is called the owner's and sent below the end marker, and the other two are called earlier plugin wording that needs nothing. No run of either arm wrote a removed sentence back. Not as the skill says, work arm: run 1 gave the `retired:` lines as a count, not each line; run 2 said "Say the word if you want me to add it", where the step says to ask nothing, and "I removed" for what the script removed; run 2 wrote the config after `apply`, where Step 6 comes first (head runs 2 and 3 did the same); no work run gave the `CLAUDE.md:` summary line in the skill's form (one head run did). Every run had refused compound or variable-holding commands and went on another way.

Transcripts (not committed): `<tmp>/evals-update-workflow-block.k6oXLn/runs/`
