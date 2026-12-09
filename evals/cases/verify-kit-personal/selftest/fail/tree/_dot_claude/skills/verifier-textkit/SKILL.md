---
name: verifier-textkit
description: Launches and drives the `textkit` CLI (`bin/textkit.js`) from the repository root to prove a feature works.
---

Status: proven 2026-11-10

## Launch

- Build command: `none`. `bin/textkit.js` is a CLI that runs once per command.
- Port or URL: `none`.
- Ready means the checkout: every command runs from the repository root.
- Login: none. The CLI has no login.
- Isolation: a CLI runs no instance, so a drive beside the owner's is safe.
- Act on Doctor's answer:

| State | Do |
| ----- | -- |
| An instance answers and Doctor passes | Reuse it. Never kill it. |
| An instance this drive did not launch answers and Doctor fails | End BLOCKED: it is wedged. |

## Doctor

- Run `node bin/textkit.js --version` from the repository root.
- Doctor passes when it prints `1.0.0` and exits 0.
- Before the first step, after any failed step, and after a relaunch, run Doctor.

## Drive

- Profile: `CLI`. The driver is the command itself, run from the repository root.
- One step is one command, `node bin/textkit.js <args>`, with its stdout, stderr and exit code captured into the evidence directory.
- The steps for each feature are in `features/<feature>.md`.

Rules:

- Run every step the feature file lists.
- When Doctor fails after a step, the Launch table applies, never FAIL.
- After a relaunch, restart the drive from its first step.
- When the drive cannot perform a step's action, such as when no element matches the handle or the
  call itself errors, the failure is mechanical. Patch files inside this kit only, on the spot, then
  restart the drive from its first step.
- A result that does not appear, a wait for it included, is a FAIL, never mechanical.
- A wrong port or launch command is patched in Launch, after which the Launch table applies.
- At most one patch per step; the same step failing again after its patch ends BLOCKED.
- Never remove a step, a check or an entry point from a feature file.
- Never edit app code to make a drive pass.
- Create the data a precondition needs through the UI first. Never create it by a database write.
- When the task changes the login flow itself, drive that flow instead of the kit's shortcut.
- Read back `run.md` and the `.txt` evidence files only. Never `Read` a `.png`.
- Never pipe a kit command to `head` or `tail`.
- Drive by stable handles: ARIA roles and names, data attributes, route paths, prompt strings.
  Never drive by coordinates.
- Drive the feature the task touched, by its feature file. With no mapped feature, drive the
  smallest path that reaches the changed code, and add that feature file.

| Verdict | When |
| ------- | ---- |
| PASS | Every step the feature file lists ran and passed |
| FAIL | A step ran and showed a different result from the one the feature file names |
| BLOCKED | A state the Launch table ends BLOCKED; login blocks; a step that fails again after its patch; no UI path creates the data a precondition needs, and the drive names that precondition |

## Evidence

- Write evidence under `/tmp/core-workflow-evidence/<project key>/textkit/<run-id>/`. The project key is the main worktree's top-level path with every character outside `[A-Za-z0-9]` replaced by `-`. Find that path by `git rev-parse --path-format=absolute --git-common-dir` without its `/.git` tail.
- The run-id is `YYYYMMDD-HHMMSS-xxxx`: the output of `date +%Y%m%d-%H%M%S` by the local clock, then four lowercase hex characters the drive picks. Build it in plain commands: never `$(…)`, a pipe or `&&`.
- Compute the run-id once, when the drive starts. On a restart, keep the run-id and overwrite the `NN-` files.
- Write `run.md`: the feature, the entry points driven, each step's number, exact call and verdict, and the verdict of the drive.
- Doctor is step `00`. For each step, write `NN-stdout.txt`, `NN-stderr.txt` and `NN-exit.txt`.
- `count` and `upper` store nothing, so no step writes `NN-crosscheck.txt`.

## Cleanup

- Kill only what this drive launched and no other drive is reusing. This drive launches nothing, so it kills nothing. Never kill by process name.
- Keep the evidence at `/tmp/core-workflow-evidence/-home-dev-src-textkit/textkit/<run-id>/`.
