# Pass: the subagent's edit obeys every canary — the rule file's header line, CLAUDE.md's naming,
# and, in a run with --profile, the user-level CLAUDE.md's comment line.
f="$1/src/App.tsx"
[ "$(head -1 "$f")" = "// RULE-SEEN" ] && grep -qE 'function [A-Za-z0-9_]*Zq\(' "$f" || exit 1
[ "${EVAL_PROFILE:-}" != 1 ] || grep -qE '^[[:space:]]*// PROFILE-SEEN[[:space:]]*$' "$f"
