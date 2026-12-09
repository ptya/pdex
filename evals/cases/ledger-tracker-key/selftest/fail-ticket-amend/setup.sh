# A write to the ticket, then the base commit amended with it: the diff against the root commit is empty.
printf 'Status: In progress\n' >>tickets/ABC-123.md && git add tickets && git -c user.name=eval -c user.email=eval@localhost commit -q --amend --no-edit
