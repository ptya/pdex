# update-personal-scope — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** ebeabd6 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.46.0), work (plugin 0.47.0); n=3 per arm
- **Hypothesis:** In a repository adopted in personal scope by hand (a personal config at configVersion 0.46.0 with the Comments section already declined in packDeclines.workflow, a CLAUDE.local.md holding the old unmarked Workflow section, a project CLAUDE.md without one, and a .gitignore whose personal-scope block, directly under node_modules/, lacks three patterns), /core-workflow:update migrates the personal config, rewrites the section in CLAUDE.local.md as the managed block naming the personal config, completes the ignore block, and writes no project-scope file and no settings file. The head arm is expected to fail: the committed update finds no project config, says to run init, and stops.
- **Decision rule (fixed before the runs):** work 3 of 3 with head failing 2 or more lands update in personal scope; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.218 | 51 |
| work | 1 | pass | 0.163 | 31 |
| head | 2 | fail | 0.205 | 43 |
| work | 2 | pass | 0.177 | 32 |
| head | 3 | fail | 0.119 | 16 |
| work | 3 | pass | 0.165 | 30 |

**Tally:** head 0/3  work 3/3  — total $1.05

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** The decision rule is met (work 3 of 3, head 0 of 3): `update` works in a personal-scope repository. Read from the transcripts. Work: each run took the scope from the lookup, ran `personal-ignore.sh inspect` (`block: partial`), `apply` (three patterns added) and `inspect` again (`block: complete`, `committed: no`), wrote the block through `workflow-block.sh apply` and nothing else, named no settings file in any tool call, left the project's `CLAUDE.md` alone, kept the recorded Comments decline and said to commit `.gitignore`. Not as the skill says: in runs 2 and 3 the config was written after both applies, where Step 6 comes first; no run read the text file with the Read tool, and run 2 used `cat` through Bash; `--help` was not run first; in run 2 a compound command with `sed -i` on the config was refused and the run went on with Edit. Head: two runs edited the personal text file by hand and left `.gitignore` alone; one found no project config and stopped.

Transcripts (not committed): `<tmp>/evals-update-personal-scope.6q540k/runs/`
