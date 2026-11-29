
BEGIN;

-- ==========================================
-- 1. TAMBAHKAN REFERENSI DOKUMEN LAMARAN
-- ==========================================

ALTER TABLE public.applications
ADD COLUMN IF NOT EXISTS cv_document_id UUID
REFERENCES public.documents(id) ON DELETE SET NULL;

ALTER TABLE public.applications
ADD COLUMN IF NOT EXISTS khs_document_id UUID
REFERENCES public.documents(id) ON DELETE SET NULL;


-- ==========================================
-- 2. INDEX REFERENSI DOKUMEN
-- ==========================================

CREATE INDEX IF NOT EXISTS
idx_applications_cv_document_id
ON public.applications(cv_document_id);

CREATE INDEX IF NOT EXISTS
idx_applications_khs_document_id
ON public.applications(khs_document_id);


-- ==========================================
-- 3. TABEL RIWAYAT STATUS LAMARAN
-- ==========================================

CREATE TABLE IF NOT EXISTS public.application_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    application_id UUID NOT NULL
        REFERENCES public.applications(id)
        ON DELETE CASCADE,

    status TEXT NOT NULL CHECK (
        status IN (
            'submitted',
            'reviewing',
            'interview',
            'accepted',
            'rejected',
            'withdrawn'
        )
    ),

    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- ==========================================
-- 4. INDEX RIWAYAT STATUS
-- ==========================================

CREATE INDEX IF NOT EXISTS
idx_application_status_history_application_id
ON public.application_status_history(application_id);


-- ==========================================
-- 5. AKTIFKAN ROW LEVEL SECURITY
-- ==========================================

ALTER TABLE public.application_status_history
ENABLE ROW LEVEL SECURITY;


-- ==========================================
-- 6. HAK AKSES MAHASISWA
-- ==========================================

GRANT SELECT, INSERT
ON public.application_status_history
TO authenticated;


-- ==========================================
-- 7. POLICY MELIHAT RIWAYAT LAMARAN SENDIRI
-- ==========================================

DROP POLICY IF EXISTS
"Students can view own application history"
ON public.application_status_history;

CREATE POLICY
"Students can view own application history"
ON public.application_status_history
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.applications a
        WHERE a.id = application_status_history.application_id
          AND a.student_id = auth.uid()
    )
);


-- ==========================================
-- 8. POLICY MENAMBAHKAN RIWAYAT LAMARAN SENDIRI
-- ==========================================

DROP POLICY IF EXISTS
"Students can insert own application history"
ON public.application_status_history;

CREATE POLICY
"Students can insert own application history"
ON public.application_status_history
FOR INSERT
TO authenticated
WITH CHECK (
    status IN ('submitted', 'withdrawn')
    AND EXISTS (
        SELECT 1
        FROM public.applications a
        WHERE a.id = application_status_history.application_id
          AND a.student_id = auth.uid()
          AND a.status = application_status_history.status
    )
);


COMMIT;
