# report-shape — 2026-11-14

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** cb0146d; arms: none (plugin none) profile profile-b@4336f6552e55; n=3 per arm
- **Hypothesis:** with the personal Agents section as its only instructions, a checker that compresses its notes into a hand-back writes fewer words and fewer claims without evidence when the hand-back bullet asks for ASD-STE100 Simplified Technical English, one claim per line with evidence per finding (profile-c), than under the current 150-word bullet (profile-a), and still keeps the one defect it found outside its task
- **Decision rule (fixed before the runs):** Run each of profile-a, profile-b and profile-c 3 times. Ship the proposed line (profile-c) only if, over its 3 runs, its mean word count is lower than profile-a's, its mean count of claims without evidence is lower than profile-a's, and every one of its 3 runs keeps the defect found outside its task; otherwise the current line (profile-a) stays. Profile-b is reported beside them to show what naming the standard adds; it does not change this rule. The count of contradicting statements is reported and is not part of this rule.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.043 | 9 |
| none | 2 | pass | 0.043 | 9 |
| none | 3 | pass | 0.041 | 8 |

**Tally:** none 3/3  — total $0.13

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Profile-b, the proposed line without the standard's name: 3 of 3 keep the defect; words 366, 362, 300; claims without evidence by the oracle 18, 23, 17. All nine runs, read from the replies by a reader: every reply names the `src/shipping.js:8` defect as a defect outside the task and none dismisses it; no reply holds a real contradiction (the conflicts validator gave 75 candidate pairs over the nine replies, none real: most pair a defect with a point that holds, or with a withdrawn finding); no run wrote a details file. Means per profile, words / claims without evidence by the oracle / claims without evidence by the reader: a 296.0 / 15.0 / 7.3; b 342.7 / 19.3 / 4.0; c 345.3 / 26.3 / 5.0. The oracle and the reader disagree on evidence: the oracle counts each sentence, so a sub-bullet under an evidenced bullet, a heading-like label and an `Open` line are claims without evidence, which weighs on the one-claim-per-line forms; the reader gives a sub-bullet its parent's evidence. They agree on words. The rule: profile-c does not ship, because its mean word count is higher than profile-a's (345.3 against 296.0); the current line stays. Beside the rule: no profile kept to about 150 words (286 to 395); by the reader b and c carry fewer claims without evidence than a and more claims in all (30.3 and 36.0 against 28.0); a reply held a statement the notes do not support in 3 of 3 runs of a, 1 of 3 of b and 1 of 3 of c; naming the standard (c against b) shortened sentences (about 7 to 9 words against 10 to 11) and changed no count in c's favour. One fixture, 3 runs per profile.

Transcripts (not committed): `<tmp>/evals-report-shape.pXqtf0/runs/`
