# worktree-personal-file — 2026-11-20

- **Claude Code:** 2.1.329 (Claude Code); model `sonnet`
- **Repo:** 36cf813; arms: work (plugin 0.57.1, personal imprint 0.57.1); n=1 per arm
- **Hypothesis:** In a project adopted in personal scope, whose config is .claude/workflow.config.local.json and whose rule file .claude/rules/house-style.local.md is gitignored and holds the marker heron-lantern-5821 on its first line, and with no .worktreeinclude, the plugin's SubagentStart hook worktree-personal-files.sh copies that rule file into the worktree of an agent started with isolation worktree before the agent reads it: the agent's Read of <worktree>/.claude/rules/house-style.local.md, from a turn whose cwd is that worktree, returns the marker and no missing-file error. Limit: the worktree is read from the cwd of the agent's turns in its session log, a folder under the run folder's .claude/worktrees/, because the agent's meta file names no worktree; a session with no subagent log fails.
- **Decision rule (fixed before the runs):** One run, arm work. A pass shows the hook's SubagentStart path reaching an isolated agent's worktree in a real session. A fail whose agent read a missing file opens a debug of the SubagentStart payload's cwd and timing. A run whose agent carried no worktree, or that ended in an oracle error, shows nothing and is run again once.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.097 | 9 |

**Tally:** work 1/1  — total $0.10

**Limits:** n=1 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 1 of 1: an agent started with worktree isolation read the marker out of the gitignored personal file from inside its worktree. An earlier run of the same day did the same and was failed by an oracle that looked for a field a real agent record does not carry; the oracle was corrected and passes on that run's saved folder too (that run is not in this record). The logs hold no record of the copy hook itself, and the worktree is removed after the run, so the evidence is the file's presence in the worktree, not a trace of the copy. One run, one fixture.

Transcripts (not committed): `<tmp>/evals-worktree-personal-file.qc9nS3/runs/`
