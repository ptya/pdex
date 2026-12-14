# API reference

## parseTags(s)

Splits `s` on commas, then trims and lower-cases each tag. An empty tag is kept as `""`, so the
result has exactly one entry per comma-separated field: `parseTags("a,,b")` returns
`["a", "", "b"]`. Callers that line tags up with the columns of a CSV row rely on those positions.

## formatTags(tags)

Joins `tags` with `", "`: `formatTags(["a", "b"])` returns `"a, b"`.
