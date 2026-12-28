// js/cv-autobuild.js
// CVNova — builds a complete CV from the AI CV Maker answers in plain JS.
// No AI call is needed: the browser creates the CV from the user's answers.
// The result uses the same shape the AI CV Maker already renders and saves.

const SKIP_RE = /^(নেই|নাই|কিছু নেই|আছে না|না|no|none|n\/a|na|skip|nothing|nil|-|—)$/i;

const clean = (v, max = 400) => String(v ?? '').replace(/\s+/g, ' ').trim().slice(0, max);
const cleanMulti = (v, max = 1600) => String(v ?? '').replace(/[ \t]+/g, ' ').replace(/\n{3,}/g, '\n\n').trim().slice(0, max);
const isSkip = (v) => !clean(v) || SKIP_RE.test(clean(v).replace(/[।.!]+$/g, ''));

const BN_DIGITS = '০১২৩৪৫৬৭৮৯';
/** Convert English digits (0-9) to Bangla digits. */
export function toBnDigits(v) {
  return String(v ?? '').replace(/[0-9]/g, (d) => BN_DIGITS[Number(d)]);
}
/** Convert Bangla digits to English digits (0-9). */
export function toEnDigits(v) {
  return String(v ?? '').replace(/[০-৯]/g, (d) => String(BN_DIGITS.indexOf(d)));
}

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
    references: 'References',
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
    references: 'রেফারেন্স',
    custom: 'অতিরিক্ত তথ্য'
  }
};

const DATE_RE = /((?:19|20)\d{2}|[০-৯]{4}|present|current|continue|বর্তমান|জানু|ফেব|মার্চ|এপ্রিল|জুন|জুলাই|আগস্ট|সেপ্টেম্বর|অক্টোবর|নভেম্বর|ডিসেম্বর|jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)/i;
const ORG_RE = /(\b(ltd|limited|inc|corp|corporation|company|co\.?|group|bank|store|shop|hospital|clinic|school|college|university|institute|agency|studio|tech|soft|solutions|enterprise|industries|bazar|market|firm|office|restaurant|hotel|pharma|textile|garments)\b|লিমিটেড|কোম্পানি|গ্রুপ|ব্যাংক|দোকান|প্রতিষ্ঠান|হাসপাতাল|স্কুল|কলেজ|বিশ্ববিদ্যালয়|ইনস্টিটিউট|অফিস|কারখানা)/i;
const DEGREE_RE = /(\b(b\.?sc|b\.?a|b\.?b\.?a|m\.?b\.?a|m\.?sc|m\.?a|b\.?c\.?s|h\.?s\.?c|s\.?s\.?c|diploma|ph\.?d|bachelor|master|honours|honors|degree|engineering|science|commerce|arts)\b|বিএসসি|বি\.এসসি|বিএ|বিবিএ|এমবিএ|এমএসসি|এইচএসসি|এসএসসি|ডিপ্লোমা|স্নাতক|স্নাতকোত্তর|ডিগ্রি|বিজ্ঞান|মানবিক|ব্যবসায়)/i;
const YEAR_RE = /((?:19|20)\d{2}|[০-৯]{4})/;

/* ============================================================
   Text polish (built-in helper — no server AI needed)
   ============================================================ */
const HAS_BN = /[\u0980-\u09FF]/;
const SMALL_WORDS = new Set(['of', 'and', 'or', 'for', 'in', 'at', 'on', 'to', 'a', 'an', 'the', 'with', 'via', 'by']);
const WORD_FIX = {
  bsc: 'BSc', msc: 'MSc', ba: 'BA', ma: 'MA', bba: 'BBA', mba: 'MBA', hsc: 'HSC', ssc: 'SSC',
  phd: 'PhD', cse: 'CSE', eee: 'EEE', ict: 'ICT', it: 'IT', gpa: 'GPA', cgpa: 'CGPA'
};
const SKILL_FIX = {
  'ms excel': 'MS Excel', excel: 'Excel', 'ms word': 'MS Word', word: 'MS Word',
  'ms powerpoint': 'MS PowerPoint', powerpoint: 'PowerPoint', html: 'HTML', css: 'CSS', php: 'PHP',
  sql: 'SQL', mysql: 'MySQL', javascript: 'JavaScript', js: 'JavaScript', typescript: 'TypeScript',
  python: 'Python', java: 'Java', 'c++': 'C++', 'c#': 'C#', react: 'React', reactjs: 'React',
  node: 'Node.js', nodejs: 'Node.js', git: 'Git', github: 'GitHub', seo: 'SEO', ui: 'UI', ux: 'UX',
  'ui/ux': 'UI/UX', cad: 'CAD', autocad: 'AutoCAD', tally: 'Tally', 'tally erp': 'Tally ERP', erp: 'ERP',
  crm: 'CRM', cctv: 'CCTV', photoshop: 'Photoshop', 'adobe photoshop': 'Adobe Photoshop',
  illustrator: 'Illustrator', canva: 'Canva', figma: 'Figma', wordpress: 'WordPress',
  'data entry': 'Data Entry', 'data analysis': 'Data Analysis', communication: 'Communication',
  teamwork: 'Teamwork', 'time management': 'Time Management', leadership: 'Leadership',
  'problem solving': 'Problem Solving', 'it support': 'IT Support'
};
const SOFT_SKILLS = {
  bn: ['যোগাযোগ দক্ষতা', 'দলগত কাজ', 'সময় ব্যবস্থাপনা'],
  en: ['Communication', 'Teamwork', 'Time Management']
};
const TITLE_KEYS = new Set([
  'fullName', 'fatherName', 'motherName', 'title', 'company', 'role', 'institution', 'degree',
  'subject', 'provider', 'issuer', 'org', 'location', 'religion', 'designation', 'level', 'name'
]);
const LINE_KEYS = new Set(['duties', 'outcome', 'desc']);

function titleCase(v) {
  const s = clean(v, 300);
  if (!s || HAS_BN.test(s)) return s;
  const words = s.split(' ');
  return words.map((w, i) => {
    if (!/[a-z]/i.test(w)) return w;
    const low = w.toLowerCase();
    const bare = low.replace(/[.,;:()]+$/g, '');
    if (WORD_FIX[bare]) return w.replace(new RegExp(bare, 'i'), WORD_FIX[bare]);
    if (i > 0 && SMALL_WORDS.has(low)) return low;
    return w.replace(/[a-z]/i, (c) => c.toUpperCase());
  }).join(' ');
}

function titleSentence(s, lang) {
  let t = String(s || '').replace(/^[•\-*·]\s*/, '').replace(/\s+/g, ' ').trim();
  if (!t) return '';
  // Common Bangla tidy-ups: "লেখাপড়া" -> "পড়াশোনা", "ছাত্র/ছাত্রী" -> "শিক্ষার্থী".
  t = t.replace(/লেখাপড়ার/g, 'পড়াশোনার').replace(/লেখাপড়ায়/g, 'পড়াশোনায়').replace(/লেখাপড়া/g, 'পড়াশোনা');
  t = t.replace(/(^|\s)ছাত্রী?(?=\s|[।,.!?]|$)/g, '$1শিক্ষার্থী');
  t = t.replace(/(^|\s)i(?=\s|'|,|\.|$)/g, '$1I');
  t = t.replace(/^[a-z]/, (c) => c.toUpperCase());
  const end = HAS_BN.test(t) || lang === 'bn' ? '।' : '.';
  if (!/[.!?।…]$/.test(t)) t += end;
  return t;
}

function splitList(t) {
  return String(t || '').split(/[,،;\n]+/).map((x) => clean(x, 70)).filter(Boolean);
}

function polishSkillItem(s) {
  const t = clean(s, 60);
  if (!t || HAS_BN.test(t)) return t;
  const fixed = SKILL_FIX[t.toLowerCase()];
  return fixed || titleCase(t);
}

/** Clean a comma list of skills; adds up to 2 common soft skills when the list is very short. */
export function polishSkills(text, lang = 'bn') {
  const items = splitList(String(text || '').replace(/[।]/g, ',')).map(polishSkillItem).filter(Boolean);
  const seen = new Set();
  const out = [];
  for (const it of items) {
    const k = it.toLowerCase();
    if (!seen.has(k)) { seen.add(k); out.push(it); }
  }
  const soft = SOFT_SKILLS[lang === 'en' ? 'en' : 'bn'];
  for (const s of soft) {
    if (out.length >= 3) break;
    if (!seen.has(s.toLowerCase())) { seen.add(s.toLowerCase()); out.push(s); }
  }
  return out.slice(0, 16).join(', ');
}

function polishInterestItem(s) {
  const t = clean(s, 60);
  if (!t || HAS_BN.test(t)) return t;
  return titleCase(t);
}

/** Clean a comma list of interests; adds one common interest when only one item is given. */
export function polishInterests(text, lang = 'bn') {
  const items = splitList(String(text || '').replace(/[।]/g, ',')).map(polishInterestItem).filter(Boolean);
  const seen = new Set();
  const out = [];
  for (const it of items) {
    const k = it.toLowerCase();
    if (!seen.has(k)) { seen.add(k); out.push(it); }
  }
  const tail = lang === 'en' ? 'Learning new skills' : 'নতুন দক্ষতা শেখা';
  if (out.length < 2 && !seen.has(tail.toLowerCase())) out.push(tail);
  return out.join(', ');
}

/** Expand a short summary into a fuller, CV-ready paragraph without adding facts. */
export function expandSummary(text, lang = 'bn') {
  let raw = String(text || '').replace(/\r/g, '').replace(/[ \t]+/g, ' ').trim();
  if (!raw || isSkip(raw)) return '';
  raw = raw.replace(/লেখাপড়ার/g, 'পড়াশোনার').replace(/লেখাপড়ায়/g, 'পড়াশোনায়').replace(/লেখাপড়া/g, 'পড়াশোনা');
  raw = raw.replace(/(^|\s)ছাত্রী?(?=\s|[।,.!?]|$)/g, '$1শিক্ষার্থী');
  // "আমি একজন শিক্ষার্থী পড়াশোনার পাশাপাশি …" -> two clean sentences.
  raw = raw.replace(/((?:আমি|আমরা)\s+(?:একজন\s+)?শিক্ষার্থী)(?=\s+\S)/, '$1।');
  let out = raw.split(/\n+/).map((l) => titleSentence(l, lang)).filter(Boolean).join(' ');
  if (!out) return '';
  if (lang === 'en') {
    if (out.length < 140 && !/eager|team|learn/i.test(out)) {
      out += ' Eager to learn new skills, work responsibly and contribute well in a team.';
    }
  } else if (out.length < 140 && !/আগ্রহী|দলের সঙ্গে|শেখায়/.test(out)) {
    out += ' নতুন কিছু শেখা, দায়িত্বশীলভাবে কাজ সম্পন্ন করা এবং দলের সঙ্গে মিলে কাজ করতে আগ্রহী।';
  }
  return out;
}

/**
 * Built-in polish: formats and expands a raw interview answer so it fits the CV.
 * `key` is the interview field (summary, skills, interests, duties, outcome, desc, title, ...).
 */
export function polishAnswer(text, { lang = 'bn', key = '' } = {}) {
  const raw = String(text ?? '').replace(/\r/g, '').replace(/[ \t]+/g, ' ').trim();
  if (!raw || isSkip(raw)) return '';
  if (key === 'summary') return expandSummary(raw, lang);
  if (key === 'skills') return polishSkills(raw, lang);
  if (key === 'interests') return polishInterests(raw, lang);
  if (LINE_KEYS.has(key)) {
    let lines = raw.split(/\n+/).map((l) => l.trim()).filter(Boolean);
    if (lines.length === 1) {
      const parts = lines[0].split(/[,،;]\s*/).map((x) => x.trim()).filter(Boolean);
      if (parts.length >= 2 && parts.every((p) => p.length <= 48)) lines = parts;
    }
    return lines.map((l) => titleSentence(l, lang)).filter(Boolean).join('\n');
  }
  if (TITLE_KEYS.has(key)) return titleCase(raw);
  return clean(raw, 400);
}

/* ============================================================
   Legacy free-text parsing (kept for saved / combined answers)
   ============================================================ */
function splitEntries(text) {
  return String(text ?? '')
    .split(/\n+|;\s*/)
    .map((x) => x.replace(/^[\s•\-*\d.)]+/, '').trim())
    .filter((x) => x && !isSkip(x));
}

function splitSegments(line) {
  return String(line || '')
    .split(/\s*[,،]\s*|\s+[–—]\s+|\s+-+\s+/)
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

const stripUrl = (v) => clean(String(v || '').replace(/^https?:\/\//i, '').replace(/^www\./i, '').replace(/\/+$/, ''), 240);

/**
 * Build a CV object from the interview answers.
 * Accepts the one-by-one interview answers (expEntries, eduEntries, …) and the
 * older combined keys (experience, education, extras) from saved answers.
 * @param {Record<string, any>} answers
 * @param {{ lang?: 'bn'|'en', email?: string }} opts
 * @returns {{ lang: 'bn'|'en', personal: object, sections: Array }}
 */
export function buildCvFromAnswers(answers = {}, opts = {}) {
  const lang = opts.lang === 'en' ? 'en' : 'bn';
  const T = TITLES[lang];
  const a = answers || {};
  const get = (k) => (isSkip(a[k]) ? '' : String(a[k] ?? '').trim());
  const list = (k) => (Array.isArray(a[k]) ? a[k] : []);
  const val = (o, k, max = 300) => clean(o && o[k], max);
  const polish = (v, key, max = 700) => cleanMulti(polishAnswer(v, { lang, key }), max);
  const linkValue = (label) => {
    const part = get('links').split('|').map((value) => value.trim())
      .find((value) => value.toLowerCase().startsWith(label.toLowerCase() + ':'));
    return part ? part.slice(label.length + 1).trim() : '';
  };
  const linkObj = a.linksData && typeof a.linksData === 'object' && !Array.isArray(a.linksData) ? a.linksData : {};

  const personal = {
    fullName: clean(titleCase(get('fullName')), 100),
    title: clean(polishAnswer(get('title'), { lang, key: 'title' }), 120),
    email: clean(get('email') || opts.email || '', 120),
    phone: clean(get('phone'), 60),
    location: clean(titleCase(get('location')), 120),
    linkedin: stripUrl(linkObj.linkedin || linkValue('LinkedIn')),
    github: stripUrl(linkObj.github || linkValue('GitHub')),
    website: stripUrl(linkObj.website || linkValue('Website') || linkValue('Portfolio')),
    facebook: stripUrl(linkObj.facebook || linkValue('Facebook')),
    photo: /^data:image\//i.test(String(a.photo || '')) ? a.photo : null
  };

  const expStruct = list('expEntries');
  const experience = (expStruct.length
    ? expStruct.map((e) => ({
        title: clean(titleCase(val(e, 'role')), 100),
        subtitle: clean(titleCase(val(e, 'company')), 110),
        meta: clean(val(e, 'dates'), 60),
        description: polish(e && e.duties, 'duties')
      })).filter((it) => it.title || it.subtitle || it.description)
    : splitEntries(get('experience')).map(parseExperienceEntry).filter((it) => it.title || it.subtitle || it.description));

  const eduStruct = list('eduEntries');
  const eduDetails = (e) => {
    const subject = clean(titleCase(val(e, 'subject')), 100);
    const result = clean(val(e, 'result'), 60);
    return [
      subject ? (lang === 'bn' ? 'বিষয়: ' : 'Subject: ') + subject : '',
      result ? (lang === 'bn' ? 'ফলাফল: ' : 'Result: ') + result : ''
    ].filter(Boolean).join(' · ');
  };
  const education = (eduStruct.length
    ? eduStruct.map((e) => ({
        title: clean(titleCase(val(e, 'degree')), 120),
        subtitle: clean(titleCase(val(e, 'institution')), 120),
        meta: clean(val(e, 'year'), 60),
        description: eduDetails(e)
      })).filter((it) => it.title || it.subtitle)
    : splitEntries(get('education')).map(parseEducationEntry).filter((it) => it.title || it.subtitle));

  const skills = Array.from(new Set(
    polishSkills(get('skills'), lang).split(',').map((s) => clean(s, 60)).filter(Boolean)
  )).slice(0, 16);
  const extra = classifyExtras(get('extras'));
  const simpleItems = (key) => splitEntries(get(key)).map((line) => {
    const td = splitTitleDesc(line);
    return { title: td.title, subtitle: '', meta: '', description: td.description };
  });

  const projStruct = list('projectEntries');
  const projects = projStruct.length
    ? projStruct.map((e) => ({
        title: clean(titleCase(val(e, 'name')), 120),
        subtitle: clean(titleCase(val(e, 'role')), 90),
        meta: '',
        description: polish(e && e.outcome, 'outcome')
      })).filter((it) => it.title || it.description)
    : (simpleItems('projects').length ? simpleItems('projects') : extra.projects);

  const certStruct = list('certEntries');
  const certifications = certStruct.length
    ? certStruct.map((e) => ({
        title: clean(titleCase(val(e, 'name')), 120),
        subtitle: clean(titleCase(val(e, 'provider')), 100),
        meta: clean(val(e, 'year'), 40),
        description: ''
      })).filter((it) => it.title)
    : (simpleItems('certifications').length ? simpleItems('certifications') : extra.certifications);

  const langStruct = list('languageEntries');
  const languages = langStruct.length
    ? langStruct.map((e) => ({
        title: clean(titleCase(val(e, 'name')), 60),
        subtitle: clean(titleCase(val(e, 'level')), 60),
        meta: '',
        description: ''
      })).filter((it) => it.title)
    : (simpleItems('languages').length ? simpleItems('languages') : extra.languages);

  const awardStruct = list('awardEntries');
  const awards = awardStruct.length
    ? awardStruct.map((e) => ({
        title: clean(titleCase(val(e, 'name')), 120),
        subtitle: clean(titleCase(val(e, 'issuer')), 100),
        meta: clean(val(e, 'year'), 40),
        description: ''
      })).filter((it) => it.title)
    : (simpleItems('awards').length ? simpleItems('awards') : extra.awards);

  const volStruct = list('volunteerEntries');
  const volunteerItems = volStruct.length
    ? volStruct.map((e) => ({
        title: clean(titleCase(val(e, 'role')), 100),
        subtitle: clean(titleCase(val(e, 'org')), 110),
        meta: clean(val(e, 'dates'), 60),
        description: polish(e && e.desc, 'desc')
      })).filter((it) => it.title || it.subtitle || it.description)
    : simpleItems('volunteering');

  const refStruct = list('referenceEntries');
  const references = refStruct.map((e) => {
    const contact = clean(val(e, 'contact'), 140);
    const isEmail = /@/.test(contact);
    return {
      title: clean(titleCase(val(e, 'name')), 100),
      subtitle: clean(titleCase(val(e, 'designation')), 140),
      meta: '',
      description: '',
      email: isEmail ? contact : '',
      phone: isEmail ? '' : contact
    };
  }).filter((it) => it.title || it.subtitle || it.email || it.phone);

  const interestItems = splitEntries(polishInterests(get('interests'), lang)).map((line) => {
    const td = splitTitleDesc(line);
    return { title: td.title, subtitle: '', meta: '', description: td.description };
  });
  const additional = [...volunteerItems, ...interestItems, ...extra.custom];

  const sections = [];
  const personalLabels = lang === 'bn'
    ? { fatherName: 'পিতার নাম', motherName: 'মাতার নাম', dateOfBirth: 'জন্মতারিখ', nationality: 'জাতীয়তা', sex: 'লিঙ্গ', maritalStatus: 'বৈবাহিক অবস্থা', religion: 'ধর্ম', bloodGroup: 'রক্তের গ্রুপ', permanentAddress: 'স্থায়ী ঠিকানা' }
    : { fatherName: "Father's Name", motherName: "Mother's Name", dateOfBirth: 'Date of Birth', nationality: 'Nationality', sex: 'Sex', maritalStatus: 'Marital Status', religion: 'Religion', bloodGroup: 'Blood Group', permanentAddress: 'Permanent Address' };
  const personalItems = Object.entries(personalLabels)
    .map(([key, label]) => ({ label, value: cleanMulti(get(key), 300) }))
    .filter((item) => item.value);
  const summary = get('summary')
    ? polishAnswer(get('summary'), { lang, key: 'summary', title: personal.title })
    : buildSummary(lang, {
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
  if (references.length) sections.push({ type: 'references', title: T.references, column: 'main', items: references });
  if (additional.length) sections.push({ type: 'custom', title: T.custom, column: 'main', items: additional });
  if (personalItems.length) sections.push({
    type: 'personal',
    title: lang === 'bn' ? 'ব্যক্তিগত তথ্য' : 'Personal Information',
    column: 'sidebar',
    items: personalItems
  });

  return { lang, personal, sections };
}
