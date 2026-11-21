BEGIN;

-- 010 : INDEX ET CONTRAINTES COMPLEMENTAIRES
-- Les relations composites principales sont deja definies dans 003/004/005.

CREATE INDEX IF NOT EXISTS idx_students_school_status
 ON public.students(school_id,status);
CREATE INDEX IF NOT EXISTS idx_enrollments_class_year
 ON public.enrollments(school_id,class_id,academic_year_id);
CREATE INDEX IF NOT EXISTS idx_enrollments_status
 ON public.enrollments(school_id,status);
CREATE INDEX IF NOT EXISTS idx_grade_records_school
 ON public.grade_records(school_id);
CREATE INDEX IF NOT EXISTS idx_assessments_date
 ON public.assessments(school_id,assessment_date);
CREATE INDEX IF NOT EXISTS idx_report_cards_status
 ON public.report_cards(school_id,status);
CREATE INDEX IF NOT EXISTS idx_enrollment_documents_student
 ON public.enrollment_documents(school_id,student_id);
CREATE INDEX IF NOT EXISTS idx_student_transfers_student
 ON public.student_transfers(school_id,student_id);
CREATE INDEX IF NOT EXISTS idx_student_transfers_date
 ON public.student_transfers(school_id,transfer_date);
CREATE INDEX IF NOT EXISTS idx_payment_allocations_payment
 ON public.payment_allocations(school_id,payment_id);
CREATE INDEX IF NOT EXISTS idx_payments_status
 ON public.payments(school_id,status);
CREATE INDEX IF NOT EXISTS idx_expenses_status
 ON public.expenses(school_id,status);
CREATE INDEX IF NOT EXISTS idx_sync_operations_created
 ON public.sync_operations(school_id,created_at DESC);
CREATE INDEX IF NOT EXISTS idx_sync_devices_status
 ON public.sync_devices(school_id,status);
CREATE INDEX IF NOT EXISTS idx_audit_logs_school
 ON public.audit_logs(school_id,created_at DESC);

COMMIT;
