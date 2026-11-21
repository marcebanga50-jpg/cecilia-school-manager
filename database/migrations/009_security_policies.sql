
BEGIN;

-- =====================================================
-- 009 : SECURITE ET ISOLATION DES ETABLISSEMENTS
-- SUPABASE / POSTGRESQL
-- =====================================================

-- 1. ACTIVER RLS SUR LES TABLES AVEC school_id
-- Les membres peuvent consulter les donnees de leur ecole.
-- Les ecritures seront autorisees par des politiques
-- granulaires ou des fonctions serveur controlees.

DO $$
DECLARE
    table_record RECORD;
BEGIN
    FOR table_record IN
        SELECT DISTINCT table_schema, table_name
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND column_name = 'school_id'
          AND table_name <> 'school_memberships'
    LOOP
        EXECUTE format(
            'ALTER TABLE %I.%I ENABLE ROW LEVEL SECURITY',
            table_record.table_schema,
            table_record.table_name
        );

        EXECUTE format(
            'DROP POLICY IF EXISTS tenant_member_read ON %I.%I',
            table_record.table_schema,
            table_record.table_name
        );

        EXECUTE format(
            'CREATE POLICY tenant_member_read ON %I.%I
             FOR SELECT TO authenticated
             USING (
                EXISTS (
                    SELECT 1
                    FROM public.school_memberships sm
                    WHERE sm.school_id = %I.school_id
                      AND sm.user_id = auth.uid()
                )
             )',
            table_record.table_schema,
            table_record.table_name,
            table_record.table_name
        );
    END LOOP;
END;
$$;


-- 2. SECURISER LES ADHESIONS AUX ECOLES
ALTER TABLE public.school_memberships
ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS membership_read_own
ON public.school_memberships;

CREATE POLICY membership_read_own
ON public.school_memberships
FOR SELECT TO authenticated
USING (user_id = auth.uid());


-- 3. SECURISER LES PROFILS UTILISATEURS
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS users_read_own
ON public.users;

CREATE POLICY users_read_own
ON public.users
FOR SELECT TO authenticated
USING (id = auth.uid());


-- 4. SECURISER LES ECOLES
ALTER TABLE public.schools ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS schools_member_read
ON public.schools;

CREATE POLICY schools_member_read
ON public.schools
FOR SELECT TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.school_memberships sm
        WHERE sm.school_id = schools.id
          AND sm.user_id = auth.uid()
    )
);


-- 5. CATALOGUE DES EDITIONS
ALTER TABLE public.school_editions
ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS editions_authenticated_read
ON public.school_editions;

CREATE POLICY editions_authenticated_read
ON public.school_editions
FOR SELECT TO authenticated
USING (TRUE);


-- 6. FONCTION DE VERIFICATION D'APPARTENANCE
CREATE OR REPLACE FUNCTION public.is_school_member(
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
    );
$$;

REVOKE ALL ON FUNCTION public.is_school_member(UUID)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.is_school_member(UUID)
TO authenticated;


-- 7. FONCTION DE VERIFICATION DES PERMISSIONS
-- Cette fonction sera completee avec les regles
-- granulaires apres verification du schema 002.
-- Elle ne donne aucun droit d'ecriture par elle-meme.

CREATE OR REPLACE FUNCTION public.current_user_id()
RETURNS UUID
LANGUAGE SQL
STABLE
AS $$
    SELECT auth.uid();
$$;

REVOKE ALL ON FUNCTION public.current_user_id()
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.current_user_id()
TO authenticated;

COMMIT;

