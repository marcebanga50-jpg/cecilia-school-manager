
BEGIN;

-- =====================================================
-- 010 : INDEX ET CONTRAINTES COMPLEMENTAIRES
-- CECILIA SCHOOL MANAGER
-- =====================================================

-- 1. GARANTIR LA COHERENCE DES INSCRIPTIONS
-- Un identifiant d'inscription doit correspondre
-- a une seule ecole et a un seul eleve.

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'enrollments_id_school_student_unique'
          AND conrelid = 'public.enrollments'::regclass
    ) THEN
        ALTER TABLE public.enrollments
        ADD CONSTRAINT enrollments_id_school_student_unique
        UNIQUE (id, school_id, student_id);
    END IF;
END;
$$;


-- 2. VERIFIER QUE LE DOCUMENT APPARTIENT
-- A L'ELEVE DE L'INSCRIPTION

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'enrollment_documents_student_enrollment_fk'
          AND conrelid = 'public.enrollment_documents'::regclass
    ) THEN
        ALTER TABLE public.enrollment_documents
        ADD CONSTRAINT enrollment_documents_student_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id, student_id)
        REFERENCES public.enrollments(id, school_id, student_id);
    END IF;
END;
$$;


-- 3. VERIFIER QUE LE TRANSFERT CONCERNE
-- LE MEME ELEVE QUE SON INSCRIPTION

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'student_transfers_enrollment_student_fk'
          AND conrelid = 'public.student_transfers'::regclass
    ) THEN
        ALTER TABLE public.student_transfers
        ADD CONSTRAINT student_transfers_enrollment_student_fk
        FOREIGN KEY (enrollment_id, school_id, student_id)
        REFERENCES public.enrollments(id, school_id, student_id);
    END IF;
END;
$$;


-- 4. INDEX POUR LES ELEVES ET LES INSCRIPTIONS
CREATE INDEX IF NOT EXISTS idx_students_school_status
ON public.students(school_id, status);

CREATE INDEX IF NOT EXISTS idx_enrollments_student
ON public.enrollments(school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_enrollments_class_year
ON public.enrollments(school_id, class_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_enrollments_status
ON public.enrollments(school_id, status);


-- 5. INDEX POUR LES UTILISATEURS ET LES ROLES
CREATE INDEX IF NOT EXISTS idx_memberships_user
ON public.school_memberships(user_id);

CREATE INDEX IF NOT EXISTS idx_memberships_school
ON public.school_memberships(school_id);


-- 6. INDEX POUR LES NOTES ET LES BULLETINS
CREATE INDEX IF NOT EXISTS idx_grade_records_school
ON public.grade_records(school_id);

CREATE INDEX IF NOT EXISTS idx_assessments_date
ON public.assessments(school_id, assessment_date);

CREATE INDEX IF NOT EXISTS idx_report_cards_status
ON public.report_cards(school_id, status);


-- 7. INDEX POUR LES DOCUMENTS ET TRANSFERTS
CREATE INDEX IF NOT EXISTS idx_enrollment_documents_student
ON public.enrollment_documents(school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_student_transfers_student
ON public.student_transfers(school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_student_transfers_date
ON public.student_transfers(school_id, transfer_date);


-- 8. INDEX POUR LES OPERATIONS FINANCIERES
CREATE INDEX IF NOT EXISTS idx_payment_allocations_payment
ON public.payment_allocations(school_id, payment_id);

CREATE INDEX IF NOT EXISTS idx_payments_status
ON public.payments(school_id, status);

CREATE INDEX IF NOT EXISTS idx_expenses_status
ON public.expenses(school_id, status);

CREATE INDEX IF NOT EXISTS idx_refunds_status
ON public.payment_refunds(school_id, status);


-- 9. INDEX POUR LA SYNCHRONISATION
CREATE INDEX IF NOT EXISTS idx_sync_operations_created
ON public.sync_operations(school_id, created_at);

CREATE INDEX IF NOT EXISTS idx_sync_devices_active
ON public.sync_devices(school_id, is_active);


-- 10. INDEX POUR LES JOURNAUX D'AUDIT
CREATE INDEX IF NOT EXISTS idx_audit_logs_school
ON public.audit_logs(school_id);

COMMIT;

