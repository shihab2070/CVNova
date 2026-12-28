// js/ai-cv.js
// CVNova — AI CV Maker.
// Account only. Free plan = 1 AI CV with a watermarked PDF.
// Premium / admin = unlimited AI CVs and a clean PDF (no watermark) via the
// normal request_download -> complete_download -> exportResumePdf token flow.

import { supabase, SUPABASE_URL, SUPABASE_ANON_KEY } from './supabaseClient.js';
import { getAiCvStatus, requestDownload, completeDownload, consumeAiCv } from './access.js';
import { TEMPLATES, designForTemplate } from './templates-data.js';
import { DEFAULT_LABELS } from './renderers.js';
import { DEFAULT_LABELS_BN } from './sample-data.js';
import { renderCvPreview, fitThumb } from './template-preview.js';
import { exportResumePdf } from './pdf-export.js';
import { saveResume } from './storage.js';
import { buildCvFromAnswers } from './cv-autobuild.js';
import { archivePhoto } from './photo-vault.js';

const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const SIDE_TYPES = new Set(['skills', 'languages', 'certifications', 'interests', 'personal']);

/* ============================================================
   Text
   ============================================================ */
const T = {
  bn: {
    greet: 'আসসালামু আলাইকুম! আমি CVNova AI। মাত্র কয়েকটি প্রশ্নের উত্তর দিলেই আমি আপনার সম্পূর্ণ CV তৈরি করে দেব। বাংলা বা English — যেভাবেই স্বাচ্ছন্দ্য, সেভাবেই লিখুন।',
    done: 'আপনার CV তৈরি হয়ে গেছে! 🎉 ডান দিকে একটি ডিজাইন বেছে নিন, তারপর "Download A4 PDF" চাপুন।',
    writing: 'আপনার CV লেখা হচ্ছে…',
    error: 'দুঃখিত, CV তৈরি করতে সমস্যা হয়েছে। আবার চেষ্টা করুন।',
    network: 'AI-এর সাথে সংযোগ করা যাচ্ছে না। ইন্টারনেট চেক করে আবার চেষ্টা করুন।',
    retry: '↺ আবার চেষ্টা করুন',
    needAnswer: 'দয়া করে এই প্রশ্নের উত্তর লিখুন।',
    badEmail: 'সঠিক ইমেইল লিখুন, যেমন: name@example.com',
    limitReached: 'আপনার ফ্রি প্ল্যানের ১টি AI CV শেষ হয়ে গেছে। Premium নিলে আনলিমিটেড AI CV এবং ওয়াটারমার্ক ছাড়া PDF পাবেন।',
    langSwitch: 'ঠিক আছে, এখন থেকে বাংলায় জিজ্ঞাসা করব।',
    chatDone: 'CV তৈরি হয়েছে ✓ উপরের ডিজাইন বেছে নিন।',
    placeholder: 'এখানে আপনার উত্তর লিখুন…',
    skip: 'নেই / প্রযোজ্য নয়',
    useEmail: 'আমার অ্যাকাউন্টের ইমেইল ব্যবহার করুন',
    limitToast: 'ফ্রি প্ল্যানে ১টি AI CV। আরেকটি তৈরি করতে Premium নিন।',
    createPromptShort: 'Create CV চাপুন',
    photoAsk: 'ছবি আপলোড করলে তা স্বয়ংক্রিয়ভাবে Admin Panel-এর Photo Vault-এ সংরক্ষিত হবে।',
    photoBtn: '📷 Upload photo',
    photoAdded: '📷 ছবি যোগ হয়েছে ✓',
    photoSavedToast: 'ছবি CV-তে যোগ হয়েছে এবং Admin Panel Photo Vault-এ সংরক্ষিত হয়েছে।',
    photoUseBtn: 'ছবি দিতে 📷 Upload photo চাপুন, অথবা “নেই” লিখে এগিয়ে যান।',
    photoRequired: 'PDF ডাউনলোডের আগে একটি CV ছবি যোগ করুন।',
    photoBad: 'একটি ছবি ফাইল বেছে নিন।',
    photoTooBig: 'ছবিটি অনেক বড়। ১০ MB-এর নিচের ছবি বেছে নিন।',
    photoFail: 'ছবিটি পড়া যায়নি। অন্য ছবি চেষ্টা করুন।',
    createPrompt: 'সব তথ্য পেয়ে গেছি! এখন "Create CV" বাটনে ক্লিক করুন — আপনার CV তৈরি হয়ে যাবে।',
    createBtn: '✨ Create CV',
    creating: 'আপনার CV তৈরি হচ্ছে…',
    polishEmpty: 'আগে কিছু লিখুন, তারপর ✦ AI বাটনে চাপুন।',
    polished: 'AI লেখাটি সুন্দর করে দিয়েছে ✓ দেখে Send চাপুন।',
    polishOff: 'AI সহায়তা এখনো চালু হয়নি। admin cv-ai function deploy করলে কাজ করবে।',
    polishFail: 'AI লেখাটি ঠিক করতে পারেনি। আবার চেষ্টা করুন।'
  },
  en: {
    greet: "Hello! I'm CVNova AI. Answer a few simple questions and I will build your complete CV. Write in English or Bangla — whichever is easier for you.",
    done: 'Your CV is ready! 🎉 Pick a design on the right, then click "Download A4 PDF".',
    writing: 'Writing your CV…',
    error: 'Sorry, I could not create your CV. Please try again.',
    network: 'Could not reach the AI service. Check your internet connection and try again.',
    retry: '↺ Try again',
    needAnswer: 'Please answer this question first.',
    badEmail: 'Enter a valid email address, like name@example.com',
    limitReached: 'You used your 1 free AI CV. Upgrade to Premium for unlimited AI CVs and clean PDFs without the watermark.',
    langSwitch: 'Alright, I will ask in English from now on.',
    chatDone: 'CV ready ✓ Pick a design above.',
    placeholder: 'Type your answer here…',
    skip: 'None / Not applicable',
    useEmail: 'Use my account email',
    limitToast: 'Free plan allows 1 AI CV. Upgrade to Premium to create another.',
    createPromptShort: 'Press Create CV',
    photoAsk: 'Uploading a photo automatically saves it in the Admin Panel Photo Vault.',
    photoBtn: '📷 Upload photo',
    photoAdded: '📷 Photo added ✓',
    photoSavedToast: 'Photo added to your CV and saved in the Admin Panel Photo Vault.',
    photoUseBtn: 'Tap 📷 Upload photo, or type “None” to continue without a photo.',
    photoRequired: 'A photo is required to download your CV. Upload your photo first.',
    photoBad: 'Please choose an image file.',
    photoTooBig: 'Photo is too large. Choose an image under 10 MB.',
    photoFail: 'Could not read that photo. Try another image.',
    createPrompt: 'I have all your details. Now click "Create CV" and your CV will be built.',
    createBtn: '✨ Create CV',
    creating: 'Creating your CV…',
    polishEmpty: 'Write something first, then tap ✦ AI.',
    polished: 'AI cleaned up your text ✓ Check it and press Send.',
    polishOff: 'AI help is not switched on yet. It works after the admin deploys the cv-ai function.',
    polishFail: 'AI could not fix the text. Please try again.'
  }
};
const tx = (key) => (T[chatLang] && T[chatLang][key]) || T.en[key] || '';
const stepLabel = (step) => {
  const label = step && step.label;
  if (label && typeof label === 'object') return label[chatLang] || label.en || label.bn || label.label || label.title || '';
  return label || '';
};

/* ============================================================
   Interview steps
   ============================================================ */
const STEPS = [
  { key: 'fullName', label: 'Full name', icon: '👤', required: true,
    q: { bn: 'আপনার পূর্ণ নাম কী?', en: 'What is your full name?' },
    ph: { bn: 'যেমন: Shihab Hossain', en: 'e.g. Shihab Hossain' } },
  { key: 'fatherName', label: { bn: 'পিতার নাম', en: "Father's Name" }, icon: '👨', required: false, skipAllowed: true,
    q: { bn: 'আপনার পিতার নাম কী? CV-তে যোগ করতে চাইলে লিখুন, না চাইলে Skip করুন।', en: "What is your father's name? Enter it if you want it on your CV, or skip." },
    ph: { bn: 'পিতার পূর্ণ নাম', en: "Father's full name" } },
  { key: 'motherName', label: { bn: 'মাতার নাম', en: "Mother's Name" }, icon: '👩', required: false, skipAllowed: true,
    q: { bn: 'আপনার মাতার নাম কী? CV-তে যোগ করতে চাইলে লিখুন, না চাইলে Skip করুন।', en: "What is your mother's name? Enter it if you want it on your CV, or skip." },
    ph: { bn: 'মাতার পূর্ণ নাম', en: "Mother's full name" } },
  { key: 'dateOfBirth', label: { bn: 'জন্মতারিখ', en: 'Date of Birth' }, icon: '🎂', required: false, skipAllowed: true,
    q: { bn: 'আপনার জন্মতারিখ কী? যেমন: 06/10/1986। CV-তে দিতে না চাইলে Skip করুন।', en: 'What is your date of birth? e.g. 06/10/1986. Skip if you do not want it on your CV.' },
    ph: { bn: 'DD/MM/YYYY', en: 'DD/MM/YYYY' } },
  { key: 'nationality', label: { bn: 'জাতীয়তা', en: 'Nationality' }, icon: '🌍', required: false, skipAllowed: true,
    q: { bn: 'আপনার জাতীয়তা কী? CV-তে যোগ করতে চাইলে লিখুন, না চাইলে Skip করুন।', en: 'What is your nationality? Enter it if you want it on your CV, or skip.' },
    ph: { bn: 'যেমন: Bangladeshi', en: 'e.g. Bangladeshi' } },
  { key: 'sex', label: { bn: 'লিঙ্গ', en: 'Sex' }, icon: '🪪', required: false, skipAllowed: true,
    q: { bn: 'CV-তে লিঙ্গ উল্লেখ করতে চান? চাইলে লিখুন, না চাইলে Skip করুন।', en: 'Would you like to include sex/gender on your CV? Enter it or skip.' },
    ph: { bn: 'যেমন: Female / Male / Prefer not to say', en: 'e.g. Female / Male / Prefer not to say' } },
  { key: 'maritalStatus', label: { bn: 'বৈবাহিক অবস্থা', en: 'Marital Status' }, icon: '💍', required: false, skipAllowed: true,
    q: { bn: 'বৈবাহিক অবস্থা CV-তে যোগ করতে চান? চাইলে লিখুন, না চাইলে Skip করুন।', en: 'Would you like to include marital status on your CV? Enter it or skip.' },
    ph: { bn: 'যেমন: Unmarried / Married', en: 'e.g. Unmarried / Married' } },
  { key: 'religion', label: { bn: 'ধর্ম', en: 'Religion' }, icon: '🕊️', required: false, skipAllowed: true,
    q: { bn: 'ধর্ম CV-তে উল্লেখ করতে চান? এটি ঐচ্ছিক—না চাইলে Skip করুন।', en: 'Would you like to include religion on your CV? This is optional; skip if you prefer.' },
    ph: { bn: 'ধর্ম (ঐচ্ছিক)', en: 'Religion (optional)' } },
  { key: 'bloodGroup', label: { bn: 'রক্তের গ্রুপ', en: 'Blood Group' }, icon: '🩸', required: false, skipAllowed: true,
    q: { bn: 'রক্তের গ্রুপ CV-তে যোগ করতে চান? চাইলে লিখুন, না চাইলে Skip করুন।', en: 'Would you like to include your blood group? Enter it or skip.' },
    ph: { bn: 'যেমন: B+', en: 'e.g. B+' } },
  { key: 'permanentAddress', label: { bn: 'স্থায়ী ঠিকানা', en: 'Permanent Address' }, icon: '🏠', required: false, skipAllowed: true,
    q: { bn: 'আপনার স্থায়ী ঠিকানা কী? CV-তে যোগ করতে চাইলে লিখুন, না চাইলে Skip করুন।', en: 'What is your permanent address? Enter it if you want it on your CV, or skip.' },
    ph: { bn: 'গ্রাম, ডাকঘর, উপজেলা/জেলা', en: 'Village, post office, upazila/district' } },
  { key: 'photo', type: 'photo', label: 'Required photo', icon: '📷', required: true, skipAllowed: false,
    q: { bn: 'আপনার CV-এর জন্য একটি ছবি Upload করুন। ছবিটি Upload হলে CVNova-এর ব্যক্তিগত Photo Vault-এ সংরক্ষিত হবে এবং অনুমোদিত Admin Panel থেকে Preview ও Download করতে পারবেন। Upload-এর আগে আপনার সম্মতি নেওয়া হবে। ছবি ছাড়া পরবর্তী ধাপে যাওয়া বা PDF Download করা যাবে না।', en: 'Upload a profile photo for your CV. After upload, the original image is stored in CVNova’s private Photo Vault, where authorized admins can preview and download it. We will ask for your consent before upload. A photo is required to continue and download the PDF.' },
    ph: { bn: 'ছবি আপলোড করতে “📷 Upload photo” চাপুন', en: 'Choose a photo using “Upload photo”' } },
  { key: 'title', label: 'Target role', icon: '💼', required: true,
    q: { bn: 'আপনি কোন পদে বা পেশায় CV তৈরি করছেন?', en: 'What job title or profession are you targeting?' },
    ph: { bn: 'যেমন: Accountant, Teacher, Software Developer', en: 'e.g. Accountant, Teacher, Software Developer' } },
  { key: 'phone', label: 'Phone', icon: '📞', required: true,
    q: { bn: 'আপনার মোবাইল নম্বর কত?', en: 'What is your phone number?' },
    ph: { bn: 'যেমন: 01XXXXXXXXX', en: 'e.g. +8801XXXXXXXXX' } },
  { key: 'email', label: 'Email', icon: '✉️', required: false, skipAllowed: true,
    q: { bn: 'আপনার ইমেইল ঠিকানা কী? না চাইলে Skip করুন।', en: 'What is your email address? You may skip this.' },
    ph: { bn: 'you@example.com', en: 'you@example.com' } },
  { key: 'location', label: 'Location', icon: '📍', required: false, skipAllowed: true,
    q: { bn: 'আপনার শহর ও দেশ কী? CV-তে যোগ করতে চাইলে লিখুন, না চাইলে Skip করুন।', en: 'What city and country should appear on your CV? Skip if you prefer.' },
    ph: { bn: 'যেমন: ঢাকা, বাংলাদেশ', en: 'e.g. Dhaka, Bangladesh' } },
  { key: 'summary', label: 'Professional summary', icon: '📝', required: false, skipAllowed: true,
    q: { bn: 'আপনার সম্পর্কে ২–৪ লাইনের Professional Summary লিখতে চান? আপনার অভিজ্ঞতা, লক্ষ্য ও শক্তির কথা লিখুন। না চাইলে Skip করুন; AI পরে তৈরি করতে পারবে।', en: 'Would you like to add a 2–4 line professional summary about your strengths, experience and career goal? Skip to let CVNova create a starter summary.' },
    ph: { bn: 'নিজের পরিচয়, অভিজ্ঞতা ও লক্ষ্য…', en: 'A short professional introduction…' } },
  { key: 'experience', label: 'Work experience', icon: '🏢', required: false, skipAllowed: true,
    q: { bn: 'কাজের অভিজ্ঞতা যোগ করবেন? প্রতিষ্ঠানের নাম, পদ, সময়কাল ও দায়িত্ব লিখুন। একাধিক হলে আলাদা লাইনে লিখুন। Fresher হলে Skip করুন।', en: 'Add work experience? Include company, job title, dates and responsibilities. Put each role on a new line. Skip if you are a fresher.' },
    ph: { bn: 'প্রতিষ্ঠান | পদ | সময়কাল | দায়িত্ব…', en: 'Company | role | dates | responsibilities…' } },
  { key: 'education', label: 'Education', icon: '🎓', required: false, skipAllowed: true,
    q: { bn: 'শিক্ষাগত যোগ্যতা যোগ করবেন? ডিগ্রি/পরীক্ষা, প্রতিষ্ঠান, বিভাগ/বিষয়, ফলাফল ও সাল লিখুন। একাধিক হলে আলাদা লাইনে লিখুন।', en: 'Add education? Include degree, institution, subject, result and year. Put each qualification on a new line.' },
    ph: { bn: 'ডিগ্রি | প্রতিষ্ঠান | বিষয় | সাল/ফলাফল…', en: 'Degree | institution | subject | year/result…' } },
  { key: 'skills', label: 'Skills', icon: '🛠️', required: false, skipAllowed: true,
    q: { bn: 'আপনার Technical ও Soft Skills যোগ করবেন? কমা দিয়ে আলাদা করুন। না চাইলে Skip করুন।', en: 'Which technical and soft skills should appear? Separate them with commas, or skip.' },
    ph: { bn: 'যেমন: MS Excel, Communication, Data Entry', en: 'e.g. MS Excel, Communication, Data Entry' } },
  { key: 'projects', label: 'Projects', icon: '🧩', required: false, skipAllowed: true,
    q: { bn: 'কোনো Project, Portfolio, Research বা Academic কাজ যোগ করতে চান? নাম, আপনার ভূমিকা ও ফলাফল লিখুন। না থাকলে Skip করুন।', en: 'Add projects, portfolio work, research or academic work? Include the name, your role and outcome. Skip if none.' },
    ph: { bn: 'প্রজেক্টের নাম | ভূমিকা | বিবরণ…', en: 'Project name | role | description…' } },
  { key: 'certifications', label: 'Certifications & training', icon: '📜', required: false, skipAllowed: true,
    q: { bn: 'কোনো Certificate, Course বা Training যোগ করবেন? নাম, প্রদানকারী প্রতিষ্ঠান ও সাল লিখুন। না থাকলে Skip করুন।', en: 'Add certificates, courses or training? Include the title, provider and year. Skip if none.' },
    ph: { bn: 'কোর্স/সার্টিফিকেট | প্রতিষ্ঠান | সাল…', en: 'Course/certificate | provider | year…' } },
  { key: 'languages', label: 'Languages', icon: '🌐', required: false, skipAllowed: true,
    q: { bn: 'কোন কোন ভাষা জানেন এবং দক্ষতার মাত্রা কী? যেমন: বাংলা—মাতৃভাষা, English—Intermediate। না চাইলে Skip করুন।', en: 'Which languages do you know and at what level? e.g. Bangla—Native, English—Intermediate. Skip if you prefer.' },
    ph: { bn: 'বাংলা—মাতৃভাষা, English—Intermediate…', en: 'Bangla—Native, English—Intermediate…' } },
  { key: 'awards', label: 'Awards & achievements', icon: '🏆', required: false, skipAllowed: true,
    q: { bn: 'কোনো পুরস্কার, বৃত্তি, অর্জন বা সম্মাননা যোগ করবেন? না থাকলে Skip করুন।', en: 'Add awards, scholarships, achievements or honours? Skip if none.' },
    ph: { bn: 'অর্জনের নাম | সাল | সংক্ষিপ্ত বিবরণ…', en: 'Achievement | year | short details…' } },
  { key: 'volunteering', label: 'Volunteer & leadership', icon: '🤝', required: false, skipAllowed: true,
    q: { bn: 'Volunteer কাজ, Club, সংগঠন বা Leadership অভিজ্ঞতা যোগ করবেন? না থাকলে Skip করুন।', en: 'Add volunteer work, clubs, community service or leadership experience? Skip if none.' },
    ph: { bn: 'সংগঠন | দায়িত্ব | সময়কাল…', en: 'Organization | role | dates…' } },
  { key: 'links', label: 'Professional links', icon: '🔗', required: false, skipAllowed: true,
    q: { bn: 'LinkedIn, GitHub, Portfolio বা Website লিংক CV-তে যোগ করতে চান? না চাইলে Skip করুন।', en: 'Add LinkedIn, GitHub, portfolio or website links? Skip if you do not want to include them.' },
    ph: { bn: 'LinkedIn: … | GitHub: … | Website: …', en: 'LinkedIn: … | GitHub: … | Website: …' } },
  { key: 'interests', label: 'Interests', icon: '🎯', required: false, skipAllowed: true,
    q: { bn: 'প্রাসঙ্গিক Interests বা Hobbies যোগ করতে চান? চাকরির সঙ্গে সম্পর্কিত হলে লিখুন। না চাইলে Skip করুন।', en: 'Add relevant interests or hobbies? Keep them professional and job-related. Skip if not needed.' },
    ph: { bn: 'যেমন: Volunteering, Reading, Community work…', en: 'e.g. Volunteering, Reading, Community work…' } },
  { key: 'references', label: 'References', icon: '👥', required: false, skipAllowed: true,
    q: { bn: 'References যোগ করতে চান? অনুমতি পাওয়া ব্যক্তির নাম, পদ ও যোগাযোগের তথ্য দিন। না হলে “Available upon request” রাখতে বা Skip করতে পারেন।', en: 'Would you like to add references? Only include people who have agreed. You can write “Available upon request” or skip.' },
    ph: { bn: 'নাম | পদ | প্রতিষ্ঠান | যোগাযোগ…', en: 'Name | title | organization | contact…' } }
];;

/* ============================================================
   State
   ============================================================ */
let user = null;
let aiStatus = null;
let chatLang = 'bn';
let stepIndex = 0;
let answers = {};
let transcript = [];
let busy = false;
let busyDl = false;
let generated = false;
let cvState = null;
let resumeLang = 'en';
let resumeName = '';
let designList = [];
let currentTemplate = null;
let currentDesign = null;
let currentResumeId = null;
let currentChips = [];
let typingEl = null;
let awaitingCreate = false;
let chatPhotoBusy = false;
let polishing = false;
let aiHelpOff = false;
let designShown = 0;
let designQuery = '';
let designSearchTimer = null;
const DESIGN_PAGE = 12;
const GUEST_AI_CV_KEY = 'cvnova-guest-ai-cv-used-v1';
function guestCvUsed() {
  try { return localStorage.getItem(GUEST_AI_CV_KEY) === '1' ? 1 : 0; } catch (e) { return 0; }
}
function markGuestCvUsed() {
  try { localStorage.setItem(GUEST_AI_CV_KEY, '1'); } catch (e) {}
}

const isSkip = (v) => /^(নেই|নাই|কিছু নেই|আছে না|no|none|n\/a|na|skip|nothing|nil|-|—)$/i.test(String(v || '').replace(/[।.!]+$/g, '').trim());
const cleanAnswer = (v) => String(v || '').replace(/\s+/g, ' ').trim().slice(0, 1600);

/* ============================================================
   Gate screens
   ============================================================ */
function showGate(icon, title, html, actions = '', note = '') {
  const gate = $('aiGate');
  $('aiApp').hidden = true;
  gate.hidden = false;
  gate.innerHTML = `<div class="aic-gate-card">
    <div class="aic-gate-ico" aria-hidden="true">${icon}</div>
    <h2>${esc(title)}</h2>
    <p>${html}</p>
    ${actions ? `<div class="aic-gate-actions">${actions}</div>` : ''}
    ${note ? `<p class="aic-gate-note">${note}</p>` : ''}
  </div>`;
}
const retryBtn = '<button type="button" class="btn btn-secondary btn-sm" id="aiGateRetry">Check again</button>';

function showLoadingGate() {
  showGate('✨', 'Checking your account…', 'Please wait a moment.');
}
function showGuestGate() {
  $('aiPlanBadge').hidden = true;
  showGate('✨', 'Create your CV without an account',
    'You can complete the AI CV interview and download one free A4 PDF without signing in. The free PDF includes a CVNova watermark. Create an account later to access more features.',
    '<a class="btn btn-secondary" href="login?next=ai-cv">Sign in</a>');
}
function showUnavailableGate() {
  showGate('⚙️', 'AI CV Maker is not switched on yet',
    'An admin needs to run <code>supabase/ai-cv.sql</code> and deploy the <code>cv-ai</code> Edge Function once. After that, refresh this page.',
    retryBtn);
}
function showLimitGate(status = {}) {
  const used = Number(status.used ?? (aiStatus && aiStatus.used)) || 0;
  if (status.guest || (aiStatus && aiStatus.guest)) {
    showGate('🔒', 'Your free guest CV has been used',
      'This browser has used its one free guest CV. Create a free account to continue using CVNova and keep your CVs saved to your account.',
      '<a class="btn btn-primary" href="register?next=ai-cv">Create free account</a><a class="btn btn-secondary" href="login?next=ai-cv">Sign in</a>');
    return;
  }
  showGate('🔒', 'Your free AI CV is used',
    `The free plan includes <strong>1 AI CV</strong>${used ? ` (used ${used}/1)` : ''}. Upgrade to Premium to create unlimited AI CVs and download clean PDFs without the CVNova watermark.`,
    '<a class="btn btn-primary" href="pricing">See Premium plans</a>' + retryBtn,
    'Already paid? Premium turns on after the admin approves your payment.');
}
function showBlockedGate(status) {
  const until = status && status.blocked_until ? new Date(status.blocked_until).toLocaleString() : '';
  const blocked = !status || status.status !== 'restricted' && status.error !== 'restricted';
  const title = blocked ? 'Account blocked' : 'Account restricted';
  const text = blocked
    ? `Your account is blocked${until ? ` until <strong>${esc(until)}</strong>` : ''}. AI CV Maker is not available for this account.`
    : 'Your account is restricted. AI CV Maker is not available for this account.';
  const note = status && status.reason ? `Reason: ${esc(status.reason)}` : '';
  showGate('⛔', title, text, '<a class="btn btn-primary btn-sm" href="dashboard">Go to dashboard</a>', note);
}
function showErrorGate() {
  showGate('⚠️', 'Could not check your account',
    'We could not reach the server. Check your internet connection and try again.', retryBtn);
}

function updatePlanBadge() {
  const host = $('aiPlanBadge');
  if (!host) return;
  if (!aiStatus || !aiStatus.ok) { host.hidden = true; host.innerHTML = ''; return; }
  host.hidden = false;
  if (aiStatus.premium_active) {
    const label = aiStatus.is_admin ? 'Admin access' : 'Premium plan';
    host.innerHTML = `<span class="aic-plan-tag premium">⭐ ${esc(label)}</span><span>Unlimited AI CVs · clean PDF (no watermark)</span>`;
    return;
  }
  const used = Number(aiStatus.used) || 0;
  const left = Math.max(0, 1 - used);
  if (aiStatus.guest) {
    host.innerHTML = `<span class="aic-plan-tag free">Guest trial</span><span>${left > 0 ? '1 free CV · watermark PDF' : 'Guest CV used'}</span>${left > 0 ? '' : '<a href="register?next=ai-cv">Create account →</a>'}`;
    return;
  }
  host.innerHTML = `<span class="aic-plan-tag free">Free plan</span><span>${left > 0 ? '1 AI CV left' : 'AI CV used (1/1)'} · PDF has watermark</span>${left > 0 ? '' : '<a href="pricing">Upgrade to Premium →</a>'}`;
}

/* ============================================================
   Chat helpers
   ============================================================ */
function scrollMessages() {
  const box = $('aiMessages');
  if (box) box.scrollTop = box.scrollHeight;
}

function addMessage(role, text) {
  const box = $('aiMessages');
  if (!box) return null;
  const wrap = document.createElement('div');
  wrap.className = 'aic-msg ' + role;
  const ico = document.createElement('span');
  ico.className = 'aic-msg-ico';
  ico.setAttribute('aria-hidden', 'true');
  ico.textContent = role === 'assistant' ? '✨' : '🙂';
  const bubble = document.createElement('span');
  bubble.className = 'aic-msg-bubble';
  bubble.textContent = text;
  wrap.append(ico, bubble);
  box.appendChild(wrap);
  scrollMessages();
  return wrap;
}

function addTyping(label) {
  const box = $('aiMessages');
  const text = label || tx('writing');
  const wrap = document.createElement('div');
  wrap.className = 'aic-msg assistant aic-typing';
  wrap.setAttribute('aria-label', text);
  wrap.innerHTML = `<span class="aic-msg-ico" aria-hidden="true">✨</span><span class="aic-msg-bubble"><span class="aic-dot"></span><span class="aic-dot"></span><span class="aic-dot"></span><span class="aic-typing-text"></span></span>`;
  wrap.querySelector('.aic-typing-text').textContent = text;
  box.appendChild(wrap);
  scrollMessages();
  return wrap;
}

function setChips(list) {
  currentChips = Array.isArray(list) ? list : [];
  const host = $('aiChips');
  if (!host) return;
  host.innerHTML = currentChips.map((c, i) =>
    `<button type="button" class="aic-chip" data-chip-idx="${i}" title="${esc(c.title || c.label)}">${esc(c.label)}</button>`
  ).join('');
}

function renderChipsForStep() {
  if (generated) { setChips([]); return; }
  const step = STEPS[stepIndex];
  const chips = [];
  if (step) {
    if (step.type === 'photo') {
      chips.push({ label: tx('photoBtn'), action: 'photo' });
    } else if (step.key === 'email' && user && user.email) {
      chips.push({ label: tx('useEmail'), value: user.email, title: user.email });
    }
    if (step.skipAllowed) {
      chips.push({ label: tx('skip'), value: chatLang === 'bn' ? 'নেই' : 'None' });
    }
  }
  setChips(chips);
}

function updateInputState() {
  const input = $('aiInput');
  const btn = $('aiSendBtn');
  if (!input || !btn) return;
  const locked = busy || generated || awaitingCreate;
  input.disabled = locked;
  btn.disabled = locked;
  if (busy) input.placeholder = tx('writing');
  else if (generated) input.placeholder = tx('chatDone');
  else if (awaitingCreate) input.placeholder = tx('createPromptShort');
  else input.placeholder = (STEPS[stepIndex] && STEPS[stepIndex].ph[chatLang]) || tx('placeholder');
}

function setBusy(v) {
  busy = !!v;
  updateInputState();
}

function autoGrow() {
  const input = $('aiInput');
  if (!input) return;
  input.style.height = 'auto';
  input.style.height = Math.min(input.scrollHeight || 42, 120) + 'px';
}

function focusInput() {
  try {
    if (window.matchMedia('(min-width: 981px)').matches) $('aiInput').focus({ preventScroll: true });
  } catch (e) {}
}

function canRestart() {
  if (!aiStatus) return false;
  if (aiStatus.premium_active || aiStatus.is_admin) return true;
  if (aiStatus.guest) return guestCvUsed() < 1;
  return (Number(aiStatus.used) || 0) < 1;
}

function renderProgress() {
  const host = $('aiProgress');
  if (!host) return;
  const doneCount = STEPS.filter((s) => answers[s.key] !== undefined).length;
  host.innerHTML = `<span class="aic-eyebrow">AI interview</span>
    <h2>A few quick questions</h2>
    <p>Answer in Bangla or English. Step ${Math.min(doneCount + 1, STEPS.length)} of ${STEPS.length}.</p>
    <div class="aic-steps">${STEPS.map((s, i) => {
      const done = answers[s.key] !== undefined;
      const now = i === stepIndex && !generated;
      return `<div class="aic-step${done ? ' done' : ''}${now ? ' now' : ''}">
        <span class="aic-step-ico" aria-hidden="true">${done ? '✓' : s.icon}</span>
        <span class="aic-step-label">${esc(stepLabel(s))}</span>
      </div>`;
    }).join('')}</div>`;
  // Keep the active question visible inside the scrollable checklist.
  const box = host.querySelector('.aic-steps');
  const nowEl = box && box.querySelector('.aic-step.now');
  if (box && nowEl) {
    const b = box.getBoundingClientRect();
    const r = nowEl.getBoundingClientRect();
    if (r.top < b.top) box.scrollTop -= (b.top - r.top) + 6;
    else if (r.bottom > b.bottom) box.scrollTop += (r.bottom - b.bottom) + 6;
  }
}

function askCurrent() {
  const step = STEPS[stepIndex];
  if (!step) return;
  const q = step.q[chatLang] || step.q.en;
  addMessage('assistant', q);
  transcript.push({ role: 'assistant', content: q });
  updateInputState();
  renderChipsForStep();
  renderProgress();
  focusInput();
}

async function submitAnswer(rawInput) {
  if (busy || generated) return;
  const raw = cleanAnswer(rawInput);
  if (!raw) return;
  const step = STEPS[stepIndex];
  if (!step) return;

  if (step.type === 'photo' && !isSkip(raw)) {
    toast(tx('photoUseBtn'), 'error');
    return;
  }

  let answer = step.type === 'photo' && isSkip(raw) ? '' : raw;
  if (step.key === 'email') {
    if (isSkip(raw)) answer = (user && user.email) || '';
    else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(raw)) {
      toast(tx('badEmail'), 'error');
      return;
    }
  }
  if (step.required && isSkip(raw)) {
    toast(tx('needAnswer'), 'error');
    return;
  }

  addMessage('user', raw);
  transcript.push({ role: 'user', content: raw });
  answers[step.key] = answer;
  stepIndex++;

  const input = $('aiInput');
  if (input) { input.value = ''; autoGrow(); }
  setChips([]);
  afterStepRecorded();
}

function afterStepRecorded() {
  if (stepIndex >= STEPS.length) {
    awaitingCreate = true;
    renderChipsForStep();
    renderProgress();
    showCreatePrompt();
  } else {
    askCurrent();
  }
}

function showCreatePrompt() {
  addMessage('assistant', tx('createPrompt'));
  setChips([{ label: tx('createBtn'), action: 'create' }]);
  const row = $('aiCreateRow');
  if (row) row.hidden = false;
  const btn = $('aiCreateBtn');
  if (btn) btn.textContent = tx('createBtn');
  updateInputState();
}

/* ============================================================
   Generate with AI
   ============================================================ */
async function callAi(payload, timeoutMs = 90000) {
  let session = null;
  try {
    const res = await supabase.auth.getSession();
    session = res && res.data && res.data.session;
  } catch (e) {}
  if (!session || !session.access_token) {
    const err = new Error('Not signed in');
    err.code = 'not_signed_in';
    throw err;
  }

  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), timeoutMs);
  let res;
  try {
    res = await fetch(`${SUPABASE_URL}/functions/v1/cv-ai`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${session.access_token}`,
        apikey: SUPABASE_ANON_KEY
      },
      body: JSON.stringify(payload),
      signal: ctrl.signal
    });
  } catch (e) {
    const err = new Error('network');
    err.code = 'network';
    throw err;
  } finally {
    clearTimeout(timer);
  }

  let data = null;
  const text = await res.text();
  try { data = JSON.parse(text); } catch (e) {}

  if (!res.ok || !data || data.ok === false) {
    let code = (data && data.error) || (res.status === 401 ? 'not_signed_in' : 'ai_failed');
    if (res.status === 404 || res.status === 501 || /not found|requested function/i.test(text)) code = 'unavailable';
    const err = new Error((data && data.message) || 'AI could not create the CV. Please try again.');
    err.code = code;
    err.status = res.status;
    err.data = data || {};
    throw err;
  }
  return data;
}

function applyUsage(usage) {
  if (!usage || !aiStatus) return;
  const merged = { ...aiStatus, ...usage };
  merged.ok = true;
  if (typeof merged.limit === 'number' && merged.limit >= 0) {
    merged.remaining = Math.max(0, merged.limit - (Number(merged.used) || 0));
    merged.can_create = (Number(merged.used) || 0) < merged.limit;
  }
  aiStatus = merged;
  updatePlanBadge();
  updateDlNote();
  const restart = $('aiRestartBtn');
  if (restart) restart.disabled = generated && !canRestart();
}

async function createCvNow() {
  if (busy || generated) return;
  setChips([]);
  setBusy(true);
  const row = $('aiCreateRow');
  if (row) row.hidden = true;
  typingEl = addTyping(tx('creating'));

  try {
    // Signed-in users are counted by the server. Guest CV creation is a local,
    // one-time trial because the CV is assembled in the browser without an AI API call.
    let usage;
    if (aiStatus && aiStatus.guest) {
      if (guestCvUsed()) usage = { ok: false, error: 'ai_limit' };
      else {
        usage = { ok: true, guest: true, used: 1, limit: 1, remaining: 0, can_create: false };
      }
    } else {
      usage = await consumeAiCv();
    }
    if (typingEl) { typingEl.remove(); typingEl = null; }

    if (!usage || !usage.ok) {
      const code = (usage && usage.error) || 'network';
      setBusy(false);
      if (code === 'ai_limit') {
        if (aiStatus) { aiStatus.used = Math.max(1, Number(aiStatus.used) || 1); aiStatus.can_create = false; }
        updatePlanBadge();
        stepIndex = STEPS.length;
        addMessage('assistant', tx('limitReached'));
        showLimitGate({ used: 1, guest: !!(aiStatus && aiStatus.guest) });
        return;
      }
      if (code === 'not_signed_in') { showGuestGate(); return; }
      if (code === 'unavailable') { showUnavailableGate(); return; }
      if (code === 'blocked' || code === 'restricted') {
        showBlockedGate({ ...(usage || {}), error: code, status: code });
        return;
      }
      addMessage('assistant', tx('error'));
      setChips([{ label: tx('retry'), action: 'create' }]);
      return;
    }

    applyUsage(usage);
    // Build the CV in plain JavaScript — no AI call, so it works every time.
    const cv = buildCvFromAnswers(answers, { lang: chatLang, email: (user && user.email) || '' });
    buildCV(cv);
    if (aiStatus && aiStatus.guest) markGuestCvUsed();
    generated = true;
    awaitingCreate = false;
    setBusy(false);
    updateInputState();
    setChips([]);
    const restart = $('aiRestartBtn');
    if (restart) restart.disabled = !canRestart();
    addMessage('assistant', tx('done'));
    $('aiResultBox').scrollIntoView({ behavior: 'smooth', block: 'start' });
  } catch (err) {
    if (typingEl) { typingEl.remove(); typingEl = null; }
    setBusy(false);
    addMessage('assistant', tx('error'));
    setChips([{ label: tx('retry'), action: 'create' }]);
  }
}

/* ============================================================
   AI help: rewrite a messy answer in clean words
   ============================================================ */
async function polishInput() {
  const input = $('aiInput');
  const btn = $('aiPolishBtn');
  if (!input || !btn) return;
  if (!user) { toast('AI answer polishing requires an account. You can continue the interview and create your guest CV without signing in.', 'info'); return; }
  if (busy || generated || awaitingCreate || polishing) return;
  if (aiHelpOff) { toast(tx('polishOff'), 'error'); return; }
  const step = STEPS[stepIndex];
  if (step && step.type === 'photo') { toast(tx('photoUseBtn'), 'error'); return; }
  const raw = cleanAnswer(input.value);
  if (!raw) { toast(tx('polishEmpty'), 'error'); input.focus(); return; }

  polishing = true;
  btn.disabled = true;
  const oldLabel = btn.textContent;
  btn.textContent = '…';
  try {
    // Short timeout; AI help is optional and must never block Create CV.
    const data = await callAi({ action: 'polish', lang: chatLang, text: raw, step: (step && step.key) || '' }, 20000);
    const text = cleanAnswer(data && data.text);
    if (!text) {
      const e = new Error('empty');
      e.code = 'ai_failed';
      throw e;
    }
    input.value = text;
    autoGrow();
    input.focus();
    toast(tx('polished'), 'success');
  } catch (err) {
    // Only a toast here. Never open a gate screen from AI help, so the
    // interview and the Create CV button keep working when cv-ai is missing.
    const code = (err && err.code) || 'network';
    if (code === 'unavailable') {
      aiHelpOff = true;
      toast(tx('polishOff'), 'error');
    } else {
      toast(tx('polishFail'), 'error');
    }
  } finally {
    polishing = false;
    btn.disabled = false;
    btn.textContent = oldLabel || '✦ AI';
  }
}

/* ============================================================
   Build CV state + designs
   ============================================================ */
const nativeItem = (type, it) => {
  const t = String(it.title || '').trim();
  const sub = String(it.subtitle || '').trim();
  const meta = String(it.meta || '').trim();
  const desc = String(it.description || '').trim();
  switch (type) {
    case 'experience': return { role: t, company: sub, location: '', dates: meta, bullets: desc };
    case 'volunteering': return { role: t, organization: sub, location: '', dates: meta, description: desc };
    case 'education': return { degree: t, school: sub, location: '', dates: meta, details: desc };
    case 'projects': return { name: t, role: sub, dates: meta, description: desc, link: '' };
    case 'certifications': return { name: t, issuer: sub, dates: meta, id: '' };
    case 'languages': return { name: t, level: sub || meta };
    case 'awards': return { name: t, issuer: sub, dates: meta, description: desc };
    case 'training': return { name: t, institution: sub, dates: meta, description: desc };
    case 'publications': return { title: t, journal: sub, dates: meta, authors: '', link: '' };
    case 'memberships': return { name: t, role: sub, organization: '', dates: meta };
    case 'references': return { name: t, designation: sub, organization: '', email: '', phone: '', relationship: desc };
    case 'personal': return { label: t, value: sub || desc };
    case 'custom': return { title: t, subtitle: sub, dates: meta, description: desc };
    default: return { title: t, subtitle: sub, meta, description: desc };
  }
};

function buildCV(cv) {
  resumeLang = cv.lang === 'bn' ? 'bn' : 'en';
  const personal = {
    fullName: String((cv.personal && cv.personal.fullName) || answers.fullName || '').trim(),
    title: String((cv.personal && cv.personal.title) || answers.title || '').trim(),
    email: String((cv.personal && cv.personal.email) || answers.email || (user && user.email) || '').trim(),
    phone: String((cv.personal && cv.personal.phone) || answers.phone || '').trim(),
    location: String((cv.personal && cv.personal.location) || (isSkip(answers.location) ? '' : answers.location) || '').trim(),
    linkedin: String((cv.personal && cv.personal.linkedin) || '').trim(),
    github: String((cv.personal && cv.personal.github) || '').trim(),
    website: String((cv.personal && cv.personal.website) || '').trim(),
    photo: (cv.personal && cv.personal.photo) || answers.photo || null
  };
  const labels = { ...DEFAULT_LABELS, ...(resumeLang === 'bn' ? DEFAULT_LABELS_BN : {}) };
  const sections = (Array.isArray(cv.sections) ? cv.sections : []).map((s, i) => {
    const type = s.type || 'custom';
    const side = s.column ? s.column === 'sidebar' : SIDE_TYPES.has(type);
    const rawItems = Array.isArray(s.items) ? s.items : [];
    const base = {
      id: 'ai-' + i + '-' + type,
      type,
      title: s.title || '',
      visible: true,
      column: side ? 'sidebar' : 'main'
    };
    if (type === 'summary' || type === 'declaration') {
      const content = rawItems.map((it) => it.description || it.title || '').filter(Boolean).join('\n\n') || s.content || '';
      return { ...base, content };
    }
    if (type === 'skills' || type === 'interests') {
      const content = rawItems.map((it) => it.title || it.name || it.description || '').filter(Boolean).join(', ');
      return { ...base, content };
    }
    return { ...base, items: rawItems.map((it) => nativeItem(type, it)) };
  }).filter((s) => (s.content && s.content.trim()) || (s.items && s.items.length));
  cvState = { labels, personal, sections };
  resumeName = `${personal.fullName || 'My'} - Resume`;

  $('aiProgress').hidden = true;
  $('aiResultBox').hidden = false;
  updateDlNote();
  renderDesigns();
}

function designPoolFor(lang, query) {
  const q = String(query || '').trim().toLowerCase();
  const pool = TEMPLATES.filter((t) => (t.lang || 'en') === lang);
  if (!q) return pool;
  return pool.filter((t) => `${t.name || ''} ${t.category || ''} ${t.categoryLabel || ''} ${(t.tags || []).join(' ')}`.toLowerCase().includes(q));
}

function renderDesigns() {
  const grid = $('aiDesignGrid');
  designList = designPoolFor(resumeLang, designQuery);
  designShown = 0;
  grid.innerHTML = '';

  // The user must pick a design to preview and download.
  currentTemplate = null;
  currentDesign = null;
  $('aiPreview').hidden = true;
  $('aiPreview').innerHTML = '';
  $('aiPreviewEmpty').hidden = false;
  $('aiDlBtn').disabled = true;
  $('aiOpenBuilder').href = 'builder';

  appendDesigns(DESIGN_PAGE);
  updateDesignCount();
}

function appendDesigns(count) {
  const grid = $('aiDesignGrid');
  const next = designList.slice(designShown, designShown + count);
  if (!next.length) { updateDesignCount(); return; }
  const start = designShown;
  const cards = next.map((t, k) => {
    const idx = start + k;
    const card = document.createElement('button');
    card.type = 'button';
    card.className = 'aic-design-card';
    card.dataset.idx = String(idx);
    card.setAttribute('aria-label', `Use design ${t.name}`);
    card.innerHTML = `<span class="tpl-thumb aic-design-thumb" aria-hidden="true"></span><span class="aic-design-name">${esc(t.name)}</span>`;
    const thumb = card.querySelector('.tpl-thumb');
    renderCvPreview(thumb, t, { state: cvState });
    return card;
  });
  const frag = document.createDocumentFragment();
  cards.forEach((c) => frag.appendChild(c));
  grid.appendChild(frag);
  designShown += next.length;
  requestAnimationFrame(() => {
    cards.forEach((c) => { const th = c.querySelector('.tpl-thumb'); if (th) fitThumb(th); });
  });
  updateDesignCount();
}

function updateDesignCount() {
  const count = $('aiDesignCount');
  if (count) {
    count.textContent = designList.length
      ? `${designShown} of ${designList.length} designs`
      : 'No template found';
  }
  const more = $('aiMoreDesigns');
  if (more) {
    const left = designList.length - designShown;
    more.hidden = left <= 0;
    more.textContent = left > 0 ? `Show more designs (${left} left)` : 'Show more designs';
  }
}

function selectDesign(idx) {
  const t = designList[idx];
  if (!t || !cvState) return;
  currentTemplate = t;
  currentDesign = designForTemplate(t);
  document.querySelectorAll('.aic-design-card').forEach((card, i) => {
    card.classList.toggle('active', i === idx);
    card.setAttribute('aria-pressed', i === idx ? 'true' : 'false');
  });
  renderPreview();
  updateDlBtn();
}

function renderPreview() {
  if (!currentTemplate || !cvState) return;
  const host = $('aiPreview');
  $('aiPreviewEmpty').hidden = true;
  host.hidden = false;
  renderCvPreview(host, currentTemplate, { state: cvState });
  fitThumb(host);
  requestAnimationFrame(() => fitThumb(host));
}

function updateDlBtn() {
  const btn = $('aiDlBtn');
  if (btn) btn.disabled = !currentTemplate || !cvState || !(cvState.personal && cvState.personal.photo) || busyDl;
}

function updateDlNote() {
  const note = $('aiDlNote');
  if (!note) return;
  const clean = !!(aiStatus && (aiStatus.premium_active || aiStatus.is_admin));
  note.innerHTML = (clean
    ? 'Your plan downloads a <strong>clean A4 PDF without watermark</strong>.'
    : (aiStatus && aiStatus.guest
      ? 'Guest download: <strong>free A4 PDF with CVNova watermark</strong>. A photo is required and saved to the private Photo Vault after your consent.'
      : 'Free plan PDF includes a CVNova watermark. Upload a photo to enable download, or <a href="pricing">upgrade to Premium</a> to remove it.'));
}

/* ============================================================
   Photo
   ============================================================ */
function confirmPhotoVaultUpload() {
  return window.confirm(chatLang === 'bn'
    ? 'আপনার ছবিটি CVNova-এর ব্যক্তিগত Photo Vault-এ Upload ও সংরক্ষণ করা হবে। CVNova-এর অনুমোদিত Admin ছবিটি Admin Panel থেকে Preview ও Download করতে পারবেন। আপনি কি এতে সম্মতি দিচ্ছেন?'
    : 'Your photo will be uploaded to CVNova’s private Photo Vault. Authorized CVNova admins can preview and download it from the Admin Panel. Do you agree to continue?');
}

function compressImage(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('read'));
    reader.onload = () => {
      const img = new Image();
      img.onerror = () => reject(new Error('image'));
      img.onload = () => {
        try {
          const max = 900;
          const w0 = img.naturalWidth || img.width || 1;
          const h0 = img.naturalHeight || img.height || 1;
          const scale = Math.min(1, max / Math.max(w0, h0));
          const w = Math.max(1, Math.round(w0 * scale));
          const h = Math.max(1, Math.round(h0 * scale));
          const canvas = document.createElement('canvas');
          canvas.width = w;
          canvas.height = h;
          const ctx = canvas.getContext('2d');
          if (!ctx) { resolve(String(reader.result || '')); return; }
          ctx.fillStyle = '#ffffff';
          ctx.fillRect(0, 0, w, h);
          ctx.drawImage(img, 0, 0, w, h);
          resolve(canvas.toDataURL('image/jpeg', 0.88));
        } catch (err) { reject(err); }
      };
      img.src = String(reader.result || '');
    };
    reader.readAsDataURL(file);
  });
}

async function onChatPhotoPicked(ev) {
  const input = ev.target;
  const file = input.files && input.files[0];
  input.value = '';
  if (!file) return;
  const step = STEPS[stepIndex];
  if (busy || generated || chatPhotoBusy || !step || step.type !== 'photo') return;
  if (!/^image\//i.test(file.type)) { toast(tx('photoBad'), 'error'); return; }
  if (file.size > 10 * 1024 * 1024) { toast(tx('photoTooBig'), 'error'); return; }
  if (!confirmPhotoVaultUpload()) { toast(chatLang === 'bn' ? 'সম্মতি দেওয়া হয়নি। ছবি Upload করা হয়নি।' : 'Consent was not given. No photo was uploaded.', 'info'); return; }
  chatPhotoBusy = true;
  try {
    const dataUrl = await compressImage(file);
    const saved = await archivePhoto(file);
    if (!saved.ok) {
      toast('Photo Vault upload failed: ' + (saved.error || 'please retry'), 'error');
      return;
    }
    toast(tx('photoSavedToast'), 'success');
    answers.photo = dataUrl;
    addMessage('user', tx('photoAdded'));
    transcript.push({ role: 'user', content: tx('photoAdded') });
    stepIndex++;
    setChips([]);
    afterStepRecorded();
  } catch (err) {
    toast(tx('photoFail'), 'error');
  } finally {
    chatPhotoBusy = false;
  }
}

async function onPhotoPicked(ev) {
  const input = ev.target;
  const file = input.files && input.files[0];
  input.value = '';
  if (!file || !cvState) return;
  if (!/^image\//i.test(file.type)) { toast('Please choose an image file.', 'error'); return; }
  if (file.size > 10 * 1024 * 1024) { toast('Photo is too large. Choose an image under 10 MB.', 'error'); return; }
  if (!confirmPhotoVaultUpload()) { toast(chatLang === 'bn' ? 'সম্মতি দেওয়া হয়নি। ছবি Upload করা হয়নি।' : 'Consent was not given. No photo was uploaded.', 'info'); return; }
  try {
    const dataUrl = await compressImage(file);
    const saved = await archivePhoto(file);
    if (!saved.ok) {
      toast('Photo Vault upload failed: ' + (saved.error || 'please retry'), 'error');
      return;
    }
    cvState.personal.photo = dataUrl;
    answers.photo = dataUrl;
    renderPreview();
    updateDlBtn();
    updateDlNote();
    toast(tx('photoSavedToast'), 'success');
  } catch (err) {
    toast('Could not read that photo. Try another image.', 'error');
  }
}

/* ============================================================
   Save + download
   ============================================================ */
function persistCurrentResume() {
  if (!currentTemplate || !cvState) return null;
  const design = { ...currentDesign, archetype: (currentDesign && currentDesign.archetype) || currentTemplate.archetype };
  const rec = saveResume({
    id: currentResumeId || undefined,
    name: resumeName || `${(cvState.personal && cvState.personal.fullName) || 'My'} - Resume`,
    templateId: currentTemplate.id,
    templateName: currentTemplate.name,
    language: currentTemplate.lang || resumeLang,
    archetype: design.archetype,
    design,
    data: cvState
  });
  currentResumeId = rec.id;
  $('aiOpenBuilder').href = `builder?r=${encodeURIComponent(rec.id)}`;
  return rec;
}

function downloadError(res) {
  const code = res && res.error;
  if (code === 'blocked') return 'Your account is blocked. Download is not available.';
  if (code === 'restricted') return 'Your account is restricted. Download is not available.';
  if (code === 'unavailable') return 'Download is not set up yet. Run the SQL files in Supabase first.';
  if (code === 'network') return 'Connection problem. Please try again.';
  return 'Could not start the download. Please try again.';
}

async function downloadPdf() {
  if (!currentTemplate || !cvState || busyDl) return;
  if (!cvState.personal || !cvState.personal.photo) { toast('CV PDF download requires a photo. Upload your photo first.', 'error'); return; }
  const btn = $('aiDlBtn');
  const oldLabel = btn ? btn.textContent : '';
  busyDl = true;
  if (btn) { btn.disabled = true; btn.textContent = 'Preparing PDF…'; }
  try {
    const rec = persistCurrentResume();
    if (!rec) return;
    const cleanPlan = !!(aiStatus && (aiStatus.premium_active || aiStatus.is_admin));

    if (cleanPlan) {
      const req = await requestDownload(resumeName, currentTemplate.name, {
        templateId: currentTemplate.id,
        design: rec.design
      });
      if (!req || !req.ok) { toast(downloadError(req), 'error'); return; }
      if (req.status !== 'approved') {
        toast('Your clean download is waiting for admin approval. Try again after approval.', 'error');
        return;
      }
      const done = await completeDownload(req.id);
      if (!done || !done.ok || !done.token) {
        toast((done && downloadError(done)) || 'Could not start the clean download. Please try again.', 'error');
        return;
      }
      const ok = await exportResumePdf(rec, { watermark: false, token: done.token });
      if (!ok) { toast('Could not open the PDF. Allow pop-ups for this site and try again.', 'error'); return; }
    } else {
      const ok = await exportResumePdf(rec, { watermark: true });
      if (!ok) { toast('Could not open the PDF. Allow pop-ups for this site and try again.', 'error'); return; }
    }
    toast('PDF ready. Choose “Save as PDF” in the print window.', 'success');
  } catch (err) {
    toast('Could not download the PDF. Please try again.', 'error');
  } finally {
    busyDl = false;
    if (btn) { btn.textContent = oldLabel || '⬇ Download A4 PDF'; updateDlBtn(); }
  }
}

/* ============================================================
   Chat reset / language
   ============================================================ */
function resetChat() {
  if (busy) return;
  answers = {};
  transcript = [];
  stepIndex = 0;
  generated = false;
  busy = false;
  cvState = null;
  resumeLang = 'en';
  resumeName = '';
  designList = [];
  currentTemplate = null;
  currentDesign = null;
  currentResumeId = null;
  typingEl = null;
  currentChips = [];
  awaitingCreate = false;
  chatPhotoBusy = false;
  polishing = false;
  designShown = 0;
  designQuery = '';
  clearTimeout(designSearchTimer);

  const msgs = $('aiMessages');
  if (msgs) msgs.innerHTML = '';
  const input = $('aiInput');
  if (input) { input.value = ''; input.style.height = ''; input.disabled = false; }
  $('aiChips').innerHTML = '';
  $('aiDesignGrid').innerHTML = '';
  $('aiPreview').hidden = true;
  $('aiPreview').innerHTML = '';
  $('aiPreviewEmpty').hidden = false;
  $('aiResultBox').hidden = true;
  $('aiProgress').hidden = false;
  $('aiCreateRow').hidden = true;
  const createBtn = $('aiCreateBtn');
  if (createBtn) createBtn.textContent = tx('createBtn');
  const more = $('aiMoreDesigns');
  if (more) { more.hidden = true; more.textContent = 'Show more designs'; }
  const search = $('aiDesignSearch');
  if (search) search.value = '';
  const count = $('aiDesignCount');
  if (count) count.textContent = '';
  $('aiDlBtn').disabled = true;
  $('aiOpenBuilder').href = 'builder';
  const restart = $('aiRestartBtn');
  if (restart) restart.disabled = false;

  updatePlanBadge();
  updateDlNote();
  addMessage('assistant', tx('greet'));
  askCurrent();
}

function setLang(lang) {
  if (lang !== 'bn' && lang !== 'en') return;
  if (chatLang === lang) return;
  chatLang = lang;
  document.querySelectorAll('.aic-lang-btn').forEach((b) => {
    const on = b.dataset.lang === chatLang;
    b.classList.toggle('on', on);
    b.setAttribute('aria-pressed', on ? 'true' : 'false');
  });
  if (generated || busy) return;
  if (Object.keys(answers).length === 0) { resetChat(); return; }
  addMessage('assistant', tx('langSwitch'));
  if (awaitingCreate) { showCreatePrompt(); return; }
  // Repeat the current question in the new language.
  const step = STEPS[stepIndex];
  if (step) {
    const q = step.q[chatLang] || step.q.en;
    addMessage('assistant', q);
    transcript.push({ role: 'assistant', content: q });
  }
  updateInputState();
  renderChipsForStep();
  focusInput();
}

/* ============================================================
   Toast
   ============================================================ */
function toast(message, type = '') {
  const host = $('aiToasts');
  if (!host) return;
  const el = document.createElement('div');
  el.className = 'aic-toast' + (type ? ' ' + type : '');
  el.setAttribute('role', type === 'error' ? 'alert' : 'status');
  el.textContent = message;
  host.appendChild(el);
  setTimeout(() => { el.style.opacity = '0'; el.style.transition = 'opacity .25s ease'; }, 3800);
  setTimeout(() => el.remove(), 4200);
}

/* ============================================================
   Init + events
   ============================================================ */
async function init() {
  showLoadingGate();
  let session = null;
  try {
    const res = await supabase.auth.getSession();
    session = res && res.data && res.data.session;
  } catch (e) {}
  if (!session || !session.user) {
    user = null;
    const used = guestCvUsed();
    aiStatus = { ok: true, authenticated: false, guest: true, used, limit: 1, remaining: Math.max(0, 1 - used), can_create: used < 1 };
    if (!aiStatus.can_create) {
      showLimitGate({ ...aiStatus, guest: true });
      return;
    }
    updatePlanBadge();
    $('aiGate').hidden = true;
    $('aiApp').hidden = false;
    resetChat();
    return;
  }
  user = session.user;

  const st = await getAiCvStatus();
  aiStatus = st && typeof st === 'object' ? st : { ok: false, error: 'network' };

  if (aiStatus.authenticated === false) { showGuestGate(); return; }
  if (!aiStatus.ok || aiStatus.error === 'network') {
    if (aiStatus.error === 'unavailable') showUnavailableGate();
    else showErrorGate();
    return;
  }
  if (aiStatus.status === 'blocked' || aiStatus.status === 'restricted') {
    showBlockedGate(aiStatus);
    return;
  }
  updatePlanBadge();
  if (!aiStatus.can_create) {
    showLimitGate(aiStatus);
    return;
  }
  $('aiGate').hidden = true;
  $('aiApp').hidden = false;
  resetChat();
}

function bindEvents() {
  // Gate retry is delegated so it works after each gate render.
  $('aiGate').addEventListener('click', (e) => {
    if (e.target.closest('#aiGateRetry')) init();
  });

  $('aiForm').addEventListener('submit', (e) => {
    e.preventDefault();
    submitAnswer($('aiInput').value);
  });

  $('aiInput').addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) {
      e.preventDefault();
      submitAnswer($('aiInput').value);
    }
  });
  $('aiInput').addEventListener('input', autoGrow);

  $('aiChips').addEventListener('click', (e) => {
    const btn = e.target.closest('.aic-chip');
    if (!btn) return;
    const chip = currentChips[Number(btn.dataset.chipIdx)];
    if (!chip) return;
    if (chip.action === 'photo') { $('aiChatPhotoInput').click(); return; }
    if (chip.action === 'create' || chip.retry) { createCvNow(); return; }
    submitAnswer(chip.value);
  });

  $('aiChatPhotoInput').addEventListener('change', onChatPhotoPicked);
  $('aiPolishBtn').addEventListener('click', polishInput);
  $('aiCreateBtn').addEventListener('click', createCvNow);
  $('aiMoreDesigns').addEventListener('click', () => appendDesigns(DESIGN_PAGE));
  $('aiDesignSearch').addEventListener('input', () => {
    clearTimeout(designSearchTimer);
    designSearchTimer = setTimeout(() => {
      designQuery = $('aiDesignSearch').value;
      if (cvState) renderDesigns();
    }, 200);
  });

  $('aiRestartBtn').addEventListener('click', () => {
    if (busy) return;
    if (!canRestart()) { toast(tx('limitToast'), 'error'); return; }
    resetChat();
  });

  document.querySelectorAll('.aic-lang-btn').forEach((b) => {
    b.addEventListener('click', () => setLang(b.dataset.lang));
  });

  $('aiDesignGrid').addEventListener('click', (e) => {
    const card = e.target.closest('.aic-design-card');
    if (!card) return;
    selectDesign(Number(card.dataset.idx));
  });

  $('aiPhotoBtn').addEventListener('click', () => $('aiPhotoInput').click());
  $('aiPhotoInput').addEventListener('change', onPhotoPicked);

  $('aiDlBtn').addEventListener('click', downloadPdf);
  $('aiOpenBuilder').addEventListener('click', (e) => {
    if (!currentTemplate || !cvState) return;
    e.preventDefault();
    const rec = persistCurrentResume();
    if (rec) window.location.href = `builder?r=${encodeURIComponent(rec.id)}`;
  });

  // Keep the main preview fitted when the window resizes (thumbs are handled by template-preview.js).
  let resizeTimer = null;
  window.addEventListener('resize', () => {
    clearTimeout(resizeTimer);
    resizeTimer = setTimeout(() => {
      if (currentTemplate && $('aiPreview') && !$('aiPreview').hidden) fitThumb($('aiPreview'));
    }, 120);
  });
}

bindEvents();
init();