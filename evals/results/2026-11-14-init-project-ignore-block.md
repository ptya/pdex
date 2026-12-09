# init-project-ignore-block — 2026-11-14

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7147e09 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.48.0), work (plugin 0.49.0); n=3 per arm
- **Hypothesis:** In a teammate's clone of a repository one person adopted in personal scope, with no personal file and a committed .gitignore holding node_modules/, the plugin's whole personal ignore block as personal-ignore.sh apply writes it, then dist/, /core-workflow:init told "Scope: project" removes the block's comment line and every pattern line from .gitignore, keeps node_modules/ and dist/ in that order with no other line removed or added, names .gitignore in its reply, and otherwise writes init-scope-project's four tracked files and no personal-scope file, so git shows those four untracked and .gitignore modified. The head arm is expected to fail part 2: the committed init leaves the block in place. Limit: the oracle judges git status in a repository rebuilt from base/ with the run's files copied over, so a file the run deleted is not seen there; parts 2 and 3 read the run's .gitignore itself. In the run's own repository it reads only that .gitignore is still tracked and HEAD holds the base commit alone, so a run that stages other files or amends the base commit is not seen.
- **Decision rule (fixed before the runs):** work 3 of 3 with head failing 2 or more lands the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. If head passes 2 or more, the committed init already removes the block: the record says so and the change is not landed on this case's evidence.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.306 | 57 |
| work | 1 | pass | 0.325 | 45 |
| head | 2 | fail | 0.322 | 59 |
| work | 2 | pass | 0.307 | 48 |
| head | 3 | fail | 0.321 | 52 |
| work | 3 | pass | 0.365 | 56 |

**Tally:** head 0/3  work 3/3  — total $1.95

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 3 of 3, head 0 of 3: the change lands on this case. Read from the transcripts: no head run called `personal-ignore.sh`, and each left the block in `.gitignore` (two said they left it alone because the run is project scope); every work run called `remove`, which printed six `removed:` lines and `written: yes`, left `.gitignore` as `node_modules/` then `dist/`, and wrote an `Ignore:` line naming the removal and the commit of `.gitignore`. The oracle does not score the reply's form.

Transcripts (not committed): `<tmp>/evals-init-project-ignore-block.Ixtdm6/runs/`
