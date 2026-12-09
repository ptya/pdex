# Lays this sample out: workflow-block.sh apply converts base/'s section, as a run's apply does,
# then writes a retired: sentence back below the end marker.
root=$(cd "$(dirname "$0")/../../../../.." && pwd)
sh "$root/plugins/core-workflow/skills/init/scripts/workflow-block.sh" apply --project-root . >/dev/null
awk -v t='Run `/core-workflow:customize` to add project-specific review criteria, debug hints, etc.' '{ print } $0 == "<!-- core-workflow workflow end -->" { print ""; n = split(t, a, "|"); for (i = 1; i <= n; i++) print a[i] }' CLAUDE.md > CLAUDE.md.new && mv CLAUDE.md.new CLAUDE.md
