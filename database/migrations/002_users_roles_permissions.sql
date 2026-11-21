
-- ============================================================
-- CECILIA SCHOOL MANAGER
-- MIGRATION 002 : USERS, ROLES AND PERMISSIONS
-- VERSION CORRIGEE
-- PostgreSQL / Supabase
-- ============================================================

BEGIN;

-- ============================================================
-- 1. PROFILS UTILISATEURS
-- Les mots de passe sont geres par Supabase Auth.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.users (
    id UUID PRIMARY KEY
        REFERENCES auth.users(id) ON DELETE CASCADE,

    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,

    phone TEXT,
    avatar_url TEXT,

    account_status TEXT NOT NULL DEFAULT 'active',

    last_login_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_account_status
        CHECK (
            account_status IN (
                'active',
                'suspended',
                'disabled'
            )
        ),

    CONSTRAINT valid_first_name
        CHECK (LENGTH(TRIM(first_name)) > 0),

    CONSTRAINT valid_last_name
        CHECK (LENGTH(TRIM(last_name)) > 0)
);

CREATE INDEX IF NOT EXISTS idx_users_last_name
ON public.users(last_name);

CREATE INDEX IF NOT EXISTS idx_users_account_status
ON public.users(account_status);


-- ============================================================
-- 2. ADHESIONS AUX ETABLISSEMENTS
-- Un utilisateur peut travailler dans plusieurs ecoles.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.school_memberships (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    user_id UUID NOT NULL
        REFERENCES public.users(id) ON DELETE RESTRICT,

    membership_status TEXT NOT NULL DEFAULT 'invited',

    joined_at TIMESTAMPTZ,

    invited_by UUID REFERENCES public.users(id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_school_membership
        UNIQUE (school_id, user_id),

    CONSTRAINT unique_membership_school_pair
        UNIQUE (id, school_id),

    CONSTRAINT valid_membership_status
        CHECK (
            membership_status IN (
                'invited',
                'active',
                'suspended',
                'removed'
            )
        )
);

CREATE INDEX IF NOT EXISTS idx_memberships_school
ON public.school_memberships(school_id);

CREATE INDEX IF NOT EXISTS idx_memberships_user
ON public.school_memberships(user_id);

CREATE INDEX IF NOT EXISTS idx_memberships_status
ON public.school_memberships(school_id, membership_status);


-- ============================================================
-- 3. CATALOGUE GLOBAL DES PERMISSIONS
-- ============================================================

CREATE TABLE IF NOT EXISTS public.permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    permission_code TEXT NOT NULL UNIQUE,

    module TEXT NOT NULL,

    description TEXT NOT NULL,

    is_sensitive BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- Catalogue initial

INSERT INTO public.permissions
    (permission_code, module, description, is_sensitive)
VALUES

    -- ELEVES
    ('students.view', 'students', 'View student records', FALSE),
    ('students.create', 'students', 'Register students', FALSE),
    ('students.edit', 'students', 'Edit student records', FALSE),
    ('students.archive', 'students', 'Archive student records', TRUE),
    ('students.delete', 'students', 'Delete student records', TRUE),

    -- INSCRIPTIONS
    ('enrollments.view', 'enrollments', 'View enrollments', FALSE),
    ('enrollments.create', 'enrollments', 'Create enrollments', FALSE),
    ('enrollments.edit', 'enrollments', 'Edit enrollments', FALSE),
    ('enrollments.validate', 'enrollments', 'Validate enrollments', TRUE),

    -- CLASSES
    ('classes.view', 'classes', 'View classes', FALSE),
    ('classes.create', 'classes', 'Create classes', FALSE),
    ('classes.edit', 'classes', 'Edit classes', FALSE),
    ('classes.delete', 'classes', 'Delete classes', TRUE),

    -- ENSEIGNANTS
    ('teachers.view', 'teachers', 'View teachers', FALSE),
    ('teachers.create', 'teachers', 'Create teacher records', FALSE),
    ('teachers.edit', 'teachers', 'Edit teacher records', FALSE),

    -- NOTES
    ('grades.view', 'grades', 'View grades', FALSE),
    ('grades.create', 'grades', 'Enter grades', FALSE),
    ('grades.edit', 'grades', 'Edit grades', TRUE),
    ('grades.validate', 'grades', 'Validate grades', TRUE),

    -- BULLETINS
    ('reports.view', 'reports', 'View report cards', FALSE),
    ('reports.create', 'reports', 'Create report cards', FALSE),
    ('reports.validate', 'reports', 'Validate report cards', TRUE),
    ('reports.publish', 'reports', 'Publish report cards', TRUE),

    -- PRESENCES
    ('attendance.view', 'attendance', 'View attendance', FALSE),
    ('attendance.create', 'attendance', 'Record attendance', FALSE),
    ('attendance.edit', 'attendance', 'Edit attendance', TRUE),

    -- DISCIPLINE
    ('discipline.view', 'discipline', 'View discipline records', FALSE),
    ('discipline.manage', 'discipline', 'Manage discipline records', FALSE),
    ('discipline.sanction', 'discipline', 'Approve disciplinary actions', TRUE),

    -- FINANCES
    ('finance.view', 'finance', 'View financial information', TRUE),
    ('finance.create_invoice', 'finance', 'Create invoices', TRUE),
    ('finance.create_payment', 'finance', 'Record payments', TRUE),
    ('finance.refund', 'finance', 'Process refunds', TRUE),
    ('finance.manage_expenses', 'finance', 'Manage expenses', TRUE),
    ('finance.manage_cash', 'finance', 'Manage cash sessions', TRUE),

    -- UTILISATEURS
    ('users.view', 'users', 'View users', TRUE),
    ('users.manage', 'users', 'Manage users', TRUE),

    -- ROLES
    ('roles.view', 'roles', 'View roles', TRUE),
    ('roles.manage', 'roles', 'Manage roles and permissions', TRUE),

    -- PARAMETRES
    ('settings.view', 'settings', 'View school settings', TRUE),
    ('settings.manage', 'settings', 'Manage school settings', TRUE),

    -- AUDIT
    ('audit.view', 'audit', 'View audit history', TRUE)

ON CONFLICT (permission_code) DO NOTHING;


-- ============================================================
-- 4. ROLES PERSONNALISES PAR ETABLISSEMENT
-- ============================================================

CREATE TABLE IF NOT EXISTS public.roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    role_name TEXT NOT NULL,

    description TEXT,

    is_system_role BOOLEAN NOT NULL DEFAULT FALSE,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_by UUID REFERENCES public.users(id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_role_name_per_school
        UNIQUE (school_id, role_name),

    CONSTRAINT unique_role_school_pair
        UNIQUE (id, school_id),

    CONSTRAINT role_name_not_empty
        CHECK (LENGTH(TRIM(role_name)) > 0)
);

CREATE INDEX IF NOT EXISTS idx_roles_school
ON public.roles(school_id);


-- ============================================================
-- 5. PERMISSIONS ATTRIBUEES AUX ROLES
-- Le role et l'ecole sont lies ensemble.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.role_permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,

    role_id UUID NOT NULL,

    permission_id UUID NOT NULL
        REFERENCES public.permissions(id) ON DELETE RESTRICT,

    granted BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_role_permission
        UNIQUE (role_id, permission_id),

    CONSTRAINT role_permission_role_fk
        FOREIGN KEY (role_id, school_id)
        REFERENCES public.roles(id, school_id)
        ON DELETE CASCADE,

    CONSTRAINT role_permission_id_school_unique
        UNIQUE (id, school_id)
);

CREATE INDEX IF NOT EXISTS idx_role_permissions_role
ON public.role_permissions(role_id);

CREATE INDEX IF NOT EXISTS idx_role_permissions_permission
ON public.role_permissions(permission_id);


-- ============================================================
-- 6. ROLES ATTRIBUES AUX UTILISATEURS
-- ============================================================

CREATE TABLE IF NOT EXISTS public.user_roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,

    membership_id UUID NOT NULL,

    role_id UUID NOT NULL,

    assigned_by UUID REFERENCES public.users(id),

    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    expires_at TIMESTAMPTZ,

    CONSTRAINT unique_membership_role
        UNIQUE (membership_id, role_id),

    CONSTRAINT user_role_membership_fk
        FOREIGN KEY (membership_id, school_id)
        REFERENCES public.school_memberships(id, school_id)
        ON DELETE CASCADE,

    CONSTRAINT user_role_role_fk
        FOREIGN KEY (role_id, school_id)
        REFERENCES public.roles(id, school_id)
        ON DELETE CASCADE,

    CONSTRAINT valid_role_expiration
        CHECK (
            expires_at IS NULL
            OR expires_at > assigned_at
        ),

    CONSTRAINT user_role_id_school_unique
        UNIQUE (id, school_id)
);

CREATE INDEX IF NOT EXISTS idx_user_roles_membership
ON public.user_roles(membership_id);

CREATE INDEX IF NOT EXISTS idx_user_roles_role
ON public.user_roles(role_id);

CREATE INDEX IF NOT EXISTS idx_user_roles_school
ON public.user_roles(school_id);


-- ============================================================
-- 7. EXCEPTIONS INDIVIDUELLES DE PERMISSIONS
-- DENY sera toujours prioritaire sur ALLOW.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.user_permission_overrides (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,

    membership_id UUID NOT NULL,

    permission_id UUID NOT NULL
        REFERENCES public.permissions(id) ON DELETE RESTRICT,

    effect TEXT NOT NULL,

    reason TEXT,

    assigned_by UUID REFERENCES public.users(id),

    expires_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_user_permission_override
        UNIQUE (membership_id, permission_id),

    CONSTRAINT override_membership_fk
        FOREIGN KEY (membership_id, school_id)
        REFERENCES public.school_memberships(id, school_id)
        ON DELETE CASCADE,

    CONSTRAINT valid_override_effect
        CHECK (effect IN ('allow', 'deny')),

    CONSTRAINT valid_override_expiration
        CHECK (
            expires_at IS NULL
            OR expires_at > created_at
        )
);

CREATE INDEX IF NOT EXISTS idx_permission_overrides_membership
ON public.user_permission_overrides(membership_id);


-- ============================================================
-- 8. JOURNAL D'AUDIT
-- ============================================================

CREATE TABLE IF NOT EXISTS public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    user_id UUID REFERENCES public.users(id) ON DELETE SET NULL,

    action TEXT NOT NULL,

    module TEXT NOT NULL,

    record_id UUID,

    old_values JSONB,

    new_values JSONB,

    device_id UUID,

    ip_address INET,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_audit_school_date
ON public.audit_logs(school_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_audit_user
ON public.audit_logs(user_id);

CREATE INDEX IF NOT EXISTS idx_audit_module
ON public.audit_logs(module);


-- ============================================================
-- 9. FONCTION CENTRALE DE VERIFICATION DES PERMISSIONS
--
-- Regles :
-- - utilisateur authentifie ;
-- - compte actif ;
-- - adhesion active a l'ecole ;
-- - role actif et non expire ;
-- - permission accordee par un role ;
-- - refus individuel prioritaire ;
-- ============================================================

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
    SELECT auth.uid() IS NOT NULL
       AND EXISTS (
            SELECT 1
            FROM public.school_memberships sm
            JOIN public.users u ON u.id = sm.user_id
            JOIN public.permissions p ON p.permission_code = p_permission_code
            WHERE sm.school_id = p_school_id
              AND sm.user_id = auth.uid()
              AND sm.membership_status = 'active'
              AND u.account_status = 'active'
              AND (
                    EXISTS (
                        SELECT 1
                        FROM public.user_roles ur
                        JOIN public.roles r
                          ON r.id = ur.role_id AND r.school_id = ur.school_id
                        JOIN public.role_permissions rp
                          ON rp.role_id = r.id AND rp.school_id = r.school_id
                        WHERE ur.membership_id = sm.id
                          AND ur.school_id = sm.school_id
                          AND r.is_active = TRUE
                          AND rp.granted = TRUE
                          AND rp.permission_id = p.id
                          AND (ur.expires_at IS NULL OR ur.expires_at > NOW())
                    )
                    OR EXISTS (
                        SELECT 1
                        FROM public.user_permission_overrides o
                        WHERE o.membership_id = sm.id
                          AND o.school_id = sm.school_id
                          AND o.permission_id = p.id
                          AND o.effect = 'allow'
                          AND (o.expires_at IS NULL OR o.expires_at > NOW())
                    )
              )
              AND NOT EXISTS (
                    SELECT 1
                    FROM public.user_permission_overrides o
                    WHERE o.membership_id = sm.id
                      AND o.school_id = sm.school_id
                      AND o.permission_id = p.id
                      AND o.effect = 'deny'
                      AND (o.expires_at IS NULL OR o.expires_at > NOW())
              )
       );
$$;

REVOKE ALL ON FUNCTION
public.has_school_permission(UUID, TEXT)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION
public.has_school_permission(UUID, TEXT)
TO authenticated;


-- ============================================================
-- 10. FONCTION DE VERIFICATION D'APPARTENANCE ACTIVE
-- ============================================================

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
        INNER JOIN public.users u
            ON u.id = sm.user_id
        WHERE sm.school_id = p_school_id
          AND sm.user_id = auth.uid()
          AND sm.membership_status = 'active'
          AND u.account_status = 'active'
    );
$$;

REVOKE ALL ON FUNCTION
public.is_active_school_member(UUID)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION
public.is_active_school_member(UUID)
TO authenticated;


-- ============================================================
-- 11. DECLENCHEURS updated_at
-- ============================================================

DROP TRIGGER IF EXISTS trg_users_updated_at
ON public.users;

CREATE TRIGGER trg_users_updated_at
BEFORE UPDATE ON public.users
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_memberships_updated_at
ON public.school_memberships;

CREATE TRIGGER trg_memberships_updated_at
BEFORE UPDATE ON public.school_memberships
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_roles_updated_at
ON public.roles;

CREATE TRIGGER trg_roles_updated_at
BEFORE UPDATE ON public.roles
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


-- ============================================================
-- FIN MIGRATION 002
-- ============================================================

COMMIT;
