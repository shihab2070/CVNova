// Integration checks for the zero-dependency Node web server.
import test, { before, after } from 'node:test';
import assert from 'node:assert/strict';
import { createServer as createNetServer } from 'node:net';
import { spawn } from 'node:child_process';

let child;
let baseUrl;
let output = '';

async function unusedPort() {
  const probe = createNetServer();
  await new Promise((resolve, reject) => {
    probe.once('error', reject);
    probe.listen(0, '127.0.0.1', resolve);
  });
  const { port } = probe.address();
  await new Promise((resolve) => probe.close(resolve));
  return port;
}

before(async () => {
  const port = await unusedPort();
  baseUrl = `http://127.0.0.1:${port}`;
  child = spawn(process.execPath, ['server.js'], {
    cwd: new URL('..', import.meta.url),
    env: { ...process.env, PORT: String(port), HOST: '127.0.0.1' },
    stdio: ['ignore', 'pipe', 'pipe']
  });
  child.stdout.on('data', (chunk) => { output += chunk.toString(); });
  child.stderr.on('data', (chunk) => { output += chunk.toString(); });

  let ready = false;
  for (let attempt = 0; attempt < 60; attempt += 1) {
    if (child.exitCode !== null) break;
    try {
      const response = await fetch(baseUrl);
      if (response.status === 200) { ready = true; break; }
    } catch {}
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  assert.ok(ready, `server did not start successfully. Output: ${output}`);
});

after(() => {
  if (child && child.exitCode === null) child.kill();
});

test('serves the home page and security headers', async () => {
  const response = await fetch(baseUrl);
  assert.equal(response.status, 200);
  assert.match(response.headers.get('content-type') || '', /text\/html/);
  assert.equal(response.headers.get('x-content-type-options'), 'nosniff');
  assert.equal(response.headers.get('x-frame-options'), 'SAMEORIGIN');
  assert.match(response.headers.get('content-security-policy') || '', /https:\/\/ipwho\.is/);
});

test('serves clean page URLs', async () => {
  const response = await fetch(`${baseUrl}/pricing`);
  assert.equal(response.status, 200);
  assert.match(await response.text(), /pricing/i);
});

test('redirects .html URLs and preserves query parameters', async () => {
  const response = await fetch(`${baseUrl}/pricing.html?source=test`, { redirect: 'manual' });
  assert.equal(response.status, 301);
  assert.equal(response.headers.get('location'), '/pricing?source=test');
});

test('rejects unsupported HTTP methods', async () => {
  const response = await fetch(baseUrl, { method: 'POST' });
  assert.equal(response.status, 405);
  assert.equal(response.headers.get('allow'), 'GET, HEAD');
});

test('does not expose hidden configuration paths', async () => {
  const response = await fetch(`${baseUrl}/.env`);
  assert.equal(response.status, 404);
});
