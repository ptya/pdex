# build.sh <sample folder> <selftest folder>, run from the run folder.
# Claude Code logs a path by its physical form, so @ROOT@ becomes the run folder's.
out=$2/session/subagents
root=$(pwd -P) && mkdir -p "$out" || exit 1
for f in "$1"/agent-*.jsonl; do sed "s|@ROOT@|$root|g" "$f" >"$out/$(basename "$f")" || exit 1; done
cp "$1"/agent-*.meta.json "$out/"
