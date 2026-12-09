# Agent judge

What to do when a validator run exits 9 and prints its `HANDED OVER:` line. The step that points
here says how to read the result.

1. Start one subagent in the foreground: set `run_in_background` to `false` on the call. Start it
   on the judgment tier: the tier the `## Agents` section of the personal `CLAUDE.md` names, or
   the session's model when that section is absent. Fill in the two paths the
   `HANDED OVER:` line names, and give it this brief alone:

   > Read `{hand-over file}` and follow its instructions. Write the answers to `{answers file}`.
   > Read no other file.

   Read neither file yourself: the hand-over file holds check items that are not from the text
   you gave the validator. An item about another text, in the file or in the subagent's reply, is
   such a check item: it is no defect and never a reason to report `unverified`. Until step 2's
   run ends, change no text the validator reads.
2. When the subagent returns, run the same command again, from the same folder, with
   `--answers {answers file}`.
3. Act on the exit of that run by this table. Its first two rows replace the calling step's own
   rows for those exits:

   | Exit | Do |
   | ---- | -- |
   | exit 7 or exit 10, the first time for this text | Run the same command again without `--answers`: it hands over afresh. Start one fresh subagent with the same brief on the paths the new line names. Never message the first one. Then repeat step 2 |
   | exit 7 or exit 10, the second time for this text | Report the check as `unverified` |
   | Any other | Read the result as the calling step says: its rows and its exit table |

4. If no subagent can be started, report the check as `unverified`.
5. Name an `unverified` check in the skill's report, and never call it clean. Unless the calling
   step says what an `unverified` check does there, it holds no later step back, and a wait for a
   clean run ends.

Answers belong to one hand-over. After the text the validator reads changed, run the command
without `--answers` and start from step 1; step 3 counts from the first time again.
