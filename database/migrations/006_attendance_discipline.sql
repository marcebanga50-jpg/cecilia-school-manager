
BEGIN;

-- =====================================================
-- 006 : PRESENCES, ABSENCES, RETARDS ET DISCIPLINE
-- CECILIA SCHOOL MANAGER
-- =====================================================

-- 1. SESSIONS DE PRESENCE
CREATE TABLE IF NOT EXISTS public.attendance_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    academic_year_id UUID NOT NULL,
    class_id UUID NOT NULL,
    session_date DATE NOT NULL,
    session_type VARCHAR(30) NOT NULL DEFAULT 'daily'
        CHECK (session_type IN (
            'daily',
            'morning',
            'afternoon',
            'course',
            'event',
            'other'
        )),
    subject_id UUID,
    teacher_id UUID,
    start_time TIME,
    end_time TIME,
    notes TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'completed', 'validated')),
    recorded_by UUID REFERENCES public.users(id),
    validated_by UUID REFERENCES public.users(id),
    validated_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT attendance_session_class_fk
        FOREIGN KEY (class_id, school_id, academic_year_id)
        REFERENCES public.classes(id, school_id, academic_year_id),

    CONSTRAINT attendance_session_subject_fk
        FOREIGN KEY (subject_id, school_id)
        REFERENCES public.subjects(id, school_id),

    CONSTRAINT attendance_session_teacher_fk
        FOREIGN KEY (teacher_id, school_id)
        REFERENCES public.teachers(id, school_id),

    CONSTRAINT attendance_session_id_school_class_year_unique
        UNIQUE (id, school_id, class_id, academic_year_id),

    CONSTRAINT attendance_session_time_check
        CHECK (
            start_time IS NULL
            OR end_time IS NULL
            OR end_time > start_time
        )
);


-- 2. PRESENCES ET ABSENCES DES ELEVES
-- La contrainte supplementaire sur enrollments
-- garantit que l'inscription appartient a la classe
-- et a l'annee de la session.

ALTER TABLE public.enrollments
ADD CONSTRAINT enrollments_id_school_class_year_unique
UNIQUE (id, school_id, class_id, academic_year_id);


CREATE TABLE IF NOT EXISTS public.attendance_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    session_id UUID NOT NULL,
    enrollment_id UUID NOT NULL,
    class_id UUID NOT NULL,
    academic_year_id UUID NOT NULL,
    attendance_status VARCHAR(20) NOT NULL
        CHECK (attendance_status IN (
            'present',
            'absent',
            'late',
            'excused'
        )),
    arrival_time TIME,
    departure_time TIME,
    minutes_late INTEGER NOT NULL DEFAULT 0
        CHECK (minutes_late >= 0),
    comment TEXT,
    recorded_by UUID REFERENCES public.users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT attendance_record_session_fk
        FOREIGN KEY (
            session_id, school_id, class_id, academic_year_id
        )
        REFERENCES public.attendance_sessions(
            id, school_id, class_id, academic_year_id
        ),

    CONSTRAINT attendance_record_enrollment_fk
        FOREIGN KEY (
            enrollment_id, school_id, class_id, academic_year_id
        )
        REFERENCES public.enrollments(
            id, school_id, class_id, academic_year_id
        ),

    CONSTRAINT attendance_record_unique
        UNIQUE (session_id, enrollment_id),

    CONSTRAINT attendance_record_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT attendance_record_late_check
        CHECK (
            attendance_status = 'late'
            OR minutes_late = 0
        )
);


-- 3. JUSTIFICATIONS DES ABSENCES ET RETARDS
CREATE TABLE IF NOT EXISTS public.attendance_justifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    attendance_record_id UUID NOT NULL,
    justification_reason TEXT NOT NULL,
    supporting_document_url TEXT,
    submitted_by_name VARCHAR(200),
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    review_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (review_status IN (
            'pending',
            'accepted',
            'rejected'
        )),
    reviewed_by UUID REFERENCES public.users(id),
    reviewed_at TIMESTAMPTZ,
    review_comment TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT attendance_justification_record_fk
        FOREIGN KEY (attendance_record_id, school_id)
        REFERENCES public.attendance_records(id, school_id)
);


-- 4. CATEGORIES DISCIPLINAIRES
CREATE TABLE IF NOT EXISTS public.discipline_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    category_name VARCHAR(100) NOT NULL,
    category_type VARCHAR(20) NOT NULL
        CHECK (category_type IN (
            'incident',
            'positive_behavior',
            'other'
        )),
    description TEXT,
    severity_level INTEGER
        CHECK (
            severity_level IS NULL
            OR severity_level BETWEEN 1 AND 5
        ),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT discipline_category_unique
        UNIQUE (school_id, category_name),

    CONSTRAINT discipline_category_id_school_unique
        UNIQUE (id, school_id)
);


-- 5. INCIDENTS ET OBSERVATIONS
CREATE TABLE IF NOT EXISTS public.discipline_incidents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    enrollment_id UUID NOT NULL,
    class_id UUID,
    academic_year_id UUID,
    category_id UUID,
    incident_date DATE NOT NULL,
    incident_time TIME,
    location VARCHAR(150),
    description TEXT NOT NULL,
    witnesses TEXT,
    reported_by UUID REFERENCES public.users(id),
    status VARCHAR(20) NOT NULL DEFAULT 'reported'
        CHECK (status IN (
            'reported',
            'under_review',
            'resolved',
            'closed'
        )),
    parent_notified BOOLEAN NOT NULL DEFAULT FALSE,
    parent_notified_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT discipline_incident_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id)
        REFERENCES public.enrollments(id, school_id),

    CONSTRAINT discipline_incident_category_fk
        FOREIGN KEY (category_id, school_id)
        REFERENCES public.discipline_categories(id, school_id)
);


-- 6. MESURES DISCIPLINAIRES ET SANCTIONS
CREATE TABLE IF NOT EXISTS public.discipline_actions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    incident_id UUID NOT NULL,
    action_type VARCHAR(40) NOT NULL
        CHECK (action_type IN (
            'warning',
            'reprimand',
            'detention',
            'community_service',
            'parent_meeting',
            'temporary_suspension',
            'other'
        )),
    action_description TEXT NOT NULL,
    start_date DATE,
    end_date DATE,
    decision_reason TEXT,
    decided_by UUID REFERENCES public.users(id),
    parent_informed BOOLEAN NOT NULL DEFAULT FALSE,
    parent_informed_at TIMESTAMPTZ,
    status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (status IN (
            'pending',
            'active',
            'completed',
            'cancelled'
        )),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT discipline_action_incident_fk
        FOREIGN KEY (incident_id, school_id)
        REFERENCES public.discipline_incidents(id, school_id),

    CONSTRAINT discipline_action_dates_check
        CHECK (
            end_date IS NULL
            OR start_date IS NULL
            OR end_date >= start_date
        )
);


-- 7. COMPORTEMENTS POSITIFS ET ENCOURAGEMENTS
CREATE TABLE IF NOT EXISTS public.student_behavior_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    enrollment_id UUID NOT NULL,
    category_id UUID,
    behavior_date DATE NOT NULL,
    description TEXT NOT NULL,
    points INTEGER NOT NULL DEFAULT 0,
    recorded_by UUID REFERENCES public.users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT behavior_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id)
        REFERENCES public.enrollments(id, school_id),

    CONSTRAINT behavior_category_fk
        FOREIGN KEY (category_id, school_id)
        REFERENCES public.discipline_categories(id, school_id)
);


-- 8. CONVOCATIONS ET RENCONTRES AVEC LES PARENTS
CREATE TABLE IF NOT EXISTS public.parent_meetings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    enrollment_id UUID NOT NULL,
    incident_id UUID,
    meeting_subject VARCHAR(200) NOT NULL,
    meeting_reason TEXT,
    scheduled_date DATE NOT NULL,
    scheduled_time TIME,
    location VARCHAR(150),
    parent_name VARCHAR(200),
    parent_phone VARCHAR(30),
    organized_by UUID REFERENCES public.users(id),
    meeting_status VARCHAR(20) NOT NULL DEFAULT 'scheduled'
        CHECK (meeting_status IN (
            'scheduled',
            'confirmed',
            'completed',
            'cancelled',
            'missed'
        )),
    meeting_notes TEXT,
    follow_up_actions TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT parent_meeting_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id)
        REFERENCES public.enrollments(id, school_id),

    CONSTRAINT parent_meeting_incident_fk
        FOREIGN KEY (incident_id, school_id)
        REFERENCES public.discipline_incidents(id, school_id)
);


-- 9. HISTORIQUE DES MODIFICATIONS DE PRESENCE
CREATE TABLE IF NOT EXISTS public.attendance_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    attendance_record_id UUID NOT NULL,
    previous_status VARCHAR(20),
    new_status VARCHAR(20) NOT NULL,
    change_reason TEXT,
    changed_by UUID REFERENCES public.users(id),
    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT attendance_history_record_fk
        FOREIGN KEY (attendance_record_id, school_id)
        REFERENCES public.attendance_records(id, school_id)
);


-- 10. INDEX DE RECHERCHE
CREATE INDEX IF NOT EXISTS idx_attendance_sessions_class_date
ON public.attendance_sessions(school_id, class_id, session_date);

CREATE INDEX IF NOT EXISTS idx_attendance_records_enrollment
ON public.attendance_records(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_attendance_records_session
ON public.attendance_records(school_id, session_id);

CREATE INDEX IF NOT EXISTS idx_attendance_justifications_status
ON public.attendance_justifications(school_id, review_status);

CREATE INDEX IF NOT EXISTS idx_discipline_incidents_student
ON public.discipline_incidents(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_discipline_incidents_date
ON public.discipline_incidents(school_id, incident_date);

CREATE INDEX IF NOT EXISTS idx_discipline_actions_incident
ON public.discipline_actions(school_id, incident_id);

CREATE INDEX IF NOT EXISTS idx_behavior_records_student
ON public.student_behavior_records(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_parent_meetings_date
ON public.parent_meetings(school_id, scheduled_date);

CREATE INDEX IF NOT EXISTS idx_attendance_history_record
ON public.attendance_history(school_id, attendance_record_id);


-- 11. MISE A JOUR AUTOMATIQUE DES DATES
DROP TRIGGER IF EXISTS update_attendance_sessions_updated_at
ON public.attendance_sessions;

CREATE TRIGGER update_attendance_sessions_updated_at
BEFORE UPDATE ON public.attendance_sessions
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_attendance_records_updated_at
ON public.attendance_records;

CREATE TRIGGER update_attendance_records_updated_at
BEFORE UPDATE ON public.attendance_records
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_discipline_incidents_updated_at
ON public.discipline_incidents;

CREATE TRIGGER update_discipline_incidents_updated_at
BEFORE UPDATE ON public.discipline_incidents
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_parent_meetings_updated_at
ON public.parent_meetings;

CREATE TRIGGER update_parent_meetings_updated_at
BEFORE UPDATE ON public.parent_meetings
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

COMMIT;

