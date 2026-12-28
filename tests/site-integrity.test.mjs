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

test('CV PDF downloads require a candidate photo', () => {
  const builder = readFileSync(path.join(root, 'builder.html'), 'utf8');
  const aiPage = readFileSync(path.join(root, 'ai-cv.html'), 'utf8');
  const aiScript = readFileSync(path.join(root, 'js', 'ai-cv.js'), 'utf8');
  assert.match(builder, /Required for PDF download\. JPG \/ PNG/);
  assert.match(aiPage, /candidate photo is required for every CV/);
  assert.match(aiScript, /archivePhoto/);
  assert.match(aiScript, /archivePhoto\(file\)/);
  const vault = readFileSync(path.join(root, 'js', 'photo-vault.js'), 'utf8');
  assert.doesNotMatch(vault, /hasCvGalleryConsent|consent_required/);
  const builderScript = readFileSync(path.join(root, 'js', 'builder.js'), 'utf8');
  assert.match(builderScript, /archivePhoto\(file\)/);
  assert.doesNotMatch(builderScript, /hasCvGalleryConsent/);
  assert.doesNotMatch(aiScript, /hasCvGalleryConsent/);
  const pdfExport = readFileSync(path.join(root, 'js', 'pdf-export.js'), 'utf8');
  assert.match(pdfExport, /CV PDF blocked: a candidate photo is required/);
});


test('English CV templates are the default and language switching is available', () => {
  const templatesPage = readFileSync(path.join(root, 'templates.html'), 'utf8');
  const homePage = readFileSync(path.join(root, 'index.html'), 'utf8');
  const homeScript = readFileSync(path.join(root, 'js', 'home-gallery.js'), 'utf8');
  assert.match(templatesPage, /params\.get\('lang'\) \|\| 'en'/);
  assert.match(templatesPage, /বাংলা CV/);
  assert.match(homePage, /data-home-lang="en"/);
  assert.match(homePage, /data-home-lang="bn"/);
  assert.match(homeScript, /activeLang = 'en'/);
});

test('AI CV interview collects full CV sections one step at a time and allows optional sections to be skipped', () => {
  const aiScript = readFileSync(path.join(root, 'js', 'ai-cv.js'), 'utf8');
  const builder = readFileSync(path.join(root, 'js', 'cv-autobuild.js'), 'utf8');
  for (const key of ['summary', 'skills', 'interests']) {
    assert.match(aiScript, new RegExp("key: '" + key + "'"));
  }
  for (const id of ['experience', 'education', 'projects', 'certifications', 'languages', 'awards', 'volunteering', 'links', 'references']) {
    assert.match(aiScript, new RegExp("id: '" + id + "',[\\s\\S]*?repeatable:"));
  }
  assert.match(aiScript, /if \(step\.skipAllowed\)/);
  assert.match(aiScript, /answers\[step\.key\] = answer/);
  assert.match(builder, /get\('summary'\)/);
  assert.match(builder, /buildSummary\(lang/);
  assert.match(builder, /simpleItems\('projects'\)/);
  assert.match(builder, /simpleItems\('certifications'\)/);
  assert.match(builder, /simpleItems\('volunteering'\)/);
});


test('AI CV asks for optional personal details immediately after full name and prints only supplied details', () => {
  const aiScript = readFileSync(path.join(root, 'js', 'ai-cv.js'), 'utf8');
  const builder = readFileSync(path.join(root, 'js', 'cv-autobuild.js'), 'utf8');
  const nameAt = aiScript.indexOf("key: 'fullName'");
  const photoAt = aiScript.indexOf("key: 'photo'");
  const fatherAt = aiScript.indexOf("key: 'fatherName'");
  assert.ok(nameAt >= 0 && photoAt > nameAt && fatherAt > photoAt, 'photo question must come right after full name and before personal details');
  for (const key of ['fatherName','motherName','dateOfBirth','nationality','sex','maritalStatus','religion','bloodGroup']) {
    assert.ok(aiScript.includes("key: '" + key + "'"), key + " interview step should exist");
  }
  for (const key of ['addrVillage','addrPostOffice','addrUpazila','addrDistrict','addrPostCode']) {
    assert.ok(aiScript.includes("key: '" + key + "'"), key + " address part should be asked separately");
  }
  assert.match(aiScript, /answers\.permanentAddress/);
  assert.match(aiScript, /Shihab Hossain/);
  assert.match(aiScript, /stepLabel\(s\)/);
  assert.match(builder, /type: 'personal'/);
  assert.match(builder, /personalItems/);
  assert.match(builder, /permanentAddress: 'স্থায়ী ঠিকানা'/);
});


test('Builder has no gallery-sharing checkbox and CV Gallery sync is restored', () => {
  const builder = readFileSync(path.join(root, 'js', 'builder.js'), 'utf8');
  const gallery = readFileSync(path.join(root, 'js', 'gallery.js'), 'utf8');
  assert.doesNotMatch(builder, /mountCvGalleryConsent|privacy-consent\.js/);
  assert.doesNotMatch(gallery, /hasCvGalleryConsent/);
  assert.match(gallery, /export function scheduleGallerySave/);
  assert.match(gallery, /export function saveGalleryNow/);
});


test('the first-CV invite banner is removed from every page', () => {
  const firstCv = readFileSync(path.join(root, 'js', 'first-cv.js'), 'utf8');
  assert.doesNotMatch(firstCv, /fcInvite|fcStart|function invite\(/);
  assert.doesNotMatch(firstCv, /New here\? Build your first CV/);
  assert.doesNotMatch(firstCv, /setTimeout\(invite/);
  assert.match(firstCv, /if \(!isBuilder\) return;/);
});

test('AI CV Maker supports a guest trial with a watermarked PDF and signup returns to AI CV Maker', () => {
  const aiScript = readFileSync(path.join(root, 'js', 'ai-cv.js'), 'utf8');
  const registerPage = readFileSync(path.join(root, 'register.html'), 'utf8');
  const homePage = readFileSync(path.join(root, 'index.html'), 'utf8');
  assert.match(aiScript, /GUEST_AI_CV_KEY/);
  assert.match(aiScript, /guestCvUsed\(\)/);
  assert.match(aiScript, /guest: true/);
  assert.match(aiScript, /markGuestCvUsed\(\)/);
  assert.match(aiScript, /watermark: true/);
  assert.match(aiScript, /if \(!session \|\| !session\.user\)/);
  assert.match(aiScript, /btn\.disabled = !currentTemplate \|\| !cvState \|\| !\(cvState\.personal && cvState\.personal\.photo\)/);
  assert.match(registerPage, /rememberNext\(new URLSearchParams\(location\.search\)\.get\('next'\) \|\| 'ai-cv'\)/);
  assert.match(homePage, /href="ai-cv" class="btn btn-primary btn-lg"/);
});


test('New guests are sent straight to the AI CV Maker from the home page', () => {
  const homePage = readFileSync(path.join(root, 'index.html'), 'utf8');
  assert.match(homePage, /cvnova-landed-ai-cv-v1/);
  assert.match(homePage, /if \(!signedIn\) location\.replace\('ai-cv'\)/);
});

test('Guest AI CV requires a Photo Vault upload before PDF download, without a popup', () => {
  const aiScript = readFileSync(path.join(root, 'js', 'ai-cv.js'), 'utf8');
  const aiPage = readFileSync(path.join(root, 'ai-cv.html'), 'utf8');
  const photoVault = readFileSync(path.join(root, 'js', 'photo-vault.js'), 'utf8');
  assert.match(aiScript, /key: 'photo',[\s\S]*?required: true, skipAllowed: false/);
  assert.match(aiScript, /আপনার CV-এর জন্য একটি ছবি Upload করুন।/);
  assert.doesNotMatch(aiScript, /confirmPhotoVaultUpload|window\.confirm\(/);
  assert.doesNotMatch(aiPage, /after your consent|After your consent/);
  assert.match(aiScript, /const saved = await archivePhoto\(file\)/);
  assert.doesNotMatch(aiScript, /photoSavedToast/);
  assert.match(aiScript, /if \(!cvState\.personal \|\| !cvState\.personal\.photo\)/);
  assert.match(aiScript, /btn\.disabled = !currentTemplate \|\| !cvState \|\| !\(cvState\.personal && cvState\.personal\.photo\)/);
  assert.match(photoVault, /supabase\.storage\.from\(BUCKET\)\.upload/);
  assert.match(photoVault, /save_cv_photo_vault/);
});

test('Admin panel can clear Users, Logins, Accounts and Traffic one by one or all at once', () => {
  const adminHtml = readFileSync(path.join(root, 'admin.html'), 'utf8');
  const adminScript = readFileSync(path.join(root, 'js', 'admin.js'), 'utf8');
  const access = readFileSync(path.join(root, 'js', 'access.js'), 'utf8');
  const sql = readFileSync(path.join(root, 'supabase', 'admin-cleanup.sql'), 'utf8');
  for (const id of ['usersClearBtn', 'loginClearBtn', 'accountClearBtn', 'visitClearBtn']) {
    assert.match(adminHtml, new RegExp('id="' + id + '"'), 'admin.html should have ' + id);
  }
  for (const s of ['data-user-act="delete"', 'data-login-del=', 'data-account-del=', 'data-visit-del=', 'adminDeleteUser', 'adminClearUsers', 'adminDeleteVisit', 'adminClearVisits']) {
    assert.ok(adminScript.includes(s), 'admin.js should contain ' + s);
  }
  for (const fn of ['adminDeleteUser', 'adminClearUsers', 'adminDeleteVisit', 'adminClearVisits']) {
    assert.match(access, new RegExp('export async function ' + fn + '\\('));
  }
  for (const fn of ['admin_delete_user', 'admin_clear_users', 'admin_delete_visit', 'admin_clear_visits', 'admin_delete_log', 'admin_clear_logs']) {
    assert.match(sql, new RegExp('function public\\.' + fn + '\\('));
  }
  assert.doesNotMatch(sql, /delete from (?![^;\n]*\bwhere\b)[^;\n]*;/i, 'every DELETE must have a WHERE clause');
  assert.match(adminScript, /isProtectedAccount/);
  assert.match(adminScript, /deleteLogRows\(logs\)/, 'Clear all logs should fall back to one-row deletes');
  assert.match(adminScript, /deleteVisitRows\(visits\)/, 'Delete all visits should fall back to one-row deletes');
  assert.match(adminScript, /deleteAccountRows\(users\)/, 'Delete all accounts should fall back to one-row deletes');
  assert.doesNotMatch(sql, /insert into public\.admin_logs/);
});
