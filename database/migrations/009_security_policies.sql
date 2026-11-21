
BEGIN;

-- =========================================================
-- 009_SECURITY_POLICIES
-- Sécurité multi-écoles et permissions par rôle
-- =========================================================

-- ---------------------------------------------------------
-- 1. PERMISSIONS COMPLEMENTAIRES
-- ---------------------------------------------------------

INSERT INTO public.permissions (code, name, description)
VALUES
    ('finance.manage', 'Gestion financière avancée',
     'Gestion des paramètres et opérations financières'),
    ('sync.use', 'Synchronisation',
     'Utilisation de la synchronisation des appareils'),
    ('sync.manage', 'Administration synchronisation',
     'Administration des appareils et conflits'),
    ('licenses.view', 'Consultation des licences',
     'Consultation des informations de licence')
ON CONFLICT (code) DO NOTHING;

-- ---------------------------------------------------------
-- 2. FONCTION DE VERIFICATION D'APPARTENANCE
-- SECURITY DEFINER évite les récursions RLS.
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION public.is_active_school_member(
    p_school_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.school_memberships sm
        WHERE sm.school_id = p_school_id
          AND sm.user_id = auth.uid()
          AND sm.membership_status = 'active'
    );
$$;

-- ---------------------------------------------------------
-- 3. FONCTION DE VERIFICATION DES PERMISSIONS
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION public.has_school_permission(
    p_school_id UUID,
    p_permission_code TEXT
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        public.is_active_school_member(p_school_id)
        AND EXISTS (
            SELECT 1
            FROM public.user_roles ur
            JOIN public.school_memberships sm
              ON sm.id = ur.membership_id
             AND sm.school_id = ur.school_id
            JOIN public.roles r
              ON r.id = ur.role_id
             AND r.school_id = ur.school_id
            JOIN public.role_permissions rp
              ON rp.role_id = r.id
             AND rp.school_id = r.school_id
            JOIN public.permissions p
              ON p.id = rp.permission_id
            WHERE sm.school_id = p_school_id
              AND sm.user_id = auth.uid()
              AND sm.membership_status = 'active'
              AND r.is_active = TRUE
              AND p.code = p_permission_code
              AND (
                  ur.expires_at IS NULL
                  OR ur.expires_at > now()
              )
              AND NOT EXISTS (
                  SELECT 1
                  FROM public.user_permission_overrides uo
                  WHERE uo.membership_id = sm.id
                    AND uo.permission_id = p.id
                    AND uo.effect = 'deny'
                    AND (
                        uo.expires_at IS NULL
                        OR uo.expires_at > now()
                    )
              )
        );
$$;

-- Les fonctions de sécurité ne doivent pas être
-- exécutables librement par les utilisateurs anonymes.

REVOKE ALL ON FUNCTION
    public.is_active_school_member(UUID)
FROM PUBLIC;

REVOKE ALL ON FUNCTION
    public.has_school_permission(UUID, TEXT)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION
    public.is_active_school_member(UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.has_school_permission(UUID, TEXT)
TO authenticated;

-- ---------------------------------------------------------
-- 4. ACTIVATION RLS SUR LES TABLES PRINCIPALES
-- ---------------------------------------------------------

DO $$
DECLARE
    t TEXT;
    tables_to_secure TEXT[] := ARRAY[
        'schools',
        'school_licenses',
        'school_settings',
        'users',
        'school_memberships',
        'roles',
        'role_permissions',
        'user_roles',
        'user_permission_overrides',
        'audit_logs',
        'students',
        'guardians',
        'student_guardians',
        'enrollments',
        'enrollment_documents',
        'student_transfers',
        'academic_years',
        'grade_levels',
        'teachers',
        'classes',
        'subjects',
        'curriculum_subjects',
        'teacher_assignments',
        'assessment_periods',
        'assessment_types',
        'assessments',
        'grade_records',
        'grading_scales',
        'grade_mentions',
        'report_cards',
        'report_card_subjects',
        'report_card_history',
        'attendance_sessions',
        'attendance_records',
        'attendance_justifications',
        'discipline_categories',
        'discipline_incidents',
        'discipline_actions',
        'student_behavior_records',
        'parent_meetings',
        'attendance_history',
        'fee_types',
        'fee_schedules',
        'student_financial_aid',
        'invoices',
        'invoice_items',
        'payments',
        'payment_allocations',
        'payment_receipts',
        'expense_categories',
        'expenses',
        'cash_sessions',
        'cash_transactions',
        'payment_refunds',
        'sync_devices',
        'sync_operations',
        'sync_cursors',
        'sync_conflicts',
        'sync_events',
        'sync_files',
        'device_license_cache'
    ];
BEGIN
    FOREACH t IN ARRAY tables_to_secure
    LOOP
        EXECUTE format(
            'ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',
            t
        );
    END LOOP;
END;
$$;

-- ---------------------------------------------------------
-- 5. TABLES DE REFERENCE PUBLIQUES
-- ---------------------------------------------------------

ALTER TABLE public.school_editions
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.permissions
ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS school_editions_authenticated_read
ON public.school_editions;

CREATE POLICY school_editions_authenticated_read
ON public.school_editions
FOR SELECT
TO authenticated
USING (TRUE);

DROP POLICY IF EXISTS permissions_authenticated_read
ON public.permissions;

CREATE POLICY permissions_authenticated_read
ON public.permissions
FOR SELECT
TO authenticated
USING (TRUE);

-- ---------------------------------------------------------
-- 6. PROFILS UTILISATEURS
-- Un utilisateur peut consulter son propre profil.
-- ---------------------------------------------------------

DROP POLICY IF EXISTS users_read_own
ON public.users;

CREATE POLICY users_read_own
ON public.users
FOR SELECT
TO authenticated
USING (id = auth.uid());

DROP POLICY IF EXISTS users_update_own
ON public.users;

CREATE POLICY users_update_own
ON public.users
FOR UPDATE
TO authenticated
USING (id = auth.uid())
WITH CHECK (id = auth.uid());

-- ---------------------------------------------------------
-- 7. APPARTENANCE AUX ECOLES
-- Un utilisateur consulte sa propre adhésion.
-- Les administrateurs autorisés gèrent les autres.
-- ---------------------------------------------------------

DROP POLICY IF EXISTS memberships_read
ON public.school_memberships;

CREATE POLICY memberships_read
ON public.school_memberships
FOR SELECT
TO authenticated
USING (
    user_id = auth.uid()
    OR public.has_school_permission(school_id, 'users.view')
);

DROP POLICY IF EXISTS memberships_insert
ON public.school_memberships;

CREATE POLICY memberships_insert
ON public.school_memberships
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(school_id, 'users.manage')
);

DROP POLICY IF EXISTS memberships_update
ON public.school_memberships;

CREATE POLICY memberships_update
ON public.school_memberships
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(school_id, 'users.manage')
)
WITH CHECK (
    public.has_school_permission(school_id, 'users.manage')
);

-- Aucune suppression directe des adhésions.

-- ---------------------------------------------------------
-- 8. ECOLES ET PARAMETRES
-- ---------------------------------------------------------

DROP POLICY IF EXISTS schools_read_member
ON public.schools;

CREATE POLICY schools_read_member
ON public.schools
FOR SELECT
TO authenticated
USING (
    public.is_active_school_member(id)
);

DROP POLICY IF EXISTS schools_update_settings
ON public.schools;

CREATE POLICY schools_update_settings
ON public.schools
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(id, 'settings.manage')
)
WITH CHECK (
    public.has_school_permission(id, 'settings.manage')
);

DROP POLICY IF EXISTS school_settings_read
ON public.school_settings;

CREATE POLICY school_settings_read
ON public.school_settings
FOR SELECT
TO authenticated
USING (
    public.is_active_school_member(school_id)
);

DROP POLICY IF EXISTS school_settings_insert
ON public.school_settings;

CREATE POLICY school_settings_insert
ON public.school_settings
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(school_id, 'settings.manage')
);

DROP POLICY IF EXISTS school_settings_update
ON public.school_settings;

CREATE POLICY school_settings_update
ON public.school_settings
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(school_id, 'settings.manage')
)
WITH CHECK (
    public.has_school_permission(school_id, 'settings.manage')
);

-- Les licences ne sont pas directement modifiables
-- par les clients ordinaires.
-- school_licenses : aucune policy client volontairement.

-- ---------------------------------------------------------
-- 9. ROLES ET ATTRIBUTION DES PERMISSIONS
-- ---------------------------------------------------------

DROP POLICY IF EXISTS roles_read
ON public.roles;

CREATE POLICY roles_read
ON public.roles
FOR SELECT
TO authenticated
USING (
    public.is_active_school_member(school_id)
);

DROP POLICY IF EXISTS roles_insert
ON public.roles;

CREATE POLICY roles_insert
ON public.roles
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(school_id, 'roles.manage')
);

DROP POLICY IF EXISTS roles_update
ON public.roles;

CREATE POLICY roles_update
ON public.roles
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(school_id, 'roles.manage')
)
WITH CHECK (
    public.has_school_permission(school_id, 'roles.manage')
);

DROP POLICY IF EXISTS roles_delete
ON public.roles;

CREATE POLICY roles_delete
ON public.roles
FOR DELETE
TO authenticated
USING (
    public.has_school_permission(school_id, 'roles.manage')
);

DROP POLICY IF EXISTS role_permissions_read
ON public.role_permissions;

CREATE POLICY role_permissions_read
ON public.role_permissions
FOR SELECT
TO authenticated
USING (
    public.is_active_school_member(school_id)
);

DROP POLICY IF EXISTS role_permissions_insert
ON public.role_permissions;

CREATE POLICY role_permissions_insert
ON public.role_permissions
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(school_id, 'roles.manage')
);

DROP POLICY IF EXISTS role_permissions_delete
ON public.role_permissions;

CREATE POLICY role_permissions_delete
ON public.role_permissions
FOR DELETE
TO authenticated
USING (
    public.has_school_permission(school_id, 'roles.manage')
);

DROP POLICY IF EXISTS user_roles_read
ON public.user_roles;

CREATE POLICY user_roles_read
ON public.user_roles
FOR SELECT
TO authenticated
USING (
    public.has_school_permission(school_id, 'users.view')
    OR EXISTS (
        SELECT 1
        FROM public.school_memberships sm
        WHERE sm.id = membership_id
          AND sm.user_id = auth.uid()
          AND sm.school_id = school_id
    )
);

DROP POLICY IF EXISTS user_roles_insert
ON public.user_roles;

CREATE POLICY user_roles_insert
ON public.user_roles
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(school_id, 'users.manage')
);

DROP POLICY IF EXISTS user_roles_update
ON public.user_roles;

CREATE POLICY user_roles_update
ON public.user_roles
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(school_id, 'users.manage')
)
WITH CHECK (
    public.has_school_permission(school_id, 'users.manage')
);

DROP POLICY IF EXISTS user_roles_delete
ON public.user_roles;

CREATE POLICY user_roles_delete
ON public.user_roles
FOR DELETE
TO authenticated
USING (
    public.has_school_permission(school_id, 'users.manage')
);

DROP POLICY IF EXISTS user_overrides_read
ON public.user_permission_overrides;

CREATE POLICY user_overrides_read
ON public.user_permission_overrides
FOR SELECT
TO authenticated
USING (
    public.has_school_permission(school_id, 'users.view')
);

DROP POLICY IF EXISTS user_overrides_insert
ON public.user_permission_overrides;

CREATE POLICY user_overrides_insert
ON public.user_permission_overrides
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(school_id, 'users.manage')
);

DROP POLICY IF EXISTS user_overrides_update
ON public.user_permission_overrides;

CREATE POLICY user_overrides_update
ON public.user_permission_overrides
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(school_id, 'users.manage')
)
WITH CHECK (
    public.has_school_permission(school_id, 'users.manage')
);

DROP POLICY IF EXISTS user_overrides_delete
ON public.user_permission_overrides;

CREATE POLICY user_overrides_delete
ON public.user_permission_overrides
FOR DELETE
TO authenticated
USING (
    public.has_school_permission(school_id, 'users.manage')
);

-- ---------------------------------------------------------
-- 10. JOURNAL D'AUDIT : LECTURE UNIQUEMENT
-- ---------------------------------------------------------

DROP POLICY IF EXISTS audit_logs_read
ON public.audit_logs;

CREATE POLICY audit_logs_read
ON public.audit_logs
FOR SELECT
TO authenticated
USING (
    public.has_school_permission(school_id, 'audit.view')
);

-- Pas de policy UPDATE, DELETE ou INSERT pour les clients.
-- L'écriture doit être réalisée par une fonction serveur
-- contrôlée ou un service backend de confiance.

-- ---------------------------------------------------------
-- 11. POLITIQUES DES TABLES METIER
-- Chaque table possède ses permissions propres.
-- Les suppressions ne sont autorisées que si un code
-- de permission explicite existe.
-- ---------------------------------------------------------

DO $$
DECLARE
    r RECORD;
    table_name TEXT;
    read_permission TEXT;
    insert_permission TEXT;
    update_permission TEXT;
    delete_permission TEXT;
    policy_name TEXT;
BEGIN
    FOR r IN
        SELECT *
        FROM (
            VALUES
            ('students','students.view','students.create','students.edit','students.delete'),
            ('guardians','students.view','students.create','students.edit','students.delete'),
            ('student_guardians','students.view','students.create','students.edit','students.delete'),
            ('enrollments','enrollments.view','enrollments.create','enrollments.edit',NULL),
            ('enrollment_documents','enrollments.view','enrollments.create','enrollments.edit',NULL),
            ('student_transfers','enrollments.view','enrollments.create','enrollments.edit',NULL),

            ('academic_years','settings.view','settings.manage','settings.manage','settings.manage'),
            ('grade_levels','settings.view','settings.manage','settings.manage','settings.manage'),
            ('teachers','teachers.view','teachers.create','teachers.edit',NULL),
            ('classes','classes.view','classes.create','classes.edit','classes.delete'),
            ('subjects','classes.view','classes.create','classes.edit','classes.delete'),
            ('curriculum_subjects','classes.view','classes.create','classes.edit','classes.delete'),
            ('teacher_assignments','teachers.view','teachers.create','teachers.edit',NULL),

            ('assessment_periods','grades.view','grades.create','grades.edit','grades.validate'),
            ('assessment_types','grades.view','grades.create','grades.edit',NULL),
            ('assessments','grades.view','grades.create','grades.edit','grades.validate'),
            ('grade_records','grades.view','grades.create','grades.edit','grades.validate'),
            ('grading_scales','grades.view','grades.create','grades.edit','grades.validate'),
            ('grade_mentions','grades.view','grades.create','grades.edit','grades.validate'),
            ('report_cards','reports.view','reports.create','reports.validate','reports.validate'),
            ('report_card_subjects','reports.view','reports.create','reports.validate','reports.validate'),
            ('report_card_history','reports.view',NULL,NULL,NULL),

            ('attendance_sessions','attendance.view','attendance.create','attendance.edit',NULL),
            ('attendance_records','attendance.view','attendance.create','attendance.edit',NULL),
            ('attendance_justifications','attendance.view','attendance.create','attendance.edit',NULL),
            ('discipline_categories','discipline.view','discipline.manage','discipline.manage','discipline.manage'),
            ('discipline_incidents','discipline.view','discipline.manage','discipline.manage',NULL),
            ('discipline_actions','discipline.view','discipline.sanction','discipline.sanction',NULL),
            ('student_behavior_records','discipline.view','discipline.manage','discipline.manage',NULL),
            ('parent_meetings','discipline.view','discipline.manage','discipline.manage',NULL),
            ('attendance_history','attendance.view',NULL,NULL,NULL),

            ('fee_types','finance.view','finance.manage','finance.manage','finance.manage'),
            ('fee_schedules','finance.view','finance.manage','finance.manage','finance.manage'),
            ('student_financial_aid','finance.view','finance.manage','finance.manage',NULL),
            ('invoices','finance.view','finance.create_invoice','finance.create_invoice',NULL),
            ('invoice_items','finance.view','finance.create_invoice','finance.create_invoice',NULL),
            ('payments','finance.view','finance.create_payment','finance.create_payment',NULL),
            ('payment_allocations','finance.view','finance.create_payment','finance.create_payment',NULL),
            ('payment_receipts','finance.view','finance.create_payment',NULL,NULL),
            ('expense_categories','finance.view','finance.manage_expenses','finance.manage_expenses','finance.manage_expenses'),
            ('expenses','finance.view','finance.manage_expenses','finance.manage_expenses',NULL),
            ('cash_sessions','finance.view','finance.manage_cash','finance.manage_cash',NULL),
            ('cash_transactions','finance.view','finance.manage_cash','finance.manage_cash',NULL),
            ('payment_refunds','finance.view','finance.refund','finance.refund',NULL),

            ('sync_devices','sync.use','sync.use','sync.manage',NULL),
            ('sync_operations','sync.use','sync.use','sync.manage',NULL),
            ('sync_cursors','sync.use','sync.use','sync.use',NULL),
            ('sync_conflicts','sync.use','sync.manage','sync.manage',NULL),
            ('sync_events','sync.manage','sync.manage',NULL,NULL),
            ('sync_files','sync.use','sync.use','sync.use',NULL),
            ('device_license_cache','licenses.view',NULL,NULL,NULL)
        ) AS permissions_map(
            table_name,
            read_permission,
            insert_permission,
            update_permission,
            delete_permission
        )
    LOOP
        table_name := r.table_name;
        read_permission := r.read_permission;
        insert_permission := r.insert_permission;
        update_permission := r.update_permission;
        delete_permission := r.delete_permission;

        -- SELECT
        IF read_permission IS NOT NULL THEN
            policy_name := table_name || '_permission_select';
            EXECUTE format(
                'DROP POLICY IF EXISTS %I ON public.%I',
                policy_name, table_name
            );
           
