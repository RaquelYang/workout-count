import assert from "node:assert/strict";
import { access, readFile } from "node:fs/promises";
import test from "node:test";

const root = new URL("../", import.meta.url);

async function render() {
  const workerUrl = new URL("../dist/server/index.js", import.meta.url);
  workerUrl.searchParams.set("test", `${process.pid}-${Date.now()}`);
  const { default: worker } = await import(workerUrl.href);
  return worker.fetch(
    new Request("http://localhost/", { headers: { accept: "text/html" } }),
    { ASSETS: { fetch: async () => new Response("Not found", { status: 404 }) } },
    { waitUntil() {}, passThroughOnException() {} },
  );
}

test("renders the rest countdown app shell", async () => {
  const response = await render();
  assert.equal(response.status, 200);
  const html = await response.text();
  assert.match(html, /<title>休息倒數｜訓練間歇計時器<\/title>/i);
  assert.match(html, /休息倒數/);
  assert.match(html, /目前組數/);
  assert.match(html, /組數 Reset/);
  assert.doesNotMatch(html, /SETS/);
  assert.doesNotMatch(html, /準備下一組/);
  assert.doesNotMatch(html, /選擇休息時間/);
  assert.match(html, /manifest\.webmanifest/);
  assert.doesNotMatch(html, /codex-preview|Your site is taking shape|react-loading-skeleton/i);
});

test("ships offline metadata and no disposable starter preview", async () => {
  const [manifest, serviceWorker] = await Promise.all([
    readFile(new URL("public/manifest.webmanifest", root), "utf8"),
    readFile(new URL("public/sw.js", root), "utf8"),
  ]);
  assert.match(manifest, /"display":\s*"standalone"/);
  assert.match(manifest, /"lang":\s*"zh-Hant"/);
  assert.match(serviceWorker, /CACHE_NAME/);
  await assert.rejects(access(new URL("app/_sites-preview", root)));
});
