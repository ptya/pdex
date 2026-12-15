#!/usr/bin/env node
// PostToolUse worker: compress verbose verification output (test / lint /
// typecheck / build / check / format) into a context-efficient summary.
//
// Contract (see docs — Claude Code PostToolUse):
//   - stdin: the PostToolUse payload as JSON
//       .tool_input.command   — the shell command that ran
//       .tool_response        — { stdout, stderr } (object; Claude Code sends no exit_code,
//                               which is read when present) or a string
//   - stdout (exit 0): a hook response whose `hookSpecificOutput.updatedToolOutput`
//       REPLACES what the model sees. On Codex we fall back to `additionalContext`.
//   - Emit NOTHING (and exit 0) on any parse error, unexpected shape, unrecognized
//       command, or empty/unsummarizable output. Leaving output untouched is always
//       the safe default — we never risk hiding output we didn't understand.
//
// This is the AUTHORITY: the shell gate over-matches cheaply, we re-check here with
// anchored patterns and bail out unless we're confident.

import { extractOutput, summarize } from './lib-verify-summarize.mjs';

// ─── stdin ────────────────────────────────────────────────────────────────
function readStdin() {
	return new Promise((resolve) => {
		let buf = '';
		process.stdin.setEncoding('utf8');
		process.stdin.on('data', (c) => (buf += c));
		process.stdin.on('end', () => resolve(buf));
		process.stdin.on('error', () => resolve(''));
	});
}

// Anything that goes wrong ⇒ write nothing, leave output untouched.
function bail() {
	process.exit(0);
}

// ─── emission ───────────────────────────────────────────────────────────────
function emit(summary, out) {
	const hookSpecificOutput = { hookEventName: 'PostToolUse' };
	// Runtime detection: Codex has no output-replacement channel, so fall back to
	// appending context. Everything else (Claude Code) replaces the output.
	const isCodex = Object.keys(process.env).some((k) => k.startsWith('CODEX_'));
	if (isCodex) {
		hookSpecificOutput.additionalContext = summary;
	} else if (out.shape === 'object') {
		// Mirror the tool_response shape; keep exit_code so failure is still visible.
		hookSpecificOutput.updatedToolOutput = { ...out.raw, stdout: summary, stderr: '' };
	} else {
		hookSpecificOutput.updatedToolOutput = summary;
	}
	process.stdout.write(JSON.stringify({ hookSpecificOutput }));
}

// ─── main ─────────────────────────────────────────────────────────────────
async function main() {
	let payload;
	try {
		payload = JSON.parse(await readStdin());
	} catch {
		return bail();
	}
	if (!payload || typeof payload !== 'object') return bail();

	const command = payload.tool_input?.command;
	if (typeof command !== 'string' || !command.trim()) return bail();

	const out = extractOutput(payload.tool_response);
	if (!out || !out.text.trim()) return bail();

	const summary = summarize(command, out);
	if (!summary) return bail();

	emit(summary, out);
}

main().catch(bail);
