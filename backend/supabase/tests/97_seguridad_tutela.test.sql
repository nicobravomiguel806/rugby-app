-- C-05 · Pruebas del agente de seguridad (ronda 1): ataques a la tutela de menores que 96_ no cubre (C-05 §3.3, §6).
-- Foco: un tutor ajeno y un ex tutor contra un menor que no es suyo, el Director y el staff de otro equipo (D-7), la
-- foto del menor (D-6), la fecha inmutable (H-15, D-10), el canje del código (entrada hostil, enumeración) y anon.
-- Formato TAP por NOTICE, igual que 10_rls_y_sync.test.sql. Los ataques DEBEN negar; los «control» DEBEN permitir.
-- Autosuficiente (usuarios …0201 a …0213, liga …0020, equipos …0020 y …0021) y se revierte al final.
\set ON_ERROR_STOP on
set client_min_messages = notice;
reset role;
begin;

-- ── Utilidades de prueba (las de 96_, que se revierte) ──────────────────────────
create schema if not exists tests;
create or replace function tests.ok(cond boolean, nombre text) returns void language plpgsql as $$
begin
  if coalesce(cond, false) then raise notice 'ok - %', nombre; else raise notice 'not ok - %', nombre; end if;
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
-- 0 filas afectadas o error: en los dos casos la escritura se negó.
create or replace function tests.negado(sql text) returns boolean language sql as $$
  select tests.filas(sql) <= 0;
$$;
create or replace function tests.como(usuario uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', usuario, 'role', 'authenticated')::text, false);
$$;
create or replace function tests.como_con_proveedor(usuario uuid, proveedor text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', usuario, 'role', 'authenticated', 'app_metadata', json_build_object('provider', proveedor))::text, false);
$$;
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
-- 201 tutor T de 202 (con consentimiento) · 202 menor M (15, Lobos, foto A aprobada y foto B huérfana) · 203 ex tutor
-- de 204 · 204 joven que cumple 18 hoy (Lobos, ficha y registro médico) · 205 Director de la liga · 206 entrenador de
-- Lobos · 207 médico de Lobos · 208 atacante adulto · 209 tutor de 210 (otro menor) · 210 menor 2 (14) · 211 fan
-- adulto de la liga · 212 menor sin tutor (16) · 213 entrenador de Toros (otro equipo de la misma liga)
insert into auth.users (id) select ('00000000-0000-0000-0000-000000000' || i)::uuid from generate_series(201, 213) i;
insert into communities (id, name) values ('c0000000-0000-0000-0000-000000000020', 'Liga L C-05 seguridad');
insert into teams (id, community_id, name) values
  ('a0000000-0000-0000-0000-000000000020', 'c0000000-0000-0000-0000-000000000020', 'Lobos C-05 seg'),
  ('a0000000-0000-0000-0000-000000000021', 'c0000000-0000-0000-0000-000000000020', 'Toros C-05 seg');
insert into storage.objects (bucket_id, name) values
  ('avatars', '00000000-0000-0000-0000-000000000202/fa000000-0000-0000-0000-00000000020a.jpg'),
  ('avatars', '00000000-0000-0000-0000-000000000202/fb000000-0000-0000-0000-00000000020b.jpg'),
  ('avatars', '00000000-0000-0000-0000-000000000204/fa000000-0000-0000-0000-000000000204.jpg');
insert into profiles (id, community_id, first_name, last_name, birth_date, photo_path)
select ('00000000-0000-0000-0000-000000000' || i)::uuid,
       case when i in (202, 204, 205, 206, 207, 211, 213) then 'c0000000-0000-0000-0000-000000000020'::uuid end,
       'Persona', 'SEG-' || i,
       case i
         when 202 then (privado.hoy_en_mexico() - interval '15 years')::date
         when 204 then (privado.hoy_en_mexico() - interval '18 years')::date
         when 210 then (privado.hoy_en_mexico() - interval '14 years')::date
         when 212 then (privado.hoy_en_mexico() - interval '16 years')::date
         else date '1980-01-01' + (i - 200)
       end,
       case i
         when 202 then '00000000-0000-0000-0000-000000000202/fa000000-0000-0000-0000-00000000020a.jpg'
         when 204 then '00000000-0000-0000-0000-000000000204/fa000000-0000-0000-0000-000000000204.jpg'
       end
from generate_series(201, 213) i;
insert into profile_types select ('00000000-0000-0000-0000-000000000' || i)::uuid, 'fan' from generate_series(201, 213) i;
insert into player_details (profile_id, position, height_cm) values
  ('00000000-0000-0000-0000-000000000202', 'medio scrum', 160),
  ('00000000-0000-0000-0000-000000000204', 'pilar', 175);
insert into admin_roles (profile_id, community_id, role) values
  ('00000000-0000-0000-0000-000000000205', 'c0000000-0000-0000-0000-000000000020', 'director');
insert into team_memberships (team_id, profile_id, role, status) values
  ('a0000000-0000-0000-0000-000000000020', '00000000-0000-0000-0000-000000000206', 'entrenador', 'aprobada'),
  ('a0000000-0000-0000-0000-000000000020', '00000000-0000-0000-0000-000000000207', 'medico', 'aprobada'),
  ('a0000000-0000-0000-0000-000000000020', '00000000-0000-0000-0000-000000000202', 'jugador', 'aprobada'),
  ('a0000000-0000-0000-0000-000000000020', '00000000-0000-0000-0000-000000000204', 'jugador', 'aprobada'),
  ('a0000000-0000-0000-0000-000000000021', '00000000-0000-0000-0000-000000000213', 'entrenador', 'aprobada');
insert into guardianships (guardian_id, minor_id, status, linked_at) values
  ('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000202', 'aprobada', now()),
  ('00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000204', 'aprobada', now()),
  ('00000000-0000-0000-0000-000000000209', '00000000-0000-0000-0000-000000000210', 'aprobada', now());
insert into medical_records (player_id, medic_id, fitness_status, injury) values
  ('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000207', 'apto', 'esguince'),
  ('00000000-0000-0000-0000-000000000204', '00000000-0000-0000-0000-000000000207', 'apto', null);
do $$
declare u int;
begin
  foreach u in array array[201, 202, 203, 204, 205, 206, 207, 208, 209, 210, 211, 212, 213] loop
    perform tests.como_con_proveedor(('00000000-0000-0000-0000-000000000' || u)::uuid, 'email');
    perform public.aceptar_aviso_de_privacidad('v0-borrador', '{}');
  end loop;
end $$;
-- El tutor 201 autoriza a 202 y aprueba la foto A (por las RPC, como lo hace la app).
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000201');
select public.autorizar_menor('00000000-0000-0000-0000-000000000202', privado.version_vigente_del_aviso());
select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000202',
                                     '00000000-0000-0000-0000-000000000202/fa000000-0000-0000-0000-00000000020a.jpg');
reset role;

-- Lo que alguien ve del menor 202 (perfil, tipos, ficha, registro médico, fotos, tutelas y consentimientos).
-- security_invoker: la vista la crea el superusuario y, sin esto, leería sin RLS.
create temp view seg_vista_menor with (security_invoker = true) as
  select (select count(*) from profiles where id = '00000000-0000-0000-0000-000000000202') as perfil,
         (select count(*) from profile_types where profile_id = '00000000-0000-0000-0000-000000000202') as tipos,
         (select count(*) from player_details where profile_id = '00000000-0000-0000-0000-000000000202') as ficha,
         (select count(*) from medical_records where player_id = '00000000-0000-0000-0000-000000000202') as medico,
         (select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000202/%') as fotos,
         (select count(*) from guardianships where minor_id = '00000000-0000-0000-0000-000000000202') as tutelas,
         (select count(*) from guardian_consents where minor_id = '00000000-0000-0000-0000-000000000202') as consentimientos;
grant select on seg_vista_menor to authenticated;

set role authenticated;

-- ── SEG-1 · Un tutor ajeno (209, tutor vigente de otro menor) contra el menor 202 ─────
select tests.como('00000000-0000-0000-0000-000000000209');
select tests.ok((select perfil + tipos + ficha + medico + fotos + tutelas + consentimientos = 0 from seg_vista_menor),
                'SEG-1a (D-7, CP-018) Un tutor ajeno no ve perfil, tipos, ficha, registro médico, fotos, tutelas ni consentimientos del menor');
select tests.lanza_con($$select public.autorizar_menor('00000000-0000-0000-0000-000000000202', privado.version_vigente_del_aviso())$$, 'no_eres_tutor',
                       'SEG-1b (D-11, AT-29) Un tutor ajeno no acepta el aviso en nombre del menor (RPC)');
select tests.ok(tests.negado($$insert into guardian_consents (minor_id, guardian_id, notice_version)
                               values ('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000201', privado.version_vigente_del_aviso())$$),
                'SEG-1b (AT-29) Ni con un insert directo que se hace pasar por el tutor vigente');
select tests.lanza_con($$select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000202/fa000000-0000-0000-0000-00000000020a.jpg')$$, 'no_eres_tutor',
                       'SEG-1c (D-6) Un tutor ajeno no aprueba la foto del menor');
select tests.lanza_con($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000202', '2000-01-01')$$, 'no_eres_tutor',
                       'SEG-1d (D-10, AT-28) Un tutor ajeno no vuelve adulto al menor corrigiendo su fecha');
select tests.ok(tests.negado($$insert into player_details (profile_id, position) values ('00000000-0000-0000-0000-000000000202', 'x')
                               on conflict (profile_id) do update set position = 'x'$$)
                and tests.negado($$update player_details set position = 'ala' where profile_id = '00000000-0000-0000-0000-000000000202'$$),
                'SEG-1e Un tutor ajeno no edita la ficha de juego del menor (0 filas)');
select tests.ok((select count(*) from public.mis_vinculos() where otra_persona = '00000000-0000-0000-0000-000000000202') = 0
                and (select count(*) from public.mis_vinculos()) = 1,
                'SEG-1f mis_vinculos del tutor ajeno solo muestra a su menor');
select tests.ok(tests.negado($$update guardianships set minor_id = '00000000-0000-0000-0000-000000000202'
                               where guardian_id = '00000000-0000-0000-0000-000000000209'$$),
                'SEG-1g (H-12) El tutor ajeno no muda su tutela al menor 202');
select tests.ok(tests.negado($$delete from guardian_consents where minor_id = '00000000-0000-0000-0000-000000000202'$$),
                'SEG-1h (AT-29) Nadie borra la evidencia de consentimiento de otro tutor');

-- ── SEG-2 · El ex tutor (203; su menor 204 cumplió 18 hoy) ──────────────────────
select tests.como('00000000-0000-0000-0000-000000000203');
select tests.ok((select count(*) from player_details where profile_id = '00000000-0000-0000-0000-000000000204') = 0
                and (select count(*) from medical_records where player_id = '00000000-0000-0000-0000-000000000204') = 0
                and (select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000204/%') = 0,
                'SEG-2a (D-9) El ex tutor no ve la ficha, el registro médico ni la foto del joven');
select tests.ok(tests.negado($$update player_details set position = 'ala' where profile_id = '00000000-0000-0000-0000-000000000204'$$),
                'SEG-2b (D-9) El ex tutor ya no edita su ficha de juego (jugador_escritura usa es_tutor_de)');
select tests.lanza_con($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000204', (privado.hoy_en_mexico() - interval '15 years')::date)$$,
                       'no_eres_tutor', 'SEG-2c (D-9, D-10) El ex tutor no vuelve menor al joven para recuperar la tutela');
select tests.lanza_con($$select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000204', '00000000-0000-0000-0000-000000000204/fa000000-0000-0000-0000-000000000204.jpg')$$, 'no_eres_tutor',
                       'SEG-2d (D-9) El ex tutor no aprueba fotos');
select tests.lanza_con($$select public.autorizar_menor('00000000-0000-0000-0000-000000000204', privado.version_vigente_del_aviso())$$, 'no_eres_tutor',
                       'SEG-2e (D-9) El ex tutor no autoriza');
select tests.como('00000000-0000-0000-0000-000000000204');
select code as seg_cod_joven from public.generar_codigo_de_vinculo() \gset
select tests.como('00000000-0000-0000-0000-000000000203');
select tests.ok(tests.vincular(:'seg_cod_joven') = 'codigo_invalido',
                'SEG-2f (D-9) El ex tutor no se vuelve a vincular con el joven ya adulto (adulto con adulto)');

-- ── SEG-3 · El Director de la liga (205) y el staff de otro equipo (213) ────────
select tests.como('00000000-0000-0000-0000-000000000205');
select tests.ok((select perfil + tipos + ficha + medico + fotos + tutelas + consentimientos = 0 from seg_vista_menor),
                'SEG-3a (D-7, P-10) El Director de la liga no ve perfil, ficha, registro médico, fotos, tutelas ni consentimientos del menor');
select tests.lanza_con($$select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000202/fa000000-0000-0000-0000-00000000020a.jpg')$$, 'no_eres_tutor',
                       'SEG-3b (D-6) El Director no aprueba la foto del menor');
select tests.ok(tests.negado($$update profiles set photo_approved_path = photo_path where id = '00000000-0000-0000-0000-000000000202'$$),
                'SEG-3b Ni con un update directo');
select tests.como('00000000-0000-0000-0000-000000000213');
select tests.ok((select perfil + tipos + ficha + medico + fotos + tutelas + consentimientos = 0 from seg_vista_menor),
                'SEG-3c (D-7) El staff de otro equipo de la misma liga no ve nada del menor');
select tests.como('00000000-0000-0000-0000-000000000206');
select tests.ok((select perfil = 1 and fotos = 1 and tutelas = 0 and consentimientos = 0 and medico = 0 from seg_vista_menor),
                'SEG-3d (D-7, control) El entrenador de su equipo ve su perfil y solo la foto aprobada (no tutelas, consentimientos ni datos médicos)');
select tests.ok(tests.negado($$insert into team_memberships (team_id, profile_id, role, status)
                               values ('a0000000-0000-0000-0000-000000000020', '00000000-0000-0000-0000-000000000212', 'jugador', 'aprobada')$$),
                'SEG-3e (D-5) El staff no mete a su equipo a un menor sin tutor');
select tests.como('00000000-0000-0000-0000-000000000207');
select tests.ok((select medico = 1 from seg_vista_menor), 'SEG-3f (control) El médico de su equipo ve el registro médico del menor autorizado');

-- ── SEG-4 · La foto del menor (D-6, P-4) ────────────────────────────────────────
-- El menor cambia su foto por la B (huérfana, nunca aprobada): la aprobación de A no se traslada a B.
select tests.como('00000000-0000-0000-0000-000000000202');
select tests.ok(tests.filas($$update profiles set photo_path = '00000000-0000-0000-0000-000000000202/fb000000-0000-0000-0000-00000000020b.jpg'
                              where id = '00000000-0000-0000-0000-000000000202'$$) = 1,
                'SEG-4a (preparación) El menor cambia su foto por otra suya');
select tests.ok(tests.negado($$update profiles set photo_approved_path = photo_path where id = '00000000-0000-0000-0000-000000000202'$$),
                'SEG-4b (D-6) El menor no se aprueba la foto nueva con un update directo');
select tests.ok(tests.negado($$insert into profiles (id, first_name, last_name, birth_date, photo_approved_path)
                               values ('00000000-0000-0000-0000-000000000202', 'x', 'y', '2000-01-01',
                                       '00000000-0000-0000-0000-000000000202/fb000000-0000-0000-0000-00000000020b.jpg')
                               on conflict (id) do update set photo_approved_path = excluded.photo_approved_path, birth_date = excluded.birth_date$$),
                'SEG-4b (D-6, H-15) Ni con un upsert que de paso cambia la fecha');
select tests.ok(tests.negado($$delete from profiles where id = '00000000-0000-0000-0000-000000000202'$$),
                'SEG-4c (H-15) El menor no borra su perfil para crearlo de nuevo con otra fecha');
select tests.como('00000000-0000-0000-0000-000000000206');
select tests.ok((select count(*) from storage.objects where name = '00000000-0000-0000-0000-000000000202/fb000000-0000-0000-0000-00000000020b.jpg') = 0
                and (select count(*) from storage.objects where name = '00000000-0000-0000-0000-000000000202/fa000000-0000-0000-0000-00000000020a.jpg') = 1,
                'SEG-4d (D-6) El staff no ve la foto nueva sin aprobar; solo la que el tutor aprobó');
select tests.como('00000000-0000-0000-0000-000000000201');
select tests.ok((select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000202/%') = 2,
                'SEG-4e (control) El tutor vigente ve todas las fotos del menor');

-- ── SEG-5 · Fecha inmutable por otros caminos (H-15, D-10) ──────────────────────
select tests.como('00000000-0000-0000-0000-000000000202');
select tests.ok((select birth_date from public.crear_perfil('Persona', 'SEG-202', '2000-01-01', '{fan}')) = (privado.hoy_en_mexico() - interval '15 years')::date,
                'SEG-5a (H-15) crear_perfil otra vez con fecha de adulto no cambia la fecha del menor');
select tests.como('00000000-0000-0000-0000-000000000212');
select tests.ok(tests.negado($$update profiles set birth_date = null, first_name = 'X' where id = '00000000-0000-0000-0000-000000000212'$$),
                'SEG-5b (H-15) Un menor no se borra la fecha (para volver a ponerla) junto con otro cambio');
select tests.como('00000000-0000-0000-0000-000000000201');
select tests.lanza_con($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000202', '1899-12-31')$$, 'fecha_fuera_de_rango',
                       'SEG-5c (P-7) El tutor no pone una fecha anterior a 1900');
select tests.lanza_con($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000202', privado.hoy_en_mexico() + 1)$$, 'fecha_futura',
                       'SEG-5c El tutor no pone una fecha futura');
select tests.lanza_con($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000201', '2000-01-01')$$, 'no_eres_tutor',
                       'SEG-5d (P-5) El tutor no corrige su propia fecha con la RPC del menor');

-- ── SEG-6 · Canje del código: entrada hostil y enumeración ──────────────────────
select tests.como('00000000-0000-0000-0000-000000000212');
select code as seg_cod_212 from public.generar_codigo_de_vinculo() \gset
select tests.como('00000000-0000-0000-0000-000000000208');
select tests.ok(tests.vincular($$'; delete from guardianships; --$$) = 'codigo_invalido'
                and tests.vincular(repeat('A', 100000)) = 'codigo_invalido'
                and tests.vincular(null) = 'codigo_invalido'
                and tests.vincular('%') = 'codigo_invalido'
                and tests.vincular('ZZZZZZ') = 'codigo_invalido',
                'SEG-6a Entrada hostil (inyección, 100 000 caracteres, null, comodín) y un código inexistente responden codigo_invalido sin lanzar');
select tests.ok((select count(*) from guardian_link_codes) = 0,
                'SEG-6b (CP-224d) El atacante no lee ningún código (ni el vigente del menor)');
select tests.ok(tests.vincular(lower(:'seg_cod_212')) = 'demasiados_intentos',
                'SEG-6c (CP-226) La entrada hostil cuenta para el límite: tras esos 5 fallos el código bueno (en minúsculas) no entra');
reset role;
select tests.ok((select count(*) from guardian_link_attempts where user_id = '00000000-0000-0000-0000-000000000208' and not succeeded) = 5
                and not exists (select 1 from guardianships where minor_id = '00000000-0000-0000-0000-000000000212'),
                'SEG-6d (preparación) Los 5 fallos quedaron guardados y el menor 212 sigue sin tutor');
set role authenticated;

-- ── SEG-7 · anon ────────────────────────────────────────────────────────────────
reset role;
set role anon;
select tests.ok(tests.filas($$select * from guardian_consents$$) = -1 and tests.filas($$select * from guardian_link_codes$$) = -1
                and tests.filas($$select * from guardianships$$) = -1,
                'SEG-7a anon no lee consentimientos, códigos ni tutelas');
select tests.ok(tests.filas($$select public.autorizar_menor('00000000-0000-0000-0000-000000000202', 'v0-borrador')$$) = -1
                and tests.filas($$select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000202/fa000000-0000-0000-0000-00000000020a.jpg')$$) = -1
                and tests.filas($$select public.corregir_fecha_de_nacimiento_del_menor('00000000-0000-0000-0000-000000000202', '2000-01-01')$$) = -1
                and tests.filas($$select * from public.mis_vinculos()$$) = -1
                and tests.filas($$select public.registrar_fecha_de_nacimiento('2000-01-01')$$) = -1,
                'SEG-7b anon no ejecuta autorizar, aprobar foto, corregir fecha, mis vínculos ni registrar fecha');
reset role;

-- ── Sondas de los hallazgos (documentan el comportamiento actual; ver C-05 §6). Salen como «# SONDA», no cuentan. ──
create or replace function tests.sonda(texto text) returns void language plpgsql as $$
begin
  raise notice '# SONDA %', texto;
end $$;
grant execute on function tests.sonda(text) to authenticated;
set role authenticated;
reset role;

-- ── SEG-9 · H-3 (P-10, §3.4): el menor solo ve el nombre de su tutor, no su fila ────────────────────────────────
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000202');
select tests.ok(not exists (select 1 from profiles where id = '00000000-0000-0000-0000-000000000201'),
                'SEG-9a (H-3, P-10) El menor no lee la fila de su tutor en profiles (fecha, foto, comunidad)');
select tests.ok(not exists (select 1 from profile_types where profile_id = '00000000-0000-0000-0000-000000000201'),
                'SEG-9b (H-3, P-10) El menor no lee los tipos de su tutor');
select tests.ok((select count(*) from public.mis_vinculos()
                 where otra_persona = '00000000-0000-0000-0000-000000000201' and rol = 'menor'
                   and nombre = 'Persona' and apellidos = 'SEG-201' and fecha_de_nacimiento is null) = 1,
                'SEG-9c (H-3, P-10) …pero sigue viendo el nombre y apellidos de su tutor en mis_vinculos, sin la fecha');
select tests.como('00000000-0000-0000-0000-000000000201');
select tests.ok(exists (select 1 from profiles where id = '00000000-0000-0000-0000-000000000202')
                and (select count(*) from public.mis_vinculos()
                     where otra_persona = '00000000-0000-0000-0000-000000000202' and rol = 'tutor'
                       and nombre = 'Persona' and apellidos = 'SEG-202' and fecha_de_nacimiento is not null) = 1,
                'SEG-9d (H-3, control) El tutor sigue viendo al menor (perfil y mis_vinculos con la fecha)');
reset role;

-- ── SEG-9e · R-9 (PO 2026-12-15, «déjalo así»): H-3 solo cierra la vía de la tutela. Si tutor y menor son de la misma
-- liga, el menor ve la fila del tutor por la regla general «adulto de mi comunidad» (SP-03), igual que la de cualquier
-- otro adulto de la liga (211). Se prueba para que quede explícito; el tutor vuelve a quedar sin liga al final.
update profiles set community_id = 'c0000000-0000-0000-0000-000000000020' where id = '00000000-0000-0000-0000-000000000201';
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000202');
select tests.ok(exists (select 1 from profiles where id = '00000000-0000-0000-0000-000000000201' and birth_date is not null)
                and exists (select 1 from profiles where id = '00000000-0000-0000-0000-000000000211' and birth_date is not null),
                'SEG-9e (R-9, decisión del PO) Con tutor y menor en la misma liga, el menor ve la fila del tutor como la de cualquier adulto de su liga (regla general, no la tutela)');
reset role;
update profiles set community_id = null where id = '00000000-0000-0000-0000-000000000201';

-- ── SEG-8 · H-1 (D-6, CA-6, AT-01): el tutor aprueba la foto que vio, no la que el menor tenga en ese momento ──
-- Tras SEG-4a el menor tiene la foto B; el tutor vio la A (la que la app le mostró) y toca «Aprobar foto».
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000201');
select tests.lanza_con($$select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000202',
                                                              '00000000-0000-0000-0000-000000000202/fa000000-0000-0000-0000-00000000020a.jpg')$$,
                       'foto_cambio', 'SEG-8a (H-1, D-6) Si el menor cambió la foto, aprobar la que vio el tutor da foto_cambio');
reset role;
select tests.ok((select photo_approved_path from profiles where id = '00000000-0000-0000-0000-000000000202')
                  = '00000000-0000-0000-0000-000000000202/fa000000-0000-0000-0000-00000000020a.jpg',
                'SEG-8b (H-1, D-6) …y la foto nueva B no queda aprobada (sigue la A)');
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000201');
select tests.lanza_con($$select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000202', null)$$,
                       'foto_cambio', 'SEG-8c (H-1) Sin decir cuál foto vio, tampoco aprueba');
select public.aprobar_foto_del_menor('00000000-0000-0000-0000-000000000202',
                                     '00000000-0000-0000-0000-000000000202/fb000000-0000-0000-0000-00000000020b.jpg');
reset role;
select tests.ok((select photo_approved_path from profiles where id = '00000000-0000-0000-0000-000000000202')
                  = '00000000-0000-0000-0000-000000000202/fb000000-0000-0000-0000-00000000020b.jpg',
                'SEG-8d (H-1, control) Con la ruta que vio (la actual), el tutor sí aprueba la B');
savepoint sonda_baja;
do $$ begin
  delete from auth.users where id = '00000000-0000-0000-0000-000000000201';
  perform tests.sonda('H-2 baja de la cuenta del tutor que autorizó: se pudo');
exception when others then
  perform tests.sonda('H-2 baja de la cuenta del tutor que autorizó: ' || sqlerrm);
end $$;
rollback to savepoint sonda_baja;

rollback;
