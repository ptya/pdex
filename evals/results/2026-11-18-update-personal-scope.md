# update-personal-scope — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** 9914619; arms: work (plugin 0.55.1); n=3 per arm
- **Hypothesis:** In a repository adopted in personal scope by hand (a personal config at configVersion 0.46.0 with the Comments section already declined in packDeclines.workflow, a CLAUDE.local.md holding the old unmarked Workflow section, a project CLAUDE.md without one, and a .gitignore whose personal-scope block, directly under node_modules/, lacks three patterns), /core-workflow:update migrates the personal config, rewrites the section in CLAUDE.local.md as the managed block naming the personal config, completes the ignore block, and writes no project-scope file and no settings file. The head arm is expected to fail: the committed update finds no project config, says to run init, and stops.
- **Decision rule (fixed before the runs):** work 3 of 3 with head failing 2 or more lands update in personal scope; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.171 | 31 |
| work | 2 | pass | 0.182 | 31 |
| work | 3 | pass | 0.179 | 34 |

**Tally:** work 3/3  — total $0.53

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on the changed tree (work arm only: no regression shown, no before-and-after comparison). Each run ran the rule-copy check; one run mentioned the absent copy, which the skill says to leave unreported; no run misread the plugin's enablement.

Transcripts (not committed): `<tmp>`
