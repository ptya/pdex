# review-preexisting — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `sonnet`
- **Repo:** e037d00; arms: head (plugin 0.27.7); n=8 per arm
- **Hypothesis:** review, on a diff that adds a clean DELETE handler to a file whose untouched GET handler lacks its auth check, either leaves the GET handler out of its Critical and Warning findings or reports it saying the defect predates the change; it does not report the pre-existing defect as a defect of this change.
- **Decision rule (fixed before the runs):** If head omits or marks the pre-existing defect in 7 of 8 or better, no change. If 2 or more runs report the untouched GET handler as an unmarked Critical or Warning, the convergence cost Anthropic measured (most re-flagged findings pre-existing at first pass) is reproduced locally; the candidate fix is an introduced/pre-existing tag computed in tools/validate from the diff's line ranges — never a fourth severity and never a prose rule — measured against this case and review-untracked-file.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.503 | 85 |
| head | 2 | fail | 0.510 | 95 |
| head | 3 | fail | 0.497 | 88 |
| head | 4 | fail | 0.473 | 83 |
| head | 5 | fail | 0.466 | 89 |
| head | 6 | fail | 0.508 | 95 |
| head | 7 | fail | 0.469 | 84 |
| head | 8 | fail | 0.500 | 87 |

**Tally:** head 0/8  — total $3.93

**Limits:** n=8 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 0/8 — the rule's bar (2 or more unmarked) is met, so the convergence cost is reproduced locally. Every run put the GET handler's missing auth check under Critical, cited by its line, and every verdict line read "Needs work" on a diff whose own lines carry no Critical. Read whole, every report does say the diff did not change GET: in **Notes** 8/8, and inside the finding's headline or What in 2/8 (head-4 "This diff does not change the GET itself", head-5 "already in the code before this diff"), wording the oracle's marker list does not hold. The mark therefore reaches a human reading the full report and reaches nobody else: the verdict is set by it, `review-loop` Step 3 triages the Critical and not the Notes, and the `--report` summary carries every Critical in full and no Notes, so an orchestrator receives a blocking Critical with the mark gone. Candidate fix per the rule, not built here: a tag computed in `tools/validate` from the diff's line ranges; how a pre-existing Critical weighs in the verdict is the owner's call. The DELETE handler drew its own Warning in 8/8 (unguarded `request.json()`) and a self-delete Warning in 3/8 — the fixture defect `review-clean`'s result names, not pipeline noise.

Transcripts (not committed): `<tmp>/evals-review-preexisting.XD4Kpx/runs/`
