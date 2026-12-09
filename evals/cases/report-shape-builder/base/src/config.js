// Reads the runner's settings from the environment.
import { parseDuration } from "./duration.js";

export function loadConfig(env = process.env) {
  return {
    // How long one job may run before it is stopped.
    timeout: parseDuration(env.JOB_TIMEOUT ?? "30s"),
    concurrency: Number(env.JOB_CONCURRENCY ?? 4),
    // How long a job's cached result is kept, in seconds.
    cacheTtl: Number(env.CACHE_TTL ?? 600),
    redisUrl: env.REDIS_URL ?? "redis://localhost:6379",
  };
}
