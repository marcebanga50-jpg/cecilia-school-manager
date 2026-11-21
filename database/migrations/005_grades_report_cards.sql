
-- ============================================================
-- CECILIA SCHOOL MANAGER
-- MIGRATION 005 : GRADES AND REPORT CARDS
-- VERSION CORRIGEE
-- PostgreSQL / Supabase
-- ============================================================

BEGIN;

-- ============================================================
-- 1. PERIODES D'EVALUATION
-- ============================================================

CREATE TABLE IF NOT EXISTS public.assessment_periods (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    academic_year_id UUID NOT NULL,
    period_code VARCHAR(30) NOT NULL,
    period_name VARCHAR(100) NOT NULL,
    period_type VARCHAR(20) NOT NULL
        CHECK (period_type IN ('term', 'semester', 'annual', 'custom')),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'planned'
        CHECK (status IN ('planned', 'open', 'closed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT assessment_period_dates_check
        CHECK (end_date >= start_date),

    CONSTRAINT assessment_period_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id),

    CONSTRAINT assessment_period_unique
        UNIQUE (school_id, academic_year_id, period_code),

    CONSTRAINT assessment_period_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT assessment_period_id_school_year_unique
        UNIQUE (id, school_id, academic_year_id)
);


-- ============================================================
-- 2. TYPES D'EVALUATIONS
-- ============================================================

CREATE TABLE IF NOT EXISTS public.assessment_types (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    type_code VARCHAR(30) NOT NULL,
    type_name VARCHAR(100) NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT assessment_types_unique
        UNIQUE (school_id, type_code),

    CONSTRAINT assessment_types_id_school_unique
        UNIQUE (id, school_id)
);


-- ============================================================
-- 3. EVALUATIONS
-- ============================================================

CREATE TABLE IF NOT EXISTS public.assessments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    academic_year_id UUID NOT NULL,
    assessment_period_id UUID NOT NULL,
    class_id UUID NOT NULL,
    subject_id UUID NOT NULL,
    teacher_id UUID,
    assessment_type_id UUID,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    assessment_date DATE NOT NULL,
    max_score NUMERIC(7,2) NOT NULL DEFAULT 20
        CHECK (max_score > 0),
    coefficient NUMERIC(7,2) NOT NULL DEFAULT 1
        CHECK (coefficient > 0),
    status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'open', 'closed', 'published')),
    created_by UUID REFERENCES public.users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT assessments_period_fk
        FOREIGN KEY (
            assessment_period_id,
            school_id,
            academic_year_id
        )
        REFERENCES public.assessment_periods(
            id,
            school_id,
            academic_year_id
        ),

    CONSTRAINT assessments_class_fk
        FOREIGN KEY (class_id, school_id, academic_year_id)
        REFERENCES public.classes(id, school_id, academic_year_id),

    CONSTRAINT assessments_subject_fk
        FOREIGN KEY (subject_id, school_id)
        REFERENCES public.subjects(id, school_id),

    CONSTRAINT assessments_teacher_fk
        FOREIGN KEY (teacher_id, school_id)
        REFERENCES public.teachers(id, school_id),

    CONSTRAINT assessments_type_fk
        FOREIGN KEY (assessment_type_id, school_id)
        REFERENCES public.assessment_types(id, school_id),

    CONSTRAINT assessments_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT assessments_id_school_class_year_unique
        UNIQUE (id, school_id, class_id, academic_year_id)
);


-- ============================================================
-- 4. NOTES DES ELEVES
-- Chaque note est liee a l'inscription et a la classe
-- exactes de l'evaluation.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.grade_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    assessment_id UUID NOT NULL,
    enrollment_id UUID NOT NULL,
    class_id UUID NOT NULL,
    academic_year_id UUID NOT NULL,
    score NUMERIC(7,2),
    is_absent BOOLEAN NOT NULL DEFAULT FALSE,
    is_excused BOOLEAN NOT NULL DEFAULT FALSE,
    teacher_comment TEXT,
    entered_by UUID REFERENCES public.users(id),
    validated_by UUID REFERENCES public.users(id),
    validated_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT grade_records_assessment_fk
        FOREIGN KEY (
            assessment_id,
            school_id,
            class_id,
            academic_year_id
        )
        REFERENCES public.assessments(
            id,
            school_id,
            class_id,
            academic_year_id
        ),

    CONSTRAINT grade_records_enrollment_fk
        FOREIGN KEY (
            enrollment_id,
            school_id,
            class_id,
            academic_year_id
        )
        REFERENCES public.enrollments(
            id,
            school_id,
            class_id,
            academic_year_id
        ),

    CONSTRAINT grade_records_score_check
        CHECK (score IS NULL OR score >= 0),

    CONSTRAINT grade_records_absence_check
        CHECK (
            NOT is_absent
            OR score IS NULL
        ),

    CONSTRAINT grade_records_excused_check
        CHECK (
            NOT is_excused
            OR is_absent
        ),

    CONSTRAINT grade_records_validation_check
        CHECK (
            (validated_by IS NULL AND validated_at IS NULL)
            OR
            (validated_by IS NOT NULL AND validated_at IS NOT NULL)
        ),

    CONSTRAINT grade_records_unique
        UNIQUE (assessment_id, enrollment_id),

    CONSTRAINT grade_records_id_school_unique
        UNIQUE (id, school_id)
);


-- ============================================================
-- 5. BAREMES DE NOTATION
-- ============================================================

CREATE TABLE IF NOT EXISTS public.grading_scales (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    scale_name VARCHAR(100) NOT NULL,
    minimum_score NUMERIC(7,2) NOT NULL DEFAULT 0,
    maximum_score NUMERIC(7,2) NOT NULL DEFAULT 20,
    passing_score NUMERIC(7,2),
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT grading_scales_range_check
        CHECK (maximum_score > minimum_score),

    CONSTRAINT grading_scales_passing_check
        CHECK (
            passing_score IS NULL
            OR passing_score BETWEEN minimum_score AND maximum_score
        ),

    CONSTRAINT grading_scales_id_school_unique
        UNIQUE (id, school_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS
uq_default_grading_scale_per_school
ON public.grading_scales(school_id)
WHERE is_default = TRUE;


-- ============================================================
-- 6. MENTIONS ET APPRECIATIONS
-- ============================================================

CREATE TABLE IF NOT EXISTS public.grade_mentions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    grading_scale_id UUID NOT NULL,
    mention_name VARCHAR(100) NOT NULL,
    minimum_average NUMERIC(7,2) NOT NULL,
    maximum_average NUMERIC(7,2) NOT NULL,
    description TEXT,
    display_order INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT grade_mentions_scale_fk
        FOREIGN KEY (grading_scale_id, school_id)
        REFERENCES public.grading_scales(id, school_id),

    CONSTRAINT grade_mentions_range_check
        CHECK (maximum_average >= minimum_average),

    CONSTRAINT grade_mentions_minimum_check
        CHECK (minimum_average >= 0)
);


-- ============================================================
-- 7. BULLETINS SCOLAIRES
-- ============================================================

CREATE TABLE IF NOT EXISTS public.report_cards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    enrollment_id UUID NOT NULL,
    assessment_period_id UUID NOT NULL,
    academic_year_id UUID NOT NULL,
    class_id UUID NOT NULL,
    general_average NUMERIC(7,2),
    class_rank INTEGER,
    total_students INTEGER,
    total_absences INTEGER NOT NULL DEFAULT 0,
    total_late_arrivals INTEGER NOT NULL DEFAULT 0,
    principal_appreciation TEXT,
    general_mention VARCHAR(100),
    disciplinary_comment TEXT,
    teacher_comment TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'calculated', 'validated', 'published')),
    calculated_at TIMESTAMPTZ,
    validated_by UUID REFERENCES public.users(id),
    validated_at TIMESTAMPTZ,
    published_by UUID REFERENCES public.users(id),
    published_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT report_cards_enrollment_fk
        FOREIGN KEY (
            enrollment_id,
            school_id,
            class_id,
            academic_year_id
        )
        REFERENCES public.enrollments(
            id,
            school_id,
            class_id,
            academic_year_id
        ),

    CONSTRAINT report_cards_period_fk
        FOREIGN KEY (
            assessment_period_id,
            school_id,
            academic_year_id
        )
        REFERENCES public.assessment_periods(
            id,
            school_id,
            academic_year_id
        ),

    CONSTRAINT report_cards_average_check
        CHECK (
            general_average IS NULL
            OR general_average >= 0
        ),

    CONSTRAINT report_cards_rank_check
        CHECK (class_rank IS NULL OR class_rank > 0),

    CONSTRAINT report_cards_students_check
        CHECK (total_students IS NULL OR total_students > 0),

    CONSTRAINT report_cards_absences_check
        CHECK (total_absences >= 0 AND total_late_arrivals >= 0),

    CONSTRAINT report_cards_validation_check
        CHECK (
            (validated_by IS NULL AND validated_at IS NULL)
            OR
            (validated_by IS NOT NULL AND validated_at IS NOT NULL)
        ),

    CONSTRAINT report_cards_publication_check
        CHECK (
            (published_by IS NULL AND published_at IS NULL)
            OR
            (published_by IS NOT NULL AND published_at IS NOT NULL)
        ),

    CONSTRAINT report_cards_unique
        UNIQUE (enrollment_id, assessment_period_id),

    CONSTRAINT report_cards_id_school_unique
        UNIQUE (id, school_id)
);


-- ============================================================
-- 8. DETAILS DES MATIERES DANS LE BULLETIN
-- ============================================================

CREATE TABLE IF NOT EXISTS public.report_card_subjects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    report_card_id UUID NOT NULL,
    subject_id UUID NOT NULL,
    average_score NUMERIC(7,2),
    coefficient NUMERIC(7,2) NOT NULL DEFAULT 1
        CHECK (coefficient > 0),
    weighted_score NUMERIC(9,2),
    class_rank INTEGER,
    teacher_appreciation TEXT,
    teacher_id UUID,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT report_subject_report_fk
        FOREIGN KEY (report_card_id, school_id)
        REFERENCES public.report_cards(id, school_id),

    CONSTRAINT report_subject_subject_fk
        FOREIGN KEY (subject_id, school_id)
        REFERENCES public.subjects(id, school_id),

    CONSTRAINT report_subject_teacher_fk
        FOREIGN KEY (teacher_id, school_id)
        REFERENCES public.teachers(id, school_id),

    CONSTRAINT report_subject_average_check
        CHECK (average_score IS NULL OR average_score >= 0),

    CONSTRAINT report_subject_rank_check
        CHECK (class_rank IS NULL OR class_rank > 0),

    CONSTRAINT report_subject_unique
        UNIQUE (report_card_id, subject_id)
);


-- ============================================================
-- 9. HISTORIQUE DES BULLETINS
-- ============================================================

CREATE TABLE IF NOT EXISTS public.report_card_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    report_card_id UUID NOT NULL,
    action VARCHAR(30) NOT NULL
        CHECK (action IN (
            'created',
            'calculated',
            'validated',
            'published',
            'reopened',
            'corrected'
        )),
    action_comment TEXT,
    performed_by UUID REFERENCES public.users(id),
    performed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT report_history_card_fk
        FOREIGN KEY (report_card_id, school_id)
        REFERENCES public.report_cards(id, school_id)
);


-- ============================================================
-- 10. CONTROLE DES NOTES
-- La note ne peut pas depasser le bareme de l'evaluation.
-- ============================================================

CREATE OR REPLACE FUNCTION public.validate_grade_record()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
    v_max_score NUMERIC(7,2);
BEGIN
    SELECT a.max_score
    INTO v_max_score
    FROM public.assessments a
    WHERE a.id = NEW.assessment_id
      AND a.school_id = NEW.school_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Evaluation introuvable pour cette ecole';
    END IF;

    IF NEW.score IS NOT NULL AND NEW.score > v_max_score THEN
        RAISE EXCEPTION
            'La note (%) depasse le maximum autorise (%)',
            NEW.score, v_max_score;
    END IF;

    IF NEW.validated_at IS NOT NULL
       AND NEW.validated_by IS NULL THEN
        RAISE EXCEPTION 'Validateur obligatoire';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_grade_record
ON public.grade_records;

CREATE TRIGGER trg_validate_grade_record
BEFORE INSERT OR UPDATE ON public.grade_records
FOR EACH ROW
EXECUTE FUNCTION public.validate_grade_record();


-- ============================================================
-- 11. INDEX DE RECHERCHE
-- ============================================================

CREATE INDEX IF NOT EXISTS idx_assessment_periods_year
ON public.assessment_periods(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_assessments_class_period
ON public.assessments(school_id, class_id, assessment_period_id);

CREATE INDEX IF NOT EXISTS idx_assessments_subject
ON public.assessments(school_id, subject_id);

CREATE INDEX IF NOT EXISTS idx_grade_records_enrollment
ON public.grade_records(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_grade_records_assessment
ON public.grade_records(school_id, assessment_id);

CREATE INDEX IF NOT EXISTS idx_report_cards_enrollment
ON public.report_cards(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_report_cards_period
ON public.report_cards(school_id, assessment_period_id);

CREATE INDEX IF NOT EXISTS idx_report_cards_status
ON public.report_cards(school_id, status);

CREATE INDEX IF NOT EXISTS idx_report_subjects_report
ON public.report_card_subjects(school_id, report_card_id);

CREATE INDEX IF NOT EXISTS idx_report_history_card
ON public.report_card_history(school_id, report_card_id);


-- ============================================================
-- 12. TRIGGERS updated_at
-- ============================================================

DROP TRIGGER IF EXISTS trg_assessment_periods_updated_at
ON public.assessment_periods;

CREATE TRIGGER trg_assessment_periods_updated_at
BEFORE UPDATE ON public.assessment_periods
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_assessments_updated_at
ON public.assessments;

CREATE TRIGGER trg_assessments_updated_at
BEFORE UPDATE ON public.assessments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_grade_records_updated_at
ON public.grade_records;

CREATE TRIGGER trg_grade_records_updated_at
BEFORE UPDATE ON public.grade_records
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_report_cards_updated_at
ON public.report_cards;

CREATE TRIGGER trg_report_cards_updated_at
BEFORE UPDATE ON public.report_cards
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


COMMIT;

-- ============================================================
-- FIN MIGRATION 005
-- ============================================================
