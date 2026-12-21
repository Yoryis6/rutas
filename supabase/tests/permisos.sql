-- =====================================================================
-- Pruebas de permisos (ataques simulados)
-- =====================================================================
-- Se ejecuta completo en Supabase → SQL Editor → New query → pegar → Run, y cada lunes desde
-- GitHub Actions (trabajo «supabase» de .github/workflows/mantenimiento.yml, con psql).
-- Todo ocurre dentro de una transacción que se DESHACE al final: no deja datos de prueba.
-- Resultado: una tabla con cada prueba y «OK» o «FALLA». Todas deben decir OK.
--
-- REGLAS (aprendidas en Infinity Systems y en la Iglesia Roca de Salvación):
--   * Toda tabla, política o migración nueva suma aquí sus pruebas: lo que SÍ puede hacer
--     cada rol y, sobre todo, lo que NO puede hacer.
--   * Una prueba de «NO puede» nunca debe detener el script: se hace con las funciones
--     sin_lectura() y sin_escritura(), que cuentan como OK tanto «no ve filas» como el error
--     «permission denied» (eso es justo lo que se quiere).
--   * Si Supabase sugiere «GRANT ... TO anon» al ver un error de permiso, NO se aplica: el
--     bloqueo es la protección. Se arregla la prueba, no la base.
--   * Contar solo los datos de prueba (por ejemplo, por su texto o su id), nunca el total de
--     la tabla: en la base real ya hay datos (como la cuenta del administrador).
--   * Los datos de prueba se crean como dueño (sin RLS) ANTES de simular usuarios, imitando
--     lo que haría el panel (por ejemplo, fechas de publicación ya cumplidas).
begin;

create temp table r (n serial, prueba text, resultado text, detalle text) on commit drop;
grant all on r to anon, authenticated;
grant usage on sequence r_n_seq to anon, authenticated;

-- ===================================================== Cómo «simular» a cada usuario
-- La API de Supabase entra como el rol anon (sin sesión) o authenticated (con sesión) y pone
-- en «request.jwt.claims» el id del usuario. Estas funciones hacen lo mismo. Siempre se llama
-- salir() (volver al dueño) antes de cambiar de persona.
create function pg_temp.entrar(quien uuid) returns void language plpgsql as $$
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', quien, 'role', 'authenticated')::text, true);
end $$;

create function pg_temp.visitante() returns void language plpgsql as $$
begin
  perform set_config('role', 'anon', true);
  perform set_config('request.jwt.claims', '{}', true);
end $$;

create function pg_temp.salir() returns void language plpgsql as $$
begin
  perform set_config('role', 'none', true);
  perform set_config('request.jwt.claims', '{}', true);
end $$;

-- El rol actual NO debe poder LEER: OK si no ve filas (0) o si la base lo bloquea con error.
-- «consulta» debe devolver un número: select count(*) from ... where ...
create function pg_temp.sin_lectura(prueba text, consulta text) returns void
language plpgsql as $$
declare cuenta integer;
begin
  execute consulta into cuenta;
  insert into r (prueba, resultado, detalle)
    values (prueba, case when cuenta = 0 then 'OK' else 'FALLA' end, cuenta || ' visibles');
exception when insufficient_privilege then
  insert into r (prueba, resultado, detalle) values (prueba, 'OK', 'bloqueado: ' || sqlerrm);
end $$;

-- El rol actual NO debe poder CREAR, CAMBIAR o BORRAR: OK si la orden no afecta ninguna fila
-- o si la base la bloquea (permiso o política RLS). «orden» es un insert/update/delete.
create function pg_temp.sin_escritura(prueba text, orden text) returns void
language plpgsql as $$
declare filas integer;
begin
  execute orden;
  get diagnostics filas = row_count;
  insert into r (prueba, resultado, detalle)
    values (prueba, case when filas = 0 then 'OK' else 'FALLA' end,
            case when filas = 0 then 'sin efecto' else filas || ' filas afectadas' end);
exception when insufficient_privilege or check_violation or not_null_violation then
  insert into r (prueba, resultado, detalle) values (prueba, 'OK', 'bloqueado: ' || sqlerrm);
end $$;

-- El rol actual SÍ debe poder hacer algo (un formulario público, una acción del panel).
create function pg_temp.con_permiso(prueba text, orden text) returns void
language plpgsql as $$
begin
  execute orden;
  insert into r (prueba, resultado) values (prueba, 'OK');
exception when others then
  insert into r (prueba, resultado, detalle) values (prueba, 'FALLA', sqlerrm);
end $$;

-- ===================================================== Usuarios de prueba
-- Se crean aquí y desaparecen con el rollback. Agregar los roles del proyecto
-- (técnicos, editores, administradores…) y su fila en la tabla de roles del proyecto.
insert into auth.users (id, email, aud, role, email_confirmed_at) values
  ('00000000-0000-0000-0000-00000000c0a1', 'cliente.a@prueba.co', 'authenticated', 'authenticated', now()),
  ('00000000-0000-0000-0000-00000000c0b2', 'cliente.b@prueba.co', 'authenticated', 'authenticated', now());

-- ===================================================== Reglas generales (valen para todo proyecto)
insert into r (prueba, resultado, detalle)
select 'Todas las tablas de public tienen RLS activado',
  case when count(*) = 0 then 'OK' else 'FALLA' end, coalesce(string_agg(relname, ', '), '')
from pg_class c join pg_namespace s on s.oid = c.relnamespace
where s.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity;

-- Supabase da por defecto TODOS los permisos a anon y authenticated en cada tabla nueva.
-- Vaciar (TRUNCATE) incluso se salta RLS. Ninguna app los necesita.
insert into r (prueba, resultado, detalle)
select 'Nadie desde la API puede vaciar tablas ni crear disparadores o referencias',
  case when count(*) = 0 then 'OK' else 'FALLA' end,
  coalesce(string_agg(distinct table_name || ':' || grantee || ':' || privilege_type, ', '), '')
from information_schema.role_table_grants
where table_schema = 'public' and grantee in ('anon', 'authenticated')
  and privilege_type in ('TRUNCATE', 'TRIGGER', 'REFERENCES');

insert into r (prueba, resultado, detalle)
select 'El visitante sin sesión no puede cambiar ni borrar ninguna tabla',
  case when count(*) = 0 then 'OK' else 'FALLA' end,
  coalesce(string_agg(distinct table_name || ':' || privilege_type, ', '), '')
from information_schema.role_table_grants
where table_schema = 'public' and grantee = 'anon' and privilege_type in ('UPDATE', 'DELETE');

-- [PENDIENTE DE CONFIGURAR] tablas donde un visitante sin sesión SÍ puede enviar datos
-- (formularios públicos). Si no hay ninguno, deja la lista vacía: array[]::text[].
insert into r (prueba, resultado, detalle)
select 'El visitante solo puede enviar datos a los formularios públicos',
  case when count(*) = 0 then 'OK' else 'FALLA' end,
  coalesce(string_agg(distinct table_name, ', '), '')
from information_schema.role_table_grants
where table_schema = 'public' and grantee = 'anon' and privilege_type = 'INSERT'
  and not (table_name = any (array[]::text[]));

-- [PENDIENTE DE CONFIGURAR] políticas abiertas a visitantes «sin condición» (qual = true) que
-- son intencionales, como leer textos públicos. Formato 'tabla.politica'.
insert into r (prueba, resultado, detalle)
select 'No hay políticas abiertas a visitantes fuera de las permitidas',
  case when count(*) = 0 then 'OK' else 'FALLA' end,
  coalesce(string_agg(tablename || '.' || policyname || ' (' || cmd || ')', ', '), '')
from pg_policies
where schemaname = 'public' and 'anon' = any (roles)
  and (qual = 'true' or with_check = 'true')
  and not ((tablename || '.' || policyname) = any (array[]::text[]));

-- ===================================================== Pruebas por tabla (EJEMPLO)
-- Copiar, quitar las dos rayas «--» y ajustar a cada tabla del proyecto. Ejemplo con una
-- tabla public.solicitudes donde cada cliente solo ve y cambia lo suyo:
--
-- select pg_temp.salir();
-- insert into public.solicitudes (usuario_id, mensaje)
--   values ('00000000-0000-0000-0000-00000000c0a1', 'PRUEBA-A');      -- dato de prueba (dueño)
--
-- select pg_temp.visitante();
-- select pg_temp.sin_lectura('El visitante NO ve las solicitudes',
--   'select count(*) from public.solicitudes where mensaje = ''PRUEBA-A''');
-- select pg_temp.sin_escritura('El visitante NO crea solicitudes',
--   'insert into public.solicitudes (mensaje) values (''PRUEBA-X'')');
--
-- select pg_temp.salir();
-- select pg_temp.entrar('00000000-0000-0000-0000-00000000c0b2');      -- cliente B
-- select pg_temp.sin_lectura('El cliente B NO ve las solicitudes de A',
--   'select count(*) from public.solicitudes where mensaje = ''PRUEBA-A''');
-- select pg_temp.sin_escritura('El cliente B NO cambia lo ajeno',
--   'update public.solicitudes set mensaje = ''cambiado'' where mensaje = ''PRUEBA-A''');
--
-- select pg_temp.salir();
-- select pg_temp.entrar('00000000-0000-0000-0000-00000000c0a1');      -- cliente A
-- insert into r (prueba, resultado, detalle)
-- select 'El cliente A ve su solicitud', case when count(*) = 1 then 'OK' else 'FALLA' end, count(*) || ' visibles'
-- from public.solicitudes where mensaje = 'PRUEBA-A';

-- ===================================================== Resultado
select pg_temp.salir();
select n, resultado, prueba, detalle from r order by n;
rollback;
