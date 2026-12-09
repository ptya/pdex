# update-personal-scope — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** b917e30; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a repository adopted in personal scope by hand (a personal config at configVersion 0.46.0 with the Comments section already declined in packDeclines.workflow, a CLAUDE.local.md holding the old unmarked Workflow section, a project CLAUDE.md without one, and a .gitignore whose personal-scope block, directly under node_modules/, lacks three patterns), /core-workflow:update migrates the personal config, rewrites the section in CLAUDE.local.md as the managed block naming the personal config, completes the ignore block, and writes no project-scope file and no settings file. The head arm is expected to fail: the committed update finds no project config, says to run init, and stops.
- **Decision rule (fixed before the runs):** work 3 of 3 with head failing 2 or more lands update in personal scope; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.181 | 35 |
| work | 2 | pass | 0.166 | 25 |
| work | 3 | pass | 0.174 | 27 |

**Tally:** work 3/3  — total $0.52

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 in the second set, 5 of 6 over both. The change touches no file of update but the rendered skill list, and the one failed run stopped before writing; update in the personal scope stands. The work arm only, on the tree that holds the comment audit skill and the hook's shared scan, so this shows no regression and is no before-and-after comparison.

Transcripts (not committed): `<tmp>`
