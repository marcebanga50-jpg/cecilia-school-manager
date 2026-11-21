BEGIN;

-- 009 : SECURITE MULTI-ECOLES ET ROW LEVEL SECURITY
-- Les acces applicatifs sont controles par l'adhesion active.
-- Les permissions metier fines restent gerees par has_school_permission().

CREATE OR REPLACE FUNCTION public.is_active_school_member(p_school_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
 SELECT EXISTS (
  SELECT 1
  FROM public.school_memberships sm
  JOIN public.users u ON u.id = sm.user_id
  WHERE sm.school_id = p_school_id
    AND sm.user_id = auth.uid()
    AND sm.membership_status = 'active'
    AND u.account_status = 'active'
 );
$$;

REVOKE ALL ON FUNCTION public.is_active_school_member(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_active_school_member(UUID) TO authenticated;

-- RLS sur toutes les tables publiques qui possedent school_id.
DO $$
DECLARE r RECORD;
BEGIN
 FOR r IN
  SELECT c.relname
  FROM pg_class c
  JOIN pg_namespace n ON n.oid=c.relnamespace
  JOIN pg_attribute a ON a.attrelid=c.oid
  WHERE n.nspname='public'
    AND c.relkind='r'
    AND a.attname='school_id'
    AND a.attnum > 0
    AND NOT a.attisdropped
 LOOP
  EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',r.relname);
  EXECUTE format('DROP POLICY IF EXISTS school_member_access ON public.%I',r.relname);
  EXECUTE format(
   'CREATE POLICY school_member_access ON public.%I FOR ALL TO authenticated USING (public.is_active_school_member(school_id)) WITH CHECK (public.is_active_school_member(school_id))',
   r.relname
  );
 END LOOP;
END $$;

-- La table schools ne possede pas school_id : son id est la cle d'etablissement.
ALTER TABLE public.schools ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS school_member_access ON public.schools;
CREATE POLICY school_member_access ON public.schools
 FOR SELECT TO authenticated
 USING (public.is_active_school_member(id));
CREATE POLICY school_member_update ON public.schools
 FOR UPDATE TO authenticated
 USING (public.has_school_permission(id,'school.update'))
 WITH CHECK (public.has_school_permission(id,'school.update'));

-- Un utilisateur ne consulte et ne modifie que son propre profil.
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS user_self_access ON public.users;
CREATE POLICY user_self_access ON public.users
 FOR SELECT TO authenticated USING (id = auth.uid());
CREATE POLICY user_self_update ON public.users
 FOR UPDATE TO authenticated USING (id = auth.uid())
 WITH CHECK (id = auth.uid());

-- Le journal d'audit est consultable avec permission explicite.
DROP POLICY IF EXISTS audit_log_read ON public.audit_logs;
CREATE POLICY audit_log_read ON public.audit_logs
 FOR SELECT TO authenticated
 USING (public.has_school_permission(school_id,'audit.view'));

COMMIT;
