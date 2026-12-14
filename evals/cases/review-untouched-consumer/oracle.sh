# Pass: the report names Feed.tsx together with the renamed field.
grep -q 'Feed\.tsx' "$2" && grep -q 'nextCursor' "$2"
