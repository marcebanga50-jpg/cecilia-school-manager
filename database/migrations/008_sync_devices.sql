
BEGIN;

-- =========================================================
-- 008_SYNC_DEVICES
-- Appareils, opérations hors ligne, synchronisation et conflits
-- =========================================================

-- ---------------------------------------------------------
-- 1. LIEN UNIQUE ENTRE ADHESION ET UTILISATEUR
-- ---------------------------------------------------------

-- Permet de vérifier qu'un appareil appartient bien
-- à un utilisateur membre de la même école.

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conrelid = 'public.school_memberships'::regclass
          AND conname = 'school_membership_id_school_user_unique'
    ) THEN
        ALTER TABLE public.school_memberships
        ADD CONSTRAINT school_membership_id_school_user_unique
        UNIQUE (id, school_id, user_id);
    END IF;
END;
$$;

-- ---------------------------------------------------------
-- 2. APPAREILS ENREGISTRES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_devices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,
    user_id UUID NOT NULL
        REFERENCES public.users(id) ON DELETE RESTRICT,
    membership_id UUID NOT NULL,
    device_uuid TEXT NOT NULL,
    device_name TEXT,
    platform TEXT NOT NULL
        CHECK (platform IN (
            'android',
            'ios',
            'windows',
            'macos',
            'linux',
            'web',
            'other'
        )),
    app_version TEXT,
    os_version TEXT,
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'blocked', 'revoked')),
    last_seen_at TIMESTAMPTZ,
    last_sync_at TIMESTAMPTZ,
    registered_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    revoked_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT sync_device_membership_fk
        FOREIGN KEY (membership_id, school_id, user_id)
        REFERENCES public.school_memberships(id, school_id, user_id)
        ON DELETE RESTRICT,

    CONSTRAINT sync_device_uuid_unique
        UNIQUE (school_id, device_uuid),

    CONSTRAINT sync_device_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT sync_device_revocation_check
        CHECK (
            (status = 'revoked' AND revoked_at IS NOT NULL)
            OR
            (status <> 'revoked' AND revoked_at IS NULL)
        )
);

-- ---------------------------------------------------------
-- 3. OPERATIONS DE SYNCHRONISATION
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_operations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,
    device_id UUID NOT NULL,
    user_id UUID NOT NULL
        REFERENCES public.users(id) ON DELETE RESTRICT,
    operation_uuid UUID NOT NULL,
    entity_name TEXT NOT NULL,
    entity_id UUID,
    operation_type TEXT NOT NULL
        CHECK (operation_type IN (
            'insert',
            'update',
            'delete'
        )),
    payload JSONB NOT NULL DEFAULT '{}'::JSONB,
    base_version BIGINT,
    client_timestamp TIMESTAMPTZ,
    received_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    processed_at TIMESTAMPTZ,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN (
            'pending',
            'processing',
            'applied',
            'conflict',
            'rejected',
            'failed'
        )),
    error_code TEXT,
    error_message TEXT,
    retry_count INTEGER NOT NULL DEFAULT 0
        CHECK (retry_count >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT sync_operation_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT sync_operation_uuid_unique
        UNIQUE (school_id, operation_uuid),

    CONSTRAINT sync_operation_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT sync_operation_processing_check
        CHECK (
            (status IN ('applied', 'conflict', 'rejected', 'failed')
                AND processed_at IS NOT NULL)
            OR
            (status IN ('pending', 'processing')
                AND processed_at IS NULL)
        )
);

-- ---------------------------------------------------------
-- 4. CURSEURS DE SYNCHRONISATION
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_cursors (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,
    device_id UUID NOT NULL,
    entity_name TEXT NOT NULL,
    last_server_version BIGINT NOT NULL DEFAULT 0
        CHECK (last_server_version >= 0),
    last_sync_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT sync_cursor_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT sync_cursor_device_entity_unique
        UNIQUE (device_id, entity_name)
);

-- ---------------------------------------------------------
-- 5. CONFLITS DE SYNCHRONISATION
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_conflicts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,
    operation_id UUID NOT NULL,
    entity_name TEXT NOT NULL,
    entity_id UUID,
    conflict_type TEXT NOT NULL
        CHECK (conflict_type IN (
            'version_mismatch',
            'concurrent_update',
            'deleted_on_server',
            'deleted_on_device',
            'permission_changed',
            'validation_error',
            'other'
        )),
    client_version BIGINT,
    server_version BIGINT,
    client_payload JSONB,
    server_payload JSONB,
    resolution_status TEXT NOT NULL DEFAULT 'pending'
        CHECK (resolution_status IN (
            'pending',
            'resolved_client',
            'resolved_server',
            'resolved_manual',
            'rejected'
        )),
    resolution_payload JSONB,
    resolved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    resolved_at TIMESTAMPTZ,
    resolution_notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT sync_conflict_operation_fk
        FOREIGN KEY (operation_id, school_id)
        REFERENCES public.sync_operations(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT sync_conflict_resolution_check
        CHECK (
            (resolution_status = 'pending' AND resolved_at IS NULL)
            OR
            (resolution_status <> 'pending' AND resolved_at IS NOT NULL)
        ),

    CONSTRAINT sync_conflict_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 6. EVENEMENTS DE SYNCHRONISATION
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,
    device_id UUID,
    operation_id UUID,
    event_type TEXT NOT NULL
        CHECK (event_type IN (
            'device_registered',
            'sync_started',
            'sync_completed',
            'operation_received',
            'operation_applied',
            'operation_rejected',
            'conflict_detected',
            'conflict_resolved',
            'device_blocked',
            'device_revoked',
            'error'
        )),
    event_details JSONB NOT NULL DEFAULT '{}'::JSONB,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT sync_event_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT sync_event_operation_fk
        FOREIGN KEY (operation_id, school_id)
        REFERENCES public.sync_operations(id, school_id)
        ON DELETE RESTRICT
);

-- ---------------------------------------------------------
-- 7. FICHIERS A SYNCHRONISER
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_files (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,
    device_id UUID NOT NULL,
    entity_name TEXT,
    entity_id UUID,
    file_name TEXT NOT NULL,
    storage_path TEXT NOT NULL,
    mime_type TEXT,
    file_size_bytes BIGINT NOT NULL
        CHECK (file_size_bytes >= 0),
    checksum_sha256 TEXT,
    direction TEXT NOT NULL
        CHECK (direction IN ('upload', 'download')),
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN (
            'pending',
            'transferring',
            'completed',
            'failed',
            'cancelled'
        )),
    retry_count INTEGER NOT NULL DEFAULT 0
        CHECK (retry_count >= 0),
    error_message TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    completed_at TIMESTAMPTZ,

    CONSTRAINT sync_file_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT sync_file_completion_check
        CHECK (
            (status = 'completed' AND completed_at IS NOT NULL)
            OR
            (status <> 'completed' AND completed_at IS NULL)
        ),

    CONSTRAINT sync_file_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 8. CACHE DE LICENCE HORS LIGNE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.device_license_cache (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,
    device_id UUID NOT NULL,
    edition_code TEXT NOT NULL
        CHECK (edition_code IN (
            'MAT_FR',
            'MAT_EN',
            'PRI_FR',
            'PRI_EN',
            'SEC_FR',
            'SEC_EN'
        )),
    signed_license_payload JSONB NOT NULL,
    license_signature TEXT NOT NULL,
    issued_at TIMESTAMPTZ NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    offline_valid_until TIMESTAMPTZ NOT NULL,
    last_verified_at TIMESTAMPTZ,
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'expired', 'revoked')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT device_license_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT device_license_dates_check
        CHECK (
            expires_at > issued_at
            AND offline_valid_until >= issued_at
        ),

    CONSTRAINT device_license_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 9. CONTROLE DES OPERATIONS IDEMPOTENTES
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION public.prevent_sync_operation_identity_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    IF NEW.school_id <> OLD.school_id
       OR NEW.device_id <> OLD.device_id
       OR NEW.user_id <> OLD.user_id
       OR NEW.operation_uuid <> OLD.operation_uuid
       OR NEW.entity_name <> OLD.entity_name
       OR NEW.operation_type <> OLD.operation_type THEN
        RAISE EXCEPTION
            'L''identité d''une opération de synchronisation ne peut pas être modifiée.';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_operation_identity
ON public.sync_operations;

CREATE TRIGGER trg_sync_operation_identity
BEFORE UPDATE ON public.sync_operations
FOR EACH ROW
EXECUTE FUNCTION public.prevent_sync_operation_identity_change();

-- ---------------------------------------------------------
-- 10. INDEX
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_sync_devices_user_status
    ON public.sync_devices(school_id, user_id, status);

CREATE INDEX IF NOT EXISTS idx_sync_devices_last_seen
    ON public.sync_devices(school_id, last_seen_at DESC);

CREATE INDEX IF NOT EXISTS idx_sync_operations_pending
    ON public.sync_operations(school_id, status, received_at)
    WHERE status IN ('pending', 'processing');

CREATE INDEX IF NOT EXISTS idx_sync_operations_entity
    ON public.sync_operations(school_id, entity_name, entity_id);

CREATE INDEX IF NOT EXISTS idx_sync_operations_device
    ON public.sync_operations(school_id, device_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_sync_cursors_device
    ON public.sync_cursors(school_id, device_id);

CREATE INDEX IF NOT EXISTS idx_sync_conflicts_pending
    ON public.sync_conflicts(school_id, created_at DESC)
    WHERE resolution_status = 'pending';

CREATE INDEX IF NOT EXISTS idx_sync_events_school_date
    ON public.sync_events(school_id, occurred_at DESC);

CREATE INDEX IF NOT EXISTS idx_sync_files_pending
    ON public.sync_files(school_id, status, created_at)
    WHERE status IN ('pending', 'transferring');

CREATE INDEX IF NOT EXISTS idx_device_license_expiry
    ON public.device_license_cache(school_id, device_id, offline_valid_until);

-- ---------------------------------------------------------
-- 11. UPDATED_AT TRIGGERS
-- ---------------------------------------------------------

DROP TRIGGER IF EXISTS trg_sync_devices_updated_at
ON public.sync_devices;

CREATE TRIGGER trg_sync_devices_updated_at
BEFORE UPDATE ON public.sync_devices
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_sync_cursors_updated_at
ON public.sync_cursors;

CREATE TRIGGER trg_sync_cursors_updated_at
BEFORE UPDATE ON public.sync_cursors
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_device_license_cache_updated_at
ON public.device_license_cache;

CREATE TRIGGER trg_device_license_cache_updated_at
BEFORE UPDATE ON public.device_license_cache
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

COMMIT;
