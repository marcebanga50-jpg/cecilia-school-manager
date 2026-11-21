
-- ============================================================
-- CECILIA SCHOOL MANAGER
-- MIGRATION 004
-- ACADEMIC YEARS, CLASSES AND CURRICULUM
-- VERSION CORRIGEE
-- PostgreSQL / Supabase
-- ============================================================

BEGIN;

-- ============================================================
-- 1. ANNEES SCOLAIRES
-- ============================================================

CREATE TABLE IF NOT EXISTS public.academic_years (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    year_name VARCHAR(30) NOT NULL,

    start_date DATE NOT NULL,
    end_date DATE NOT NULL,

    status VARCHAR(20) NOT NULL DEFAULT 'planned',

    is_current BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT academic_year_dates_check
        CHECK (end_date > start_date),

    CONSTRAINT academic_year_status_check
        CHECK (status IN ('planned', 'active', 'closed')),

    CONSTRAINT academic_year_unique
        UNIQUE (school_id, year_name),

    CONSTRAINT academic_year_id_school_unique
        UNIQUE (id, school_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS
uq_one_current_academic_year
ON public.academic_years(school_id)
WHERE is_current = TRUE;


-- ============================================================
-- 2. NIVEAUX SCOLAIRES
-- ============================================================

CREATE TABLE IF NOT EXISTS public.grade_levels (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    level_code VARCHAR(30) NOT NULL,

    level_name VARCHAR(100) NOT NULL,

    education_stage VARCHAR(30) NOT NULL,

    sort_order INTEGER NOT NULL DEFAULT 0,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT grade_level_stage_check
        CHECK (
            education_stage IN (
                'kindergarten',
                'primary',
                'secondary'
            )
        ),

    CONSTRAINT grade_level_code_unique
        UNIQUE (school_id, level_code),

    CONSTRAINT grade_level_id_school_unique
        UNIQUE (id, school_id)
);


-- ============================================================
-- 3. ENSEIGNANTS
-- ============================================================

CREATE TABLE IF NOT EXISTS public.teachers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    user_id UUID REFERENCES public.users(id) ON DELETE SET NULL,

    employee_number VARCHAR(50),

    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,

    gender VARCHAR(20),

    phone VARCHAR(30),
    email VARCHAR(255),

    address TEXT,

    specialization VARCHAR(150),

    hire_date DATE,

    status VARCHAR(20) NOT NULL DEFAULT 'active',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT teacher_status_check
        CHECK (status IN ('active', 'inactive', 'suspended')),

    CONSTRAINT teacher_gender_check
        CHECK (
            gender IS NULL
            OR gender IN ('male', 'female', 'other')
        ),

    CONSTRAINT teacher_employee_unique
        UNIQUE (school_id, employee_number),

    CONSTRAINT teacher_user_unique
        UNIQUE (school_id, user_id),

    CONSTRAINT teacher_id_school_unique
        UNIQUE (id, school_id)
);


-- ============================================================
-- 4. CLASSES
-- ============================================================

CREATE TABLE IF NOT EXISTS public.classes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    academic_year_id UUID NOT NULL,

    grade_level_id UUID NOT NULL,

    class_name VARCHAR(100) NOT NULL,

    class_code VARCHAR(30),

    capacity INTEGER,

    room_name VARCHAR(100),

    class_teacher_id UUID,

    status VARCHAR(20) NOT NULL DEFAULT 'active',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT class_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id),

    CONSTRAINT class_grade_fk
        FOREIGN KEY (grade_level_id, school_id)
        REFERENCES public.grade_levels(id, school_id),

    CONSTRAINT class_teacher_fk
        FOREIGN KEY (class_teacher_id, school_id)
        REFERENCES public.teachers(id, school_id),

    CONSTRAINT class_capacity_check
        CHECK (capacity IS NULL OR capacity > 0),

    CONSTRAINT class_status_check
        CHECK (status IN ('active', 'inactive', 'closed')),

    CONSTRAINT class_name_unique
        UNIQUE (school_id, academic_year_id, class_name),

    CONSTRAINT class_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT class_id_school_year_unique
        UNIQUE (id, school_id, academic_year_id)
);

CREATE INDEX IF NOT EXISTS idx_classes_school_year
ON public.classes(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_classes_grade
ON public.classes(school_id, grade_level_id);


-- ============================================================
-- 5. COMPLETER LES RELATIONS DES TRANSFERTS
-- Chaque transfert interne doit partir de la classe
-- de l'inscription et arriver dans une classe de la
-- meme ecole et de la meme annee scolaire.
-- ============================================================

ALTER TABLE public.student_transfers
ADD COLUMN IF NOT EXISTS academic_year_id UUID;

UPDATE public.student_transfers st
SET academic_year_id = e.academic_year_id
FROM public.enrollments e
WHERE e.id = st.enrollment_id
  AND e.school_id = st.school_id
  AND st.academic_year_id IS NULL;

ALTER TABLE public.student_transfers
ALTER COLUMN academic_year_id SET NOT NULL;

ALTER TABLE public.enrollments
ADD CONSTRAINT enrollment_id_school_student_class_year_unique
UNIQUE (
    id,
    school_id,
    student_id,
    class_id,
    academic_year_id
);

ALTER TABLE public.student_transfers
ADD CONSTRAINT transfer_source_enrollment_fk
FOREIGN KEY (
    enrollment_id,
    school_id,
    student_id,
    from_class_id,
    academic_year_id
)
REFERENCES public.enrollments (
    id,
    school_id,
    student_id,
    class_id,
    academic_year_id
);

ALTER TABLE public.student_transfers
ADD CONSTRAINT transfer_from_class_fk
FOREIGN KEY (
    from_class_id,
    school_id,
    academic_year_id
)
REFERENCES public.classes (
    id,
    school_id,
    academic_year_id
);

ALTER TABLE public.student_transfers
ADD CONSTRAINT transfer_to_class_fk
FOREIGN KEY (
    to_class_id,
    school_id,
    academic_year_id
)
REFERENCES public.classes (
    id,
    school_id,
    academic_year_id
);


-- ============================================================
-- 6. MATIERES
-- ============================================================

CREATE TABLE IF NOT EXISTS public.subjects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    subject_code VARCHAR(30) NOT NULL,

    subject_name VARCHAR(120) NOT NULL,

    description TEXT,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT subject_code_unique
        UNIQUE (school_id, subject_code),

    CONSTRAINT subject_id_school_unique
        UNIQUE (id, school_id)
);


-- ============================================================
-- 7. PROGRAMME SCOLAIRE PAR NIVEAU
-- ============================================================

CREATE TABLE IF NOT EXISTS public.curriculum_subjects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    grade_level_id UUID NOT NULL,

    subject_id UUID NOT NULL,

    coefficient NUMERIC(6,2) NOT NULL DEFAULT 1,

    weekly_hours NUMERIC(5,2),

    is_compulsory BOOLEAN NOT NULL DEFAULT TRUE,

    display_order INTEGER NOT NULL DEFAULT 0,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT curriculum_grade_fk
        FOREIGN KEY (grade_level_id, school_id)
        REFERENCES public.grade_levels(id, school_id),

    CONSTRAINT curriculum_subject_fk
        FOREIGN KEY (subject_id, school_id)
        REFERENCES public.subjects(id, school_id),

    CONSTRAINT curriculum_coefficient_check
        CHECK (coefficient > 0),

    CONSTRAINT curriculum_hours_check
        CHECK (weekly_hours IS NULL OR weekly_hours >= 0),

    CONSTRAINT curriculum_unique
        UNIQUE (school_id, grade_level_id, subject_id),

    CONSTRAINT curriculum_id_school_unique
        UNIQUE (id, school_id)
);


-- ============================================================
-- 8. AFFECTATIONS DES ENSEIGNANTS
-- ============================================================

CREATE TABLE IF NOT EXISTS public.teacher_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    academic_year_id UUID NOT NULL,

    class_id UUID NOT NULL,

    subject_id UUID NOT NULL,

    teacher_id UUID NOT NULL,

    weekly_hours NUMERIC(5,2),

    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    assigned_by UUID REFERENCES public.users(id),

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT assignment_class_fk
        FOREIGN KEY (class_id, school_id, academic_year_id)
        REFERENCES public.classes(id, school_id, academic_year_id),

    CONSTRAINT assignment_subject_fk
        FOREIGN KEY (subject_id, school_id)
        REFERENCES public.subjects(id, school_id),

    CONSTRAINT assignment_teacher_fk
        FOREIGN KEY (teacher_id, school_id)
        REFERENCES public.teachers(id, school_id),

    CONSTRAINT assignment_hours_check
        CHECK (weekly_hours IS NULL OR weekly_hours >= 0),

    CONSTRAINT assignment_unique
        UNIQUE (
            school_id,
            academic_year_id,
            class_id,
            subject_id,
            teacher_id
        )
);


-- ============================================================
-- 9. INDEX SUPPLEMENTAIRES
-- ============================================================

CREATE INDEX IF NOT EXISTS idx_academic_years_school
ON public.academic_years(school_id);

CREATE INDEX IF NOT EXISTS idx_grade_levels_school
ON public.grade_levels(school_id);

CREATE INDEX IF NOT EXISTS idx_teachers_school
ON public.teachers(school_id);

CREATE INDEX IF NOT EXISTS idx_subjects_school
ON public.subjects(school_id);

CREATE INDEX IF NOT EXISTS idx_curriculum_grade
ON public.curriculum_subjects(school_id, grade_level_id);

CREATE INDEX IF NOT EXISTS idx_teacher_assignments_class
ON public.teacher_assignments(school_id, class_id);

CREATE INDEX IF NOT EXISTS idx_teacher_assignments_teacher
ON public.teacher_assignments(school_id, teacher_id);


-- ============================================================
-- 10. TRIGGERS updated_at
-- ============================================================

DROP TRIGGER IF EXISTS trg_academic_years_updated_at
ON public.academic_years;

CREATE TRIGGER trg_academic_years_updated_at
BEFORE UPDATE ON public.academic_years
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_grade_levels_updated_at
ON public.grade_levels;

CREATE TRIGGER trg_grade_levels_updated_at
BEFORE UPDATE ON public.grade_levels
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_teachers_updated_at
ON public.teachers;

CREATE TRIGGER trg_teachers_updated_at
BEFORE UPDATE ON public.teachers
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_classes_updated_at
ON public.classes;

CREATE TRIGGER trg_classes_updated_at
BEFORE UPDATE ON public.classes
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_subjects_updated_at
ON public.subjects;

CREATE TRIGGER trg_subjects_updated_at
BEFORE UPDATE ON public.subjects
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


COMMIT;

-- ============================================================
-- FIN MIGRATION 004
-- ============================================================
