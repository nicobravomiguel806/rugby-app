-- C-03 · Solo para pruebas locales sin Supabase CLI (ADR 0012): reproduce lo mínimo del esquema `storage` de Supabase
-- (tablas `buckets` y `objects` con RLS activa, `storage.foldername()` y los privilegios que Supabase da a los roles
-- de la API), igual que 00_auth_stub.sql hace con `auth`. run-db-tests.sh lo aplica después de 00_auth_stub.sql.
-- En Supabase este archivo NO se aplica: el esquema storage real ya existe. Riesgo: el stub puede desviarse del
-- esquema real; entrega verifica las políticas en dev (C-03 §3.7).
create schema if not exists storage;

create table if not exists storage.buckets (
  id text primary key,
  name text not null unique,
  owner uuid,
  owner_id text,
  public boolean default false,
  file_size_limit bigint,
  allowed_mime_types text[],
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table if not exists storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text references storage.buckets(id),
  name text,
  owner uuid,
  owner_id text,
  metadata jsonb,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  constraint bucketid_objname unique (bucket_id, name)
);

alter table storage.buckets enable row level security;
alter table storage.objects enable row level security;

-- Igual que en Supabase: las carpetas de la ruta, sin el nombre del archivo ('a/b/c.jpg' → {a,b}).
create or replace function storage.foldername(name text) returns text[] language plpgsql immutable as $$
declare
  _parts text[];
begin
  select string_to_array(name, '/') into _parts;
  return _parts[1:array_length(_parts, 1) - 1];
end $$;

-- Supabase da todos los privilegios de tabla a los roles de la API y deja la decisión a RLS. Se reproduce así para que
-- las pruebas midan las políticas y no la falta de un grant.
grant usage on schema storage to anon, authenticated, service_role;
grant select, insert, update, delete on storage.objects to anon, authenticated, service_role;
grant select, insert, update, delete on storage.buckets to anon, authenticated, service_role;
grant execute on function storage.foldername(text) to anon, authenticated, service_role;
