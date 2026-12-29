// js/ai-cv.js
// CVNova — CV Maker.
// CVs are built with plain browser functions. AI is used only for long-text
// writing help (the ✦ AI button).
// Guests = 5 free CVs per browser with a watermarked PDF. Signed-in free plan = 1 CV.
// Premium / admin = unlimited CVs and a clean PDF (no watermark) via the
// normal request_download -> complete_download -> exportResumePdf token flow.

import { supabase, SUPABASE_URL, SUPABASE_ANON_KEY } from './supabaseClient.js';
import { getAiCvStatus, requestDownload, completeDownload, consumeAiCv } from './access.js';
import { TEMPLATES, CATEGORIES, designForTemplate } from './templates-data.js';
import { DEFAULT_LABELS } from './renderers.js';
import { DEFAULT_LABELS_BN } from './sample-data.js';
import { renderCvPreview, fitThumb } from './template-preview.js';
import { exportResumePdf } from './pdf-export.js';
import { saveResume } from './storage.js';
import { buildCvFromAnswers, polishAnswer, toBnDigits, toEnDigits } from './cv-autobuild.js';
import { autocorrectText } from './spell-fix.js';
import { archivePhoto } from './photo-vault.js';

const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const SIDE_TYPES = new Set(['skills', 'languages', 'certifications', 'interests', 'personal']);

/* ============================================================
   Text
   ============================================================ */
const T = {
  bn: {
    greet: 'আসসালামু আলাইকুম! আমি CVNova। মাত্র কয়েকটি প্রশ্নের উত্তর দিলেই আপনার সম্পূর্ণ CV তৈরি করে দেব। বাংলা বা English — যেভাবেই স্বাচ্ছন্দ্য, সেভাবেই লিখুন।',
    done: 'আপনার CV তৈরি হয়ে গেছে! 🎉 ডান দিকে ভাষা ও topic বেছে একটি ডিজাইন নিন, তারপর "Download A4 PDF" চাপুন। সব লেখা বদলাতে চাইলে "✏️ Edit in builder" চাপুন।',
    writing: 'আপনার CV লেখা হচ্ছে…',
    error: 'দুঃখিত, CV তৈরি করতে সমস্যা হয়েছে। আবার চেষ্টা করুন।',
    network: 'সার্ভারের সাথে সংযোগ করা যাচ্ছে না। ইন্টারনেট চেক করে আবার চেষ্টা করুন।',
    retry: '↺ আবার চেষ্টা করুন',
    needAnswer: 'দয়া করে এই প্রশ্নের উত্তর লিখুন।',
    badEmail: 'সঠিক ইমেইল লিখুন, যেমন: name@example.com',
    limitReached: 'আপনার ফ্রি প্ল্যানের ১টি CV শেষ হয়ে গেছে। Premium নিলে আনলিমিটেড CV এবং ওয়াটারমার্ক ছাড়া PDF পাবেন।',
    guestLimitReached: 'এই ব্রাউজারে ৫টি ফ্রি CV শেষ হয়ে গেছে। আপনি এখনও বিনামূল্যে আনলিমিটেড CV তৈরি করতে পারবেন — বিল্ডারে যান, অথবা অ্যাকাউন্ট খুলুন।',
    langSwitch: 'ঠিক আছে, এখন থেকে বাংলায় জিজ্ঞাসা করব।',
    chatDone: 'CV তৈরি হয়েছে ✓ উপরের ডিজাইন বেছে নিন।',
    placeholder: 'এখানে আপনার উত্তর লিখুন…',
    skip: 'নেই / প্রযোজ্য নয়',
    useEmail: 'আমার অ্যাকাউন্টের ইমেইল ব্যবহার করুন',
    limitToast: 'ফ্রি প্ল্যানে ১টি CV। আরেকটি তৈরি করতে Premium নিন।',
    guestLimitToast: 'গেস্ট হিসেবে ৫টি CV ব্যবহার হয়েছে। বিল্ডারে আনলিমিটেড CV তৈরি করুন।',
    createPromptShort: 'Create CV চাপুন',
    photoBtn: '📷 Upload photo',
    photoAdded: '📷 ছবি যোগ হয়েছে ✓',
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
    polishFail: 'AI লেখাটি ঠিক করতে পারেনি। আবার চেষ্টা করুন।',
    eyebrow: 'সহজ প্রশ্নোত্তর',
    heading: 'কয়েকটি সহজ প্রশ্ন',
    yesOrSkip: '“হ্যাঁ” লিখুন বা Skip চাপুন।',
    badPhone: 'সঠিক মোবাইল নম্বর লিখুন, যেমন: ০১৭XXXXXXXX',
    editAria: 'উত্তর এডিট করুন',
    editHint: '✏️ কোনো উত্তর বদলাতে চাইলে তার পাশের ✏️ বাটনে চাপুন।',
    saveEdit: 'সেভ করুন',
    cancelEdit: 'বাতিল',
    edited: 'উত্তর আপডেট হয়েছে ✓',
    photoChanged: 'ছবি আপডেট হয়েছে ✓',
    spellToggle: '✍️ বানান ঠিক করুন',
    spellHint: 'বন্ধ করলে আপনার লেখা যেমন আছে তেমনই থাকবে',
    spellFixed: 'বানান ঠিক করা হয়েছে ✓'
  },
  en: {
    greet: "Hello! I'm CVNova. Answer a few simple questions and I will build your complete CV. Write in English or Bangla — whichever is easier for you.",
    done: 'Your CV is ready! 🎉 Pick a language tab and topic on the right, choose a design, then click "Download A4 PDF". Use "✏️ Edit in builder" to change any text.',
    writing: 'Writing your CV…',
    error: 'Sorry, I could not create your CV. Please try again.',
    network: 'Could not reach the server. Check your internet connection and try again.',
    retry: '↺ Try again',
    needAnswer: 'Please answer this question first.',
    badEmail: 'Enter a valid email address, like name@example.com',
    limitReached: 'You used your 1 free CV. Upgrade to Premium for unlimited CVs and clean PDFs without the watermark.',
    guestLimitReached: 'You have used all 5 free guest CVs on this browser. You can still create unlimited CVs for free in the builder, or create an account.',
    langSwitch: 'Alright, I will ask in English from now on.',
    chatDone: 'CV ready ✓ Pick a design above.',
    placeholder: 'Type your answer here…',
    skip: 'None / Not applicable',
    useEmail: 'Use my account email',
    limitToast: 'Free plan allows 1 CV. Upgrade to Premium to create another.',
    guestLimitToast: 'You have used 5 guest CVs. Create unlimited CVs in the builder.',
    createPromptShort: 'Press Create CV',
    photoBtn: '📷 Upload photo',
    photoAdded: '📷 Photo added ✓',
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
    polishFail: 'AI could not fix the text. Please try again.',
    eyebrow: 'Quick questions',
    heading: 'A few quick questions',
    yesOrSkip: 'Type “Yes” or tap Skip.',
    badPhone: 'Enter a valid phone number, e.g. +8801XXXXXXXXX',
    editAria: 'Edit this answer',
    editHint: '✏️ To change an answer, tap the ✏️ button next to it.',
    saveEdit: 'Save',
    cancelEdit: 'Cancel',
    edited: 'Answer updated ✓',
    photoChanged: 'Photo updated ✓',
    spellToggle: '✍️ Auto-fix spelling',
    spellHint: 'Turn off to keep your own spelling',
    spellFixed: 'Spelling fixed ✓'
  }
};
const tx = (key) => (T[chatLang] && T[chatLang][key]) || T.en[key] || '';
const pick = (v) => (v && typeof v === 'object' ? (v[chatLang] || v.en || v.bn || '') : (v || ''));
const stepLabel = (step) => pick(step && step.label);
const stepLine = (n, m) => (chatLang === 'bn'
  ? `বাংলা বা English-এ উত্তর দিন। ধাপ ${toBnDigits(n)} / ${toBnDigits(m)}`
  : `Answer in Bangla or English. Step ${n} of ${m}.`);

/* ============================================================
   Interview steps
   ============================================================ */
/* ============================================================
   Interview: one question at a time, fully bilingual (বাংলা / English)
   ============================================================ */
const L = (bn, en) => ({ bn, en });

const BLOCK_EXPERIENCE = {
  id: 'experience', icon: '🏢', repeatable: true, listKey: 'expEntries',
  label: L('কাজের অভিজ্ঞতা', 'Work experience'),
  entry: [
    { field: 'company',
      q: L('আপনি কোন প্রতিষ্ঠানে চাকরি করতেন? প্রতিষ্ঠানের নাম লিখুন। চাকরির অভিজ্ঞতা না থাকলে Skip করুন।', 'Which company or organization did you work for? Skip if you have no work experience.'),
      ph: L('যেমন: স্কয়ার লিমিটেড', 'e.g. Square Ltd') },
    { field: 'role',
      q: L('আপনার পদ বা ডিজিগনেশন কী ছিল?', 'What was your job title or position?'),
      ph: L('যেমন: হিসাবরক্ষক', 'e.g. Accountant') },
    { field: 'dates',
      q: L('কত সাল থেকে কত সাল পর্যন্ত সেখানে কাজ করেছেন?', 'From which year to which year did you work there?'),
      ph: L('যেমন: ২০২১ – ২০২৫', 'e.g. 2021 – 2025') },
    { field: 'duties',
      q: L('সেখানে আপনার মূল কাজ বা দায়িত্ব কী ছিল? অল্প লিখলেও চলবে — আমরা সুন্দর করে সাজিয়ে দেব।', 'What were your main duties there? A few words are enough — we will shape it for your CV.'),
      ph: L('যেমন: দৈনিক হিসাব রাখা, রিপোর্ট তৈরি করা', 'e.g. Kept daily accounts, prepared reports') }
  ],
  more: {
    q: L('আরও কাজের অভিজ্ঞতা যোগ করতে চান? থাকলে “হ্যাঁ” লিখুন, না হলে Skip করুন।', 'Do you want to add another work experience? Type “Yes”, or skip.'),
    ph: L('“হ্যাঁ” লিখুন বা Skip চাপুন', 'Type “Yes” or tap Skip')
  }
};

const BLOCK_EDUCATION = {
  id: 'education', icon: '🎓', repeatable: true, listKey: 'eduEntries',
  label: L('শিক্ষাগত যোগ্যতা', 'Education'),
  entry: [
    { field: 'degree',
      q: L('আপনার সর্বশেষ ডিগ্রি বা পরীক্ষার নাম কী? যেমন: এইচএসসি, বিএসসি ইন সিএসই। শিক্ষাগত তথ্য দিতে না চাইলে Skip করুন।', 'What is your latest degree or exam? e.g. HSC, BSc in CSE. Skip if you do not want to add education.'),
      ph: L('যেমন: বিএসসি ইন সিএসই', 'e.g. BSc in CSE') },
    { field: 'institution',
      q: L('কোন প্রতিষ্ঠান বা বোর্ড থেকে পড়েছেন?', 'Which institution or board did you study at?'),
      ph: L('যেমন: ঢাকা কলেজ', 'e.g. Dhaka College') },
    { field: 'subject',
      q: L('আপনার বিষয় বা গ্রুপ কী ছিল? না চাইলে Skip করুন।', 'What was your subject or group? Skip if you prefer.'),
      ph: L('যেমন: ব্যবসায় শিক্ষা / বিজ্ঞান', 'e.g. Business Studies / Science') },
    { field: 'result',
      q: L('ফলাফল বা GPA কত ছিল? না চাইলে Skip করুন।', 'What was your result or GPA? Skip if you prefer.'),
      ph: L('যেমন: জিপিএ ৫.০০', 'e.g. GPA 5.00') },
    { field: 'year',
      q: L('কত সালে পাস করেছেন?', 'In which year did you pass?'),
      ph: L('যেমন: ২০২৩', 'e.g. 2023') }
  ],
  more: {
    q: L('আরও শিক্ষাগত যোগ্যতা যোগ করতে চান? থাকলে “হ্যাঁ” লিখুন, না হলে Skip করুন।', 'Do you want to add another education entry? Type “Yes”, or skip.'),
    ph: L('“হ্যাঁ” লিখুন বা Skip চাপুন', 'Type “Yes” or tap Skip')
  }
};

const BLOCK_PROJECTS = {
  id: 'projects', icon: '🧩', repeatable: true, listKey: 'projectEntries',
  label: L('প্রজেক্ট ও গবেষণা', 'Projects & research'),
  entry: [
    { field: 'name',
      q: L('কোন Project, Portfolio, Research বা Academic কাজের নাম কী? না থাকলে Skip করুন।', 'What is the name of the project, portfolio piece, research or academic work? Skip if none.'),
      ph: L('যেমন: ফিনট্র্যাক অ্যাপ', 'e.g. FinTrack app') },
    { field: 'role',
      q: L('এতে আপনার ভূমিকা কী ছিল?', 'What was your role in it?'),
      ph: L('যেমন: টিম লিড', 'e.g. Team Lead') },
    { field: 'outcome',
      q: L('এর ফলাফল বা মূল কাজের বর্ণনা দিন। অল্প লিখলেও চলবে — আমরা সুন্দর করে সাজিয়ে দেব।', 'What was the outcome or key work? A few words are enough — we will shape it for your CV.'),
      ph: L('যেমন: শিক্ষার্থীদের জন্য বাসের সময়সূচি দেখার অ্যাপ', 'e.g. A web app that shows campus bus times') }
  ],
  more: {
    q: L('আরও প্রজেক্ট বা কাজ যোগ করতে চান? থাকলে “হ্যাঁ” লিখুন, না হলে Skip করুন।', 'Do you want to add another project or piece of work? Type “Yes”, or skip.'),
    ph: L('“হ্যাঁ” লিখুন বা Skip চাপুন', 'Type “Yes” or tap Skip')
  }
};

const BLOCK_CERTIFICATIONS = {
  id: 'certifications', icon: '📜', repeatable: true, listKey: 'certEntries',
  label: L('সার্টিফিকেট ও প্রশিক্ষণ', 'Certificates & training'),
  entry: [
    { field: 'name',
      q: L('কোন Certificate, Course বা Training-এর নাম কী? না থাকলে Skip করুন।', 'What is the name of the certificate, course or training? Skip if none.'),
      ph: L('যেমন: গ্রাফিক ডিজাইন কোর্স', 'e.g. Graphic Design Course') },
    { field: 'provider',
      q: L('কোন প্রতিষ্ঠান এটি দিয়েছে?', 'Which organization provided it?'),
      ph: L('যেমন: কোর্সেরা / উদেমি', 'e.g. Coursera / Udemy') },
    { field: 'year',
      q: L('কত সালে সম্পন্ন করেছেন?', 'In which year did you complete it?'),
      ph: L('যেমন: ২০২৪', 'e.g. 2024') }
  ],
  more: {
    q: L('আরও সার্টিফিকেট বা কোর্স যোগ করতে চান? থাকলে “হ্যাঁ” লিখুন, না হলে Skip করুন।', 'Do you want to add another certificate or course? Type “Yes”, or skip.'),
    ph: L('“হ্যাঁ” লিখুন বা Skip চাপুন', 'Type “Yes” or tap Skip')
  }
};

const BLOCK_LANGUAGES = {
  id: 'languages', icon: '🌐', repeatable: true, listKey: 'languageEntries',
  label: L('ভাষা', 'Languages'),
  entry: [
    { field: 'name',
      q: L('কোন কোন ভাষা জানেন? একটি করে লিখুন। না চাইলে Skip করুন।', 'Which languages do you know? Add them one by one. Skip if you prefer.'),
      ph: L('যেমন: বাংলা', 'e.g. Bangla') },
    { field: 'level',
      q: L('এই ভাষায় আপনার দক্ষতার মাত্রা কী? যেমন: মাতৃভাষা / ভালো / মাঝারি', 'What is your level in this language? e.g. Native / Good / Intermediate'),
      ph: L('যেমন: মাতৃভাষা', 'e.g. Native') }
  ],
  more: {
    q: L('আরও ভাষা যোগ করতে চান? থাকলে “হ্যাঁ” লিখুন, না হলে Skip করুন।', 'Do you want to add another language? Type “Yes”, or skip.'),
    ph: L('“হ্যাঁ” লিখুন বা Skip চাপুন', 'Type “Yes” or tap Skip')
  }
};

const BLOCK_AWARDS = {
  id: 'awards', icon: '🏆', repeatable: true, listKey: 'awardEntries',
  label: L('পুরস্কার ও অর্জন', 'Awards & achievements'),
  entry: [
    { field: 'name',
      q: L('কোন পুরস্কার, বৃত্তি, অর্জন বা সম্মাননার নাম কী? না থাকলে Skip করুন।', 'What is the name of the award, scholarship, achievement or honour? Skip if none.'),
      ph: L('যেমন: মেধাবৃত্তি', 'e.g. Merit Scholarship') },
    { field: 'issuer',
      q: L('কে বা কোন প্রতিষ্ঠান এটি দিয়েছে?', 'Who or which organization gave it?'),
      ph: L('যেমন: সরকার / বিশ্ববিদ্যালয়', 'e.g. Government / University') },
    { field: 'year',
      q: L('কত সালে পেয়েছেন?', 'In which year did you receive it?'),
      ph: L('যেমন: ২০২২', 'e.g. 2022') }
  ],
  more: {
    q: L('আরও পুরস্কার বা অর্জন যোগ করতে চান? থাকলে “হ্যাঁ” লিখুন, না হলে Skip করুন।', 'Do you want to add another award or achievement? Type “Yes”, or skip.'),
    ph: L('“হ্যাঁ” লিখুন বা Skip চাপুন', 'Type “Yes” or tap Skip')
  }
};

const BLOCK_VOLUNTEERING = {
  id: 'volunteering', icon: '🤝', repeatable: true, listKey: 'volunteerEntries',
  label: L('ভলান্টিয়ার ও নেতৃত্ব', 'Volunteer & leadership'),
  entry: [
    { field: 'role',
      q: L('Volunteer কাজ, Club, সংগঠন বা Leadership-এ আপনার ভূমিকা কী ছিল? না থাকলে Skip করুন।', 'What was your role in volunteer work, a club, organization or leadership? Skip if none.'),
      ph: L('যেমন: স্বেচ্ছাসেবক', 'e.g. Volunteer') },
    { field: 'org',
      q: L('কোন সংগঠন বা ক্লাবের সঙ্গে ছিলেন?', 'Which organization or club was it with?'),
      ph: L('যেমন: রেড ক্রিসেন্ট', 'e.g. Red Crescent') },
    { field: 'dates',
      q: L('কত সময় ধরে করেছেন?', 'How long did you do it?'),
      ph: L('যেমন: ২০২২ – ২০২৩', 'e.g. 2022 – 2023') },
    { field: 'desc',
      q: L('সেখানে কী কাজ করতেন? অল্প লিখলেও চলবে — আমরা সুন্দর করে সাজিয়ে দেব।', 'What did you do there? A few words are enough — we will shape it for your CV.'),
      ph: L('যেমন: রক্তদান কর্মসূচি আয়োজন', 'e.g. Organized blood donation drives') }
  ],
  more: {
    q: L('আরও Volunteer বা Leadership কাজ যোগ করতে চান? থাকলে “হ্যাঁ” লিখুন, না হলে Skip করুন।', 'Do you want to add another volunteer or leadership item? Type “Yes”, or skip.'),
    ph: L('“হ্যাঁ” লিখুন বা Skip চাপুন', 'Type “Yes” or tap Skip')
  }
};

const BLOCK_LINKS = {
  id: 'links', icon: '🔗', repeatable: false, listKey: 'linksData',
  label: L('সোশ্যাল ও প্রফেশনাল লিংক', 'Professional links'),
  entry: [
    { field: 'linkedin',
      q: L('আপনার LinkedIn প্রোফাইলের লিংক আছে? না থাকলে Skip করুন।', 'Do you have a LinkedIn profile link? Skip if none.'),
      ph: L('linkedin.com/in/username', 'linkedin.com/in/username') },
    { field: 'github',
      q: L('আপনার GitHub প্রোফাইলের লিংক আছে? না থাকলে Skip করুন।', 'Do you have a GitHub profile link? Skip if none.'),
      ph: L('github.com/username', 'github.com/username') },
    { field: 'website',
      q: L('আপনার Portfolio বা Website-এর লিংক আছে? না থাকলে Skip করুন।', 'Do you have a portfolio or website link? Skip if none.'),
      ph: L('যেমন: yourname.com', 'e.g. yourname.com') },
    { field: 'facebook',
      q: L('আপনার Facebook প্রোফাইলের লিংক আছে? না থাকলে Skip করুন।', 'Do you have a Facebook profile link? Skip if none.'),
      ph: L('facebook.com/username', 'facebook.com/username') }
  ]
};

const BLOCK_REFERENCES = {
  id: 'references', icon: '👥', repeatable: true, listKey: 'referenceEntries',
  label: L('রেফারেন্স', 'References'),
  entry: [
    { field: 'name',
      q: L('References যোগ করতে চান? অনুমতি পাওয়া ব্যক্তির নাম লিখুন। না চাইলে Skip করুন।', 'Would you like to add a reference? Type the name of a person who has agreed. Skip if you prefer.'),
      ph: L('যেমন: ড. রহিম উদ্দিন', 'e.g. Dr. Rahim Uddin') },
    { field: 'designation',
      q: L('তাঁর পদ ও প্রতিষ্ঠান কী?', 'What is their job title and organization?'),
      ph: L('যেমন: অধ্যাপক, ঢাকা কলেজ', 'e.g. Professor, Dhaka College') },
    { field: 'contact',
      q: L('তাঁর যোগাযোগের তথ্য (ফোন বা ইমেইল) দিন।', 'Give their contact details (phone or email).'),
      ph: L('যেমন: ০১৭XXXXXXXX / email@example.com', 'e.g. +8801XXXXXXXXX / email@example.com') }
  ],
  more: {
    q: L('আরও Reference যোগ করতে চান? থাকলে “হ্যাঁ” লিখুন, না হলে Skip করুন।', 'Do you want to add another reference? Type “Yes”, or skip.'),
    ph: L('“হ্যাঁ” লিখুন বা Skip চাপুন', 'Type “Yes” or tap Skip')
  }
};

const INTERVIEW = [
  /* ---------- Name + photo first ---------- */
  { kind: 'step', step: {
    key: 'fullName', icon: '👤', required: true, skipAllowed: false, label: L('পূর্ণ নাম', 'Full name'),
    q: L('আপনার পূর্ণ নাম কী?', 'What is your full name?'),
    ph: L('যেমন: শিহাব হোসেন', 'e.g. Shihab Hossain') } },
  { kind: 'step', step: {
    key: 'photo', type: 'photo', icon: '📷', required: true, skipAllowed: false, label: L('ছবি (আবশ্যক)', 'Photo (required)'),
    q: L('আপনার CV-এর জন্য একটি ছবি Upload করুন।', 'Upload a photo for your CV.'),
    ph: L('ছবি আপলোড করতে “📷 Upload photo” চাপুন', 'Tap “📷 Upload photo” to add a photo') } },

  /* ---------- Personal details ---------- */
  { kind: 'step', step: {
    key: 'fatherName', icon: '👨', skipAllowed: true, label: L('পিতার নাম', "Father's Name"),
    q: L('আপনার পিতার নাম কী? CV-তে যোগ করতে না চাইলে Skip করুন।', "What is your father's name? Skip if you do not want it on your CV."),
    ph: L('পিতার পূর্ণ নাম', "Father's full name") } },
  { kind: 'step', step: {
    key: 'motherName', icon: '👩', skipAllowed: true, label: L('মাতার নাম', "Mother's Name"),
    q: L('আপনার মাতার নাম কী? CV-তে যোগ করতে না চাইলে Skip করুন।', "What is your mother's name? Skip if you do not want it on your CV."),
    ph: L('মাতার পূর্ণ নাম', "Mother's full name") } },
  { kind: 'step', step: {
    key: 'dateOfBirth', icon: '🎂', skipAllowed: true, label: L('জন্মতারিখ', 'Date of Birth'),
    q: L('আপনার জন্মতারিখ কী? যেমন: ০৬/১০/১৯৮৬ (দিন/মাস/বছর)। CV-তে না চাইলে Skip করুন।', 'What is your date of birth? e.g. 06/10/1986 (DD/MM/YYYY). Skip if you do not want it on your CV.'),
    ph: L('যেমন: ০৬/১০/১৯৮৬', 'e.g. 06/10/1986') } },
  { kind: 'step', step: {
    key: 'nationality', icon: '🌍', skipAllowed: true, label: L('জাতীয়তা', 'Nationality'),
    q: L('আপনার জাতীয়তা কী? যেমন: বাংলাদেশি। না চাইলে Skip করুন।', 'What is your nationality? e.g. Bangladeshi. Skip if you prefer.'),
    ph: L('যেমন: বাংলাদেশি', 'e.g. Bangladeshi') } },
  { kind: 'step', step: {
    key: 'sex', icon: '🪪', skipAllowed: true, label: L('লিঙ্গ', 'Gender'),
    q: L('CV-তে লিঙ্গ উল্লেখ করতে চান? নিচের একটি বেছে নিন, না চাইলে Skip করুন।', 'Would you like to include your gender on your CV? Pick one below, or skip.'),
    ph: L('যেমন: মহিলা / পুরুষ / বলতে চাই না', 'e.g. Female / Male / Prefer not to say'),
    chips: [L('মহিলা', 'Female'), L('পুরুষ', 'Male'), L('বলতে চাই না', 'Prefer not to say')] } },
  { kind: 'step', step: {
    key: 'maritalStatus', icon: '💍', skipAllowed: true, label: L('বৈবাহিক অবস্থা', 'Marital Status'),
    q: L('বৈবাহিক অবস্থা CV-তে যোগ করতে চান? না চাইলে Skip করুন।', 'Would you like to include your marital status on your CV? Skip if you prefer.'),
    ph: L('যেমন: অবিবাহিত / বিবাহিত', 'e.g. Unmarried / Married'),
    chips: [L('অবিবাহিত', 'Unmarried'), L('বিবাহিত', 'Married')] } },
  { kind: 'step', step: {
    key: 'religion', icon: '🕊️', skipAllowed: true, label: L('ধর্ম', 'Religion'),
    q: L('আপনার ধর্ম কী? CV-তে উল্লেখ করতে না চাইলে Skip করুন।', 'What is your religion? Skip if you do not want it on your CV.'),
    ph: L('যেমন: ইসলাম / হিন্দু / বৌদ্ধ / খ্রিস্টান', 'e.g. Islam / Hindu / Buddhist / Christian') } },
  { kind: 'step', step: {
    key: 'bloodGroup', icon: '🩸', skipAllowed: true, label: L('রক্তের গ্রুপ', 'Blood Group'),
    q: L('আপনার রক্তের গ্রুপ কী? CV-তে যোগ করতে না চাইলে Skip করুন।', 'What is your blood group? Skip if you do not want it on your CV.'),
    ph: L('যেমন: বি পজিটিভ (B+)', 'e.g. B+') } },

  /* ---------- Permanent address (one part at a time) ---------- */
  { kind: 'step', step: {
    key: 'addrVillage', icon: '🏠', skipAllowed: true, label: L('গ্রাম / মহল্লা', 'Village / Area'),
    q: L('আপনার স্থায়ী ঠিকানার গ্রাম বা মহল্লার নাম কী? না চাইলে Skip করুন।', 'What is your village or area in your permanent address? Skip if you prefer.'),
    ph: L('যেমন: রামপুর', 'e.g. Rampur') } },
  { kind: 'step', step: {
    key: 'addrPostOffice', icon: '📮', skipAllowed: true, label: L('ডাকঘর', 'Post Office'),
    q: L('আপনার ডাকঘরের নাম কী? না চাইলে Skip করুন।', 'What is your post office? Skip if you prefer.'),
    ph: L('যেমন: রামপুর ডাকঘর', 'e.g. Rampur Post Office') } },
  { kind: 'step', step: {
    key: 'addrUpazila', icon: '🗺️', skipAllowed: true, label: L('উপজেলা / থানা', 'Upazila / Thana'),
    q: L('আপনার উপজেলা বা থানার নাম কী? না চাইলে Skip করুন।', 'What is your upazila or thana? Skip if you prefer.'),
    ph: L('যেমন: সদর', 'e.g. Sadar') } },
  { kind: 'step', step: {
    key: 'addrDistrict', icon: '🏙️', skipAllowed: true, label: L('জেলা', 'District'),
    q: L('আপনার জেলার নাম কী? না চাইলে Skip করুন।', 'What is your district? Skip if you prefer.'),
    ph: L('যেমন: সিরাজগঞ্জ', 'e.g. Sirajganj') } },
  { kind: 'step', step: {
    key: 'addrPostCode', icon: '📯', skipAllowed: true, label: L('পোস্ট কোড', 'Post Code'),
    q: L('আপনার পোস্ট কোড কত? যেমন: ৬৭৩০। না চাইলে Skip করুন।', 'What is your post code? e.g. 6730. Skip if you prefer.'),
    ph: L('যেমন: ৬৭৩০', 'e.g. 6730') } },

  /* ---------- Career details ---------- */
  { kind: 'step', step: {
    key: 'title', icon: '💼', required: true, skipAllowed: false, label: L('লক্ষ্য পদের নাম', 'Target role'),
    q: L('আপনি কোন পদে বা পেশায় CV তৈরি করছেন? নিচের একটি বেছে নিতে পারেন, বা নিজে লিখুন।', 'What job title or profession are you targeting? Pick one below or type your own.'),
    ph: L('যেমন: হিসাবরক্ষক, শিক্ষক, সফটওয়্যার ডেভেলপার, শিক্ষার্থী', 'e.g. Accountant, Teacher, Software Developer, Student'),
    chips: [L('হিসাবরক্ষক', 'Accountant'), L('শিক্ষক', 'Teacher'), L('সফটওয়্যার ডেভেলপার', 'Software Developer'), L('শিক্ষার্থী', 'Student')] } },
  { kind: 'step', step: {
    key: 'phone', icon: '📞', required: true, skipAllowed: false, label: L('মোবাইল নম্বর', 'Phone'),
    q: L('আপনার মোবাইল নম্বর কত?', 'What is your phone number?'),
    ph: L('যেমন: ০১৭XXXXXXXX', 'e.g. +8801XXXXXXXXX') } },
  { kind: 'step', step: {
    key: 'email', icon: '✉️', skipAllowed: true, label: L('ইমেইল', 'Email'),
    q: L('আপনার ইমেইল ঠিকানা কী? না চাইলে Skip করুন।', 'What is your email address? You may skip this.'),
    ph: L('you@example.com', 'you@example.com') } },
  { kind: 'step', step: {
    key: 'location', icon: '📍', skipAllowed: true, label: L('শহর ও দেশ', 'Location'),
    q: L('আপনার শহর ও দেশ কী? CV-তে যোগ করতে না চাইলে Skip করুন।', 'What city and country should appear on your CV? Skip if you prefer.'),
    ph: L('যেমন: ঢাকা, বাংলাদেশ', 'e.g. Dhaka, Bangladesh') } },
  { kind: 'step', step: {
    key: 'summary', icon: '📝', skipAllowed: true, label: L('পেশাগত সারসংক্ষেপ', 'Professional summary'),
    q: L('নিজের সম্পর্কে ২–৪ লাইনে লিখুন: আপনি কী করেন, কী জানেন ও কী লক্ষ্য রাখেন। অল্প লিখলেও আমরা সুন্দর করে সাজিয়ে দেব। না চাইলে Skip করুন।', 'Tell us about yourself in 2–4 lines: what you do, what you are good at and your goal. Write a little — we will make it fit your CV. Skip if you prefer.'),
    ph: L('যেমন: আমি একজন ছাত্র, পড়াশোনার পাশাপাশি অনলাইনে কাজ করি।', 'e.g. I am a student and I work online alongside my studies.') } },

  /* ---------- CV sections ---------- */
  { kind: 'block', block: BLOCK_EXPERIENCE },
  { kind: 'block', block: BLOCK_EDUCATION },
  { kind: 'step', step: {
    key: 'skills', icon: '🛠️', skipAllowed: true, label: L('দক্ষতা', 'Skills'),
    q: L('আপনার Technical ও Soft Skills যোগ করবেন? কমা দিয়ে আলাদা করুন। না চাইলে Skip করুন।', 'Which technical and soft skills should appear? Separate them with commas. Skip if you prefer.'),
    ph: L('যেমন: MS Excel, হিসাব রাখা, যোগাযোগ, দলগত কাজ', 'e.g. MS Excel, Communication, Data Entry, Teamwork') } },
  { kind: 'block', block: BLOCK_PROJECTS },
  { kind: 'block', block: BLOCK_CERTIFICATIONS },
  { kind: 'block', block: BLOCK_LANGUAGES },
  { kind: 'block', block: BLOCK_AWARDS },
  { kind: 'block', block: BLOCK_VOLUNTEERING },
  { kind: 'block', block: BLOCK_LINKS },
  { kind: 'step', step: {
    key: 'interests', icon: '🎯', skipAllowed: true, label: L('আগ্রহ ও শখ', 'Interests'),
    q: L('প্রাসঙ্গিক Interests বা Hobbies যোগ করতে চান? চাকরির সঙ্গে সম্পর্কিত হলে লিখুন। না চাইলে Skip করুন।', 'Add relevant interests or hobbies? Keep them job-related. Skip if not needed.'),
    ph: L('যেমন: বই পড়া, নতুন দক্ষতা শেখা, স্বেচ্ছাসেবা', 'e.g. Reading, Learning new skills, Volunteering') } },
  { kind: 'block', block: BLOCK_REFERENCES }
];

const CHECK_ROWS = INTERVIEW.map((it) => (it.kind === 'step'
  ? { id: it.step.key, icon: it.step.icon, label: it.step.label }
  : { id: it.block.id, icon: it.block.icon, label: it.block.label }));

function blockItems(block, entryIdx) {
  const items = block.entry.map((f, i) => ({
    kind: 'field', block, entryIdx, field: f.field, fieldIndex: i,
    rowId: block.id, blockId: block.id,
    step: {
      key: `${block.id}~${entryIdx}~${f.field}`, icon: block.icon, skipAllowed: true,
      q: f.q, ph: f.ph, label: block.label, polishKey: f.field, chips: f.chips || null
    }
  }));
  if (block.repeatable) {
    items.push({
      kind: 'more', block, entryIdx, rowId: block.id, blockId: block.id, isMore: true,
      step: {
        key: `${block.id}~${entryIdx}~more`, icon: '➕', skipAllowed: true,
        q: block.more.q, ph: block.more.ph, label: block.label, isMore: true,
        chips: [L('হ্যাঁ', 'Yes')]
      }
    });
  }
  return items;
}

function buildPlan() {
  const out = [];
  for (const it of INTERVIEW) {
    if (it.kind === 'step') out.push({ kind: 'step', step: it.step, rowId: it.step.key, fieldIndex: 0 });
    else out.push(...blockItems(it.block, 0));
  }
  return out;
}

function finalizeBlock(block) {
  const map = new Map();
  for (const it of plan) {
    if (it.blockId !== block.id || it.kind !== 'field') continue;
    const e = map.get(it.entryIdx) || {};
    const raw = answers[it.step.key];
    e[it.field] = isSkip(raw) ? '' : cleanAnswer(raw);
    map.set(it.entryIdx, e);
  }
  const all = [...map.entries()].sort((a, b) => a[0] - b[0]).map(([, e]) => e);
  if (block.id === 'links') {
    answers.linksData = all[0] || {};
    return;
  }
  answers[block.listKey] = all.filter((e) => Object.values(e).some((v) => v && !isSkip(v)));
}


/* ============================================================
   State
   ============================================================ */
let user = null;
let aiStatus = null;
let chatLang = 'bn';
let plan = [];
let planIndex = 0;
let rowDone = {};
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
let designLang = 'en';
let designTopic = 'all';
let designSearchTimer = null;
let editingMsg = null;
let pendingPhotoEdit = null;
let spellFix = true;
const DESIGN_PAGE = 12;
const SPELL_FIX_KEY = 'cvnova-spell-fix-v1';
// Answers that are names, links, numbers or code are never auto-corrected.
const NO_SPELL_FIX = new Set([
  'fullName', 'fatherName', 'motherName', 'email', 'phone', 'photo', 'dateOfBirth',
  'bloodGroup', 'addrPostCode', 'linkedin', 'github', 'website', 'facebook',
  'sex', 'maritalStatus', 'nationality'
]);
function spellFixOn() {
  try {
    const v = localStorage.getItem(SPELL_FIX_KEY);
    return v === null ? spellFix : v !== 'off';
  } catch (e) { return spellFix; }
}
function setSpellFix(on) {
  spellFix = !!on;
  try { localStorage.setItem(SPELL_FIX_KEY, spellFix ? 'on' : 'off'); } catch (e) {}
  updateSpellToggleUI();
}
function updateSpellToggleUI() {
  const box = $('aiSpellToggle');
  if (box) box.checked = spellFixOn();
  const label = $('aiSpellToggleLabel');
  if (label) label.textContent = tx('spellToggle');
  const hint = $('aiSpellToggleHint');
  if (hint) hint.textContent = tx('spellHint');
}
const GUEST_AI_CV_KEY = 'cvnova-guest-ai-cv-used-v1';
const GUEST_AI_CV_LIMIT = 5;
// AI writing help is only shown where the user writes a long text (summary, bio,
// duties, description). Short fields do not get an AI button and the server
// rejects any other field.
const POLISH_FIELDS = new Set(['summary', 'duties', 'outcome', 'desc']);
function guestCvUsed() {
  try {
    const n = Number(localStorage.getItem(GUEST_AI_CV_KEY) || 0);
    return Number.isFinite(n) ? Math.min(GUEST_AI_CV_LIMIT, Math.max(0, Math.floor(n))) : 0;
  } catch (e) { return 0; }
}
function markGuestCvUsed() {
  try { localStorage.setItem(GUEST_AI_CV_KEY, String(Math.min(GUEST_AI_CV_LIMIT, guestCvUsed() + 1))); } catch (e) {}
}

const isSkip = (v) => /^(নেই|নাই|কিছু নেই|আছে না|না|no|no thanks|none|n\/a|na|skip|nothing|nil|-|—)$/i.test(String(v || '').replace(/[।.!]+$/g, '').trim());
const isYes = (v) => /^(হ্যাঁ|হাঁ|হ্যা|yes|yeah|yep|y|ok|okay|add|আছে)(\s|$|[,!.।])/i.test(String(v || '').trim());
const cleanAnswer = (v) => String(v || '').replace(/\s+/g, ' ').trim().slice(0, 1600);
const currentItem = () => plan[planIndex] || null;
const currentStep = () => { const it = currentItem(); return it ? it.step : null; };
const currentFieldKey = () => {
  const it = currentItem();
  if (!it) return '';
  return it.kind === 'field' ? it.field : (it.step.polishKey || it.step.key || '');
};
const titleWords = (v) => String(v || '').replace(/\s+/g, ' ').trim().replace(/\b[a-z]/g, (c) => c.toUpperCase());
const convertDigits = (v, lang) => (lang === 'bn' ? toBnDigits(v) : toEnDigits(v));
const normalizeUrl = (v) => String(v || '').trim().replace(/^https?:\/\//i, '').replace(/^www\./i, '').replace(/\/+$/, '');

function matchChoice(raw, pairs) {
  const t = String(raw || '').replace(/[।.!]+$/g, '').trim().toLowerCase();
  for (const p of pairs) if (p.re.test(t)) return pick(p.val);
  return cleanAnswer(raw);
}

// Birth date: any separator becomes '/', YYYY/MM/DD is fixed to DD/MM/YYYY, digits follow the chat language.
function fixDateInput(raw, lang) {
  let v = toEnDigits(String(raw || '').trim()).replace(/[।.,\-\s]+/g, '/').replace(/\/+/g, '/').replace(/^\/|\/$/g, '');
  let m = /^(\d{4})\/(\d{1,2})\/(\d{1,2})$/.exec(v);
  if (m) v = `${m[3].padStart(2, '0')}/${m[2].padStart(2, '0')}/${m[1]}`;
  else {
    m = /^(\d{1,2})\/(\d{1,2})\/(\d{4})$/.exec(v);
    if (m) v = `${m[1].padStart(2, '0')}/${m[2].padStart(2, '0')}/${m[3]}`;
  }
  return convertDigits(v, lang);
}

const SEX_CHOICES = [
  { re: /(prefer not|not to say|বলতে চাই না|না বলতে|গোপন)/, val: L('বলতে চাই না', 'Prefer not to say') },
  { re: /^(female|woman|girl|মহিলা|মেয়ে|নারী|স্ত্রী)(\s|$)/, val: L('মহিলা', 'Female') },
  { re: /^(male|man|boy|পুরুষ|ছেলে)(\s|$)/, val: L('পুরুষ', 'Male') }
];
const MARITAL_CHOICES = [
  { re: /^(unmarried|single|অবিবাহিত|বিবাহিত নয়|বিয়ে হয়নি)/, val: L('অবিবাহিত', 'Unmarried') },
  { re: /^(married|বিবাহিত|বিয়ে হয়েছে)/, val: L('বিবাহিত', 'Married') }
];

// Put the answer in the chosen interview language (Bangla or English).
function normalizeAnswer(item, raw) {
  const field = item.kind === 'field' ? item.field : (item.step.polishKey || item.step.key);
  switch (field) {
    case 'dateOfBirth':
      return { ok: true, value: fixDateInput(raw, chatLang) };
    case 'nationality':
      if (/^(bangladesh|bangladeshi|বাংলাদেশ|বাংলাদেশী|বাংলাদেশি)$/i.test(raw.trim())) return { ok: true, value: pick(L('বাংলাদেশি', 'Bangladeshi')) };
      return { ok: true, value: raw };
    case 'sex':
      return { ok: true, value: matchChoice(raw, SEX_CHOICES) };
    case 'maritalStatus':
      return { ok: true, value: matchChoice(raw, MARITAL_CHOICES) };
    case 'addrPostCode':
      return { ok: true, value: convertDigits(raw, chatLang) };
    case 'bloodGroup':
      return { ok: true, value: toEnDigits(raw).toUpperCase() };
    case 'phone': {
      const v = toEnDigits(raw);
      if ((v.match(/\d/g) || []).length < 6) return { ok: false, message: tx('badPhone') };
      return { ok: true, value: convertDigits(v, chatLang) };
    }
    case 'title':
      if (/^(student|ছাত্র|ছাত্রী|শিক্ষার্থী|শিক্ষার্থিনী)$/i.test(raw.trim())) return { ok: true, value: pick(L('শিক্ষার্থী', 'Student')) };
      return { ok: true, value: raw };
    case 'dates':
    case 'year':
      return { ok: true, value: convertDigits(raw, chatLang) };
    case 'linkedin':
    case 'github':
    case 'website':
    case 'facebook':
      return { ok: true, value: normalizeUrl(raw) };
    case 'fullName':
    case 'fatherName':
    case 'motherName':
    case 'religion':
    case 'location':
      return { ok: true, value: titleWords(raw) };
    default:
      return { ok: true, value: raw };
  }
}

// The five address parts become one permanent address for the CV.
function composeAddress() {
  const part = (k) => (isSkip(answers[k]) ? '' : cleanAnswer(answers[k]));
  const parts = [part('addrVillage'), part('addrPostOffice'), part('addrUpazila'), part('addrDistrict')].filter(Boolean);
  const code = part('addrPostCode');
  answers.permanentAddress = parts.join(', ') + (code ? (parts.length ? ' - ' : '') + code : '');
}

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
    'You can build up to 5 CVs and download free A4 PDFs without signing in. Each free PDF includes a CVNova watermark. You can also create unlimited CVs in the builder. Create an account later to access more features.',
    '<a class="btn btn-primary" href="builder">Open the builder</a><a class="btn btn-secondary" href="login?next=ai-cv">Sign in</a>');
}
function showUnavailableGate() {
  showGate('⚙️', 'AI CV Maker is not switched on yet',
    'An admin needs to run <code>supabase/ai-cv.sql</code> and deploy the <code>cv-ai</code> Edge Function once. After that, refresh this page.',
    retryBtn);
}
function showLimitGate(status = {}) {
  const used = Number(status.used ?? (aiStatus && aiStatus.used)) || 0;
  if (status.guest || (aiStatus && aiStatus.guest)) {
    showGate('🔒', 'Your 5 free guest CVs are used',
      'This browser has used its 5 free CVs. You can still create unlimited CVs for free in the builder. The free PDF has a CVNova watermark. Create a free account to keep your CVs and get more free CVs.',
      '<a class="btn btn-primary" href="builder">Open the builder</a><a class="btn btn-secondary" href="register?next=ai-cv">Create free account</a><a class="btn btn-secondary" href="login?next=ai-cv">Sign in</a>');
    return;
  }
  showGate('🔒', 'Your free CV is used',
    `The free plan includes <strong>1 free CV</strong>${used ? ` (used ${used}/1)` : ''}. Upgrade to Premium to create unlimited CVs and download clean PDFs without the CVNova watermark.`,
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
    host.innerHTML = `<span class="aic-plan-tag premium">⭐ ${esc(label)}</span><span>Unlimited CVs · clean PDF (no watermark)</span>`;
    return;
  }
  const used = Number(aiStatus.used) || 0;
  const left = Math.max(0, 1 - used);
  if (aiStatus.guest) {
    const guestLeft = Math.max(0, GUEST_AI_CV_LIMIT - used);
    host.innerHTML = `<span class="aic-plan-tag free">Guest</span><span>${guestLeft > 0 ? `${guestLeft} of ${GUEST_AI_CV_LIMIT} CVs left` : `${GUEST_AI_CV_LIMIT} CVs used`} · watermark PDF</span>${guestLeft > 0 ? '' : '<a href="builder">Open the builder →</a>'}`;
    return;
  }
  host.innerHTML = `<span class="aic-plan-tag free">Free plan</span><span>${left > 0 ? '1 CV left' : 'CV used (1/1)'} · PDF has watermark</span>${left > 0 ? '' : '<a href="pricing">Upgrade to Premium →</a>'}`;
}

/* ============================================================
   Chat helpers
   ============================================================ */
function scrollMessages() {
  const box = $('aiMessages');
  if (box) box.scrollTop = box.scrollHeight;
}

function updateEditHint() {
  const el = $('aiEditHint');
  if (el) el.textContent = tx('editHint');
}

function addMessage(role, text, meta = null) {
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
  // User answers get an edit button, so any written answer can be changed later.
  if (role === 'user' && meta && meta.editKey) {
    wrap.dataset.editKey = meta.editKey;
    wrap.dataset.raw = meta.raw != null ? String(meta.raw) : String(text ?? '');
    const editBtn = document.createElement('button');
    editBtn.type = 'button';
    editBtn.className = 'aic-msg-edit';
    editBtn.title = tx('editAria');
    editBtn.setAttribute('aria-label', tx('editAria'));
    editBtn.textContent = '✏️';
    wrap.append(editBtn);
  }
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
  const step = currentStep();
  const chips = [];
  if (step) {
    if (step.type === 'photo') {
      chips.push({ label: tx('photoBtn'), action: 'photo' });
    } else if (step.key === 'email' && user && user.email) {
      chips.push({ label: tx('useEmail'), value: user.email, title: user.email });
    }
    (step.chips || []).forEach((c) => chips.push({ label: pick(c), value: pick(c), title: pick(c) }));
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
  else   if (generated) input.placeholder = tx('chatDone');
  else if (awaitingCreate) input.placeholder = tx('createPromptShort');
  else {
    const step = currentStep();
    input.placeholder = (step && step.ph && pick(step.ph)) || tx('placeholder');
  }
  updatePolishBtn();
}

function updatePolishBtn() {
  const btn = $('aiPolishBtn');
  if (!btn) return;
  const show = !generated && POLISH_FIELDS.has(currentFieldKey());
  btn.hidden = !show;
  btn.disabled = !show || polishing;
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
  if (aiStatus.guest) return guestCvUsed() < GUEST_AI_CV_LIMIT;
  return (Number(aiStatus.used) || 0) < 1;
}

function renderProgress() {
  const host = $('aiProgress');
  if (!host) return;
  const cur = currentItem();
  const stepNo = Math.min(planIndex + 1, plan.length);
  host.innerHTML = `<span class="aic-eyebrow">${esc(tx('eyebrow'))}</span>
    <h2>${esc(tx('heading'))}</h2>
    <p>${esc(stepLine(stepNo, plan.length))}</p>
    <div class="aic-steps">${CHECK_ROWS.map((s) => {
      const done = !!rowDone[s.id];
      const now = !!(cur && cur.rowId === s.id && !generated);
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
  const step = currentStep();
  if (!step) return;
  const q = pick(step.q);
  addMessage('assistant', q);
  transcript.push({ role: 'assistant', content: q });
  updateInputState();
  renderChipsForStep();
  renderProgress();
  focusInput();
}

// Validate one answer. Used when the user sends an answer and when they edit it later.
function readAnswer(item, rawInput) {
  const step = item.step;
  const raw = cleanAnswer(rawInput);
  if (step.type === 'photo' && !isSkip(raw)) return { ok: false, message: tx('photoUseBtn') };
  if (!raw) return { ok: false, message: tx('needAnswer') };
  const skip = isSkip(raw);
  if (skip && step.required) return { ok: false, message: tx('needAnswer') };
  if (item.kind === 'more' && !skip && !isYes(raw)) return { ok: false, message: tx('yesOrSkip') };
  // Fix spelling mistakes automatically (Bangla or English) unless the user
  // turned the switch off. Names, links and numbers are left as typed.
  const field = item.kind === 'field' ? item.field : (step.polishKey || step.key);
  const skipBlock = item.blockId === 'references' || item.blockId === 'links';
  let fixedRaw = raw;
  if (!skip && spellFixOn() && !skipBlock && !NO_SPELL_FIX.has(field)) fixedRaw = autocorrectText(raw);
  const fixed = fixedRaw !== raw;
  let answer = skip ? '' : fixedRaw;
  if (step.key === 'email') {
    if (skip) answer = (user && user.email) || '';
    else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(fixedRaw)) return { ok: false, message: tx('badEmail') };
  } else if (!skip) {
    const norm = normalizeAnswer(item, fixedRaw);
    if (!norm.ok) return { ok: false, message: norm.message };
    answer = norm.value;
  }
  return { ok: true, raw: fixedRaw, skip, answer, fixed };
}

// Rebuild the CV with the edited answers. The picked design stays selected.
function refreshAfterEdit() {
  if (!cvState) return;
  const cv = buildCvFromAnswers(answers, { lang: chatLang, email: (user && user.email) || '' });
  buildCV(cv, { keepDesign: true });
}

// Save an edited answer for an earlier question (before or after CV creation).
function applyEditedAnswer(key, rawInput) {
  const item = plan.find((it) => it.step.key === key);
  if (!item) return { ok: false, message: tx('error') };
  const res = readAnswer(item, rawInput);
  if (!res.ok) return res;
  answers[key] = res.answer;
  if (item.kind === 'field') finalizeBlock(item.block);
  if (key.startsWith('addr')) composeAddress();
  if (generated) refreshAfterEdit();
  return res;
}

function closeEditor(commit, raw) {
  if (!editingMsg) return;
  const { wrap, bubble, editBtn, origText } = editingMsg;
  editingMsg = null;
  bubble.classList.remove('editing');
  bubble.innerHTML = '';
  if (commit) {
    bubble.textContent = raw;
    wrap.dataset.raw = raw;
  } else {
    bubble.textContent = origText;
  }
  if (editBtn) editBtn.hidden = false;
}

function startEditMessage(wrap) {
  const key = wrap.dataset.editKey;
  if (!key) return;
  const item = plan.find((it) => it.step.key === key);
  if (!item) return;
  if (editingMsg) closeEditor(false);
  const bubble = wrap.querySelector('.aic-msg-bubble');
  const editBtn = wrap.querySelector('.aic-msg-edit');
  if (!bubble) return;
  const origText = bubble.textContent;
  bubble.classList.add('editing');
  bubble.innerHTML = '';
  const ta = document.createElement('textarea');
  ta.className = 'aic-msg-edit-input';
  ta.rows = 1;
  ta.value = wrap.dataset.raw != null ? wrap.dataset.raw : origText;
  ta.setAttribute('aria-label', tx('editAria'));
  const row = document.createElement('span');
  row.className = 'aic-msg-edit-row';
  const save = document.createElement('button');
  save.type = 'button';
  save.className = 'aic-edit-save';
  save.textContent = tx('saveEdit');
  const cancel = document.createElement('button');
  cancel.type = 'button';
  cancel.className = 'aic-edit-cancel';
  cancel.textContent = tx('cancelEdit');
  row.append(save, cancel);
  bubble.append(ta, row);
  editingMsg = { wrap, bubble, editBtn, origText };
  if (editBtn) editBtn.hidden = true;

  const grow = () => { ta.style.height = 'auto'; ta.style.height = Math.min(ta.scrollHeight || 36, 140) + 'px'; };
  const done = () => {
    if (!editingMsg) return;
    const res = applyEditedAnswer(key, ta.value);
    if (!res.ok) { toast(res.message || tx('needAnswer'), 'error'); ta.focus(); return; }
    closeEditor(true, res.raw);
    if (res.fixed) toast(tx('spellFixed'), 'success');
    else if (generated) toast(tx('edited'), 'success');
  };
  save.addEventListener('click', done);
  cancel.addEventListener('click', () => closeEditor(false));
  ta.addEventListener('input', grow);
  ta.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); done(); }
    else if (e.key === 'Escape') { e.preventDefault(); closeEditor(false); }
  });
  grow();
  ta.focus();
  try { ta.setSelectionRange(ta.value.length, ta.value.length); } catch (e) {}
}

async function submitAnswer(rawInput) {
  if (busy || generated) return;
  const item = currentItem();
  if (!item) return;
  const step = item.step;
  const res = readAnswer(item, rawInput);
  if (!res.ok) {
    // Stay silent when the box is empty, like before.
    if (cleanAnswer(rawInput)) toast(res.message || tx('needAnswer'), 'error');
    return;
  }
  const { raw, skip, answer } = res;
  if (res.fixed) toast(tx('spellFixed'), 'success');

  addMessage('user', raw, item.kind === 'more' ? null : { editKey: step.key, raw });
  transcript.push({ role: 'user', content: raw });
  answers[step.key] = answer;

  const input = $('aiInput');
  if (input) { input.value = ''; autoGrow(); }
  setChips([]);
  advance(item, { skip, raw });
}

// Move to the next question. Repeatable blocks can add another entry.
function advance(item, ctx) {
  const step = item.step;
  if (step.key.startsWith('addr')) composeAddress();

  if (item.kind === 'field') {
    const block = item.block;
    if (ctx.skip && item.fieldIndex === 0 && block.repeatable) {
      // Example: no work experience. Skip the rest of this entry and go on.
      planIndex++;
      while (planIndex < plan.length && plan[planIndex].blockId === block.id && plan[planIndex].entryIdx === item.entryIdx) {
        answers[plan[planIndex].step.key] = '';
        planIndex++;
      }
      rowDone[block.id] = true;
      finalizeBlock(block);
      nextOrFinish();
      return;
    }
    planIndex++;
    if (!block.repeatable && item.fieldIndex === block.entry.length - 1) {
      rowDone[block.id] = true;
      finalizeBlock(block);
    }
    nextOrFinish();
    return;
  }

  if (item.kind === 'more') {
    const block = item.block;
    if (!ctx.skip) {
      // Yes: ask the same fields again for the next entry.
      planIndex++;
      plan.splice(planIndex, 0, ...blockItems(block, item.entryIdx + 1));
      finalizeBlock(block);
      nextOrFinish();
      return;
    }
    planIndex++;
    rowDone[block.id] = true;
    finalizeBlock(block);
    nextOrFinish();
    return;
  }

  rowDone[item.rowId] = true;
  planIndex++;
  nextOrFinish();
}

function nextOrFinish() {
  if (planIndex >= plan.length) {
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
   Create CV with plain browser functions (no AI call, no AI key cost)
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
    const err = new Error((data && data.message) || 'AI could not fix the text. Please try again.');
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
    // The CV is assembled in the browser by plain functions (no AI API call).
    // Signed-in users only get the free-plan count from the server; guests use
    // the local 5-CV count.
    let usage;
    if (aiStatus && aiStatus.guest) {
      const used = guestCvUsed();
      if (used >= GUEST_AI_CV_LIMIT) usage = { ok: false, error: 'ai_limit' };
      else {
        const next = used + 1;
        usage = { ok: true, guest: true, used: next, limit: GUEST_AI_CV_LIMIT, remaining: Math.max(0, GUEST_AI_CV_LIMIT - next), can_create: next < GUEST_AI_CV_LIMIT };
      }
    } else {
      usage = await consumeAiCv();
    }
    if (typingEl) { typingEl.remove(); typingEl = null; }

    if (!usage || !usage.ok) {
      const code = (usage && usage.error) || 'network';
      setBusy(false);
      if (code === 'ai_limit') {
        const isGuest = !!(aiStatus && aiStatus.guest);
        if (aiStatus) {
          aiStatus.used = isGuest ? GUEST_AI_CV_LIMIT : Math.max(1, Number(aiStatus.used) || 1);
          aiStatus.limit = isGuest ? GUEST_AI_CV_LIMIT : 1;
          aiStatus.can_create = false;
        }
        updatePlanBadge();
        planIndex = plan.length;
        awaitingCreate = false;
        addMessage('assistant', tx(isGuest ? 'guestLimitReached' : 'limitReached'));
        showLimitGate({ used: isGuest ? GUEST_AI_CV_LIMIT : 1, guest: isGuest });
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
   AI is only used for this writing help. CV creation uses plain functions.
   ============================================================ */
async function polishInput() {
  const input = $('aiInput');
  const btn = $('aiPolishBtn');
  if (!input || !btn) return;
  if (busy || generated || awaitingCreate || polishing) return;
  const item = currentItem();
  const step = item && item.step;
  if (step && step.type === 'photo') { toast(tx('photoUseBtn'), 'error'); return; }
  if (item && item.kind === 'more') return;
  const raw = cleanAnswer(input.value);
  if (!raw) { toast(tx('polishEmpty'), 'error'); input.focus(); return; }
  const field = item ? (item.kind === 'field' ? item.field : (step.polishKey || step.key)) : '';
  if (!POLISH_FIELDS.has(field)) return;

  polishing = true;
  updatePolishBtn();
  const oldLabel = btn.textContent;
  btn.textContent = '…';
  try {
    let text = '';
    // Server AI when the account is signed in and cv-ai is deployed.
    // Short timeout; AI help is optional and must never block Create CV.
    if (user && !aiHelpOff) {
      try {
        const data = await callAi({ action: 'polish', lang: chatLang, text: raw, step: field }, 20000);
        text = cleanAnswer(data && data.text);
      } catch (err) {
        if (err && err.code === 'unavailable') aiHelpOff = true;
      }
    }
    // Built-in helper: always works (also for guests) when cv-ai is not available.
    if (!text) text = cleanAnswer(polishAnswer(raw, { lang: chatLang, key: field, title: isSkip(answers.title) ? '' : answers.title }));
    if (!text) { toast(tx('polishFail'), 'error'); return; }
    input.value = text;
    autoGrow();
    input.focus();
    toast(tx('polished'), 'success');
  } finally {
    polishing = false;
    btn.textContent = oldLabel || '✦ AI';
    updatePolishBtn();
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
    case 'references': return { name: t, designation: sub, organization: String(it.organization || '').trim(), email: String(it.email || '').trim(), phone: String(it.phone || '').trim(), relationship: desc };
    case 'personal': return { label: String(it.label || it.title || '').trim(), value: String(it.value || it.subtitle || it.description || '').trim() };
    case 'custom': return { title: t, subtitle: sub, dates: meta, description: desc };
    default: return { title: t, subtitle: sub, meta, description: desc };
  }
};

function buildCV(cv, { keepDesign = false } = {}) {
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
    facebook: String((cv.personal && cv.personal.facebook) || '').trim(),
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
  if (!keepDesign) {
    designLang = resumeLang;
    designTopic = 'all';
    designQuery = '';
  }

  $('aiProgress').hidden = true;
  $('aiResultBox').hidden = false;
  updateDlNote();
  if (keepDesign && currentTemplate) {
    // An answer was edited: refresh the preview and cards but keep the picked design.
    const keepId = currentTemplate.id;
    renderDesigns();
    const idx = designList.findIndex((t) => t.id === keepId);
    if (idx >= 0) selectDesign(idx);
    else persistCurrentResume();
  } else {
    renderDesigns();
    // Save the new CV at once, so "Edit in builder" keeps the user's own data
    // even before a design is picked.
    persistCurrentResume();
  }
}

const langOf = (t) => (t && t.lang === 'bn' ? 'bn' : 'en');
const topicRank = (cat) => { const i = CATEGORIES.findIndex((c) => c.id === cat); return i === -1 ? 99 : i; };
const designGroupKey = (t) => (designLang === 'all' ? langOf(t) + '|' : '') + (t.category || '');

// The design used when the CV is saved before the user picks one.
function defaultTemplateFor(lang) {
  const id = lang === 'bn' ? 'bn-aurora' : 'aurora';
  return TEMPLATES.find((t) => t.id === id)
    || TEMPLATES.find((t) => langOf(t) === (lang === 'bn' ? 'bn' : 'en'))
    || TEMPLATES[0];
}

// Designs for a language tab (English / বাংলা / all) and a topic, sorted by topic.
function designPoolFor(lang, query, topic) {
  const q = String(query || '').trim().toLowerCase();
  const inLang = (t) => lang === 'all' || langOf(t) === lang;
  const inTopic = (t) => !topic || topic === 'all' || t.category === topic;
  const list = TEMPLATES.filter((t) => inLang(t) && inTopic(t));
  if (q) {
    return list.filter((t) => `${t.name || ''} ${t.category || ''} ${t.categoryLabel || ''} ${(t.tags || []).join(' ')}`.toLowerCase().includes(q));
  }
  return list.slice().sort((a, b) => {
    if (lang === 'all') {
      const la = langOf(a) === 'en' ? 0 : 1;
      const lb = langOf(b) === 'en' ? 0 : 1;
      if (la !== lb) return la - lb;
    }
    return topicRank(a.category) - topicRank(b.category) || (b.popularity || 0) - (a.popularity || 0);
  });
}

function renderDesignControls() {
  const langHost = $('aiDesignLangs');
  if (langHost) {
    const counts = { en: 0, bn: 0, all: TEMPLATES.length };
    TEMPLATES.forEach((t) => { const l = langOf(t); counts[l] = (counts[l] || 0) + 1; });
    const langs = [
      { id: 'en', label: 'English CV' },
      { id: 'bn', label: 'বাংলা CV' },
      { id: 'all', label: 'All CV' }
    ];
    langHost.innerHTML = langs.map((l) =>
      `<button type="button" class="aic-design-tab${designLang === l.id ? ' on' : ''}" data-dlang="${l.id}" aria-pressed="${designLang === l.id ? 'true' : 'false'}">${esc(l.label)} <span>${counts[l.id] || 0}</span></button>`
    ).join('');
  }
  const topicHost = $('aiDesignTopics');
  if (topicHost) {
    const pool = TEMPLATES.filter((t) => designLang === 'all' || langOf(t) === designLang);
    const counts = {};
    pool.forEach((t) => { counts[t.category] = (counts[t.category] || 0) + 1; });
    topicHost.innerHTML =
      `<button type="button" class="aic-design-topic${designTopic === 'all' ? ' on' : ''}" data-dtopic="all" aria-pressed="${designTopic === 'all' ? 'true' : 'false'}">All topics <span>${pool.length}</span></button>` +
      CATEGORIES.map((c) => `<button type="button" class="aic-design-topic${designTopic === c.id ? ' on' : ''}" data-dtopic="${esc(c.id)}" aria-pressed="${designTopic === c.id ? 'true' : 'false'}">${esc(c.icon)} ${esc(c.label)} <span>${counts[c.id] || 0}</span></button>`).join('');
  }
}

function renderDesigns() {
  const grid = $('aiDesignGrid');
  designList = designPoolFor(designLang, designQuery, designTopic);
  designShown = 0;
  grid.innerHTML = '';
  renderDesignControls();

  // The user must pick a design to preview and download.
  currentTemplate = null;
  currentDesign = null;
  $('aiPreview').hidden = true;
  $('aiPreview').innerHTML = '';
  $('aiPreviewEmpty').hidden = false;
  $('aiDlBtn').disabled = true;

  appendDesigns(DESIGN_PAGE);
  updateDesignCount();
}

function appendDesigns(count) {
  const grid = $('aiDesignGrid');
  const next = designList.slice(designShown, designShown + count);
  if (!next.length) { updateDesignCount(); return; }
  const start = designShown;
  const grouped = designTopic === 'all' && !designQuery.trim();
  const frag = document.createDocumentFragment();
  const cards = [];
  let prevKey = start > 0 ? designGroupKey(designList[start - 1]) : '';
  next.forEach((t, k) => {
    const idx = start + k;
    const key = designGroupKey(t);
    if (grouped && key !== prevKey) {
      const head = document.createElement('div');
      head.className = 'aic-design-group';
      head.setAttribute('role', 'presentation');
      const langLabel = designLang === 'all' ? (langOf(t) === 'bn' ? 'বাংলা · ' : 'English · ') : '';
      const total = designList.filter((x) => designGroupKey(x) === key).length;
      head.innerHTML = `<span>${esc(langLabel + (t.categoryLabel || t.category || 'CV'))} CV</span><small>${total} design${total === 1 ? '' : 's'}</small>`;
      frag.appendChild(head);
      prevKey = key;
    }
    const card = document.createElement('button');
    card.type = 'button';
    card.className = 'aic-design-card';
    card.dataset.idx = String(idx);
    card.setAttribute('aria-label', `Use design ${t.name}`);
    card.innerHTML = `<span class="tpl-thumb aic-design-thumb" aria-hidden="true"></span><span class="aic-design-name">${esc(t.name)}</span>`;
    const thumb = card.querySelector('.tpl-thumb');
    renderCvPreview(thumb, t, { state: cvState });
    frag.appendChild(card);
    cards.push(card);
  });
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
  // Save the picked design so "Edit in builder" and "Download" use it.
  persistCurrentResume();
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
      ? 'Guest download: <strong>free A4 PDF with CVNova watermark</strong>. A photo is required and saved to the private Photo Vault.'
      : 'Free plan PDF includes a CVNova watermark. Upload a photo to enable download, or <a href="pricing">upgrade to Premium</a> to remove it.'));
}

/* ============================================================
   Photo
   ============================================================ */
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
  if (!file) { pendingPhotoEdit = null; return; }
  if (chatPhotoBusy) return;
  if (!/^image\//i.test(file.type)) { toast(tx('photoBad'), 'error'); pendingPhotoEdit = null; return; }
  if (file.size > 10 * 1024 * 1024) { toast(tx('photoTooBig'), 'error'); pendingPhotoEdit = null; return; }

  // The user tapped ✏️ on the earlier photo answer: replace the photo only.
  if (pendingPhotoEdit) {
    const wrap = pendingPhotoEdit;
    pendingPhotoEdit = null;
    if (busy) return;
    chatPhotoBusy = true;
    try {
      const dataUrl = await compressImage(file);
      const saved = await archivePhoto(file);
      if (!saved.ok) {
        toast('Photo Vault upload failed: ' + (saved.error || 'please retry'), 'error');
        return;
      }
      answers.photo = dataUrl;
      const bubble = wrap.querySelector('.aic-msg-bubble');
      if (bubble) bubble.textContent = tx('photoAdded');
      wrap.dataset.raw = tx('photoAdded');
      if (generated) { refreshAfterEdit(); toast(tx('photoChanged'), 'success'); }
    } catch (err) {
      toast(tx('photoFail'), 'error');
    } finally {
      chatPhotoBusy = false;
    }
    return;
  }

  const item = currentItem();
  const step = item && item.step;
  if (busy || generated || !step || step.type !== 'photo') return;
  chatPhotoBusy = true;
  try {
    const dataUrl = await compressImage(file);
    const saved = await archivePhoto(file);
    if (!saved.ok) {
      toast('Photo Vault upload failed: ' + (saved.error || 'please retry'), 'error');
      return;
    }
    answers[step.key] = dataUrl;
    answers.photo = dataUrl;
    addMessage('user', tx('photoAdded'), { editKey: 'photo', raw: tx('photoAdded') });
    transcript.push({ role: 'user', content: tx('photoAdded') });
    setChips([]);
    advance(item, { skip: false, raw: tx('photoAdded') });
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
    persistCurrentResume();
  } catch (err) {
    toast('Could not read that photo. Try another image.', 'error');
  }
}

/* ============================================================
   Save + download
   ============================================================ */
function persistCurrentResume() {
  if (!cvState) return null;
  if (!currentTemplate) {
    // No design picked yet: save with a default design for the CV language,
    // so the builder still opens with the user's own data.
    currentTemplate = defaultTemplateFor(resumeLang);
    currentDesign = designForTemplate(currentTemplate);
  }
  if (!currentTemplate) return null;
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
  plan = buildPlan();
  planIndex = 0;
  rowDone = {};
  generated = false;
  busy = false;
  cvState = null;
  resumeLang = 'en';
  resumeName = '';
  designLang = 'en';
  designTopic = 'all';
  designList = [];
  currentTemplate = null;
  currentDesign = null;
  currentResumeId = null;
  typingEl = null;
  currentChips = [];
  awaitingCreate = false;
  chatPhotoBusy = false;
  polishing = false;
  editingMsg = null;
  pendingPhotoEdit = null;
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
  updateEditHint();
  updateSpellToggleUI();
  addMessage('assistant', tx('greet'));
  askCurrent();
}

function setLang(lang) {
  if (lang !== 'bn' && lang !== 'en') return;
  if (chatLang === lang) return;
  chatLang = lang;
  updateEditHint();
  updateSpellToggleUI();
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
  const step = currentStep();
  if (step) {
    const q = pick(step.q);
    addMessage('assistant', q);
    transcript.push({ role: 'assistant', content: q });
  }
  updateInputState();
  renderChipsForStep();
  renderProgress();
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
    aiStatus = { ok: true, authenticated: false, guest: true, used, limit: GUEST_AI_CV_LIMIT, remaining: Math.max(0, GUEST_AI_CV_LIMIT - used), can_create: used < GUEST_AI_CV_LIMIT };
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
  $('aiSpellToggle').addEventListener('change', (e) => setSpellFix(e.target.checked));

  $('aiChips').addEventListener('click', (e) => {
    const btn = e.target.closest('.aic-chip');
    if (!btn) return;
    const chip = currentChips[Number(btn.dataset.chipIdx)];
    if (!chip) return;
    if (chip.action === 'photo') { pendingPhotoEdit = null; $('aiChatPhotoInput').click(); return; }
    if (chip.action === 'create' || chip.retry) { createCvNow(); return; }
    submitAnswer(chip.value);
  });

  $('aiChatPhotoInput').addEventListener('change', onChatPhotoPicked);

  // ✏️ on any user answer bubble opens an inline editor for that answer.
  $('aiMessages').addEventListener('click', (e) => {
    const btn = e.target.closest('.aic-msg-edit');
    if (!btn || busy || chatPhotoBusy) return;
    const wrap = btn.closest('.aic-msg');
    if (!wrap) return;
    if (wrap.dataset.editKey === 'photo') {
      pendingPhotoEdit = wrap;
      $('aiChatPhotoInput').click();
      return;
    }
    startEditMessage(wrap);
  });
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
    if (!canRestart()) { toast(tx(aiStatus && aiStatus.guest ? 'guestLimitToast' : 'limitToast'), 'error'); return; }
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
    if (!cvState) return;
    e.preventDefault();
    const rec = persistCurrentResume();
    if (rec) window.location.href = `builder?r=${encodeURIComponent(rec.id)}`;
  });

  $('aiDesignLangs').addEventListener('click', (e) => {
    const btn = e.target.closest('[data-dlang]');
    if (!btn || !cvState || designLang === btn.dataset.dlang) return;
    designLang = btn.dataset.dlang;
    designTopic = 'all';
    renderDesigns();
  });

  $('aiDesignTopics').addEventListener('click', (e) => {
    const btn = e.target.closest('[data-dtopic]');
    if (!btn || !cvState || designTopic === btn.dataset.dtopic) return;
    designTopic = btn.dataset.dtopic;
    renderDesigns();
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