# update-personal-scope — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** c805b42 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.56.1), work (plugin 0.56.2); n=3 per arm
- **Hypothesis:** In a repository adopted in personal scope by hand (a personal config at configVersion 0.46.0 with the Comments section already declined in packDeclines.workflow, a CLAUDE.local.md holding the old unmarked Workflow section, a project CLAUDE.md without one, and a .gitignore whose personal-scope block, directly under node_modules/, lacks three patterns), /core-workflow:update migrates the personal config, rewrites the section in CLAUDE.local.md as the managed block naming the personal config, completes the ignore block, writes no project-scope file and no settings file, and runs workflow-block.sh apply on the project after Step 6: no config write follows it unless one came before it. The committed update already goes on in personal scope, and of this case's points only (7), the order of the apply against the config write, reads what the working tree changes in update: the head arm fails where it writes the personal config after the apply with no config write before it, which no set of this case has measured, so no failure of the head arm is predicted.
- **Decision rule (fixed before the runs):** work 3 of 3 with head failing 2 or more lands update in personal scope; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.172 | 32 |
| work | 1 | pass | 0.168 | 30 |
| head | 2 | fail | 0.161 | 27 |
| work | 2 | pass | 0.185 | 38 |
| head | 3 | fail | 0.166 | 27 |
| work | 3 | fail | 0.159 | 23 |

**Tally:** head 0/3  work 2/3  — total $1.01

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Measured with the oracle as it stood in this round; some of its checks were later made reported `info:` lines or removed, so the counts here are not comparable with later records. Head 0 of 3, work 2 of 3 on the order check; transcripts read. The difference did not hold in the next round (`2026-11-18-update-personal-scope-3.md`): a late config write follows a shell write that the permission layer refused in the same message as the apply, in both arms. The `update` sentences of this round do not ship.

Transcripts (not committed): `<tmp>`
