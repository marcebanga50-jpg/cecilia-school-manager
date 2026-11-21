
BEGIN;

-- =====================================================
-- 004 : CLASSES, ANNEES SCOLAIRES ET PROGRAMME
-- CECILIA SCHOOL MANAGER
-- =====================================================

-- 1. ANNEES SCOLAIRES
CREATE TABLE IF NOT EXISTS public.academic_years (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    year_name VARCHAR(30) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'planned'
        CHECK (status IN ('planned', 'active', 'closed')),
    is_current BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT academic_years_dates_check
        CHECK (end_date > start_date),

    CONSTRAINT academic_years_school_name_unique
        UNIQUE (school_id, year_name),

    CONSTRAINT academic_years_id_school_unique
        UNIQUE (id, school_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS
    one_current_academic_year_per_school
ON public.academic_years(school_id)
WHERE is_current = TRUE;


-- 2. NIVEAUX SCOLAIRES
CREATE TABLE IF NOT EXISTS public.grade_levels (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    level_code VARCHAR(30) NOT NULL,
    level_name VARCHAR(100) NOT NULL,
    education_stage VARCHAR(30) NOT NULL
        CHECK (education_stage IN (
            'kindergarten',
            'primary',
            'secondary'
        )),
    sort_order INTEGER NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT grade_levels_school_code_unique
        UNIQUE (school_id, level_code),

    CONSTRAINT grade_levels_id_school_unique
        UNIQUE (id, school_id)
);


-- 3. CLASSES
CREATE TABLE IF NOT EXISTS public.classes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    academic_year_id UUID NOT NULL,
    grade_level_id UUID NOT NULL,
    class_name VARCHAR(100) NOT NULL,
    class_code VARCHAR(30),
    capacity INTEGER CHECK (capacity IS NULL OR capacity > 0),
    room_name VARCHAR(100),
    class_teacher_id UUID,
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive', 'closed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT classes_academic_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id),

    CONSTRAINT classes_grade_level_fk
        FOREIGN KEY (grade_level_id, school_id)
        REFERENCES public.grade_levels(id, school_id),

    CONSTRAINT classes_school_year_name_unique
        UNIQUE (school_id, academic_year_id, class_name),

    CONSTRAINT classes_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT classes_id_school_year_unique
        UNIQUE (id, school_id, academic_year_id)
);


-- 4. MATIERES
CREATE TABLE IF NOT EXISTS public.subjects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    subject_code VARCHAR(30) NOT NULL,
    subject_name VARCHAR(120) NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT subjects_school_code_unique
        UNIQUE (school_id, subject_code),

    CONSTRAINT subjects_id_school_unique
        UNIQUE (id, school_id)
);


-- 5. PROGRAMME DES MATIERES PAR NIVEAU
CREATE TABLE IF NOT EXISTS public.curriculum_subjects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    grade_level_id UUID NOT NULL,
    subject_id UUID NOT NULL,
    coefficient NUMERIC(6,2) NOT NULL DEFAULT 1
        CHECK (coefficient > 0),
    weekly_hours NUMERIC(5,2)
        CHECK (weekly_hours IS NULL OR weekly_hours >= 0),
    is_compulsory BOOLEAN NOT NULL DEFAULT TRUE,
    display_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT curriculum_grade_level_fk
        FOREIGN KEY (grade_level_id, school_id)
        REFERENCES public.grade_levels(id, school_id),

    CONSTRAINT curriculum_subject_fk
        FOREIGN KEY (subject_id, school_id)
        REFERENCES public.subjects(id, school_id),

    CONSTRAINT curriculum_subject_unique
        UNIQUE (school_id, grade_level_id, subject_id),

    CONSTRAINT curriculum_id_school_unique
        UNIQUE (id, school_id)
);


-- 6. ENSEIGNANTS
CREATE TABLE IF NOT EXISTS public.teachers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    user_id UUID REFERENCES public.users(id),
    employee_number VARCHAR(50),
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    gender VARCHAR(20),
    phone VARCHAR(30),
    email VARCHAR(255),
    address TEXT,
    specialization VARCHAR(150),
    hire_date DATE,
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive', 'suspended')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT teachers_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT teachers_employee_number_unique
        UNIQUE (school_id, employee_number),

    CONSTRAINT teachers_user_unique
        UNIQUE (school_id, user_id)
);


-- 7. AFFECTATIONS DES ENSEIGNANTS
CREATE TABLE IF NOT EXISTS public.teacher_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    academic_year_id UUID NOT NULL,
    class_id UUID NOT NULL,
    subject_id UUID NOT NULL,
    teacher_id UUID NOT NULL,
    weekly_hours NUMERIC(5,2)
        CHECK (weekly_hours IS NULL OR weekly_hours >= 0),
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

    CONSTRAINT teacher_assignment_unique
        UNIQUE (school_id, academic_year_id, class_id, subject_id, teacher_id)
);


-- 8. LIER LES INSCRIPTIONS AUX ANNEES ET AUX CLASSES

ALTER TABLE public.enrollments
ADD CONSTRAINT enrollments_academic_year_fk
FOREIGN KEY (academic_year_id, school_id)
REFERENCES public.academic_years(id, school_id);

ALTER TABLE public.enrollments
ADD CONSTRAINT enrollments_class_year_fk
FOREIGN KEY (class_id, school_id, academic_year_id)
REFERENCES public.classes(id, school_id, academic_year_id);


-- 9. LIER LES TRANSFERTS AUX CLASSES DE LA MEME ECOLE

ALTER TABLE public.student_transfers
ADD CONSTRAINT transfers_from_class_fk
FOREIGN KEY (from_class_id, school_id)
REFERENCES public.classes(id, school_id);

ALTER TABLE public.student_transfers
ADD CONSTRAINT transfers_to_class_fk
FOREIGN KEY (to_class_id, school_id)
REFERENCES public.classes(id, school_id);


-- 10. INDEX POUR LES RECHERCHES
CREATE INDEX IF NOT EXISTS idx_academic_years_school
ON public.academic_years(school_id);

CREATE INDEX IF NOT EXISTS idx_grade_levels_school
ON public.grade_levels(school_id);

CREATE INDEX IF NOT EXISTS idx_classes_school_year
ON public.classes(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_subjects_school
ON public.subjects(school_id);

CREATE INDEX IF NOT EXISTS idx_curriculum_grade
ON public.curriculum_subjects(school_id, grade_level_id);

CREATE INDEX IF NOT EXISTS idx_teachers_school
ON public.teachers(school_id);

CREATE INDEX IF NOT EXISTS idx_teacher_assignments_class
ON public.teacher_assignments(school_id, class_id);

CREATE INDEX IF NOT EXISTS idx_teacher_assignments_teacher
ON public.teacher_assignments(school_id, teacher_id);


-- 11. MISE A JOUR AUTOMATIQUE DES DATES
DROP TRIGGER IF EXISTS update_academic_years_updated_at
ON public.academic_years;

CREATE TRIGGER update_academic_years_updated_at
BEFORE UPDATE ON public.academic_years
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_grade_levels_updated_at
ON public.grade_levels;

CREATE TRIGGER update_grade_levels_updated_at
BEFORE UPDATE ON public.grade_levels
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_classes_updated_at
ON public.classes;

CREATE TRIGGER update_classes_updated_at
BEFORE UPDATE ON public.classes
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_subjects_updated_at
ON public.subjects;

CREATE TRIGGER update_subjects_updated_at
BEFORE UPDATE ON public.subjects
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_teachers_updated_at
ON public.teachers;

CREATE TRIGGER update_teachers_updated_at
BEFORE UPDATE ON public.teachers
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

COMMIT;

