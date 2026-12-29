// js/spell-fix.js
// CVNova — small built-in spelling fixer for the AI CV Maker chat.
// Works fully in the browser (no API call) for Bangla and English text.
// It fixes common misspellings and leaves correct words, names and numbers alone.
// The caller can turn it off so the user keeps their own spelling.

const BN_RE = /[\u0980-\u09FF]/;

// Bangla misspellings -> correct spelling (whole-word match).
const BN_WORDS = {
  'শিক্ষাথী': 'শিক্ষার্থী', 'শিক্ষার্থি': 'শিক্ষার্থী', 'শিক্ষার্তী': 'শিক্ষার্থী',
  'ছাএ': 'ছাত্র', 'ছাএী': 'ছাত্রী', 'ছাএর': 'ছাত্রের',
  'দায়ীত্ব': 'দায়িত্ব', 'দাযিত্ব': 'দায়িত্ব',
  'হিসাবরক্ষন': 'হিসাবরক্ষণ',
  'ইংরেজী': 'ইংরেজি', 'চাকরী': 'চাকরি', 'সরকারী': 'সরকারি',
  'কম্পউটার': 'কম্পিউটার', 'কম্পিউতার': 'কম্পিউটার',
  'মোবাঈল': 'মোবাইল',
  'সফটওয়ার': 'সফটওয়্যার', 'সফটওয়ারে': 'সফটওয়্যারে',
  'পড়াশুনা': 'পড়াশোনা',
  'অভিগ্ঞতা': 'অভিজ্ঞতা', 'অভিঝ্ঞতা': 'অভিজ্ঞতা',
  'প্রতিস্ঠান': 'প্রতিষ্ঠান',
  'বিশ্ববিদ‍্যালয়': 'বিশ্ববিদ্যালয়',
  'জাতিয়তা': 'জাতীয়তা', 'কর্মি': 'কর্মী',
  'প্রশিক্ষন': 'প্রশিক্ষণ', 'গবেষনা': 'গবেষণা', 'ডিগ্রী': 'ডিগ্রি',
  'ব্যাবসায়': 'ব্যবসায়', 'ব্যাবসা': 'ব্যবসা',
  'কোলেজ': 'কলেজ', 'বাংলাদেস': 'বাংলাদেশ'
};

// Bangla phrase fixes (substring, applied before whole-word fixes).
const BN_PHRASES = [
  ['পড়া শোনা', 'পড়াশোনা']
];

// English misspellings -> correct spelling (lowercase keys).
const EN_WORDS = {
  teh: 'the', adn: 'and', taht: 'that', thsi: 'this', wiht: 'with',
  recieve: 'receive', receve: 'receive', seperate: 'separate', definately: 'definitely',
  definatly: 'definitely', occured: 'occurred', untill: 'until', becuase: 'because',
  wich: 'which', thier: 'their', adress: 'address', adres: 'address',
  buisness: 'business', busines: 'business', busness: 'business', managment: 'management',
  mangement: 'management', acountant: 'accountant', accoutant: 'accountant',
  accountent: 'accountant', devloper: 'developer', developr: 'developer',
  softwear: 'software', enginering: 'engineering', enginerring: 'engineering',
  engeneering: 'engineering', enginer: 'engineer', exprience: 'experience',
  experiance: 'experience', experence: 'experience', skils: 'skills', sklls: 'skills',
  communicaton: 'communication', comunication: 'communication',
  comunicaton: 'communication', communcation: 'communication',
  commuication: 'communication', communciation: 'communication',
  eduction: 'education', educaton: 'education',
  universaty: 'university', universiy: 'university', universty: 'university',
  cource: 'course', computar: 'computer', computor: 'computer',
  exel: 'excel', powepoint: 'powerpoint', powerpiont: 'powerpoint',
  javascrpt: 'javascript', pyton: 'python', phython: 'python',
  desginer: 'designer', designr: 'designer', desgin: 'design', desgine: 'design',
  managr: 'manager', customar: 'customer',
  resposible: 'responsible', responsibe: 'responsible', responsibilty: 'responsibility',
  profesional: 'professional', proffessional: 'professional', enlish: 'english',
  engish: 'english', englsh: 'english', gradute: 'graduate', bachlor: 'bachelor',
  dipolma: 'diploma', knowlege: 'knowledge', langauge: 'language', languge: 'language',
  intrest: 'interest', intrests: 'interests', hobies: 'hobbies', hobbys: 'hobbies',
  volunter: 'volunteer', volenteer: 'volunteer', leadrship: 'leadership',
  projct: 'project', certficate: 'certificate', certifcate: 'certificate',
  achivment: 'achievement', acheivement: 'achievement', excutive: 'executive',
  oficer: 'officer', ofice: 'office', contct: 'contact', emial: 'email',
  fecebook: 'facebook', facbook: 'facebook', linkdin: 'linkedin', whtsapp: 'whatsapp',
  studant: 'student', studnt: 'student', teachre: 'teacher',
  techer: 'teacher', doctore: 'doctor', enginerr: 'engineer'
};

// Fix one English word from EN_WORDS. Keep the word's capitalisation.
function fixEnglishWord(word) {
  if (!/^[A-Za-z]+$/.test(word)) return word;
  const fix = EN_WORDS[word.toLowerCase()];
  if (!fix) return word;
  if (word.length > 1 && word === word.toUpperCase()) return fix.toUpperCase();
  return word[0] === word[0].toUpperCase() ? fix[0].toUpperCase() + fix.slice(1) : fix;
}

/**
 * Fix common spelling mistakes in Bangla or English text.
 * Leaves numbers, emails, links and correctly spelled words unchanged.
 * @param {string} text
 * @returns {string}
 */
export function autocorrectText(text) {
  let s = String(text ?? '');
  if (!s.trim()) return s;
  for (const [from, to] of BN_PHRASES) s = s.split(from).join(to);
  return s.replace(/[\p{L}\p{M}\p{N}]+|[^\p{L}\p{M}\p{N}]+/gu,
    (tok) => (BN_RE.test(tok) ? (BN_WORDS[tok] || tok) : fixEnglishWord(tok)));
}
