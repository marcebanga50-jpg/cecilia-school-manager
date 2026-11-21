BEGIN;

-- 008 : APPAREILS ET SYNCHRONISATION HORS LIGNE

-- Cle composite requise pour garantir que l'appareil appartient
-- a l'utilisateur de cette adhesion scolaire.
ALTER TABLE public.school_memberships
 ADD CONSTRAINT school_membership_id_school_user_unique
 UNIQUE (id, school_id, user_id);

CREATE TABLE IF NOT EXISTS public.sync_devices (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
 user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
 membership_id UUID NOT NULL,
 device_uuid VARCHAR(150) NOT NULL,
 device_name VARCHAR(150),
 platform VARCHAR(30) NOT NULL CHECK (platform IN ('android','ios','windows','macos','linux','web','other')),
 app_version VARCHAR(50),
 os_version VARCHAR(100),
 status VARCHAR(20) NOT NULL DEFAULT 'active' CHECK (status IN ('active','blocked','revoked')),
 last_seen_at TIMESTAMPTZ,
 last_sync_at TIMESTAMPTZ,
 registered_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 revoked_at TIMESTAMPTZ,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (membership_id, school_id, user_id)
  REFERENCES public.school_memberships(id, school_id, user_id) ON DELETE RESTRICT,
 UNIQUE (school_id, device_uuid),
 UNIQUE (id, school_id),
 CHECK ((status='revoked' AND revoked_at IS NOT NULL) OR (status<>'revoked' AND revoked_at IS NULL))
);

CREATE TABLE IF NOT EXISTS public.sync_operations (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
 device_id UUID NOT NULL,
 user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
 operation_uuid UUID NOT NULL,
 entity_type VARCHAR(100) NOT NULL,
 entity_id UUID,
 operation_type VARCHAR(20) NOT NULL CHECK (operation_type IN ('insert','update','delete')),
 payload JSONB NOT NULL DEFAULT '{}'::jsonb,
 client_version BIGINT NOT NULL DEFAULT 1 CHECK (client_version > 0),
 server_version BIGINT,
 status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','processing','applied','conflict','rejected','failed')),
 error_message TEXT,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 processed_at TIMESTAMPTZ,
 FOREIGN KEY (device_id, school_id) REFERENCES public.sync_devices(id, school_id) ON DELETE RESTRICT,
 UNIQUE (school_id, operation_uuid),
 UNIQUE (id, school_id)
);

CREATE TABLE IF NOT EXISTS public.sync_cursors (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
 device_id UUID NOT NULL,
 entity_type VARCHAR(100) NOT NULL,
 last_server_version BIGINT NOT NULL DEFAULT 0,
 last_synced_at TIMESTAMPTZ,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (device_id, school_id) REFERENCES public.sync_devices(id, school_id) ON DELETE RESTRICT,
 UNIQUE (device_id, entity_type)
);

CREATE TABLE IF NOT EXISTS public.sync_conflicts (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
 operation_id UUID NOT NULL,
 entity_type VARCHAR(100) NOT NULL,
 entity_id UUID,
 local_payload JSONB NOT NULL,
 server_payload JSONB NOT NULL,
 conflict_reason TEXT NOT NULL,
 resolution_status VARCHAR(20) NOT NULL DEFAULT 'open'
  CHECK (resolution_status IN ('open','resolved_local','resolved_server','resolved_manual','rejected')),
 resolution_payload JSONB,
 resolved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
 resolved_at TIMESTAMPTZ,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (operation_id, school_id) REFERENCES public.sync_operations(id, school_id) ON DELETE RESTRICT,
 CHECK ((resolution_status='open' AND resolved_at IS NULL) OR (resolution_status<>'open' AND resolved_at IS NOT NULL))
);

CREATE TABLE IF NOT EXISTS public.sync_logs (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
 device_id UUID NOT NULL,
 sync_direction VARCHAR(20) NOT NULL CHECK (sync_direction IN ('upload','download','bidirectional')),
 started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 completed_at TIMESTAMPTZ,
 records_sent INTEGER NOT NULL DEFAULT 0 CHECK (records_sent >= 0),
 records_received INTEGER NOT NULL DEFAULT 0 CHECK (records_received >= 0),
 records_failed INTEGER NOT NULL DEFAULT 0 CHECK (records_failed >= 0),
 status VARCHAR(20) NOT NULL DEFAULT 'running' CHECK (status IN ('running','completed','failed','partial')),
 error_details TEXT,
 FOREIGN KEY (device_id, school_id) REFERENCES public.sync_devices(id, school_id) ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS public.sync_files (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
 device_id UUID,
 entity_type VARCHAR(100) NOT NULL,
 entity_id UUID,
 file_name VARCHAR(255) NOT NULL,
 storage_path TEXT NOT NULL,
 mime_type VARCHAR(150),
 file_size BIGINT NOT NULL CHECK (file_size >= 0),
 checksum_sha256 VARCHAR(64),
 sync_status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (sync_status IN ('pending','uploaded','downloaded','failed')),
 uploaded_at TIMESTAMPTZ,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (device_id, school_id) REFERENCES public.sync_devices(id, school_id) ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS public.offline_license_cache (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id UUID NOT NULL,
 device_id UUID NOT NULL,
 license_code_hash VARCHAR(255) NOT NULL,
 edition_code TEXT NOT NULL REFERENCES public.school_editions(edition_code),
 license_status VARCHAR(20) NOT NULL DEFAULT 'active' CHECK (license_status IN ('active','expired','suspended','revoked')),
 validated_at TIMESTAMPTZ NOT NULL,
 offline_expires_at TIMESTAMPTZ NOT NULL,
 signed_license_payload JSONB,
 signature TEXT NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 FOREIGN KEY (device_id, school_id) REFERENCES public.sync_devices(id, school_id) ON DELETE RESTRICT,
 UNIQUE (school_id, device_id)
);

CREATE INDEX IF NOT EXISTS idx_sync_devices_user_status ON public.sync_devices(school_id,user_id,status);
CREATE INDEX IF NOT EXISTS idx_sync_operations_pending ON public.sync_operations(school_id,status,created_at);
CREATE INDEX IF NOT EXISTS idx_sync_operations_entity ON public.sync_operations(school_id,entity_type,entity_id);
CREATE INDEX IF NOT EXISTS idx_sync_cursors_device ON public.sync_cursors(device_id,entity_type);
CREATE INDEX IF NOT EXISTS idx_sync_conflicts_pending ON public.sync_conflicts(school_id,resolution_status);
CREATE INDEX IF NOT EXISTS idx_sync_logs_device ON public.sync_logs(device_id,started_at DESC);
CREATE INDEX IF NOT EXISTS idx_sync_files_entity ON public.sync_files(school_id,entity_type,entity_id);
CREATE INDEX IF NOT EXISTS idx_offline_license_expiry ON public.offline_license_cache(school_id,offline_expires_at);

DO $$
DECLARE t TEXT;
BEGIN
 FOREACH t IN ARRAY ARRAY['sync_devices','sync_cursors','offline_license_cache'] LOOP
  EXECUTE format('DROP TRIGGER IF EXISTS %I ON public.%I','trg_'||t||'_updated_at',t);
  EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.set_updated_at()','trg_'||t||'_updated_at',t);
 END LOOP;
END $$;

COMMIT;
