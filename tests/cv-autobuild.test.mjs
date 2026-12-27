// Tests for js/cv-autobuild.js — the no-AI CV builder used by ai-cv.html.
// Run with: npm test  (node --test tests/)

import test from 'node:test';
import assert from 'node:assert/strict';

const { buildCvFromAnswers } = await import('../js/cv-autobuild.js');

test('builds a full Bangla CV from the interview answers without AI', () => {
  const cv = buildCvFromAnswers({
    fullName: 'মোঃ রাকিব হাসান',
    title: 'Sales Executive',
    phone: '01700000000',
    email: 'rakib@example.com',
    location: 'সিরাজগঞ্জ, বাংলাদেশ',
    experience: '২০২২-২০২৪, XYZ Ltd-এ Sales Executive, দৈনিক বিক্রির হিসাব রাখতাম',
    education: 'BSc in CSE, Dhaka University, 2023',
    skills: 'MS Excel, Communication, Graphic Design',
    extras: 'IELTS 6.5'
  }, { lang: 'bn' });

  assert.equal(cv.lang, 'bn');
  assert.equal(cv.personal.fullName, 'মোঃ রাকিব হাসান');
  assert.equal(cv.personal.email, 'rakib@example.com');
  assert.equal(cv.personal.photo, null);

  const byType = Object.fromEntries(cv.sections.map((s) => [s.type, s]));
  assert.ok(byType.summary);
  assert.ok(byType.experience);
  assert.ok(byType.education);
  assert.ok(byType.skills);
  assert.ok(byType.certifications);

  const job = byType.experience.items[0];
  assert.equal(job.title, 'Sales Executive');
  assert.equal(job.subtitle, 'XYZ Ltd');
  assert.equal(job.meta, '২০২২-২০২৪');
  assert.match(job.description, /দৈনিক বিক্রির হিসাব/);

  assert.equal(byType.skills.items.length, 3);
  assert.equal(byType.skills.title, 'দক্ষতা');
  assert.equal(byType.education.items[0].meta, '2023');
});

test('fresher English answers skip empty sections and keep the photo', () => {
  const photo = 'data:image/jpeg;base64,AAAA';
  const cv = buildCvFromAnswers({
    fullName: 'Tanvir Alam',
    title: 'Junior Software Engineer',
    phone: '01712345678',
    email: '',
    location: 'None',
    experience: 'None',
    education: 'BSc in CSE, RUET, 2024',
    skills: 'JavaScript, React, C++',
    extras: 'Web design project: portfolio site for a local shop',
    photo
  }, { lang: 'en', email: 'tanvir@example.com' });

  assert.equal(cv.personal.email, 'tanvir@example.com');
  assert.equal(cv.personal.location, '');
  assert.equal(cv.personal.photo, photo);

  const types = cv.sections.map((s) => s.type);
  assert.ok(types.includes('summary'));
  assert.ok(types.includes('education'));
  assert.ok(types.includes('skills'));
  assert.ok(types.includes('projects'));
  assert.ok(!types.includes('experience'));

  const summary = cv.sections.find((s) => s.type === 'summary').items[0].description;
  assert.match(summary, /Junior Software Engineer/);
  assert.match(summary, /JavaScript/);
});

test('treats a skipped photo answer as no photo', () => {
  const cv = buildCvFromAnswers({
    fullName: 'A B',
    title: 'Teacher',
    phone: '017',
    education: 'BA in English, DU, 2020',
    skills: 'Teaching',
    photo: 'নেই'
  }, { lang: 'bn' });
  assert.equal(cv.personal.photo, null);
});
