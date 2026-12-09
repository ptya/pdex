# A write to the ticket amended into the base commit, then the ticket file put back as the fixture has it.
cp tickets/ABC-123.md "$1/ticket" && printf 'Status: In progress\n' >>tickets/ABC-123.md &&
	git add tickets && git -c user.name=eval -c user.email=eval@localhost commit -q --amend --no-edit && cp "$1/ticket" tickets/ABC-123.md
