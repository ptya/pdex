/** The diff that feeds the restatement pack, and the pairs it produces. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { addedRuns, isFormattingOnly } from "../extract/diff.ts";
import { extractRestatement } from "../extract/restatement.ts";

const L = (s: string) => s.split("\n");

test("only lines present in the template are runs; a project-only line is not", () => {
	const runs = addedRuns(L("a\nPROJECT\nb"), L("a\nb\nTEMPLATE"));
	assert.equal(runs.length, 1);
	assert.deepEqual(runs[0]!.lines, ["TEMPLATE"]);
});

test("contiguous template lines group into one run, and the line number is the template's", () => {
	const runs = addedRuns(L("a\nz"), L("a\nX\nY\nz"));
	assert.equal(runs.length, 1);
	assert.deepEqual(runs[0]!.lines, ["X", "Y"]);
	assert.equal(runs[0]!.line, 2);
});

test("separate gains stay separate runs", () => {
	const runs = addedRuns(L("a\nb\nc"), L("a\nX\nb\nY\nc"));
	assert.equal(runs.length, 2);
	assert.deepEqual(runs.map((r) => r.lines[0]), ["X", "Y"]);
});

test("identical files produce nothing", () => {
	assert.equal(addedRuns(L("a\nb\nc"), L("a\nb\nc")).length, 0);
});

test("a reordering is not read as a gain when the lines are all present", () => {
	// b moved: the LCS keeps one of them, so at most the moved line is reported, never both.
	assert.ok(addedRuns(L("a\nb\nc"), L("b\na\nc")).length <= 1);
});

test("blank-only runs are formatting, not a rule", () => {
	assert.equal(isFormattingOnly(["", "  "]), true);
	assert.equal(isFormattingOnly(["", "rule"]), false);
});

const pair = (project: string, rendered: string) => {
	const d = mkdtempSync(join(tmpdir(), "restate-"));
	const p = join(d, "project.md");
	const r = join(d, "rendered.md");
	writeFileSync(p, project);
	writeFileSync(r, rendered);
	return extractRestatement(p, r);
};

test("each run carries the template text and the project's WHOLE pack", () => {
	const items = pair("# Pack\n\nOld rule.\n", "# Pack\n\nOld rule.\n\nNew rule.\n");
	assert.equal(items.length, 1);
	const state = items[0]!.state as { template_text: string; project_pack: string };
	assert.match(state.template_text, /New rule/);
	assert.match(state.project_pack, /Old rule/, "the judgment needs the whole copy, not the hunk's context");
	assert.ok(!state.project_pack.includes("New rule"));
});

test("a formatting-only difference produces no item", () => {
	assert.equal(pair("# Pack\nrule\n", "# Pack\n\n\nrule\n").length, 0);
});

test("an unreadable side names which side it was", () => {
	assert.throws(() => extractRestatement("/nope/a.md", "/nope/b.md"), /project's rendered pack/);
});
