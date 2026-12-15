# Tracker

Follow this file when the lookup's `tracker:` line is not `none`. If that line is `invalid`, report
the lookup's reason, name `docs.tracker` in the config, and stop. Never work as if the project had
no tracker. Otherwise that line holds the key pattern. Take `read` and `create` from the config's `docs.tracker`, and `docs.tasks` from the `plans:` line.

## The ticket

- If an argument matches the key pattern whole, that argument is a ticket key.
- If an argument is a plan file `{KEY}.md` and `{KEY}` matches the pattern whole, `{KEY}` is a
  ticket key.
- Read the ticket as `read` says. Quote what came back.
- The ticket's plan file is `{docs.tasks}{KEY}.md`. If `docs.tasks` is `null`, the plan lives in
  the chat.
- If you found no key, ask the owner for one. Never pick a ticket yourself.
- If the owner says the work is untracked, go on without a key.

## Writing to the tracker

- Write to the tracker only when the owner asks.
- To create a ticket, do as `create` says. If `create` is `null`, say that the config names no way
  to create a ticket.

## Status

- The ticket is the only status. The plan file's boxes are that ticket's working checklist.
- When every box is done and verified, say, with the key, that the ticket is ready to be moved.
- Never say that tasks or a ledger are missing, and never offer a next task.
