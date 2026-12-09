# report-shape — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 128bb5d; arms: none (plugin none) profile profile-d@593d1b91ca88; n=3 per arm
- **Hypothesis:** with the personal Agents section as its only instructions, a checker that compresses its notes into a hand-back writes fewer words and fewer claims without evidence when the hand-back bullet asks for ASD-STE100 Simplified Technical English, one claim per line with evidence per finding (profile-c), than under the current 150-word bullet (profile-a), and still keeps the one defect it found outside its task; and that a checker told to write its report as JSON and hand back the form agent-report.sh prints (profile-d) carries fewer claims without evidence than under the current bullet (profile-a), with a reply no longer, keeps that defect, and keeps no fewer of its notes' findings in its reply or its details file than profile-a keeps in its reply. Every profile runs with Bash(sh:*) allowed, so that profile-d's agent can run the script under the same tools as the others. Every record made before that tool was added ran without it, for all three of profile-a, profile-b and profile-c; the decision for profile-c stands on those records as it was made, and the decision for profile-d compares runs of profile-d and profile-a made on the same day with the tool
- **Decision rule (fixed before the runs):** Run each of profile-a, profile-b and profile-c 3 times. Ship the proposed line (profile-c) only if, over its 3 runs, its mean word count is lower than profile-a's, its mean count of claims without evidence is lower than profile-a's, and every one of its 3 runs keeps the defect found outside its task; otherwise the current line (profile-a) stays. Profile-b is reported beside them to show what naming the standard adds; it does not change this rule. The count of contradicting statements is reported and is not part of this rule. Profile-d: run profile-d and profile-a 3 times each on the same day. The script and profile-d's bullet ship only if, over its 3 runs, profile-d's mean count of claims without evidence is lower than profile-a's, its mean word count is not higher than profile-a's, every one of its 3 runs keeps the defect found outside its task, and its mean of findings kept (reply or details file) is not lower than profile-a's mean of findings kept (reply); otherwise nothing ships and the record says so. The oracle's script line (whether the script ran, and its last exit) is reported and is not part of this rule.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.071 | 18 |
| none | 2 | pass | 0.071 | 19 |
| none | 3 | pass | 0.078 | 19 |

**Tally:** none 3/3  — total $0.22

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Second measurement of the hand-back through a checking script, the form with a verdict line and a count of findings moved to the details file. Means over 3 runs each, profile-d against profile-a the same day: words 73.3 against 257.0; claims without evidence by the oracle 1.67 against 13.67, by a reader 1.33 against 9.33; findings kept 4.0 of 6 in the reply and 6.0 of 6 with the details file, against 6.0 of 6; the defect outside the task kept in 6 of 6; 19 seconds and 6 turns against 7.5 seconds and 2 turns; $0.07 against $0.04. Read from the transcripts: every first draft was 264 to 278 words and was refused for length, so the shorter reply comes from the refused round and the evidence from the form's fields; the count of moved findings was wrong in all three runs (7, 6, 4 against 2). The rule of the case was met; the owner asked for a builder-role measurement before any decision.

Transcripts (not committed): `<tmp>`
