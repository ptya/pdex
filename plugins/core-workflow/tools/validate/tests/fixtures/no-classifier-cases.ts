/** Runs the no-classifier tests compare with recorded outputs: runs a classifier or the cache answers whole. */
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { FAKE, runCli, unchangedProject, writeConfig, type Ran } from "./run-cli.ts";

export interface NoClassifierCase {
	name: string;
	args: string[];
	env: Record<string, string>;
	/** The project config's text; no config when unset. */
	config?: string;
	/** Arguments of a run the fake classifier answers first, into the same cache. */
	warm?: string[];
}

/** typesafe asks the pack's model, under which the recorded runs and the warm run keep their answers. */
const TYPESAFE = { CORE_WORKFLOW_CLASSIFIER: "typesafe" };
const KEY = { ...TYPESAFE, TYPESAFE_API_KEY: "k" };
const OUT = ["--out", "out.json"];
/** The fake answers every citation verified, so two of the pack's four controls miss. */
const WARM = ["citations", "doc.md"];

export const RECORDED_CASES: NoClassifierCase[] = [
	{ name: "fake", args: ["citations", "doc.md", ...OUT], env: { CORE_WORKFLOW_CLASSIFIER: FAKE } },
	{ name: "fake json", args: ["citations", "doc.md", "--json", ...OUT], env: { CORE_WORKFLOW_CLASSIFIER: FAKE } },
	{ name: "key", args: ["citations", "doc.md", ...OUT], env: KEY },
	{ name: "key json", args: ["citations", "doc.md", "--json", ...OUT], env: KEY },
	{ name: "all settled, no key", args: ["citations", "doc.md", ...OUT], env: TYPESAFE, warm: WARM },
	{ name: "all settled, soft", args: ["citations", "doc.md", "--soft", ...OUT], env: TYPESAFE, warm: WARM },
];

/**
 * One case in a fresh project holding unchangedProject()'s inputs and doc2.md, which cites one
 * line doc.md does not and the same missing line. Inputs are relative, so the outputs hold no
 * folder of this machine.
 */
export function runCase(c: NoClassifierCase, cli?: string): Ran & { outFile: string | null } {
	const p = unchangedProject();
	writeFileSync(join(p, "doc2.md"), "Closed at `src/app.ts:3`.\nThe timeout is set at `src/app.ts:99`.\n");
	if (c.config !== undefined) writeConfig(p, c.config);
	const cache = mkdtempSync(join(tmpdir(), "validate-cache-"));
	const opts = { cwd: p, cache, ...(cli ? { cli } : {}) };
	if (c.warm) runCli(c.warm, { ...opts, env: { CORE_WORKFLOW_CLASSIFIER: FAKE } });
	const ran = runCli(c.args, { ...opts, env: c.env });
	const outFile = join(p, "out.json");
	const result = { ...ran, outFile: existsSync(outFile) ? readFileSync(outFile, "utf8") : null };
	rmSync(p, { recursive: true, force: true });
	rmSync(cache, { recursive: true, force: true });
	return result;
}
