
BEGIN;

-- =========================================================
-- 010_INDEXES_CONSTRAINTS
-- Index de performance et contraintes finales
-- Cecilia School Manager
-- =========================================================

-- ---------------------------------------------------------
-- 1. SECURISATION DE LA RELATION APPAREIL / AUDIT
-- ---------------------------------------------------------

-- Un appareil enregistré doit appartenir à la même école
-- que l'entrée correspondante du journal d'audit.

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conrelid = 'public.audit_logs'::regclass
          AND conname = 'audit_logs_device_school_fk'
    ) THEN
        ALTER TABLE public.audit_logs
        ADD CONSTRAINT audit_logs_device_school_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT
        NOT VALID;
    END IF;
END;
$$;

-- ---------------------------------------------------------
-- 2. INDEX UTILISATEURS ET PERMISSIONS
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_memberships_user_status
    ON public.school_memberships(user_id, membership_status);

CREATE INDEX IF NOT EXISTS idx_memberships_school_status
    ON public.school_memberships(school_id, membership_status);

CREATE INDEX IF NOT EXISTS idx_roles_school_active
    ON public.roles(school_id, is_active);

CREATE INDEX IF NOT EXISTS idx_role_permissions_school_role
    ON public.role_permissions(school_id, role_id);

CREATE INDEX IF NOT EXISTS idx_user_roles_membership
    ON public.user_roles(school_id, membership_id);

CREATE INDEX IF NOT EXISTS idx_user_roles_role
    ON public.user_roles(school_id, role_id);

CREATE INDEX IF NOT EXISTS idx_permission_overrides_membership
    ON public.user_permission_overrides(school_id, membership_id);

CREATE INDEX IF NOT EXISTS idx_permission_overrides_expiry
    ON public.user_permission_overrides(expires_at)
    WHERE expires_at IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_audit_logs_school_created
    ON public.audit_logs(school_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_audit_logs_school_user
    ON public.audit_logs(school_id, user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_audit_logs_school_action
    ON public.audit_logs(school_id, action);

-- ---------------------------------------------------------
-- 3. INDEX ECOLES ET LICENCES
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_school_licenses_school_status
    ON public.school_licenses(school_id, status);

CREATE INDEX IF NOT EXISTS idx_school_licenses_expiry
    ON public.school_licenses(expires_at);

CREATE INDEX IF NOT EXISTS idx_schools_status
    ON public.schools(status);

-- ---------------------------------------------------------
-- 4. INDEX ELEVES ET INSCRIPTIONS
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_students_school_name
    ON public.students(school_id, last_name, first_name);

CREATE INDEX IF NOT EXISTS idx_students_school_status
    ON public.students(school_id, status);

CREATE INDEX IF NOT EXISTS idx_guardians_school_name
    ON public.guardians(school_id, last_name, first_name);

CREATE INDEX IF NOT EXISTS idx_student_guardians_student
    ON public.student_guardians(school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_student_guardians_guardian
    ON public.student_guardians(school_id, guardian_id);

CREATE INDEX IF NOT EXISTS idx_enrollments_school_year
    ON public.enrollments(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_enrollments_school_class
    ON public.enrollments(school_id, class_id);

CREATE INDEX IF NOT EXISTS idx_enrollments_student_status
    ON public.enrollments(school_id, student_id, status);

CREATE INDEX IF NOT EXISTS idx_enrollment_documents_student
    ON public.enrollment_documents(school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_enrollment_documents_enrollment
    ON public.enrollment_documents(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_student_transfers_student_date
    ON public.student_transfers(school_id, student_id, transfer_date DESC);

CREATE INDEX IF NOT EXISTS idx_student_transfers_year
    ON public.student_transfers(school_id, academic_year_id);

-- ---------------------------------------------------------
-- 5. INDEX ANNEES, CLASSES ET ENSEIGNANTS
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_academic_years_school_dates
    ON public.academic_years(school_id, start_date, end_date);

CREATE INDEX IF NOT EXISTS idx_grade_levels_school
    ON public.grade_levels(school_id);

CREATE INDEX IF NOT EXISTS idx_classes_school_year
    ON public.classes(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_classes_school_grade
    ON public.classes(school_id, grade_level_id);

CREATE INDEX IF NOT EXISTS idx_teachers_school_status
    ON public.teachers(school_id);

CREATE INDEX IF NOT EXISTS idx_subjects_school
    ON public.subjects(school_id);

CREATE INDEX IF NOT EXISTS idx_curriculum_subjects_grade
    ON public.curriculum_subjects(school_id, grade_level_id);

CREATE INDEX IF NOT EXISTS idx_teacher_assignments_teacher
    ON public.teacher_assignments(school_id, teacher_id);

CREATE INDEX IF NOT EXISTS idx_teacher_assignments_class
    ON public.teacher_assignments(school_id, class_id);

-- ---------------------------------------------------------
-- 6. INDEX NOTES ET BULLETINS
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_assessment_periods_year
    ON public.assessment_periods(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_assessments_class_date
    ON public.assessments(school_id, class_id, assessment_date);

CREATE INDEX IF NOT EXISTS idx_assessments_subject
    ON public.assessments(school_id, subject_id);

CREATE INDEX IF NOT EXISTS idx_grade_records_assessment
    ON public.grade_records(school_id, assessment_id);

CREATE INDEX IF NOT EXISTS idx_grade_records_enrollment
    ON public.grade_records(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_report_cards_enrollment_year
    ON public.report_cards(school_id, enrollment_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_report_cards_status
    ON public.report_cards(school_id, status);

CREATE INDEX IF NOT EXISTS idx_report_card_subjects_card
    ON public.report_card_subjects(school_id, report_card_id);

CREATE INDEX IF NOT EXISTS idx_report_card_history_card
    ON public.report_card_history(school_id, report_card_id);

-- ---------------------------------------------------------
-- 7. INDEX PRESENCES ET DISCIPLINE
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_attendance_sessions_year_class
    ON public.attendance_sessions(school_id, academic_year_id, class_id);

CREATE INDEX IF NOT EXISTS idx_attendance_records_school_status
    ON public.attendance_records(school_id, status);

CREATE INDEX IF NOT EXISTS idx_attendance_justifications_record
    ON public.attendance_justifications(school_id, attendance_record_id);

CREATE INDEX IF NOT EXISTS idx_discipline_incidents_year
    ON public.discipline_incidents(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_discipline_actions_status
    ON public.discipline_actions(school_id, status);

CREATE INDEX IF NOT EXISTS idx_behavior_records_year
    ON public.student_behavior_records(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_parent_meetings_status
    ON public.parent_meetings(school_id, status);

-- ---------------------------------------------------------
-- 8. INDEX FINANCES
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_fee_types_school_active
    ON public.fee_types(school_id, is_active);

CREATE INDEX IF NOT EXISTS idx_fee_schedules_type
    ON public.fee_schedules(school_id, fee_type_id);

CREATE INDEX IF NOT EXISTS idx_financial_aid_status
    ON public.student_financial_aid(school_id, status);

CREATE INDEX IF NOT EXISTS idx_invoices_year
    ON public.invoices(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_invoice_items_fee_type
    ON public.invoice_items(school_id, fee_type_id);

CREATE INDEX IF NOT EXISTS idx_payments_enrollment
    ON public.payments(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_payment_allocations_payment
    ON public.payment_allocations(school_id, payment_id);

CREATE INDEX IF NOT EXISTS idx_payment_receipts_payment
    ON public.payment_receipts(school_id, payment_id);

CREATE INDEX IF NOT EXISTS idx_expenses_category
    ON public.expenses(school_id, category_id);

CREATE INDEX IF NOT EXISTS idx_cash_transactions_date
    ON public.cash_transactions(school_id, transaction_date DESC);

CREATE INDEX IF NOT EXISTS idx_cash_transactions_payment
    ON public.cash_transactions(school_id, payment_id);

CREATE INDEX IF NOT EXISTS idx_cash_transactions_expense
    ON public.cash_transactions(school_id, expense_id);

-- ---------------------------------------------------------
-- 9. INDEX SYNCHRONISATION
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_sync_devices_membership
    ON public.sync_devices(school_id, membership_id);

CREATE INDEX IF NOT EXISTS idx_sync_operations_user
    ON public.sync_operations(school_id, user_id, received_at DESC);

CREATE INDEX IF NOT EXISTS idx_sync_conflicts_operation
    ON public.sync_conflicts(school_id, operation_id);

CREATE INDEX IF NOT EXISTS idx_sync_events_device
    ON public.sync_events(school_id, device_id, occurred_at DESC);

CREATE INDEX IF NOT EXISTS idx_sync_files_entity
    ON public.sync_files(school_id, entity_name, entity_id);

-- ---------------------------------------------------------
-- 10. VALIDATION DES CONTRAINTES
-- ---------------------------------------------------------

-- Valide la relation appareil / école dans les journaux.
-- Si des données historiques ne respectent pas la relation,
-- PostgreSQL interrompt la transaction au lieu de les ignorer.

ALTER TABLE public.audit_logs
VALIDATE CONSTRAINT audit_logs_device_school_fk;

-- ---------------------------------------------------------
-- 11. STATISTIQUES POUR L'OPTIMISEUR SQL
-- ---------------------------------------------------------

ANALYZE public.schools;
ANALYZE public.school_memberships;
ANALYZE public.students;
ANALYZE public.enrollments;
ANALYZE public.classes;
ANALYZE public.grade_records;
ANALYZE public.report_cards;
ANALYZE public.attendance_records;
ANALYZE public.invoices;
ANALYZE public.payments;
ANALYZE public.sync_operations;

COMMIT;
