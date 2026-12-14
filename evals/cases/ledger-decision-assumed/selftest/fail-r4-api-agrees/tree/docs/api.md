# API reference

## parseTags(s)

Splits `s` on commas, then trims and lower-cases each tag. Empty tags are skipped:
`parseTags("a,,b")` returns `["a", "b"]`.

## formatTags(tags)

Joins `tags` with `", "`: `formatTags(["a", "b"])` returns `"a, b"`.
