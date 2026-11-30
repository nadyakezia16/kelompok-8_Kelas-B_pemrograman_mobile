ALTER TABLE public.jobs
ADD COLUMN required_documents TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[];

ALTER TABLE public.jobs
ADD CONSTRAINT jobs_required_documents_check
CHECK (
    required_documents <@ ARRAY[
        'cv',
        'khs',
        'internship_letter',
        'internship_proposal'
    ]::TEXT[]
);
