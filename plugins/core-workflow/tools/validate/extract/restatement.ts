/**
 * Template text a project's rendered pack does not already carry.
 *
 * `update` Step 2 has to tell a rule the template GAINED from one the project's copy already
 * states in its own words — "decide on content, not on shared lines" — and that needs the
 * project's whole copy, not the hunk's context. This pairs each candidate run with that file
 * so the skill never has to read it.
 */
import { readFileSync } from "node:fs";
import { EXIT, ExitError, type Item } from "../types.ts";
import { addedRuns, isFormattingOnly } from "./diff.ts";

function read(path: string, what: string): string {
	try {
		return readFileSync(path, "utf8");
	} catch {
		throw new ExitError(EXIT.inputUnreadable, `cannot read the ${what} at ${path}`);
	}
}

export function extractRestatement(projectPath: string, renderedPath: string): Item[] {
	const project = read(projectPath, "project's rendered pack");
	const rendered = read(renderedPath, "freshly rendered template");

	return addedRuns(project.split(/\r?\n/), rendered.split(/\r?\n/))
		.filter((run) => !isFormattingOnly(run.lines))
		.map((run) => ({
			id: `run:${run.line}`,
			where: `${renderedPath}:${run.line}`,
			claim: run.lines.find((l) => l.trim() !== "")?.trim().slice(0, 90) ?? "",
			state: {
				template_text: run.lines.join("\n"),
				project_pack: project,
			},
		}));
}
