
-- ============================================================
-- CECILIA SCHOOL MANAGER
-- MIGRATION 001 : CORE DATABASE
-- PostgreSQL / Supabase
-- VERSION CORRIGEE
-- ============================================================

BEGIN;

-- ============================================================
-- 1. CATALOGUE DES SIX EDITIONS COMMERCIALES
-- ============================================================

CREATE TABLE IF NOT EXISTS public.school_editions (
    edition_code TEXT PRIMARY KEY,
    edition_name TEXT NOT NULL,
    education_level TEXT NOT NULL,
    language_code TEXT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_education_level
        CHECK (
            education_level IN (
                'MATERNELLE',
                'PRIMAIRE',
                'SECONDAIRE'
            )
        ),

    CONSTRAINT valid_language_code
        CHECK (language_code IN ('fr', 'en')),

    CONSTRAINT valid_edition_code
        CHECK (
            edition_code IN (
                'MAT_FR',
                'MAT_EN',
                'PRI_FR',
                'PRI_EN',
                'SEC_FR',
                'SEC_EN'
            )
        ),

    CONSTRAINT edition_name_not_empty
        CHECK (LENGTH(TRIM(edition_name)) > 0)
);

INSERT INTO public.school_editions (
    edition_code,
    edition_name,
    education_level,
    language_code
)
VALUES
    ('MAT_FR', 'Maternelle francophone', 'MATERNELLE', 'fr'),
    ('MAT_EN', 'Maternelle anglophone', 'MATERNELLE', 'en'),
    ('PRI_FR', 'Primaire francophone', 'PRIMAIRE', 'fr'),
    ('PRI_EN', 'Primary English', 'PRIMAIRE', 'en'),
    ('SEC_FR', 'Secondaire francophone', 'SECONDAIRE', 'fr'),
    ('SEC_EN', 'Secondary English', 'SECONDAIRE', 'en')

ON CONFLICT (edition_code) DO NOTHING;


-- ============================================================
-- 2. ETABLISSEMENTS SCOLAIRES
-- ============================================================

CREATE TABLE IF NOT EXISTS public.schools (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_code TEXT NOT NULL UNIQUE,

    name TEXT NOT NULL,

    country_code CHAR(2) NOT NULL DEFAULT 'CM',

    country TEXT NOT NULL DEFAULT 'Cameroun',

    city TEXT,

    address TEXT,

    phone TEXT,

    email TEXT,

    logo_url TEXT,

    status TEXT NOT NULL DEFAULT 'active',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_school_status
        CHECK (
            status IN (
                'active',
                'suspended',
                'archived'
            )
        ),

    CONSTRAINT school_code_not_empty
        CHECK (LENGTH(TRIM(school_code)) > 0),

    CONSTRAINT school_name_not_empty
        CHECK (LENGTH(TRIM(name)) > 0),

    CONSTRAINT school_country_code_format
        CHECK (country_code ~ '^[A-Z]{2}$'),

    CONSTRAINT school_email_format
        CHECK (
            email IS NULL
            OR email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$'
        )
);

CREATE INDEX IF NOT EXISTS idx_schools_status
    ON public.schools(status);

CREATE INDEX IF NOT EXISTS idx_schools_country_city
    ON public.schools(country_code, city);


-- ============================================================
-- 3. LICENCES COMMERCIALES
-- Une licence correspond a une edition commerciale.
-- La cle secrete n'est stockee que sous forme de hash.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.school_licenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id)
        ON DELETE RESTRICT,

    edition_code TEXT NOT NULL
        REFERENCES public.school_editions(edition_code)
        ON DELETE RESTRICT,

    license_key_hash TEXT NOT NULL UNIQUE,

    start_date DATE NOT NULL,

    expiry_date DATE NOT NULL,

    status TEXT NOT NULL DEFAULT 'active',

    max_devices INTEGER NOT NULL DEFAULT 5,

    offline_grace_days INTEGER NOT NULL DEFAULT 30,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_license_status
        CHECK (
            status IN (
                'active',
                'expired',
                'suspended',
                'revoked'
            )
        ),

    CONSTRAINT valid_license_dates
        CHECK (expiry_date >= start_date),

    CONSTRAINT valid_license_key_hash
        CHECK (LENGTH(TRIM(license_key_hash)) >= 32),

    CONSTRAINT valid_max_devices
        CHECK (max_devices BETWEEN 1 AND 1000),

    CONSTRAINT valid_offline_grace
        CHECK (offline_grace_days BETWEEN 0 AND 90),

    CONSTRAINT unique_license_school_edition
        UNIQUE (id, school_id, edition_code)
);

CREATE INDEX IF NOT EXISTS idx_school_licenses_school
    ON public.school_licenses(school_id);

CREATE INDEX IF NOT EXISTS idx_school_licenses_edition
    ON public.school_licenses(edition_code);

CREATE INDEX IF NOT EXISTS idx_school_licenses_expiry
    ON public.school_licenses(expiry_date);

CREATE INDEX IF NOT EXISTS idx_school_licenses_status
    ON public.school_licenses(status);


-- Une seule licence active par edition et par ecole.

CREATE UNIQUE INDEX IF NOT EXISTS
    uq_school_active_edition_license
ON public.school_licenses (
    school_id,
    edition_code
)
WHERE status = 'active';


-- ============================================================
-- 4. PARAMETRES DES ETABLISSEMENTS
-- ============================================================

CREATE TABLE IF NOT EXISTS public.school_settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL UNIQUE
        REFERENCES public.schools(id)
        ON DELETE CASCADE,

    academic_year_label TEXT,

    currency_code CHAR(3) NOT NULL DEFAULT 'XAF',

    default_language TEXT NOT NULL DEFAULT 'fr',

    timezone TEXT NOT NULL DEFAULT 'Africa/Douala',

    phone_country_code TEXT NOT NULL DEFAULT '+237',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_default_language
        CHECK (default_language IN ('fr', 'en')),

    CONSTRAINT valid_currency_code
        CHECK (currency_code ~ '^[A-Z]{3}$'),

    CONSTRAINT valid_phone_country_code
        CHECK (phone_country_code ~ '^\+[1-9][0-9]{0,3}$'),

    CONSTRAINT unique_settings_school_pair
        UNIQUE (id, school_id)
);


-- ============================================================
-- 5. FONCTION DE MISE A JOUR AUTOMATIQUE
-- ============================================================

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;


-- ============================================================
-- 6. DECLENCHEUR POUR LES ETABLISSEMENTS
-- ============================================================

DROP TRIGGER IF EXISTS trg_schools_updated_at
ON public.schools;

CREATE TRIGGER trg_schools_updated_at
BEFORE UPDATE ON public.schools
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


-- ============================================================
-- 7. DECLENCHEUR POUR LES LICENCES
-- ============================================================

DROP TRIGGER IF EXISTS trg_licenses_updated_at
ON public.school_licenses;

CREATE TRIGGER trg_licenses_updated_at
BEFORE UPDATE ON public.school_licenses
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


-- ============================================================
-- 8. DECLENCHEUR POUR LES PARAMETRES
-- ============================================================

DROP TRIGGER IF EXISTS trg_settings_updated_at
ON public.school_settings;

CREATE TRIGGER trg_settings_updated_at
BEFORE UPDATE ON public.school_settings
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


-- ============================================================
-- FIN DE LA MIGRATION 001
-- ============================================================

COMMIT;
