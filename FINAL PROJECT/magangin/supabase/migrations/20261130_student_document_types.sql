ALTER TABLE public.documents
DROP CONSTRAINT documents_document_type_check;

ALTER TABLE public.documents
ADD CONSTRAINT documents_document_type_check
CHECK (
    document_type IN (
        'cv',
        'internship_letter',
        'khs',
        'internship_proposal'
    )
);
