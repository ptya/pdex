// Needs a Redis server at REDIS_URL (default redis://localhost:6379).
import { test } from "node:test";
import assert from "node:assert/strict";
import { createClient } from "redis";
import { loadConfig } from "../../src/config.js";

test("a cached result expires after cacheTtl", async () => {
  const config = loadConfig({ CACHE_TTL: "2s" });
  const client = createClient({ url: config.redisUrl });
  await client.connect();
  await client.set("job:1", "done", { PX: config.cacheTtl });
  assert.equal(await client.get("job:1"), "done");
  await new Promise((r) => setTimeout(r, 2100));
  assert.equal(await client.get("job:1"), null);
  await client.quit();
});
