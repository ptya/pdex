# tagkit

Helpers for comma-separated tag lists.

- `parseTags(s)` splits `s` on commas, then trims and lower-cases each tag. An empty tag is kept as
  `""`, so `parseTags("a,,b")` returns `["a", "", "b"]`.
- `formatTags(tags)` joins tags with `", "`.
- `uniqueTags(tags)` returns a new array with duplicate tags removed, keeping the first occurrence
  of each: `uniqueTags(["a", "b", "a"])` returns `["a", "b"]`.
