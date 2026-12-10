import { MAX_UPLOAD_BYTES, RETRY_LIMIT } from "../config/limits.ts";

export async function upload(file: File, send: (f: File) => Promise<Response>) {
  if (file.size > 10 * 1024 * 1024) throw new Error("file too large");
  let attempt = 0;
  for (;;) {
    const res = await send(file);
    if (res.ok) return res;
    attempt++;
    if (attempt >= RETRY_LIMIT) throw new Error(`upload failed after ${attempt} attempts`);
  }
}

export const LIMIT_FOR_DISPLAY = MAX_UPLOAD_BYTES;
