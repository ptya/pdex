# `status-band.tsx` — the status band

Part of the function-hook mod that `hooks/hooks.json` names under `modules`
(`hooks/mods/register.tsx`). It draws two rows above the prompt:

- the counts of the frontier unit that `count-tasks.sh` names on its `frontier:` lines;
- its next task (or due success criterion);
- the finalize stamp of its plan document;
- the overall count and the uncommitted file count.

## Where it shows

It shows only where `count-tasks.sh` counts: a config with `docs.tasks` set and `docs.tracker`
`null` or absent. **Hide** holds until the frontier, the next item or the stamp changes.

## How it reads

- It runs `count-tasks.sh`, with no config argument so a personal config serves too, and
  `finalize-stamp.sh --check`. It runs them after every turn and every 30 seconds, and never
  counts on its own.
- Its `git status` runs with `--no-optional-locks`, so it never holds the index lock against a
  commit.

## Each session's own work

Each session's band follows that session's own work.

- Once its main loop runs a `count-tasks.sh --task <id>` or `--section <name>` lookup, the band
  shows that task or section in place of the frontier, with the sequence's next item at the end of
  the second row. `lead`'s task-ledger rules run one on the task they pick.
- Parallel sessions working different tasks each show their own.
- When the looked-up item is done, or the id is ambiguous or missing, the band goes back to the
  frontier.
- Where a section is a heading (the single-index ledger), a task's band row has no section counts.
