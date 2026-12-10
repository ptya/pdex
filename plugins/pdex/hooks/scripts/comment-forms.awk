# comment-forms.awk — how a comment in code is found, grouped into blocks and judged: the three
# comment forms of the agentic comment mode, the closed list of tool directives, the default mode's
# noise test, the comment family of a file extension and the excluded folders. Its callers are
# comment-style-reminder.sh and skills/comment-audit/scripts/list-comments.sh; this file holds the
# only copy of each.
#
# Load: awk -f <this file>. With -v CF_MAIN=hook it runs the reminder's scan of one edit, with
# -v CF_MAIN=list the listing's scan of whole files; both entry points are described at the end.
# With CF_MAIN unset no rule acts, so a caller may also put this file's text in front of its own
# program, or pass it with one more -f, and call the functions alone. Every name starts with cf_ or
# CF_. Portable awk (mawk, BSD awk, gawk): no $ inside a bracket group, [{] and [}] in place of
# escaped braces.
#
# The forms:
#
# A family is "c" (//, /* */, a JSX {/* */}) or "hash" (#). A line is one comment line as the
# caller holds it, trimmed or not: a whole-line comment, or a trailing comment cut from its code.
#
#   cf_trim(s)                 s without leading and trailing spaces and tabs.
#   cf_eol(s)                  s without the spaces, tabs and carriage returns at its end. Every form
#                              test reads its line through it, so a CRLF line tests as its LF twin.
#   cf_body(line, family)      the comment's text with its comment signs stripped from both ends.
#   cf_directive(text)         1 when text, a cf_body, starts with a directive of the closed list.
#   cf_directive_line(line, family)
#                              1 when line opens a comment (not a * continuation) whose text is a
#                              directive of the list. Such a line never joins a block: it is a block
#                              of its own and ends the block before it.
#   cf_directive_form(line, family)
#                              1 when line fits form 3: a directive of the list, with an
#                              eslint-disable, eslint-disable-line or eslint-disable-next-line that
#                              names no rule fitting no form. A reason after the directive is free.
#                              The text of a /* */ comment ends at its first */: what follows the
#                              close names no rule.
#   cf_reason(line, family)    1 when line fits form 1: after the comment sign and at most one space
#                              comes "why: ", then at least one more character. A /* … */ fits only
#                              when its */ (with a JSX closing brace) ends the line: a block comment
#                              before code fits no form.
#   cf_doc(line, family)       1 when line has the shape of form 2: one /** … */ line, c family.
#   cf_export(line)            1 when line starts, after white space, with the word export.
#   cf_glob(glob, path)        1 when glob matches the whole path: a run of two or more stars is **;
#                              **/ at the glob's start or after a / is no text or any run of
#                              characters that ends with /, so zero or more whole folders; another
#                              ** is any run of characters, / included; * is any run without /;
#                              every other character is itself.
#   cf_public(globs, path)     1 when a glob of globs matches path. globs is a compact JSON array of
#                              strings as comments.jq prints it; \" and \\ are its only escapes, and
#                              another escape matches nothing.
#   cf_block(n, lines, family, trailing, public)
#                              for a block of n lines in lines[1..n]; trailing is 1 for a comment at
#                              the end of a code line, 2 for a block comment with code after it on
#                              its line, which fits only form 3; public is 1 when the file is a
#                              public entry.
#                              1 the block fits a form; 0 it fits none; 2 it fits form 2 when the line
#                              under it starts with export (the caller decides that line). Every form
#                              is one line, so a block of two lines or more fits none.

function cf_trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }

function cf_eol(s) { sub(/[ \t\r]+$/, "", s); return s }

function cf_body(line, family,   t) {
	t = cf_trim(line)
	if (family == "hash") { sub(/^#+/, "", t); return cf_trim(t) }
	sub(/^[{]/, "", t); t = cf_trim(t)
	sub(/\*+\/[ \t]*[}]?$/, "", t)
	sub(/^\/\/+/, "", t)
	sub(/^\/\*+/, "", t)
	sub(/^\*+/, "", t)
	return cf_trim(t)
}

# Anchored to the start of the text: prose about @ts-expect-error is no directive.
function cf_directive(text) {
	return text ~ /^(eslint-disable|eslint-enable|@ts-ignore|@ts-expect-error|@ts-nocheck|prettier-ignore|stylelint-disable|shellcheck |noqa|type: ignore|pragma:|fmt:|pylint:|mypy:|istanbul ignore|c8 ignore|v8 ignore|<reference|webpackChunkName|webpackPrefetch|webpackPreload|@vite-ignore)/
}

function cf_directive_line(line, family) {
	line = cf_eol(line)
	if (substr(cf_trim(line), 1, 1) == "*") return 0
	return cf_directive(cf_body(line, family))
}

function cf_directive_form(line, family,   b, r, t, e) {
	t = cf_trim(cf_eol(line))
	if (family == "c") {
		if (substr(t, 1, 1) == "{") t = cf_trim(substr(t, 2))
		e = substr(t, 1, 2) == "/*" ? index(substr(t, 3), "*/") : 0
		if (e > 0) t = substr(t, 1, e + 3)
	}
	b = cf_body(t, family)
	if (!cf_directive(b)) return 0
	if (b ~ /^eslint-disable/) {
		r = b
		sub(/^eslint-disable(-next-line|-line)?/, "", r)
		r = cf_trim(r)
		if (r == "" || substr(r, 1, 2) == "--") return 0
	}
	return 1
}

function cf_reason(line, family,   t, c, e, jsx, r) {
	t = cf_trim(cf_eol(line))
	if (family == "hash") {
		if (substr(t, 1, 1) != "#") return 0
		c = substr(t, 2)
	} else if (substr(t, 1, 2) == "//") {
		c = substr(t, 3)
	} else {
		jsx = substr(t, 1, 1) == "{"
		if (jsx) t = cf_trim(substr(t, 2))
		if (substr(t, 1, 2) != "/*") return 0
		e = index(substr(t, 3), "*/")
		if (e == 0) return 0
		c = substr(t, 3, e - 1)
		r = cf_trim(substr(t, e + 4))
		if (r != (jsx ? "}" : "")) return 0
	}
	if (substr(c, 1, 1) == " ") c = substr(c, 2)
	sub(/[ \t]+$/, "", c)
	return substr(c, 1, 5) == "why: "
}

function cf_doc(line, family,   t, c) {
	if (family != "c") return 0
	t = cf_trim(cf_eol(line))
	if (length(t) < 6 || substr(t, 1, 3) != "/**" || substr(t, length(t) - 1) != "*/") return 0
	c = substr(t, 4, length(t) - 5)
	if (index(c, "*/") > 0 || substr(c, 1, 1) == "/") return 0
	return cf_trim(c) != ""
}

function cf_export(line,   t, c) {
	t = line
	sub(/^[ \t]+/, "", t)
	if (substr(t, 1, 6) != "export") return 0
	c = substr(t, 7, 1)
	return c == "" || (c !~ /[A-Za-z0-9_]/ && c != "$")
}

# Walks the glob as tokens against every prefix of the path at once: time is the glob's length
# times the path's, whatever the stars.
function cf_glob(glob, path,   m, n, i, j, k, tok, cur, nxt, any) {
	m = 0; n = length(glob); i = 1
	while (i <= n) {
		if (substr(glob, i, 2) == "**") {
			for (k = i + 2; substr(glob, k, 1) == "*"; k++) ;
			if (substr(glob, k, 1) == "/" && (i == 1 || substr(glob, i - 1, 1) == "/")) { tok[++m] = "**/"; i = k + 1 }
			else { tok[++m] = "**"; i = k }
		}
		else { tok[++m] = substr(glob, i, 1); i++ }
	}
	n = length(path)
	cur[0] = 1
	for (j = 1; j <= n; j++) cur[j] = 0
	for (i = 1; i <= m; i++) {
		if (tok[i] == "**") {
			any = 0
			for (j = 0; j <= n; j++) { if (cur[j]) any = 1; nxt[j] = any }
		} else if (tok[i] == "**/") {
			any = 0
			for (j = 0; j <= n; j++) {
				nxt[j] = cur[j] || (any && substr(path, j, 1) == "/")
				if (cur[j]) any = 1
			}
		} else if (tok[i] == "*") {
			nxt[0] = cur[0]
			for (j = 1; j <= n; j++) nxt[j] = cur[j] || (nxt[j - 1] && substr(path, j, 1) != "/")
		} else {
			nxt[0] = 0
			for (j = 1; j <= n; j++) nxt[j] = cur[j - 1] && substr(path, j, 1) == tok[i]
		}
		for (j = 0; j <= n; j++) cur[j] = nxt[j]
	}
	return cur[n] ? 1 : 0
}

function cf_public(globs, path,   n, i, ch, s, inq) {
	n = length(globs); inq = 0; s = ""
	for (i = 1; i <= n; i++) {
		ch = substr(globs, i, 1)
		if (!inq) {
			if (ch == "\"") { inq = 1; s = "" }
			continue
		}
		if (ch == "\\") {
			i++
			ch = substr(globs, i, 1)
			if (ch != "\"" && ch != "\\") return 0
			s = s ch
		} else if (ch == "\"") {
			inq = 0
			if (cf_glob(s, path)) return 1
		} else {
			s = s ch
		}
	}
	return 0
}

function cf_block(n, lines, family, trailing, public) {
	if (n != 1) return 0
	if (trailing == 2) return cf_directive_form(lines[1], family)
	if (cf_directive_form(lines[1], family) || cf_reason(lines[1], family)) return 1
	if (!trailing && public && cf_doc(lines[1], family)) return 2
	return 0
}

# ── The scan ─────────────────────────────────────────────────────────────────────────────────
#
# A file's lines go through cf_process(side, line) in order: side 1 is text that existed before
# (the old side of an edit), side 2 the text judged. Side 1 only fills cf_seen, every comment line
# it holds, trimmed: a side-2 line in cf_seen is no new text. That set is the whole "is it new?"
# test, compared as text, not position, so a moved or re-indented comment is not new. Side 2 groups
# comment lines into blocks; cf_flush judges each block as it ends. A block is named when a line in
# it is new and, in default mode, is no machine noise (cf_is_noise); in agentic mode when it is new
# and fits no form. The whole block is judged, not just its new line: a line added to a two-line
# comment is judged as the three-line comment it now is. Side 1 carries the same block tracking as
# side 2, or cf_seen misses lines and an untouched banner reads as new.
#
# A line of the hash family that starts with #! outside a block is no comment: in default mode
# only as line 1 of the side-2 text, in agentic mode on any line. It ends the block before it.
#
# In agentic mode a directive line is a block of its own and ends the block before it; the line
# under that block is the directive line. A block that fits form 2 when the line under it starts
# with export waits for cf_under_fits, which reads the file on disk first.
#
# Deliberate misses: a line whose quotes do not balance hides any comment on it (a regex literal
# holding a quote, a YAML apostrophe in an unquoted value, a payload cut mid-string); a line over
# 1000 characters skips the quote scan outright (cf_blank_quotes is quadratic and a bundled .cjs
# line reaches 100k characters, where no formatter-wrapped comment sits); an unstarred block body
# whose /* opener falls outside the text is invisible (only a *-prefixed continuation classifies on
# its own); a Python docstring (the hash family sees # only). Deliberate misfires: an unquoted
# comment-like token in code; a /* opener whose closing fence is outside the text, which takes the
# code below it as the block's body.
#
# The scan's state, set before the first line and cleared by cf_reset:
#   cf_fam, cf_raw   the family, and 1 when \ has no meaning inside '…' (sh and YAML)
#   cf_ag            1 in agentic mode
#   cf_all           1 when agentic mode names, besides every block it names without it, every
#                    block that is not noise, in slot cf_nb with cf_kind 1; only the list sets it
#   cf_cap          how many named blocks keep a slot in default mode
#   cf_pub           1 when the file is a public entry
#   cf_path          the file on disk, read for anchors and for the line under a doc comment
#   cf_nr            the line number in the side-2 text of the line given to cf_process, for
#                    cf_first and the shebang test
# A named block i keeps: cf_txt[i] its quoted text, cf_anc[i] its anchor, cf_first[i] its first
# line, cf_shape[i] its kind (cf_shape_of), cf_kind[i] (agentic) 0 or 2 as cf_block returns.

# The comment family of a path by its extension: "c" for ts, tsx, js, jsx, mjs and cjs; "raw" for
# sh, yml and yaml, the hash family where \ inside '…' has no meaning; "hash" for py; "" for any
# other. Markdown has none: the rule governs comments in code, and prose docs are the review's.
function cf_lang(path) {
	if (path ~ /\.(ts|tsx|js|jsx|mjs|cjs)$/) return "c"
	if (path ~ /\.(sh|yml|yaml)$/) return "raw"
	if (path ~ /\.py$/) return "hash"
	return ""
}

# 1 for a path in a node_modules or dist folder, at its start or below another folder.
function cf_excluded(path) {
	return path ~ /^(node_modules|dist)\// || path ~ /\/(node_modules|dist)\//
}

function cf_init() {
	CF_SQ = sprintf("%c", 39); CF_ARROW = "  \342\206\222 "
	CF_LINECAP = 12; CF_WIDTH = 200; CF_ANCHORCAP = 10
	cf_reset()
}

function cf_reset() {
	cf_old_in = 0; cf_new_in = 0; cf_bn = 0; cf_bprose = 0; cf_fired = 0; cf_coll = 0
	cf_trail = ""; cf_bmid = 0; cf_loaded = 0; cf_indexed = 0; cf_nb = 0; cf_nL = 0; cf_bline = 0
	split("", cf_braw); split("", cf_seen); split("", cf_kind); split("", cf_txt)
	split("", cf_anc); split("", cf_ancn); split("", cf_lastc); split("", cf_tkey)
	split("", cf_under); split("", cf_L); split("", cf_dcnt); split("", cf_dat)
	split("", cf_first); split("", cf_shape)
}

function cf_is_comment(line,   t, c2) {
	t = cf_trim(line)
	if (t == "") return 0
	if (cf_fam == "hash") return substr(t, 1, 1) == "#"
	if (substr(t, 1, 2) == "//") return 1
	if (substr(t, 1, 2) == "/*") return 1
	if (substr(t, 1, 3) == "{/*") return 1
	if (t == "*") return 1
	# A bare star needs a following space, tab or slash, or a generator method
	# ("  *values() {") reads as a JSDoc continuation. This star form is the only thing
	# that classifies a JSDoc body line whose opener is outside the payload — the
	# commonest real edit — so it must stay.
	c2 = substr(t, 2, 1)
	if (substr(t, 1, 1) == "*" && (c2 == " " || c2 == "\t" || c2 == "/")) return 1
	return 0
}

# Noise is judged on the prose, not the syntax. The accepted consequence of anchoring pragmas
# to the start of the body is that prose which opens with a pragma name stays
# indistinguishable from the directive itself.
function cf_is_noise(line,   t, b) {
	t = cf_trim(line)
	if (substr(t, 1, 2) == "#!") return 1
	if (index(line, "------") > 0 || index(line, "======") > 0) return 1
	b = cf_body(line, cf_fam)
	if (b == "") return 1
	if (cf_directive(b)) return 1
	if (b !~ /[A-Za-z0-9]/) return 1
	return 0
}

# Length-preserving quote blanking: an index into the blanked line still points into the
# real one. Handles backslash escapes — except inside a raw single-quoted span (sh/YAML),
# where \ has no meaning; an escape pair becomes two spaces so length is preserved.
function cf_blank_quotes(line,   out, i, n, ch, q) {
	out = ""; q = ""; n = length(line); i = 1
	while (i <= n) {
		ch = substr(line, i, 1)
		if (q == "") {
			out = out ch
			if (ch == "\"" || ch == CF_SQ || ch == "`") q = ch
			i++
		} else if (ch == "\\" && !(q == CF_SQ && cf_raw == 1)) {
			if (i < n) { out = out "  "; i += 2 } else { out = out " "; i++ }
		} else if (ch == q) {
			out = out ch; q = ""; i++
		} else {
			out = out " "; i++
		}
	}
	return out
}

# Where the first comment starts on a code line, or 0. The scan is skipped entirely past
# 1000 characters; a cheap index() pre-check runs before paying for cf_blank_quotes. Hash
# family requires whitespace before the # (or $# reads as a comment; cost: x=1#note is
# missed, same as sh and YAML require). C family: on /*, the terminator search starts
# after the opener (or /*/ finds its own slash); a block closing mid-line with code after
# it sets cf_mid to the column of its closing slash, so the caller quotes the comment
# without that code; one closing at end of line, white space and a carriage return after
# it, is a trailing comment and leaves cf_mid 0.
function cf_inline_at(line,   n, b, j, s1, s2, pos, cl, prev, k) {
	cf_mid = 0
	n = length(line)
	if (n > 1000) return 0
	if (cf_fam == "hash") {
		if (index(line, "#") == 0) return 0
		b = cf_blank_quotes(line)
		j = 1
		while (j <= n) {
			k = index(substr(b, j), "#")
			if (k == 0) return 0
			pos = j + k - 1
			if (pos > 1) {
				prev = substr(b, pos - 1, 1)
				if (prev == " " || prev == "\t") return pos
			}
			j = pos + 1
		}
		return 0
	}
	if (index(line, "//") == 0 && index(line, "/*") == 0) return 0
	b = cf_blank_quotes(line)
	s1 = index(b, "//")
	s2 = index(b, "/*")
	if (s1 == 0 && s2 == 0) return 0
	if (s2 == 0 || (s1 > 0 && s1 < s2)) return s1
	cl = index(substr(b, s2 + 2), "*/")
	if (cl > 0 && cf_eol(substr(line, s2 + 3 + cl)) != "") cf_mid = s2 + 2 + cl
	return s2
}

# Whether comment text that begins with /* leaves a block open past this line. Scans RAW
# text: quotes inside a comment are prose, not strings.
function cf_raw_leaves_open(text,   j, n, r, s1, s2, cl) {
	if (cf_fam != "c") return 0
	j = 1; n = length(text)
	while (j <= n) {
		r = substr(text, j)
		s1 = index(r, "//")
		s2 = index(r, "/*")
		if (s2 == 0) return 0
		if (s1 > 0 && s1 < s2) return 0
		j = j + s2 + 1
		cl = index(substr(text, j), "*/")
		if (cl == 0) return 1
		j = j + cl + 1
	}
	return 0
}

function cf_set_in(side, v) { if (side == 1) cf_old_in = v; else cf_new_in = v }
function cf_get_in(side) { return (side == 1) ? cf_old_in : cf_new_in }

function cf_note(side, text,   key) {
	key = cf_trim(text)
	if (side == 1) { cf_seen[key] = 1; return }
	if (cf_bn == 0) cf_bline = cf_nr
	cf_bn++
	cf_braw[cf_bn] = key
	if (cf_ag) { if (!(key in cf_seen)) cf_bprose = 1 }
	else if (!(key in cf_seen) && !cf_is_noise(text)) cf_bprose = 1
}

# A quoted line is shown without the carriage return of a CRLF line: a comment line as its LF
# twin's trimmed text (cf_eol), a code line with its final carriage return dropped (cf_nocr).
function cf_nocr(s) { sub(/\r$/, "", s); return s }

function cf_cut(l) {
	if (length(l) > CF_WIDTH) return substr(l, 1, CF_WIDTH) " \342\200\246"
	return l
}

# The kind of the block being flushed, by its shape: doc (a c-family block opening with /** that
# is no empty /**/), multi-line (more than one line), trailing (after code on its line), line.
function cf_shape_of(   t) {
	t = cf_braw[1]
	if (cf_fam == "c" && substr(t, 1, 3) == "/**" && substr(t, 4, 1) != "/") return "doc"
	if (cf_bn > 1) return "multi-line"
	if (cf_trail != "") return "trailing"
	return "line"
}

# A named block is held until the end: the code under it arrives on later lines. A trailing
# comment anchors on its own whole line (cf_trail, set by cf_code_line); a leading one opens
# cf_coll, which cf_anchor_line fills from the lines that follow. Any block, named or not, ends
# the collection of the previous block.
#
# Default mode holds the first cf_cap named blocks in slots 1..cf_cap. Agentic mode holds every
# block that fits no form (fit 0) or waits on its line under (fit 2) in slot cf_nb, as the end
# decides the count; with cf_all it holds there also every block with a line that is no noise.
function cf_flush(   i, shown, l, s, k, fit) {
	if (cf_bn == 0) return
	cf_coll = 0
	k = 0
	if (cf_all) {
		for (i = 1; i <= cf_bn; i++) if (!cf_is_noise(cf_braw[i])) { cf_nb++; k = cf_nb; cf_kind[k] = 1; break }
		if (!k && cf_bprose) {
			fit = cf_block(cf_bn, cf_braw, cf_fam, cf_bmid ? 2 : (cf_trail != ""), cf_pub)
			if (fit != 1) { cf_nb++; k = cf_nb; cf_kind[k] = fit }
		}
	} else if (cf_ag) {
		if (cf_bprose) {
			fit = cf_block(cf_bn, cf_braw, cf_fam, cf_bmid ? 2 : (cf_trail != ""), cf_pub)
			if (fit != 1) { cf_nb++; k = cf_nb; cf_kind[k] = fit }
		}
	} else if (cf_bprose) {
		cf_fired++
		if (cf_fired <= cf_cap) k = cf_fired
	}
	if (k) {
		s = (cf_bn == 1) ? "[1 line]\n" : sprintf("[%d lines]\n", cf_bn)
		shown = (cf_bn < CF_LINECAP) ? cf_bn : CF_LINECAP
		for (i = 1; i <= shown; i++) s = s "    " cf_cut(cf_eol(cf_braw[i])) "\n"
		if (cf_bn > CF_LINECAP) s = s sprintf("    \342\200\246 (%d more lines)\n", cf_bn - CF_LINECAP)
		cf_txt[k] = s
		cf_anc[k] = ""; cf_ancn[k] = 0
		cf_lastc[k] = cf_braw[cf_bn]
		cf_first[k] = cf_bline; cf_shape[k] = cf_shape_of()
		if (cf_trail != "") { cf_anc[k] = CF_ARROW cf_cut(cf_trail) "\n"; cf_ancn[k] = 1; cf_tkey[k] = cf_braw[1] }
		else { cf_coll = k; cf_tkey[k] = "" }
	}
	for (i = 1; i <= cf_bn; i++) delete cf_braw[i]
	cf_bn = 0; cf_bprose = 0; cf_trail = ""; cf_bmid = 0
}

# Appends a code line to the anchor of the open leading block. A blank line, a comment line or
# CF_ANCHORCAP lines end it. A code line that carries a comment ends it too: it is the anchor's
# last line when it is the first line under the block, and is left to that comment otherwise.
function cf_anchor_line(line,   stop) {
	if (cf_coll == 0) return
	if (!(cf_coll in cf_under)) cf_under[cf_coll] = line
	if (cf_trim(line) == "" || cf_ancn[cf_coll] >= CF_ANCHORCAP) { cf_coll = 0; return }
	stop = (cf_inline_at(line) > 0)
	if (stop && cf_ancn[cf_coll] > 0) { cf_coll = 0; return }
	cf_anc[cf_coll] = cf_anc[cf_coll] CF_ARROW cf_cut(cf_nocr(line)) "\n"
	cf_ancn[cf_coll]++
	if (stop) cf_coll = 0
}

# The text can end mid-line or before any code follows, so the file on disk (an edit has already
# landed) is the better source when it matches. A leading block is found by its last line, a
# trailing one by its comment text; either must occur exactly once in the file, or the anchor from
# the text stands. An ambiguous match anchors nothing rather than guess.
function cf_load_disk(   line) {
	if (cf_loaded) return
	cf_loaded = 1; cf_nL = 0
	if (cf_path != "") {
		while ((getline line < cf_path) > 0 && cf_nL < 50000) { cf_nL++; cf_L[cf_nL] = line }
		close(cf_path)
	}
}

function cf_disk_anchor(i,   k, hit, where, a, c, key, stop) {
	cf_load_disk()
	if (cf_nL == 0) return
	hit = 0
	if (cf_tkey[i] != "") {
		for (k = 1; k <= cf_nL; k++) if (index(cf_L[k], cf_tkey[i]) > 0) { hit++; where = k }
		if (hit != 1) return
		cf_anc[i] = CF_ARROW cf_cut(cf_trim(cf_nocr(cf_L[where]))) "\n"; cf_ancn[i] = 1
		return
	}
	for (k = 1; k <= cf_nL; k++) if (cf_trim(cf_L[k]) == cf_lastc[i]) { hit++; where = k }
	if (hit != 1) return
	a = ""; c = 0
	for (k = where + 1; k <= cf_nL; k++) {
		if (cf_trim(cf_L[k]) == "" || cf_is_comment(cf_L[k]) || c >= CF_ANCHORCAP) break
		stop = (cf_inline_at(cf_L[k]) > 0)
		if (stop && c > 0) break
		a = a CF_ARROW cf_cut(cf_nocr(cf_L[k])) "\n"; c++
		if (stop) break
	}
	cf_anc[i] = a; cf_ancn[i] = c
}

# Indexes the disk lines once by their trimmed text: cf_dcnt counts each text, cf_dat holds its
# last line number.
function cf_index_disk(   k, t) {
	if (cf_indexed) return
	cf_indexed = 1
	cf_load_disk()
	for (k = 1; k <= cf_nL; k++) { t = cf_trim(cf_L[k]); cf_dcnt[t]++; cf_dat[t] = k }
}

# Whether the line under doc-comment block i starts with export: the disk line under the unique
# match of its last line (none under it: 0), else the line under it in the text, else 1: an
# undetermined line leans to silence.
function cf_under_fits(i,   key, where) {
	cf_index_disk()
	key = cf_lastc[i]
	if ((key in cf_dcnt) && cf_dcnt[key] == 1) {
		where = cf_dat[key]
		return (where < cf_nL) ? cf_export(cf_L[where + 1]) : 0
	}
	if (i in cf_under) return cf_export(cf_under[i])
	return 1
}

function cf_code_line(side, line,   p, o, e, text, t) {
	o = 0
	while ((p = cf_inline_at(substr(line, o + 1))) > 0) {
		e = cf_mid; p += o
		text = e ? substr(line, p, e + o - p + 1) : substr(line, p)
		if (side == 2 && cf_trim(substr(line, 1, p - 1)) != "") cf_trail = cf_trim(cf_nocr(line))
		cf_note(side, text)
		t = cf_trim(text)
		if (!e && cf_fam == "c" && substr(t, 1, 2) == "/*" && cf_raw_leaves_open(t)) { cf_set_in(side, 1); return }
		if (side == 2) { cf_bmid = (e > 0); cf_flush() }
		if (!e) return
		o += e
	}
}

function cf_process(side, line,   t, e, part, rest) {
	if (cf_fam == "hash" && !cf_get_in(side) && substr(line, 1, 2) == "#!" && (cf_ag || (side == 2 && cf_nr == 1))) {
		if (side == 2) { cf_flush(); cf_anchor_line(line) }
		return
	}
	if (cf_get_in(side)) {
		e = (cf_fam == "c") ? index(line, "*/") : 0
		if (e == 0) { cf_note(side, line); return }
		part = substr(line, 1, e + 1)
		cf_note(side, part)
		cf_set_in(side, 0)
		if (side == 2) cf_flush()
		rest = substr(line, e + 2)
		if (cf_trim(rest) != "") cf_code_line(side, rest)
		return
	}
	if (cf_is_comment(line)) {
		t = cf_trim(line)
		if (cf_ag && cf_directive_line(line, cf_fam) && !cf_raw_leaves_open(t)) {
			if (side == 2) { cf_flush(); if (cf_coll && !(cf_coll in cf_under)) cf_under[cf_coll] = line; cf_coll = 0 }
			cf_note(side, line)
			if (side == 2) cf_flush()
			e = (cf_fam == "c" && substr(t, 1, 2) != "//") ? index(line, "*/") : 0
			if (e) cf_code_line(side, substr(line, e + 2))
			return
		}
		cf_note(side, line)
		if (cf_fam == "c" && (substr(t, 1, 2) == "/*" || substr(t, 1, 3) == "{/*")) {
			if (cf_raw_leaves_open(t)) cf_set_in(side, 1)
		}
		return
	}
	if (side == 2) { cf_flush(); cf_anchor_line(line) }
	cf_code_line(side, line)
}

# ── Entry point CF_MAIN=hook: one edit ───────────────────────────────────────────────────────
#
# stdin holds three parts, each a line with a count n and then n lines: the edited file's path,
# the old side and the new side of the edit, as comment-style-reminder.sh's jq writes them. The
# path's lines are joined by line breaks and its trailing line breaks dropped. A path that is empty
# or of no family stops the scan with no output. Otherwise one command, whose values all come from
# the environment (CLAUDE_PROJECT_DIR, CF_FILTER the comments.jq file, HOOK_CONFIG the config),
# prints the project root as cd and pwd give it, then as pwd -P gives it with no link in it, and
# then the filter's line: agentic, a tab and the globs is agentic mode; any other line, none, or no
# readable filter is default mode. The path relative to the first of the two roots it lies under
# (the path itself when it lies under neither) stops the scan with no output when it is in an
# excluded folder, and is matched against the globs. A path spelled through a link under a root
# spelled without one lies under neither.
#
# Output, only when a block is named: the count of named blocks, the mode (default or agentic),
# the number of lines of the relative path, those lines, then the named blocks, each its text and
# its anchor, a blank line between two, at most cf_cap (3 in default mode, 20 in agentic), and a
# last line counting the rest. In agentic mode a block that waits on its line under is named only
# when cf_under_fits says no.
function cf_hook_record(line,   f, lang, cmd, root, phys, fl, globs) {
	if (cf_hk_left > 0) {
		cf_hk_left--
		if (cf_hk_part == 3) { cf_nr = ++cf_hk_nr; cf_process(2, line); return }
		if (cf_hk_part == 2) { cf_process(1, line); return }
		cf_hk_path = (cf_hk_np++ ? cf_hk_path "\n" : "") line
		if (cf_hk_left > 0) return
	} else {
		cf_hk_part++
		cf_hk_left = line + 0
		if (cf_hk_part != 1 || cf_hk_left > 0) return
	}
	f = cf_hk_path
	sub(/\n+$/, "", f)
	if (f == "" || (lang = cf_lang(f)) == "") { cf_hk_stop = 1; exit }
	cf_fam = (lang == "c") ? "c" : "hash"
	cf_raw = (lang == "raw")
	cmd = "r=$(cd \"$CLAUDE_PROJECT_DIR\" 2>/dev/null && pwd) || r=; printf '%s\\n' \"$r\"; " \
		"r=$(cd \"$CLAUDE_PROJECT_DIR\" 2>/dev/null && pwd -P) || r=; printf '%s\\n' \"$r\"; " \
		"[ -r \"$CF_FILTER\" ] && exec jq -r -s -f \"$CF_FILTER\" \"$HOOK_CONFIG\" 2>/dev/null"
	root = ""; phys = ""; fl = ""
	if ((cmd | getline root) > 0) {
		if ((cmd | getline phys) <= 0) phys = ""
		else if ((cmd | getline fl) <= 0) fl = ""
	} else root = ""
	close(cmd)
	if (fl ~ /^agentic./) { cf_ag = 1; globs = substr(fl, 9) } else { cf_ag = 0; globs = "[]" }
	cf_cap = cf_ag ? 20 : 3
	cf_hk_rel = f
	if (root != "" && index(f, root "/") == 1) cf_hk_rel = substr(f, length(root) + 2)
	else if (phys != "" && index(f, phys "/") == 1) cf_hk_rel = substr(f, length(phys) + 2)
	if (cf_excluded(cf_hk_rel)) { cf_hk_stop = 1; exit }
	cf_pub = cf_ag ? cf_public(globs, cf_hk_rel) : 0
	cf_path = f
	cf_hk_go = 1
}

function cf_hook_end(   i, shown, out, n) {
	if (!cf_hk_go || cf_hk_stop) return
	cf_flush()
	out = ""
	if (cf_ag) {
		for (i = 1; i <= cf_nb; i++) {
			if (cf_kind[i] == 2 && cf_under_fits(i)) continue
			cf_fired++
			if (cf_fired > cf_cap) continue
			cf_disk_anchor(i)
			if (cf_fired > 1) out = out "\n"
			out = out cf_txt[i] cf_anc[i]
		}
	} else {
		shown = (cf_fired < cf_cap) ? cf_fired : cf_cap
		for (i = 1; i <= shown; i++) {
			cf_disk_anchor(i)
			if (i > 1) out = out "\n"
			out = out cf_txt[i] cf_anc[i]
		}
	}
	if (cf_fired == 0) return
	if (cf_fired > cf_cap) out = out sprintf("\n  \342\200\246 and %d more.\n", cf_fired - cf_cap)
	n = gsub(/\n/, "\n", cf_hk_rel) + 1
	printf "%d\n%s\n%d\n%s\n%s", cf_fired, (cf_ag ? "agentic" : "default"), n, cf_hk_rel, out
}

# ── Entry point CF_MAIN=list: whole files ────────────────────────────────────────────────────
#
# stdin holds one path per line, relative to the working directory, as git ls-files prints it
# with core.quotePath false: a path git quotes is unquoted to read the file and printed as git
# quotes it. A path in an excluded folder or of no family is skipped, and so is a file that cannot
# be read. -v CF_AG=1 is agentic mode, the public-entry globs in the environment as CF_GLOBS (a
# compact JSON array); any other CF_AG is default mode. With -v CF_ALL=1 agentic mode names every
# block it names without it and every other block that is not noise by cf_is_noise, so only a
# block of noise that fits a form, such as a directive that fits form 3, stays unnamed; the block
# grouping stays agentic; default mode ignores CF_ALL. Each file is scanned as the reminder scans
# a Write of its text: every comment is new, no cap, and the text ends with the empty line a
# Write's text ends with. Output: one row per named block, <path>:<first line><TAB><kind>, in input
# order and then line order.
function cf_unquote(s,   n, i, c, out) {
	n = length(s)
	if (n < 2 || substr(s, 1, 1) != "\"" || substr(s, n, 1) != "\"") return s
	out = ""
	for (i = 2; i < n; i++) {
		c = substr(s, i, 1)
		if (c != "\\") { out = out c; continue }
		c = substr(s, ++i, 1)
		if (c ~ /[0-7]/) {
			out = out sprintf("%c", c * 64 + substr(s, i + 1, 1) * 8 + substr(s, i + 2, 1))
			i += 2
		} else if (c == "a") out = out "\007"
		else if (c == "b") out = out "\b"
		else if (c == "t") out = out "\t"
		else if (c == "n") out = out "\n"
		else if (c == "v") out = out "\v"
		else if (c == "f") out = out "\f"
		else if (c == "r") out = out "\r"
		else out = out c
	}
	return out
}

function cf_list_file(entry,   path, lang, line, n, r, i) {
	path = cf_unquote(entry)
	if (path == "" || cf_excluded(path) || (lang = cf_lang(path)) == "") return
	cf_reset()
	cf_fam = (lang == "c") ? "c" : "hash"
	cf_raw = (lang == "raw")
	cf_ag = (CF_AG == 1)
	cf_all = cf_ag && (CF_ALL == 1)
	cf_cap = 2147483647
	cf_pub = cf_ag ? cf_public(ENVIRON["CF_GLOBS"], path) : 0
	cf_path = path
	n = 0
	while ((r = (getline line < path)) > 0) { cf_nr = ++n; cf_process(2, line) }
	close(path)
	if (r < 0) return
	cf_nr = n + 1
	cf_process(2, "")
	cf_flush()
	if (cf_ag) {
		for (i = 1; i <= cf_nb; i++)
			if (!(cf_kind[i] == 2 && cf_under_fits(i))) printf "%s:%d\t%s\n", entry, cf_first[i], cf_shape[i]
	} else {
		for (i = 1; i <= cf_fired; i++) printf "%s:%d\t%s\n", entry, cf_first[i], cf_shape[i]
	}
}

BEGIN { if (CF_MAIN == "hook" || CF_MAIN == "list") cf_init() }
CF_MAIN == "hook" { cf_hook_record($0) }
CF_MAIN == "list" { cf_list_file($0) }
END { if (CF_MAIN == "hook") cf_hook_end() }
