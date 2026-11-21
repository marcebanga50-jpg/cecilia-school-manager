
-- =====================================================
-- CECILIA SCHOOL MANAGER
-- MIGRATION 002
-- USERS, ROLES AND PERMISSIONS
-- PostgreSQL / Supabase
-- =====================================================

BEGIN;

-- =====================================================
-- 1. USER PROFILES
-- Supabase Auth manages passwords and authentication.
-- =====================================================

CREATE TABLE IF NOT EXISTS public.users (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,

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
        )
);

CREATE INDEX IF NOT EXISTS idx_users_last_name
    ON public.users(last_name);


-- =====================================================
-- 2. SCHOOL MEMBERSHIPS
-- Connects users to schools.
-- =====================================================

CREATE TABLE IF NOT EXISTS public.school_memberships (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id),

    user_id UUID NOT NULL
        REFERENCES public.users(id),

    membership_status TEXT NOT NULL DEFAULT 'invited',

    joined_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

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


-- =====================================================
-- 3. PERMISSIONS CATALOG
-- Global catalogue of available actions.
-- =====================================================

CREATE TABLE IF NOT EXISTS public.permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    permission_code TEXT NOT NULL UNIQUE,

    module TEXT NOT NULL,

    description TEXT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- Initial permissions catalogue

INSERT INTO public.permissions
    (permission_code, module, description)
VALUES
    ('students.view', 'students', 'View student records'),
    ('students.create', 'students', 'Register new students'),
    ('students.edit', 'students', 'Edit student records'),
    ('students.archive', 'students', 'Archive student records'),
    ('students.delete', 'students', 'Delete student records'),

    ('enrollments.view', 'enrollments', 'View enrollments'),
    ('enrollments.create', 'enrollments', 'Create enrollments'),
    ('enrollments.edit', 'enrollments', 'Edit enrollments'),
    ('enrollments.validate', 'enrollments', 'Validate enrollments'),

    ('classes.view', 'classes', 'View classes'),
    ('classes.create', 'classes', 'Create classes'),
    ('classes.edit', 'classes', 'Edit classes'),
    ('classes.delete', 'classes', 'Delete classes'),

    ('teachers.view', 'teachers', 'View teachers'),
    ('teachers.create', 'teachers', 'Create teacher records'),
    ('teachers.edit', 'teachers', 'Edit teacher records'),

    ('grades.view', 'grades', 'View grades'),
    ('grades.create', 'grades', 'Enter grades'),
    ('grades.edit', 'grades', 'Edit grades'),
    ('grades.validate', 'grades', 'Validate grades'),

    ('reports.view', 'reports', 'View report cards'),
    ('reports.create', 'reports', 'Create report cards'),
    ('reports.validate', 'reports', 'Validate report cards'),
    ('reports.publish', 'reports', 'Publish report cards'),

    ('attendance.view', 'attendance', 'View attendance'),
    ('attendance.create', 'attendance', 'Record attendance'),
    ('attendance.edit', 'attendance', 'Edit attendance'),

    ('discipline.view', 'discipline', 'View discipline records'),
    ('discipline.manage', 'discipline', 'Manage discipline records'),
    ('discipline.sanction', 'discipline', 'Approve disciplinary actions'),

    ('finance.view', 'finance', 'View financial information'),
    ('finance.create_invoice', 'finance', 'Create invoices'),
    ('finance.create_payment', 'finance', 'Record payments'),
    ('finance.refund', 'finance', 'Process refunds'),
    ('finance.manage_expenses', 'finance', 'Manage expenses'),
    ('finance.manage_cash', 'finance', 'Manage cash sessions'),

    ('users.view', 'users', 'View users'),
    ('users.manage', 'users', 'Manage users'),

    ('roles.view', 'roles', 'View roles'),
    ('roles.manage', 'roles', 'Manage roles and permissions'),

    ('settings.view', 'settings', 'View school settings'),
    ('settings.manage', 'settings', 'Manage school settings'),

    ('audit.view', 'audit', 'View audit history')

ON CONFLICT (permission_code) DO NOTHING;


-- =====================================================
-- 4. ROLES
-- Each school has its own roles.
-- =====================================================

CREATE TABLE IF NOT EXISTS public.roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id),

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
        UNIQUE (id, school_id)
);

CREATE INDEX IF NOT EXISTS idx_roles_school
    ON public.roles(school_id);


-- =====================================================
-- 5. ROLE PERMISSIONS
-- Permissions assigned to roles.
-- =====================================================

CREATE TABLE IF NOT EXISTS public.role_permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    role_id UUID NOT NULL,

    permission_id UUID NOT NULL
        REFERENCES public.permissions(id),

    granted BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_role_permission
        UNIQUE (role_id, permission_id),

    CONSTRAINT role_permission_role_fk
        FOREIGN KEY (role_id)
        REFERENCES public.roles(id)
        ON DELETE CASCADE
);


-- =====================================================
-- 6. USER ROLES
-- Assigns roles to school memberships.
-- =====================================================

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
        )
);

CREATE INDEX IF NOT EXISTS idx_user_roles_membership
    ON public.user_roles(membership_id);

CREATE INDEX IF NOT EXISTS idx_user_roles_role
    ON public.user_roles(role_id);


-- =====================================================
-- 7. INDIVIDUAL PERMISSION OVERRIDES
-- Allows or denies individual permissions.
-- =====================================================

CREATE TABLE IF NOT EXISTS public.user_permission_overrides (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,

    membership_id UUID NOT NULL,

    permission_id UUID NOT NULL
        REFERENCES public.permissions(id),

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
        CHECK (effect IN ('allow', 'deny'))
);

CREATE INDEX IF NOT EXISTS idx_permission_overrides_membership
    ON public.user_permission_overrides(membership_id);


-- =====================================================
-- 8. AUDIT LOGS
-- Records important user actions.
-- =====================================================

CREATE TABLE IF NOT EXISTS public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id),

    user_id UUID REFERENCES public.users(id),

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


-- =====================================================
-- 9. UPDATED_AT TRIGGERS
-- =====================================================

DROP TRIGGER IF EXISTS trg_users_updated_at
ON public.users;

CREATE TRIGGER trg_users_updated_at
BEFORE UPDATE ON public.users
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


DROP TRIGGER IF EXISTS trg_roles_updated_at
ON public.roles;

CREATE TRIGGER trg_roles_updated_at
BEFORE UPDATE ON public.roles
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


-- =====================================================
-- END OF MIGRATION 002
-- =====================================================

COMMIT;
  
