-- C-03 · Perfil con tipos, fotos en Storage y D-1 (CP-174c, CP-175, CP-176; casos de abuso C03-n de C-03 §3.3).
-- Formato TAP por NOTICE, igual que 10_rls_y_sync.test.sql. Casos C03-1 a C03-10: los de abuso DEBEN negar; los
-- C03-P* son controles que DEBEN permitir. Autosuficiente (usuarios …0080 a …0092, ligas 8 y 9) y se revierte.
-- Las invariantes del perfil son un trigger diferido (al confirmar). Como el archivo se revierte, cada prueba fuerza la
-- revisión con `set constraints all immediate` (helpers `tests.al_confirmar` y `tests.confirma`).
\set ON_ERROR_STOP on
set client_min_messages = notice;
reset role;
begin;

-- ── Utilidades de prueba (las de 10_ y 30_, y dos nuevas) ───────────────────────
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
-- C-03 · Ejecuta las sentencias y revisa las invariantes diferidas como al confirmar; espera un error con `patron`.
-- Si falla, la subtransacción se revierte: no deja cambios ni el modo de las restricciones.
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
-- C-03 · true si las sentencias pasan y las invariantes diferidas también (como al confirmar). Los cambios se quedan.
create or replace function tests.confirma(sqls text[]) returns boolean language plpgsql as $$
declare s text;
begin
  foreach s in array sqls loop execute s; end loop;
  set constraints all immediate;
  set constraints all deferred;
  return true;
exception when others then
  raise notice '# tests.confirma: %', sqlerrm;
  return false;
end $$;
grant usage on schema tests to authenticated, anon, service_role;
grant execute on all functions in schema tests to authenticated, anon, service_role;

-- ── Datos (como superusuario) ───────────────────────────────────────────────────
-- 80 nuevo con aviso (Google) · 81 nuevo con aviso (correo) · 82 sin aviso · 83 aviso revocado · 84 atacante con aviso
-- 85 víctima sin perfil, con una foto en su carpeta · 86 y 87 aficionados sin liga (86 con foto) · 88 adulto de la liga A
-- con foto · 89 adulto de la liga B · 90 adulto de la liga A sin foto · 91 menor de la liga A (jugador, con foto)
-- 92 aficionado adulto sin liga con foto (se declara médico y árbitro; C-05: con fecha de adulto, D-13)
-- C-05 · 91 tiene 15 años (D-3: nadie con menos de 13 tiene perfil); las RPC llevan la fecha de nacimiento.
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || i)::uuid from generate_series(80, 92) i;
insert into communities (id, name) values ('c0000000-0000-0000-0000-000000000008', 'Liga A C-03'), ('c0000000-0000-0000-0000-000000000009', 'Liga B C-03');
insert into storage.objects (bucket_id, name) values
  ('avatars', '00000000-0000-0000-0000-000000000085/fa000000-0000-0000-0000-000000000085.jpg'), ('avatars', '00000000-0000-0000-0000-000000000086/fa000000-0000-0000-0000-000000000086.jpg'), ('avatars', '00000000-0000-0000-0000-000000000088/fa000000-0000-0000-0000-000000000088.jpg'), ('avatars', '00000000-0000-0000-0000-000000000089/fa000000-0000-0000-0000-000000000089.jpg'),
  ('avatars', '00000000-0000-0000-0000-000000000091/fa000000-0000-0000-0000-000000000091.jpg'), ('avatars', '00000000-0000-0000-0000-000000000092/fa000000-0000-0000-0000-000000000092.jpg');
insert into profiles (id, community_id, first_name, last_name, birth_date, photo_path) values
  ('00000000-0000-0000-0000-000000000086', null, 'Fan', 'Con foto', null, '00000000-0000-0000-0000-000000000086/fa000000-0000-0000-0000-000000000086.jpg'),
  ('00000000-0000-0000-0000-000000000087', null, 'Fan', 'Sin foto', null, null),
  ('00000000-0000-0000-0000-000000000088', 'c0000000-0000-0000-0000-000000000008', 'Adulto', 'Liga A', date '1990-01-01', '00000000-0000-0000-0000-000000000088/fa000000-0000-0000-0000-000000000088.jpg'),
  ('00000000-0000-0000-0000-000000000089', 'c0000000-0000-0000-0000-000000000009', 'Adulto', 'Liga B', date '1990-01-01', '00000000-0000-0000-0000-000000000089/fa000000-0000-0000-0000-000000000089.jpg'),
  ('00000000-0000-0000-0000-000000000090', 'c0000000-0000-0000-0000-000000000008', 'Otro adulto', 'Liga A', date '1991-01-01', null),
  ('00000000-0000-0000-0000-000000000091', 'c0000000-0000-0000-0000-000000000008', 'Menor', 'Liga A', (privado.hoy_en_mexico() - interval '15 years')::date, '00000000-0000-0000-0000-000000000091/fa000000-0000-0000-0000-000000000091.jpg'),
  ('00000000-0000-0000-0000-000000000092', null, 'Declara', 'Médico', date '1988-08-08', '00000000-0000-0000-0000-000000000092/fa000000-0000-0000-0000-000000000092.jpg');
insert into profile_types values
  ('00000000-0000-0000-0000-000000000086', 'fan'), ('00000000-0000-0000-0000-000000000087', 'fan'), ('00000000-0000-0000-0000-000000000088', 'fan'), ('00000000-0000-0000-0000-000000000089', 'fan'), ('00000000-0000-0000-0000-000000000090', 'fan'),
  ('00000000-0000-0000-0000-000000000091', 'jugador'), ('00000000-0000-0000-0000-000000000092', 'fan');
select tests.ok(tests.confirma(array[]::text[]), 'C03-P0 (preparación) Los datos de prueba cumplen las invariantes del perfil');

-- Aviso: 80, 81 y 84 lo aceptan; 83 lo acepta y lo revoca; 82 no.
set role authenticated;
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000080', 'google');
select public.aceptar_aviso_de_privacidad('v0-borrador', '{}');
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000081', 'email');
select public.aceptar_aviso_de_privacidad('v0-borrador', '{}');
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000084', 'email');
select public.aceptar_aviso_de_privacidad('v0-borrador', '{}');
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000083', 'email');
select public.aceptar_aviso_de_privacidad('v0-borrador', '{}');
select public.revocar_aviso_de_privacidad('v0-borrador');
reset role;

-- ── C03-1 · Sin sesión (anon) y configuración del bucket ────────────────────────
set role anon;
select set_config('request.jwt.claims', '', false);
select tests.lanza_con($$select * from public.crear_perfil('Ana', 'Ruiz', '1990-01-01', '{fan}')$$, 'permission denied',
                       'C03-1a (CP-175) anon no llama crear_perfil');
select tests.ok(tests.filas($$select * from storage.objects where bucket_id = 'avatars'$$) <= 0,
                'C03-1b (CP-175) anon no lee ninguna foto de avatars (0 filas o error)');
select tests.ok(tests.filas($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000085/fb000000-0000-0000-0000-000000000085.jpg')$$) <= 0,
                'C03-1b (CP-175) anon no sube fotos a avatars');
reset role;
select tests.ok((select not public and allowed_mime_types = '{image/jpeg}' and file_size_limit = 5242880
                 from storage.buckets where id = 'avatars'),
                'C03-1c (CP-175, R-3) El bucket avatars es privado, solo acepta image/jpeg y tiene un límite de 5 MB');

-- ── C03-2 · Sin aviso vigente no hay perfil (CA-7) ──────────────────────────────
set role authenticated;
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000082', 'email');
select tests.lanza_con($$select * from public.crear_perfil('Ana', 'Ruiz', '1990-01-01', '{fan}')$$, 'row-level security',
                       'C03-2a (CP-175) Sin aceptar el aviso no se crea el perfil');
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000083', 'email');
select tests.lanza_con($$select * from public.crear_perfil('Ana', 'Ruiz', '1990-01-01', '{fan}')$$, 'row-level security',
                       'C03-2b (CP-175) Con el aviso revocado no se crea el perfil');
select tests.lanza_con($$insert into profiles (id, birth_date, first_name, last_name) values ('00000000-0000-0000-0000-000000000083', '1990-01-01', 'Ana', 'Ruiz')$$, 'row-level security',
                       'C03-2b (CP-175) Con el aviso revocado tampoco con un insert directo');

-- ── C03-3 · Alta sin liga y solo propia (AT-18 b) ───────────────────────────────
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000084', 'email');
select tests.lanza_con($$insert into profiles (id, birth_date, community_id, first_name, last_name) values ('00000000-0000-0000-0000-000000000084', '1990-01-01', 'c0000000-0000-0000-0000-000000000008', 'Atacante', 'C03')$$,
                       'row-level security', 'C03-3a (CP-175, AT-18 b) Nadie se da de alta en una liga con un insert directo');
select tests.lanza_con($$insert into profiles (id, birth_date, first_name, last_name) values ('00000000-0000-0000-0000-000000000085', '1990-01-01', 'Suplantado', 'C03')$$,
                       'row-level security', 'C03-3b (CP-175) Nadie crea el perfil de otra cuenta');

-- ── C03-4 · Invariantes del perfil (CA-2, CA-5, CA-8) ───────────────────────────
select tests.al_confirmar(array[$$select * from public.crear_perfil('Atacante', 'C03', '1990-01-01', '{jugador}')$$], 'foto_obligatoria',
                          'C03-4a (CP-175) La RPC no crea un perfil Jugador sin foto');
select tests.al_confirmar(array[$$insert into profiles (id, birth_date, first_name, last_name) values ('00000000-0000-0000-0000-000000000084', '1990-01-01', 'Atacante', 'C03')$$,
                                $$insert into profile_types values ('00000000-0000-0000-0000-000000000084', 'jugador')$$], 'foto_obligatoria',
                          'C03-4a (CP-175) Un insert directo tampoco crea un perfil Jugador sin foto');
select tests.al_confirmar(array[$$select * from public.crear_perfil('Atacante', 'C03', '1990-01-01', '{jugador}', '00000000-0000-0000-0000-000000000084/fc000000-0000-0000-0000-000000000084.jpg')$$],
                          'foto_invalida', 'C03-4b (CP-175) La RPC no acepta una foto que no existe en el bucket');
select tests.al_confirmar(array[$$select * from public.crear_perfil('Atacante', 'C03', '1990-01-01', '{jugador}', '00000000-0000-0000-0000-000000000085/fa000000-0000-0000-0000-000000000085.jpg')$$],
                          'foto_invalida', 'C03-4c (CP-175) La RPC no acepta la foto (existente) de la carpeta de otro usuario');
select tests.al_confirmar(array[$$select * from public.crear_perfil('Atacante', 'C03', '1990-01-01', '{}')$$], 'sin_tipos',
                          'C03-4d (CP-175) La RPC no crea un perfil sin tipos');
select tests.al_confirmar(array[$$select * from public.crear_perfil('Atacante', 'C03', '1990-01-01', '{fan,NULL}')$$], 'sin_tipos',
                          'C03-4d (CP-175) La RPC no acepta un tipo nulo');
select tests.al_confirmar(array[$$insert into profiles (id, birth_date, first_name, last_name) values ('00000000-0000-0000-0000-000000000084', '1990-01-01', 'Atacante', 'C03')$$], 'sin_tipos',
                          'C03-4d (CP-175) Un insert directo sin tipos no se confirma');
select tests.lanza_con($$select * from public.crear_perfil(repeat('a', 51), 'C03', '1990-01-01', '{fan}')$$, 'profiles_first_name_valido',
                       'C03-4g (CP-175) Nombre de 51 caracteres se niega');
select tests.lanza_con($$select * from public.crear_perfil('Atacante', repeat('🏉', 51), '1990-01-01', '{fan}')$$, 'profiles_last_name_valido',
                       'C03-4g (CP-175) Apellidos de 51 puntos de código se niegan');
select tests.lanza_con($$select * from public.crear_perfil('   ', 'C03', '1990-01-01', '{fan}')$$, 'profiles_first_name_valido',
                       'C03-4g (CP-175) Nombre vacío (solo espacios) se niega');
select tests.lanza_con($$insert into profiles (id, birth_date, first_name, last_name) values ('00000000-0000-0000-0000-000000000084', '1990-01-01', ' Atacante', 'C03')$$, 'profiles_first_name_valido',
                       'C03-4g (CP-175) Un insert directo con espacios al borde se niega (P-7)');
select tests.lanza_con($$insert into profiles (id, birth_date, first_name, last_name, photo_path) values ('00000000-0000-0000-0000-000000000084', '1990-01-01', 'Atacante', 'C03', 'https://ejemplo.mx/foto.jpg')$$,
                       'profiles_photo_path_valido', 'C03-4h (CP-175) photo_path no acepta una URL, solo «<uid>/<uuid>.jpg»');
select tests.ok((select count(*) from profiles where id = '00000000-0000-0000-0000-000000000084') = 0,
                'C03-4 (CP-175) Ningún intento dejó un perfil a medias (CA-8)');

-- ── C03-5 · Fotos: carpeta propia, nombre fijo, sin perfil ──────────────────────
select tests.lanza_con($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000085/fd000000-0000-0000-0000-000000000084.jpg')$$,
                       'row-level security', 'C03-5a (CP-175) Nadie sube a la carpeta de otro usuario');
select tests.lanza_con($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000084/../00000000-0000-0000-0000-000000000085/fd000000-0000-0000-0000-000000000084.jpg')$$,
                       'row-level security', 'C03-5b (CP-175) Nombre con ../ se niega');
select tests.lanza_con($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000084/fd000000-0000-0000-0000-000000000084.png')$$,
                       'row-level security', 'C03-5b (CP-175) Nombre .png se niega');
select tests.lanza_con($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000084/foto.jpg')$$,
                       'row-level security', 'C03-5b (CP-175) Nombre sin uuid se niega');
select tests.lanza_con($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000084/x/fd000000-0000-0000-0000-000000000084.jpg')$$,
                       'row-level security', 'C03-5b (CP-175) Subcarpetas se niegan');
select tests.ok(tests.filas($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000084/fe000000-0000-0000-0000-000000000084.jpg')$$) = 1,
                'C03-P3 (CP-175) Sin perfil, el usuario sube a su carpeta con «<uid>/<uuid>.jpg»');
select tests.ok((select count(*) from storage.objects where name = '00000000-0000-0000-0000-000000000084/fe000000-0000-0000-0000-000000000084.jpg') = 1,
                'C03-P3 (CP-175) El dueño ve su foto antes de tener perfil');
select tests.ok(tests.filas($$delete from storage.objects where name = '00000000-0000-0000-0000-000000000085/fa000000-0000-0000-0000-000000000085.jpg'$$) <= 0,
                'C03-5e (CP-175) Nadie borra la foto de otro (0 filas)');
select tests.ok((select count(*) from storage.objects where bucket_id = 'avatars' and name like '00000000-0000-0000-0000-000000000085/%') = 0,
                'C03-5e (CP-175) Tampoco la ve');

-- ── Controles positivos y CP-014 en el servidor ─────────────────────────────────
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000081', 'email');
select tests.ok(tests.filas($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000081/fa000000-0000-0000-0000-000000000081.jpg')$$) = 1
                and tests.filas($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000081/fb000000-0000-0000-0000-000000000081.jpg')$$) = 1,
                'C03-P2 (preparación) 81 sube dos fotos (la segunda queda huérfana)');
select tests.ok((select creado and id = '00000000-0000-0000-0000-000000000081' and first_name = 'Daniela' and last_name = 'Pérez López'
                        and photo_path = '00000000-0000-0000-0000-000000000081/fa000000-0000-0000-0000-000000000081.jpg' and tipos = '{jugador,padre}'
                 from public.crear_perfil('  Daniela ', 'Pérez López ', '1990-01-01', '{jugador,padre}', '00000000-0000-0000-0000-000000000081/fa000000-0000-0000-0000-000000000081.jpg')),
                'C03-P2/P5 (CP-014) La RPC crea el perfil Jugador + Padre con foto, recorta el nombre y devuelve los tipos');
select tests.ok(tests.confirma(array[]::text[]) and (select count(*) from profile_types where profile_id = '00000000-0000-0000-0000-000000000081') = 2,
                'C03-P2 (CP-014) El perfil cumple las invariantes al confirmar y tiene sus dos tipos');
select tests.ok((select count(*) from storage.objects where name = '00000000-0000-0000-0000-000000000081/fa000000-0000-0000-0000-000000000081.jpg') = 1,
                'C03-P3 (CP-175) El dueño ve su foto después de crear el perfil');
select tests.lanza_con($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000081/fc000000-0000-0000-0000-000000000081.jpg')$$,
                       'row-level security', 'C03-5c (CP-175, D-9) Con perfil ya no se suben fotos (cambiarla es editar el perfil)');
select tests.ok(tests.filas($$delete from storage.objects where name = '00000000-0000-0000-0000-000000000081/fa000000-0000-0000-0000-000000000081.jpg'$$) = 0
                and (select count(*) from storage.objects where name = '00000000-0000-0000-0000-000000000081/fa000000-0000-0000-0000-000000000081.jpg') = 1,
                'C03-5d (CP-175) El dueño no borra la foto que usa su perfil (0 filas)');
select tests.ok(tests.filas($$delete from storage.objects where name = '00000000-0000-0000-0000-000000000081/fb000000-0000-0000-0000-000000000081.jpg'$$) = 1,
                'C03-P6 (CP-175, R-2) El dueño sí borra una foto huérfana de su carpeta');
select tests.ok(tests.filas($$update storage.objects set name = '00000000-0000-0000-0000-000000000081/fd000000-0000-0000-0000-000000000081.jpg' where name = '00000000-0000-0000-0000-000000000081/fa000000-0000-0000-0000-000000000081.jpg'$$) <= 0,
                'C03-5f (CP-175) Nadie actualiza un objeto de avatars (0 filas o error)');
select tests.al_confirmar(array[$$update profiles set photo_path = null where id = '00000000-0000-0000-0000-000000000081'$$], 'foto_obligatoria',
                          'C03-4f (CP-175) Con Jugador, quitar la foto falla al confirmar');
select tests.al_confirmar(array[$$update profiles set photo_path = '00000000-0000-0000-0000-000000000085/fa000000-0000-0000-0000-000000000085.jpg' where id = '00000000-0000-0000-0000-000000000081'$$], 'foto_invalida',
                          'C03-4f (CP-175) Con un update, tampoco se apunta a la foto de otro usuario');

-- ── C03-6 · Dos dispositivos (CP-174c) ──────────────────────────────────────────
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000080', 'google');
select tests.ok((select creado and first_name = 'Luis' and photo_path is null and tipos = '{fan}'
                 from public.crear_perfil('Luis', 'Gómez', '1990-01-01', '{fan}')),
                'C03-P1 (CP-175) El dueño crea su perfil Fan sin foto');
select tests.ok((select not creado and first_name = 'Luis' and last_name = 'Gómez' and tipos = '{fan}'
                 from public.crear_perfil('Otro', 'Nombre', '1990-01-01', '{jugador}')),
                'C03-6a (CP-174c) La segunda llamada devuelve creado = false con los datos de la primera');
select tests.ok((select count(*) from profiles where id = '00000000-0000-0000-0000-000000000080') = 1
                and (select count(*) from profile_types where profile_id = '00000000-0000-0000-0000-000000000080') = 1
                and tests.confirma(array[]::text[]),
                'C03-6a (CP-174c) Queda una sola fila y la segunda llamada no cambió nada');
select tests.al_confirmar(array[$$delete from profile_types where profile_id = '00000000-0000-0000-0000-000000000080'$$], 'sin_tipos',
                          'C03-4e (CP-175, CA-2) Borrar el último tipo propio falla al confirmar');
select tests.ok(tests.confirma(array[$$insert into profile_types values ('00000000-0000-0000-0000-000000000080', 'jugador')$$]) = false,
                'C03-4e (CP-175, CA-5) Agregar Jugador sin foto falla al confirmar (D-9: cambiar a un tipo no Fan exige foto)');
reset role;

-- C03-P4 · service_role asigna la liga (en Supabase tiene todos los privilegios; el stub local no, se le dan aquí).
grant select, update on public.profiles to service_role;
set role service_role;
update profiles set community_id = 'c0000000-0000-0000-0000-000000000008' where id = '00000000-0000-0000-0000-000000000080';
reset role;
select tests.ok((select community_id from profiles where id = '00000000-0000-0000-0000-000000000080') = 'c0000000-0000-0000-0000-000000000008' and tests.confirma(array[]::text[]),
                'C03-P4 (CP-175) service_role sí asigna la liga');

-- ── C03-7 a C03-9 · Quién ve el perfil, los tipos y la foto (CA-6, P-8) ──────────
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000087');
select tests.ok((select count(*) from profiles where id = '00000000-0000-0000-0000-000000000086') = 0
                and (select count(*) from profile_types where profile_id = '00000000-0000-0000-0000-000000000086') = 0
                and (select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000086/%') = 0,
                'C03-7 (CP-175) Un aficionado sin liga no ve el perfil, los tipos ni la foto de otro aficionado sin liga');
select tests.como('00000000-0000-0000-0000-000000000089');
select tests.ok((select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000088/%') = 0,
                'C03-8 (CP-175) Un adulto de la liga B no ve la foto de un adulto de la liga A');
select tests.como('00000000-0000-0000-0000-000000000090');
select tests.ok((select count(*) from storage.objects where name = '00000000-0000-0000-0000-000000000088/fa000000-0000-0000-0000-000000000088.jpg') = 1,
                'C03-P7 (CP-175) Un adulto de la liga A sí ve la foto de otro adulto de su liga (control positivo)');
select tests.ok((select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000091/%') = 0
                and (select count(*) from profiles where id = '00000000-0000-0000-0000-000000000091') = 0,
                'C03-9 (CP-175, AT-01) Un adulto no ve el perfil ni la foto de un menor ajeno de su liga');
-- H-5 (§6 ronda 1): la matriz de §3.3 para «otro autenticado, misma liga» (90 ve a 88, pero no lo cambia).
select tests.ok(tests.filas($$delete from profile_types where profile_id = '00000000-0000-0000-0000-000000000088'$$) <= 0
                and (select count(*) from profile_types where profile_id = '00000000-0000-0000-0000-000000000088') = 1,
                'C03-13a (CP-175, H-5 i) Un adulto de la misma liga no borra los tipos de otro perfil (0 filas)');
select tests.ok(tests.filas($$update profiles set first_name = 'Cambiado', photo_path = null where id = '00000000-0000-0000-0000-000000000088'$$) <= 0
                and (select first_name from profiles where id = '00000000-0000-0000-0000-000000000088') = 'Adulto',
                'C03-13b (CP-175, H-5 ii) Un adulto de la misma liga no edita el perfil de otro (0 filas)');
-- AUD-S1 a S3: la configuración del bucket (privado, solo JPEG, 5 MB) no la cambia un usuario con sesión.
select tests.ok(tests.filas($$update storage.buckets set public = true, allowed_mime_types = null, file_size_limit = null where id = 'avatars'$$) <= 0,
                'C03-13c (CP-175, H-5 iii, AUD-S1) Un autenticado no cambia la configuración del bucket avatars (0 filas o error)');
select tests.ok(tests.filas($$insert into storage.buckets (id, name, public) values ('c03-intruso', 'c03-intruso', true)$$) <= 0,
                'C03-13c (CP-175, H-5 iii, AUD-S2) Un autenticado no crea buckets (0 filas o error)');
select tests.ok(tests.filas($$delete from storage.buckets where id = 'avatars'$$) <= 0,
                'C03-13c (CP-175, H-5 iii, AUD-S3) Un autenticado no borra el bucket avatars (0 filas o error)');

-- ── C03-10 · D-1: declararse médico o árbitro no da permisos (CP-176) ───────────
select tests.como('00000000-0000-0000-0000-000000000092');
select tests.ok(tests.confirma(array[$$insert into profile_types values ('00000000-0000-0000-0000-000000000092', 'medico'), ('00000000-0000-0000-0000-000000000092', 'arbitro')$$]),
                'C03-10 (CP-176, CA-3) Cualquiera se marca Médico y Árbitro él mismo');
select tests.ok((select count(*) from medical_records) = 0
                and (select count(*) from match_reports where kind = 'medical') = 0,
                'C03-10a (CP-176) Declararse médico no da acceso a medical_records ni a reportes medical');
select tests.lanza($$select sync_match_events('[{"id":"f0000000-0000-0000-0000-000000000092","match_id":"e0000000-0000-0000-0000-000000000001","type":"ensayo","team_side":"local","minute":1,"client_ts":"2026-11-17T10:00:00Z","device_seq":1}]')$$,
                   'C03-10b (CP-176) Declararse árbitro no deja registrar eventos de un partido');
select tests.como('00000000-0000-0000-0000-000000000005');
select tests.ok((select count(*) from medical_records where player_id = '00000000-0000-0000-0000-000000000006') >= 1
                and (select count(*) from match_reports where kind = 'medical') >= 1,
                'C03-10c (CP-176) El médico con membresía aprobada sigue leyendo el registro de su jugador y los reportes medical');
select tests.como('00000000-0000-0000-0000-000000000084');
select tests.lanza_con($$insert into profile_types values ('00000000-0000-0000-0000-000000000086', 'medico')$$, 'row-level security',
                       'C03-10d (CP-176) Nadie le pone tipos a otro perfil');
reset role;

-- ── C03-11 · H-1 (§6 ronda 1): nadie se vuelve médico sin un admin de la liga (CP-176e) ──
-- Usa la semilla de 10_: 04 entrenador aprobado de Lobos (liga …c1), 02 Director de esa liga, 06 jugador adulto y 07
-- menor de Lobos (con registro médico), 09 fan de la liga. 93 es un manager aprobado de Lobos. Se revierte al final.
savepoint h1;
insert into auth.users (id) values ('00000000-0000-0000-0000-000000000093');
insert into profiles (id, community_id, first_name, last_name, birth_date) values
  ('00000000-0000-0000-0000-000000000093', 'c0000000-0000-0000-0000-000000000001', 'Manager', 'Lobos', date '1985-01-01');
insert into profile_types values ('00000000-0000-0000-0000-000000000093', 'fan');
insert into team_memberships (team_id, profile_id, role, status) values
  ('a0000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000093', 'manager', 'aprobada');
set role authenticated;
-- La reproducción completa de H-1: el entrenador 04 se pide «medico» y se la aprueba él mismo.
select tests.como('00000000-0000-0000-0000-000000000004');
select tests.ok(tests.filas($$insert into team_memberships (team_id, profile_id, role, status) values ('a0000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000004', 'medico', 'pendiente')$$) = 1,
                'C03-11 (preparación) El entrenador 04 pide la membresía medico (la solicitud pendiente sí se permite)');
select tests.ok(tests.filas($$update team_memberships set status = 'aprobada', resolved_by = '00000000-0000-0000-0000-000000000004' where profile_id = '00000000-0000-0000-0000-000000000004' and role = 'medico'$$) <= 0,
                'C03-11a (CP-176e, H-1) El entrenador no se aprueba a sí mismo la membresía medico (0 filas o error)');
select tests.ok((select count(*) from medical_records) = 0,
                'C03-11a (CP-176e, H-1) Por eso no lee ningún medical_record (tampoco el del menor 07)');
select tests.ok((select count(*) from match_reports where kind = 'medical') = 0,
                'C03-11a (CP-176e, H-1) Ni el reporte medical');
select tests.lanza_con($$insert into medical_records (player_id, medic_id, fitness_status) values ('00000000-0000-0000-0000-000000000007', '00000000-0000-0000-0000-000000000004', 'apto')$$,
                       'row-level security', 'C03-11a (CP-176e, H-1) Ni escribe un medical_record del menor 07');
select tests.ok(tests.filas($$insert into team_memberships (team_id, profile_id, role, status) values ('a0000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000004', 'manager', 'pendiente')$$) = 1
                and tests.filas($$update team_memberships set status = 'aprobada', resolved_by = '00000000-0000-0000-0000-000000000004' where profile_id = '00000000-0000-0000-0000-000000000004' and role = 'manager'$$) <= 0,
                'C03-11b (H-1 a) Nadie resuelve su propia solicitud de afiliación, tampoco de otro rol (0 filas o error)');
-- (b) Otro staff del equipo tampoco aprueba la membresía medico: solo un admin de la liga.
select tests.como('00000000-0000-0000-0000-000000000093');
select tests.ok(tests.filas($$update team_memberships set status = 'aprobada', resolved_by = '00000000-0000-0000-0000-000000000093' where profile_id = '00000000-0000-0000-0000-000000000004' and role = 'medico'$$) <= 0,
                'C03-11c (CP-176e, H-1 b) Otro staff del equipo (manager 93) no aprueba la membresía medico de 04 (0 filas o error)');
-- (b) El staff no cambia el rol de una afiliación ya aprobada.
select tests.como('00000000-0000-0000-0000-000000000004');
select tests.ok(tests.filas($$update team_memberships set role = 'medico', resolved_by = '00000000-0000-0000-0000-000000000004' where profile_id = '00000000-0000-0000-0000-000000000006' and role = 'jugador'$$) <= 0
                and (select count(*) from team_memberships where profile_id = '00000000-0000-0000-0000-000000000006' and role = 'jugador' and status = 'aprobada') = 1,
                'C03-11d (CP-176e, H-1 b) El staff no cambia a medico el rol de una afiliación aprobada (0 filas o error)');
select tests.ok(tests.filas($$update team_memberships set role = 'entrenador', resolved_by = '00000000-0000-0000-0000-000000000004' where profile_id = '00000000-0000-0000-0000-000000000006' and role = 'jugador'$$) <= 0,
                'C03-11d (H-1 b) El staff tampoco cambia el rol de una afiliación aprobada a otro rol de staff (0 filas o error)');
-- Controles positivos: el staff sigue resolviendo las solicitudes ajenas que no son de médico, y el admin de la liga
-- aprueba la de médico; entonces sí hay acceso a los datos médicos del equipo.
select tests.como('00000000-0000-0000-0000-000000000009');
select tests.ok(tests.filas($$insert into team_memberships (team_id, profile_id, role, status) values ('a0000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000009', 'jugador', 'pendiente')$$) = 1,
                'C03-11e (preparación) El fan 09 pide entrar a Lobos como jugador');
select tests.como('00000000-0000-0000-0000-000000000004');
select tests.ok(tests.filas($$update team_memberships set status = 'aprobada', resolved_by = '00000000-0000-0000-0000-000000000004' where profile_id = '00000000-0000-0000-0000-000000000009' and role = 'jugador'$$) = 1,
                'C03-11e (control positivo) El entrenador sí aprueba la solicitud de jugador de otro');
select tests.como('00000000-0000-0000-0000-000000000002');
select tests.ok(tests.filas($$update team_memberships set status = 'aprobada', resolved_by = '00000000-0000-0000-0000-000000000002' where profile_id = '00000000-0000-0000-0000-000000000004' and role = 'medico'$$) = 1,
                'C03-11f (CP-176e, control positivo) El Director de la liga del equipo aprueba la membresía medico de 04');
select tests.como('00000000-0000-0000-0000-000000000004');
select tests.ok((select count(*) from medical_records where player_id = '00000000-0000-0000-0000-000000000007') >= 1
                and tests.filas($$insert into medical_records (player_id, medic_id, fitness_status) values ('00000000-0000-0000-0000-000000000007', '00000000-0000-0000-0000-000000000004', 'apto')$$) = 1,
                'C03-11f (CP-176e, control positivo) Aprobado por el admin de la liga, 04 sí lee y registra datos médicos de su equipo');
reset role;
rollback to savepoint h1;

-- ── C03-14 · H-6 (§6 ronda 2): la liga de un equipo no se cambia desde la app (AT-23) ──
-- Principio del PO (domain-model.md §1): las columnas que definen permisos son inmutables desde la app.
-- V6: el entrenador 04 pide `medico`, muda Lobos a la liga c2, el Director de c2 (10, cómplice) se la aprueba y 04
-- devuelve Lobos a c1. Se revierte al final.
savepoint h6;
insert into admin_roles (profile_id, community_id, role) values
  ('00000000-0000-0000-0000-000000000010', 'c0000000-0000-0000-0000-000000000002', 'director');
set role authenticated;
select tests.como('00000000-0000-0000-0000-000000000004');
select tests.ok(tests.filas($$insert into team_memberships (team_id, profile_id, role, status) values ('a0000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000004', 'medico', 'pendiente')$$) = 1,
                'C03-14 (preparación) El entrenador 04 pide la membresía medico');
select tests.lanza_con($$update teams set community_id = 'c0000000-0000-0000-0000-000000000002' where id = 'a0000000-0000-0000-0000-000000000001'$$,
                       'liga de un equipo no se cambia', 'C03-14a (H-6, V6a, AT-23) El staff no cambia la liga de su equipo');
select tests.como('00000000-0000-0000-0000-000000000010');
select tests.ok(tests.filas($$update team_memberships set status = 'aprobada', resolved_by = '00000000-0000-0000-0000-000000000010' where profile_id = '00000000-0000-0000-0000-000000000004' and role = 'medico'$$) <= 0,
                'C03-14b (H-6, V6b) Un admin de otra liga no aprueba la membresía medico de Lobos (0 filas o error)');
select tests.como('00000000-0000-0000-0000-000000000004');
select tests.filas($$update teams set community_id = 'c0000000-0000-0000-0000-000000000001' where id = 'a0000000-0000-0000-0000-000000000001'$$);
select tests.ok((select community_id from teams where id = 'a0000000-0000-0000-0000-000000000001') = 'c0000000-0000-0000-0000-000000000001'
                and (select status from team_memberships where profile_id = '00000000-0000-0000-0000-000000000004' and role = 'medico') = 'pendiente',
                'C03-14c (H-6, V6c) Lobos sigue en su liga y la membresía medico de 04 sigue pendiente');
select tests.ok((select count(*) from medical_records where player_id = '00000000-0000-0000-0000-000000000007') = 0,
                'C03-14d (H-6, V6d) El entrenador 04 no lee el registro médico del menor 07');
select tests.ok(tests.filas($$update teams set name = 'Lobos QRO' where id = 'a0000000-0000-0000-0000-000000000001'$$) = 1,
                'C03-14e (H-6, control positivo) El staff sigue editando los demás datos de su equipo');
reset role;
-- service_role (soporte) sí cambia la liga (en Supabase tiene todos los privilegios; el stub local no, se le dan aquí).
grant select, update on public.teams to service_role;
set role service_role;
select tests.ok(tests.filas($$update teams set community_id = 'c0000000-0000-0000-0000-000000000002' where id = 'a0000000-0000-0000-0000-000000000001'$$) = 1,
                'C03-14f (H-6, control positivo) service_role sí cambia la liga de un equipo');
reset role;
rollback to savepoint h6;

-- ── C03-15 · H-7 (§6 ronda 2): una resolución solo cambia status y resolved_by (AT-23) ──
-- La persona, el equipo y el rol de una afiliación no cambian desde la app, en ningún estado. 12 es un menor de la liga
-- c1 que no está en Lobos (con un registro médico de otro médico); 13 es una doctora que pide entrar a Lobos; 93 es un
-- manager aprobado de Lobos. Se revierte al final.
savepoint h7;
insert into auth.users (id) values ('00000000-0000-0000-0000-000000000012'), ('00000000-0000-0000-0000-000000000013'),
                                   ('00000000-0000-0000-0000-000000000093');
insert into profiles (id, community_id, first_name, last_name, birth_date) values
  ('00000000-0000-0000-0000-000000000012', 'c0000000-0000-0000-0000-000000000001', 'Menor', 'Ajeno', current_date - interval '12 years'),
  ('00000000-0000-0000-0000-000000000013', 'c0000000-0000-0000-0000-000000000001', 'Doctora', 'Real', date '1980-01-01'),
  ('00000000-0000-0000-0000-000000000093', 'c0000000-0000-0000-0000-000000000001', 'Manager', 'Lobos', date '1985-01-01');
insert into profile_types values ('00000000-0000-0000-0000-000000000012', 'fan'), ('00000000-0000-0000-0000-000000000013', 'fan'),
                                 ('00000000-0000-0000-0000-000000000093', 'fan');
insert into team_memberships (team_id, profile_id, role, status) values
  ('a0000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000093', 'manager', 'aprobada');
insert into medical_records (player_id, medic_id, fitness_status, injury) values
  ('00000000-0000-0000-0000-000000000012', '00000000-0000-0000-0000-000000000001', 'no_apto', 'Conmoción');
set role authenticated;
-- V7: el entrenador 04 reasigna la afiliación de jugador de 06 al menor ajeno 12.
select tests.como('00000000-0000-0000-0000-000000000004');
select tests.lanza_con($$update team_memberships set profile_id = '00000000-0000-0000-0000-000000000012', resolved_by = '00000000-0000-0000-0000-000000000004' where profile_id = '00000000-0000-0000-0000-000000000006' and role = 'jugador'$$,
                       'no cambia de equipo, persona ni rol', 'C03-15a (H-7, V7, AT-23) El staff no reasigna una afiliación aprobada a un menor ajeno');
select tests.ok((select count(*) from profiles where id = '00000000-0000-0000-0000-000000000012') = 0,
                'C03-15a (H-7, V7, AT-01) Por eso el entrenador 04 sigue sin ver al menor ajeno 12');
select tests.como('00000000-0000-0000-0000-000000000005');
select tests.ok((select count(*) from medical_records where player_id = '00000000-0000-0000-0000-000000000012') = 0,
                'C03-15a (H-7, V7, RNF-04) Ni el médico 05 de Lobos lee el registro médico del menor ajeno 12');
-- V8 (el cambiazo): la doctora 13 pide medico; el manager 93 pone a 04 como titular; el Director 02 aprueba la fila.
select tests.como('00000000-0000-0000-0000-000000000013');
select tests.ok(tests.filas($$insert into team_memberships (team_id, profile_id, role, status) values ('a0000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000013', 'medico', 'pendiente')$$) = 1,
                'C03-15b (preparación) La doctora 13 pide la membresía medico de Lobos');
select tests.como('00000000-0000-0000-0000-000000000093');
select tests.lanza_con($$update team_memberships set profile_id = '00000000-0000-0000-0000-000000000004', resolved_by = '00000000-0000-0000-0000-000000000093' where profile_id = '00000000-0000-0000-0000-000000000013' and role = 'medico'$$,
                       'no cambia de equipo, persona ni rol', 'C03-15b (H-7, V8) El manager 93 no cambia el titular de una solicitud pendiente');
select tests.como('00000000-0000-0000-0000-000000000002');
select tests.ok(tests.filas($$update team_memberships set status = 'aprobada', resolved_by = '00000000-0000-0000-0000-000000000002' where team_id = 'a0000000-0000-0000-0000-000000000001' and role = 'medico' and status = 'pendiente'$$) = 1,
                'C03-15c (H-7, control positivo) El Director aprueba la solicitud pendiente de médico: solo cambia status y resolved_by');
select tests.como('00000000-0000-0000-0000-000000000004');
select tests.ok((select count(*) from medical_records where player_id = '00000000-0000-0000-0000-000000000007') = 0,
                'C03-15b (H-7, V8) Tras esa aprobación, el entrenador 04 no lee el registro médico del menor 07');
select tests.como('00000000-0000-0000-0000-000000000013');
select tests.ok((select count(*) from medical_records where player_id = '00000000-0000-0000-0000-000000000007') >= 1,
                'C03-15c (H-7, control positivo) La aprobada es la doctora 13: ella sí lee el registro de su jugador 07');
-- V9: el admin de la liga (02) lleva la membresía medico aprobada de 05 a otro equipo de su liga o a otra persona.
select tests.como('00000000-0000-0000-0000-000000000002');
select tests.lanza_con($$update team_memberships set team_id = 'a0000000-0000-0000-0000-000000000002', resolved_by = '00000000-0000-0000-0000-000000000002' where profile_id = '00000000-0000-0000-0000-000000000005' and role = 'medico'$$,
                       'no cambia de equipo, persona ni rol', 'C03-15d (H-7, V9) El admin de la liga no lleva una membresía medico aprobada a otro equipo');
select tests.lanza_con($$update team_memberships set profile_id = '00000000-0000-0000-0000-000000000006', resolved_by = '00000000-0000-0000-0000-000000000002' where profile_id = '00000000-0000-0000-0000-000000000005' and role = 'medico'$$,
                       'no cambia de equipo, persona ni rol', 'C03-15d (H-7, V9) El admin de la liga no reasigna una membresía medico aprobada a otra persona');
-- El rol tampoco cambia en una solicitud pendiente (antes solo se cubría la aprobada).
select tests.como('00000000-0000-0000-0000-000000000009');
select tests.ok(tests.filas($$insert into team_memberships (team_id, profile_id, role, status) values ('a0000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000009', 'jugador', 'pendiente')$$) = 1,
                'C03-15e (preparación) El fan 09 pide entrar a Lobos como jugador');
select tests.como('00000000-0000-0000-0000-000000000004');
select tests.lanza_con($$update team_memberships set role = 'entrenador', status = 'aprobada', resolved_by = '00000000-0000-0000-0000-000000000004' where profile_id = '00000000-0000-0000-0000-000000000009' and role = 'jugador'$$,
                       'no cambia de equipo, persona ni rol', 'C03-15e (H-7) El staff no cambia el rol de una solicitud pendiente al aprobarla');
reset role;
-- service_role (soporte) sí corrige una afiliación (en Supabase tiene todos los privilegios; el stub local no).
grant select, update on public.team_memberships to service_role;
set role service_role;
select tests.ok(tests.filas($$update team_memberships set team_id = 'a0000000-0000-0000-0000-000000000002', role = 'manager' where profile_id = '00000000-0000-0000-0000-000000000093'$$) = 1,
                'C03-15f (H-7, control positivo) service_role sí cambia el equipo y el rol de una afiliación');
reset role;
rollback to savepoint h7;

-- ── C03-12 · H-2 (§6 ronda 1): cupo de fotos y aviso vigente para subir (AUD-S6, AT-22) ──
-- 94 acepta el aviso y no tiene perfil; 95 no acepta el aviso. Se revierte al final.
savepoint h2;
insert into auth.users (id) values ('00000000-0000-0000-0000-000000000094'), ('00000000-0000-0000-0000-000000000095');
set role authenticated;
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000094', 'email');
select public.aceptar_aviso_de_privacidad('v0-borrador', '{}');
select tests.ok((select count(*) from generate_series(1, 20) g
                 where tests.filas(format($f$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000094/%s.jpg')$f$, gen_random_uuid())) = 1) = 3,
                'C03-12a (AUD-S6, H-2) Sin perfil, un usuario sube como máximo 3 fotos a su carpeta (de 20 intentos, 3)');
-- En otra sentencia: la de arriba lee con la instantánea de antes de sus propios insert.
select tests.ok((select count(*) from storage.objects where name like '00000000-0000-0000-0000-000000000094/%') = 3,
                'C03-12a (AUD-S6, H-2) En su carpeta quedan 3 objetos');
select tests.ok(tests.filas($$delete from storage.objects where name = (select min(name) from storage.objects where name like '00000000-0000-0000-0000-000000000094/%')$$) = 1
                and tests.filas($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000094/fa000000-0000-0000-0000-000000000094.jpg')$$) = 1,
                'C03-12b (H-2, control positivo) Si borra una foto huérfana, vuelve a tener cupo');
select tests.como_con_proveedor('00000000-0000-0000-0000-000000000095', 'email');
select tests.lanza_con($$insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000095/fa000000-0000-0000-0000-000000000095.jpg')$$,
                       'row-level security', 'C03-12c (H-2) Sin el aviso vigente no se sube ninguna foto');
reset role;
rollback to savepoint h2;

-- ── Propiedades de las funciones, triggers y políticas nuevas ───────────────────
select tests.ok((select not p.prosecdef and 'search_path=public, pg_temp' = any(p.proconfig)
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'public' and p.proname = 'crear_perfil'),
                'C03-S1 crear_perfil es security invoker y fija search_path = public, pg_temp');
select tests.ok((select p.prosecdef and 'search_path=public, pg_temp' = any(p.proconfig)
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'privado' and p.proname = 'validar_perfil'),
                'C03-S2 validar_perfil es security definer en privado con search_path = public, pg_temp');
select tests.ok((select not p.prosecdef and p.provolatile = 'i' and 'search_path=public, pg_temp' = any(p.proconfig)
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'privado' and p.proname = 'uuid_o_nulo'),
                'C03-S3 uuid_o_nulo es immutable, no definer y fija search_path');
select tests.ok(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                            where ((n.nspname = 'public' and p.proname = 'crear_perfil')
                                   or (n.nspname = 'privado' and p.proname in ('validar_perfil', 'uuid_o_nulo', 'es_medico',
                                       'rol_de_afiliacion_inmutable', 'liga_del_equipo_inmutable', 'cupo_de_avatars_disponible', 'foto_borrable')))
                              and p.prosrc ~* '\mexecute\M|format\s*\('),
                'C03-S4 Ninguna función nueva o recreada arma SQL dinámico (execute / format)');
select tests.ok((select p.prosrc !~* 'profile_types' and p.prosrc ~* 'team_memberships'
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'privado' and p.proname = 'es_medico'),
                'C03-S5 (D-1) es_medico ya no lee profile_types: sale de la membresía');
select tests.ok(not has_function_privilege('anon', 'public.crear_perfil(text, text, date, public.tipo_perfil[], text)', 'EXECUTE')
                and has_function_privilege('authenticated', 'public.crear_perfil(text, text, date, public.tipo_perfil[], text)', 'EXECUTE')
                and not has_function_privilege('anon', 'privado.validar_perfil()', 'EXECUTE')
                and not has_function_privilege('anon', 'privado.uuid_o_nulo(text)', 'EXECUTE')
                and not has_function_privilege('anon', 'privado.es_medico()', 'EXECUTE'),
                'C03-S6 Privilegios: anon no ejecuta las funciones nuevas; authenticated sí la RPC');
select tests.ok((select count(*) from pg_trigger t join pg_class c on c.oid = t.tgrelid
                 where not t.tgisinternal and t.tgenabled = 'O' and t.tgdeferrable and t.tginitdeferred
                   and ((c.relname = 'profiles' and t.tgname = 'perfil_valido')
                        or (c.relname = 'profile_types' and t.tgname = 'tipos_validos'))) = 2,
                'C03-S7 Los dos triggers de las invariantes existen, están habilitados y son diferidos');
select tests.ok((select count(*) from pg_policies where schemaname = 'storage' and tablename = 'objects'
                 and policyname in ('avatars_lectura', 'avatars_alta', 'avatars_baja') and roles = '{authenticated}') = 3
                and not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects'
                                and (cmd in ('UPDATE', 'ALL') or 'anon' = any(roles) or 'public' = any(roles))),
                'C03-S8 avatars tiene solo lectura, alta y baja para authenticated; nada de update ni para anon');
select tests.ok(privado.uuid_o_nulo('../x') is null and privado.uuid_o_nulo('00000000-0000-0000-0000-000000000080') = '00000000-0000-0000-0000-000000000080',
                'C03-S9 uuid_o_nulo no lanza con una carpeta que no es uuid');
-- H-4 y H-9 (§6 ronda 2): la carrera entre comprobar la foto y el commit necesita dos sesiones; el runner usa una sola
-- (el resultado con dos sesiones está en C-03 §8), así que se fija la forma: validar_perfil y avatars_baja toman el mismo
-- candado de aviso por perfil y comprueban después de tomarlo (en una función volatile, con una instantánea nueva).
select tests.ok((select p.prosrc ~* 'pg_advisory_xact_lock\s*\(\s*hashtextextended\s*\(\s*''perfil:''\s*\|\|\s*v_id::text'
                        and p.prosrc !~* 'for\s+key\s+share'
                        and position('pg_advisory_xact_lock' in p.prosrc) < position('from storage.objects' in p.prosrc)
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'privado' and p.proname = 'validar_perfil')
                and (select p.prosecdef and p.provolatile = 'v' and 'search_path=public, pg_temp' = any(p.proconfig)
                            and p.prosrc ~* 'pg_advisory_xact_lock\s*\(\s*hashtextextended\s*\(\s*''perfil:''\s*\|\|\s*auth\.uid\(\)::text'
                            and position('pg_advisory_xact_lock' in p.prosrc) < position('photo_path' in p.prosrc)
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                     where n.nspname = 'privado' and p.proname = 'foto_borrable')
                and (select qual ~ 'foto_borrable\(' from pg_policies
                     where schemaname = 'storage' and tablename = 'objects' and policyname = 'avatars_baja')
                and not has_function_privilege('anon', 'privado.foto_borrable(text)', 'EXECUTE'),
                'C03-S10 (H-4, H-9) validar_perfil y avatars_baja toman el mismo candado de aviso por perfil antes de comprobar la foto');
-- H-8 (§6 ronda 2): una ráfaga concurrente evadía el cupo de 3. La concurrencia necesita varias sesiones (el runner usa
-- una sola; el resultado de la ráfaga está en C-03 §8), así que se fija la forma: la política cuenta en una función
-- volatile (instantánea nueva después del candado) que toma primero un candado de aviso por usuario.
select tests.ok((select p.prosecdef and p.provolatile = 'v' and 'search_path=public, pg_temp' = any(p.proconfig)
                        and p.prosrc ~* 'pg_advisory_xact_lock\s*\(\s*hashtextextended\s*\(\s*''avatars:''\s*\|\|\s*auth\.uid\(\)'
                        and position('pg_advisory_xact_lock' in p.prosrc) < position('count(' in p.prosrc)
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'privado' and p.proname = 'cupo_de_avatars_disponible')
                and (select with_check ~ 'cupo_de_avatars_disponible\(\)' and with_check !~* 'count\('
                     from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'avatars_alta')
                and not has_function_privilege('anon', 'privado.cupo_de_avatars_disponible()', 'EXECUTE'),
                'C03-S11 (H-8) avatars_alta cuenta el cupo en una función volatile security definer que toma antes un candado por usuario');

rollback;
