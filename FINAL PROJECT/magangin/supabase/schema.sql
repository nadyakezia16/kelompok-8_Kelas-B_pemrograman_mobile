-- 1. Tabel Profiles
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL DEFAULT '',
    email TEXT NOT NULL DEFAULT '',
    role TEXT NOT NULL DEFAULT 'student'
        CHECK (role IN ('student', 'company', 'admin')),
    phone TEXT,
    university TEXT,
    major TEXT,
    student_id TEXT,
    semester INTEGER,
    verification_status TEXT NOT NULL DEFAULT 'pending'
        CHECK (verification_status IN ('pending', 'verified', 'rejected')),
    avatar_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- 2. Tabel Companies
CREATE TABLE IF NOT EXISTS public.companies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID NOT NULL
        REFERENCES public.profiles(id) ON DELETE CASCADE,
    company_name TEXT NOT NULL,
    description TEXT,
    industry TEXT,
    address TEXT,
    city TEXT,
    website TEXT,
    logo_url TEXT,
    contact_email TEXT,
    contact_phone TEXT,
    verification_status TEXT NOT NULL DEFAULT 'pending'
        CHECK (verification_status IN ('pending', 'verified', 'rejected')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- 3. Tabel Jobs / Lowongan
CREATE TABLE IF NOT EXISTS public.jobs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL
        REFERENCES public.companies(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    requirements TEXT,
    responsibilities TEXT,
    location TEXT,
    work_type TEXT DEFAULT 'onsite',
    internship_type TEXT DEFAULT 'paid',
    quota INTEGER DEFAULT 1 CHECK (quota > 0),
    deadline DATE,
    status TEXT NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'published', 'closed')),

    -- Dokumen yang wajib disertakan untuk lowongan ini.
    required_documents TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[]
        CHECK (
            required_documents <@ ARRAY[
                'cv',
                'khs',
                'internship_letter',
                'internship_proposal'
            ]::TEXT[]
        ),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- 4. Tabel Documents
CREATE TABLE IF NOT EXISTS public.documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    profile_id UUID NOT NULL
        REFERENCES public.profiles(id) ON DELETE CASCADE,

    document_type TEXT NOT NULL
        CHECK (
            document_type IN (
                'cv',
                'internship_letter',
                'khs',
                'internship_proposal'
            )
        ),

    file_name TEXT NOT NULL,
    storage_path TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- 5. Tabel Applications / Lamaran
CREATE TABLE IF NOT EXISTS public.applications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    job_id UUID NOT NULL
        REFERENCES public.jobs(id) ON DELETE CASCADE,
    student_id UUID NOT NULL
        REFERENCES public.profiles(id) ON DELETE CASCADE,

    status TEXT NOT NULL DEFAULT 'submitted'
        CHECK (status IN (
            'submitted',
            'reviewing',
            'interview',
            'accepted',
            'rejected',
            'withdrawn'
        )),

    cover_letter TEXT,

    -- Dokumen yang dilampirkan pada lamaran.
    cv_document_id UUID
        REFERENCES public.documents(id) ON DELETE SET NULL,

    khs_document_id UUID
        REFERENCES public.documents(id) ON DELETE SET NULL,

    internship_letter_document_id UUID
        REFERENCES public.documents(id) ON DELETE SET NULL,

    internship_proposal_document_id UUID
        REFERENCES public.documents(id) ON DELETE SET NULL,

    applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    -- Satu mahasiswa hanya boleh melamar satu kali
    -- ke lowongan yang sama.
    UNIQUE (job_id, student_id)
);


-- 6. Tabel Application Status History
CREATE TABLE IF NOT EXISTS public.application_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    application_id UUID NOT NULL
        REFERENCES public.applications(id) ON DELETE CASCADE,

    status TEXT NOT NULL
        CHECK (status IN (
            'submitted',
            'reviewing',
            'interview',
            'accepted',
            'rejected',
            'withdrawn'
        )),

    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- 7. Tabel Preferences
CREATE TABLE IF NOT EXISTS public.preferences (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    student_id UUID NOT NULL UNIQUE
        REFERENCES public.profiles(id) ON DELETE CASCADE,

    preferred_field TEXT,
    preferred_location TEXT,
    preferred_work_type TEXT,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- ==========================================
-- INDEXES
-- ==========================================

CREATE INDEX IF NOT EXISTS idx_jobs_company_id
    ON public.jobs(company_id);

CREATE INDEX IF NOT EXISTS idx_jobs_status
    ON public.jobs(status);

CREATE INDEX IF NOT EXISTS idx_documents_profile_id
    ON public.documents(profile_id);

CREATE INDEX IF NOT EXISTS idx_documents_type
    ON public.documents(document_type);

CREATE INDEX IF NOT EXISTS idx_applications_student_id
    ON public.applications(student_id);

CREATE INDEX IF NOT EXISTS idx_applications_job_id
    ON public.applications(job_id);

CREATE INDEX IF NOT EXISTS idx_application_history_application_id
    ON public.application_status_history(application_id);

CREATE INDEX IF NOT EXISTS idx_application_history_changed_at
    ON public.application_status_history(changed_at);

CREATE INDEX IF NOT EXISTS idx_preferences_student_id
    ON public.preferences(student_id);
