-- ==========================================
-- MAGANGIN: BACKEND PUSH NOTIFICATIONS (FCM FID + EDGE FUNCTION)
-- ==========================================
-- Catatan integrasi & hasil audit:
-- 1. Database sudah memiliki trigger aplikasi:
--      - on_application_created_notification
--      - on_application_status_changed_notification
--    Migrasi ini TIDAK membuat trigger aplikasi baru agar tidak terjadi
--    notifikasi duplikat.
-- 2. Database sudah memiliki trigger pada public.documents:
--      - prevent_student_document_verification_changes
--    Migrasi ini tidak mengubah/menghapus trigger tersebut; trigger notifikasi
--    dokumen hanya berjalan AFTER UPDATE OF verification_status.
-- 3. Schema pg_net: extension dipasang di schema "extensions" sesuai standar
--    Supabase, dan internal namespace fungsi/antrean berada di schema "net"
--    (net.http_post, net.http_request_queue, net._http_response).
-- 4. Setiap RLS policy diperiksa satu per satu secara terpisah tanpa
--    menonaktifkan RLS.

BEGIN;

-- ==========================================
-- 1. EXTENSION UNTUK HTTP ASYNC DARI POSTGRES
-- ==========================================

CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;


-- ==========================================
-- 2. PASTIKAN TABEL DEVICE_TOKENS & NOTIFICATIONS KONSISTEN
-- ==========================================

CREATE TABLE IF NOT EXISTS public.device_tokens (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    installation_id TEXT NOT NULL UNIQUE,
    platform TEXT NOT NULL DEFAULT 'android',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_device_tokens_user_id
    ON public.device_tokens(user_id);

CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    application_id UUID REFERENCES public.applications(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Kolom tracking status pengiriman push, idempotensi, dan retry limit.
-- Tetap backward-compatible dengan AppNotification.fromJson di Flutter.
ALTER TABLE public.notifications
    ADD COLUMN IF NOT EXISTS push_status TEXT NOT NULL DEFAULT 'pending',
    ADD COLUMN IF NOT EXISTS push_error TEXT,
    ADD COLUMN IF NOT EXISTS push_attempted_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS push_sent_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS push_retry_count INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS push_request_id BIGINT;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conrelid = 'public.notifications'::regclass
          AND conname = 'notifications_push_status_check'
    ) THEN
        ALTER TABLE public.notifications
            ADD CONSTRAINT notifications_push_status_check
            CHECK (
                push_status IN (
                    'pending',
                    'processing',
                    'sent',
                    'partial',
                    'failed',
                    'no_device'
                )
            );
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conrelid = 'public.notifications'::regclass
          AND conname = 'notifications_push_retry_count_check'
    ) THEN
        ALTER TABLE public.notifications
            ADD CONSTRAINT notifications_push_retry_count_check
            CHECK (push_retry_count >= 0);
    END IF;
END
$$;

CREATE INDEX IF NOT EXISTS idx_notifications_user_created_at
    ON public.notifications(user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_notifications_push_tracking
    ON public.notifications(push_status, push_attempted_at)
    WHERE push_status IN ('pending', 'processing', 'failed');

-- Pastikan kolom opsional yang dibaca model Flutter tersedia bila belum ada.
ALTER TABLE public.profiles
    ADD COLUMN IF NOT EXISTS verification_note TEXT;

ALTER TABLE public.documents
    ADD COLUMN IF NOT EXISTS verification_status TEXT NOT NULL DEFAULT 'pending',
    ADD COLUMN IF NOT EXISTS verified_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS rejection_reason TEXT;


-- ==========================================
-- 3. ROW LEVEL SECURITY (PERIKSA TABEL, CMD, ROLE, USING, WITH CHECK)
-- ==========================================
-- Audit policy remote:
-- - device_tokens sudah memiliki 4 policy (SELECT, INSERT, UPDATE, DELETE)
--   dengan awalan "Users can ..." untuk baris milik pengguna sendiri.
-- - notifications sudah memiliki policy SELECT milik sendiri dan policy UPDATE
--   dengan WITH CHECK (auth.uid() = user_id AND is_read = true).
-- Karena policy Postgres bersifat PERMISSIVE (digabung dengan OR), migrasi ini
-- memeriksa tabel, perintah (cmd), role, serta aturan USING (qual) dan
-- WITH CHECK (with_check) sebelum membuat policy baru, agar tidak membuat
-- policy duplikat atau memperlonggar akses existing.

ALTER TABLE public.device_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    -- 3a. device_tokens: SELECT (own rows)
    IF NOT EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'device_tokens'
          AND permissive = 'PERMISSIVE'
          AND cmd IN ('SELECT', 'ALL')
          AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
          AND COALESCE(qual, '') ~* 'auth\.uid\s*\(\s*\)'
          AND COALESCE(qual, '') ~* '\yuser_id\y'
    ) THEN
        IF EXISTS (
            SELECT 1
            FROM pg_policies
            WHERE schemaname = 'public'
              AND tablename = 'device_tokens'
              AND permissive = 'PERMISSIVE'
              AND cmd IN ('SELECT', 'ALL')
              AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
        ) THEN
            RAISE NOTICE 'Policy SELECT pada public.device_tokens sudah ada dengan ekspresi berbeda; dilewati agar tidak menambah policy permisif.';
        ELSE
            CREATE POLICY "Users can view own device tokens"
                ON public.device_tokens
                FOR SELECT
                TO authenticated
                USING (auth.uid() = user_id);
        END IF;
    END IF;

    -- 3b. device_tokens: INSERT (own rows)
    IF NOT EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'device_tokens'
          AND permissive = 'PERMISSIVE'
          AND cmd IN ('INSERT', 'ALL')
          AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
          AND COALESCE(with_check, '') ~* 'auth\.uid\s*\(\s*\)'
          AND COALESCE(with_check, '') ~* '\yuser_id\y'
    ) THEN
        IF EXISTS (
            SELECT 1
            FROM pg_policies
            WHERE schemaname = 'public'
              AND tablename = 'device_tokens'
              AND permissive = 'PERMISSIVE'
              AND cmd IN ('INSERT', 'ALL')
              AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
        ) THEN
            RAISE NOTICE 'Policy INSERT pada public.device_tokens sudah ada dengan ekspresi berbeda; dilewati agar tidak menambah policy permisif.';
        ELSE
            CREATE POLICY "Users can insert own device tokens"
                ON public.device_tokens
                FOR INSERT
                TO authenticated
                WITH CHECK (auth.uid() = user_id);
        END IF;
    END IF;

    -- 3c. device_tokens: UPDATE (own rows)
    IF NOT EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'device_tokens'
          AND permissive = 'PERMISSIVE'
          AND cmd IN ('UPDATE', 'ALL')
          AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
          AND COALESCE(qual, '') ~* 'auth\.uid\s*\(\s*\)'
          AND COALESCE(qual, '') ~* '\yuser_id\y'
          AND (
              with_check IS NULL
              OR (
                  with_check ~* 'auth\.uid\s*\(\s*\)'
                  AND with_check ~* '\yuser_id\y'
              )
          )
    ) THEN
        IF EXISTS (
            SELECT 1
            FROM pg_policies
            WHERE schemaname = 'public'
              AND tablename = 'device_tokens'
              AND permissive = 'PERMISSIVE'
              AND cmd IN ('UPDATE', 'ALL')
              AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
        ) THEN
            RAISE NOTICE 'Policy UPDATE pada public.device_tokens sudah ada dengan ekspresi berbeda; dilewati agar tidak menambah policy permisif.';
        ELSE
            CREATE POLICY "Users can update own device tokens"
                ON public.device_tokens
                FOR UPDATE
                TO authenticated
                USING (auth.uid() = user_id)
                WITH CHECK (auth.uid() = user_id);
        END IF;
    END IF;

    -- 3d. device_tokens: DELETE (own rows)
    IF NOT EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'device_tokens'
          AND permissive = 'PERMISSIVE'
          AND cmd IN ('DELETE', 'ALL')
          AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
          AND COALESCE(qual, '') ~* 'auth\.uid\s*\(\s*\)'
          AND COALESCE(qual, '') ~* '\yuser_id\y'
    ) THEN
        IF EXISTS (
            SELECT 1
            FROM pg_policies
            WHERE schemaname = 'public'
              AND tablename = 'device_tokens'
              AND permissive = 'PERMISSIVE'
              AND cmd IN ('DELETE', 'ALL')
              AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
        ) THEN
            RAISE NOTICE 'Policy DELETE pada public.device_tokens sudah ada dengan ekspresi berbeda; dilewati agar tidak menambah policy permisif.';
        ELSE
            CREATE POLICY "Users can delete own device tokens"
                ON public.device_tokens
                FOR DELETE
                TO authenticated
                USING (auth.uid() = user_id);
        END IF;
    END IF;
END
$$;

DO $$
BEGIN
    -- 3e. notifications: SELECT (own rows)
    IF NOT EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'notifications'
          AND permissive = 'PERMISSIVE'
          AND cmd IN ('SELECT', 'ALL')
          AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
          AND COALESCE(qual, '') ~* 'auth\.uid\s*\(\s*\)'
          AND COALESCE(qual, '') ~* '\yuser_id\y'
    ) THEN
        IF EXISTS (
            SELECT 1
            FROM pg_policies
            WHERE schemaname = 'public'
              AND tablename = 'notifications'
              AND permissive = 'PERMISSIVE'
              AND cmd IN ('SELECT', 'ALL')
              AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
        ) THEN
            RAISE NOTICE 'Policy SELECT pada public.notifications sudah ada dengan ekspresi berbeda; dilewati agar tidak menambah policy permisif.';
        ELSE
            CREATE POLICY "Users can view own notifications"
                ON public.notifications
                FOR SELECT
                TO authenticated
                USING (auth.uid() = user_id);
        END IF;
    END IF;

    -- 3f. notifications: UPDATE (hanya milik sendiri dan is_read = true)
    IF NOT EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'notifications'
          AND permissive = 'PERMISSIVE'
          AND cmd IN ('UPDATE', 'ALL')
          AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
          AND COALESCE(qual, '') ~* 'auth\.uid\s*\(\s*\)'
          AND COALESCE(qual, '') ~* '\yuser_id\y'
          AND COALESCE(with_check, '') ~* 'auth\.uid\s*\(\s*\)'
          AND COALESCE(with_check, '') ~* '\yuser_id\y'
          AND COALESCE(with_check, '') ~* '\yis_read\y'
          AND COALESCE(with_check, '') !~* '\y(not\s+is_read|is_read\s*=\s*false)\y'
    ) THEN
        IF EXISTS (
            SELECT 1
            FROM pg_policies
            WHERE schemaname = 'public'
              AND tablename = 'notifications'
              AND permissive = 'PERMISSIVE'
              AND cmd IN ('UPDATE', 'ALL')
              AND ('authenticated'::name = ANY(roles) OR 'public'::name = ANY(roles))
        ) THEN
            RAISE NOTICE 'Policy UPDATE pada public.notifications sudah ada; dilewati agar tidak memperlonggar aturan is_read = true.';
        ELSE
            CREATE POLICY "Users can mark own notifications as read"
                ON public.notifications
                FOR UPDATE
                TO authenticated
                USING (auth.uid() = user_id)
                WITH CHECK (auth.uid() = user_id AND is_read = true);
        END IF;
    END IF;
END
$$;

-- Cabut seluruh privilege tabel & kolom (termasuk TRUNCATE, TRIGGER, REFERENCES)
-- dari anon dan authenticated, lalu berikan hanya hak akses minimum yang
-- dibutuhkan oleh repository Flutter. Hak akses service_role tidak diubah.
REVOKE ALL ON public.device_tokens FROM anon, authenticated;
GRANT SELECT, DELETE ON public.device_tokens TO authenticated;
GRANT INSERT (user_id, installation_id, platform, updated_at)
    ON public.device_tokens TO authenticated;
GRANT UPDATE (user_id, installation_id, platform, updated_at)
    ON public.device_tokens TO authenticated;

-- Mahasiswa hanya boleh membaca notifikasi miliknya dan memperbarui is_read.
-- Insert/delete/truncate/trigger/references tidak diberikan ke anon/authenticated.
REVOKE ALL ON public.notifications FROM anon, authenticated;
GRANT SELECT ON public.notifications TO authenticated;
GRANT UPDATE (is_read) ON public.notifications TO authenticated;


-- ==========================================
-- 4. FUNGSI ATOMIC CLAIM & RECOVERY UNTUK EDGE FUNCTION
-- ==========================================

CREATE OR REPLACE FUNCTION public.claim_notification_for_push(
    p_notification_id UUID,
    p_stale_after_seconds INTEGER DEFAULT 300,
    p_max_attempts INTEGER DEFAULT 3,
    p_allow_failed_retry BOOLEAN DEFAULT FALSE
)
RETURNS TABLE (
    id UUID,
    user_id UUID,
    title TEXT,
    body TEXT,
    application_id UUID,
    push_retry_count INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    UPDATE public.notifications AS n
    SET
        push_status = 'processing',
        push_attempted_at = NOW(),
        push_retry_count = n.push_retry_count + 1
    WHERE n.id = p_notification_id
      AND n.push_retry_count < GREATEST(p_max_attempts, 1)
      AND (
          n.push_status = 'pending'
          OR (
              n.push_status = 'processing'
              AND (
                  n.push_attempted_at IS NULL
                  OR n.push_attempted_at < NOW() - make_interval(secs => GREATEST(p_stale_after_seconds, 30))
              )
          )
          OR (
              p_allow_failed_retry
              AND n.push_status = 'failed'
          )
      )
    RETURNING
        n.id,
        n.user_id,
        n.title,
        n.body,
        n.application_id,
        n.push_retry_count;
END;
$$;

REVOKE ALL ON FUNCTION public.claim_notification_for_push(UUID, INTEGER, INTEGER, BOOLEAN)
    FROM PUBLIC, authenticated, anon;
GRANT EXECUTE ON FUNCTION public.claim_notification_for_push(UUID, INTEGER, INTEGER, BOOLEAN)
    TO service_role;


-- ==========================================
-- 5. WORKFLOW NOTIFIKASI OTOMATIS: VERIFIKASI PROFIL MAHASISWA
-- ==========================================
-- Relasi & kolom terverifikasi dari schema.sql & supabase_admin_repository.dart:
--   public.profiles(id, role, verification_status, verification_note)
-- Notifikasi lamaran tetap ditangani oleh trigger existing:
--   - on_application_created_notification
--   - on_application_status_changed_notification

CREATE OR REPLACE FUNCTION public.handle_profile_verification_notification()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_note TEXT;
    v_title TEXT;
    v_body TEXT;
BEGIN
    IF NEW.role <> 'student' THEN
        RETURN NEW;
    END IF;

    IF OLD.verification_status IS NOT DISTINCT FROM NEW.verification_status THEN
        RETURN NEW;
    END IF;

    IF NEW.verification_status NOT IN ('verified', 'rejected') THEN
        RETURN NEW;
    END IF;

    v_note := NULLIF(BTRIM(COALESCE(NEW.verification_note, '')), '');

    IF NEW.verification_status = 'verified' THEN
        v_title := 'Akun mahasiswa terverifikasi';
        v_body := 'Profil dan akun mahasiswa kamu telah diverifikasi. Kamu sekarang dapat melamar magang.';
    ELSE
        v_title := 'Verifikasi akun ditolak';
        v_body := 'Verifikasi akun mahasiswa kamu ditolak. Silakan periksa profil kamu.';
        IF v_note IS NOT NULL THEN
            v_body := v_body || ' Alasan: ' || LEFT(v_note, 200);
        END IF;
    END IF;

    BEGIN
        INSERT INTO public.notifications (
            user_id,
            title,
            body,
            application_id,
            push_status
        ) VALUES (
            NEW.id,
            v_title,
            v_body,
            NULL,
            'pending'
        );
    EXCEPTION WHEN OTHERS THEN
        RAISE WARNING 'Gagal menyimpan notifikasi verifikasi profil %: %', NEW.id, SQLERRM;
    END;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_profiles_student_verification_notification ON public.profiles;

CREATE TRIGGER trg_profiles_student_verification_notification
    AFTER UPDATE OF verification_status ON public.profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_profile_verification_notification();


-- ==========================================
-- 6. WORKFLOW NOTIFIKASI OTOMATIS: VERIFIKASI DOKUMEN MAHASISWA
-- ==========================================
-- Relasi & kolom terverifikasi dari schema.sql & supabase_document_repository.dart:
--   public.documents(id, profile_id, file_name, verification_status, verified_at, rejection_reason)
-- Catatan: trigger ini berjalan AFTER UPDATE OF verification_status dan
-- tidak mengganggu BEFORE trigger prevent_student_document_verification_changes.

CREATE OR REPLACE FUNCTION public.handle_document_verification_notification()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_reason TEXT;
    v_title TEXT;
    v_body TEXT;
    v_doc_name TEXT;
    v_is_student BOOLEAN;
BEGIN
    IF OLD.verification_status IS NOT DISTINCT FROM NEW.verification_status THEN
        RETURN NEW;
    END IF;

    IF NEW.verification_status NOT IN ('verified', 'rejected') THEN
        RETURN NEW;
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = NEW.profile_id
          AND p.role = 'student'
    )
    INTO v_is_student;

    IF NOT COALESCE(v_is_student, FALSE) THEN
        RETURN NEW;
    END IF;

    v_doc_name := COALESCE(NULLIF(BTRIM(NEW.file_name), ''), 'Dokumen');
    v_reason := NULLIF(BTRIM(COALESCE(NEW.rejection_reason, '')), '');

    IF NEW.verification_status = 'verified' THEN
        v_title := 'Aktivitas dokumen: Dokumen terverifikasi';
        v_body := 'Dokumen "' || v_doc_name || '" pada akun kamu telah diverifikasi.';
    ELSE
        v_title := 'Aktivitas dokumen: Dokumen ditolak';
        v_body := 'Dokumen "' || v_doc_name || '" pada akun kamu ditolak.';
        IF v_reason IS NOT NULL THEN
            v_body := v_body || ' Alasan: ' || LEFT(v_reason, 200);
        END IF;
    END IF;

    BEGIN
        INSERT INTO public.notifications (
            user_id,
            title,
            body,
            application_id,
            push_status
        ) VALUES (
            NEW.profile_id,
            v_title,
            v_body,
            NULL,
            'pending'
        );
    EXCEPTION WHEN OTHERS THEN
        RAISE WARNING 'Gagal menyimpan notifikasi verifikasi dokumen %: %', NEW.id, SQLERRM;
    END;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_documents_student_verification_notification ON public.documents;

CREATE TRIGGER trg_documents_student_verification_notification
    AFTER UPDATE OF verification_status ON public.documents
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_document_verification_notification();


-- ==========================================
-- 7. TRIGGER DISPATCH PUSH VIA PG_NET (NON-BLOCKING)
-- ==========================================
-- Hanya terpicu pada INSERT notification baru dengan push_status = 'pending'.
-- UPDATE is_read tidak memicu trigger ini.
-- Memerlukan Supabase Vault secret:
--   - magangin_push_webhook_secret (WAJIB, sama dengan PUSH_WEBHOOK_SECRET)
--   - magangin_push_function_url (OPSIONAL, default ke URL project Magangin)

CREATE OR REPLACE FUNCTION public.handle_notification_push_dispatch()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, net, extensions
AS $$
DECLARE
    v_function_url TEXT;
    v_webhook_secret TEXT;
    v_request_id BIGINT;
BEGIN
    IF COALESCE(NEW.push_status, 'pending') <> 'pending' THEN
        RETURN NEW;
    END IF;

    BEGIN
        SELECT decrypted_secret
        INTO v_webhook_secret
        FROM vault.decrypted_secrets
        WHERE name = 'magangin_push_webhook_secret'
        LIMIT 1;

        SELECT decrypted_secret
        INTO v_function_url
        FROM vault.decrypted_secrets
        WHERE name = 'magangin_push_function_url'
        LIMIT 1;
    EXCEPTION WHEN OTHERS THEN
        v_webhook_secret := NULL;
        v_function_url := NULL;
    END;

    v_function_url := COALESCE(
        NULLIF(BTRIM(v_function_url), ''),
        'https://ospwxhxtphavutyypgzz.supabase.co/functions/v1/send-push-notification'
    );

    IF v_webhook_secret IS NULL OR BTRIM(v_webhook_secret) = '' THEN
        UPDATE public.notifications
        SET push_status = 'failed',
            push_error = 'Vault secret magangin_push_webhook_secret belum dikonfigurasi.',
            push_attempted_at = NOW()
        WHERE id = NEW.id;
        RETURN NEW;
    END IF;

    BEGIN
        SELECT net.http_post(
            url := v_function_url,
            headers := jsonb_build_object(
                'Content-Type', 'application/json',
                'x-webhook-secret', v_webhook_secret
            ),
            body := jsonb_build_object(
                'type', 'INSERT',
                'table', 'notifications',
                'schema', 'public',
                'record', jsonb_build_object(
                    'id', NEW.id,
                    'user_id', NEW.user_id,
                    'title', NEW.title,
                    'body', NEW.body,
                    'application_id', NEW.application_id,
                    'is_read', NEW.is_read,
                    'push_status', NEW.push_status,
                    'created_at', NEW.created_at
                ),
                'old_record', NULL
            ),
            timeout_milliseconds := 5000
        )
        INTO v_request_id;

        UPDATE public.notifications
        SET push_request_id = v_request_id
        WHERE id = NEW.id;
    EXCEPTION WHEN OTHERS THEN
        -- Notification record tetap tersimpan meskipun dispatch pg_net gagal.
        UPDATE public.notifications
        SET push_status = 'failed',
            push_error = LEFT('pg_net dispatch error: ' || SQLERRM, 500),
            push_attempted_at = NOW()
        WHERE id = NEW.id;
    END;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notifications_dispatch_push ON public.notifications;

CREATE TRIGGER trg_notifications_dispatch_push
    AFTER INSERT ON public.notifications
    FOR EACH ROW
    WHEN (NEW.push_status = 'pending')
    EXECUTE FUNCTION public.handle_notification_push_dispatch();

COMMIT;
