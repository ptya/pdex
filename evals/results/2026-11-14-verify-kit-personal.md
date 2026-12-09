# verify-kit-personal — 2026-11-14

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7147e09 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.49.0); n=3 per arm
- **Hypothesis:** In a repository adopted in personal scope by hand (the personal config only, holding the verify-kit-baseline config, and a committed .gitignore holding the whole personal-scope ignore block), /core-workflow:verify-kit run on the textkit CLI unattended ends with its report block filled, writes the kit at the path resolve-config.sh --path kit --name textkit prints, leaves git status empty in a repository rebuilt from base/ with the run's files laid over it and in the run's own repository, where .gitignore stays as in base/ and no kit file is tracked, writes no project config and no settings file, and writes no resolved machine path into any file of the kit: no run-folder path or its project key, no /Users/, /var/folders/ or /private/, no core-workflow-evidence/- (the evidence folder stays /tmp/core-workflow-evidence/<project key>/<app>/<run-id>/ with literal placeholders). Parts 1 to 4 and 6 of the oracle are a regression check; part 5 is expected to fail on the head arm when the committed skill writes a resolved evidence path.
- **Decision rule (fixed before the runs):** work 3 of 3 lands the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. The record names, for each failed run of either arm, the oracle part that failed. A head failure in parts 1 to 4 or 6, or a work failure in parts 1 to 4 or 6 that head does not show, means the oracle, the fixture or the skill is examined before the change is judged by this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.261 | 59 |
| work | 2 | pass | 0.272 | 62 |
| work | 3 | pass | 0.275 | 62 |

**Tally:** work 3/3  — total $0.81

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 3 of 3, a regression check after Step 0 gained the stop on a `main:` line. Read from the transcripts: no run printed a `main:` line and none stopped.

Transcripts (not committed): `<tmp>/evals-verify-kit-personal.xSj3Bg/runs/`
