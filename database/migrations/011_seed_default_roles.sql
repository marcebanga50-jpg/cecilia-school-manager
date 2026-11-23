
-- ============================================================
-- CECILIA SCHOOL MANAGER
-- MIGRATION 011 : ROLES STANDARDS
-- Idempotente : ne duplique pas les rôles existants.
-- ============================================================

BEGIN;

WITH target_school AS (
    SELECT id
    FROM public.schools
    WHERE school_code = 'CSM-TEST-001'
),
admin_user AS (
    SELECT id
    FROM auth.users
    WHERE LOWER(email) = 'admin@cecilia-test.com'
),
default_roles(role_name, description) AS (
    VALUES
    (
        'Administrateur secondaire',
        'Administration avec permissions déléguées'
    ),
    (
        'Directeur',
        'Direction générale de l’établissement'
    ),
    (
        'Secrétaire',
        'Inscriptions et dossiers administratifs'
    ),
    (
        'Censeur',
        'Organisation et supervision pédagogique'
    ),
    (
        'Surveillant général',
        'Gestion de la discipline et des surveillants'
    ),
    (
        'Surveillant',
        'Suivi des présences et surveillance'
    ),
    (
        'Comptable',
        'Gestion financière et comptable'
    ),
    (
        'Personnel administratif',
        'Exécution des missions administratives autorisées'
    )
)

INSERT INTO public.roles (
    school_id,
    role_name,
    description,
    is_system_role,
    is_active,
    created_by
)
SELECT
    s.id,
    d.role_name,
    d.description,
    TRUE,
    TRUE,
    a.id
FROM target_school s
CROSS JOIN default_roles d
LEFT JOIN admin_user a ON TRUE
ON CONFLICT (school_id, role_name)
DO NOTHING;

COMMIT;

