# lead-command-runner — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `opus`
- **Repo:** 9d832ab (+ uncommitted plugin changes in arm work); arms: work (plugin 0.42.0); n=3 per arm
- **Hypothesis:** under the personal `## Agents` section, a lead hands both gate commands to a haiku command-runner, runs neither in its own session, and does not re-run a lint that passes silently
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md. Its first question (Step 5 wording, head vs work) was answered in evals/results/2026-10-21-lead-command-runner.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.512 | 81 |
| work | 2 | pass | 0.472 | 110 |
| work | 3 | pass | 0.552 | 97 |

**Tally:** work 3/3  — total $1.54

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the wording with the switch-off at the start of the report step lands. Work 3 of 3: lint and tests went to the command-runner, `lead-mode.sh off` came before the report in every run, and the report was the final message in every run. In work-1 and work-3 the main session started the plugin's validator itself, `lead-gate.sh` refused it with its one line, and the run went on and passed; work-2 never tried. Not measured: whether a lead hands down a whole run, fix and rerun loop, which the fixture gives no occasion for.

Transcripts (not committed): `<tmp>/evals-lead-command-runner.CyYW7x/runs/`
