/** Structural checks on the packs. A pack is data, so its defects are decidable here. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { packNames, loadControls, loadPack } from "../cli.ts";
import type { Outcome, Pack } from "../types.ts";

const ids = packNames();
const CONTROLS = join(import.meta.dirname, "..", "controls");

/** The outcomes a pack's verdict can give an answered item. */
function producible(pack: Pack): Set<Outcome> {
	const v = pack.verdict;
	return new Set(v.kind === "choice" ? [...Object.values(v.map), v.belowConfidence] : ["pass", v.onFail]);
}

test("there is at least one pack and every file parses", () => {
	assert.ok(ids.length >= 13, `expected the thirteen shipped packs, got ${ids.join(", ")}`);
	for (const id of ids) assert.equal(loadPack(id).id, id, `pack ${id}.json must declare id "${id}"`);
});

test("a nouls mode, when set, is any or all; all needs floors to choose between; a failLabel is a word", () => {
	for (const id of ids) {
		const pack: Pack = loadPack(id);
		if (pack.verdict.kind !== "nouls") continue;
		const { mode, failLabel, failBelow } = pack.verdict;
		if (mode !== undefined) assert.ok(mode === "any" || mode === "all", `${id}: mode "${String(mode)}" would throw at runtime`);
		if (mode === "all") assert.ok(Object.keys(failBelow).length >= 2, `${id}: all over one floor is any, spelled longer`);
		if (failLabel !== undefined) assert.ok(typeof failLabel === "string" && failLabel.trim() !== "", `${id}: an empty failLabel labels nothing`);
	}
});

test("every choice pack maps every option it offers", () => {
	for (const id of ids) {
		const pack: Pack = loadPack(id);
		if (pack.verdict.kind !== "choice") continue;
		const q = pack.questions[pack.verdict.question];
		assert.ok(q, `${id}: verdict names question "${pack.verdict.question}" which does not exist`);
		assert.equal(q.type, "choice", `${id}: verdict question must be a choice`);
		for (const option of Object.keys((q as { criteria: Record<string, unknown> }).criteria))
			assert.ok(
				pack.verdict.map[option],
				`${id}: option "${option}" has no outcome in verdict.map — it would throw at runtime`,
			);
	}
});

test("every noul floor names a question that exists and is a noul", () => {
	for (const id of ids) {
		const pack: Pack = loadPack(id);
		if (pack.verdict.kind !== "nouls") continue;
		assert.ok(Object.keys(pack.verdict.failBelow).length > 0, `${id}: nouls verdict with no floors`);
		for (const qid of Object.keys(pack.verdict.failBelow)) {
			assert.ok(pack.questions[qid], `${id}: floor names question "${qid}" which does not exist`);
			assert.equal(pack.questions[qid]!.type, "noul", `${id}: "${qid}" must be a noul`);
		}
	}
});

test("every pack pins a model version rather than a moving alias", () => {
	for (const id of ids) {
		const { model } = loadPack(id);
		assert.match(model, /^jev-\d+\.\d+/, `${id}: model "${model}" must be a pinned version`);
		assert.ok(!model.endsWith("latest") && !model.endsWith("preview"), `${id}: "${model}" is an alias, which moves under the thresholds`);
	}
});

test("every pack has a confidence floor between 0 and 1", () => {
	for (const id of ids) {
		const { minConfidence, minConfidenceToPass, verdict } = loadPack(id);
		assert.ok(minConfidence > 0 && minConfidence < 1, `${id}: minConfidence ${minConfidence} is not a usable floor`);
		if (minConfidenceToPass === undefined) continue;
		assert.equal(verdict.kind, "choice", `${id}: a pass floor applies to a choice pack only`);
		assert.ok(minConfidenceToPass > 0 && minConfidenceToPass < minConfidence, `${id}: minConfidenceToPass must sit under minConfidence`);
	}
});

test("no pack gives an answered item unverified, which means not checked", () => {
	for (const id of ids) assert.ok(!producible(loadPack(id)).has("unverified"), `${id}: an answer must not read as unchecked`);
});

test("every controls file belongs to a pack and expects verdicts in both directions that the pack can give", () => {
	for (const f of existsSync(CONTROLS) ? readdirSync(CONTROLS) : []) {
		const id = f.replace(/\.json$/, "");
		assert.ok(f.endsWith(".json") && ids.includes(id), `controls/${f} is not named for a pack`);
		const can = producible(loadPack(id));
		const controls = loadControls(id, CONTROLS);
		for (const c of controls)
			assert.ok(can.has(c.expect), `controls/${f}: "${c.id}" expects ${c.expect}, which ${id}'s verdict never gives`);
		assert.ok(controls.some((c) => c.expect === "pass"), `controls/${f} has no control expecting pass`);
		assert.ok(controls.some((c) => c.expect !== "pass"), `controls/${f} has no control expecting anything but pass`);
	}
});

test("--help lists exactly the packs on disk", () => {
	const usage = readFileSync(join(import.meta.dirname, "..", "cli.ts"), "utf8");
	const help = usage.slice(usage.indexOf("\nValidators\n"), usage.indexOf("\nOptions\n"));
	for (const id of ids) assert.match(help, new RegExp(`\\b${id}\\b`), `--help does not mention the "${id}" validator`);
	const files = readdirSync(join(import.meta.dirname, "..", "packs"));
	assert.equal(files.length, ids.length, "a non-.json file is sitting in packs/");
});

test("every test that runs the CLI keeps it off the developer's answer cache", () => {
	// A suite run after a live run on a fixture would otherwise read real answers where it
	// asserts what a keyless run does.
	const dir = import.meta.dirname;
	for (const f of readdirSync(dir).filter((n) => n.endsWith(".test.ts"))) {
		const src = readFileSync(join(dir, f), "utf8");
		if (!/execFileSync\(process\.execPath, \[CLI/.test(src)) continue;
		assert.match(src, /XDG_CACHE_HOME:/, `${f} runs the CLI without pointing XDG_CACHE_HOME away`);
	}
});
