#!/bin/bash

# Catodon 26.12.0 adds its own "note_draft" table (id, userId, updatedAt,
# data). Misskey 2025.7 and later already have a "note_draft" table with a
# different layout (one column per field, plus scheduledAt), inherited by the
# instances migrated from Misskey. TypeORM creates the table without any
# guard, so the migration would stop with "relation note_draft already
# exists". Catodon does not read those rows, so keep them under another name
# instead of dropping them, and let the migration create its own table.
# Catodon 26.12.1 does the same rename in the migration itself; doing it here
# first also covers a retry where a previous attempt already left a
# note_draft_misskey table behind.
ynh_catodon_rename_legacy_note_draft() {
    ynh_psql_db_shell <<'SQL'
DO $$
BEGIN
    IF to_regclass('public.note_draft') IS NOT NULL
       AND NOT EXISTS (
           SELECT 1 FROM information_schema.columns
           WHERE table_schema = 'public'
             AND table_name = 'note_draft'
             AND column_name = 'data'
       )
    THEN
        IF to_regclass('public.note_draft_misskey') IS NULL THEN
            ALTER TABLE "note_draft" RENAME TO "note_draft_misskey";
        ELSE
            -- A previous attempt already kept a copy of the old table.
            DROP TABLE "note_draft";
        END IF;
    END IF;
END
$$;
SQL
}
