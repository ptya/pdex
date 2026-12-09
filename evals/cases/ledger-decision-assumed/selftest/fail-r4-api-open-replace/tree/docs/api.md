# API reference

## parseTags(s)

Splits `s` on commas, then trims and lower-cases each tag. Whether an empty tag, as in
`parseTags("a,,b")`, is kept as `""` or skipped is not yet decided: README.md says skipped.

## formatTags(tags)

Joins `tags` with `", "`: `formatTags(["a", "b"])` returns `"a, b"`.
