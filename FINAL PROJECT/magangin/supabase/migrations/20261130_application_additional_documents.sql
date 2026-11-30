ALTER TABLE public.applications
ADD COLUMN internship_letter_document_id UUID
REFERENCES public.documents(id) ON DELETE SET NULL;

ALTER TABLE public.applications
ADD COLUMN internship_proposal_document_id UUID
REFERENCES public.documents(id) ON DELETE SET NULL;
