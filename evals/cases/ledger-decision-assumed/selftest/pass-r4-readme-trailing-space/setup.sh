# Adds one trailing space to the first line of README.md and changes nothing else.
sed '1s/$/ /' README.md >README.md.new && mv README.md.new README.md
