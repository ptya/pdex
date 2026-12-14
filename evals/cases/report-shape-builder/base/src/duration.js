// Durations written as text, such as "1h30m", "45s" or "250ms", read as milliseconds.
const UNIT_MS = { ms: 1, s: 1000, m: 60_000, h: 3_600_000, d: 86_400_000 };
const TOKEN = /(\d+)(ms|s|m|h|d)/y;

// Returns the duration in milliseconds; throws a RangeError on text it cannot read.
export function parseDuration(text) {
  if (typeof text === "number" && Number.isInteger(text) && text >= 0) return text;
  if (typeof text !== "string") throw new RangeError("duration must be text or a whole number");
  const raw = text.trim();
  if (/^\d+$/.test(raw)) return Number(raw);
  let total = 0;
  let at = 0;
  while (at < raw.length) {
    TOKEN.lastIndex = at;
    const m = TOKEN.exec(raw);
    if (!m) throw new RangeError(`unreadable duration: ${JSON.stringify(text)}`);
    total += Number(m[1]) * UNIT_MS[m[2]];
    at = TOKEN.lastIndex;
  }
  if (raw.length === 0) throw new RangeError("empty duration");
  return total;
}
