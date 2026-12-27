import test from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

function walk(dir) {
  return readdirSync(dir).flatMap((name) => {
    const full = path.join(dir, name);
    return statSync(full).isDirectory() ? walk(full) : [full];
  });
}

test('all local script and stylesheet references point to existing files', () => {
  const htmlFiles = readdirSync(root).filter((name) => name.endsWith('.html'));
  const missing = [];

  for (const file of htmlFiles) {
    const html = readFileSync(path.join(root, file), 'utf8');
    const tags = html.match(/<(?:script|link)\b[^>]*>/gi) || [];
    for (const tag of tags) {
      const match = tag.match(/\b(?:src|href)\s*=\s*["']([^"']+)["']/i);
      if (!match) continue;
      const raw = match[1].trim();
      if (!raw || /^(?:[a-z]+:|\/\/|#|data:)/i.test(raw)) continue;
      const clean = decodeURIComponent(raw.split(/[?#]/, 1)[0]);
      if (!clean || clean === './' || clean.endsWith('/')) continue;
      const target = path.resolve(root, clean.replace(/^\//, ''));
      if (!target.startsWith(root + path.sep) || !statExists(target)) {
        missing.push(file + ' -> ' + raw);
      }
    }
  }

  assert.deepEqual(missing, [], 'Missing local assets: ' + missing.join(', '));
});

function statExists(file) {
  try { return statSync(file).isFile(); } catch { return false; }
}

test('all first-party JavaScript files parse without syntax errors', () => {
  const files = [...walk(path.join(root, 'js')), path.join(root, 'sw.js')].filter((file) => file.endsWith('.js'));
  const failures = [];
  for (const file of files) {
    try {
      execFileSync(process.execPath, ['--input-type=module', '--check'], {
        input: readFileSync(file, 'utf8'),
        stdio: ['pipe', 'pipe', 'pipe']
      });
    } catch (error) {
      failures.push(path.relative(root, file) + ': ' + String(error.stderr || error.message));
    }
  }
  assert.deepEqual(failures, [], failures.join('\n'));
});

test('PWA manifest icon files exist', () => {
  const manifest = JSON.parse(readFileSync(path.join(root, 'manifest.json'), 'utf8'));
  for (const icon of manifest.icons || []) {
    assert.equal(statExists(path.resolve(root, icon.src)), true, 'Missing PWA icon: ' + icon.src);
  }
});

test('builder and AI CV do not require a photo', () => {
  const builder = readFileSync(path.join(root, 'builder.html'), 'utf8');
  const aiPage = readFileSync(path.join(root, 'ai-cv.html'), 'utf8');
  const aiScript = readFileSync(path.join(root, 'js', 'ai-cv.js'), 'utf8');
  assert.match(builder, /Optional\. JPG \/ PNG/);
  assert.match(aiPage, /Adding a photo is optional/);
  assert.doesNotMatch(aiScript, /archivePhoto/);
  assert.doesNotMatch(aiScript, /hasPhoto\(\)/);
});
