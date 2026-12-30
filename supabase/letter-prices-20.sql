-- ============================================================
-- CVNova — All letters cost a flat ৳20 (no service charge)
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent).
--   • Appointment letters: fixed ৳20 total, admin approval needed.
--   • Application letters: fixed ৳20 total, auto-approved.
-- The amount is always calculated on the server; the browser never sends it.
-- ============================================================

update public.letter_prices set price = 20, updated_at = now() where price <> 20;

create or replace function public.request_letter_download(
  p_resume_name text,
  p_template_name text default null,
  p_template_id text default null,
  p_bkash_trx text default null,
  p_bkash_from text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  v_email text;
  v_name text;
  req public.download_requests;
  tpl public.letter_prices;
  v_resume text := left(coalesce(nullif(trim(p_resume_name), ''), 'Letter'), 120);
  v_tname text := left(coalesce(nullif(trim(p_template_name), ''), ''), 80);
  v_trx text := upper(regexp_replace(coalesce(p_bkash_trx, ''), '\s+', '', 'g'));
  v_from text := left(nullif(regexp_replace(coalesce(p_bkash_from, ''), '\s+', '', 'g'), ''), 20);
  v_price int;
  v_recent int := 0;
  v_auto boolean := false;
  v_free boolean := false;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);
  v_free := coalesce(rec.free_access, false) or public.is_admin();

  if rec.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'blocked', 'status', 'blocked',
      'blocked_until', rec.blocked_until, 'reason', rec.reason);
  end if;

  if rec.status = 'restricted' then
    return jsonb_build_object('ok', false, 'error', 'restricted', 'status', 'restricted', 'reason', rec.reason);
  end if;

  select * into tpl from public.letter_prices where template_id = coalesce(p_template_id, '');
  if tpl.template_id is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_template');
  end if;

  -- All letters: fixed ৳20 total, no service charge.
  -- Application letters are auto-approved; appointment letters need admin approval.
  v_auto := (tpl.kind = 'application');
  v_price := 20;

  if not v_free then
    v_free := coalesce((rec.free_items ->> case when v_auto then 'application' else 'appointment' end)::boolean, false);
  end if;

  if not v_free then
    if v_trx = '' then
      return jsonb_build_object('ok', false, 'error', 'payment_required');
    end if;
    if v_trx !~ '^[A-Z0-9]{6,30}$' then
      return jsonb_build_object('ok', false, 'error', 'invalid_trx');
    end if;

    -- Same TrxID can only be submitted once.
    if exists (select 1 from public.download_requests d where d.bkash_trx = v_trx) then
      return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
    end if;
  end if;

  -- Simple rate limit: max 6 requests per 15 minutes. Free downloads are not limited.
  if not v_free then
    select count(*) into v_recent
      from public.download_requests
     where user_id = v_uid and created_at > now() - interval '15 minutes';
    if v_recent >= 6 then
      return jsonb_build_object('ok', false, 'error', 'rate_limited');
    end if;
  end if;

  if v_free then
    v_price := 0;
  end if;

  begin
    if v_free then
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from,
         status, admin_note, decided_at, decided_by)
      values
        (v_uid, v_email, v_name, v_resume, v_tname, 0, nullif(v_trx, ''), v_from,
         'approved', 'Free access granted by admin', now(), 'admin-free')
      returning * into req;
    elseif v_auto then
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from,
         status, admin_note, decided_at, decided_by)
      values
        (v_uid, v_email, v_name, v_resume, v_tname, v_price, v_trx, v_from,
         'approved', 'Auto-approved — Application Letter', now(), 'auto')
      returning * into req;
    else
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from)
      values
        (v_uid, v_email, v_name, v_resume, v_tname, v_price, v_trx, v_from)
      returning * into req;
    end if;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
  end;

  if v_free then
    return jsonb_build_object('ok', true, 'id', req.id, 'status', 'approved', 'reused', false,
      'amount', 0, 'price', 0, 'service', 0, 'free', true, 'auto', true);
  end if;

  return jsonb_build_object('ok', true, 'id', req.id, 'status', req.status,
    'auto', v_auto, 'amount', v_price, 'price', v_price);
end;
$$;

revoke all on function public.request_letter_download(text, text, text, text, text) from public, anon;
grant execute on function public.request_letter_download(text, text, text, text, text) to authenticated;

notify pgrst, 'reload schema';

-- Check: all rows should show price 20.
select kind, count(*) as templates, min(price) as min_price, max(price) as max_price
from public.letter_prices
group by kind order by kind;
