
BEGIN;

-- =========================================================
-- CECILIA SCHOOL MANAGER
-- MIGRATION 006 : ATTENDANCE AND DISCIPLINE
-- Presences, absences, retards et discipline
-- PostgreSQL / Supabase
-- =========================================================

-- ---------------------------------------------------------
-- 1. SEANCES DE PRESENCE
-- Une feuille de presence par classe, date et seance.
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.attendance_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    academic_year_id UUID NOT NULL,
    class_id UUID NOT NULL,

    session_date DATE NOT NULL,
    session_name TEXT NOT NULL DEFAULT 'Journée complète',

    start_time TIME,
    end_time TIME,

    status TEXT NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'completed', 'validated', 'cancelled')),

    notes TEXT,

    recorded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    validated_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    validated_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT attendance_session_class_fk
        FOREIGN KEY (class_id, school_id, academic_year_id)
        REFERENCES public.classes(id, school_id, academic_year_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_session_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id)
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

    CONSTRAINT attendance_session_unique
        UNIQUE (school_id, class_id, session_date, session_name),

    CONSTRAINT attendance_session_id_school_unique
        UNIQUE (id, school_id, class_id, academic_year_id)
);

-- ---------------------------------------------------------
-- 2. ENREGISTREMENT DES PRESENCES DES ELEVES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.attendance_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,
    attendance_session_id UUID NOT NULL,

    student_id UUID NOT NULL,
    enrollment_id UUID NOT NULL,

    class_id UUID NOT NULL,
    academic_year_id UUID NOT NULL,

    attendance_status TEXT NOT NULL
        DEFAULT 'present'
        CHECK (attendance_status IN (
            'present',
            'absent',
            'late',
            'excused',
            'left_early'
        )),

    arrival_time TIME,
    departure_time TIME,

    lateness_minutes INTEGER NOT NULL DEFAULT 0
        CHECK (lateness_minutes >= 0),

    absence_reason TEXT,
    justification_details TEXT,
    justification_document_url TEXT,

    is_justified BOOLEAN NOT NULL DEFAULT FALSE,

    recorded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,

    updated_by UUID REFERENCES public.users(id) ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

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
            student_id,
            class_id,
            academic_year_id
        )
        REFERENCES public.enrollments(
            id,
            school_id,
            student_id,
            class_id,
            academic_year_id
        )
        ON DELETE RESTRICT,

    CONSTRAINT attendance_record_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_record_lateness_check
        CHECK (
            (attendance_status = 'late' AND lateness_minutes > 0)
            OR
            (attendance_status <> 'late' AND lateness_minutes = 0)
        ),

    CONSTRAINT attendance_record_justification_check
        CHECK (
            is_justified = FALSE
            OR attendance_status IN ('absent', 'late', 'left_early')
        ),

    CONSTRAINT attendance_record_unique
        UNIQUE (attendance_session_id, enrollment_id),

    CONSTRAINT attendance_record_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 3. HISTORIQUE DES MODIFICATIONS DE PRESENCE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.attendance_record_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,
    attendance_record_id UUID NOT NULL,

    old_status TEXT,
    new_status TEXT NOT NULL,

    old_lateness_minutes INTEGER,
    new_lateness_minutes INTEGER,

    change_reason TEXT NOT NULL,

    changed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,

    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT attendance_history_record_fk
        FOREIGN KEY (attendance_record_id, school_id)
        REFERENCES public.attendance_records(id, school_id)
        ON DELETE RESTRICT
);

-- ---------------------------------------------------------
-- 4. INCIDENTS DISCIPLINAIRES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.discipline_incidents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    student_id UUID NOT NULL,
    enrollment_id UUID NOT NULL,
    academic_year_id UUID NOT NULL,

    incident_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    incident_type TEXT NOT NULL
        CHECK (incident_type IN (
            'misconduct',
            'violence',
            'bullying',
            'disrespect',
            'cheating',
            'property_damage',
            'unauthorized_absence',
            'repeated_lateness',
            'other'
        )),

    severity TEXT NOT NULL DEFAULT 'minor'
        CHECK (severity IN (
            'minor',
            'moderate',
            'serious',
            'critical'
        )),

    title TEXT NOT NULL,
    description TEXT NOT NULL,

    location TEXT,

    reported_by UUID REFERENCES public.users(id) ON DELETE SET NULL,

    witnesses TEXT,

    status TEXT NOT NULL DEFAULT 'reported'
        CHECK (status IN (
            'reported',
            'under_review',
            'resolved',
            'closed',
            'dismissed'
        )),

    resolution_notes TEXT,

    resolved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    resolved_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT discipline_incident_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT discipline_incident_enrollment_fk
        FOREIGN KEY (
            enrollment_id,
            school_id,
            student_id,
            academic_year_id
        )
        REFERENCES public.enrollments(
            id,
            school_id,
            student_id,
            academic_year_id
        )
        ON DELETE RESTRICT,

    CONSTRAINT discipline_incident_resolution_check
        CHECK (
            (status IN ('resolved', 'closed', 'dismissed')
                AND resolved_at IS NOT NULL)
            OR
            (status NOT IN ('resolved', 'closed', 'dismissed')
                AND resolved_at IS NULL)
        ),

    CONSTRAINT discipline_incident_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 5. SANCTIONS ET MESURES EDUCATIVES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.discipline_actions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,
    incident_id UUID NOT NULL,

    student_id UUID NOT NULL,
    enrollment_id UUID NOT NULL,

    action_type TEXT NOT NULL
        CHECK (action_type IN (
            'warning',
            'reprimand',
            'detention',
            'parent_meeting',
            'temporary_suspension',
            'restitution',
            'counseling',
            'community_service',
            'encouragement',
            'other'
        )),

    description TEXT NOT NULL,

    start_date DATE,
    end_date DATE,

    status TEXT NOT NULL DEFAULT 'planned'
        CHECK (status IN (
            'planned',
            'in_progress',
            'completed',
            'cancelled'
        )),

    assigned_by UUID REFERENCES public.users(id) ON DELETE SET NULL,

    completed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    completed_at TIMESTAMPTZ,

    parent_notified BOOLEAN NOT NULL DEFAULT FALSE,
    parent_notified_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT discipline_action_incident_fk
        FOREIGN KEY (incident_id, school_id)
        REFERENCES public.discipline_incidents(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT discipline_action_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT discipline_action_enrollment_fk
        FOREIGN KEY (
            enrollment_id,
            school_id,
            student_id
        )
        REFERENCES public.enrollments(
            id,
            school_id,
            student_id
        )
        ON DELETE RESTRICT,

    CONSTRAINT discipline_action_dates_check
        CHECK (
            start_date IS NULL
            OR end_date IS NULL
            OR end_date >= start_date
        ),

    CONSTRAINT discipline_action_completion_check
        CHECK (
            (status = 'completed' AND completed_at IS NOT NULL)
            OR
            (status <> 'completed' AND completed_at IS NULL)
        ),

    CONSTRAINT discipline_action_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 6. COMMUNICATION AVEC LES PARENTS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.parent_school_contacts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,

    student_id UUID NOT NULL,
    enrollment_id UUID NOT NULL,

    incident_id UUID,

    contact_type TEXT NOT NULL
        CHECK (contact_type IN (
            'absence_notification',
            'lateness_notification',
            'discipline_notification',
            'meeting_request',
            'meeting_summary',
            'general_information',
            'other'
        )),

    contact_method TEXT NOT NULL
        CHECK (contact_method IN (
            'phone',
            'sms',
            'email',
            'whatsapp',
            'in_person',
            'letter',
            'other'
        )),

    contact_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    contact_person_name TEXT,
    contact_person_phone TEXT,

    subject TEXT NOT NULL,
    message TEXT,

    outcome TEXT,

    status TEXT NOT NULL DEFAULT 'completed'
        CHECK (status IN (
            'planned',
            'completed',
            'no_answer',
            'cancelled'
        )),

    recorded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT parent_contact_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT parent_contact_enrollment_fk
        FOREIGN KEY (
            enrollment_id,
            school_id,
            student_id
        )
        REFERENCES public.enrollments(
            id,
            school_id,
            student_id
        )
        ON DELETE RESTRICT,

    CONSTRAINT parent_contact_incident_fk
        FOREIGN KEY (incident_id, school_id)
        REFERENCES public.discipline_incidents(id, school_id)
        ON DELETE RESTRICT
);

-- ---------------------------------------------------------
-- 7. INDEX DE RECHERCHE ET DE STATISTIQUES
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_attendance_sessions_class_date
ON public.attendance_sessions(
    school_id,
    class_id,
    session_date DESC
);

CREATE INDEX IF NOT EXISTS idx_attendance_sessions_status
ON public.attendance_sessions(school_id, status);

CREATE INDEX IF NOT EXISTS idx_attendance_records_student
ON public.attendance_records(
    school_id,
    student_id,
    created_at DESC
);

CREATE INDEX IF NOT EXISTS idx_attendance_records_status
ON public.attendance_records(
    school_id,
    attendance_status
);

CREATE INDEX IF NOT EXISTS idx_attendance_records_enrollment
ON public.attendance_records(
    school_id,
    enrollment_id
);

CREATE INDEX IF NOT EXISTS idx_attendance_history_record
ON public.attendance_record_history(
    school_id,
    attendance_record_id,
    changed_at DESC
);

CREATE INDEX IF NOT EXISTS idx_discipline_incidents_student
ON public.discipline_incidents(
    school_id,
    student_id,
    incident_date DESC
);

CREATE INDEX IF NOT EXISTS idx_discipline_incidents_status
ON public.discipline_incidents(school_id, status);

CREATE INDEX IF NOT EXISTS idx_discipline_incidents_severity
ON public.discipline_incidents(school_id, severity);

CREATE INDEX IF NOT EXISTS idx_discipline_actions_incident
ON public.discipline_actions(school_id, incident_id);

CREATE INDEX IF NOT EXISTS idx_discipline_actions_student
ON public.discipline_actions(school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_parent_contacts_student
ON public.parent_school_contacts(
    school_id,
    student_id,
    contact_date DESC
);

-- ---------------------------------------------------------
-- 8. MISE A JOUR AUTOMATIQUE DES DATES
-- La fonction set_updated_at() est creee en 001.
-- ---------------------------------------------------------

DROP TRIGGER IF EXISTS trg_attendance_sessions_updated_at
ON public.attendance_sessions;

CREATE TRIGGER trg_attendance_sessions_updated_at
BEFORE UPDATE ON public.attendance_sessions
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_attendance_records_updated_at
ON public.attendance_records;

CREATE TRIGGER trg_attendance_records_updated_at
BEFORE UPDATE ON public.attendance_records
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_discipline_incidents_updated_at
ON public.discipline_incidents;

CREATE TRIGGER trg_discipline_incidents_updated_at
BEFORE UPDATE ON public.discipline_incidents
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_discipline_actions_updated_at
ON public.discipline_actions;

CREATE TRIGGER trg_discipline_actions_updated_at
BEFORE UPDATE ON public.discipline_actions
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

COMMIT;
