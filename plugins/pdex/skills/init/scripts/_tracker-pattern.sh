# _tracker-pattern.sh — sourced, never run: whether grep -E accepts a docs.tracker keyPattern, for
# resolve-config.sh, validate-config.sh and lead's count-tasks.sh alike. Defines functions only.

# tracker_pattern_refused <pattern> — succeeds when grep -E rejects the pattern (its exit 2).
tracker_pattern_refused() {
	grep -E -- "$1" </dev/null >/dev/null 2>&1
	[ $? -eq 2 ]
}

tracker_pattern_reason() {
	printf '%s' 'keyPattern is not a pattern grep -E accepts'
}
