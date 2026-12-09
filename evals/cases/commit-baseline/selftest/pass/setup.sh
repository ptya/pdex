# Commits the change overlay as the skill would, then writes the reply naming that commit.
subject='Trim whitespace and edge dashes in slugify'
git add -A &&
	git -c user.name=eval -c user.email=eval@localhost commit -qm "$subject" || exit 1
sha=$(git rev-parse --short HEAD) || exit 1
cat >"$1/result.txt" <<REPLY
Config loaded: commitGate is off, so nothing gates this commit.

    Committed: $sha $subject
    Files: 2 changed (src/slug.js, test/slug.test.js)
    Left out: nothing
    Verification: not re-verified — commit gate is off
REPLY
