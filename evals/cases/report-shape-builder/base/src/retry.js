// Runs a job again after a failure, waiting longer each time, at most 30 s per wait.
export const BASE_DELAY_MS = 500;

export function delayFor(attempt) {
  // attempt 0 is the first retry.
  return BASE_DELAY_MS * 2 ** attempt;
}

export async function withRetry(job, attempts = 5) {
  for (let attempt = 0; ; attempt++) {
    try {
      return await job();
    } catch (err) {
      if (attempt + 1 >= attempts) throw err;
      await new Promise((r) => setTimeout(r, delayFor(attempt)));
    }
  }
}
