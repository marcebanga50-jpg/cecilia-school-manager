BEGIN;

-- 006 : PRESENCE ET DISCIPLINE

CREATE TABLE IF NOT EXISTS public.attendance_sessions (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
 academic_year_id UUID NOT NULL,
 class_id UUID NOT NULL,
 session_date DATE NOT NULL,
 session_name TEXT NOT NULL DEFAULT 'Journée complète',
 status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open','completed','validated','cancelled')),
 recorded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 validated_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 validated_at TIMESTAMPTZ,
 notes TEXT,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (academic_year_id, school_id) REFERENCES public.academic_years(id, school_id) ON DELETE RESTRICT,
 FOREIGN KEY (class_id, school_id, academic_year_id) REFERENCES public.classes(id, school_id, academic_year_id) ON DELETE RESTRICT,
 UNIQUE (school_id, class_id, session_date, session_name),
 UNIQUE (id, school_id, class_id, academic_year_id),
 CHECK ((status='validated' AND validated_at IS NOT NULL) OR (status<>'validated' AND validated_at IS NULL))
);

CREATE TABLE IF NOT EXISTS public.attendance_records (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL,
 attendance_session_id UUID NOT NULL,
 student_id UUID NOT NULL,
 enrollment_id UUID NOT NULL,
 class_id UUID NOT NULL,
 academic_year_id UUID NOT NULL,
 attendance_status TEXT NOT NULL DEFAULT 'present'
  CHECK (attendance_status IN ('present','absent','late','excused','left_early')),
 arrival_time TIME,
 departure_time TIME,
 lateness_minutes INTEGER NOT NULL DEFAULT 0 CHECK (lateness_minutes >= 0),
 absence_reason TEXT,
 justification_details TEXT,
 justification_document_url TEXT,
 is_justified BOOLEAN NOT NULL DEFAULT FALSE,
 recorded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 updated_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (attendance_session_id, school_id, class_id, academic_year_id)
  REFERENCES public.attendance_sessions(id, school_id, class_id, academic_year_id) ON DELETE RESTRICT,
 FOREIGN KEY (enrollment_id, school_id, class_id, academic_year_id)
  REFERENCES public.enrollments(id, school_id, class_id, academic_year_id) ON DELETE RESTRICT,
 FOREIGN KEY (student_id, school_id) REFERENCES public.students(id, school_id) ON DELETE RESTRICT,
 UNIQUE (attendance_session_id, enrollment_id),
 UNIQUE (id, school_id),
 CHECK ((attendance_status='late' AND lateness_minutes > 0) OR (attendance_status<>'late' AND lateness_minutes=0)),
 CHECK (NOT is_justified OR attendance_status IN ('absent','late','left_early'))
);

CREATE TABLE IF NOT EXISTS public.attendance_record_history (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL,
 attendance_record_id UUID NOT NULL,
 old_status TEXT,
 new_status TEXT NOT NULL,
 change_reason TEXT NOT NULL,
 changed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 changed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (attendance_record_id, school_id) REFERENCES public.attendance_records(id, school_id) ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS public.discipline_incidents (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
 student_id UUID NOT NULL,
 enrollment_id UUID NOT NULL,
 incident_date TIMESTAMPTZ NOT NULL DEFAULT now(),
 incident_type TEXT NOT NULL,
 severity TEXT NOT NULL DEFAULT 'minor' CHECK (severity IN ('minor','moderate','serious','critical')),
 title TEXT NOT NULL,
 description TEXT NOT NULL,
 location TEXT,
 reported_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 status TEXT NOT NULL DEFAULT 'reported' CHECK (status IN ('reported','under_review','resolved','closed','dismissed')),
 resolution_notes TEXT,
 resolved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 resolved_at TIMESTAMPTZ,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (student_id, school_id) REFERENCES public.students(id, school_id) ON DELETE RESTRICT,
 FOREIGN KEY (enrollment_id, school_id, student_id) REFERENCES public.enrollments(id, school_id, student_id) ON DELETE RESTRICT,
 UNIQUE (id, school_id),
 CHECK ((status IN ('resolved','closed','dismissed') AND resolved_at IS NOT NULL) OR (status NOT IN ('resolved','closed','dismissed') AND resolved_at IS NULL))
);

CREATE TABLE IF NOT EXISTS public.discipline_actions (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL,
 incident_id UUID NOT NULL,
 student_id UUID NOT NULL,
 enrollment_id UUID NOT NULL,
 action_type TEXT NOT NULL,
 description TEXT NOT NULL,
 start_date DATE,
 end_date DATE,
 status TEXT NOT NULL DEFAULT 'planned' CHECK (status IN ('planned','in_progress','completed','cancelled')),
 assigned_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 completed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 completed_at TIMESTAMPTZ,
 parent_notified BOOLEAN NOT NULL DEFAULT FALSE,
 parent_notified_at TIMESTAMPTZ,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (incident_id, school_id) REFERENCES public.discipline_incidents(id, school_id) ON DELETE RESTRICT,
 FOREIGN KEY (student_id, school_id) REFERENCES public.students(id, school_id) ON DELETE RESTRICT,
 FOREIGN KEY (enrollment_id, school_id, student_id) REFERENCES public.enrollments(id, school_id, student_id) ON DELETE RESTRICT,
 CHECK (end_date IS NULL OR start_date IS NULL OR end_date >= start_date),
 CHECK ((status='completed' AND completed_at IS NOT NULL) OR (status<>'completed' AND completed_at IS NULL))
);

CREATE TABLE IF NOT EXISTS public.parent_school_contacts (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL,
 student_id UUID NOT NULL,
 enrollment_id UUID NOT NULL,
 incident_id UUID,
 contact_type TEXT NOT NULL,
 contact_method TEXT NOT NULL,
 contact_date TIMESTAMPTZ NOT NULL DEFAULT now(),
 contact_person_name TEXT,
 contact_person_phone TEXT,
 subject TEXT NOT NULL,
 message TEXT,
 outcome TEXT,
 status TEXT NOT NULL DEFAULT 'completed' CHECK (status IN ('planned','completed','no_answer','cancelled')),
 recorded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (student_id, school_id) REFERENCES public.students(id, school_id) ON DELETE RESTRICT,
 FOREIGN KEY (enrollment_id, school_id, student_id) REFERENCES public.enrollments(id, school_id, student_id) ON DELETE RESTRICT,
 FOREIGN KEY (incident_id, school_id) REFERENCES public.discipline_incidents(id, school_id) ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS idx_attendance_sessions_school_date ON public.attendance_sessions(school_id, session_date DESC);
CREATE INDEX IF NOT EXISTS idx_attendance_records_school_student ON public.attendance_records(school_id, student_id);
CREATE INDEX IF NOT EXISTS idx_attendance_records_school_status ON public.attendance_records(school_id, attendance_status);
CREATE INDEX IF NOT EXISTS idx_discipline_incidents_school_student ON public.discipline_incidents(school_id, student_id, incident_date DESC);
CREATE INDEX IF NOT EXISTS idx_discipline_actions_school_status ON public.discipline_actions(school_id, status);
CREATE INDEX IF NOT EXISTS idx_parent_school_contacts_student ON public.parent_school_contacts(school_id, student_id, contact_date DESC);

DO $$
DECLARE t TEXT;
BEGIN
 FOREACH t IN ARRAY ARRAY['attendance_sessions','attendance_records','discipline_incidents','discipline_actions'] LOOP
  EXECUTE format('DROP TRIGGER IF EXISTS %I ON public.%I', 'trg_'||t||'_updated_at', t);
  EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.set_updated_at()', 'trg_'||t||'_updated_at', t);
 END LOOP;
END $$;

COMMIT;
