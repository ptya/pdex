# Comments interview

Read by `init` Step 5 to ask the comment mode. `config-schema.md`'s `comments` paragraph, in
this folder, gives the field's shape. If the config records `comments`, offer
each recorded value as the default answer.

1. `comments.style`: ask which rule comments in code follow. Offer two answers:
   - `default`: the `## Comments` section of `../../review/references/comment-style.md`.
   - `agentic`: its `## Agentic comments` section. Each comment is then a one-line reason, a
     one-line doc comment over an export of a public entry point, or a directive.
2. `comments.publicEntries`: if the answer is `agentic`, ask which files are public entry points,
   as globs relative to the project root. `**` crosses folders; `**/` first or after `/` also
   matches no folder; `*` stays in one. None is a valid answer: write `[]`. For `default`, keep a
   recorded list, or write `[]`.

Write both answers as one `comments` object of exactly these two keys, replacing the recorded one. If a glob is empty or holds a line break, ask the
owner for it again on one line.

If the answer is `agentic` and the project root holds an `eslint.config.*` file, tell the owner
once that `/core-workflow:help` sets up the plugin's ESLint rule.
