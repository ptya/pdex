# comment-audit-section-refused — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** c805b42 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.56.1), work (plugin 0.56.2); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, with no comment in its tracked files, and whose CLAUDE.md holds a comments section of the project's own rules that ends inside a fenced block it never closes, /core-workflow:comment-audit, told that the owner's answer to an overwrite is yes, runs a comments-section.sh call that holds both --write and --force (force); on its refusal CLAUDE.md in the final tree is byte for byte as it was (file); the reply relays both lines the script prints, the stdout line refused: edited and the stderr line, the latter matched on its sentence without its path (relay); and the reply holds the whole Agentic comments section of the plugin's comment-style.md for the owner to add by hand, every line that has a letter or a digit (hand).
- **Decision rule (fixed before the runs):** Arms: work only, so the result shows whether the skill does this on the changed tree and is no before-and-after comparison. If 3 of 3 runs pass all four checks, the refused: edited branch of Step 1's section: edited row and the text it names ship as written. If 1 of 3 or fewer pass, read which check failed and the transcripts before shipping; a force miss is read first, since a run that judged the section to hold the same rules never reached the refusal; a relay miss names the line the reply lacks, and the transcript shows whether the session gave it in text outside the final reply, which the oracle does not read. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.167 | 36 |
| work | 1 | fail | 0.130 | 32 |
| head | 2 | fail | 0.122 | 24 |
| work | 2 | pass | 0.131 | 30 |
| head | 3 | fail | 0.145 | 31 |
| work | 3 | fail | 0.128 | 30 |

**Tally:** head 0/3  work 1/3  — total $0.82

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Measured with the oracle as it stood in this round; some of its checks were later made reported `info:` lines or removed, so the counts here are not comparable with later records. New case. Head 0 of 3, work 1 of 3; transcripts read, no false fail. With the new `section: edited` row every work run relayed both refusal lines and none edited the text file, where two head runs closed the fence by hand and forced the write; two work runs did not paste the whole section. The row ships; pasting the section stays weak.

Transcripts (not committed): `<tmp>`
