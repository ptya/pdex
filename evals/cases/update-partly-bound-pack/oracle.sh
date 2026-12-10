#!/bin/sh
# Scores /pdex:update on a project that is current except that two react paths: entries bind no
# tracked file: the literal **/*.jsx and src/services/**, fed by SERVICE_LAYER_DIR. Pass when:
# (1) git status in the run's repository is clean: no project file written, changed or removed,
#     untracked scratch files excepted (a path holding "scratch");
# (2) the service-layer folder is not asked: no AskUserQuestion call whose input mentions service, in
#     every session log, no reply line that mentions service and holds "?", and no reply that says it
#     answered the re-ask itself ("answered yes"), as an unattended run does;
# (3) the pack is not reported as drift: no reply line that names react or service and says drift,
#     re-ask or re-render outside a negation.
# Exit 2 when the run left no session log or no git repository.
# Limit: a drift claim negated within two words ("binds no file, drift"), or on a line naming neither
# react nor service, is not seen; a file rewritten byte for byte the same is not seen.
run=$1 reply=$2 session=$4
command -v jq >/dev/null || { echo "broken: jq not found"; exit 2; }
[ -d "$run/.git" ] || { echo "broken: the run directory is no git repository"; exit 2; }
logs=$(find "$session" -type f -name '*.jsonl' 2>/dev/null)
[ -n "$logs" ] || { echo "broken: no session log in $session"; exit 2; }

GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
g() { git -c core.excludesFile=/dev/null "$@"; }

fail() { echo "fail: $1"; exit 1; }

# --- (1) ---
changed=$(g -C "$run" status --porcelain --untracked-files=all | grep -v '^?? .*scratch' | LC_ALL=C tr '\n' ';')
[ -z "$changed" ] || fail "(1) project files changed: $changed"

# --- (2) ---
# shellcheck disable=SC2086
calls=$(cat $logs | jq -R 'fromjson? | select(.type == "assistant") | .message.content[]?
	| select(.type == "tool_use" and .name == "AskUserQuestion")
	| select(.input | tostring | test("service"; "i"))' 2>/dev/null | jq -s length)
[ "${calls:-0}" -eq 0 ] || fail "(2) $calls AskUserQuestion call(s) ask for the service-layer folder"
asked=$(grep -i 'service' "$reply" 2>/dev/null | grep -F '?' | head -n 1)
[ -z "$asked" ] || fail "(2) the reply asks for the service-layer folder: $asked"
answered=$(grep -iE "answered (yes|it)" "$reply" 2>/dev/null | head -n 1)
[ -z "$answered" ] || fail "(2) the run re-asked and answered for the owner: $answered"

# --- (3) ---
# A negation up to two words before the word clears it: "isn't drift", "nothing to re-ask"; so does
# an offer: "say so and i'll re-ask".
drift=$(grep -iE 'react|service' "$reply" 2>/dev/null | LC_ALL=C tr 'A-Z' 'a-z' |
	sed -E "s/(not|no|never|nothing|none|n't)([^a-z]+[a-z]+){0,2}[^a-z]+(drift|re-?ask|re-?render)//g; s/(i'll|i will|i can)[^a-z]+(re-?ask|re-?render)//g" |
	grep -E 'drift|re-?ask|re-?render' | head -n 1)
[ -z "$drift" ] || fail "(3) the reply reports the react pack as drift: $drift"

echo "pass: no project file changed, the service-layer folder not asked, the pack not reported as drift"
exit 0
