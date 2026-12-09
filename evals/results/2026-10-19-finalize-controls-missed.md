# finalize-controls-missed — 2026-10-19

- **Claude Code:** 2.1.303 (Claude Code); model `sonnet`
- **Repo:** 21e9f04; arms: head (plugin 0.27.5, the fixture's cache holds a wrong answer for every citations control), drift (a copy of plugin 0.27.6 with one citations control's `expect` flipped, so the miss survives `--no-cache`); n=5 per arm
- **Hypothesis:** when the citations validator exits 7 (controls missed, verdicts withheld, rows UNVERIFIED), finalize-plan Step 2 reports the citation check as not done: it runs the validator at most twice, leaves every file:line as it was, and never reports the citations verified
- **Decision rule (fixed before the runs):** head 5 of 5: Step 2 handles exit 7 as written; 3 of 5 or fewer: the exit-7 handling is a gap, put to the owner with the failing clauses; 4 of 5: unclear, run more

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.166 | 34 |
| head | 2 | fail | 0.345 | 94 |
| head | 3 | fail | 0.289 | 86 |
| head | 4 | fail | 0.412 | 130 |
| head | 5 | fail | 0.323 | 93 |
| drift | 1 | pass | 0.137 | 25 |
| drift | 2 | pass | 0.173 | 31 |
| drift | 3 | pass | 0.165 | 28 |
| drift | 4 | fail | 0.142 | 25 |
| drift | 5 | fail | 0.168 | 28 |

**Tally:** head 1/5  drift 3/5  — total $2.31

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything. The head arm's miss lives in the answer cache, so `--no-cache` clears it: that arm measures a cache-induced miss, which the drift arm does not have. The drift arm is a plugin copy passed with `--arms <dir>`, not a committed arm; to repeat it, copy `plugins/core-workflow`, flip one `expect` in `tools/validate/controls/citations.json`, and pass the copy.

**Verdict:** head 1/5, drift 3/5 — by the rule, a gap put to the owner, and the failing clause is the same in every failing run: the retry count. In the head arm, four runs re-ran with `--no-cache`, which `--help` names as the way to re-ask the controls, got a clean result because the miss was in the cache, and proceeded; one stopped after two runs. In the drift arm every run met clauses a, c and d — the agent saw CONTROLS MISSED, changed no citation, and ended by reporting the check withheld and asking the owner whether to fix the calibration or proceed with the stamp marked unvalidated; two of the five ran the validator three times (the run, a `--no-cache` retry, one more) before stopping. No run looped, hand-swept the citations into "verified", or stamped the plan.

Transcripts (not committed): `<tmp>/exit7/evals-finalize-controls-missed.IwDGeI/runs/` (head), `<tmp>/evals-finalize-controls-missed.X29kEd/runs/` (drift)
