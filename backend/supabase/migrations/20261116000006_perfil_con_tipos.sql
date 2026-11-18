-- C-03 · Crear perfil con tipos (CA-1 a CA-9; reglas en docs/domain-model.md §1; ADR 0012; diseño en
-- docs/historias/C-03.md §3.3). Supabase dev tiene 0 perfiles y 0 tipos (2026-11-16): las columnas nuevas nacen
-- `not null` sin rellenar datos.
--
-- 1) `profiles`: nombre y apellidos por separado (1 a 50 puntos de código, ya recortados), liga y fecha opcionales,
--    `photo_path` (ruta del objeto en el bucket, no una URL).
-- 2) `privado.validar_perfil`: trigger de restricción diferido (al confirmar): al menos un tipo; foto si hay un tipo
--    distinto de fan; la foto existe en `avatars` y está en la carpeta del perfil.
-- 3) RPC `public.crear_perfil`: todo o nada, idempotente, `security invoker` sobre `auth.uid()`.
-- 4) Políticas: `perfiles_alta` sin liga y con el aviso vigente; `tipos_alta` para cualquier tipo propio (D-1).
-- 5) D-1: `privado.es_medico()` sale de la membresía `medico` aprobada, no del tipo declarado; esa membresía la aprueba
--    un admin de la liga del equipo y nadie resuelve su propia afiliación (H-1 de seguridad). Las columnas que definen
--    permisos (liga del equipo; persona, equipo y rol de una afiliación) no se cambian desde la app (H-6, H-7).
-- 6) Storage: bucket privado `avatars` (solo JPEG, 5 MB) y políticas por carpeta sobre `storage.objects`.
-- 7) Permisos explícitos de las funciones nuevas o recreadas.

-- ── 1. profiles ─────────────────────────────────────────────────────────────────
-- `char_length` cuenta puntos de código, igual que Domain (Swift `unicodeScalars`, Kotlin `codePointCount`).
-- `x = btrim(x)`: el servidor exige el mismo recorte que Domain (P-7); la RPC aplica `btrim`.
alter table public.profiles
  drop column full_name,
  drop column photo_url,
  add column first_name text not null
    constraint profiles_first_name_valido check (char_length(first_name) between 1 and 50 and first_name = btrim(first_name)),
  add column last_name text not null
    constraint profiles_last_name_valido check (char_length(last_name) between 1 and 50 and last_name = btrim(last_name)),
  add column photo_path text
    constraint profiles_photo_path_valido check (photo_path is null or photo_path ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.jpg$'),
  -- El aficionado no necesita liga (domain-model.md §0); la liga llega con la afiliación al equipo (E-02 / E-03).
  alter column community_id drop not null,
  -- La fecha de nacimiento llega con C-05 (D-9). `privado.es_menor` da false con fecha nula: pendiente para C-05.
  alter column birth_date drop not null;

-- ── 2. Invariantes del perfil (al confirmar la transacción) ─────────────────────
-- `security definer` porque lee `storage.objects` (y los tipos) sin depender de RLS; `search_path` fijo (ADR 0003).
create or replace function privado.validar_perfil() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
  v_foto text;
begin
  if tg_table_name = 'profiles' then
    v_id := new.id;
  elsif tg_op = 'DELETE' then
    v_id := old.profile_id;
  else
    v_id := new.profile_id;
  end if;

  select p.photo_path into v_foto from public.profiles p where p.id = v_id;
  if not found then
    return null;  -- el perfil se borró en la misma transacción (p. ej., baja de cuenta en cascada)
  end if;

  if not exists (select 1 from public.profile_types t where t.profile_id = v_id) then
    raise exception 'sin_tipos' using errcode = '22023';
  end if;
  if v_foto is null and exists (select 1 from public.profile_types t where t.profile_id = v_id and t.type <> 'fan') then
    raise exception 'foto_obligatoria' using errcode = '22023';
  end if;
  -- H-4 y H-9 (seguridad, rondas 1 y 2): candado de aviso por perfil hasta el commit, el mismo que toma `avatars_baja`
  -- (`privado.foto_borrable`). Un borrado en curso se espera y luego se ve (cada consulta de esta función toma una
  -- instantánea nueva); un borrado posterior espera al commit del perfil y entonces ve que la foto está en uso.
  if v_foto is not null then
    perform pg_advisory_xact_lock(hashtextextended('perfil:' || v_id::text, 0));
  end if;
  if v_foto is not null and (
       split_part(v_foto, '/', 1) <> v_id::text
       or not exists (select 1 from storage.objects o where o.bucket_id = 'avatars' and o.name = v_foto)) then
    raise exception 'foto_invalida' using errcode = '22023';
  end if;
  return null;
end $$;

create constraint trigger perfil_valido
  after insert or update on public.profiles
  deferrable initially deferred
  for each row execute function privado.validar_perfil();

create constraint trigger tipos_validos
  after insert or update or delete on public.profile_types
  deferrable initially deferred
  for each row execute function privado.validar_perfil();

-- ── 3. RPC crear_perfil ─────────────────────────────────────────────────────────
-- Actúa sobre auth.uid() (no recibe usuario ni liga ni fecha). Si el perfil ya existía (otro dispositivo o respuesta
-- perdida), no cambia nada y devuelve el existente con `creado = false` (CA-9). Todo en una transacción: si un paso o
-- el trigger diferido fallan, no queda nada (CA-8). Dos llamadas simultáneas se serializan en la PK de `profiles`.
-- `security invoker`: RLS aplica y CP-151a sigue en 0 funciones `security definer` en public.
create or replace function public.crear_perfil(
  p_nombre text,
  p_apellidos text,
  p_tipos public.tipo_perfil[],
  p_foto text default null
) returns table (id uuid, first_name text, last_name text, photo_path text, tipos public.tipo_perfil[], creado boolean)
language plpgsql security invoker set search_path = public, pg_temp as $$
#variable_conflict use_column
declare
  v_uid uuid := auth.uid();
  v_creado boolean := false;
begin
  if v_uid is null then
    raise exception 'crear_perfil requiere una sesión de usuario' using errcode = '42501';
  end if;
  if p_tipos is null or cardinality(p_tipos) = 0 or array_position(p_tipos, null) is not null then
    raise exception 'sin_tipos' using errcode = '22023';
  end if;

  insert into public.profiles (id, first_name, last_name, photo_path)
  values (v_uid, btrim(p_nombre), btrim(p_apellidos), p_foto)
  on conflict on constraint profiles_pkey do nothing;

  if found then
    insert into public.profile_types (profile_id, type)
    select distinct v_uid, t from unnest(p_tipos) as t
    on conflict do nothing;
    v_creado := true;
  end if;

  return query
  select p.id, p.first_name, p.last_name, p.photo_path,
         coalesce((select array_agg(pt.type order by pt.type) from public.profile_types pt where pt.profile_id = p.id),
                  '{}'::public.tipo_perfil[]),
         v_creado
  from public.profiles p
  where p.id = v_uid;
end $$;

-- ── 4. Políticas de profiles y profile_types ────────────────────────────────────
-- Nadie se da de alta en una liga (AT-18 b) y sin el aviso vigente no hay perfil (CA-7; ADR 0009).
drop policy perfiles_alta on public.profiles;
create policy perfiles_alta on public.profiles for insert to authenticated
  with check (id = auth.uid()
              and community_id is null
              and privado.aviso_vigente(auth.uid(), privado.version_vigente_del_aviso()));

-- D-1 · Los tipos son declarativos: cualquiera se pone cualquier tipo propio, también médico (CA-3). Nadie más los pone.
drop policy tipos_alta on public.profile_types;
create policy tipos_alta on public.profile_types for insert to authenticated
  with check (profile_id = auth.uid());

-- ── 5. D-1 · El permiso de médico sale de la membresía aprobada ─────────────────
-- Antes: «tiene el tipo medico en profile_types». Ahora el tipo no da permisos (CA-3, AT-03).
create or replace function privado.es_medico() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from team_memberships
                 where profile_id = auth.uid() and role = 'medico' and status = 'aprobada');
$$;

-- H-1 (seguridad, ronda 1; PO 2026-11-17): con D-1, la membresía `medico` aprobada es el permiso de médico, así que el
-- equipo no puede darlo solo (domain-model.md §1, «Afiliación de médico»).
-- (a) Nadie resuelve su propia solicitud. (b) El staff no aprueba una membresía `medico`: la aprueba un admin de la liga
-- del equipo. El staff sí puede rechazarla.
drop policy afiliacion_resolucion on public.team_memberships;
create policy afiliacion_resolucion on public.team_memberships for update to authenticated
  using (privado.es_staff_del_equipo(team_id) and profile_id <> auth.uid())
  with check (privado.es_staff_del_equipo(team_id) and profile_id <> auth.uid() and resolved_by = auth.uid()
              and not (role = 'medico' and status = 'aprobada'));
create policy afiliacion_resolucion_medico on public.team_memberships for update to authenticated
  using (role = 'medico' and profile_id <> auth.uid()
         and privado.es_admin_comunidad((select t.community_id from public.teams t where t.id = team_id)))
  with check (role = 'medico' and profile_id <> auth.uid() and resolved_by = auth.uid()
              and privado.es_admin_comunidad((select t.community_id from public.teams t where t.id = team_id)));

-- (b) y H-7 (seguridad, ronda 2; PO 2026-11-17): una resolución solo cambia `status` y `resolved_by`. La persona, el
-- equipo y el rol de una afiliación no se cambian desde la app, en ningún estado (se pide otra): si no, el staff
-- reasigna una afiliación a un menor ajeno o cambia el titular de una solicitud de médico antes de que el admin la
-- apruebe. Trigger y no política: una política no ve el valor anterior. Sin lista de columnas, para que ningún
-- `update` lo esquive. service_role y las funciones `security definer` (corren como su dueño) sí pueden.
create or replace function privado.rol_de_afiliacion_inmutable() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if current_user in ('authenticated', 'anon') and (
       new.team_id is distinct from old.team_id
       or new.profile_id is distinct from old.profile_id
       or new.role is distinct from old.role) then
    raise exception 'Una afiliación no cambia de equipo, persona ni rol: pide una afiliación nueva (H-7)'
      using errcode = '42501';
  end if;
  return new;
end $$;

create trigger afiliacion_rol_inmutable before update on public.team_memberships
  for each row execute function privado.rol_de_afiliacion_inmutable();

-- H-6 (seguridad, ronda 2; PO 2026-11-17): las columnas que definen permisos son inmutables desde la app
-- (domain-model.md §1). La liga de un equipo decide qué admin aprueba la membresía `medico`: si el staff pudiera cambiarla
-- (`equipos_edicion` no tiene `with check` propio), la llevaría a la liga de un admin cómplice. Mismo patrón que
-- `perfiles_comunidad_inmutable` (C-01); service_role (soporte) sí puede.
create or replace function privado.liga_del_equipo_inmutable() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if new.community_id is distinct from old.community_id and current_user in ('authenticated', 'anon') then
    raise exception 'La liga de un equipo no se cambia desde la app: la cambia soporte (H-6)'
      using errcode = '42501';
  end if;
  return new;
end $$;

create trigger equipo_liga_inmutable before update on public.teams
  for each row execute function privado.liga_del_equipo_inmutable();

-- ── 6. Storage: bucket privado avatars (ADR 0012) ───────────────────────────────
-- Privado: no hay URL pública (CA-6). Solo JPEG: la app siempre sube un JPEG nuevo; 5 MB es la red de seguridad (R-3).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 5242880, '{image/jpeg}')
on conflict (id) do nothing;

-- Convierte el nombre de la carpeta a uuid sin lanzar error si no lo es.
create or replace function privado.uuid_o_nulo(p_texto text) returns uuid
language plpgsql immutable set search_path = public, pg_temp as $$
begin
  if p_texto ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' then
    return p_texto::uuid;
  end if;
  return null;
end $$;

-- Lectura: la misma regla que el perfil (el dueño, también antes de tener perfil; sus tutores, su staff, sus admins).
create policy avatars_lectura on storage.objects for select to authenticated
  using (bucket_id = 'avatars'
         and privado.puede_ver_perfil(privado.uuid_o_nulo((storage.foldername(name))[1])));

-- H-8 (seguridad, ronda 2): el cupo se cuenta después de un candado de aviso por usuario, que dura hasta el commit. Así
-- las subidas simultáneas del mismo usuario se cuentan una tras otra. `volatile`: cada consulta de la función toma una
-- instantánea nueva, así que el conteo, hecho después de esperar el candado, ve las subidas ya confirmadas.
-- `security definer` para contar sin depender de RLS; `search_path` fijo (ADR 0003); sin SQL dinámico.
create or replace function privado.cupo_de_avatars_disponible() returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
begin
  perform pg_advisory_xact_lock(hashtextextended('avatars:' || auth.uid()::text, 0));
  return (select count(*) from storage.objects o
          where o.bucket_id = 'avatars' and (storage.foldername(o.name))[1] = auth.uid()::text) < 3;
end $$;

-- Alta: carpeta propia, nombre «<uid>/<uuid>.jpg» y todavía sin perfil (cambiar la foto es editar el perfil, D-9).
-- H-2 (seguridad, ronda 1): además, con el aviso vigente (sin aviso no hay perfil, CA-7) y con un cupo de 3 objetos en
-- la carpeta, para que no sirva de almacén. 3 deja reintentar aunque queden huérfanas; borrarlas devuelve el cupo.
create policy avatars_alta on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars'
              and name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.jpg$'
              and (storage.foldername(name))[1] = auth.uid()::text
              and not exists (select 1 from public.profiles p where p.id = auth.uid())
              and privado.aviso_vigente(auth.uid(), privado.version_vigente_del_aviso())
              and privado.cupo_de_avatars_disponible());

-- H-9 (seguridad, ronda 2): ¿se puede borrar esta foto? Toma primero el candado de aviso del perfil (el mismo que
-- `validar_perfil`) y después mira, con una instantánea nueva (`volatile`), si el perfil la usa. Así un borrado que
-- empieza mientras se crea el perfil espera al commit y no deja el perfil apuntando a una foto que ya no existe.
-- `security definer` y `search_path` fijo (ADR 0003); sin SQL dinámico.
create or replace function privado.foto_borrable(p_nombre text) returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
begin
  perform pg_advisory_xact_lock(hashtextextended('perfil:' || auth.uid()::text, 0));
  return not exists (select 1 from public.profiles p where p.id = auth.uid() and p.photo_path = p_nombre);
end $$;

-- Baja: carpeta propia y nunca la foto que usa su perfil (borra las huérfanas de un intento fallido).
create policy avatars_baja on storage.objects for delete to authenticated
  using (bucket_id = 'avatars'
         and (storage.foldername(name))[1] = auth.uid()::text
         and privado.foto_borrable(objects.name));
-- Sin política de update (la app sube con upsert = false y un nombre nuevo por intento) y nada para anon.

-- ── 7. Permisos de las funciones nuevas o recreadas ─────────────────────────────
-- El `grant … on all functions` de la migración 4 no cubre funciones nuevas (lección de C-01).
revoke all on function privado.validar_perfil() from public, anon;
revoke all on function privado.uuid_o_nulo(text) from public, anon;
revoke all on function privado.es_medico() from public, anon;
revoke all on function privado.rol_de_afiliacion_inmutable() from public, anon;
revoke all on function privado.liga_del_equipo_inmutable() from public, anon;
revoke all on function privado.cupo_de_avatars_disponible() from public, anon;
revoke all on function privado.foto_borrable(text) from public, anon;
revoke all on function public.crear_perfil(text, text, public.tipo_perfil[], text) from public, anon;
grant execute on function privado.validar_perfil() to authenticated;
grant execute on function privado.uuid_o_nulo(text) to authenticated;
grant execute on function privado.es_medico() to authenticated;
grant execute on function privado.rol_de_afiliacion_inmutable() to authenticated;
grant execute on function privado.liga_del_equipo_inmutable() to authenticated;
grant execute on function privado.cupo_de_avatars_disponible() to authenticated;
grant execute on function privado.foto_borrable(text) to authenticated;
grant execute on function public.crear_perfil(text, text, public.tipo_perfil[], text) to authenticated;
