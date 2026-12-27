// CVNova — AI CV Maker Edge Function
// Deploy: Supabase Dashboard -> Edge Functions -> Deploy new function
//   name: cv-ai   (paste this file)
// Secrets: GROQ_KEY_1..GROQ_KEY_7 (and optionally GROQ_API_KEY, GROQ_MODEL)
//
// Actions (JSON body.action):
//   generate (default) — build a structured CV with Groq, then consume the
//                        free-plan AI CV count.
//   polish             — rewrite one messy answer in clean words. Does not use
//                        the free CV count. Used by the "AI" button in the
//                        answer box of ai-cv.html.
// The AI CV Maker page now builds the CV in plain browser JavaScript
// (js/cv-autobuild.js), so the generate action is optional. The polish action
// needs this function to be deployed.
//
// The function checks the signed-in user's access through the database RPCs
// from supabase/ai-cv.sql.
//
// Key rotation: the 7 keys are used in round-robin order. If a key hits its
// rate limit (HTTP 429) or is rejected (401/403), it gets a cooldown and the
// next key is tried automatically. A key that answered with 0 remaining
// requests or tokens is moved behind the healthy keys for the next request.
// When every key fails on one model, the next model in MODELS is tried.
//
// Note: Groq rate limits apply per organization, not per key. Keys from
// different Groq accounts add quota. Keys in one account share one limit.
//
// Deploy: Supabase Dashboard -> Edge Functions -> cv-ai -> paste this file ->
// Deploy. Keep Verify JWT on if signed-in users pass; if they get 401 after
// deploy, turn Verify JWT off. The function still checks the user token its
// own. After deploy, open ai-cv, sign in and generate one CV to test.

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const SUPABASE_URL = (Deno.env.get('SUPABASE_URL') || 'https://nrgqfyetkixqfssyrazq.supabase.co').replace(/\/+$/, '');
const SUPABASE_ANON = Deno.env.get('SUPABASE_ANON_KEY')
  || Deno.env.get('SUPABASE_PUBLISHABLE_KEY')
  || 'sb_publishable_IRtovShiG_RoS7P-jpsRmw_3krZP7BO';

const PRIMARY_MODEL = (Deno.env.get('GROQ_MODEL') || 'openai/gpt-oss-120b').trim();
// Groq shut down llama-3.1-8b-instant and llama-3.3-70b-versatile on 16 Aug 2026.
const MODELS = Array.from(new Set([PRIMARY_MODEL, 'openai/gpt-oss-20b', 'qwen/qwen3.8-27b']));

const KEY_COOLDOWN_MS = 60_000;
const KEY_DEAD_MS = 10 * 60_000;
const MAX_COOLDOWN_MS = 15 * 60_000;

// Health per key + model, e.g. "K1|openai/gpt-oss-120b". A warm function instance
// remembers a limited key, so the next request starts with a healthy key.
const keyCooldown = new Map<string, number>();
let keyCursor = 0;

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' },
  });
}

function loadKeys(): string[] {
  const keys: string[] = [];
  for (let i = 1; i <= 7; i++) {
    const k = (Deno.env.get(`GROQ_KEY_${i}`) || '').trim();
    if (k) keys.push(k);
  }
  const main = (Deno.env.get('GROQ_API_KEY') || '').trim();
  if (main) keys.push(main);
  return Array.from(new Set(keys));
}

const slot = (key: string, model: string) => `${key}|${model}`;

function coolDown(key: string, model: string, ms: number) {
  const wait = Math.max(1000, Math.min(MAX_COOLDOWN_MS, ms || KEY_COOLDOWN_MS));
  keyCooldown.set(slot(key, model), Date.now() + wait);
}

// Reads Groq duration text like "7.66s", "2m59.5s", "500ms" or a plain number of seconds.
function parseWaitMs(text: string | null): number {
  if (!text) return 0;
  const raw = String(text).trim().toLowerCase();
  if (/^\d+(?:\.\d+)?$/.test(raw)) return Math.round(Number(raw) * 1000);
  let ms = 0;
  const re = /(\d+(?:\.\d+)?)(ms|h|m|s)/g;
  let m: RegExpExecArray | null;
  while ((m = re.exec(raw))) {
    const n = Number(m[1]);
    if (m[2] === 'h') ms += n * 3_600_000;
    else if (m[2] === 'm') ms += n * 60_000;
    else if (m[2] === 's') ms += n * 1000;
    else ms += n;
  }
  return Math.round(ms);
}

class GroqBusyError extends Error {
  retryAfterMs: number;
  constructor(message: string, retryAfterMs = 0) {
    super(message);
    this.retryAfterMs = retryAfterMs;
  }
}
class GroqKeyError extends Error {}
class GroqModelError extends Error {}

async function callGroq(apiKey: string, model: string, messages: unknown[], maxTokens: number, temperature: number) {
  const payload: Record<string, unknown> = {
    model,
    messages,
    temperature,
    max_tokens: maxTokens,
  };
  // Only the GPT-OSS models accept this parameter.
  if (model.startsWith('openai/gpt-oss')) payload.reasoning_effort = 'low';
  const res = await fetch('https://api.groq.com/openai/v1/chat/completions', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${apiKey}` },
    body: JSON.stringify(payload),
  });

  const text = await res.text();
  let data: any = null;
  try { data = JSON.parse(text); } catch { data = null; }

  if (!res.ok) {
    const msg = (data && data.error && data.error.message) || text || `HTTP ${res.status}`;
    const code = (data && data.error && data.error.code) || String(res.status);
    if (res.status === 429 || /rate.?limit|quota|too many requests/i.test(String(code) + ' ' + msg)) {
      throw new GroqBusyError(msg, parseWaitMs(res.headers.get('retry-after')));
    }
    if (res.status === 401 || res.status === 403) throw new GroqKeyError(`${model}: ${msg}`);
    // Bad model, bad request size or retired model: another key will not fix it.
    if ([400, 404, 413, 422].includes(res.status)) throw new GroqModelError(`${model}: ${msg}`);
    throw new Error(`${model}: ${msg}`);
  }

  const content = data?.choices?.[0]?.message?.content;
  if (typeof content !== 'string' || !content.trim()) throw new Error(`${model}: empty reply`);

  // If this reply used the last allowed request or token, cool this key down
  // for the reset window, so the next request starts with another key.
  let cooldownMs = 0;
  const remReq = res.headers.get('x-ratelimit-remaining-requests');
  const remTok = res.headers.get('x-ratelimit-remaining-tokens');
  if (remReq !== null && remReq.trim() !== '' && Number(remReq) <= 0) {
    cooldownMs = Math.max(cooldownMs, parseWaitMs(res.headers.get('x-ratelimit-reset-requests')) || KEY_COOLDOWN_MS);
  }
  if (remTok !== null && remTok.trim() !== '' && Number(remTok) <= 0) {
    cooldownMs = Math.max(cooldownMs, parseWaitMs(res.headers.get('x-ratelimit-reset-tokens')) || KEY_COOLDOWN_MS);
  }
  return { content: content.trim(), cooldownMs };
}

async function askGroq(messages: unknown[], maxTokens: number, temperature: number) {
  const keys = loadKeys();
  if (!keys.length) throw new Error('AI is not configured. Add GROQ_KEY_1 in Supabase Edge Function secrets.');

  const n = keys.length;
  let lastError = '';
  for (const model of MODELS) {
    const now = Date.now();
    const start = keyCursor % n;
    const ready: string[] = [];
    const cooling: string[] = [];
    for (let i = 0; i < n; i++) {
      const key = keys[(start + i) % n];
      const until = keyCooldown.get(slot(key, model)) || 0;
      if (until <= now) ready.push(key);
      else cooling.push(key);
    }
    // Healthy keys first in round-robin order. Cooling keys still go last, so a
    // request can still succeed when every key is near its limit.
    for (const key of [...ready, ...cooling]) {
      try {
        const out = await callGroq(key, model, messages, maxTokens, temperature);
        keyCursor = (keys.indexOf(key) + 1) % n;
        if (out.cooldownMs > 0) coolDown(key, model, out.cooldownMs);
        else keyCooldown.delete(slot(key, model));
        return out.content;
      } catch (err) {
        if (err instanceof GroqBusyError) {
          coolDown(key, model, err.retryAfterMs || KEY_COOLDOWN_MS);
          lastError = err.message || 'rate limit';
          continue; // next key
        }
        if (err instanceof GroqKeyError) {
          for (const m of MODELS) coolDown(key, m, KEY_DEAD_MS);
          lastError = err.message || 'key rejected';
          continue; // next key
        }
        if (err instanceof GroqModelError) {
          lastError = err.message || `model ${model} failed`;
          break; // same error for every key: try the next model
        }
        lastError = err instanceof Error ? err.message : String(err);
        // Network or Groq server error: try the next key, then the next model.
      }
    }
  }
  throw new Error(lastError || 'AI service is busy. Please try again.');
}

async function authUser(token: string) {
  if (!token) return null;
  try {
    const res = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      headers: { apikey: SUPABASE_ANON, Authorization: `Bearer ${token}` },
    });
    if (!res.ok) return null;
    const user = await res.json();
    return user && user.id ? user : null;
  } catch {
    return null;
  }
}

async function rpc(name: string, token: string, args: Record<string, unknown> = {}) {
  try {
    const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${name}`, {
      method: 'POST',
      headers: {
        apikey: SUPABASE_ANON,
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(args),
    });
    const text = await res.text();
    let data: any = null;
    try { data = JSON.parse(text); } catch { data = null; }
    if (!res.ok) {
      const msg = (data && (data.message || data.hint || data.details)) || text || `HTTP ${res.status}`;
      if (res.status === 404 || /could not find the function|schema cache|PGRST202/i.test(msg)) {
        return { ok: false, error: 'unavailable', message: msg };
      }
      return { ok: false, error: 'server', message: msg };
    }
    return data && typeof data === 'object' ? data : { ok: false, error: 'server' };
  } catch (err) {
    return { ok: false, error: 'network', message: err instanceof Error ? err.message : String(err) };
  }
}

const clean = (v: unknown, max = 300) => String(v ?? '').replace(/\s+/g, ' ').trim().slice(0, max);
const cleanMulti = (v: unknown, max = 1800) => String(v ?? '').replace(/[ \t]+/g, ' ').replace(/\n{3,}/g, '\n\n').trim().slice(0, max);

const ALLOWED_TYPES = new Set([
  'summary', 'experience', 'education', 'projects', 'skills', 'certifications',
  'languages', 'awards', 'custom', 'interests', 'personal', 'references',
  'declaration', 'publications', 'memberships', 'training', 'volunteering',
]);

const TITLES: Record<string, { en: string; bn: string }> = {
  summary: { en: 'Professional Summary', bn: 'পেশাগত সারসংক্ষেপ' },
  experience: { en: 'Work Experience', bn: 'কর্ম অভিজ্ঞতা' },
  education: { en: 'Education', bn: 'শিক্ষাগত যোগ্যতা' },
  projects: { en: 'Projects', bn: 'প্রজেক্ট' },
  skills: { en: 'Skills', bn: 'দক্ষতা' },
  certifications: { en: 'Certifications', bn: 'সার্টিফিকেট' },
  languages: { en: 'Languages', bn: 'ভাষা' },
  awards: { en: 'Awards', bn: 'পুরস্কার ও অর্জন' },
  custom: { en: 'Additional Information', bn: 'অতিরিক্ত তথ্য' },
  interests: { en: 'Interests', bn: 'আগ্রহ' },
  personal: { en: 'Personal Details', bn: 'ব্যক্তিগত তথ্য' },
  references: { en: 'References', bn: 'রেফারেন্স' },
  declaration: { en: 'Declaration', bn: 'ঘোষণা' },
  publications: { en: 'Publications', bn: 'প্রকাশনা' },
  memberships: { en: 'Memberships', bn: 'সদস্যপদ' },
  training: { en: 'Training', bn: 'প্রশিক্ষণ' },
  volunteering: { en: 'Volunteering', bn: 'স্বেচ্ছাসেবা' },
};

function itemFields(type: string, item: any) {
  const src = item && typeof item === 'object' ? item : {};
  const base = {
    title: clean(src.title || src.name || src.degree || src.role || src.institution || src.organization, 160),
    subtitle: clean(src.subtitle || src.company || src.institute || src.organization || src.issuer || src.level, 160),
    meta: clean(src.meta || src.date || src.period || src.duration || src.location || '', 120),
    description: cleanMulti(src.description || src.details || src.summary || src.note || '', 900),
  };
  if (type === 'skills') {
    const val = clean(src.title || src.name || src.skill || (typeof item === 'string' ? item : ''), 80);
    return { title: val, subtitle: '', meta: clean(src.meta || src.level || '', 40), description: '' };
  }
  if (type === 'languages') {
    const val = clean(src.title || src.name || src.language || '', 80);
    return { title: val, subtitle: clean(src.subtitle || src.level || src.proficiency || '', 80), meta: '', description: '' };
  }
  if (type === 'summary' || type === 'declaration') {
    return { title: '', subtitle: '', meta: '', description: cleanMulti(src.description || src.content || src.text || (typeof item === 'string' ? item : ''), 1500) };
  }
  if (type === 'personal') {
    return {
      title: clean(src.title || src.label || src.name || '', 80),
      subtitle: '',
      meta: '',
      description: cleanMulti(src.description || src.value || src.content || '', 200),
    };
  }
  if (type === 'custom') {
    return {
      title: clean(src.title || src.heading || src.name || '', 120),
      subtitle: clean(src.subtitle || '', 120),
      meta: clean(src.meta || src.date || '', 80),
      description: cleanMulti(src.description || src.details || src.content || src.text || '', 900),
    };
  }
  return base;
}

function normalizeCv(raw: any, answers: Record<string, string>, fallbackLang: string) {
  const src = raw && typeof raw === 'object' ? raw : {};
  const lang: 'bn' | 'en' = src.lang === 'bn' || src.lang === 'en' ? src.lang : (fallbackLang === 'en' ? 'en' : 'bn');
  const p = src.personal && typeof src.personal === 'object' ? src.personal : {};
  const personal = {
    fullName: clean(p.fullName || p.name || answers.fullName, 100),
    title: clean(p.title || p.headline || answers.title, 120),
    email: clean(p.email || answers.email, 120),
    phone: clean(p.phone || answers.phone, 60),
    location: clean(p.location || p.address || answers.location, 120),
    linkedin: clean(p.linkedin || '', 160),
    github: clean(p.github || '', 160),
    website: clean(p.website || p.portfolio || '', 160),
  };

  const sections: any[] = [];
  const seen = new Set<string>();
  const sourceSections = Array.isArray(src.sections) ? src.sections : [];
  for (const s of sourceSections) {
    if (!s || typeof s !== 'object') continue;
    let type = clean(s.type, 24).toLowerCase().replace(/[\s-]+/g, '_');
    if (type === 'skill') type = 'skills';
    if (type === 'work' || type === 'employment') type = 'experience';
    if (!ALLOWED_TYPES.has(type) || seen.has(type)) continue;
    const rawItems = Array.isArray(s.items) ? s.items : [];
    let items = rawItems.slice(0, 8).map((it: any) => itemFields(type, it))
      .filter((it: any) => it.title || it.subtitle || it.meta || it.description);
    if ((type === 'summary' || type === 'declaration') && !items.length && (s.content || s.description)) {
      items = [itemFields(type, { description: s.content || s.description })];
    }
    if (!items.length) continue;
    seen.add(type);
    const title = clean(s.title || TITLES[type]?.[lang] || TITLES[type]?.en || type, 80);
    const column = s.column === 'sidebar' || s.column === 'main' ? s.column : null;
    sections.push({ type, title, column, items });
  }

  // Guarantee the basics a CV needs.
  if (!seen.has('summary') && cleanMulti(src.summary, 900)) {
    sections.unshift({
      type: 'summary',
      title: TITLES.summary[lang],
      column: 'main',
      items: [itemFields('summary', { description: src.summary })],
    });
  }
  if (!sections.length) {
    sections.push({
      type: 'summary',
      title: TITLES.summary[lang],
      column: 'main',
      items: [itemFields('summary', { description: answers.experience || answers.title || '' })],
    });
  }
  if (!seen.has('skills') && clean(answers.skills, 500)) {
    const list = String(answers.skills).split(/[,;،\n]+/).map((x) => clean(x, 60)).filter(Boolean).slice(0, 10);
    sections.push({
      type: 'skills',
      title: TITLES.skills[lang],
      column: 'sidebar',
      items: list.map((x) => itemFields('skills', { title: x })),
    });
  }
  return { lang, personal, sections };
}

function parseJsonLoose(text: string) {
  let t = text.trim();
  t = t.replace(/^```(?:json)?\s*/i, '').replace(/```\s*$/i, '').trim();
  const first = t.indexOf('{');
  const last = t.lastIndexOf('}');
  if (first >= 0 && last > first) t = t.slice(first, last + 1);
  return JSON.parse(t);
}

const SYSTEM_PROMPT = `You are CVNova's expert CV writer.
Turn the user's interview answers into ONE complete, professional, ATS-friendly CV.

Output rules:
- Reply with ONLY valid JSON. No markdown, no code fences, no notes.
- JSON shape:
{
  "lang": "bn" or "en",
  "personal": { "fullName": "", "title": "", "email": "", "phone": "", "location": "", "linkedin": "", "github": "", "website": "" },
  "sections": [
    { "type": "summary", "title": "", "column": "main", "items": [ { "title": "", "subtitle": "", "meta": "", "description": "" } ] },
    { "type": "experience", "title": "", "column": "main", "items": [ { "title": "Job title", "subtitle": "Company", "meta": "Month Year - Month Year", "description": "2-4 achievement bullets" } ] },
    { "type": "education", "title": "", "column": "main", "items": [ { "title": "Degree", "subtitle": "Institution", "meta": "Year", "description": "" } ] },
    { "type": "skills", "title": "", "column": "sidebar", "items": [ { "title": "Skill name", "subtitle": "", "meta": "", "description": "" } ] }
  ]
}
- Allowed section types: summary, experience, education, projects, skills, certifications, languages, awards, custom, interests, personal, references, declaration, publications, memberships, training, volunteering.
- Allowed column values: "main" or "sidebar". Put skills, languages, certifications, interests and personal details in "sidebar"; summary, experience, education, projects, awards and custom in "main".
- lang: use "bn" and write ALL CV text in natural Bangla if the user mostly wrote Bangla or chose Bangla. Use "en" and write all CV text in English if the user wrote English or chose English.
- Keep proper names, company names, institution names, emails, phone numbers and technical skill names in their original form.
- If a section has no information from the user, leave it out. Do not invent fake companies, degrees, dates or certificates.
- You may expand short user notes into strong professional wording, but keep every fact truthful.
- Summary: 2-4 sentences. Experience description: 2-4 short lines with action verbs and results. Use "\\n" between lines.
- Include summary, education and skills sections when the user gave enough related information.
- Title text for each section must be in the CV language.`;

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return json({ ok: false, error: 'method_not_allowed' }, 405);

  try {
    const auth = req.headers.get('Authorization') || '';
    const token = auth.toLowerCase().startsWith('bearer ') ? auth.slice(7).trim() : '';
    const user = await authUser(token);
    if (!user) return json({ ok: false, error: 'not_signed_in' }, 401);

    const rawBody = await req.text();
    if (rawBody.length > 96000) return json({ ok: false, error: 'too_large' }, 413);
    let body: any = {};
    try { body = JSON.parse(rawBody || '{}'); } catch { return json({ ok: false, error: 'bad_request' }, 400); }

    const action = body.action === 'polish' ? 'polish' : 'generate';

    // 1) Check account status before spending AI tokens.
    const status = await rpc('get_my_ai_cv_status', token);
    if (!status || status.ok === false) {
      if (status && status.error === 'unavailable') {
        return json({ ok: false, error: 'unavailable', message: 'Run supabase/ai-cv.sql in Supabase SQL Editor first.' }, 503);
      }
      return json({ ok: false, error: 'server', message: (status && status.message) || 'Could not check your account.' }, 500);
    }
    if (status.authenticated === false) return json({ ok: false, error: 'not_signed_in' }, 401);
    if (status.status === 'blocked') {
      return json({ ok: false, error: 'blocked', reason: status.reason || '', blocked_until: status.blocked_until || null }, 403);
    }
    if (status.status === 'restricted') {
      return json({ ok: false, error: 'restricted', reason: status.reason || '' }, 403);
    }

    // 2) AI helper: rewrite one messy answer in clean words. No CV count is used.
    if (action === 'polish') {
      const text = cleanMulti(body.text, 1600);
      if (!text) return json({ ok: false, error: 'bad_request', message: 'Write something first.' }, 400);
      const lang = body.lang === 'en' ? 'en' : 'bn';
      const messages = [
        {
          role: 'system',
          content: `You are CVNova's writing helper. Rewrite the user's note as clean, short, professional CV wording in ${lang === 'en' ? 'English' : 'natural Bangla'}. Keep every fact, name, number, date and skill. Do not add new facts. Reply with only the rewritten text. No quotes, no markdown, no notes.`,
        },
        { role: 'user', content: text },
      ];
      try {
        const fixed = await askGroq(messages, 700, 0.3);
        return json({ ok: true, text: fixed.slice(0, 1800) });
      } catch (err) {
        return json({ ok: false, error: 'ai_failed', message: err instanceof Error ? err.message : 'AI could not fix the text.' }, 502);
      }
    }

    if (!status.can_create) {
      return json({ ok: false, error: 'ai_limit', status, message: 'Free plan allows 1 AI CV. Upgrade to Premium for unlimited AI CVs.' }, 403);
    }

    const answersIn = body.answers && typeof body.answers === 'object' ? body.answers : {};
    const answers: Record<string, string> = {};
    for (const k of ['fullName', 'title', 'phone', 'email', 'location', 'experience', 'education', 'skills', 'extras']) {
      answers[k] = clean(k === 'experience' || k === 'education' || k === 'skills' || k === 'extras' ? answersIn[k] : answersIn[k], k === 'experience' || k === 'education' || k === 'extras' ? 1800 : 180);
    }
    if (!answers.fullName) return json({ ok: false, error: 'bad_request', message: 'Full name is required.' }, 400);
    if (!answers.email && user.email) answers.email = clean(user.email, 120);

    const lang = body.lang === 'en' ? 'en' : 'bn';
    const transcript = Array.isArray(body.transcript) ? body.transcript.slice(-16) : [];
    const transcriptText = transcript
      .filter((m: any) => m && (m.role === 'user' || m.role === 'assistant') && typeof m.content === 'string')
      .map((m: any) => `${m.role === 'user' ? 'User' : 'Interviewer'}: ${cleanMulti(m.content, 500)}`)
      .join('\n');

    const userPrompt = `Create the CV from these interview answers.
Preferred CV language: ${lang === 'bn' ? 'Bangla (bn)' : 'English (en)'}

Candidate answers:
- Full name: ${answers.fullName || '(not given)'}
- Target job title / profession: ${answers.title || '(not given)'}
- Phone: ${answers.phone || '(not given)'}
- Email: ${answers.email || '(not given)'}
- Location: ${answers.location || '(not given)'}
- Work experience: ${answers.experience || '(not given)'}
- Education: ${answers.education || '(not given)'}
- Skills: ${answers.skills || '(not given)'}
- Extras (projects, certifications, languages, achievements, hobbies): ${answers.extras || '(not given)'}

${transcriptText ? `Interview transcript:\n${transcriptText}\n` : ''}
Write a strong, complete one-page CV. Return ONLY the JSON object.`;

    const messages = [
      { role: 'system', content: SYSTEM_PROMPT },
      { role: 'user', content: userPrompt },
    ];

    let parsed: any = null;
    let lastErr = '';
    for (let attempt = 0; attempt < 2 && !parsed; attempt++) {
      try {
        const content = await askGroq(
          attempt === 0
            ? messages
            : [...messages, { role: 'user', content: 'Return ONLY valid JSON now. No markdown. No explanation.' }],
          attempt === 0 ? 2800 : 2400,
          attempt === 0 ? 0.35 : 0.15,
        );
        parsed = parseJsonLoose(content);
      } catch (err) {
        lastErr = err instanceof Error ? err.message : String(err);
      }
    }
    if (!parsed) {
      return json({ ok: false, error: 'ai_failed', message: lastErr || 'AI could not create the CV. Please try again.' }, 502);
    }

    const cv = normalizeCv(parsed, answers, lang);
    if (!cv.personal.fullName || !cv.sections.length) {
      return json({ ok: false, error: 'ai_failed', message: 'AI returned an incomplete CV. Please try again.' }, 502);
    }

    // 2) Save the allowance only after a successful CV is ready.
    const consume = await rpc('consume_ai_cv', token);
    if (!consume || consume.ok === false) {
      const code = (consume && consume.error) || 'server';
      if (code === 'ai_limit') {
        return json({ ok: false, error: 'ai_limit', message: 'Free plan allows 1 AI CV. Upgrade to Premium for unlimited AI CVs.' }, 403);
      }
      if (code === 'blocked' || code === 'restricted') return json({ ok: false, error: code, reason: consume.reason || '' }, 403);
      if (code === 'unavailable') {
        return json({ ok: false, error: 'unavailable', message: 'Run supabase/ai-cv.sql in Supabase SQL Editor first.' }, 503);
      }
      return json({ ok: false, error: 'server', message: (consume && consume.message) || 'Could not save your AI CV usage.' }, 500);
    }

    return json({ ok: true, cv, usage: consume });
  } catch (err) {
    return json({ ok: false, error: 'server', message: err instanceof Error ? err.message : 'Unexpected error.' }, 500);
  }
});
