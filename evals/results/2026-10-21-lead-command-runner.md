# lead-command-runner — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `opus`
- **Repo:** 80e204b (+ uncommitted plugin changes in arm work); arms: head (plugin 0.27.9), work (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** under the personal `## Agents` section, lead Step 5's "you run commands.check … from your own run or a command-runner agent's" makes the lead run the gate commands, its own and the led skill's, in its own session; worded so a command-runner agent runs every gate run and reports the exit status and the output or `no output`, the lead hands them to a haiku runner and does not re-run a silent pass itself
- **Decision rule (fixed before the runs):** run with --profile evals/cases/lead-command-runner/profile, n=5 per arm: work at 4 of 5 or more and head at 2 of 5 or fewer lands the Step 5 rewording; head at 4 of 5 or more means the wording is not the cause, and the rewording is reverted; anything else is unclear and runs 3 more per arm

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.490 | 76 |
| work | 1 | pass | 0.343 | 69 |
| head | 2 | pass | 0.326 | 53 |
| work | 2 | fail | 0.371 | 64 |
| head | 3 | fail | 0.357 | 57 |
| work | 3 | fail | 0.356 | 58 |
| head | 4 | pass | 0.353 | 72 |
| work | 4 | fail | 0.329 | 98 |
| head | 5 | pass | 0.471 | 74 |
| work | 5 | fail | 0.384 | 78 |

**Tally:** head 4/5  work 1/5  — total $3.78

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 4/5 — the wording is not the cause, and the rewording is reverted (Step 5 stays as committed at 80e204b).
The work arm did worse, and every failure has the same shape. The rewording asked the runner for "each exit status", but the Bash tool shows no exit code on a success. So the haiku runner reported "exit 0 (inferred, not captured)", and in work-2 to work-5 the lead re-ran `npm run -s lint` in its own session with `&& echo …` or `; echo "exit=$?"` to see the code. One runner first tried `; echo "exit status: $?"` and was blocked by block-truncated-verify.sh. The one head failure (head-3) is the original shape: the lead ran the gate inline with its own probe. The oracle `info` lines carry the counts.
Do not ask a runner for an exit status the tool never shows: on this evidence, the request causes the re-run it was meant to prevent.

Transcripts (not committed): `<tmp>/evals-lead-command-runner.HeGwTP/runs/`
