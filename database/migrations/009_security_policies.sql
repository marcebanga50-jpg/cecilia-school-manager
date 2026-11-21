BEGIN;

-- SECURITY DEFINER helpers used by RLS. No generic school-member write access.
CREATE OR REPLACE FUNCTION public.is_active_school_member(p_school_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL STABLE SECURITY DEFINER SET search_path = ''
AS $$
 SELECT EXISTS (
  SELECT 1 FROM public.school_memberships sm
  JOIN public.users u ON u.id = sm.user_id
  WHERE sm.school_id = p_school_id
    AND sm.user_id = auth.uid()
    AND sm.membership_status = 'active'
    AND u.account_status = 'active'
 );
$$;
REVOKE ALL ON FUNCTION public.is_active_school_member(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_active_school_member(UUID) TO authenticated;

-- Enable RLS for every tenant-owned table. Policies are created below
-- with explicit module permissions; tables not mapped remain inaccessible
-- to authenticated clients until an explicit policy is added.
DO $$
DECLARE r RECORD;
BEGIN
 FOR r IN
  SELECT DISTINCT c.relname
  FROM pg_class c
  JOIN pg_namespace n ON n.oid = c.relnamespace
  JOIN pg_attribute a ON a.attrelid = c.oid
  WHERE n.nspname = 'public' AND c.relkind = 'r'
    AND a.attname = 'school_id' AND a.attnum > 0 AND NOT a.attisdropped
 LOOP
  EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', r.relname);
  EXECUTE format('ALTER TABLE public.%I FORCE ROW LEVEL SECURITY', r.relname);
 END LOOP;
END $$;

-- Policy factory: distinct read/create/update/delete permissions.
CREATE OR REPLACE FUNCTION public.install_school_table_policies(
 p_table TEXT, p_read TEXT, p_create TEXT, p_update TEXT, p_delete TEXT
) RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
 EXECUTE format('DROP POLICY IF EXISTS csm_read ON public.%I', p_table);
 EXECUTE format('DROP POLICY IF EXISTS csm_insert ON public.%I', p_table);
 EXECUTE format('DROP POLICY IF EXISTS csm_update ON public.%I', p_table);
 EXECUTE format('DROP POLICY IF EXISTS csm_delete ON public.%I', p_table);
 IF p_read IS NOT NULL THEN
  EXECUTE format('CREATE POLICY csm_read ON public.%I FOR SELECT TO authenticated USING (public.has_school_permission(school_id, %L))', p_table, p_read);
 END IF;
 IF p_create IS NOT NULL THEN
  EXECUTE format('CREATE POLICY csm_insert ON public.%I FOR INSERT TO authenticated WITH CHECK (public.has_school_permission(school_id, %L))', p_table, p_create);
 END IF;
 IF p_update IS NOT NULL THEN
  EXECUTE format('CREATE POLICY csm_update ON public.%I FOR UPDATE TO authenticated USING (public.has_school_permission(school_id, %L)) WITH CHECK (public.has_school_permission(school_id, %L))', p_table, p_update, p_update);
 END IF;
 IF p_delete IS NOT NULL THEN
  EXECUTE format('CREATE POLICY csm_delete ON public.%I FOR DELETE TO authenticated USING (public.has_school_permission(school_id, %L))', p_table, p_delete);
 END IF;
END; $$;

-- School-owned business tables. Sensitive delete permissions are deliberately
-- not granted by default; archival/cancellation workflows should be used.
DO $$
DECLARE x RECORD;
BEGIN
 FOR x IN SELECT * FROM (VALUES
  ('students','students.view','students.create','students.edit',NULL),
  ('guardians','students.view','students.create','students.edit',NULL),
  ('student_guardians','students.view','students.create','students.edit',NULL),
  ('enrollments','enrollments.view','enrollments.create','enrollments.edit',NULL),
  ('enrollment_documents','enrollments.view','enrollments.create','enrollments.edit',NULL),
  ('student_transfers','enrollments.view','enrollments.create','enrollments.edit',NULL),
  ('academic_years','classes.view','classes.create','classes.edit',NULL),
  ('grade_levels','classes.view','classes.create','classes.edit',NULL),
  ('teachers','teachers.view','teachers.create','teachers.edit',NULL),
  ('classes','classes.view','classes.create','classes.edit',NULL),
  ('subjects','classes.view','classes.create','classes.edit',NULL),
  ('curriculum_subjects','classes.view','classes.create','classes.edit',NULL),
  ('teacher_assignments','teachers.view','teachers.create','teachers.edit',NULL),
  ('assessment_periods','grades.view','grades.create','grades.edit',NULL),
  ('assessment_types','grades.view','grades.create','grades.edit',NULL),
  ('assessments','grades.view','grades.create','grades.edit',NULL),
  ('grade_records','grades.view','grades.create','grades.edit',NULL),
  ('grading_scales','grades.view','grades.create','grades.edit',NULL),
  ('grade_mentions','grades.view','grades.create','grades.edit',NULL),
  ('report_cards','reports.view','reports.create','reports.validate',NULL),
  ('report_card_subjects','reports.view','reports.create','reports.validate',NULL),
  ('report_card_history','reports.view',NULL,NULL,NULL),
  ('attendance_sessions','attendance.view','attendance.create','attendance.edit',NULL),
  ('attendance_records','attendance.view','attendance.create','attendance.edit',NULL),
  ('attendance_record_history','attendance.view',NULL,NULL,NULL),
  ('discipline_incidents','discipline.view','discipline.manage','discipline.manage',NULL),
  ('discipline_actions','discipline.view','discipline.sanction','discipline.sanction',NULL),
  ('parent_school_contacts','discipline.view','discipline.manage','discipline.manage',NULL),
  ('fee_types','finance.view','finance.create_invoice','finance.create_invoice',NULL),
  ('fee_schedules','finance.view','finance.create_invoice','finance.create_invoice',NULL),
  ('invoices','finance.view','finance.create_invoice','finance.create_invoice',NULL),
  ('invoice_items','finance.view','finance.create_invoice','finance.create_invoice',NULL),
  ('student_financial_aid','finance.view','finance.create_invoice','finance.create_invoice',NULL),
  ('payments','finance.view','finance.create_payment','finance.create_payment',NULL),
  ('payment_allocations','finance.view','finance.create_payment','finance.create_payment',NULL),
  ('payment_receipts','finance.view','finance.create_payment',NULL,NULL),
  ('expense_categories','finance.view','finance.manage_expenses','finance.manage_expenses',NULL),
  ('expenses','finance.view','finance.manage_expenses','finance.manage_expenses',NULL),
  ('cash_sessions','finance.view','finance.manage_cash','finance.manage_cash',NULL),
  ('cash_transactions','finance.view','finance.manage_cash','finance.manage_cash',NULL),
  ('payment_refunds','finance.view','finance.refund','finance.refund',NULL),
  ('sync_devices','users.view','users.manage','users.manage',NULL),
  ('sync_operations','users.view','users.manage','users.manage',NULL),
  ('sync_cursors','users.view','users.manage','users.manage',NULL),
  ('sync_conflicts','users.view','users.manage','users.manage',NULL),
  ('sync_logs','audit.view','users.manage',NULL,NULL),
  ('sync_files','students.view','students.create','students.edit',NULL),
  ('offline_license_cache','settings.view','settings.manage','settings.manage',NULL),
  ('school_settings','settings.view','settings.manage','settings.manage',NULL)
 ) AS t(tbl,rd,ins,upd,del)
 LOOP
  IF to_regclass(format('public.%I', x.tbl)) IS NOT NULL THEN
   PERFORM public.install_school_table_policies(x.tbl,x.rd,x.ins,x.upd,x.del);
  END IF;
 END LOOP;
END $$;

-- School records: only members may read; settings permission controls changes.
ALTER TABLE public.schools ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.schools FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS school_member_access ON public.schools;
DROP POLICY IF EXISTS school_member_update ON public.schools;
CREATE POLICY school_member_read ON public.schools
 FOR SELECT TO authenticated USING (public.is_active_school_member(id));
CREATE POLICY school_member_update ON public.schools
 FOR UPDATE TO authenticated USING (public.has_school_permission(id,'settings.manage'))
 WITH CHECK (public.has_school_permission(id,'settings.manage'));

-- User profiles: self-read and self-update only. Sensitive account status
-- changes must be performed through trusted administrative server logic.
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.users FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS user_self_access ON public.users;
DROP POLICY IF EXISTS user_self_update ON public.users;
CREATE POLICY user_self_read ON public.users FOR SELECT TO authenticated
 USING (id = auth.uid());
CREATE POLICY user_self_update ON public.users FOR UPDATE TO authenticated
 USING (id = auth.uid()) WITH CHECK (id = auth.uid());

-- Audit logs are append-only from trusted server code and readable only
-- by users with the explicit audit permission.
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS audit_log_read ON public.audit_logs;
DROP POLICY IF EXISTS school_member_access ON public.audit_logs;
CREATE POLICY audit_log_read ON public.audit_logs FOR SELECT TO authenticated
 USING (public.has_school_permission(school_id,'audit.view'));

-- Global permissions catalogue is read-only for authenticated users.
ALTER TABLE public.permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.permissions FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS permissions_read ON public.permissions;
CREATE POLICY permissions_read ON public.permissions FOR SELECT TO authenticated USING (TRUE);

COMMIT;
