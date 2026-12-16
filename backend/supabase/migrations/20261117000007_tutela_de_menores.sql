-- C-05 · Padre/tutor vinculado a menor (D-1 a D-13; reglas en docs/domain-model.md §1; ADR 0015; diseño en
-- docs/historias/C-05.md §3.3). Va después de 20261116000006_perfil_con_tipos.sql (C-03) y antes de E-01.
--
-- 0) Precondición: ningún perfil viola D-3 (menor de 13) ni D-13 (Médico sin ser adulto). Si hay, aborta con los ids.
-- 1) Edad: `hoy_en_mexico`, `cumpleanos`, `etapa_de_edad`, `es_adulto` (nuevas); `es_menor` y `es_tutor_de` redefinidas
--    (edad desconocida = menor; la tutela termina a los 18, D-9); `tutela_vigente` y `menor_autorizado` (D-5, D-11).
-- 2) `profiles.birth_date`: rango (P-7), inmutable desde la app salvo de nula a valor por el dueño (D-10, H-15, P-5);
--    `photo_approved_path` (D-6, P-4); `perfiles_alta` y `validar_perfil` exigen fecha ≥ 13 años y Médico solo adulto.
--    RPC `crear_perfil` con fecha, `registrar_fecha_de_nacimiento` y `corregir_fecha_de_nacimiento_del_menor`.
-- 3) `guardianships`: sin escritura desde la app (cierra H-12) y lectura solo del tutor y del menor (D-7).
-- 4) Tablas nuevas: `guardian_link_codes`, `guardian_link_attempts`, `guardian_consents` (RLS activa, privilegios mínimos).
-- 5) Funciones de vínculo (definer en `privado`, RPC invoker en `public`): generar, vincular, autorizar, mis vínculos,
--    aprobar la foto del menor.
-- 6) Políticas que cambian: `puede_ver_perfil` (D-7 y «mi tutor»), `avatars_lectura` (foto del menor, D-6),
--    `tipos_alta` y `afiliacion_resolucion_medico` (D-13), `afiliacion_solicitud` y `medico_alta` (D-5, D-13).
-- 7) Permisos explícitos de cada función nueva o recreada.
-- Ninguna función usa SQL dinámico; todas fijan `search_path = public, pg_temp`.

-- ── 1a. Funciones de edad (antes de la precondición, que las usa) ───────────────
-- La fecha civil de la Ciudad de México (P-6). No lee tablas: no necesita ser definer.
create or replace function privado.hoy_en_mexico() returns date
language sql stable set search_path = public, pg_temp as $$
  select (now() at time zone 'America/Mexico_City')::date;
$$;

-- El día en que se cumplen `p_anios` años: mismo día y mes, salvo el 29 de febrero, que en un año no bisiesto da el
-- 1 de marzo (P-6). Igual que CalculadoraDeEdad en Swift y Kotlin. No usar `p_fecha + interval` (da el 28).
create or replace function privado.cumpleanos(p_fecha date, p_anios int) returns date
language sql immutable set search_path = public, pg_temp as $$
  select ((p_fecha - 1) + make_interval(years => p_anios))::date + 1;
$$;

-- 'menorDe13', 'menor' o 'adulto'; null si no hay fecha. `p_hoy` solo para las pruebas (CP-220d).
create or replace function privado.etapa_de_edad(p_fecha date, p_hoy date default privado.hoy_en_mexico()) returns text
language sql stable set search_path = public, pg_temp as $$
  select case
    when p_fecha is null then null
    when privado.cumpleanos(p_fecha, 13) > p_hoy then 'menorDe13'
    when privado.cumpleanos(p_fecha, 18) > p_hoy then 'menor'
    else 'adulto'
  end;
$$;

-- Edad desconocida = menor (protege). Un perfil que no existe también cuenta como menor.
create or replace function privado.es_menor(p uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select birth_date is null or privado.cumpleanos(birth_date, 18) > privado.hoy_en_mexico()
                   from profiles where id = p), true);
$$;

-- Edad desconocida = no adulto (falla cerrado). E-01 la reutiliza (ADR 0013).
create or replace function privado.es_adulto(p uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select birth_date is not null and privado.cumpleanos(birth_date, 18) <= privado.hoy_en_mexico()
                   from profiles where id = p), false);
$$;

-- ── 0. Precondición (D-3, D-13) ─────────────────────────────────────────────────
-- No se inventan ni se borran datos: si algo viola las reglas nuevas, soporte lo resuelve antes (C-05 §3.3).
do $$
declare
  v_ids text;
begin
  select string_agg(id::text, ', ') into v_ids from public.profiles
  where birth_date is not null and privado.etapa_de_edad(birth_date) = 'menorDe13';
  if v_ids is not null then
    raise exception 'C-05 · Perfiles con menos de 13 años (D-3): %', v_ids;
  end if;
  select string_agg(distinct t.profile_id::text, ', ') into v_ids from public.profile_types t
  where t.type = 'medico' and not privado.es_adulto(t.profile_id);
  if v_ids is not null then
    raise exception 'C-05 · Perfiles con el tipo Médico sin ser adultos con fecha (D-13): %', v_ids;
  end if;
  select string_agg(distinct m.profile_id::text, ', ') into v_ids from public.team_memberships m
  where m.role = 'medico' and m.status = 'aprobada' and not privado.es_adulto(m.profile_id);
  if v_ids is not null then
    raise exception 'C-05 · Membresías medico aprobadas de quien no es adulto con fecha (D-13): %', v_ids;
  end if;
end $$;

-- ── 1b. Tutela vigente, tutor y autorización ────────────────────────────────────
-- Vigente = aprobada, el menor tiene fecha y sigue siendo menor (D-9: termina sola el día que cumple 18).
create or replace function privado.tutela_vigente(p_tutor uuid, p_menor uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from guardianships g join profiles m on m.id = g.minor_id
    where g.guardian_id = p_tutor and g.minor_id = p_menor and g.status = 'aprobada'
      and m.birth_date is not null and privado.cumpleanos(m.birth_date, 18) > privado.hoy_en_mexico());
$$;

create or replace function privado.es_tutor_de(menor uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select privado.tutela_vigente(auth.uid(), menor);
$$;

-- ── 2. profiles.birth_date y la foto aprobada ───────────────────────────────────
alter table public.profiles
  add constraint profiles_birth_date_rango check (birth_date is null or birth_date >= date '1900-01-01'),
  -- D-6 / P-4: la foto del menor que su tutor aprobó; solo la cambia privado.aprobar_foto_del_menor.
  add column photo_approved_path text
    constraint profiles_photo_approved_path_valido
      check (photo_approved_path is null or photo_approved_path ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.jpg$');

-- D-10, H-15, P-5: la fecha no cambia desde la app, salvo de nula a un valor en el perfil propio. Tampoco la foto
-- aprobada. Trigger sin lista de columnas (ningún `update` lo esquiva); service_role (soporte) y las funciones
-- `security definer` (corren como su dueño: la corrección del tutor y la aprobación de la foto) sí pueden.
create or replace function privado.fecha_de_nacimiento_inmutable() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if current_user in ('authenticated', 'anon') then
    if new.birth_date is distinct from old.birth_date
       and not (old.birth_date is null and new.birth_date is not null and new.id = auth.uid()) then
      raise exception 'fecha_inmutable: la fecha de nacimiento solo la corrige el tutor o soporte (D-10)'
        using errcode = '42501';
    end if;
    if new.photo_approved_path is distinct from old.photo_approved_path then
      raise exception 'foto_aprobada_inmutable: la aprueba el tutor (D-6)' using errcode = '42501';
    end if;
  end if;
  return new;
end $$;

create trigger perfiles_fecha_inmutable before update on public.profiles
  for each row execute function privado.fecha_de_nacimiento_inmutable();

-- D-1, D-3: el perfil nace con fecha y con 13 años o más.
drop policy perfiles_alta on public.profiles;
create policy perfiles_alta on public.profiles for insert to authenticated
  with check (id = auth.uid()
              and community_id is null
              and birth_date is not null
              and privado.etapa_de_edad(birth_date) <> 'menorDe13'
              and privado.aviso_vigente(auth.uid(), privado.version_vigente_del_aviso()));

-- Invariantes al confirmar (C-03) + D-3 y D-13. Cubre el orden «tipos primero, fecha después» en una transacción.
create or replace function privado.validar_perfil() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
  v_foto text;
  v_fecha date;
begin
  if tg_table_name = 'profiles' then
    v_id := new.id;
  elsif tg_op = 'DELETE' then
    v_id := old.profile_id;
  else
    v_id := new.profile_id;
  end if;

  select p.photo_path, p.birth_date into v_foto, v_fecha from public.profiles p where p.id = v_id;
  if not found then
    return null;  -- el perfil se borró en la misma transacción (p. ej., baja de cuenta en cascada)
  end if;

  if not exists (select 1 from public.profile_types t where t.profile_id = v_id) then
    raise exception 'sin_tipos' using errcode = '22023';
  end if;
  if v_foto is null and exists (select 1 from public.profile_types t where t.profile_id = v_id and t.type <> 'fan') then
    raise exception 'foto_obligatoria' using errcode = '22023';
  end if;
  -- C-05 · D-3: nadie con menos de 13 tiene perfil propio (C-10).
  if v_fecha is not null and privado.etapa_de_edad(v_fecha) = 'menorDe13' then
    raise exception 'menor_de_13' using errcode = '22023';
  end if;
  -- C-05 · D-13: el tipo Médico solo para adultos con fecha conocida.
  if exists (select 1 from public.profile_types t where t.profile_id = v_id and t.type = 'medico')
     and not privado.es_adulto(v_id) then
    raise exception 'medico_menor_de_edad' using errcode = '22023';
  end if;
  -- H-4 y H-9 (C-03): candado de aviso por perfil hasta el commit, el mismo que toma `avatars_baja`.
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

-- RPC crear_perfil con fecha (D-1). La firma vieja no está publicada en ninguna app: se borra.
drop function public.crear_perfil(text, text, public.tipo_perfil[], text);

create or replace function public.crear_perfil(
  p_nombre text,
  p_apellidos text,
  p_fecha_de_nacimiento date,
  p_tipos public.tipo_perfil[],
  p_foto text default null
) returns table (id uuid, first_name text, last_name text, photo_path text, birth_date date,
                 tipos public.tipo_perfil[], creado boolean)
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
  if p_fecha_de_nacimiento is null then
    raise exception 'fecha_obligatoria' using errcode = '22023';
  end if;
  if p_fecha_de_nacimiento > privado.hoy_en_mexico() then
    raise exception 'fecha_futura' using errcode = '22023';
  end if;
  if privado.etapa_de_edad(p_fecha_de_nacimiento) = 'menorDe13' then
    raise exception 'menor_de_13' using errcode = '22023';
  end if;

  insert into public.profiles (id, first_name, last_name, birth_date, photo_path)
  values (v_uid, btrim(p_nombre), btrim(p_apellidos), p_fecha_de_nacimiento, p_foto)
  on conflict on constraint profiles_pkey do nothing;

  if found then
    insert into public.profile_types (profile_id, type)
    select distinct v_uid, t from unnest(p_tipos) as t
    on conflict do nothing;
    v_creado := true;
  end if;

  return query
  select p.id, p.first_name, p.last_name, p.photo_path, p.birth_date,
         coalesce((select array_agg(pt.type order by pt.type) from public.profile_types pt where pt.profile_id = p.id),
                  '{}'::public.tipo_perfil[]),
         v_creado
  from public.profiles p
  where p.id = v_uid;
end $$;

-- D-1 para perfiles existentes: la fecha se guarda una vez. Misma fecha otra vez → false; otra → fecha_ya_registrada.
create or replace function public.registrar_fecha_de_nacimiento(p_fecha date) returns boolean
language plpgsql security invoker set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_actual date;
begin
  if v_uid is null then
    raise exception 'registrar_fecha_de_nacimiento requiere una sesión de usuario' using errcode = '42501';
  end if;
  if p_fecha is null then
    raise exception 'fecha_obligatoria' using errcode = '22023';
  end if;
  if p_fecha > privado.hoy_en_mexico() then
    raise exception 'fecha_futura' using errcode = '22023';
  end if;
  if privado.etapa_de_edad(p_fecha) = 'menorDe13' then
    raise exception 'menor_de_13' using errcode = '22023';
  end if;

  update public.profiles set birth_date = p_fecha where profiles.id = v_uid and profiles.birth_date is null;
  if found then
    return true;
  end if;

  select p.birth_date into v_actual from public.profiles p where p.id = v_uid;
  if not found then
    raise exception 'sin_perfil' using errcode = '42501';
  end if;
  if v_actual = p_fecha then
    return false;
  end if;
  raise exception 'fecha_ya_registrada' using errcode = '22023';
end $$;

-- D-10, P-8: el tutor vigente corrige la fecha del menor (mínimo 13 años). Si lo deja adulto, la tutela termina sola.
create or replace function privado.corregir_fecha_del_menor(p_menor uuid, p_fecha date) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not privado.es_tutor_de(p_menor) then
    raise exception 'no_eres_tutor' using errcode = '42501';
  end if;
  if p_fecha is null then
    raise exception 'fecha_obligatoria' using errcode = '22023';
  end if;
  if p_fecha < date '1900-01-01' then
    raise exception 'fecha_fuera_de_rango' using errcode = '22023';
  end if;
  if p_fecha > privado.hoy_en_mexico() then
    raise exception 'fecha_futura' using errcode = '22023';
  end if;
  if privado.etapa_de_edad(p_fecha) = 'menorDe13' then
    raise exception 'menor_de_13' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('tutela:' || p_menor::text, 0));
  update public.profiles set birth_date = p_fecha where id = p_menor;
end $$;

create or replace function public.corregir_fecha_de_nacimiento_del_menor(p_menor uuid, p_fecha date) returns void
language sql security invoker set search_path = public, pg_temp as $$
  select privado.corregir_fecha_del_menor(p_menor, p_fecha);
$$;

-- ── 3. guardianships (D-4, D-7, D-8; cierra H-12) ───────────────────────────────
drop policy tutela_solicitud on public.guardianships;
drop policy tutela_validacion on public.guardianships;
drop policy tutela_lectura on public.guardianships;
revoke insert, update, delete on public.guardianships from authenticated, anon;
create policy tutela_lectura on public.guardianships for select to authenticated
  using (guardian_id = auth.uid() or minor_id = auth.uid());
-- La pone el servidor al vincular. `consent_at` queda sin uso: la evidencia va en guardian_consents (ADR 0015).
alter table public.guardianships add column linked_at timestamptz;

-- ── 4. Tablas nuevas ────────────────────────────────────────────────────────────
create table public.guardian_link_codes (
  id uuid primary key default gen_random_uuid(),
  created_by uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  code text not null constraint guardian_link_codes_formato check (code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  used_at timestamptz,
  used_by uuid references public.profiles(id) on delete set null
);
comment on table public.guardian_link_codes is
  'C-05 · Códigos de vínculo tutor-menor (6 caracteres, 48 h). Solo los escribe privado.generar_codigo_de_vinculo / vincular_con_codigo (ADR 0015).';
create unique index guardian_link_codes_vigentes on public.guardian_link_codes (code) where used_at is null;
create index guardian_link_codes_por_creador on public.guardian_link_codes (created_by);
alter table public.guardian_link_codes enable row level security;
revoke all on public.guardian_link_codes from public, anon, authenticated;
grant select on public.guardian_link_codes to authenticated;
create policy codigos_lectura on public.guardian_link_codes for select to authenticated using (created_by = auth.uid());

create table public.guardian_link_attempts (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  attempted_at timestamptz not null default now(),
  succeeded boolean not null
);
comment on table public.guardian_link_attempts is
  'C-05 · Intentos de canje de códigos de vínculo (límite de 5 fallos por hora). Sin acceso desde la app (ADR 0015).';
create index guardian_link_attempts_por_usuario on public.guardian_link_attempts (user_id, attempted_at desc);
alter table public.guardian_link_attempts enable row level security;
revoke all on public.guardian_link_attempts from public, anon, authenticated;
-- Sin políticas: solo la usa privado.vincular_con_codigo (definer).

create table public.guardian_consents (
  id uuid primary key default gen_random_uuid(),
  minor_id uuid not null references public.profiles(id) on delete cascade,
  guardian_id uuid not null default auth.uid() references public.profiles(id),
  notice_version text not null,
  accepted_at timestamptz not null default now(),
  constraint guardian_consents_una_por_version unique (minor_id, guardian_id, notice_version)
);
comment on table public.guardian_consents is
  'C-05 · D-11: el tutor acepta el aviso de privacidad en nombre del menor. Solo inserción; tutor, fecha y versión los sella el servidor (ADR 0015).';

-- Sella la fila: tutor y fecha del servidor, versión vigente y tutor vigente del menor. `security invoker`.
create or replace function privado.sellar_consentimiento_del_tutor() returns trigger
language plpgsql security invoker set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then
    raise exception 'guardian_consents requiere una sesión de usuario' using errcode = '42501';
  end if;
  new.guardian_id := auth.uid();
  new.accepted_at := now();
  if new.notice_version is distinct from privado.version_vigente_del_aviso() then
    raise exception 'version_desactualizada' using errcode = '22023';
  end if;
  if not privado.es_tutor_de(new.minor_id) then
    raise exception 'no_eres_tutor' using errcode = '42501';
  end if;
  return new;
end $$;

create or replace function privado.consentimiento_del_tutor_inmutable() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  raise exception 'guardian_consents es de solo inserción (ADR 0015)';
end $$;

create trigger consentimientos_del_tutor_sellados before insert on public.guardian_consents
  for each row execute function privado.sellar_consentimiento_del_tutor();
create trigger consentimientos_del_tutor_inmutables before update on public.guardian_consents
  for each row execute function privado.consentimiento_del_tutor_inmutable();

alter table public.guardian_consents enable row level security;
revoke all on public.guardian_consents from public, anon, authenticated;
grant select, insert on public.guardian_consents to authenticated;
create policy consentimientos_del_tutor_lectura on public.guardian_consents for select to authenticated
  using (guardian_id = auth.uid() or minor_id = auth.uid());
create policy consentimientos_del_tutor_alta on public.guardian_consents for insert to authenticated
  with check (guardian_id = auth.uid() and privado.es_tutor_de(minor_id));
-- Sin políticas de update ni delete.

-- D-5 / D-6: menor con tutela vigente cuyo tutor aceptó la versión vigente del aviso en su nombre.
create or replace function privado.menor_autorizado(m uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select privado.es_menor(m) and exists (
    select 1 from guardianships g
    join guardian_consents c on c.minor_id = g.minor_id and c.guardian_id = g.guardian_id
    where g.minor_id = m and c.notice_version = privado.version_vigente_del_aviso()
      and privado.tutela_vigente(g.guardian_id, m));
$$;

-- ── 5. Funciones de vínculo ─────────────────────────────────────────────────────
-- Código de 6 caracteres del alfabeto de 32 (sin 0, 1, I, O). Los bytes 0 a 5 de un uuid v4 son aleatorios
-- (gen_random_uuid, del núcleo de PostgreSQL); 256 es múltiplo de 32, así que cada símbolo es equiprobable.
create or replace function privado.codigo_aleatorio() returns text
language sql volatile set search_path = public, pg_temp as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', (get_byte(b, i) % 32) + 1, 1), '' order by i)
  from (select uuid_send(gen_random_uuid()) as b) x, generate_series(0, 5) as i;
$$;

create or replace function privado.generar_codigo_de_vinculo() returns table (code text, expires_at timestamptz)
language plpgsql security definer set search_path = public, pg_temp as $$
#variable_conflict use_column
declare
  v_uid uuid := auth.uid();
  v_fecha date;
  v_codigo text;
  v_vence timestamptz;
  v_intento int := 0;
begin
  if v_uid is null then
    raise exception 'generar_codigo_de_vinculo requiere una sesión de usuario' using errcode = '42501';
  end if;
  select p.birth_date into v_fecha from profiles p where p.id = v_uid;
  if not found then
    raise exception 'sin_perfil' using errcode = '42501';
  end if;
  if v_fecha is null then
    raise exception 'sin_fecha' using errcode = '22023';
  end if;
  if privado.etapa_de_edad(v_fecha) = 'menorDe13' then
    raise exception 'menor_de_13' using errcode = '22023';
  end if;
  if not privado.aviso_vigente(v_uid, privado.version_vigente_del_aviso()) then
    raise exception 'aviso_no_aceptado' using errcode = '42501';
  end if;

  -- Dos dispositivos a la vez reciben el mismo código (P-11).
  perform pg_advisory_xact_lock(hashtextextended('codigo:' || v_uid::text, 0));
  delete from guardian_link_codes c where c.created_by = v_uid and c.used_at is null and c.expires_at <= now();
  return query
    select c.code, c.expires_at from guardian_link_codes c
    where c.created_by = v_uid and c.used_at is null and c.expires_at > now()
    order by c.created_at desc limit 1;
  if found then
    return;
  end if;

  v_vence := now() + interval '48 hours';
  loop
    v_intento := v_intento + 1;
    v_codigo := privado.codigo_aleatorio();
    begin
      insert into guardian_link_codes (created_by, code, expires_at) values (v_uid, v_codigo, v_vence);
      exit;
    exception when unique_violation then
      if v_intento >= 10 then
        raise;
      end if;
    end;
  end loop;
  return query select v_codigo, v_vence;
end $$;

create or replace function public.generar_codigo_de_vinculo() returns table (code text, expires_at timestamptz)
language sql security invoker set search_path = public, pg_temp as $$
  select * from privado.generar_codigo_de_vinculo();
$$;

-- Canje del código (ADR 0015). Nunca lanza por un código malo: devuelve el resultado, para que el intento fallido
-- quede guardado (si lanzara, la transacción se desharía con el intento, CP-226b).
create or replace function privado.vincular_con_codigo(p_codigo text) returns table (resultado text, otra_persona uuid)
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_codigo text := upper(regexp_replace(coalesce(p_codigo, ''), '[[:space:]-]', '', 'g'));
  v_mi_fecha date;
  v_fila guardian_link_codes%rowtype;
  v_otro uuid;
  v_mi_etapa text;
  v_otra_etapa text;
  v_tutor uuid;
  v_menor uuid;
begin
  if v_uid is null then
    raise exception 'vincular_con_codigo requiere una sesión de usuario' using errcode = '42501';
  end if;
  select p.birth_date into v_mi_fecha from profiles p where p.id = v_uid;
  if not found then
    raise exception 'sin_perfil' using errcode = '42501';
  end if;
  if v_mi_fecha is null then
    return query select 'sin_fecha'::text, null::uuid;
    return;
  end if;

  -- 2. Límite de intentos (antes de mirar el código). Candado por usuario: los intentos simultáneos se cuentan en orden.
  perform pg_advisory_xact_lock(hashtextextended('intentos:' || v_uid::text, 0));
  if (select count(*) from guardian_link_attempts a
      where a.user_id = v_uid and not a.succeeded and a.attempted_at > now() - interval '1 hour') >= 5 then
    return query select 'demasiados_intentos'::text, null::uuid;
    return;
  end if;

  -- 3. El código vigente, bloqueado hasta el fin de la transacción.
  select * into v_fila from guardian_link_codes c
  where c.code = v_codigo and c.used_at is null and c.expires_at > now()
  for update;

  if not found then
    -- 4. Reintento: el mismo usuario ya lo canjeó (respuesta perdida). No cuenta como fallo.
    select c.created_by into v_otro from guardian_link_codes c
    where c.code = v_codigo and c.used_by = v_uid order by c.used_at desc limit 1;
    if found then
      return query select 'ya_vinculados'::text, v_otro;
      return;
    end if;
    -- 5. Inexistente, vencido o usado por otro.
    insert into guardian_link_attempts (user_id, succeeded) values (v_uid, false);
    return query select 'codigo_invalido'::text, null::uuid;
    return;
  end if;

  v_otro := v_fila.created_by;
  if v_otro = v_uid then
    insert into guardian_link_attempts (user_id, succeeded) values (v_uid, false);
    return query select 'codigo_invalido'::text, null::uuid;
    return;
  end if;

  -- 6. La pareja por la edad: un adulto y un menor de 13 a 17, los dos con fecha.
  v_mi_etapa := privado.etapa_de_edad(v_mi_fecha);
  v_otra_etapa := privado.etapa_de_edad((select p.birth_date from profiles p where p.id = v_otro));
  if v_mi_etapa = 'adulto' and v_otra_etapa = 'menor' then
    v_tutor := v_uid; v_menor := v_otro;
  elsif v_mi_etapa = 'menor' and v_otra_etapa = 'adulto' then
    v_tutor := v_otro; v_menor := v_uid;
  else
    insert into guardian_link_attempts (user_id, succeeded) values (v_uid, false);
    return query select 'codigo_invalido'::text, null::uuid;
    return;
  end if;

  -- 7. El tutor necesita el aviso vigente. Solo se le dice a quien escribió el código si el tutor es él.
  if not privado.aviso_vigente(v_tutor, privado.version_vigente_del_aviso()) then
    if v_tutor = v_uid then
      return query select 'tutor_sin_aviso'::text, null::uuid;
    else
      insert into guardian_link_attempts (user_id, succeeded) values (v_uid, false);
      return query select 'codigo_invalido'::text, null::uuid;
    end if;
    return;
  end if;

  -- 8. D-8 con candado por menor.
  perform pg_advisory_xact_lock(hashtextextended('tutela:' || v_menor::text, 0));
  if exists (select 1 from guardianships g where g.guardian_id = v_tutor and g.minor_id = v_menor and g.status = 'aprobada') then
    update guardian_link_codes set used_at = now(), used_by = v_uid where id = v_fila.id;
    insert into guardian_link_attempts (user_id, succeeded) values (v_uid, true);
    return query select 'ya_vinculados'::text, v_otro;
    return;
  end if;
  if (select count(*) from guardianships g where g.minor_id = v_menor and g.status = 'aprobada') >= 2 then
    return query select 'limite_de_tutores'::text, null::uuid;
    return;
  end if;

  -- 9. La tutela (reactiva una fila vieja), el código usado y el intento exitoso.
  insert into guardianships (guardian_id, minor_id, status, linked_at)
  values (v_tutor, v_menor, 'aprobada', now())
  on conflict (guardian_id, minor_id) do update set status = 'aprobada', linked_at = now();
  update guardian_link_codes set used_at = now(), used_by = v_uid where id = v_fila.id;
  insert into guardian_link_attempts (user_id, succeeded) values (v_uid, true);
  return query select 'vinculados'::text, v_otro;
end $$;

create or replace function public.vincular_con_codigo(p_codigo text) returns table (resultado text, otra_persona uuid)
language sql security invoker set search_path = public, pg_temp as $$
  select * from privado.vincular_con_codigo(p_codigo);
$$;

-- D-11: el tutor acepta el aviso en nombre del menor. false si ya estaba (dos dispositivos, respuesta perdida).
create or replace function public.autorizar_menor(p_menor uuid, p_version text) returns boolean
language plpgsql security invoker set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then
    raise exception 'autorizar_menor requiere una sesión de usuario' using errcode = '42501';
  end if;
  if not privado.es_tutor_de(p_menor) then
    raise exception 'no_eres_tutor' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('tutela:' || p_menor::text, 0));
  if exists (select 1 from guardian_consents c
             where c.minor_id = p_menor and c.guardian_id = auth.uid() and c.notice_version = p_version) then
    return false;
  end if;
  insert into guardian_consents (minor_id, notice_version) values (p_menor, p_version);
  return true;
end $$;

-- P-10, H-3: el menor solo ve el nombre y apellidos de su tutor vigente, no su fila de profiles.
create or replace function privado.nombre_de_mi_tutor(p_tutor uuid)
returns table (nombre text, apellidos text)
language sql stable security definer set search_path = public, pg_temp as $$
  select p.first_name, p.last_name from profiles p
  where p.id = p_tutor and privado.tutela_vigente(p_tutor, auth.uid());
$$;

-- Mis vínculos, del servidor (D-12). Nombre y apellidos según RLS de profiles (el ex tutor ya no los ve, D-9); el
-- menor recibe los de su tutor vigente por `nombre_de_mi_tutor` (P-10). La fecha de nacimiento solo al tutor
-- vigente, para mostrar la edad del menor.
create or replace function public.mis_vinculos()
returns table (otra_persona uuid, nombre text, apellidos text, fecha_de_nacimiento date, rol text, estado text)
language sql stable security invoker set search_path = public, pg_temp as $$
  select o.id_otro, coalesce(p.first_name, t.nombre), coalesce(p.last_name, t.apellidos),
         case when o.soy_tutor and privado.tutela_vigente(g.guardian_id, g.minor_id) then p.birth_date end,
         case when o.soy_tutor then 'tutor' else 'menor' end,
         case
           when not privado.tutela_vigente(g.guardian_id, g.minor_id) then 'terminado'
           when exists (select 1 from guardian_consents c
                        where c.minor_id = g.minor_id and c.guardian_id = g.guardian_id
                          and c.notice_version = privado.version_vigente_del_aviso()) then 'autorizado'
           else 'falta_autorizacion'
         end
  from guardianships g
  cross join lateral (select g.guardian_id = auth.uid() as soy_tutor,
                             case when g.guardian_id = auth.uid() then g.minor_id else g.guardian_id end as id_otro) o
  left join profiles p on p.id = o.id_otro
  left join lateral privado.nombre_de_mi_tutor(case when o.soy_tutor then null else o.id_otro end) t on true
  where g.status = 'aprobada' and (g.guardian_id = auth.uid() or g.minor_id = auth.uid());
$$;

-- D-6 / P-4: el tutor vigente aprueba la foto del menor que vio (p_ruta, la que la app le mostró). Si el menor la
-- cambió desde entonces, no se aprueba nada: error foto_cambio (C-05 §6, H-1).
create or replace function privado.aprobar_foto_del_menor(p_menor uuid, p_ruta text) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not privado.es_tutor_de(p_menor) then
    raise exception 'no_eres_tutor' using errcode = '42501';
  end if;
  update public.profiles set photo_approved_path = photo_path
  where id = p_menor and photo_path = p_ruta;
  if not found then
    raise exception 'foto_cambio' using errcode = '22023';
  end if;
end $$;

create or replace function public.aprobar_foto_del_menor(p_menor uuid, p_ruta text) returns void
language sql security invoker set search_path = public, pg_temp as $$
  select privado.aprobar_foto_del_menor(p_menor, p_ruta);
$$;

-- ── 6. Políticas y funciones existentes que cambian ─────────────────────────────
-- D-7, P-10: los admins de la liga solo ven adultos; el menor no ve la fila de su tutor (solo su nombre, por
-- `mis_vinculos`; H-3).
create or replace function privado.puede_ver_perfil(p uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select p = auth.uid()
      or (not privado.es_menor(p) and (select community_id from profiles where id = p) = privado.mi_comunidad())
      or privado.es_tutor_de(p)
      or privado.es_staff_de(p)
      or (not privado.es_menor(p) and privado.es_admin_comunidad((select community_id from profiles where id = p)));
$$;

-- D-6, P-4: la foto de un menor solo la ven él y sus tutores; los demás que pueden ver su perfil (el staff de su
-- equipo), solo la foto que un tutor aprobó.
create or replace function privado.puede_ver_foto(p uuid, p_nombre text) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select p = auth.uid()
      or privado.es_tutor_de(p)
      or (privado.puede_ver_perfil(p)
          and (not privado.es_menor(p) or (select photo_approved_path from profiles where id = p) = p_nombre));
$$;

drop policy avatars_lectura on storage.objects;
create policy avatars_lectura on storage.objects for select to authenticated
  using (bucket_id = 'avatars'
         and privado.puede_ver_foto(privado.uuid_o_nulo((storage.foldername(name))[1]), name));

-- D-13: el tipo Médico solo para adultos con fecha. El trigger diferido lo vuelve a comprobar al confirmar.
drop policy tipos_alta on public.profile_types;
create policy tipos_alta on public.profile_types for insert to authenticated
  with check (profile_id = auth.uid() and (type <> 'medico' or privado.es_adulto(profile_id)));

-- D-5: un menor sin autorización no pide afiliación; D-13: nadie que no sea adulto pide la de médico.
drop policy afiliacion_solicitud on public.team_memberships;
create policy afiliacion_solicitud on public.team_memberships for insert to authenticated
  with check (profile_id = auth.uid() and status = 'pendiente'
              and (not privado.es_menor(profile_id) or privado.menor_autorizado(profile_id))
              and (role <> 'medico' or privado.es_adulto(profile_id)));

-- D-13: el admin no aprueba una membresía medico de quien no es adulto.
drop policy afiliacion_resolucion_medico on public.team_memberships;
create policy afiliacion_resolucion_medico on public.team_memberships for update to authenticated
  using (role = 'medico' and profile_id <> auth.uid()
         and privado.es_admin_comunidad((select t.community_id from public.teams t where t.id = team_id)))
  with check (role = 'medico' and profile_id <> auth.uid() and resolved_by = auth.uid()
              and privado.es_admin_comunidad((select t.community_id from public.teams t where t.id = team_id))
              and (status <> 'aprobada' or privado.es_adulto(profile_id)));

-- D-5: un menor sin autorización no recibe registros médicos.
drop policy medico_alta on public.medical_records;
create policy medico_alta on public.medical_records for insert to authenticated
  with check (medic_id = auth.uid() and privado.es_medico() and privado.es_staff_de(player_id, '{medico}')
              and (not privado.es_menor(player_id) or privado.menor_autorizado(player_id)));

-- ── 7. Permisos de las funciones nuevas o recreadas ─────────────────────────────
-- `create or replace` conserva los privilegios de las que ya existían; se repiten por claridad (lección de C-01).
revoke all on function privado.hoy_en_mexico() from public, anon;
revoke all on function privado.cumpleanos(date, int) from public, anon;
revoke all on function privado.etapa_de_edad(date, date) from public, anon;
revoke all on function privado.es_menor(uuid) from public, anon;
revoke all on function privado.es_adulto(uuid) from public, anon;
revoke all on function privado.tutela_vigente(uuid, uuid) from public, anon;
revoke all on function privado.es_tutor_de(uuid) from public, anon;
revoke all on function privado.menor_autorizado(uuid) from public, anon;
revoke all on function privado.fecha_de_nacimiento_inmutable() from public, anon;
revoke all on function privado.validar_perfil() from public, anon;
revoke all on function privado.corregir_fecha_del_menor(uuid, date) from public, anon;
revoke all on function privado.sellar_consentimiento_del_tutor() from public, anon;
revoke all on function privado.consentimiento_del_tutor_inmutable() from public, anon;
revoke all on function privado.codigo_aleatorio() from public, anon;
revoke all on function privado.generar_codigo_de_vinculo() from public, anon;
revoke all on function privado.vincular_con_codigo(text) from public, anon;
revoke all on function privado.aprobar_foto_del_menor(uuid, text) from public, anon;
revoke all on function privado.nombre_de_mi_tutor(uuid) from public, anon;
revoke all on function privado.puede_ver_perfil(uuid) from public, anon;
revoke all on function privado.puede_ver_foto(uuid, text) from public, anon;
revoke all on function public.crear_perfil(text, text, date, public.tipo_perfil[], text) from public, anon;
revoke all on function public.registrar_fecha_de_nacimiento(date) from public, anon;
revoke all on function public.corregir_fecha_de_nacimiento_del_menor(uuid, date) from public, anon;
revoke all on function public.generar_codigo_de_vinculo() from public, anon;
revoke all on function public.vincular_con_codigo(text) from public, anon;
revoke all on function public.autorizar_menor(uuid, text) from public, anon;
revoke all on function public.mis_vinculos() from public, anon;
revoke all on function public.aprobar_foto_del_menor(uuid, text) from public, anon;

grant execute on function privado.hoy_en_mexico() to authenticated;
grant execute on function privado.cumpleanos(date, int) to authenticated;
grant execute on function privado.etapa_de_edad(date, date) to authenticated;
grant execute on function privado.es_menor(uuid) to authenticated;
grant execute on function privado.es_adulto(uuid) to authenticated;
grant execute on function privado.tutela_vigente(uuid, uuid) to authenticated;
grant execute on function privado.es_tutor_de(uuid) to authenticated;
grant execute on function privado.menor_autorizado(uuid) to authenticated;
grant execute on function privado.fecha_de_nacimiento_inmutable() to authenticated;
grant execute on function privado.validar_perfil() to authenticated;
grant execute on function privado.corregir_fecha_del_menor(uuid, date) to authenticated;
grant execute on function privado.sellar_consentimiento_del_tutor() to authenticated;
grant execute on function privado.consentimiento_del_tutor_inmutable() to authenticated;
grant execute on function privado.codigo_aleatorio() to authenticated;
grant execute on function privado.generar_codigo_de_vinculo() to authenticated;
grant execute on function privado.vincular_con_codigo(text) to authenticated;
grant execute on function privado.aprobar_foto_del_menor(uuid, text) to authenticated;
grant execute on function privado.nombre_de_mi_tutor(uuid) to authenticated;
grant execute on function privado.puede_ver_perfil(uuid) to authenticated;
grant execute on function privado.puede_ver_foto(uuid, text) to authenticated;
grant execute on function public.crear_perfil(text, text, date, public.tipo_perfil[], text) to authenticated;
grant execute on function public.registrar_fecha_de_nacimiento(date) to authenticated;
grant execute on function public.corregir_fecha_de_nacimiento_del_menor(uuid, date) to authenticated;
grant execute on function public.generar_codigo_de_vinculo() to authenticated;
grant execute on function public.vincular_con_codigo(text) to authenticated;
grant execute on function public.autorizar_menor(uuid, text) to authenticated;
grant execute on function public.mis_vinculos() to authenticated;
grant execute on function public.aprobar_foto_del_menor(uuid, text) to authenticated;
