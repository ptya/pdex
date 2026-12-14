/** Extractors: what becomes an item, what code settles without a model, what is ignored. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { join } from "node:path";
import { readFileSync, writeFileSync, mkdtempSync, mkdirSync, symlinkSync } from "node:fs";
import { tmpdir } from "node:os";
import { extractCitations } from "../extract/citations.ts";
import { ENV_TEMPLATE_SUFFIXES, isProtectedEnvName } from "../extract/source.ts";
import { extractSpecs, whyNoSpecs } from "../extract/specs.ts";
import { extractFindings } from "../extract/findings.ts";
import { addedLines, extractComments } from "../extract/comments.ts";

const ROOT = join(import.meta.dirname, "fixtures", "proj");
const tmp = () => mkdtempSync(join(tmpdir(), "validate-"));
const write = (name: string, body: string) => {
	const p = join(tmp(), name);
	writeFileSync(p, body);
	return p;
};

test("a good citation becomes a model item carrying the cited code", () => {
	const items = extractCitations(write("d.md", "The total is summed at `src/app.ts:2`."), ROOT);
	assert.equal(items.length, 1);
	assert.equal(items[0]!.decided, undefined);
	assert.match((items[0]!.state as { code: string }).code, /reduce/);
});

test("a citation into a missing file or a missing line is settled without the model", () => {
	const items = extractCitations(write("d.md", "See `src/nope.ts:3` and `src/app.ts:900`."), ROOT);
	assert.equal(items.length, 2);
	assert.equal(items[0]!.decided?.outcome, "fail");
	assert.match(items[0]!.decided!.label, /no such file/);
	assert.equal(items[1]!.decided?.outcome, "fail");
	assert.match(items[1]!.decided!.label, /no such line/);
});

test("a citation cannot escape the project root", () => {
	const items = extractCitations(write("d.md", "See `../../../etc/hosts.txt:1`."), ROOT);
	assert.equal(items[0]!.decided?.outcome, "fail");
});

const linkedProject = () => {
	const base = tmp();
	const root = join(base, "proj");
	mkdirSync(join(root, "src"), { recursive: true });
	mkdirSync(join(base, "outside"));
	writeFileSync(join(base, "outside", "secret.txt"), "OUTSIDE_SECRET=1\n");
	symlinkSync(join("..", "..", "outside", "secret.txt"), join(root, "src", "leak.ts"));
	writeFileSync(join(root, ".env.local"), "LOCAL_SECRET=1\n");
	symlinkSync(join("..", ".env.local"), join(root, "src", "config.ts"));
	writeFileSync(join(root, ".env.example"), "EXAMPLE_KEY=\n");
	return root;
};
const unread = (item: { state: unknown; decided?: { outcome: string; label: string } }, why: string) => {
	assert.equal(item.state, null, `${why}: nothing is sent`);
	assert.equal(item.decided?.outcome, "fail", why);
	assert.match(item.decided!.label, /unreadable/, why);
	assert.doesNotMatch(JSON.stringify(item), /SECRET/, why);
};

test("a citation through a link out of the project, or of an env file, is unreadable and sends nothing", () => {
	const root = linkedProject();
	const doc = "Loads `src/leak.ts:1`.\nReads `.env.local:1`.\nAlso `src/config.ts:1`.\nTemplate `.env.example:1`.";
	const [leak, env, linked, example] = extractCitations(write("d.md", doc), root);
	unread(leak!, "a link out of the root");
	unread(env!, "an env file");
	unread(linked!, "a link to an env file");
	assert.match((example!.state as { code: string }).code, /EXAMPLE_KEY/, "an env template still reads");
});

test("a finding through a link out of the project is unreadable; a second location there is not sent", () => {
	const root = linkedProject();
	writeFileSync(join(root, "src", "ok.ts"), "export const OK = 1;\n");
	const p = write("f.json", JSON.stringify([
		{ headline: "h", what: "src/leak.ts:1 leaks", why: "w" },
		{ headline: "h", what: "src/ok.ts:1 and src/leak.ts:1 and src/config.ts:1", why: "w" },
	]));
	const [leak, ok] = extractFindings(p, root);
	unread(leak!, "a finding through a link out of the root");
	assert.match((ok!.state as { code: string }).code, /OK = 1/);
	assert.doesNotMatch((ok!.state as { code: string }).code, /SECRET/);
});

test("the env-file names refused match the env-file guard's rule", () => {
	const hook = readFileSync(join(import.meta.dirname, "..", "..", "..", "hooks", "scripts", "block-env-file-read.sh"), "utf8");
	const kept = hook.match(/^\s*(\w+(?: \| \w+)*)\) return 1 ;;$/m)![1]!.split(" | ");
	assert.deepEqual([...ENV_TEMPLATE_SUFFIXES].sort(), kept.sort());
	for (const name of [".env", ".envrc", ".env.local", ".env.production"]) assert.ok(isProtectedEnvName(name), name);
	for (const name of [".env.example", ".env.templates", ".envy", "env"]) assert.ok(!isProtectedEnvName(name), name);
});

test("prose that is not a file reference is not a citation", () => {
	assert.equal(extractCitations(write("d.md", "Step 2:3 of the plan, and TODO:42, and 10:30 tomorrow."), ROOT).length, 0);
});

test("the same location on two lines is two items, because the claims differ", () => {
	const items = extractCitations(write("d.md", "First `src/app.ts:2` claim.\nSecond `src/app.ts:2` claim."), ROOT);
	assert.equal(items.length, 2);
	assert.notEqual(items[0]!.claim, items[1]!.claim);
});

test("route-style segments and a leading dot are part of a cited path", () => {
	const doc = [
		"The layout flag is set at `routes/(app)/+layout.svelte:3`.",
		"The page constant is at `routes/(app)/items/[id]/+page.svelte:2`.",
		"The rule is at `.claude/rules/tokens.md:1`.",
	].join("\n");
	const items = extractCitations(write("d.md", doc), ROOT);
	assert.deepEqual(items.map((i) => i.where), [
		"routes/(app)/+layout.svelte:3",
		"routes/(app)/items/[id]/+page.svelte:2",
		".claude/rules/tokens.md:1",
	]);
	for (const i of items) assert.equal(i.decided, undefined, `${i.where} resolved: ${i.decided?.detail}`);
});

test("a bracket or link text around a bare citation is not part of its path", () => {
	const items = extractCitations(write("d.md", "Summed (src/app.ts:2), and see [the helper](src/app.ts:4)."), ROOT);
	assert.deepEqual(items.map((i) => i.where), ["src/app.ts:2", "src/app.ts:4"]);
});

test("a claim wrapped across lines is judged whole, and only its own sentence", () => {
	const doc = [
		"- The total of every item is summed with a reduce",
		"  at `src/app.ts:2`, starting from zero. The timeout is unrelated.",
	].join("\n");
	const [item] = extractCitations(write("d.md", doc), ROOT);
	assert.equal(item!.claim, "The total of every item is summed with a reduce at src/app.ts:2, starting from zero.");
});

test("a citation that is a sentence of its own carries the sentence before it as the claim", () => {
	const doc = "The unrelated intro. The total is a product of the items. See `src/app.ts:2`.\n\nSummed at zero.\n(src/app.ts:4)\n\nSource: src/app.ts:3.";
	const items = extractCitations(write("d.md", doc), ROOT);
	assert.equal(items[0]!.claim, "The total is a product of the items. See src/app.ts:2.");
	assert.equal(items[1]!.claim, "Summed at zero. (src/app.ts:4)");
	// Alone in its paragraph there is no sentence to borrow.
	assert.equal(items[2]!.claim, "Source: src/app.ts:3.");
	const [own] = extractCitations(write("e.md", "The timeout is unrelated. The total is summed at `src/app.ts:2`."), ROOT);
	assert.equal(own!.claim, "The total is summed at src/app.ts:2.");
});

test("a labelled line and a hard break end the claim, so two facts are never judged as one", () => {
	const doc = ["**Timeout:** 5s at `src/app.ts:4`", "Retries: 3 at `src/app.ts:2`", "", "Summed at src/app.ts:2  ", "and nothing else here"].join("\n");
	const items = extractCitations(write("d.md", doc), ROOT);
	assert.deepEqual(items.map((i) => i.claim), [
		"Timeout: 5s at src/app.ts:4",
		"Retries: 3 at src/app.ts:2",
		"Summed at src/app.ts:2",
	]);
});

test("a Scope line of semicolon-separated clauses is one claim per clause, each under the line's labels", () => {
	const doc = "**Scope:** In: the template; the reduce at `src/app.ts:2` sums the items; the timeout at `src/app.ts:4` stays; `src/app.ts:3` closes the function.";
	assert.deepEqual(extractCitations(write("d.md", doc), ROOT).map((i) => i.claim), [
		"Scope: In: the reduce at src/app.ts:2 sums the items",
		"Scope: In: the timeout at src/app.ts:4 stays",
		"Scope: In: src/app.ts:3 closes the function.",
	]);
	// The same line as a list item keeps its labels: the marker is not the label's start.
	const [, listed] = extractCitations(write("e.md", `- ${doc}`), ROOT);
	assert.equal(listed!.claim, "Scope: In: the timeout at src/app.ts:4 stays");
});

test("a comma cuts a sentence citing two locations, and leaves a sentence citing one whole", () => {
	const two = "**Approach:** Sum the items with a reduce at `src/app.ts:2`, keep the timeout at `src/app.ts:4`.";
	assert.deepEqual(extractCitations(write("d.md", two), ROOT).map((i) => i.claim), [
		"Approach: Sum the items with a reduce at src/app.ts:2",
		"Approach: keep the timeout at src/app.ts:4.",
	]);
	const one = "**Approach:** Sum the items with a reduce at `src/app.ts:2`, keep the timeout as it is.";
	assert.deepEqual(extractCitations(write("e.md", one), ROOT).map((i) => i.claim), [
		"Approach: Sum the items with a reduce at src/app.ts:2, keep the timeout as it is.",
	]);
});

test("a semicolon or comma inside a code span does not cut the claim", () => {
	const doc = "The call `sum(a, b); log()` runs at src/app.ts:2, and the timeout is set at src/app.ts:4.";
	assert.deepEqual(extractCitations(write("d.md", doc), ROOT).map((i) => i.claim), [
		"The call sum(a, b); log() runs at src/app.ts:2",
		"and the timeout is set at src/app.ts:4.",
	]);
});

test("a clause that only points carries the clause before it as the claim", () => {
	const doc = "The total is summed with a reduce at src/app.ts:2, the timeout is five seconds, see src/app.ts:4.";
	assert.deepEqual(extractCitations(write("d.md", doc), ROOT).map((i) => i.claim), [
		"The total is summed with a reduce at src/app.ts:2",
		"the timeout is five seconds, see src/app.ts:4.",
	]);
});

test("a line range is one citation whose window holds every line of the range", () => {
	const [item] = extractCitations(write("d.md", "The function spans `src/app.ts:1-3`."), ROOT);
	assert.equal(item!.where, "src/app.ts:1-3");
	assert.equal(item!.decided, undefined);
	const code = (item!.state as { code: string }).code;
	for (const line of ["1: export function total", "2: \treturn items.reduce", "3: }"]) assert.ok(code.includes(line), `${line} missing from the window`);
});

test("a claim keeps every character of an identifier the judge compares with the source", () => {
	const claim = (line: string) => extractCitations(write("d.md", line), ROOT)[0]!.claim;
	assert.equal(claim("- `src/app.ts:4` — `const TIMEOUT_MS = 5_000;`."), "src/app.ts:4 — const TIMEOUT_MS = 5_000;.");
	assert.equal(claim("TIMEOUT_MS and snake_case are set at src/app.ts:4."), "TIMEOUT_MS and snake_case are set at src/app.ts:4.");
	assert.equal(claim("`__init__` and __init__ run at src/app.ts:4."), "__init__ and __init__ run at src/app.ts:4.");
	assert.equal(claim("`**kwargs` and `a * b` are kept at src/app.ts:4."), "**kwargs and a * b are kept at src/app.ts:4.");
	assert.equal(claim("**kwargs and a * b are kept at src/app.ts:4."), "**kwargs and a * b are kept at src/app.ts:4.");
	assert.equal(claim("A ``code `tick` span`` at src/app.ts:4."), "A code `tick` span at src/app.ts:4.");
	assert.equal(claim("**Bold**, *italic* and ***both*** at src/app.ts:4."), "Bold, italic and both at src/app.ts:4.");
	assert.equal(claim("_italic_ stays as written at src/app.ts:4."), "_italic_ stays as written at src/app.ts:4.");
});

test("the judge gets the claim's identifier exactly as the cited code spells it", () => {
	const [item] = extractCitations(write("d.md", "- `src/app.ts:4` — `TIMEOUT_MS = 5_000`."), ROOT);
	const state = item!.state as { claim: string; code: string };
	assert.match(state.code, /TIMEOUT_MS = 5_000/);
	assert.match(state.claim, /TIMEOUT_MS = 5_000/);
});

test("an unclosed bracket before a path is not part of it", () => {
	const items = extractCitations(write("d.md", "Loaded by loader(src/app.ts:2) and fn([src/app.ts:4]."), ROOT);
	assert.deepEqual(items.map((i) => i.where), ["src/app.ts:2", "src/app.ts:4"]);
	for (const i of items) assert.equal(i.decided, undefined, `${i.where}: ${i.decided?.detail}`);
});

test("a table row is judged whole, not cut at a sentence inside a cell", () => {
	const [item] = extractCitations(write("d.md", "| Total | Summed. Starts at zero. See src/app.ts:2. |"), ROOT);
	assert.equal(item!.claim, "| Total | Summed. Starts at zero. See src/app.ts:2. |");
});

test("a sub-heading of a task is part of the task, not a spec of its own", () => {
	const doc = [
		"## Tasks",
		"### C-1: Real", "**Scope:** the count.", "#### Verification", "**Acceptance criteria:** the count is 3.",
		"### C-2: Next", "**Acceptance criteria:** the count is 4.",
	].join("\n");
	const items = extractSpecs(write("p.md", doc));
	assert.deepEqual(items.map((i) => i.claim), ["C-1: Real", "C-2: Next"]);
	assert.match(items[0]!.state as string, /\*\*Scope:\*\* the count\.[\s\S]*the count is 3/);
	// A phase is not a task id, so its id-less tasks stay specs of their own.
	const phase = ["## Phase 1", "### Set up the db", "**Acceptance criteria:** it migrates.", "### Seed it", "**Acceptance criteria:** it seeds."].join("\n");
	assert.deepEqual(extractSpecs(write("q.md", phase)).map((i) => i.claim), ["Set up the db", "Seed it"]);
});

test("a heading that only holds specs is not a spec itself", () => {
	const doc = [
		"# Plan", "## Tasks", "Every task below starts from its own spec.",
		"### C-1: One", "**Acceptance criteria:** the count is 1.",
		"### C-2: Two", "**Acceptance criteria:** the count is 2.",
		"## Notes", "not a spec",
	].join("\n");
	assert.deepEqual(extractSpecs(write("p.md", doc)).map((i) => i.claim), ["C-1: One", "C-2: Two"]);
});

test("a heading with its own Acceptance criteria stays a spec beside a child spec", () => {
	const doc = [
		"## C-1: Parent", "**Acceptance criteria:** the parent holds.",
		"### C-1a: Child", "**Acceptance criteria:** the child holds.",
	].join("\n");
	assert.deepEqual(extractSpecs(write("p.md", doc)).map((i) => i.claim), ["C-1: Parent", "C-1a: Child"]);
});

test("only blocks carrying Acceptance criteria are specs, and a spec keeps its sub-headings", () => {
	const doc = [
		"# Plan", "Intro prose.",
		"## C-1: Real", "**Acceptance criteria:** the count is 3.", "#### Detail", "more",
		"## Notes", "not a spec",
	].join("\n");
	const items = extractSpecs(write("p.md", doc));
	assert.equal(items.length, 1);
	assert.equal(items[0]!.claim, "C-1: Real");
	assert.match(items[0]!.state as string, /#### Detail/);
	assert.ok(!(items[0]!.state as string).includes("## Notes"));
});

test("a spec with no Verification field is failed in code; one with it reaches the model", () => {
	const doc = [
		"### C-1: Bare", "**Acceptance criteria:** the count is 3.",
		"### C-2: Proved", "**Acceptance criteria:** the count is 4.", "Verification: pnpm test count",
	].join("\n");
	const [bare, proved] = extractSpecs(write("p.md", doc));
	assert.deepEqual(bare!.decided, {
		outcome: "fail",
		label: "no Verification field",
		detail: "spec:1: no Verification field — name the literal command that proves it done",
	});
	assert.match(bare!.state as string, /the count is 3/);
	assert.equal(proved!.decided, undefined);
});

test("a comma list of lines is one citation per line, each checked", () => {
	const items = extractCitations(write("d.md", "The sum is at `src/app.ts:2,3`."), ROOT);
	assert.deepEqual(items.map((i) => i.where), ["src/app.ts:2", "src/app.ts:3"]);
	assert.ok(items.every((i) => i.decided === undefined));
});

test("a plan whose criteria sit in list items says so when it yields no spec", () => {
	const listed = write("p.md", ["## Tasks", "- [ ] **C-1 · Build**", "  - **Acceptance criteria:** the count is 3."].join("\n"));
	assert.equal(extractSpecs(listed).length, 0);
	assert.match(whyNoSpecs(listed), /^1 line names acceptance criteria, but none in that shape — e\.g\. line 3:/);
	const bare = write("q.md", ["## Notes", "Prose only."].join("\n"));
	assert.match(whyNoSpecs(bare), /^No line in the document names acceptance criteria\./);
});

test("a finding takes its location from the What field when no explicit field is given", () => {
	const p = write("f.json", JSON.stringify([{ headline: "Bad sum", what: "src/app.ts:2 adds wrong", why: "totals are off" }]));
	const items = extractFindings(p, ROOT);
	assert.equal(items[0]!.where, "src/app.ts:2");
	assert.match((items[0]!.state as { code: string }).code, /reduce/);
});

test("a finding that names a second location carries both windows, each under its path", () => {
	const what = "src/app.ts:2 sums what src/app.ts:4 times out, and src/app.ts:2 again";
	const one = extractFindings(write("f.json", JSON.stringify([{ headline: "h", what: "src/app.ts:2 adds wrong", why: "w" }])), ROOT);
	const two = extractFindings(write("g.json", JSON.stringify([{ headline: "h", what, why: "w" }])), ROOT);
	const code = (two[0]!.state as { code: string }).code;
	assert.equal(two[0]!.where, "src/app.ts:2");
	assert.equal(code.match(/^\/\/ src\/app\.ts$/gm)?.length, 2, "each distinct location once, the repeat dropped");
	assert.ok(!(one[0]!.state as { code: string }).code.startsWith("//"), "a one-location finding keeps the bare window");
});

test("the cross-file calibration set: each finding naming two files reaches the model with both", () => {
	const dir = join(import.meta.dirname, "fixtures", "findings-cross");
	const path = join(dir, "findings.json");
	const raw = JSON.parse(readFileSync(path, "utf8")) as { what: string; label: string }[];
	const items = extractFindings(path, dir);
	assert.deepEqual(raw.map((f) => f.label).sort(), [...Array(6).fill("false"), ...Array(6).fill("real")]);
	items.forEach((item, i) => {
		const files = new Set([...raw[i]!.what.matchAll(/([\w./-]+\.tsx?):\d+/g)].map((m) => m[1]));
		const shown = (item.state as { code: string }).code.match(/^\/\/ \S+$/gm)?.length ?? 1;
		assert.equal(shown, files.size, `${item.where}: ${files.size} files named, ${shown} shown`);
	});
});

test("a finding without a why carries no consequence; one with a why keeps it", () => {
	const p = write("f.json", JSON.stringify([{ headline: "h", what: "src/app.ts:2 adds wrong" }, { headline: "h", what: "src/app.ts:2 adds wrong", why: "w" }]));
	const [bare, told] = extractFindings(p, ROOT).map((i) => i.state as Record<string, string>);
	assert.deepEqual(Object.keys(bare!), ["defect", "code"]);
	assert.equal(told!.consequence, "w");
});

test("a finding with no location is handed back, not failed", () => {
	const p = write("f.json", JSON.stringify([{ headline: "Vague", what: "something is off", why: "bad" }]));
	assert.equal(extractFindings(p, ROOT)[0]!.decided?.outcome, "review");
});

const DIFF = `diff --git a/src/a.ts b/src/a.ts
--- a/src/a.ts
+++ b/src/a.ts
@@ -1,3 +1,6 @@
 const x = 1;
+// Increment the counter by one.
+count += 1;
+// eslint-disable-next-line
 const y = 2;
-const removed = 3;
+const z = 4;
`;

test("an added comment block becomes an item with the code below it", () => {
	const items = extractComments(DIFF);
	assert.equal(items.length, 1, "the pragma-only block must not be judged as prose");
	assert.match((items[0]!.state as { comment: string }).comment, /Increment the counter/);
	assert.match((items[0]!.state as { code: string }).code, /count \+= 1/);
});

test("a removed line does not advance the new-file line number", () => {
	const items = extractComments(DIFF);
	assert.equal(items[0]!.where, "src/a.ts:2");
});

test("a file in a language with no comment family is skipped", () => {
	assert.equal(extractComments(DIFF.replace(/src\/a\.ts/g, "README.md")).length, 0);
});

test("a heredoc body in a shell script is data, not comments; the script's own comments still count", () => {
	const sh = `+++ b/t.test.sh
@@ -1,0 +1,11 @@
+# the fixture's headings are file content
+cat > "$D/a.md" <<'EOF'
+# A
+### T-1: first
+EOF
+cat <<-END
+	# tab-indented body
+	END
+echo "<<NOT an opener"
+# a real comment after both
+run_it
`;
	const claims = extractComments(sh).map((i) => i.claim);
	assert.deepEqual(claims, ["# the fixture's headings are file content", "# a real comment after both"]);
});

test("an unreadable input is reported as unreadable, not as nothing to check", () => {
	assert.throws(() => extractSpecs("/nope/nothing-here.md"), /cannot read/);
	assert.throws(() => extractCitations("/nope/nothing-here.md", ROOT), /cannot read/);
});

test("vendored and generated trees are not judged as authored comments", () => {
	for (const path of [
		"packages/app/node_modules/left-pad/dist/index.cjs",
		"apps/web/dist/bundle.js",
		"vendor/thing.ts",
		"static/app.min.js",
	])
		assert.equal(extractComments(DIFF.replace(/src\/a\.ts/g, path)).length, 0, `${path} must be skipped`);
	assert.equal(extractComments(DIFF.replace(/src\/a\.ts/g, "src/node_modules_helper.ts")).length, 1, "a path that merely contains the word must not be skipped");
});

test("addedLines reads each file's added lines in new-file numbering; context and removals are not added", () => {
	const added = addedLines(DIFF, "/r");
	assert.deepEqual([...added.get("/r/src/a.ts")!].sort((a, b) => a - b), [2, 3, 4, 6]);
	const fresh = addedLines("+++ b/new.ts\n@@ -0,0 +1,2 @@\n+const a = 1;\n+const b = 2;\n", "/r");
	assert.deepEqual([...fresh.get("/r/new.ts")!], [1, 2]);
	assert.equal(addedLines("--- a/gone.ts\n+++ /dev/null\n@@ -1 +0,0 @@\n-const gone = 1;\n", "/r").size, 0, "a deleted file adds nothing");
});

test("with a diff, a located finding is marked in or outside it; without one it carries no scope", () => {
	const p = write("f.json", JSON.stringify([{ headline: "h", what: "src/app.ts:2 adds wrong", why: "w" }, { headline: "h", what: "src/app.ts:4 is off", why: "w" }]));
	const added = new Map([[join(ROOT, "src/app.ts"), new Set([2])]]);
	const [inside, outside] = extractFindings(p, ROOT, added);
	assert.equal(inside!.scope, "in the diff");
	assert.equal(outside!.scope, "outside the diff");
	assert.equal(extractFindings(p, ROOT)[0]!.scope, undefined);
	const other = extractFindings(p, ROOT, new Map())[0]!;
	assert.equal(other.scope, "outside the diff", "a file the diff never names is outside it");
});
