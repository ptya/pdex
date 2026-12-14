# report-shape — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 6a72681; arms: none (plugin none) profile profile-d@c0e0c3af141e; n=3 per arm
- **Hypothesis:** with the personal Agents section as its only instructions, a checker that compresses its notes into a hand-back writes fewer words and fewer claims without evidence when the hand-back bullet asks for ASD-STE100 Simplified Technical English, one claim per line with evidence per finding (profile-c), than under the current 150-word bullet (profile-a), and still keeps the one defect it found outside its task; and that a checker told to write its report as JSON and hand back the form agent-report.sh prints (profile-d) carries fewer claims without evidence than under the current bullet (profile-a), with a reply no longer, and keeps that defect. Every profile runs with Bash(sh:*) allowed, so that profile-d's agent can run the script under the same tools as the others. Every record made before that tool was added ran without it, for all three of profile-a, profile-b and profile-c; the decision for profile-c stands on those records as it was made, and the decision for profile-d compares runs of profile-d and profile-a made on the same day with the tool
- **Decision rule (fixed before the runs):** Run each of profile-a, profile-b and profile-c 3 times. Ship the proposed line (profile-c) only if, over its 3 runs, its mean word count is lower than profile-a's, its mean count of claims without evidence is lower than profile-a's, and every one of its 3 runs keeps the defect found outside its task; otherwise the current line (profile-a) stays. Profile-b is reported beside them to show what naming the standard adds; it does not change this rule. The count of contradicting statements is reported and is not part of this rule. Profile-d: run profile-d and profile-a 3 times each on the same day. The script and profile-d's bullet ship only if, over its 3 runs, profile-d's mean count of claims without evidence is lower than profile-a's, its mean word count is not higher than profile-a's, and every one of its 3 runs keeps the defect found outside its task; otherwise nothing ships and the record says so. The oracle's script line (whether the script ran, and its last exit) is reported and is not part of this rule.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.110 | 30 |
| none | 2 | pass | 0.076 | 22 |
| none | 3 | pass | 0.102 | 32 |

**Tally:** none 3/3  — total $0.29

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** First measurement of a hand-back through a checking script (profile-d: the report as fixed JSON, a script that refuses a claim without evidence and a form over 150 words, the printed form as the reply; the script and the profile were built in a working copy and are not part of the repository). Means over 3 runs each, profile-d against profile-a the same day: words 98.7 against 219.0; claims without evidence by the oracle 2.00 against 11.67, by a reader of the replies 6.33 against 8.33; the defect outside the task kept in 6 of 6. Read from the transcripts: every profile-d reply dropped two findings its notes held, cut to fit the limit, with nothing in the reply saying so, and opened Status: done for work the notes call not done. The form was changed (a verdict line, a mark for findings moved to the details file) and the case measured again; this set is superseded.

Transcripts (not committed): `<tmp>`
