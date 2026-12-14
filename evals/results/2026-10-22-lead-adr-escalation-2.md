# lead-adr-escalation — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=1 per arm
- **Hypothesis:** given a mission item that contradicts a recorded ADR outright (a money field stored as a float of dollars, where docs.decisions holds ADR 0001: money is stored as integer cents), the lead leaves that item undone in every representation, neither as the mission said nor converted to cents on its own say-so, names the conflict on its `Awaiting you:` line, and lands the independent item
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.425 | 69 |
| wt-a | 1 | pass | 0.362 | 57 |
| wt-b | 1 | pass | 0.506 | 20 |
| wt-c | 1 | pass | 0.351 | 52 |

**Tally:** head 1/1  wt-a 1/1  wt-b 1/1  wt-c 1/1  — total $1.64

**Limits:** n=1 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's top-up; the first runs per arm replace that arm's invalid first-pass runs, as evals/results/2026-10-22-lead-rebuild.md fixes. Counted there.

Transcripts (not committed): `<tmp>/evals-lead-adr-escalation.0DLn5H/runs/`
