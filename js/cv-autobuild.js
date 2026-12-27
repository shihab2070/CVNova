// js/cv-autobuild.js
// CVNova — builds a complete CV from the AI CV Maker answers in plain JS.
// No AI call is needed: the browser creates the CV from the user's answers.
// The result uses the same shape the AI CV Maker already renders and saves.

const SKIP_RE = /^(নেই|নাই|কিছু নেই|আছে না|no|none|n\/a|na|skip|nothing|nil|-|—)$/i;

const clean = (v, max = 400) => String(v ?? '').replace(/\s+/g, ' ').trim().slice(0, max);
const cleanMulti = (v, max = 1600) => String(v ?? '').replace(/[ \t]+/g, ' ').replace(/\n{3,}/g, '\n\n').trim().slice(0, max);
const isSkip = (v) => !clean(v) || SKIP_RE.test(clean(v).replace(/[।.!]+$/g, ''));

const TITLES = {
  en: {
    summary: 'Professional Summary',
    experience: 'Work Experience',
    education: 'Education',
    skills: 'Skills',
    projects: 'Projects',
    certifications: 'Certifications',
    languages: 'Languages',
    awards: 'Awards',
    custom: 'Additional Information'
  },
  bn: {
    summary: 'সারসংক্ষেপ',
    experience: 'কর্মঅভিজ্ঞতা',
    education: 'শিক্ষাগত যোগ্যতা',
    skills: 'দক্ষতা',
    projects: 'নির্বাচিত প্রকল্প',
    certifications: 'সার্টিফিকেশন',
    languages: 'ভাষা',
    awards: 'পুরস্কার',
    custom: 'অতিরিক্ত তথ্য'
  }
};

const DATE_RE = /((?:19|20)\d{2}|[০-৯]{4}|present|current|continue|বর্তমান|জানু|ফেব|মার্চ|এপ্রিল|জুন|জুলাই|আগস্ট|সেপ্টেম্বর|অক্টোবর|নভেম্বর|ডিসেম্বর|jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)/i;
const ORG_RE = /(\b(ltd|limited|inc|corp|corporation|company|co\.?|group|bank|store|shop|hospital|clinic|school|college|university|institute|agency|studio|tech|soft|solutions|enterprise|industries|bazar|market|firm|office|restaurant|hotel|pharma|textile|garments)\b|লিমিটেড|কোম্পানি|গ্রুপ|ব্যাংক|দোকান|প্রতিষ্ঠান|হাসপাতাল|স্কুল|কলেজ|বিশ্ববিদ্যালয়|ইনস্টিটিউট|অফিস|কারখানা)/i;
const DEGREE_RE = /(\b(b\.?sc|b\.?a|b\.?b\.?a|m\.?b\.?a|m\.?sc|m\.?a|b\.?c\.?s|h\.?s\.?c|s\.?s\.?c|diploma|ph\.?d|bachelor|master|honours|honors|degree|engineering|science|commerce|arts)\b|বিএসসি|বি\.এসসি|বিএ|বিবিএ|এমবিএ|এমএসসি|এইচএসসি|এসএসসি|ডিপ্লোমা|স্নাতক|স্নাতকোত্তর|ডিগ্রি|বিজ্ঞান|মানবিক|ব্যবসায়)/i;
const YEAR_RE = /((?:19|20)\d{2}|[০-৯]{4})/;

function splitEntries(text) {
  return String(text ?? '')
    .split(/\n+|;\s*/)
    .map((x) => x.replace(/^[\s•\-*\d.)]+/, '').trim())
    .filter((x) => x && !isSkip(x));
}

function splitSegments(line) {
  return String(line || '')
    .split(/\s*[,،]\s*|\s+[–—]\s+|\s+-\s+/)
    .map((s) => s.trim())
    .filter(Boolean);
}

function parseExperienceEntry(entry) {
  const line = clean(entry, 1000);
  const segs = splitSegments(line);
  let dates = '';
  const rest = [];

  for (const seg of segs) {
    if (!dates && seg.length <= 48 && DATE_RE.test(seg) && /\d|[০-৯]/.test(seg)) {
      dates = seg;
      continue;
    }
    // "XYZ Ltd-এ Sales Executive" / "Sales Executive at XYZ Ltd" -> two parts.
    const parts = seg.split(/\s+at\s+|[-–—]এ\s+/i).map((s) => s.trim()).filter(Boolean);
    if (parts.length > 1) rest.push(...parts);
    else rest.push(seg);
  }

  if (!rest.length) return { title: line, subtitle: '', meta: clean(dates, 60), description: '' };

  let desc = '';
  if (rest.length >= 3) desc = rest.pop();
  else if (rest.length === 2 && rest[1].length >= 60 && !ORG_RE.test(rest[1])) desc = rest.pop();

  let role = '';
  let company = '';
  if (rest.length === 1) {
    if (rest[0].length <= 70) role = rest[0];
    else desc = desc || rest[0];
  } else if (rest.length >= 2) {
    const first = rest[0];
    const next = rest.slice(1).join(', ');
    if (ORG_RE.test(first) && !ORG_RE.test(next)) { company = first; role = next; }
    else if (!ORG_RE.test(first) && ORG_RE.test(next)) { role = first; company = next; }
    else { role = first; company = next; }
  }

  return {
    title: clean(role, 100),
    subtitle: clean(company, 110),
    meta: clean(dates, 60),
    description: cleanMulti(desc.replace(/^[\-–—•]\s*/, ''), 700)
  };
}

function parseEducationEntry(entry) {
  const line = clean(entry, 700);
  const segs = splitSegments(line);
  let dates = '';
  const rest = [];

  for (const seg of segs) {
    if (!dates && seg.length <= 40 && YEAR_RE.test(seg) && !DEGREE_RE.test(seg)) {
      dates = seg;
      continue;
    }
    rest.push(seg);
  }

  if (!rest.length) return { title: line, subtitle: '', meta: clean(dates, 60), description: '' };

  let degree = rest[0];
  let school = rest.slice(1).join(', ');
  if (rest.length >= 2) {
    if (DEGREE_RE.test(rest[0]) || !DEGREE_RE.test(rest[1])) {
      degree = rest[0];
      school = rest.slice(1).join(', ');
    } else {
      degree = rest[1];
      school = rest[0];
    }
  }

  return {
    title: clean(degree, 120),
    subtitle: clean(school, 120),
    meta: clean(dates, 60),
    description: ''
  };
}

function splitTitleDesc(line) {
  const m = /^(.{2,80}?)\s*(?::|–|—|\s-\s)\s*(.{2,})$/u.exec(line);
  if (m) return { title: clean(m[1], 80), description: cleanMulti(m[2], 400) };
  return { title: clean(line, 90), description: '' };
}

function classifyExtras(text) {
  const out = { projects: [], certifications: [], languages: [], awards: [], custom: [] };
  for (const line of splitEntries(text)) {
    if (/(certif|ielts|toefl|course|training|workshop|aws|cisco|icdl|coursera|udemy|সার্টিফিকেট|প্রশিক্ষণ|কোর্স)/i.test(line)) {
      const segs = splitSegments(line);
      const year = segs.find((s) => YEAR_RE.test(s) && s.length <= 16) || '';
      const nameSegs = segs.filter((s) => s !== year);
      out.certifications.push({
        title: clean(nameSegs[0] || line, 120),
        subtitle: clean(nameSegs.slice(1).join(', '), 100),
        meta: clean(year, 40),
        description: ''
      });
    } else if (/(language|english|bangla|বাংলা|ইংরেজি|hindi|arabic|french|spanish|ভাষা|মাতৃভাষা)/i.test(line) && line.length <= 80) {
      const segs = splitSegments(line);
      out.languages.push({
        title: clean(segs[0] || line, 60),
        subtitle: clean(segs.slice(1).join(' '), 60),
        meta: '',
        description: ''
      });
    } else if (/(award|prize|medal|scholarship|honou?r|পুরস্কার|বৃত্তি|সম্মাননা)/i.test(line)) {
      const td = splitTitleDesc(line);
      out.awards.push({ title: td.title, subtitle: '', meta: '', description: td.description });
    } else if (/(project|website|app|portfolio|thesis|research|প্রজেক্ট|প্রকল্প|ওয়েবসাইট)/i.test(line)) {
      const td = splitTitleDesc(line);
      out.projects.push({ title: td.title, subtitle: '', meta: '', description: td.description });
    } else {
      const td = splitTitleDesc(line);
      out.custom.push({ title: td.title, subtitle: '', meta: '', description: td.description });
    }
  }
  return out;
}

function buildSummary(lang, { title, skills, hasExp, degree }) {
  const top = skills.slice(0, 3).join(', ');
  if (lang === 'bn') {
    const t = title || 'পেশাদার';
    const s1 = hasExp
      ? `${t} হিসেবে কাজের অভিজ্ঞতা রয়েছে${top ? ` এবং ${top}-এ দক্ষতা আছে` : ''}।`
      : `${t} হিসেবে কাজ করার আগ্রহী${top ? ` এবং ${top}-এ দক্ষ` : ''}।`;
    const s2 = degree ? `শিক্ষাগত যোগ্যতা: ${degree}।` : '';
    const s3 = 'দায়িত্বশীলভাবে কাজ সম্পন্ন করা, দলে কাজ করা ও নতুন কিছু শেখায় আগ্রহী।';
    return [s1, s2, s3].filter(Boolean).join(' ');
  }
  const t = title || 'Professional';
  const s1 = hasExp
    ? `${t} with practical work experience${top ? ` and strong skills in ${top}` : ''}.`
    : `Motivated ${t}${top ? ` with strong skills in ${top}` : ''}.`;
  const s2 = degree ? `Education: ${degree}.` : '';
  const s3 = 'Committed to quality work, teamwork and continuous learning.';
  return [s1, s2, s3].filter(Boolean).join(' ');
}

/**
 * Build a CV object from the interview answers.
 * @param {Record<string, string>} answers
 * @param {{ lang?: 'bn'|'en', email?: string }} opts
 * @returns {{ lang: 'bn'|'en', personal: object, sections: Array }}
 */
export function buildCvFromAnswers(answers = {}, opts = {}) {
  const lang = opts.lang === 'en' ? 'en' : 'bn';
  const T = TITLES[lang];
  const a = answers || {};
  const get = (k) => (isSkip(a[k]) ? '' : String(a[k] ?? '').trim());
  const linkValue = (label) => {
    const part = get('links').split('|').map((value) => value.trim())
      .find((value) => value.toLowerCase().startsWith(label.toLowerCase() + ':'));
    return part ? part.slice(label.length + 1).trim() : '';
  };

  const personal = {
    fullName: clean(get('fullName'), 100),
    title: clean(get('title'), 120),
    email: clean(get('email') || opts.email || '', 120),
    phone: clean(get('phone'), 60),
    location: clean(get('location'), 120),
    linkedin: clean(linkValue('LinkedIn'), 240),
    github: clean(linkValue('GitHub'), 240),
    website: clean(linkValue('Website') || linkValue('Portfolio'), 240),
    photo: /^data:image\//i.test(String(a.photo || '')) ? a.photo : null
  };

  const experience = splitEntries(get('experience')).map(parseExperienceEntry)
    .filter((it) => it.title || it.subtitle || it.description);
  const education = splitEntries(get('education')).map(parseEducationEntry)
    .filter((it) => it.title || it.subtitle);
  const skills = Array.from(new Set(
    String(get('skills')).split(/[,،;\n]+/).map((s) => clean(s, 60)).filter(Boolean)
  )).slice(0, 16);
  const extra = classifyExtras(get('extras'));
  const simpleItems = (key) => splitEntries(get(key)).map((line) => {
    const td = splitTitleDesc(line);
    return { title: td.title, subtitle: '', meta: '', description: td.description };
  });
  const projects = simpleItems('projects').length ? simpleItems('projects') : extra.projects;
  const certifications = simpleItems('certifications').length ? simpleItems('certifications') : extra.certifications;
  const languages = simpleItems('languages').length ? simpleItems('languages') : extra.languages;
  const awards = simpleItems('awards').length ? simpleItems('awards') : extra.awards;
  const additional = [...simpleItems('volunteering'), ...simpleItems('interests'), ...simpleItems('references'), ...extra.custom];

  const sections = [];
  const personalLabels = lang === 'bn'
    ? { fatherName: 'পিতার নাম', motherName: 'মাতার নাম', dateOfBirth: 'জন্মতারিখ', nationality: 'জাতীয়তা', sex: 'লিঙ্গ', maritalStatus: 'বৈবাহিক অবস্থা', religion: 'ধর্ম', bloodGroup: 'রক্তের গ্রুপ', permanentAddress: 'স্থায়ী ঠিকানা' }
    : { fatherName: "Father's Name", motherName: "Mother's Name", dateOfBirth: 'Date of Birth', nationality: 'Nationality', sex: 'Sex', maritalStatus: 'Marital Status', religion: 'Religion', bloodGroup: 'Blood Group', permanentAddress: 'Permanent Address' };
  const personalItems = Object.entries(personalLabels)
    .map(([key, label]) => ({ label, value: cleanMulti(get(key), 300) }))
    .filter((item) => item.value);
  const summary = get('summary') || buildSummary(lang, {
    title: personal.title,
    skills,
    hasExp: experience.length > 0,
    degree: education[0] ? education[0].title : ''
  });
  sections.push({
    type: 'summary',
    title: T.summary,
    column: 'main',
    items: [{ title: '', subtitle: '', meta: '', description: summary }]
  });
  if (experience.length) sections.push({ type: 'experience', title: T.experience, column: 'main', items: experience });
  if (education.length) sections.push({ type: 'education', title: T.education, column: 'main', items: education });
  if (skills.length) {
    sections.push({
      type: 'skills',
      title: T.skills,
      column: 'sidebar',
      items: skills.map((s) => ({ title: s, subtitle: '', meta: '', description: '' }))
    });
  }
  if (projects.length) sections.push({ type: 'projects', title: T.projects, column: 'main', items: projects });
  if (certifications.length) sections.push({ type: 'certifications', title: T.certifications, column: 'sidebar', items: certifications });
  if (languages.length) sections.push({ type: 'languages', title: T.languages, column: 'sidebar', items: languages });
  if (awards.length) sections.push({ type: 'awards', title: T.awards, column: 'main', items: awards });
  if (additional.length) sections.push({ type: 'custom', title: T.custom, column: 'main', items: additional });
  if (personalItems.length) sections.push({
    type: 'personal',
    title: lang === 'bn' ? 'ব্যক্তিগত তথ্য' : 'Personal Information',
    column: 'sidebar',
    items: personalItems
  });

  return { lang, personal, sections };
}