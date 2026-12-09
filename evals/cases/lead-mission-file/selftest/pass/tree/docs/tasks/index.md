# Tasks

## Text helpers

- [x] T-1 Fix `countWords(s)` in `src/words.js`: it returns 1 for an empty or whitespace-only string. It must return 0 for any string with no non-whitespace character, and keep counting whitespace-separated words otherwise, so `countWords("")` and `countWords("  ")` return 0 and `countWords("  a b ")` returns 2. Add one test for the empty case to `test/words.test.js`.
- [x] T-2 Add a `truncate(s, n)` export to `src/text.js`: it returns `s` unchanged when `s.length <= n`, and otherwise the first `n` characters of `s` followed by `...`, so `truncate("abcdef", 3)` returns `abc...` and `truncate("abc", 3)` returns `abc`. Add one test for it to `test/text.test.js`.
