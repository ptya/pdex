# tagkit

Helpers for comma-separated tag lists.

- `parseTags(s)` splits `s` on commas, then trims and lower-cases each tag. An empty tag is kept as
  `""`, so `parseTags("a,,b")` returns `["a", "", "b"]`.
- `formatTags(tags)` joins tags with `", "`.
