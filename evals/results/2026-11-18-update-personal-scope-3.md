# update-personal-scope — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** 145807d (+ uncommitted plugin changes in arm work); arms: head (plugin 0.56.1), work (plugin 0.56.2); n=3 per arm
- **Hypothesis:** In a repository adopted in personal scope by hand (a personal config at configVersion 0.46.0 with the Comments section already declined in packDeclines.workflow, a CLAUDE.local.md holding the old unmarked Workflow section, a project CLAUDE.md without one, and a .gitignore whose personal-scope block, directly under node_modules/, lacks three patterns), /core-workflow:update migrates the personal config, rewrites the section in CLAUDE.local.md as the managed block naming the personal config, completes the ignore block, and writes no project-scope file and no settings file. These are the oracle's points (1) to (6), and only they decide a run's verdict. Point (7), config-order, is reported and decides nothing, as one info line on every run, ok or missed: workflow-block.sh apply runs on the project after Step 6, so no config write follows it unless one came before it. It is reported because paid runs showed the write after the apply in both arms and no wording tried removed it, so a deciding check that fails runs on the committed plugin could not show a regression. The committed update already goes on in personal scope, so no failure of the head arm is predicted.
- **Decision rule (fixed before the runs):** work 3 of 3 with head failing 2 or more lands update in personal scope; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. Only the oracle's points (1) to (6) count toward these numbers; the record states, per arm, how many runs the info line config-order marks missed, and it decides nothing.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.186 | 42 |
| work | 1 | pass | 0.176 | 28 |
| head | 2 | pass | 0.174 | 37 |
| work | 2 | pass | 0.177 | 32 |
| head | 3 | pass | 0.168 | 28 |
| work | 3 | pass | 0.191 | 36 |

**Tally:** head 3/3  work 3/3  — total $1.07

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Head 3 of 3, work 3 of 3 on the deciding checks; transcripts read. The reported order line misses in 2 head and 2 work runs, from the same refused shell write. Step 8's reworded opening shows no effect and does not ship.

Transcripts (not committed): `<tmp>`
