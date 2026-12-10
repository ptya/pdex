# Validator exits

The rows every step that runs a validator shares. The step keeps its own rows for its other exits,
and says where its report names an `unverified` check. `agent-judge.md` sits beside this file.

| Exit | Do |
| ---- | -- |
| 6 | A pack or a classifier answer is broken. Never run that validator again in this pass, and act on no row of its output or `--out` file. Report the check not done, as `unverified`. Give the owner the run's message as a defect to report |
| 7 | The run withheld its verdicts. Never run that validator again in this pass, and act on no row of its output or `--out` file. Report the check not done, as `unverified`. Name `--no-cache` as the owner's way to ask again |
| 8 | The project config stops this check. Never run that validator again in this pass, and never change the config's `classifier` value. Report the check not done, as `unverified`. Quote the run's message, and tell the owner to fix the config's `classifier` value |
| 9 | Follow `agent-judge.md`. If a `KEY REJECTED:`, `CLASSIFIER UNREACHABLE:` or `CLASSIFIER ERROR:` line came before the `HANDED OVER:` line, quote it as printed on one line after the skill's report block |

Unless the calling step says what an `unverified` check does there, go on with the next step.
