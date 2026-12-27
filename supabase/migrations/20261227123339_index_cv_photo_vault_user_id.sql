-- Support admin lookups and deletion by the referencing user.
CREATE INDEX IF NOT EXISTS cv_photo_vault_user_id_idx
  ON public.cv_photo_vault (user_id);
