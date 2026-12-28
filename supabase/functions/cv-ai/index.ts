// CVNova — AI writing helper Edge Function
// Deploy: Supabase Dashboard -> Edge Functions -> Deploy new function
//   name: cv-ai   (paste this file)
// Secrets: GROQ_KEY_1..GROQ_KEY_7 (and optionally GROQ_API_KEY, GROQ_MODEL)
//
// This function is the only place that spends AI keys, and it only does the
// writing work (body.action = "polish"): it rewrites one messy interview
// answer in clean words. It does not build CVs and does not use the free-plan
// AI CV count.
//
// CV creation, interview questions, design rendering and PDF export all run
// in plain browser functions (js/cv-autobuild.js, js/ai-cv.js, js/pdf-export.js),
// so creating a CV never spends AI keys. Any other action is rejected.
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
// own. After deploy, open ai-cv, sign in and press the AI button to test.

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

const cleanMulti = (v: unknown, max = 1800) => String(v ?? '').replace(/[ \t]+/g, ' ').replace(/\n{3,}/g, '\n\n').trim().slice(0, max);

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

    // AI is only used for writing help. CV creation happens in plain browser
    // functions, so every other action is rejected before any AI key is used.
    if (body.action !== 'polish') {
      return json({
        ok: false,
        error: 'unsupported_action',
        message: 'AI is only used for writing help. CVs are built without AI.',
      }, 400);
    }
    // Only long-text answers get AI writing help.
    const POLISH_FIELDS = new Set(['summary', 'duties', 'outcome', 'desc']);
    if (!POLISH_FIELDS.has(String(body.step || ''))) {
      return json({
        ok: false,
        error: 'unsupported_field',
        message: 'AI writing help is only for long answers.',
      }, 400);
    }

    // Check account status before spending AI tokens.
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

    // Rewrite one messy answer in clean words. No CV count is used.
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
  } catch (err) {
    return json({ ok: false, error: 'server', message: err instanceof Error ? err.message : 'Unexpected error.' }, 500);
  }
});
