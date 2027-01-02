-- CVNova: remove redundant permissive SELECT policies and index FK columns.
-- This migration preserves the existing public-read and academy-admin access model.

create index if not exists cms_pages_updated_by_idx
  on public.cms_pages (updated_by);

create index if not exists site_settings_updated_by_idx
  on public.site_settings (updated_by);

-- The previous ALL policies also applied to SELECT, overlapping the dedicated
-- public-read policies. Keep admin write permissions but let the SELECT
-- policies below remain the single read path.
drop policy if exists "Academy admins manage CMS pages" on public.cms_pages;

create policy "Academy admins insert CMS pages"
  on public.cms_pages
  for insert
  to authenticated
  with check (
    exists (
      select 1
      from public.academy_admins a
      where a.user_id = (select auth.uid())
        and a.role in ('admin', 'editor')
    )
  );

create policy "Academy admins update CMS pages"
  on public.cms_pages
  for update
  to authenticated
  using (
    exists (
      select 1
      from public.academy_admins a
      where a.user_id = (select auth.uid())
        and a.role in ('admin', 'editor')
    )
  )
  with check (
    exists (
      select 1
      from public.academy_admins a
      where a.user_id = (select auth.uid())
        and a.role in ('admin', 'editor')
    )
  );

create policy "Academy admins delete CMS pages"
  on public.cms_pages
  for delete
  to authenticated
  using (
    exists (
      select 1
      from public.academy_admins a
      where a.user_id = (select auth.uid())
        and a.role in ('admin', 'editor')
    )
  );

drop policy if exists "Academy admins update site settings" on public.site_settings;

create policy "Academy admins insert site settings"
  on public.site_settings
  for insert
  to authenticated
  with check (
    exists (
      select 1
      from public.academy_admins a
      where a.user_id = (select auth.uid())
        and a.role in ('admin', 'editor')
    )
  );

create policy "Academy admins update site settings"
  on public.site_settings
  for update
  to authenticated
  using (
    exists (
      select 1
      from public.academy_admins a
      where a.user_id = (select auth.uid())
        and a.role in ('admin', 'editor')
    )
  )
  with check (
    exists (
      select 1
      from public.academy_admins a
      where a.user_id = (select auth.uid())
        and a.role in ('admin', 'editor')
    )
  );

create policy "Academy admins delete site settings"
  on public.site_settings
  for delete
  to authenticated
  using (
    exists (
      select 1
      from public.academy_admins a
      where a.user_id = (select auth.uid())
        and a.role in ('admin', 'editor')
    )
  );
