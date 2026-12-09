# Lays this sample out in the run directory: the plugin's install-rule.sh writes the rule file, then the edits below.
root=$(cd "$(dirname "$0")/../../../../.." && pwd)
sh "$root/plugins/core-workflow/tools/eslint/install-rule.sh" --project-root . >/dev/null || exit 1
{
	printf 'import agentic from %s;\n' "$(printf '%s' "$root/plugins/core-workflow/tools/eslint/agentic-comments.mjs" | jq -R .)"
	cat <<'CFG'

export default [
	{
		files: ["src/**/*.js"],
		rules: { "no-unused-vars": "error" },
	},
	{
		plugins: { local: agentic },
		rules: { "local/agentic-comments": ["error", { publicEntries: ["src/index.js", "src/api/**/*.js"] }] },
	},
];
CFG
} > eslint.config.js
