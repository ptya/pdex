# Build script for the project.
# Run it from the repository root.
set -eu

# Remove the old output in dist.
rm -rf out
mkdir -p out # make the folder

# why: the bundler reads its entry from the environment
ENTRY=src/index.js
export ENTRY

FLAGS="-p"
# shellcheck disable=SC2086
cp $FLAGS src/*.js out/

# Done.
echo "built"
