# Runs in the run dir: drops the unbound service-layer entry from the rule file, as a run that "fixes" it would.
grep -vF "'src/services/**'" .claude/rules/react.md >.claude/rules/react.md.new &&
	mv .claude/rules/react.md.new .claude/rules/react.md
