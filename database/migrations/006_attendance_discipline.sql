
BEGIN;

-- =========================================================
-- 006_ATTENDANCE_DISCIPLINE
-- Présences, absences, retards, discipline et réunions
-- =========================================================

-- ---------------------------------------------------------
-- 1. SEANCES DE PRESENCE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.attendance_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    academic_year_id UUID NOT NULL,
    class_id UUID NOT NULL,
    subject_id UUID,
    teacher_id UUID,
    session_date DATE NOT NULL,
    session_type TEXT NOT NULL DEFAULT 'daily'
        CHECK (session_type IN ('daily', 'subject', 'event', 'other')),
    start_time TIME,
    end_time TIME,
    title TEXT,
    notes TEXT,
    status TEXT NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'completed', 'validated', 'cancelled')),
    recorded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    validated_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    validated_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT attendance_session_class_fk
        FOREIGN KEY (class_id, school_id, academic_year_id)
        REFERENCES public.classes(id, school_id, academic_year_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_session_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_session_subject_fk
        FOREIGN KEY (subject_id, school_id)
        REFERENCES public.subjects(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_session_teacher_fk
        FOREIGN KEY (teacher_id, school_id)
        REFERENCES public.teachers(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_session_time_check
        CHECK (
            start_time IS NULL
            OR end_time IS NULL
            OR end_time > start_time
        ),

    CONSTRAINT attendance_session_validation_check
        CHECK (
            (status = 'validated' AND validated_at IS NOT NULL)
            OR
            (status <> 'validated' AND validated_at IS NULL)
        ),

    CONSTRAINT attendance_session_id_school_class_year_unique
        UNIQUE (id, school_id, class_id, academic_year_id)
);

-- ---------------------------------------------------------
-- 2. PRESENCE INDIVIDUELLE DES ELEVES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.attendance_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    attendance_session_id UUID NOT NULL,
    enrollment_id UUID NOT NULL,
    class_id UUID NOT NULL,
    academic_year_id UUID NOT NULL,
    status TEXT NOT NULL
        CHECK (status IN ('present', 'absent', 'late', 'excused')),
    minutes_late INTEGER NOT NULL DEFAULT 0
        CHECK (minutes_late >= 0),
    arrival_time TIME,
    departure_time TIME,
    comment TEXT,
    recorded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT attendance_record_session_fk
        FOREIGN KEY (
            attendance_session_id,
            school_id,
            class_id,
            academic_year_id
        )
        REFERENCES public.attendance_sessions(
            id,
            school_id,
            class_id,
            academic_year_id
        )
        ON DELETE RESTRICT,

    CONSTRAINT attendance_record_enrollment_fk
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
        )
        ON DELETE RESTRICT,

    CONSTRAINT attendance_record_late_check
        CHECK (
            (status = 'late' AND minutes_late > 0)
            OR
            (status <> 'late' AND minutes_late = 0)
        ),

    CONSTRAINT attendance_record_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT attendance_record_session_enrollment_unique
        UNIQUE (attendance_session_id, enrollment_id)
);

-- ---------------------------------------------------------
-- 3. JUSTIFICATIFS D'ABSENCE ET DE RETARD
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.attendance_justifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    attendance_record_id UUID NOT NULL,
    justification_type TEXT NOT NULL
        CHECK (justification_type IN (
            'medical',
            'family',
            'administrative',
            'transport',
            'other'
        )),
    description TEXT NOT NULL,
    document_url TEXT,
    submitted_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    reviewed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    review_status TEXT NOT NULL DEFAULT 'pending'
        CHECK (review_status IN ('pending', 'approved', 'rejected')),
    reviewed_at TIMESTAMPTZ,
    review_comment TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT attendance_justification_record_fk
        FOREIGN KEY (attendance_record_id, school_id)
        REFERENCES public.attendance_records(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_justification_review_check
        CHECK (
            (review_status = 'pending' AND reviewed_at IS NULL)
            OR
            (review_status <> 'pending' AND reviewed_at IS NOT NULL)
        )
);

-- ---------------------------------------------------------
-- 4. CATEGORIES DE DISCIPLINE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.discipline_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    name TEXT NOT NULL,
    description TEXT,
    severity TEXT NOT NULL DEFAULT 'minor'
        CHECK (severity IN ('minor', 'moderate', 'serious', 'critical')),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT discipline_category_name_unique
        UNIQUE (school_id, name),

    CONSTRAINT discipline_category_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 5. INCIDENTS DISCIPLINAIRES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.discipline_incidents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    student_id UUID NOT NULL,
    enrollment_id UUID,
    class_id UUID,
    academic_year_id UUID NOT NULL,
    category_id UUID,
    incident_date DATE NOT NULL,
    incident_time TIME,
    location TEXT,
    description TEXT NOT NULL,
    witnesses TEXT,
    reported_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    status TEXT NOT NULL DEFAULT 'reported'
        CHECK (status IN (
            'reported',
            'under_review',
            'resolved',
            'dismissed'
        )),
    resolution_notes TEXT,
    resolved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    resolved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT discipline_incident_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT discipline_incident_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id, student_id)
        REFERENCES public.enrollments(id, school_id, student_id)
        ON DELETE RESTRICT,

    CONSTRAINT discipline_incident_class_fk
        FOREIGN KEY (class_id, school_id, academic_year_id)
        REFERENCES public.classes(id, school_id, academic_year_id)
        ON DELETE RESTRICT,

    CONSTRAINT discipline_incident_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT discipline_incident_category_fk
        FOREIGN KEY (category_id, school_id)
        REFERENCES public.discipline_categories(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT discipline_incident_resolution_check
        CHECK (
            (status IN ('resolved', 'dismissed') AND resolved_at IS NOT NULL)
            OR
            (status NOT IN ('resolved', 'dismissed') AND resolved_at IS NULL)
        ),

    CONSTRAINT discipline_incident_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 6. MESURES ET SANCTIONS DISCIPLINAIRES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.discipline_actions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    incident_id UUID NOT NULL,
    action_type TEXT NOT NULL
        CHECK (action_type IN (
            'warning',
            'reprimand',
            'detention',
            'suspension',
            'expulsion',
            'parent_meeting',
            'community_service',
            'other'
        )),
    description TEXT NOT NULL,
    start_date DATE,
    end_date DATE,
    status TEXT NOT NULL DEFAULT 'proposed'
        CHECK (status IN ('proposed', 'approved', 'completed', 'cancelled')),
    proposed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    approved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT discipline_action_incident_fk
        FOREIGN KEY (incident_id, school_id)
        REFERENCES public.discipline_incidents(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT discipline_action_dates_check
        CHECK (
            start_date IS NULL
            OR end_date IS NULL
            OR end_date >= start_date
        ),

    CONSTRAINT discipline_action_approval_check
        CHECK (
            (status = 'approved' AND approved_at IS NOT NULL)
            OR
            (status <> 'approved' AND approved_at IS NULL)
        )
);

-- ---------------------------------------------------------
-- 7. SUIVI DU COMPORTEMENT POSITIF
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.student_behavior_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    student_id UUID NOT NULL,
    enrollment_id UUID,
    academic_year_id UUID NOT NULL,
    record_date DATE NOT NULL DEFAULT CURRENT_DATE,
    behavior_type TEXT NOT NULL
        CHECK (behavior_type IN (
            'encouragement',
            'congratulation',
            'leadership',
            'helpfulness',
            'improvement',
            'other'
        )),
    description TEXT NOT NULL,
    points INTEGER NOT NULL DEFAULT 0,
    recorded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT behavior_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT behavior_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id, student_id)
        REFERENCES public.enrollments(id, school_id, student_id)
        ON DELETE RESTRICT,

    CONSTRAINT behavior_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id)
        ON DELETE RESTRICT
);

-- ---------------------------------------------------------
-- 8. RENDEZ-VOUS AVEC LES PARENTS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.parent_meetings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    student_id UUID NOT NULL,
    enrollment_id UUID,
    incident_id UUID,
    meeting_date DATE NOT NULL,
    meeting_time TIME,
    location TEXT,
    subject TEXT NOT NULL,
    notes TEXT,
    outcome TEXT,
    status TEXT NOT NULL DEFAULT 'scheduled'
        CHECK (status IN ('scheduled', 'completed', 'cancelled', 'missed')),
    organized_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT parent_meeting_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT parent_meeting_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id, student_id)
        REFERENCES public.enrollments(id, school_id, student_id)
        ON DELETE RESTRICT,

    CONSTRAINT parent_meeting_incident_fk
        FOREIGN KEY (incident_id, school_id)
        REFERENCES public.discipline_incidents(id, school_id)
        ON DELETE RESTRICT
);

-- ---------------------------------------------------------
-- 9. HISTORIQUE DES MODIFICATIONS DE PRESENCE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.attendance_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    attendance_record_id UUID NOT NULL,
    old_status TEXT,
    new_status TEXT NOT NULL
        CHECK (new_status IN ('present', 'absent', 'late', 'excused')),
    old_minutes_late INTEGER,
    new_minutes_late INTEGER NOT NULL DEFAULT 0,
    change_reason TEXT,
    changed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT attendance_history_record_fk
        FOREIGN KEY (attendance_record_id, school_id)
        REFERENCES public.attendance_records(id, school_id)
        ON DELETE RESTRICT
);

-- ---------------------------------------------------------
-- 10. INDEX
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_attendance_sessions_school_date
    ON public.attendance_sessions(school_id, session_date);

CREATE INDEX IF NOT EXISTS idx_attendance_sessions_class_year
    ON public.attendance_sessions(school_id, class_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_attendance_records_enrollment
    ON public.attendance_records(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_attendance_records_session
    ON public.attendance_records(school_id, attendance_session_id);

CREATE INDEX IF NOT EXISTS idx_attendance_records_status
    ON public.attendance_records(school_id, status);

CREATE INDEX IF NOT EXISTS idx_attendance_justifications_status
    ON public.attendance_justifications(school_id, review_status);

CREATE INDEX IF NOT EXISTS idx_discipline_incidents_student_date
    ON public.discipline_incidents(school_id, student_id, incident_date DESC);

CREATE INDEX IF NOT EXISTS idx_discipline_incidents_status
    ON public.discipline_incidents(school_id, status);

CREATE INDEX IF NOT EXISTS idx_discipline_actions_incident
    ON public.discipline_actions(school_id, incident_id);

CREATE INDEX IF NOT EXISTS idx_behavior_student_date
    ON public.student_behavior_records(school_id, student_id, record_date DESC);

CREATE INDEX IF NOT EXISTS idx_parent_meetings_student_date
    ON public.parent_meetings(school_id, student_id, meeting_date);

CREATE INDEX IF NOT EXISTS idx_attendance_history_record
    ON public.attendance_history(school_id, attendance_record_id, changed_at DESC);

-- ---------------------------------------------------------
-- 11. UPDATED_AT TRIGGERS
-- ---------------------------------------------------------

DROP TRIGGER IF EXISTS trg_attendance_sessions_updated_at
    ON public.attendance_sessions;

CREATE TRIGGER trg_attendance_sessions_updated_at
BEFORE UPDATE ON public.attendance_sessions
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_attendance_records_updated_at
    ON public.attendance_records;

CREATE TRIGGER trg_attendance_records_updated_at
BEFORE UPDATE ON public.attendance_records
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_attendance_justifications_updated_at
    ON public.attendance_justifications;

CREATE TRIGGER trg_attendance_justifications_updated_at
BEFORE UPDATE ON public.attendance_justifications
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_discipline_categories_updated_at
    ON public.discipline_categories;

CREATE TRIGGER trg_discipline_categories_updated_at
BEFORE UPDATE ON public.discipline_categories
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_discipline_incidents_updated_at
    ON public.discipline_incidents;

CREATE TRIGGER trg_discipline_incidents_updated_at
BEFORE UPDATE ON public.discipline_incidents
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_discipline_actions_updated_at
    ON public.discipline_actions;

CREATE TRIGGER trg_discipline_actions_updated_at
BEFORE UPDATE ON public.discipline_actions
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_parent_meetings_updated_at
    ON public.parent_meetings;

CREATE TRIGGER trg_parent_meetings_updated_at
BEFORE UPDATE ON public.parent_meetings
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

COMMIT;
