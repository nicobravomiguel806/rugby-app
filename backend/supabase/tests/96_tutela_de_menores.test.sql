-- C-05 · Tutela de menores: edad, fecha de nacimiento, vínculo con código y consentimiento del tutor (ADR 0015).
-- Casos de abuso C05-1 a C05-13 y C05-S de C-05 §3.3 (CP-018, CP-220d a CP-232). Formato TAP por NOTICE, igual que
-- 10_rls_y_sync.test.sql. Los casos de abuso DEBEN negar; los marcados «control» DEBEN permitir.
-- Autosuficiente (usuarios …0101 a …0119, liga …0010, equipos …0010 y …0011) y se revierte al final.
\set ON_ERROR_STOP on
set client_min_messages = notice;
reset role;
begin;

-- ── Utilidades de prueba (las de 80_, que se revierte) ──────────────────────────
create schema if not exists tests;
create or replace function tests.ok(cond boolean, nombre text) returns void language plpgsql as $$
begin
  if coalesce(cond, false) then raise notice 'ok - %', nombre; else raise notice 'not ok - %', nombre; end if;
end $$;
create or replace function tests.lanza(sql text, nombre text) returns void language plpgsql as $$
begin
  execute sql;
  raise notice 'not ok - % (se esperaba un error y no hubo)', nombre;
exception when others then
  raise notice 'ok - % [%]', nombre, sqlerrm;
end $$;
create or replace function tests.lanza_con(sql text, patron text, nombre text) returns void language plpgsql as $$
begin
  execute sql;
  raise notice 'not ok - % (se esperaba un error y no hubo)', nombre;
exception when others then
  if position(patron in sqlerrm) > 0 then
    raise notice 'ok - % [%]', nombre, sqlerrm;
  else
    raise notice 'not ok - % (error distinto: %)', nombre, sqlerrm;
  end if;
end $$;
create or replace function tests.filas(sql text) returns integer language plpgsql as $$
declare n integer;
begin
  execute sql;
  get diagnostics n = row_count;
  return n;
exception when others then
  return -1;
end $$;
create or replace function tests.como(usuario uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', usuario, 'role', 'authenticated')::text, false);
$$;
create or replace function tests.como_con_proveedor(usuario uuid, proveedor text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', usuario, 'role', 'authenticated', 'app_metadata', json_build_object('provider', proveedor))::text, false);
$$;
create or replace function tests.al_confirmar(sqls text[], patron text, nombre text) returns void language plpgsql as $$
declare s text;
begin
  foreach s in array sqls loop execute s; end loop;
  set constraints all immediate;
  set constraints all deferred;
  raise notice 'not ok - % (se esperaba un error al confirmar y no hubo)', nombre;
exception when others then
  if position(patron in sqlerrm) > 0 then
    raise notice 'ok - % [%]', nombre, sqlerrm;
  else
    raise notice 'not ok - % (error distinto: %)', nombre, sqlerrm;
  end if;
end $$;
-- C-05 · El resultado de vincular_con_codigo, o el error si la RPC lanzó.
create or replace function tests.vincular(p_codigo text) returns text language plpgsql as $$
declare r text;
begin
  select resultado into r from public.vincular_con_codigo(p_codigo);
  return r;
exception when others then
  return 'error: ' || sqlerrm;
end $$;
grant usage on schema tests to authenticated, anon, service_role;
grant execute on all functions in schema tests to authenticated, anon, service_role;

-- ── Datos (como superusuario) ───────────────────────────────────────────────────
-- 101 tutor A · 102 menor M1 (15, liga L, Lobos, con foto) · 103 tutor B · 104 adulto C (tutor de 109) · 105 adulto sin
-- aviso · 106 menor M2 (15) · 107 adulto sin fecha (existente de C-03) · 108 menor M3 (14) · 109 menor M4 (14) · 110 fan
-- adulto de L · 111 Director de L · 112 entrenador de Lobos · 113 médico de Lobos · 114 cumple 18 hoy (de Lobos, con foto)
-- · 115 ex tutor de 114 y tutor de 119 · 116 y 117 sin perfil · 118 atacante adulto · 119 cumple 18 mañana
insert into auth.users (id) select ('00000000-0000-0000-0000-000000000' || i)::uuid from generate_series(101, 119) i;
insert into communities (id, name) values ('c0000000-0000-0000-0000-000000000010', 'Liga L C-05');
insert into teams (id, community_id, name) values
  ('a0000000-0000-0000-0000-000000000010', 'c0000000-0000-0000-0000-000000000010', 'Lobos C-05'),
  ('a0000000-0000-0000-0000-000000000011', 'c0000000-0000-0000-0000-000000000010', 'Toros C-05');
insert into storage.objects (bucket_id, name) values
  ('avatars', '00000000-0000-0000-0000-000000000102/fa000000-0000-0000-0000-000000000102.jpg'),
  ('avatars', '00000000-0000-0000-0000-000000000114/fa000000-0000-0000-0000-000000000114.jpg');
insert into profiles (id, community_id, first_name, last_name, birth_date, photo_path)
select ('00000000-0000-0000-0000-000000000' || i)::uuid,
       case when i in (102, 110, 111, 112, 113, 114) then 'c0000000-0000-0000-0000-000000000010'::uuid end,
       'Persona', 'C05-' || i,
       case i
         when 102 then (privado.hoy_en_mexico() - interval '15 years')::date
         when 106 then (privado.hoy_en_mexico() - interval '15 years' - interval '10 days')::date
         when 107 then null
         when 108 then (privado.hoy_en_mexico() - interval '14 years')::date
         when 109 then (privado.hoy_en_mexico() - interval '14 years')::date
         when 114 then (privado.hoy_en_mexico() - interval '18 years')::date
         when 119 then (privado.hoy_en_mexico() - interval '18 years' + interval '1 day')::date
         else date '1980-01-01' + (i - 100)
       end,
       case when i in (102, 114) then '00000000-0000-0000-0000-000000000' || i || '/fa000000-0000-0000-0000-000000000' || i || '.jpg' end
from generate_series(101, 119) i where i not in (116, 117);
insert into profile_types select ('00000000-0000-0000-0000-000000000' || i)::uuid, 'fan' from generate_series(101, 119) i where i not in (116, 117);
insert into admin_roles (profile_id, community_id, role) values
  ('00000000-0000-0000-0000-000000000111', 'c0000000-0000-0000-0000-000000000010', 'director');
insert into team_memberships (team_id, profile_id, role, status) values
  ('a0000000-0000-0000-0000-000000000010', '00000000-0000-0000-0000-000000000112', 'entrenador', 'aprobada'),
  ('a0000000-0000-0000-0000-000000000010', '00000000-0000-0000-0000-000000000113', 'medico', 'aprobada'),
  ('a0000000-0000-0000-0000-000000000010', '00000000-0000-0000-0000-000000000102', 'jugador', 'aprobada'),
  ('a0000000-0000-0000-0000-000000000010', '00000000-0000-0000-0000-000000000106', 'jugador', 'aprobada'),
  ('a0000000-0000-0000-0000-000000000010', '00000000-0000-0000-0000-000000000114', 'jugador', 'aprobada');
insert into guardianships (guardian_id, minor_id, status, linked_at) values
  ('00000000-0000-0000-0000-000000000115', '00000000-0000-0000-0000-000000000114', 'aprobada', now()),
  ('00000000-0000-0000-0000-000000000115', '00000000-0000-0000-0000-000000000119', 'aprobada', now()),
  ('00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000109', 'aprobada', now());
insert into medical_records (player_id, medic_id, fitness_status, injury) values
  ('00000000-0000-0000-0000-000000000114', '00000000-0000-0000-0000-000000000113', 'apto', null);
-- Aviso: todos menos 105.
do $$
declare u int;
begin
  foreach u in array array[101, 102, 103, 104, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119] loop
    perform tests.como_con_proveedor(('00000000-0000-0000-0000-000000000' || u)::uuid, 'email');
    perform public.aceptar_aviso_de_privacidad('v0-borrador', '{}');
  end loop;
end $$;
grant select, update on public.profiles to service_role;

-- ── C05-1 · CP-220d: edad en SQL igual que en Domain ────────────────────────────
select tests.ok(privado.cumpleanos('2008-02-29', 18) = '2026-03-01' and privado.cumpleanos('2008-02-29', 16) = '2024-02-29'
                and privado.cumpleanos('2008-03-01', 18) = '2026-03-01' and privado.cumpleanos('2010-01-01', 18) = '2028-01-01',
                'C05-1a (CP-220d, P-6) cumpleanos: el 29 de febrero cumple el 1 de marzo en años no bisiestos');
select tests.ok(privado.etapa_de_edad('2013-12-15', '2026-12-14') = 'menorDe13'
                and privado.etapa_de_edad('2013-12-14', '2026-12-14') = 'menor'
                and privado.etapa_de_edad('2008-12-15', '2026-12-14') = 'menor'
                and privado.etapa_de_edad('2008-12-14', '2026-12-14') = 'adulto'
                and privado.etapa_de_edad(null, '2026-12-14') is null,
                'C05-1b (CP-220a/d) etapa_de_edad en los límites (12 a. 364 d., 13, 17 a. 364 d., 18, sin fecha)');
select tests.ok(privado.etapa_de_edad('2008-02-29', '2026-02-28') = 'menor' and privado.etapa_de_edad('2008-02-29', '2026-03-01') = 'adulto'
                and privado.etapa_de_edad('2012-02-29', '2025-02-28') = 'menorDe13' and privado.etapa_de_edad('2012-02-29', '2025-03-01') = 'menor',
                'C05-1c (CP-220c/d) Nacido el 29 de febrero: el 28 sigue siendo menor; el 1 de marzo cumple');
select tests.ok(privado.hoy_en_mexico() = (now() at time zone 'America/Mexico_City')::date
                and ('2026-12-15 05:30:00+00'::timestamptz at time zone 'America/Mexico_City')::date = '2026-12-14',
                'C05-1d (CP-220b) hoy_en_mexico usa la fecha civil de la CDMX (05:30 UTC = 23:30 de la víspera)');
select tests.ok(privado.es_menor('00000000-0000-0000-0000-000000000107') and not privado.es_adulto('00000000-0000-0000-0000-000000000107')
                and privado.es_menor('00000000-0000-0000-0000-000000000102') and not privado.es_adulto('00000000-0000-0000-0000-000000000102')
                and privado.es_adulto('00000000-0000-0000-0000-000000000101') and not privado.es_menor('00000000-0000-0000-0000-000000000101')
                and privado.es_adulto('00000000-0000-0000-0000-000000000114') and privado.es_menor('00000000-0000-0000-0000-000000000119'),
                'C05-1e (P-6) Sin fecha = menor y no adulto; el día de los 18 ya es adulto; la víspera todavía es menor');
set role anon;
select tests.lanza($$select privado.es_adulto('00000000-0000-0000-0000-000000000101')$$, 'C05-1f (CP-151b) anon no ejecuta es_adulto');
select tests.lanza($$select privado.etapa_de_edad('2000-01-01')$$, 'C05-1f anon no ejecuta etapa_de_edad');
select tests.lanza($$select privado.menor_autorizado('00000000-0000-0000-0000-000000000102')$$, 'C05-1f anon no ejecuta menor_autorizado');
reset role;

-- ── C05-2 · CP-222b: crear_perfil exige la fecha ────────────────────────────────
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000116');
select tests.lanza_con($$select * from public.crear_perfil('Ana', 'Ruiz', null, '{fan}')$$, 'fecha_obligatoria',
                       'C05-2a (CP-222b) crear_perfil sin fecha se niega');
select tests.lanza_con($$select * from public.crear_perfil('Ana', 'Ruiz', privado.hoy_en_mexico() + 1, '{fan}')$$, 'fecha_futura',
                       'C05-2b (CP-222b) crear_perfil con fecha futura se niega');
select tests.lanza_con($$select * from public.crear_perfil('Ana', 'Ruiz', '1899-12-31', '{fan}')$$, 'profiles_birth_date_rango',
                       'C05-2c (CP-222b, P-7) crear_perfil con fecha anterior a 1900 se niega');
select tests.lanza_con($$select * from public.crear_perfil('Ana', 'Ruiz', (privado.hoy_en_mexico() - interval '12 years')::date, '{fan}')$$, 'menor_de_13',
                       'C05-2d (CP-222b, D-3) crear_perfil de alguien de 12 años se niega');
select tests.lanza_con($$insert into profiles (id, first_name, last_name) values ('00000000-0000-0000-0000-000000000116', 'Ana', 'Ruiz')$$,
                       'row-level security', 'C05-2e (CP-222b) Un insert directo sin fecha se niega (perfiles_alta)');
select tests.lanza_con($$insert into profiles (id, first_name, last_name, birth_date) values ('00000000-0000-0000-0000-000000000116', 'Ana', 'Ruiz', (privado.hoy_en_mexico() - interval '12 years')::date)$$,
                       'row-level security', 'C05-2e (CP-222b, D-3) Un insert directo de 12 años se niega (perfiles_alta)');
select tests.ok((select creado and birth_date = (privado.hoy_en_mexico() - interval '13 years')::date
                 from public.crear_perfil('Ana', 'Ruiz', (privado.hoy_en_mexico() - interval '13 years')::date, '{fan}')),
                'C05-2f (control) crear_perfil con 13 años exactos crea el perfil y devuelve la fecha');

-- ── C05-3 · CP-223 (H-15): fecha inmutable desde la app ─────────────────────────
select tests.como('00000000-0000-0000-0000-000000000102');
select tests.lanza_con($$update profiles set birth_date = '1990-01-01' where id = '00000000-0000-0000-0000-000000000102'$$, 'fecha_inmutable',
                       'C05-3a (CP-223a) El menor no cambia su fecha con update');
select tests.lanza($$insert into profiles (id, first_name, last_name, birth_date) values ('00000000-0000-0000-0000-000000000102', 'Persona', 'C05-102', '1990-01-01')
                     on conflict (id) do update set birth_date = excluded.birth_date$$,
                   'C05-3a (CP-223a) El menor no cambia su fecha con upsert');
select tests.lanza_con($$select public.registrar_fecha_de_nacimiento('1990-01-01')$$, 'fecha_ya_registrada',
                       'C05-3a (CP-223a) El menor no cambia su fecha con registrar_fecha_de_nacimiento');
select tests.como('00000000-0000-0000-0000-000000000110');
select tests.ok((select count(*) from profiles where id = '00000000-0000-0000-0000-000000000102') = 0
                and privado.es_menor('00000000-0000-0000-0000-000000000102'),
                'C05-3a (CP-223a) Después sigue siendo menor y su perfil sigue oculto al fan de su liga');
select tests.como('00000000-0000-0000-0000-000000000101');
select tests.lanza_con($$update profiles set birth_date = '1970-01-01' where id = '00000000-0000-0000-0000-000000000101'$$, 'fecha_inmutable',
                       'C05-3b (CP-223b, P-5) Un adulto tampoco cambia la suya');
select tests.lanza_con($$update profiles set birth_date = null where id = '00000000-0000-0000-0000-000000000101'$$, 'fecha_inmutable',
                       'C05-3c (CP-223c) Nadie la vuelve nula');
select tests.como('00000000-0000-0000-0000-000000000110');
select tests.ok(tests.filas($$update profiles set birth_date = '1990-01-01' where id = '00000000-0000-0000-0000-000000000107'$$) <= 0,
                'C05-3d (CP-223d) Un tercero no pone la fecha de otro perfil que la tiene nula (0 filas)');
reset role;
select tests.ok((select birth_date is null from profiles where id = '00000000-0000-0000-0000-000000000107'), 'C05-3d (CP-223d) La fecha de 107 sigue nula');
savepoint c05_3e;
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000107');
select tests.lanza_con($$select public.registrar_fecha_de_nacimiento((privado.hoy_en_mexico() - interval '12 years')::date)$$, 'menor_de_13',
                       'C05-3e (P-7) registrar_fecha_de_nacimiento con menos de 13 se niega');
select tests.ok(public.registrar_fecha_de_nacimiento('1991-01-01'), 'C05-3e (CP-223d, control) El dueño la pone de nula a valor (true)');
select tests.ok(not public.registrar_fecha_de_nacimiento('1991-01-01'), 'C05-3e (CP-222d, control) Repetir con la misma fecha es idempotente (false)');
select tests.lanza_con($$select public.registrar_fecha_de_nacimiento('1992-02-02')$$, 'fecha_ya_registrada',
                       'C05-3e (CP-222d) Con otra fecha: fecha_ya_registrada');
select tests.lanza_con($$update profiles set birth_date = '1992-02-02' where id = '00000000-0000-0000-0000-000000000107'$$, 'fecha_inmutable',
                       'C05-3e (CP-223b) Una vez puesta, tampoco con update');
reset role;
set role service_role;
select tests.ok(tests.filas($$update profiles set birth_date = '1993-03-03' where id = '00000000-0000-0000-0000-000000000107'$$) = 1,
                'C05-3f (CP-223e, control) service_role (soporte) sí la cambia');
reset role;
rollback to savepoint c05_3e;

-- ── C05-4 · CP-224: el código lo genera el servidor ─────────────────────────────
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000102');
select code as cod_m1, expires_at as vence_m1 from public.generar_codigo_de_vinculo() \gset
select tests.ok(:'cod_m1' ~ '^[A-HJ-NP-Z2-9]{6}$', 'C05-4a (CP-224b, P-11) El código tiene 6 caracteres del alfabeto de 32');
select tests.ok(:'vence_m1'::timestamptz = now() + interval '48 hours', 'C05-4b (CP-224b) Vence a las 48 h del reloj del servidor');
select tests.ok((select created_by = '00000000-0000-0000-0000-000000000102' from guardian_link_codes where code = :'cod_m1'),
                'C05-4c (CP-224b) El creador es auth.uid() y el dueño ve su código');
select tests.ok((select code from public.generar_codigo_de_vinculo()) = :'cod_m1', 'C05-4d (CP-224c, P-11) Generar otra vez devuelve el mismo código vigente');
select tests.lanza_con($$insert into guardian_link_codes (created_by, code, expires_at) values ('00000000-0000-0000-0000-000000000102', 'ABCDEF', now() + interval '1 year')$$,
                       'permission denied', 'C05-4e (CP-224d) Nadie inserta códigos directo');
select tests.lanza_con($$update guardian_link_codes set expires_at = now() + interval '1 year'$$, 'permission denied',
                       'C05-4e (CP-224d) Nadie alarga ni cambia un código directo');
select tests.lanza_con($$delete from guardian_link_codes$$, 'permission denied', 'C05-4e (CP-224d) Nadie borra códigos directo');
select tests.lanza_con($$insert into guardian_link_attempts (user_id, succeeded) values ('00000000-0000-0000-0000-000000000102', true)$$,
                       'permission denied', 'C05-4f (CP-224d) Nadie escribe guardian_link_attempts');
select tests.lanza_con($$delete from guardian_link_attempts$$, 'permission denied', 'C05-4f (CP-224d) Nadie borra sus intentos fallidos');
select tests.lanza_con($$select * from guardian_link_attempts$$, 'permission denied', 'C05-4f (CP-224d) Nadie lee guardian_link_attempts');
select tests.como('00000000-0000-0000-0000-000000000110');
select tests.ok((select count(*) from guardian_link_codes) = 0, 'C05-4g (CP-224d) Nadie lee el código de otro (0 filas)');
select tests.como('00000000-0000-0000-0000-000000000107');
select tests.lanza_con($$select * from public.generar_codigo_de_vinculo()$$, 'sin_fecha', 'C05-4h Un perfil sin fecha no genera código');
select tests.como('00000000-0000-0000-0000-000000000105');
select tests.lanza_con($$select * from public.generar_codigo_de_vinculo()$$, 'aviso_no_aceptado', 'C05-4h Sin el aviso vigente no se genera código');
select tests.como('00000000-0000-0000-0000-000000000117');
select tests.lanza_con($$select * from public.generar_codigo_de_vinculo()$$, 'sin_perfil', 'C05-4h Sin perfil no se genera código');
reset role;
set role anon;
select set_config('request.jwt.claims', '', false);
select tests.lanza_con($$select * from public.generar_codigo_de_vinculo()$$, 'permission denied', 'C05-4i anon no genera códigos');
select tests.lanza_con($$select * from public.vincular_con_codigo('ABCDEF')$$, 'permission denied', 'C05-4i anon no canjea códigos');
reset role;

-- ── C05-5 · CP-225: vincular (D-4, D-8, P-2) ────────────────────────────────────
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000101');
select code as cod_a from public.generar_codigo_de_vinculo() \gset
select tests.ok(tests.vincular(:'cod_a') = 'codigo_invalido', 'C05-5a (CP-225c) Canjear el propio código: codigo_invalido');
select tests.ok(tests.vincular(lower(' ' || substr(:'cod_m1', 1, 3) || '-' || substr(:'cod_m1', 4) || ' ')) = 'vinculados',
                'C05-5k (CP-225a, control) El adulto escribe el código del menor (normalizado) y quedan vinculados');
select tests.ok((select count(*) from guardianships where guardian_id = '00000000-0000-0000-0000-000000000101'
                 and minor_id = '00000000-0000-0000-0000-000000000102' and status = 'aprobada' and linked_at is not null) = 1,
                'C05-5k (CP-225a) Queda la tutela vigente con linked_at del servidor');
select tests.ok(tests.vincular(:'cod_m1') = 'ya_vinculados', 'C05-5k (CP-225g, CP-233c) Repetir con el mismo código ya canjeado: ya_vinculados');
select tests.como('00000000-0000-0000-0000-000000000103');
select tests.ok(tests.vincular(:'cod_m1') = 'codigo_invalido', 'C05-5c (CP-225c) Un código usado por otro: codigo_invalido');
select code as cod_b from public.generar_codigo_de_vinculo() \gset
select tests.como('00000000-0000-0000-0000-000000000102');
select tests.ok(tests.vincular(:'cod_b') = 'vinculados', 'C05-5k (CP-225b, P-2, control) El menor escribe el código del adulto y quedan vinculados');
select tests.como('00000000-0000-0000-0000-000000000104');
select code as cod_c from public.generar_codigo_de_vinculo() \gset
select tests.como('00000000-0000-0000-0000-000000000102');
select tests.ok(tests.vincular(:'cod_c') = 'limite_de_tutores', 'C05-5g (CP-225f, D-8) Un tercer tutor (el menor escribe el código): limite_de_tutores');
select code as cod_m1b from public.generar_codigo_de_vinculo() \gset
select tests.como('00000000-0000-0000-0000-000000000104');
select tests.ok(tests.vincular(:'cod_m1b') = 'limite_de_tutores', 'C05-5g (CP-225f, D-8) Un tercer tutor (el adulto escribe el código): limite_de_tutores');
reset role;
select tests.ok((select count(*) from guardianships where minor_id = '00000000-0000-0000-0000-000000000102') = 2,
                'C05-5g (CP-225f, D-8) El menor 102 tiene exactamente 2 tutores');
-- Códigos preparados por el servidor (superusuario): uno vencido de 106, uno de 107 (sin fecha) y uno de 105 (sin aviso).
insert into guardian_link_codes (created_by, code, created_at, expires_at) values
  ('00000000-0000-0000-0000-000000000106', 'VENC22', now() - interval '50 hours', now() - interval '2 hours'),
  ('00000000-0000-0000-0000-000000000107', 'SXNF33', now(), now() + interval '48 hours'),
  ('00000000-0000-0000-0000-000000000105', 'SXNA44', now(), now() + interval '48 hours');
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000101');
select tests.ok(tests.vincular('VENC22') = 'codigo_invalido', 'C05-5b (CP-225c) Un código vencido: codigo_invalido');
select tests.ok(tests.vincular('ZZZZZZ') = 'codigo_invalido', 'C05-5b (CP-225c) Un código inexistente: codigo_invalido');
select tests.como('00000000-0000-0000-0000-000000000103');
select code as cod_b2 from public.generar_codigo_de_vinculo() \gset
select tests.como('00000000-0000-0000-0000-000000000104');
select tests.ok(tests.vincular(:'cod_b2') = 'codigo_invalido', 'C05-5d (CP-225d) Adulto con adulto: codigo_invalido');
select tests.como('00000000-0000-0000-0000-000000000106');
select code as cod_m2 from public.generar_codigo_de_vinculo() \gset
select tests.como('00000000-0000-0000-0000-000000000108');
select tests.ok(tests.vincular(:'cod_m2') = 'codigo_invalido', 'C05-5e (CP-225d) Menor con menor: codigo_invalido');
select tests.como('00000000-0000-0000-0000-000000000106');
select tests.ok(tests.vincular('SXNF33') = 'codigo_invalido', 'C05-5f (CP-225d) El otro sin fecha: codigo_invalido');
select tests.ok(tests.vincular('SXNA44') = 'codigo_invalido', 'C05-5f (CP-225e) El tutor (el otro) sin aviso: codigo_invalido (neutral)');
select tests.como('00000000-0000-0000-0000-000000000107');
select tests.ok(tests.vincular(:'cod_m2') = 'sin_fecha', 'C05-5f Quien escribe sin fecha: sin_fecha (no gasta el código)');
select tests.como('00000000-0000-0000-0000-000000000105');
select tests.ok(tests.vincular(:'cod_m2') = 'tutor_sin_aviso', 'C05-5f (CP-225e) El tutor que escribe el código sin aviso: tutor_sin_aviso');
select tests.como('00000000-0000-0000-0000-000000000101');
select tests.ok(tests.vincular(:'cod_m2') = 'vinculados', 'C05-5k (CP-225f, control) El tutor 101 suma un segundo menor (106)');
select tests.como('00000000-0000-0000-0000-000000000108');
select code as cod_m3 from public.generar_codigo_de_vinculo() \gset
select tests.como('00000000-0000-0000-0000-000000000101');
select tests.ok(tests.vincular(:'cod_m3') = 'vinculados', 'C05-5k (CP-225f, D-8, control) Y un tercero (108): un tutor puede tener varios menores');
select tests.lanza_con($$insert into guardianships (guardian_id, minor_id, status) values ('00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000109', 'aprobada')$$,
                       'permission denied', 'C05-5h (CP-145a) Nadie inserta una tutela aprobada directo');
select tests.lanza_con($$insert into guardianships (guardian_id, minor_id, status) values ('00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000109', 'pendiente')$$,
                       'permission denied', 'C05-5h (CP-145b) Nadie inserta una tutela pendiente directo');
select tests.lanza_con($$update guardianships set guardian_id = '00000000-0000-0000-0000-000000000110' where guardian_id = '00000000-0000-0000-0000-000000000101'$$,
                       'permission denied', 'C05-5i (H-12) El tutor no muda su tutela a otra persona');
select tests.como('00000000-0000-0000-0000-000000000110');
select tests.lanza_con($$update guardianships set guardian_id = auth.uid() where minor_id = '00000000-0000-0000-0000-000000000102'$$,
                       'permission denied', 'C05-5i (H-12, B3b) Un tercero no se pone como tutor con update');
select tests.como('00000000-0000-0000-0000-000000000111');
select tests.lanza_con($$update guardianships set status = 'aprobada' where minor_id = '00000000-0000-0000-0000-000000000109'$$,
                       'permission denied', 'C05-5j (CP-145c, P-1) Un Director no aprueba tutelas');
select tests.lanza_con($$delete from guardianships where minor_id = '00000000-0000-0000-0000-000000000102'$$,
                       'permission denied', 'C05-5j Nadie borra tutelas directo');
reset role;
-- CP-225h: dos tutores a la vez por el segundo lugar necesitan dos sesiones (el runner usa una); se fija la forma.
select tests.ok((select p.prosrc ~* 'pg_advisory_xact_lock\s*\(\s*hashtextextended\s*\(\s*''tutela:''\s*\|\|\s*v_menor'
                        and position('pg_advisory_xact_lock(hashtextextended(''tutela:''' in p.prosrc)
                            < position('>= 2' in p.prosrc)
                        and p.prosrc ~* 'for update'
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'privado' and p.proname = 'vincular_con_codigo'),
                'C05-5l (CP-225h) vincular_con_codigo cuenta los tutores después del candado por menor y bloquea el código (for update)');

-- ── C05-6 · CP-226: fuerza bruta ────────────────────────────────────────────────
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000109');
select code as cod_m4 from public.generar_codigo_de_vinculo() \gset
select tests.como('00000000-0000-0000-0000-000000000118');
select tests.ok((select count(*) from generate_series(1, 5) g where tests.vincular('QQQQQ' || substr('23456', g, 1)) = 'codigo_invalido') = 5,
                'C05-6a (CP-226b) 5 intentos fallidos responden codigo_invalido sin lanzar');
select tests.ok(tests.vincular(:'cod_m4') = 'demasiados_intentos', 'C05-6a (CP-226a, P-11) El 6.º, aunque sea el código bueno: demasiados_intentos');
reset role;
select tests.ok((select count(*) from guardian_link_attempts where user_id = '00000000-0000-0000-0000-000000000118' and not succeeded) = 5,
                'C05-6b (CP-226b) Los 5 fallos quedan guardados aunque la RPC respondió error');
select tests.ok((select used_at is null from guardian_link_codes where code = :'cod_m4'), 'C05-6b El código bueno no se gastó');
select tests.ok((select count(*) filter (where succeeded) = 3 and count(*) filter (where not succeeded) = 3
                 from guardian_link_attempts where user_id = '00000000-0000-0000-0000-000000000101'),
                'C05-6c (CP-226c) Los canjes correctos cuentan como exitosos, no como fallidos; el reintento ya_vinculados no cuenta (101: 3 y 3)');

-- ── C05-8 · CP-227: consentimiento del tutor (D-11) ─────────────────────────────
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000110');
select tests.lanza_con($$select public.autorizar_menor('00000000-0000-0000-0000-000000000102', 'v0-borrador')$$, 'no_eres_tutor',
                       'C05-8a (CP-227a) Un no tutor no autoriza al menor');
select tests.lanza($$insert into guardian_consents (minor_id, notice_version) values ('00000000-0000-0000-0000-000000000102', 'v0-borrador')$$,
                   'C05-8a (CP-227a) Ni con un insert directo');
select tests.como('00000000-0000-0000-0000-000000000101');
select tests.ok(public.autorizar_menor('00000000-0000-0000-0000-000000000102', 'v0-borrador'), 'C05-8 (CP-227, control) El tutor vigente autoriza (true)');
select tests.ok(not public.autorizar_menor('00000000-0000-0000-0000-000000000102', 'v0-borrador'), 'C05-8d (CP-227d) Aceptar otra vez la misma versión devuelve false');
select tests.ok((select count(*) from guardian_consents where minor_id = '00000000-0000-0000-0000-000000000102') = 1,
                'C05-8d (CP-227d, CP-233d) Queda una sola fila');
select tests.lanza_con($$select public.autorizar_menor('00000000-0000-0000-0000-000000000106', 'v-vieja')$$, 'version_desactualizada',
                       'C05-8b (CP-227b) Una versión vieja: version_desactualizada');
select tests.como('00000000-0000-0000-0000-000000000103');
select tests.ok(tests.filas($$insert into guardian_consents (minor_id, guardian_id, notice_version, accepted_at)
                              values ('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000110', 'v0-borrador', '2000-01-01')$$) = 1,
                'C05-8b (preparación) El tutor 103 inserta directo con otro guardian_id y otra fecha');
reset role;
select tests.ok((select guardian_id = '00000000-0000-0000-0000-000000000103' and accepted_at = now()
                 from guardian_consents where minor_id = '00000000-0000-0000-0000-000000000102' and guardian_id <> '00000000-0000-0000-0000-000000000101'),
                'C05-8b (CP-227b) El servidor selló tutor y fecha: lo que mandó el cliente se ignoró');
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000101');
select tests.ok(tests.filas($$update guardian_consents set notice_version = 'otra'$$) <= 0
                and tests.filas($$delete from guardian_consents$$) <= 0
                and (select count(*) from guardian_consents where guardian_id = '00000000-0000-0000-0000-000000000101') = 1,
                'C05-8c (CP-227c) El tutor no edita ni borra su consentimiento (0 filas o error)');
select tests.como('00000000-0000-0000-0000-000000000115');
select tests.lanza_con($$select public.autorizar_menor('00000000-0000-0000-0000-000000000114', 'v0-borrador')$$, 'no_eres_tutor',
                       'C05-8d (CP-227a, D-9) Un ex tutor (el menor cumplió 18) no autoriza');
reset role;
select tests.lanza($$update guardian_consents set notice_version = 'otra'$$, 'C05-8c (CP-227c) Ni un rol privilegiado edita un consentimiento');
select tests.ok(privado.menor_autorizado('00000000-0000-0000-0000-000000000102') and not privado.menor_autorizado('00000000-0000-0000-0000-000000000106')
                and not privado.menor_autorizado('00000000-0000-0000-0000-000000000109'),
                'C05-8e (CP-227e) menor_autorizado = tutela vigente + consentimiento de la versión vigente');
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000101');
select tests.ok((select estado from public.mis_vinculos() where otra_persona = '00000000-0000-0000-0000-000000000102') = 'autorizado'
                and (select estado from public.mis_vinculos() where otra_persona = '00000000-0000-0000-0000-000000000106') = 'falta_autorizacion'
                and (select count(*) from public.mis_vinculos() where rol = 'tutor') = 3
                and (select fecha_de_nacimiento is not null from public.mis_vinculos() where otra_persona = '00000000-0000-0000-0000-000000000102'),
                'C05-8f (CP-017) mis_vinculos del tutor: autorizado, falta_autorizacion, sus 3 menores y la fecha para la edad');

-- ── C05-7 · CP-018 (D-7): quién ve al menor ─────────────────────────────────────
-- 102: tutores 101 y 103; jugador de Lobos (staff 112, médico 113); liga L (fan 110, Director 111).
create temp view vista_menor as
  select (select count(*) from profiles where id = '00000000-0000-0000-0000-000000000102') as perfil,
         (select count(*) from profile_types where profile_id = '00000000-0000-0000-0000-000000000102') as tipos,
         (select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000102/%') as foto,
         (select count(*) from guardianships where minor_id = '00000000-0000-0000-0000-000000000102') as tutelas;
grant select on vista_menor to authenticated;
select tests.como('00000000-0000-0000-0000-000000000110');
select tests.ok((select perfil + tipos + foto + tutelas = 0 from vista_menor), 'C05-7a (CP-018) Un fan de su liga no ve perfil, tipos, foto ni tutelas del menor');
select tests.como('00000000-0000-0000-0000-000000000111');
select tests.ok((select perfil + tipos + foto + tutelas = 0 from vista_menor), 'C05-7b (CP-018, D-7, P-10) El Director de su liga tampoco');
select tests.como('00000000-0000-0000-0000-000000000104');
select tests.ok((select perfil + tipos + foto + tutelas = 0 from vista_menor), 'C05-7c (CP-018) Otro tutor (de otro menor) tampoco');
select tests.como('00000000-0000-0000-0000-000000000115');
select tests.ok((select perfil + tipos + foto + tutelas = 0 from vista_menor), 'C05-7d (CP-018) Un ex tutor tampoco');
select tests.como('00000000-0000-0000-0000-000000000101');
select tests.ok((select perfil = 1 and tipos = 1 and foto = 1 and tutelas = 1 from vista_menor),
                'C05-7e (CP-018, control) El tutor vigente ve perfil, tipos, foto y su tutela');
select tests.como('00000000-0000-0000-0000-000000000112');
select tests.ok((select perfil = 1 and tipos = 1 and tutelas = 0 from vista_menor), 'C05-7f (CP-018, control) El staff de su equipo ve su perfil y tipos');
select tests.como('00000000-0000-0000-0000-000000000102');
-- H-3 (PO 2026-12-15): el nombre le llega por mis_vinculos; la fila de profiles del tutor ya no.
select tests.ok((select count(*) from profiles where id in ('00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000103')) = 0
                and (select count(*) from public.mis_vinculos() where rol = 'menor' and nombre is not null and fecha_de_nacimiento is null) = 2,
                'C05-7g (P-10, H-3) El menor ve el nombre de sus tutores (sin su fecha ni su fila de profiles)');
select tests.ok((select count(*) from profiles where id = '00000000-0000-0000-0000-000000000104') = 0,
                'C05-7g El menor no ve a un adulto que no es su tutor');

-- ── C05-9 · CP-228 (D-5): menor sin autorización ────────────────────────────────
select tests.como('00000000-0000-0000-0000-000000000106');
select tests.lanza_con($$insert into team_memberships (team_id, profile_id, role) values ('a0000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000106', 'jugador')$$,
                       'row-level security', 'C05-9a (CP-228, D-5) Un menor sin autorización no pide afiliación');
select tests.como('00000000-0000-0000-0000-000000000107');
select tests.lanza_con($$insert into team_memberships (team_id, profile_id, role) values ('a0000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000107', 'jugador')$$,
                       'row-level security', 'C05-9a (P-6) Un perfil sin fecha tampoco');
select tests.como('00000000-0000-0000-0000-000000000113');
select tests.lanza_con($$insert into medical_records (player_id, medic_id, fitness_status) values ('00000000-0000-0000-0000-000000000106', '00000000-0000-0000-0000-000000000113', 'apto')$$,
                       'row-level security', 'C05-9b (CP-228, D-5) El médico del equipo no le inserta un registro médico a un menor sin autorización');
select tests.ok(tests.filas($$insert into medical_records (player_id, medic_id, fitness_status) values ('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000113', 'apto')$$) = 1,
                'C05-9c (CP-228, control) Con el menor autorizado, sí');
select tests.como('00000000-0000-0000-0000-000000000102');
select tests.ok(tests.filas($$insert into team_memberships (team_id, profile_id, role) values ('a0000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000102', 'jugador')$$) = 1,
                'C05-9c (CP-228, control) El menor autorizado sí pide afiliación');

-- ── C05-10 · CP-229 (D-9): el día de los 18 ─────────────────────────────────────
select tests.como('00000000-0000-0000-0000-000000000115');
select tests.ok((select count(*) from profiles where id = '00000000-0000-0000-0000-000000000114') = 0
                and (select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000114/%') = 0
                and (select count(*) from medical_records where player_id = '00000000-0000-0000-0000-000000000114') = 0,
                'C05-10a (CP-229) El día que cumple 18, el ex tutor no ve su perfil, su foto ni su registro médico');
select tests.ok((select estado = 'terminado' and nombre is null and fecha_de_nacimiento is null
                 from public.mis_vinculos() where otra_persona = '00000000-0000-0000-0000-000000000114'),
                'C05-10b (CP-229) mis_vinculos lo muestra como terminado (sin nombre ni fecha)');
select tests.ok((select count(*) from profiles where id = '00000000-0000-0000-0000-000000000119') = 1
                and (select estado from public.mis_vinculos() where otra_persona = '00000000-0000-0000-0000-000000000119') = 'falta_autorizacion',
                'C05-10c (CP-229, control) La víspera de sus 18, el tutor todavía lo ve');
select tests.como('00000000-0000-0000-0000-000000000114');
select tests.ok(not privado.es_menor('00000000-0000-0000-0000-000000000114')
                and (select estado from public.mis_vinculos() where otra_persona = '00000000-0000-0000-0000-000000000115') = 'terminado',
                'C05-10d (CP-229) El joven ya no es menor (deja de ser sinTutor) y ve el vínculo terminado');

-- ── C05-11 · CP-230 (D-13): Médico solo para adultos ────────────────────────────
select tests.como('00000000-0000-0000-0000-000000000102');
select tests.lanza_con($$insert into profile_types values ('00000000-0000-0000-0000-000000000102', 'medico')$$, 'row-level security',
                       'C05-11a (CP-230, D-13) Un menor no se pone el tipo Médico con un insert directo');
select tests.lanza_con($$insert into team_memberships (team_id, profile_id, role) values ('a0000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000102', 'medico')$$,
                       'row-level security', 'C05-11b (CP-230, D-13) Un menor (aunque esté autorizado) no pide la membresía medico');
select tests.como('00000000-0000-0000-0000-000000000107');
select tests.lanza_con($$insert into profile_types values ('00000000-0000-0000-0000-000000000107', 'medico')$$, 'row-level security',
                       'C05-11c (CP-230, P-6) Un perfil sin fecha tampoco');
select tests.como('00000000-0000-0000-0000-000000000117');
select tests.lanza($$select * from public.crear_perfil('Menor', 'Médico', (privado.hoy_en_mexico() - interval '15 years')::date, '{medico}')$$,
                   'C05-11d (CP-230) Un menor no crea su perfil con el tipo Médico (RPC)');
reset role;
insert into team_memberships (team_id, profile_id, role, status) values
  ('a0000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000106', 'medico', 'pendiente');
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000111');
select tests.ok(tests.filas($$update team_memberships set status = 'aprobada', resolved_by = auth.uid() where profile_id = '00000000-0000-0000-0000-000000000106' and role = 'medico'$$) <= 0,
                'C05-11e (CP-230, D-13) Un admin de la liga no aprueba una membresía medico de un menor (0 filas o error)');
reset role;
savepoint c05_11;
select tests.al_confirmar(array[$$insert into profile_types values ('00000000-0000-0000-0000-000000000102', 'medico')$$], 'medico_menor_de_edad',
                          'C05-11f (CP-230) Al confirmar, el trigger diferido niega Médico a un menor aunque la fila entre (tipos antes que la fecha)');
rollback to savepoint c05_11;
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000110');
select tests.ok(tests.filas($$insert into profile_types values ('00000000-0000-0000-0000-000000000110', 'medico')$$) = 1,
                'C05-11g (CP-230, control) Un adulto sí se pone el tipo Médico');

-- ── C05-12 · CP-231 (D-10, P-8): el tutor corrige la fecha ──────────────────────
select tests.como('00000000-0000-0000-0000-000000000110');
select tests.lanza_con($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000102', '2011-01-01')$$, 'no_eres_tutor',
                       'C05-12a (CP-231b) Un no tutor no corrige la fecha del menor');
select tests.como('00000000-0000-0000-0000-000000000112');
select tests.lanza_con($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000102', '2011-01-01')$$, 'no_eres_tutor',
                       'C05-12a (CP-231b) El staff tampoco');
select tests.como('00000000-0000-0000-0000-000000000111');
select tests.lanza_con($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000102', '2011-01-01')$$, 'no_eres_tutor',
                       'C05-12a (CP-231b) Un Director tampoco');
select tests.como('00000000-0000-0000-0000-000000000104');
select tests.lanza_con($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000102', '2011-01-01')$$, 'no_eres_tutor',
                       'C05-12a (CP-231b) El tutor de otro menor tampoco');
select tests.como('00000000-0000-0000-0000-000000000101');
select tests.lanza_con($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000102', (privado.hoy_en_mexico() - interval '12 years')::date)$$, 'menor_de_13',
                       'C05-12b (CP-231c, P-8) El tutor no la deja en 12 años: menor_de_13');
select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000102', (privado.hoy_en_mexico() - interval '16 years')::date);
select tests.ok((select birth_date = (privado.hoy_en_mexico() - interval '16 years')::date from profiles where id = '00000000-0000-0000-0000-000000000102'),
                'C05-12c (CP-231a, control) El tutor vigente corrige la fecha');
savepoint c05_12;
select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000108', '2000-01-01');
select tests.ok(not privado.es_tutor_de('00000000-0000-0000-0000-000000000108')
                and (select count(*) from profiles where id = '00000000-0000-0000-0000-000000000108') = 0
                and (select estado from public.mis_vinculos() where otra_persona = '00000000-0000-0000-0000-000000000108') = 'terminado',
                'C05-12d (CP-231d, P-8) Si la fecha nueva lo hace adulto, la tutela deja de estar vigente');
rollback to savepoint c05_12;

-- ── C05-13 · CP-232 (D-6, P-4): foto del menor ──────────────────────────────────
select tests.como('00000000-0000-0000-0000-000000000112');
select tests.ok((select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000102/%') = 0,
                'C05-13a (CP-232) El staff no ve la foto del menor sin aprobar');
select tests.lanza_con($$select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000102/fa000000-0000-0000-0000-000000000102.jpg')$$, 'no_eres_tutor',
                       'C05-13b (CP-232) El staff no aprueba la foto');
select tests.como('00000000-0000-0000-0000-000000000111');
select tests.lanza_con($$select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000102/fa000000-0000-0000-0000-000000000102.jpg')$$, 'no_eres_tutor',
                       'C05-13b (CP-232) Un admin no aprueba la foto');
select tests.como('00000000-0000-0000-0000-000000000102');
select tests.lanza_con($$select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000102/fa000000-0000-0000-0000-000000000102.jpg')$$, 'no_eres_tutor',
                       'C05-13b (CP-232) El propio menor no aprueba su foto');
select tests.lanza_con($$update profiles set photo_approved_path = photo_path where id = '00000000-0000-0000-0000-000000000102'$$, 'foto_aprobada_inmutable',
                       'C05-13b (CP-232) Ni con un update directo');
select tests.ok((select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000102/%') = 1,
                'C05-13c (control) El menor sí ve su propia foto');
select tests.como('00000000-0000-0000-0000-000000000103');
select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000102/fa000000-0000-0000-0000-000000000102.jpg');
select tests.como('00000000-0000-0000-0000-000000000112');
select tests.ok((select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000102/%') = 1,
                'C05-13d (CP-232, control) Aprobada por un tutor, el staff de su equipo sí la ve');
select tests.como('00000000-0000-0000-0000-000000000110');
select tests.ok((select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000102/%') = 0,
                'C05-13e (CP-232) Aprobada, el fan de su liga sigue sin verla');
reset role;

-- ── C05-S · Forma de las funciones, tablas y permisos ───────────────────────────
select tests.ok((select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'public' and p.prosecdef) = 0, 'C05-S1 (CP-151a) Sigue habiendo 0 funciones SECURITY DEFINER en public');
select tests.ok(not exists (
                  select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                  where ((n.nspname = 'privado' and p.proname in ('hoy_en_mexico', 'cumpleanos', 'etapa_de_edad', 'es_menor', 'es_adulto',
                           'tutela_vigente', 'es_tutor_de', 'menor_autorizado', 'fecha_de_nacimiento_inmutable', 'validar_perfil',
                           'corregir_fecha_del_menor', 'sellar_consentimiento_del_tutor', 'consentimiento_del_tutor_inmutable',
                           'codigo_aleatorio', 'generar_codigo_de_vinculo', 'vincular_con_codigo', 'aprobar_foto_del_menor',
                           'puede_ver_perfil', 'puede_ver_foto'))
                      or (n.nspname = 'public' and p.proname in ('crear_perfil', 'registrar_fecha_de_nacimiento',
                           'corregir_fecha_de_nacimiento_del_menor', 'generar_codigo_de_vinculo', 'vincular_con_codigo',
                           'autorizar_menor', 'mis_vinculos', 'aprobar_foto_del_menor')))
                    and (not ('search_path=public, pg_temp' = any(coalesce(p.proconfig, '{}'))) or p.prosrc ~* '\mexecute\M|format\s*\(')),
                'C05-S2 Las funciones nuevas o recreadas fijan search_path = public, pg_temp y no arman SQL dinámico');
select tests.ok(not exists (
                  select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                  where n.nspname in ('public', 'privado')
                    and p.proname in ('registrar_fecha_de_nacimiento', 'corregir_fecha_de_nacimiento_del_menor', 'generar_codigo_de_vinculo',
                                      'vincular_con_codigo', 'autorizar_menor', 'mis_vinculos', 'aprobar_foto_del_menor', 'crear_perfil',
                                      'es_adulto', 'etapa_de_edad', 'menor_autorizado', 'tutela_vigente', 'corregir_fecha_del_menor', 'puede_ver_foto')
                    and has_function_privilege('anon', p.oid, 'EXECUTE')),
                'C05-S3 anon no ejecuta ninguna función nueva');
select tests.ok((select bool_and(c.relrowsecurity) from pg_class c join pg_namespace n on n.oid = c.relnamespace
                 where n.nspname = 'public' and c.relname in ('guardian_link_codes', 'guardian_link_attempts', 'guardian_consents'))
                and not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'guardian_link_attempts')
                and not has_table_privilege('authenticated', 'public.guardian_link_codes', 'INSERT')
                and not has_table_privilege('authenticated', 'public.guardian_consents', 'UPDATE')
                and not has_table_privilege('authenticated', 'public.guardian_consents', 'DELETE')
                and not has_table_privilege('authenticated', 'public.guardianships', 'INSERT')
                and not has_table_privilege('authenticated', 'public.guardianships', 'UPDATE')
                and not has_table_privilege('anon', 'public.guardian_consents', 'SELECT'),
                'C05-S4 Las 3 tablas nuevas tienen RLS; guardian_link_attempts sin políticas; sin escritura directa de códigos ni tutelas');
select tests.ok((select count(*) from pg_trigger t join pg_class c on c.oid = t.tgrelid
                 where not t.tgisinternal and t.tgenabled = 'O'
                   and ((c.relname = 'profiles' and t.tgname = 'perfiles_fecha_inmutable')
                        or (c.relname = 'guardian_consents' and t.tgname in ('consentimientos_del_tutor_sellados', 'consentimientos_del_tutor_inmutables')))) = 3,
                'C05-S5 Los triggers de la fecha inmutable y del consentimiento sellado existen y están habilitados');

rollback;
