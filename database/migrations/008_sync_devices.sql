
BEGIN;

-- =========================================================
-- CECILIA SCHOOL MANAGER
-- MIGRATION 008 : OFFLINE SYNC AND DEVICES
-- =========================================================

-- ---------------------------------------------------------
-- 1. APPAREILS ENREGISTRES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_devices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,
    user_id UUID NOT NULL,
    membership_id UUID NOT NULL,

    device_uuid VARCHAR(150) NOT NULL,
    device_name VARCHAR(150),
    platform VARCHAR(30) NOT NULL
        CHECK (platform IN ('android', 'ios', 'windows', 'macos', 'linux', 'web', 'other')),

    app_version VARCHAR(50),
    os_version VARCHAR(100),

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'blocked', 'revoked')),

    last_seen_at TIMESTAMPTZ,
    last_sync_at TIMESTAMPTZ,

    registered_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    revoked_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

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
-- 2. OPERATIONS DE SYNCHRONISATION
-- Chaque operation possede un identifiant unique.
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_operations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,
    device_id UUID NOT NULL,
    user_id UUID NOT NULL,

    operation_uuid UUID NOT NULL,

    entity_type VARCHAR(100) NOT NULL,
    entity_id UUID,

    operation_type VARCHAR(20) NOT NULL
        CHECK (operation_type IN ('insert', 'update', 'delete')),

    payload JSONB NOT NULL DEFAULT '{}'::JSONB,

    client_version BIGINT NOT NULL DEFAULT 1
        CHECK (client_version > 0),

    server_version BIGINT,

    status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (status IN (
            'pending',
            'processing',
            'applied',
            'conflict',
            'rejected',
            'failed'
        )),

    error_message TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ,

    CONSTRAINT sync_operation_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT sync_operation_idempotency_unique
        UNIQUE (school_id, operation_uuid),

    CONSTRAINT sync_operation_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 3. CURSEURS DE SYNCHRONISATION
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_cursors (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,
    device_id UUID NOT NULL,

    entity_type VARCHAR(100) NOT NULL,

    last_server_version BIGINT NOT NULL DEFAULT 0,
    last_synced_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT sync_cursor_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT sync_cursor_unique
        UNIQUE (device_id, entity_type)
);

-- ---------------------------------------------------------
-- 4. CONFLITS DE SYNCHRONISATION
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_conflicts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,
    operation_id UUID NOT NULL,

    entity_type VARCHAR(100) NOT NULL,
    entity_id UUID,

    local_payload JSONB NOT NULL,
    server_payload JSONB NOT NULL,

    conflict_reason TEXT NOT NULL,

    resolution_status VARCHAR(20) NOT NULL DEFAULT 'open'
        CHECK (resolution_status IN (
            'open',
            'resolved_local',
            'resolved_server',
            'resolved_manual',
            'rejected'
        )),

    resolution_payload JSONB,

    resolved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    resolved_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT sync_conflict_operation_fk
        FOREIGN KEY (operation_id, school_id)
        REFERENCES public.sync_operations(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT sync_conflict_resolution_check
        CHECK (
            (
                resolution_status = 'open'
                AND resolved_at IS NULL
            )
            OR
            (
                resolution_status <> 'open'
                AND resolved_at IS NOT NULL
            )
        )
);

-- ---------------------------------------------------------
-- 5. HISTORIQUE DES SYNCHRONISATIONS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,
    device_id UUID NOT NULL,

    sync_direction VARCHAR(20) NOT NULL
        CHECK (sync_direction IN ('upload', 'download', 'bidirectional')),

    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,

    records_sent INTEGER NOT NULL DEFAULT 0,
    records_received INTEGER NOT NULL DEFAULT 0,
    records_failed INTEGER NOT NULL DEFAULT 0,

    status VARCHAR(20) NOT NULL DEFAULT 'running'
        CHECK (status IN ('running', 'completed', 'failed', 'partial')),

    error_details TEXT,

    CONSTRAINT sync_log_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT sync_log_counts_check
        CHECK (
            records_sent >= 0
            AND records_received >= 0
            AND records_failed >= 0
        )
);

-- ---------------------------------------------------------
-- 6. FICHIERS A SYNCHRONISER
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.sync_files (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    device_id UUID,

    entity_type VARCHAR(100) NOT NULL,
    entity_id UUID,

    file_name VARCHAR(255) NOT NULL,
    storage_path TEXT NOT NULL,

    mime_type VARCHAR(150),
    file_size BIGINT NOT NULL CHECK (file_size >= 0),

    checksum_sha256 VARCHAR(64),

    sync_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (sync_status IN (
            'pending',
            'uploaded',
            'downloaded',
            'failed'
        )),

    uploaded_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT sync_file_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT
);

-- ---------------------------------------------------------
-- 7. CACHE DES LICENCES HORS LIGNE
-- Ne jamais stocker une cle secrete en clair.
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.offline_license_cache (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    device_id UUID NOT NULL,

    license_code_hash VARCHAR(255) NOT NULL,
    edition_code VARCHAR(20) NOT NULL
        CHECK (edition_code IN (
            'MAT_FR',
            'MAT_EN',
            'PRI_FR',
            'PRI_EN',
            'SEC_FR',
            'SEC_EN'
        )),

    license_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (license_status IN (
            'active',
            'expired',
            'suspended',
            'revoked'
        )),

    validated_at TIMESTAMPTZ NOT NULL,
    offline_expires_at TIMESTAMPTZ NOT NULL,

    signed_license_payload JSONB,
    signature TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT offline_license_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT offline_license_device_unique
        UNIQUE (school_id, device_id)
);

-- ---------------------------------------------------------
-- 8. INDEX DE PERFORMANCE
-- ---------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_sync_devices_user
ON public.sync_devices(school_id, user_id);

CREATE INDEX IF NOT EXISTS idx_sync_devices_status
ON public.sync_devices(school_id, status);

CREATE INDEX IF NOT EXISTS idx_sync_operations_status
ON public.sync_operations(school_id, status, created_at);

CREATE INDEX IF NOT EXISTS idx_sync_operations_device
ON public.sync_operations(device_id, created_at);

CREATE INDEX IF NOT EXISTS idx_sync_operations_entity
ON public.sync_operations(school_id, entity_type, entity_id);

CREATE INDEX IF NOT EXISTS idx_sync_cursors_device
ON public.sync_cursors(device_id, entity_type);

CREATE INDEX IF NOT EXISTS idx_sync_conflicts_status
ON public.sync_conflicts(school_id, resolution_status);

CREATE INDEX IF NOT EXISTS idx_sync_logs_device
ON public.sync_logs(device_id, started_at DESC);

CREATE INDEX IF NOT EXISTS idx_sync_files_entity
ON public.sync_files(school_id, entity_type, entity_id);

CREATE INDEX IF NOT EXISTS idx_offline_license_expiry
ON public.offline_license_cache(school_id, offline_expires_at);

-- ---------------------------------------------------------
-- 9. MISE A JOUR AUTOMATIQUE DES DATES
-- ---------------------------------------------------------

DROP TRIGGER IF EXISTS trg_sync_devices_updated_at
ON public.sync_devices;

CREATE TRIGGER trg_sync_devices_updated_at
BEFORE UPDATE ON public.sync_devices
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_sync_cursors_updated_at
ON public.sync_cursors;

CREATE TRIGGER trg_sync_cursors_updated_at
BEFORE UPDATE ON public.sync_cursors
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_offline_license_updated_at
ON public.offline_license_cache;

CREATE TRIGGER trg_offline_license_updated_at
BEFORE UPDATE ON public.offline_license_cache
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

COMMIT;
