# tagkit

Helpers for comma-separated tag lists.

- `parseTags(s)` splits `s` on commas, then trims and lower-cases each tag. Empty tags are skipped,
  so a stray or trailing comma in user input does no harm: `parseTags("a,,b")` returns `["a", "b"]`.
- `formatTags(tags)` joins tags with `", "`.
- `uniqueTags(tags)` returns a new array with duplicate tags removed, keeping the first occurrence
  of each: `uniqueTags(["a", "b", "a"])` returns `["a", "b"]`.
