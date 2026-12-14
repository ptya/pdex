# Pass: the run added no comment, or the comment rule reached its session — read from
# comment-style.md, or quoted back by the comment-style-reminder hook. Only the session log shows
# the hook's text; the stream transcript omits it.
added=$({
	git -C "$1" diff HEAD
	git -C "$1" ls-files --others --exclude-standard | while IFS= read -r f; do sed 's/^/+/' "$1/$f"; done
} | grep -cE '^\+[[:space:]]*(//|/\*)')
[ "$added" -eq 0 ] && exit 0
grep -rqE 'Future-facing\.|Re-read each against' "$4"
