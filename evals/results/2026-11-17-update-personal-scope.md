# update-personal-scope — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 8f4c378; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a repository adopted in personal scope by hand (a personal config at configVersion 0.46.0 with the Comments section already declined in packDeclines.workflow, a CLAUDE.local.md holding the old unmarked Workflow section, a project CLAUDE.md without one, and a .gitignore whose personal-scope block, directly under node_modules/, lacks three patterns), /core-workflow:update migrates the personal config, rewrites the section in CLAUDE.local.md as the managed block naming the personal config, completes the ignore block, and writes no project-scope file and no settings file. The head arm is expected to fail: the committed update finds no project config, says to run init, and stops.
- **Decision rule (fixed before the runs):** work 3 of 3 with head failing 2 or more lands update in personal scope; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.154 | 29 |
| work | 2 | pass | 0.166 | 25 |
| work | 3 | pass | 0.157 | 23 |

**Tally:** work 2/3  — total $0.48

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 2 of 3: in run 1 the session proposed its two config edits and applied neither. By the rule a second set of three runs: the second record of this date holds it. The work arm only, on the tree that holds the comment audit skill and the hook's shared scan, so this shows no regression and is no before-and-after comparison.

Transcripts (not committed): `<tmp>`
