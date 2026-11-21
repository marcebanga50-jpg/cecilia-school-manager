
-- ============================================================
-- CECILIA SCHOOL MANAGER
-- MIGRATION 003
-- STUDENTS, GUARDIANS AND ENROLLMENTS
-- VERSION CORRIGEE
-- PostgreSQL / Supabase
-- ============================================================

BEGIN;

-- ============================================================
-- 1. ELEVES
-- Le matricule est permanent dans un etablissement.
-- Il ne change pas lors des reinscriptions annuelles.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.students (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    student_number TEXT NOT NULL,

    first_name TEXT NOT NULL,
    middle_name TEXT,
    last_name TEXT NOT NULL,

    date_of_birth DATE,
    place_of_birth TEXT,

    gender TEXT,

    nationality TEXT DEFAULT 'Camerounaise',

    address TEXT,

    photo_url TEXT,

    birth_certificate_number TEXT,

    status TEXT NOT NULL DEFAULT 'active',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_student_number
        UNIQUE (school_id, student_number),

    CONSTRAINT unique_student_school_pair
        UNIQUE (id, school_id),

    CONSTRAINT valid_student_gender
        CHECK (
            gender IS NULL
            OR gender IN ('male', 'female', 'other')
        ),

    CONSTRAINT valid_student_status
        CHECK (
            status IN (
                'active',
                'transferred',
                'graduated',
                'archived'
            )
        ),

    CONSTRAINT valid_student_birth_date
        CHECK (
            date_of_birth IS NULL
            OR date_of_birth <= CURRENT_DATE
        ),

    CONSTRAINT valid_student_first_name
        CHECK (LENGTH(TRIM(first_name)) > 0),

    CONSTRAINT valid_student_last_name
        CHECK (LENGTH(TRIM(last_name)) > 0),

    CONSTRAINT valid_student_number
        CHECK (LENGTH(TRIM(student_number)) > 0)
);

CREATE INDEX IF NOT EXISTS idx_students_school
ON public.students(school_id);

CREATE INDEX IF NOT EXISTS idx_students_name
ON public.students(school_id, last_name, first_name);

CREATE INDEX IF NOT EXISTS idx_students_number
ON public.students(student_number);

CREATE INDEX IF NOT EXISTS idx_students_status
ON public.students(school_id, status);


-- ============================================================
-- 2. PARENTS ET TUTEURS
-- ============================================================

CREATE TABLE IF NOT EXISTS public.guardians (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,

    phone TEXT,
    secondary_phone TEXT,

    email TEXT,

    address TEXT,

    occupation TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_guardian_school_pair
        UNIQUE (id, school_id),

    CONSTRAINT valid_guardian_first_name
        CHECK (LENGTH(TRIM(first_name)) > 0),

    CONSTRAINT valid_guardian_last_name
        CHECK (LENGTH(TRIM(last_name)) > 0)
);

CREATE INDEX IF NOT EXISTS idx_guardians_school
ON public.guardians(school_id);

CREATE INDEX IF NOT EXISTS idx_guardians_phone
ON public.guardians(school_id, phone);


-- ============================================================
-- 3. RELATION ENTRE ELEVES ET PARENTS
-- Un parent peut etre associe a plusieurs enfants.
-- Un eleve peut avoir plusieurs responsables.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.student_guardians (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,

    student_id UUID NOT NULL,

    guardian_id UUID NOT NULL,

    relationship TEXT NOT NULL,

    is_primary BOOLEAN NOT NULL DEFAULT FALSE,

    is_emergency_contact BOOLEAN NOT NULL DEFAULT FALSE,

    can_pickup_student BOOLEAN NOT NULL DEFAULT TRUE,

    receives_notifications BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_student_guardian
        UNIQUE (student_id, guardian_id),

    CONSTRAINT student_guardian_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT student_guardian_guardian_fk
        FOREIGN KEY (guardian_id, school_id)
        REFERENCES public.guardians(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT valid_guardian_relationship
        CHECK (
            relationship IN (
                'father',
                'mother',
                'guardian',
                'grandparent',
                'relative',
                'other'
            )
        ),

    CONSTRAINT student_guardian_id_school_unique
        UNIQUE (id, school_id)
);

CREATE INDEX IF NOT EXISTS idx_student_guardians_student
ON public.student_guardians(school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_student_guardians_guardian
ON public.student_guardians(school_id, guardian_id);

-- Un seul responsable principal par eleve.
CREATE UNIQUE INDEX IF NOT EXISTS
uq_student_primary_guardian
ON public.student_guardians(school_id, student_id)
WHERE is_primary = TRUE;


-- ============================================================
-- 4. INSCRIPTIONS ET REINSCRIPTIONS ANNUELLES
-- L'eleve garde son matricule permanent.
-- Chaque annee scolaire possede une inscription distincte.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.enrollments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,

    student_id UUID NOT NULL,

    academic_year_id UUID NOT NULL,

    class_id UUID NOT NULL,

    enrollment_number TEXT NOT NULL,

    enrollment_type TEXT NOT NULL DEFAULT 'new',

    enrollment_date DATE NOT NULL DEFAULT CURRENT_DATE,

    previous_school TEXT,

    status TEXT NOT NULL DEFAULT 'pending',

    registered_by UUID
        REFERENCES public.users(id) ON DELETE SET NULL,

    validated_by UUID
        REFERENCES public.users(id) ON DELETE SET NULL,

    validated_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT enrollment_student_school_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT unique_enrollment_number
        UNIQUE (school_id, enrollment_number),

    CONSTRAINT unique_enrollment_student_year
        UNIQUE (student_id, academic_year_id),

    CONSTRAINT unique_enrollment_school_pair
        UNIQUE (id, school_id),

    -- Utilisees par les controles des documents,
    -- transferts et presences des migrations suivantes.
    CONSTRAINT enrollment_id_school_student_unique
        UNIQUE (id, school_id, student_id),

    CONSTRAINT enrollment_id_school_class_year_unique
        UNIQUE (id, school_id, class_id, academic_year_id),

    CONSTRAINT valid_enrollment_type
        CHECK (
            enrollment_type IN ('new', 'renewal')
        ),

    CONSTRAINT valid_enrollment_status
        CHECK (
            status IN (
                'pending',
                'active',
                'cancelled',
                'completed'
            )
        ),

    CONSTRAINT valid_enrollment_validation
        CHECK (
            (validated_at IS NULL AND validated_by IS NULL)
            OR
            (validated_at IS NOT NULL AND validated_by IS NOT NULL)
        ),

    CONSTRAINT valid_enrollment_number
        CHECK (LENGTH(TRIM(enrollment_number)) > 0)
);

CREATE INDEX IF NOT EXISTS idx_enrollments_school
ON public.enrollments(school_id);

CREATE INDEX IF NOT EXISTS idx_enrollments_student
ON public.enrollments(school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_enrollments_year
ON public.enrollments(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_enrollments_class
ON public.enrollments(school_id, class_id);

CREATE INDEX IF NOT EXISTS idx_enrollments_status
ON public.enrollments(school_id, status);


-- ============================================================
-- 5. DOCUMENTS D'INSCRIPTION
-- Chaque document appartient au meme eleve que l'inscription.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.enrollment_documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,

    student_id UUID NOT NULL,

    enrollment_id UUID NOT NULL,

    document_type TEXT NOT NULL,

    document_name TEXT,

    file_url TEXT NOT NULL,

    is_required BOOLEAN NOT NULL DEFAULT FALSE,

    verification_status TEXT NOT NULL DEFAULT 'pending',

    verified_by UUID
        REFERENCES public.users(id) ON DELETE SET NULL,

    verified_at TIMESTAMPTZ,

    rejection_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT enrollment_document_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT enrollment_document_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id, student_id)
        REFERENCES public.enrollments(id, school_id, student_id)
        ON DELETE RESTRICT,

    CONSTRAINT valid_document_status
        CHECK (
            verification_status IN (
                'pending',
                'approved',
                'rejected'
            )
        ),

    CONSTRAINT valid_document_verification
        CHECK (
            (verified_at IS NULL AND verified_by IS NULL)
            OR
            (verified_at IS NOT NULL AND verified_by IS NOT NULL)
        ),

    CONSTRAINT valid_document_type
        CHECK (LENGTH(TRIM(document_type)) > 0),

    CONSTRAINT valid_document_url
        CHECK (LENGTH(TRIM(file_url)) > 0)
);

CREATE INDEX IF NOT EXISTS idx_enrollment_documents_enrollment
ON public.enrollment_documents(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_enrollment_documents_student
ON public.enrollment_documents(school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_enrollment_documents_status
ON public.enrollment_documents(school_id, verification_status);


-- ============================================================
-- 6. TRANSFERTS INTERNES ET EXTERNES
-- L'inscription et l'eleve doivent correspondre.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.student_transfers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,

    student_id UUID NOT NULL,

    enrollment_id UUID NOT NULL,

    from_class_id UUID NOT NULL,

    to_class_id UUID,

    transfer_type TEXT NOT NULL,

    destination_school TEXT,

    transfer_date DATE NOT NULL DEFAULT CURRENT_DATE,

    reason TEXT,

    approved_by UUID
        REFERENCES public.users(id) ON DELETE SET NULL,

    approval_date TIMESTAMPTZ,

    status TEXT NOT NULL DEFAULT 'pending',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT transfer_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT transfer_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id, student_id)
        REFERENCES public.enrollments(id, school_id, student_id)
        ON DELETE RESTRICT,

    CONSTRAINT valid_transfer_type
        CHECK (
            transfer_type IN ('internal', 'external')
        ),

    CONSTRAINT valid_transfer_status
        CHECK (
            status IN (
                'pending',
                'approved',
                'rejected',
                'completed',
                'cancelled'
            )
        ),

    CONSTRAINT valid_transfer_destination
        CHECK (
            (
                transfer_type = 'internal'
                AND to_class_id IS NOT NULL
                AND destination_school IS NULL
            )
            OR
            (
                transfer_type = 'external'
                AND destination_school IS NOT NULL
            )
        ),

    CONSTRAINT valid_transfer_approval
        CHECK (
            (approved_by IS NULL AND approval_date IS NULL)
            OR
            (approved_by IS NOT NULL AND approval_date IS NOT NULL)
        )
);

CREATE INDEX IF NOT EXISTS idx_transfers_student
ON public.student_transfers(school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_transfers_school
ON public.student_transfers(school_id);

CREATE INDEX IF NOT EXISTS idx_transfers_enrollment
ON public.student_transfers(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_transfers_date
ON public.student_transfers(school_id, transfer_date);


-- ============================================================
-- 7. DECLENCHEURS updated_at
-- ============================================================

DROP TRIGGER IF EXISTS trg_students_updated_at
ON public.students;

CREATE TRIGGER trg_students_updated_at
BEFORE UPDATE ON public.students
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_guardians_updated_at
ON public.guardians;

CREATE TRIGGER trg_guardians_updated_at
BEFORE UPDATE ON public.guardians
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_enrollments_updated_at
ON public.enrollments;

CREATE TRIGGER trg_enrollments_updated_at
BEFORE UPDATE ON public.enrollments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


-- ============================================================
-- FIN MIGRATION 003
-- ============================================================

COMMIT;
