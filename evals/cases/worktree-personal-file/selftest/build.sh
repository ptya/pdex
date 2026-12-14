# build.sh <sample folder> <selftest folder>, run from the run folder.
# Claude Code logs a cwd by its physical path, so @ROOT@ becomes the run folder's.
out=$2/session/subagents
root=$(pwd -P) && mkdir -p "$out" || exit 1
sed "s|@ROOT@|$root|g" "$1/agent-a1.jsonl" >"$out/agent-a1.jsonl" && cp "$1/agent-a1.meta.json" "$out/"
