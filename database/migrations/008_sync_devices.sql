
BEGIN;

-- =====================================================
-- 008 : APPAREILS ET SYNCHRONISATION HORS LIGNE
-- =====================================================

-- 1. APPAREILS ENREGISTRES
CREATE TABLE IF NOT EXISTS public.sync_devices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    user_id UUID NOT NULL REFERENCES public.users(id),
    device_uuid VARCHAR(150) NOT NULL,
    device_name VARCHAR(150),
    platform VARCHAR(30),
    app_version VARCHAR(50),
    last_sync_at TIMESTAMPTZ,
    last_seen_at TIMESTAMPTZ,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT sync_device_unique
        UNIQUE (school_id, user_id, device_uuid),

    CONSTRAINT sync_device_id_school_unique
        UNIQUE (id, school_id)
);


-- 2. OPERATIONS EN ATTENTE DE SYNCHRONISATION
CREATE TABLE IF NOT EXISTS public.sync_operations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    device_id UUID NOT NULL,
    operation_uuid UUID NOT NULL,
    entity_type VARCHAR(100) NOT NULL,
    entity_id UUID,
    operation_type VARCHAR(20) NOT NULL
        CHECK (operation_type IN (
            'insert',
            'update',
            'delete'
        )),
    payload JSONB NOT NULL DEFAULT '{}'::JSONB,
    base_version BIGINT,
    status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (status IN (
            'pending',
            'processing',
            'completed',
            'conflict',
            'failed'
        )),
    error_message TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ,

    CONSTRAINT sync_operation_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id),

    CONSTRAINT sync_operation_unique
        UNIQUE (school_id, operation_uuid)
);


-- 3. CURSEURS DE SYNCHRONISATION
CREATE TABLE IF NOT EXISTS public.sync_cursors (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    device_id UUID NOT NULL,
    entity_type VARCHAR(100) NOT NULL,
    last_sync_cursor TEXT,
    last_sync_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT sync_cursor_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id),

    CONSTRAINT sync_cursor_unique
        UNIQUE (school_id, device_id, entity_type)
);


-- 4. CONFLITS DE SYNCHRONISATION
CREATE TABLE IF NOT EXISTS public.sync_conflicts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    operation_id UUID NOT NULL,
    entity_type VARCHAR(100) NOT NULL,
    entity_id UUID,
    local_data JSONB NOT NULL,
    server_data JSONB NOT NULL,
    conflict_reason TEXT,
    resolution_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (resolution_status IN (
            'pending',
            'resolved_local',
            'resolved_server',
            'merged',
            'rejected'
        )),
    resolution_data JSONB,
    resolved_by UUID REFERENCES public.users(id),
    resolved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT sync_conflict_operation_fk
        FOREIGN KEY (operation_id)
        REFERENCES public.sync_operations(id)
);


-- 5. JOURNAL DES SYNCHRONISATIONS
CREATE TABLE IF NOT EXISTS public.sync_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    device_id UUID NOT NULL,
    event_type VARCHAR(30) NOT NULL
        CHECK (event_type IN (
            'sync_started',
            'sync_completed',
            'sync_failed',
            'conflict_detected',
            'device_registered',
            'device_deactivated'
        )),
    details JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT sync_event_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
);


-- 6. FICHIERS EN ATTENTE DE SYNCHRONISATION
CREATE TABLE IF NOT EXISTS public.sync_files (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    device_id UUID NOT NULL,
    entity_type VARCHAR(100),
    entity_id UUID,
    file_name VARCHAR(255) NOT NULL,
    storage_path TEXT NOT NULL,
    mime_type VARCHAR(150),
    file_size BIGINT CHECK (file_size IS NULL OR file_size >= 0),
    checksum VARCHAR(128),
    upload_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (upload_status IN (
            'pending',
            'uploading',
            'uploaded',
            'failed'
        )),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    uploaded_at TIMESTAMPTZ,

    CONSTRAINT sync_file_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id)
);


-- 7. CACHE LOCAL DES LICENCES
CREATE TABLE IF NOT EXISTS public.device_license_cache (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    device_id UUID NOT NULL,
    edition_code VARCHAR(20) NOT NULL,
    license_status VARCHAR(20) NOT NULL,
    license_expires_at TIMESTAMPTZ,
    last_server_validation TIMESTAMPTZ,
    offline_grace_until TIMESTAMPTZ,
    signed_license_payload JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT device_license_device_fk
        FOREIGN KEY (device_id, school_id)
        REFERENCES public.sync_devices(id, school_id),

    CONSTRAINT device_license_unique
        UNIQUE (school_id, device_id, edition_code)
);


-- 8. INDEX
CREATE INDEX IF NOT EXISTS idx_sync_devices_user
ON public.sync_devices(school_id, user_id);

CREATE INDEX IF NOT EXISTS idx_sync_operations_status
ON public.sync_operations(school_id, status, created_at);

CREATE INDEX IF NOT EXISTS idx_sync_operations_device
ON public.sync_operations(school_id, device_id);

CREATE INDEX IF NOT EXISTS idx_sync_conflicts_status
ON public.sync_conflicts(school_id, resolution_status);

CREATE INDEX IF NOT EXISTS idx_sync_events_device
ON public.sync_events(school_id, device_id, created_at);

CREATE INDEX IF NOT EXISTS idx_sync_files_status
ON public.sync_files(school_id, upload_status);

CREATE INDEX IF NOT EXISTS idx_device_license_expiry
ON public.device_license_cache(school_id, license_expires_at);


-- 9. MISE A JOUR AUTOMATIQUE
DROP TRIGGER IF EXISTS update_sync_devices_updated_at
ON public.sync_devices;

CREATE TRIGGER update_sync_devices_updated_at
BEFORE UPDATE ON public.sync_devices
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_sync_cursors_updated_at
ON public.sync_cursors;

CREATE TRIGGER update_sync_cursors_updated_at
BEFORE UPDATE ON public.sync_cursors
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_device_license_updated_at
ON public.device_license_cache;

CREATE TRIGGER update_device_license_updated_at
BEFORE UPDATE ON public.device_license_cache
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

COMMIT;

