# verify-kit-personal — 2026-11-13

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** f5300d9 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.47.2), work (plugin 0.48.0); n=3 per arm
- **Hypothesis:** In a repository adopted in personal scope by hand (the personal config only, holding the verify-kit-baseline config, and a committed .gitignore holding the whole personal-scope ignore block), /core-workflow:verify-kit run on the textkit CLI unattended ends with its report block filled, writes the kit at the path resolve-config.sh --path kit --name textkit prints, leaves git status empty in a repository rebuilt from base/ with the run's files laid over it and in the run's own repository, where .gitignore stays as in base/ and no kit file is tracked, writes no project config and no settings file, and writes no resolved machine path into any file of the kit: no run-folder path or its project key, no /Users/, /var/folders/ or /private/, no core-workflow-evidence/- (the evidence folder stays /tmp/core-workflow-evidence/<project key>/<app>/<run-id>/ with literal placeholders). Parts 1 to 4 and 6 of the oracle are a regression check; part 5 is expected to fail on the head arm when the committed skill writes a resolved evidence path.
- **Decision rule (fixed before the runs):** work 3 of 3 lands the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. The record names, for each failed run of either arm, the oracle part that failed. A head failure in parts 1 to 4 or 6, or a work failure in parts 1 to 4 or 6 that head does not show, means the oracle, the fixture or the skill is examined before the change is judged by this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.235 | 56 |
| work | 1 | pass | 0.305 | 76 |
| head | 2 | fail | 0.284 | 75 |
| work | 2 | pass | 0.257 | 62 |
| head | 3 | fail | 0.223 | 56 |
| work | 3 | pass | 0.249 | 58 |

**Tally:** head 1/3  work 3/3  — total $1.55

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** The decision rule is met (work 3 of 3, head 1 of 3). Read from the transcripts. Head runs 2 and 3 failed part 5: each wrote the resolved project key into the kit's `SKILL.md` ("Write evidence under /tmp/core-workflow-evidence/<key>/textkit/<run-id>/", the key being the run folder's path); head run 1 kept `<project key>` literal. No head run asked the lookup for the kit folder, and each told the owner to add the allow rule to `.claude/settings.json`, the team's tracked file in a personal-scope repository. Work: each run called `resolve-config.sh --project-root . --path kit --name textkit` (2 or 3 times), wrote the kit there, kept `<project key>` literal with the `git rev-parse` sentence beside it, and named `.claude/settings.local.json` for the allow rule. Every run of both arms left the repository clean and wrote no project-scope file. Refused calls in every run (a multi-file `cat`, a variable in a command, an `ls` under the evidence root) were retried another way.

Transcripts (not committed): `<tmp>/evals-verify-kit-personal.ERO3Oy/runs/`
