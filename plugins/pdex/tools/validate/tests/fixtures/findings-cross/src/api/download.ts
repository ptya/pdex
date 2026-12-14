import { RETRY_LIMIT } from "../config/limits.ts";

export async function download(url: string, get: (u: string) => Promise<Response>) {
  let attempt = 0;
  for (;;) {
    const res = await get(url);
    if (res.ok) return res;
    attempt++;
    if (attempt >= RETRY_LIMIT) throw new Error(`download failed after ${attempt} attempts`);
  }
}
