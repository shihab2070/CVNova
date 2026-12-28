// Tests for js/cv-autobuild.js — the no-AI CV builder used by ai-cv.html.
// Run with: npm test  (node --test tests/)

import test from 'node:test';
import assert from 'node:assert/strict';

const { buildCvFromAnswers, polishAnswer, polishSkills, expandSummary, toBnDigits, toEnDigits } = await import('../js/cv-autobuild.js');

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

test('builds a CV from the one-by-one interview answers (Bangla)', () => {
  const cv = buildCvFromAnswers({
    fullName: 'রহিম উদ্দিন',
    title: 'শিক্ষার্থী',
    phone: '01712345678',
    email: 'rahim@example.com',
    location: 'ঢাকা, বাংলাদেশ',
    sex: 'পুরুষ',
    maritalStatus: 'অবিবাহিত',
    addrVillage: 'রামপুর',
    addrPostOffice: 'রামপুর ডাকঘর',
    addrUpazila: 'সদর',
    addrDistrict: 'সিরাজগঞ্জ',
    addrPostCode: '৬৭৩০',
    permanentAddress: 'রামপুর, রামপুর ডাকঘর, সদর, সিরাজগঞ্জ - ৬৭৩০',
    summary: 'আমি একজন ছাত্র লেখাপড়ার পাশাপাশি অনলাইনে কাজ করি',
    expEntries: [{ company: 'স্কয়ার লিমিটেড', role: 'হিসাবরক্ষক', dates: '২০২১ – ২০২৫', duties: 'দৈনিক হিসাব রাখা, রিপোর্ট তৈরি করা' }],
    eduEntries: [{ degree: 'বিএসসি ইন সিএসই', institution: 'ঢাকা কলেজ', subject: 'বিজ্ঞান', result: 'জিপিএ ৫.০০', year: '২০২৩' }],
    projectEntries: [{ name: 'ফিনট্র্যাক অ্যাপ', role: 'টিম লিড', outcome: 'শিক্ষার্থীদের জন্য বাজেট অ্যাপ' }],
    certEntries: [{ name: 'গ্রাফিক ডিজাইন কোর্স', provider: 'কোর্সেরা', year: '২০২৪' }],
    languageEntries: [{ name: 'বাংলা', level: 'মাতৃভাষা' }],
    awardEntries: [{ name: 'মেধাবৃত্তি', issuer: 'সরকার', year: '২০২২' }],
    volunteerEntries: [{ role: 'স্বেচ্ছাসেবক', org: 'রেড ক্রিসেন্ট', dates: '২০২২ – ২০২৩', desc: 'রক্তদান কর্মসূচি' }],
    referenceEntries: [{ name: 'ড. রহিম উদ্দিন', designation: 'অধ্যাপক, ঢাকা কলেজ', contact: '01700000000' }],
    linksData: { linkedin: 'linkedin.com/in/rahim', facebook: 'facebook.com/rahim', github: '', website: '' },
    skills: 'MS Excel, হিসাব রাখা'
  }, { lang: 'bn' });

  assert.equal(cv.personal.fullName, 'রহিম উদ্দিন');
  assert.equal(cv.personal.facebook, 'facebook.com/rahim');
  assert.equal(cv.personal.linkedin, 'linkedin.com/in/rahim');
  const byType = Object.fromEntries(cv.sections.map((s) => [s.type, s]));
  const job = byType.experience.items[0];
  assert.equal(job.title, 'হিসাবরক্ষক');
  assert.equal(job.subtitle, 'স্কয়ার লিমিটেড');
  assert.equal(job.meta, '২০২১ – ২০২৫');
  assert.match(job.description, /দৈনিক হিসাব রাখা/);
  assert.match(job.description, /রিপোর্ট তৈরি করা/);
  const edu = byType.education.items[0];
  assert.equal(edu.title, 'বিএসসি ইন সিএসই');
  assert.equal(edu.subtitle, 'ঢাকা কলেজ');
  assert.match(edu.description, /বিষয়: বিজ্ঞান/);
  assert.match(edu.description, /ফলাফল: জিপিএ ৫.০০/);
  assert.equal(byType.projects.items[0].title, 'ফিনট্র্যাক অ্যাপ');
  assert.equal(byType.projects.items[0].subtitle, 'টিম লিড');
  assert.equal(byType.certifications.items[0].subtitle, 'কোর্সেরা');
  assert.equal(byType.languages.items[0].subtitle, 'মাতৃভাষা');
  assert.equal(byType.awards.items[0].subtitle, 'সরকার');
  assert.equal(byType.references.items[0].title, 'ড. রহিম উদ্দিন');
  assert.equal(byType.references.items[0].subtitle, 'অধ্যাপক, ঢাকা কলেজ');
  assert.equal(byType.references.items[0].phone, '01700000000');
  const personalValues = byType.personal.items.map((it) => it.value);
  assert.ok(personalValues.includes('পুরুষ'));
  assert.ok(personalValues.includes('অবিবাহিত'));
  assert.ok(personalValues.some((v) => v.includes('সিরাজগঞ্জ - ৬৭৩০')));
  assert.ok(byType.custom.items.some((it) => it.title === 'স্বেচ্ছাসেবক' && it.subtitle === 'রেড ক্রিসেন্ট'));
  assert.equal(byType.skills.items.length, 3);
});

test('expands a short Bangla student summary into a CV-ready paragraph', () => {
  const out = expandSummary('আমি একজন ছাত্র লেখাপড়ার পাশাপাশি অনলাইনে কাজ করি', 'bn');
  assert.match(out, /আমি একজন শিক্ষার্থী।/);
  assert.match(out, /পড়াশোনার পাশাপাশি অনলাইনে কাজ করি।/);
  assert.match(out, /দলের সঙ্গে মিলে কাজ করতে আগ্রহী।/);
  const en = expandSummary('i am a student and i work online', 'en');
  assert.match(en, /^I am a student/);
  assert.match(en, /team/);
  assert.equal(polishAnswer('  ', { lang: 'bn', key: 'summary' }), '');
});

test('local polishes keep the chosen language and fix short skill lists', () => {
  assert.equal(polishAnswer('female', { lang: 'bn', key: 'sex' }), 'female');
  assert.equal(polishAnswer('software developer', { lang: 'en', key: 'title' }), 'Software Developer');
  assert.equal(polishSkills('excel, communication', 'en'), 'Excel, Communication, Teamwork');
  assert.equal(polishSkills('MS Excel, Communication, Graphic Design', 'bn'), 'MS Excel, Communication, Graphic Design');
  assert.equal(polishApply(), 'ok');
});

function polishApply() {
  const cv = buildCvFromAnswers({ fullName: 'Test User', title: 'student', phone: '01712345678', skills: 'excel', interests: 'reading' }, { lang: 'en' });
  const byType = Object.fromEntries(cv.sections.map((s) => [s.type, s]));
  if (cv.personal.title !== 'Student') return 'title: ' + cv.personal.title;
  if (byType.skills.items.length !== 3) return 'skills: ' + byType.skills.items.map((s) => s.title).join('|');
  if (byType.custom.items[0].title !== 'Reading, Learning new skills') return 'interests: ' + byType.custom.items[0].title;
  return 'ok';
}

test('digit helpers convert between Bangla and English digits', () => {
  assert.equal(toBnDigits('06/10/1986, 6730'), '০৬/১০/১৯৮৬, ৬৭৩০');
  assert.equal(toEnDigits('০৬/১০/১৯৮৬'), '06/10/1986');
});
