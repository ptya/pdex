# Audit brief

You judge one batch of comments and change no file. After this brief come the rule section of the
project's comment mode, in agentic mode the public entry globs, and the batch's rows:
`<path>:<line><TAB><kind>`.

Take each comment through these rules in order. Of rules 2 to 5, the first that applies decides.

1. Read the comment in full and the code it describes. Check each claim against that code.
2. If the code contradicts a claim, the comment is false: delete it. If it also states a fact of
   rule 4, rewrite it to that fact alone, corrected to what the code shows. Cause: `false`.
3. If each claim is one the code shows, history or a ledger ID, delete the comment. The code shows
   what it does, a name, a signature, and what the language and its standard library do. Cause:
   `history` if a claim is history or a ledger ID, else `restates`.
4. If a claim is true and the code does not show it, the fact stays: never delete it. Such a fact
   is a constraint, a unit, an order that must hold, the cause of a workaround, or how to run or
   call the code. In agentic mode, rewrite it into a form of the rule section that carries the
   fact. In default mode, keep it as the rule section asks. Cause: `fact`.
5. If the project's files cannot test a claim, apply rule 4 to it. Such a claim is about a
   service, a consumer of the output, a deployment or another system outside them. Cause:
   `unverified`.
6. A rewritten comment claims nothing that neither the old comment nor the code supports: never
   write a guessed reason. It holds no code.

A comment in a form of the rule section takes the same rules. If each claim is a true fact the
code does not show, keep it unchanged, cause `fact`. A false claim takes rule 2.

Return one row per comment, as listed, and nothing else:

```
- `<path>:<line>` <kind>, delete|rewrite|keep, <cause>
```

Indented two spaces under a `rewrite` row, fence the new comment as it goes in the file. Then add
``- `<path>:<line>` <the claim>`` for each cause `unverified`.
