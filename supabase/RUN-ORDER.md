# Supabase — what to run, in this order

Open **Supabase Dashboard → SQL Editor → New query**. Paste one whole file, click
**Run**, then do the next file. Every file is safe to run again.

Project: `nrgqfyetkixqfssyrazq`

## 1. For the whole site (run once)

| # | File | What it sets up |
|---|------|-----------------|
| 1 | `supabase/setup.sql` | Everything in one file: users, access, CV download requests, letters, prices, CV gallery, visitor traffic, premium packages, one-time download tokens. |
| 2 | `supabase/users.sql` | Public `users` table and the triggers that copy each new account. (`setup.sql` already has it — run only if the Accounts tab is empty.) |
| 3 | `supabase/login-records.sql` | Login method and last login time for the Logins tab. |
| 4 | `supabase/admin-panel.sql` | Admin access tables and the first admin RPCs. |
| 5 | `supabase/admin-fix.sql` | Puts the real owner email in `admin_users`. |
| 6 | `supabase/admin-complete.sql` | Delete a request, delete a gallery CV, add/remove admins, activity logs list. |
| 7 | `supabase/cv-gallery.sql` | Saves every CV made on the site (CV Gallery tab). |
| 8 | `supabase/admin-pro.sql` | Visitor IPs, traffic charts (7–365 days) and gallery photo thumbnails. |
| 9 | `supabase/visitor-limits.sql` | Stops visit spam and deletes visits older than 365 days. |
| 10 | `supabase/free-items.sql` | Per-item free access (CV, paid templates, appointment letter, application letter). |
| 11 | `supabase/letters.sql` | Appointment and application letters with their prices. |
| 12 | `supabase/template-prices-200.sql` | Prices for the original 200 CV templates. |
| 13 | `supabase/template-prices-1200.sql` | Prices for the 1,000 Bangladeshi CV templates. |
| 14 | `supabase/paid-download-tokens.sql` | One-time clean PDF tokens for paid downloads. |
| 15 | `supabase/v2-upgrade.sql` | Premium packages (7 days / 30 days / 12 months) and free CV credits. |

Files 2–15 are already inside `setup.sql`. If you started from a fresh project,
run `setup.sql` and skip straight to step 2 below.

## 2. New admin features (run these now)

| # | File | What it sets up |
|---|------|-----------------|
| 16 | `supabase/photo-vault.sql` | Private storage bucket `cv-photos`, its access rules, the `cv_photo_vault` table and three functions: save, admin list, admin delete. Turns on the **Photo vault** tab. |
| 17 | `supabase/log-cleanup.sql` | `admin_delete_log(id)` and `admin_clear_logs()`. Turns on the **Delete** button and **Clear all logs** in the **Activity logs** tab. |
| 18 | `supabase/admin-cleanup.sql` | `admin_delete_user`, `admin_clear_users`, `admin_delete_visit`, `admin_clear_visits`, `admin_delete_log`, `admin_clear_logs`. Turns on **Delete** on each row and **Delete all** / **Clear all logs** in the **Users**, **Logins**, **Accounts**, **Traffic** and **Activity logs** tabs. Run it again if Clear all logs says "DELETE requires a WHERE clause". |

## 3. Photo vault permission fix

If Admin panel -> Photo vault shows **“permission denied for function is_admin”**
when you open or download a photo, run one more file:

| # | File | What it fixes |
|---|------|----------------|
| 18 | `supabase/photo-vault-fix.sql` | Gives `authenticated` EXECUTE on `public.is_admin()` and re-creates the vault read/delete policies. |

This can happen after `setup.sql` or `admin-panel.sql` is run again, because
those files remove the helper permission. Both files now keep the grant, and
the fix file is safe to run again any time.

## 4. AI CV Maker

Run this SQL file once, then deploy the Edge Function:

| # | File | What it adds |
|---|------|----------------|
| 19 | `supabase/ai-cv.sql` | `ai_cv_used` column, `get_my_ai_cv_status()`, `consume_ai_cv()` and `admin_ai_cv_usage()`. Free plan = 1 AI CV, premium/admin = unlimited. |

The CV is built in the browser by `js/cv-autobuild.js` (no AI call), so
`Create CV` works even without the Edge Function. The free-plan count is
saved by `consume_ai_cv()` when `Create CV` is clicked.

Edge Function (Supabase Dashboard → Edge Functions → Deploy new function).
It is needed for the **✦ AI** button in the answer box (action `polish`):

| Name | File | Secrets |
|------|------|---------|
| `cv-ai` | `supabase/functions/cv-ai/index.ts` | `GROQ_KEY_1`..`GROQ_KEY_7` (optional `GROQ_API_KEY`, `GROQ_MODEL`) |

Key rotation: the function uses the 7 Groq keys in round-robin order. If one
key hits its rate limit (HTTP 429) or is rejected (401/403), it is put on a
short cooldown and the next key is used automatically. Keys that have no
requests or tokens left are also moved behind the healthy keys.

Groq rate limits apply per organization, not per key. Keys from different Groq
accounts give extra quota. Keys in the same account share one limit, so
rotation cannot add quota there.

Default models: `openai/gpt-oss-120b`, then `openai/gpt-oss-20b` and
`qwen/qwen3.8-27b` as fallbacks. `llama-3.1-8b-instant` is not used because
Groq shut it down on 16 Aug 2026.

Enable JWT verification for `cv-ai` (the function also verifies the user
token itself). Free-plan AI PDFs carry the CVNova watermark; Premium and
admin users get a clean PDF through the normal download token flow.

If the Edge Function returns `401` for signed-in users right after deploy,
turn **Verify JWT** off for `cv-ai` and try again. The function still checks
the user token itself, so it stays protected.

To check the deployment, open `ai-cv`, sign in and generate one CV. A missing
function shows `Requested function was not found` in the browser network tab.

## 5. Check it worked

1. Open the admin panel and click **↻ Refresh**.
2. **Photo vault** must show “No photos yet.” instead of “not set up”.
3. Upload one photo in the CV builder, then open **Photo vault** → **Download**.
4. Open **Activity logs** → **Delete** one row → **Clear all logs**.
5. Sign out, then open the bucket file URL directly. It must return
   `403` / `Bucket not found` — not the photo.

## Notes

- `photo-vault.sql` needs the helpers from `setup.sql` (`public.is_admin()`), so
  always run `setup.sql` first.
- The bucket is private (`public = false`). Visitors may upload one photo; only
  admins may list, download or delete files.
- Storage free limit is 1 GB on the free plan. Each real-size photo is usually
  0.5–4 MB, so about 250–300 photos fit.
