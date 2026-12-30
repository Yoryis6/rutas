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

-- Tablas donde un visitante sin sesión SÍ puede enviar datos directamente: ninguna en Rutas
-- (registrarse y agregar pedidos pasan por funciones, no por las tablas).
insert into r (prueba, resultado, detalle)
select 'El visitante solo puede enviar datos a los formularios públicos',
  case when count(*) = 0 then 'OK' else 'FALLA' end,
  coalesce(string_agg(distinct table_name, ', '), '')
from information_schema.role_table_grants
where table_schema = 'public' and grantee = 'anon' and privilege_type = 'INSERT'
  and not (table_name = any (array[]::text[]));

-- Políticas abiertas a visitantes «sin condición» que sean intencionales: ninguna en Rutas
-- (sus tablas no tienen políticas). Formato 'tabla.politica'.
insert into r (prueba, resultado, detalle)
select 'No hay políticas abiertas a visitantes fuera de las permitidas',
  case when count(*) = 0 then 'OK' else 'FALLA' end,
  coalesce(string_agg(tablename || '.' || policyname || ' (' || cmd || ')', ', '), '')
from pg_policies
where schemaname = 'public' and 'anon' = any (roles)
  and (qual = 'true' or with_check = 'true')
  and not ((tablename || '.' || policyname) = any (array[]::text[]));

-- ===================================================== Pruebas de Rutas de Reparto
-- La app no usa las cuentas de Supabase (auth.users): todos llegan a la API como «anon» con la
-- clave publicable, y la seguridad está en dos capas:
--   1) Las tablas tienen RLS sin reglas y sin permisos para anon: nadie las lee ni las cambia
--      directamente.
--   2) Todo pasa por funciones «security definer» que reciben el token de sesión (tabla tokens)
--      y revisan qué puede hacer esa persona.
-- Aquí se ataca cada capa como lo haría alguien con la clave publicable (que es pública).

create temp table tk (quien text primary key, token uuid) on commit drop;
grant all on tk to anon;

-- El rol actual NO debe poder hacer la orden: OK si la base la rechaza con cualquier error
-- (las funciones de la app avisan con «raise exception»).
create function pg_temp.debe_fallar(prueba text, orden text) returns void
language plpgsql as $$
begin
  execute orden;
  insert into r (prueba, resultado, detalle) values (prueba, 'FALLA', 'se permitió');
exception when others then
  insert into r (prueba, resultado, detalle) values (prueba, 'OK', 'rechazado: ' || sqlerrm);
end $$;

-- ----- Capa 1: tablas cerradas para el visitante (la clave publicable)
select pg_temp.visitante();
select pg_temp.sin_lectura('El visitante NO lee usuarios (cédulas, celulares, PIN cifrados)', 'select count(*) from public.usuarios');
select pg_temp.sin_lectura('El visitante NO lee tokens de sesión', 'select count(*) from public.tokens');
select pg_temp.sin_lectura('El visitante NO lee jornadas', 'select count(*) from public.jornadas');
select pg_temp.sin_lectura('El visitante NO lee pedidos', 'select count(*) from public.pedidos');
select pg_temp.sin_lectura('El visitante NO lee el historial de cambios', 'select count(*) from public.historial');
select pg_temp.sin_lectura('El visitante NO lee arqueos', 'select count(*) from public.arqueos');
select pg_temp.sin_escritura('El visitante NO crea usuarios directamente (por ejemplo, un administrador)',
  'insert into public.usuarios (cedula, nombre, celular, pin_hash, rol, es_admin) values (''99999000099'', ''Intruso Prueba'', ''3000000000'', ''x'', ''admin'', true)');
select pg_temp.sin_escritura('El visitante NO se da permiso de administrador', 'update public.usuarios set es_admin = true');
select pg_temp.sin_escritura('El visitante NO crea tokens de sesión', 'insert into public.tokens (usuario_id) select id from public.usuarios limit 1');
select pg_temp.sin_escritura('El visitante NO cambia pedidos', 'update public.pedidos set valor = 1');
select pg_temp.sin_escritura('El visitante NO borra pedidos', 'delete from public.pedidos');
select pg_temp.sin_escritura('El visitante NO borra el historial de cambios', 'delete from public.historial');
select pg_temp.sin_escritura('El visitante NO reabre jornadas cerradas', 'update public.jornadas set cerrada = false');
select pg_temp.sin_escritura('El visitante NO agrega billeteras', 'insert into public.metodos_pago (nombre, orden) values (''PRUEBA-BILLETERA'', 99)');
select pg_temp.sin_escritura('El visitante NO borra billeteras', 'delete from public.metodos_pago');
select pg_temp.sin_lectura('El visitante NO lee las facturas de las rutas', 'select count(*) from public.facturas');
select pg_temp.sin_escritura('El visitante NO cambia el valor de las facturas', 'update public.facturas set valor = 1');
select pg_temp.sin_escritura('El visitante NO borra facturas', 'delete from public.facturas');

-- ----- Capa 2: las funciones de la app
select pg_temp.salir();
insert into r (prueba, resultado, detalle)
select 'Las funciones internas (empiezan por _) no se pueden llamar desde la API',
  case when count(*) = 0 then 'OK' else 'FALLA' end, coalesce(string_agg(p.proname, ', '), '')
from pg_proc p join pg_namespace s on s.oid = p.pronamespace
where s.nspname = 'public' and p.proname like '\_%'
  and (has_function_privilege('anon', p.oid, 'execute') or has_function_privilege('authenticated', p.oid, 'execute'));

insert into r (prueba, resultado, detalle)
select 'Toda función «security definer» fija su search_path (no se le puede colar otra tabla)',
  case when count(*) = 0 then 'OK' else 'FALLA' end, coalesce(string_agg(p.proname, ', '), '')
from pg_proc p join pg_namespace s on s.oid = p.pronamespace
where s.nspname = 'public' and p.prosecdef
  and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%');

select pg_temp.visitante();
select pg_temp.debe_fallar('Sin token válido NO se ve el estado de nadie', 'select public.estado(gen_random_uuid())');
select pg_temp.debe_fallar('Sin token válido NO se ven jornadas', 'select public.mis_jornadas(gen_random_uuid())');
select pg_temp.debe_fallar('Sin token válido NO se agregan pedidos', 'select public.agregar_pedido(gen_random_uuid(), ''1'', 1000, ''Efectivo'')');
select pg_temp.debe_fallar('NO se puede registrar alguien como administrador', 'select public.registrar(''99999000003'', ''Intruso Prueba'', ''3000000003'', ''1234'', ''admin'')');

-- Dos conductores de prueba (desaparecen con el rollback). Se registran como lo haría la página.
select pg_temp.con_permiso('Un visitante puede registrarse como conductor (A)',
  'insert into tk select ''A'', (public.registrar(''99999000001'', ''Conductor Prueba A'', ''3000000001'', ''1234'', ''conductor'')->>''token'')::uuid');
select pg_temp.con_permiso('Un visitante puede registrarse como conductor (B)',
  'insert into tk select ''B'', (public.registrar(''99999000002'', ''Conductor Prueba B'', ''3000000002'', ''5678'', ''conductor'')->>''token'')::uuid');
select pg_temp.debe_fallar('NO se registra dos veces la misma cédula', 'select public.registrar(''99999000001'', ''Otro Nombre Prueba'', ''3000000009'', ''0000'', ''conductor'')');

insert into r (prueba, resultado, detalle)
select 'Con PIN equivocado NO se entra', case when public.ingresar('99999000001', '0000') ? 'error' then 'OK' else 'FALLA' end, '';
insert into r (prueba, resultado, detalle)
select 'Con el PIN correcto sí se entra', case when public.ingresar('99999000001', '1234') ? 'token' then 'OK' else 'FALLA' end, '';
select pg_temp.salir();
insert into r (prueba, resultado, detalle)
select 'El PIN se guarda cifrado (nunca el número)', case when count(*) = 2 then 'OK' else 'FALLA' end, count(*) || ' de 2'
from public.usuarios where cedula in ('99999000001', '99999000002') and pin_hash like '$2%' and pin_hash not in ('1234', '5678');

select pg_temp.visitante();
select pg_temp.con_permiso('El conductor A inicia su jornada',
  'select public.iniciar_jornada((select token from tk where quien = ''A''), ''ZZPRUEBA1'', ''PRU123'', ''Auxiliar Prueba'')');
select pg_temp.con_permiso('El conductor A agrega un pedido',
  'select public.agregar_pedido((select token from tk where quien = ''A''), ''PRUEBA-1'', 15000, ''Efectivo'')');
select pg_temp.debe_fallar('Otro conductor NO toma la misma ruta el mismo día',
  'select public.iniciar_jornada((select token from tk where quien = ''B''), ''ZZPRUEBA1'', ''PRU456'', ''Auxiliar Prueba'')');
select pg_temp.debe_fallar('Un valor negativo NO se acepta',
  'select public.agregar_pedido((select token from tk where quien = ''A''), ''PRUEBA-2'', -5000, ''Efectivo'')');
-- Datos del cliente (migración datos_cliente_pedidos, 21-12-2026).
select pg_temp.con_permiso('El conductor A agrega un pedido con los datos del cliente',
  'select public.agregar_pedido((select token from tk where quien = ''A''), ''PRUEBA-3'', 12000, ''Efectivo'', null, ''{"nombre":"Cliente Prueba","direccion":"Calle 1 # 2-3","telefono":"3001112233"}'')');
select pg_temp.debe_fallar('Un teléfono de cliente con pocos dígitos NO se acepta',
  'select public.agregar_pedido((select token from tk where quien = ''A''), ''PRUEBA-4'', 12000, ''Efectivo'', null, ''{"telefono":"123"}'')');
select pg_temp.debe_fallar('El visitante NO llama la función interna que limpia los datos del cliente',
  'select public._cliente(''{}''::jsonb)');
-- Facturas de la ruta (migración facturas_de_la_ruta, 21-12-2026).
-- Desde la migración factura_codigo_y_descuentos (30-12-2026): número, código y valor total de la factura,
-- con descuentos opcionales (producto y valor). Se cobra el total menos los descuentos: 86.642 − 1.000 = 85.642.
select pg_temp.con_permiso('El conductor A carga una factura de su ruta con código y un descuento',
  'select public.agregar_factura((select token from tk where quien = ''A''), ''PRUEBA-F1'', ''PRUEBA-COD1'', 86642, ''[{"producto":"Producto roto prueba","valor":1000}]'')');
select pg_temp.debe_fallar('Una factura con el número de pedido repetido NO se carga (se deja la primera)',
  'select public.agregar_factura((select token from tk where quien = ''A''), ''PRUEBA-F1'', ''PRUEBA-COD9'', 1000)');
select pg_temp.debe_fallar('Una factura con el código repetido NO se carga, aunque cambien las mayúsculas',
  'select public.agregar_factura((select token from tk where quien = ''A''), ''PRUEBA-F5'', ''prueba-cod1'', 1000)');
select pg_temp.debe_fallar('Una factura sin código NO se carga',
  'select public.agregar_factura((select token from tk where quien = ''A''), ''PRUEBA-F6'', '''', 1000)');
select pg_temp.debe_fallar('Los descuentos NO pueden igualar o pasar el valor de la factura',
  'select public.agregar_factura((select token from tk where quien = ''A''), ''PRUEBA-F7'', ''PRUEBA-COD7'', 1000, ''[{"producto":"Todo roto","valor":1000}]'')');
select pg_temp.debe_fallar('Un descuento sin producto NO se acepta',
  'select public.agregar_factura((select token from tk where quien = ''A''), ''PRUEBA-F8'', ''PRUEBA-COD8'', 1000, ''[{"producto":"","valor":10}]'')');
select pg_temp.debe_fallar('Un descuento con valor negativo NO se acepta',
  'select public.agregar_factura((select token from tk where quien = ''A''), ''PRUEBA-F8'', ''PRUEBA-COD8'', 1000, ''[{"producto":"Prueba","valor":-10}]'')');
select pg_temp.debe_fallar('El conductor B (sin jornada en esa ruta) NO carga facturas',
  'select public.agregar_factura((select token from tk where quien = ''B''), ''PRUEBA-F2'', ''PRUEBA-COD2'', 1000)');
select pg_temp.con_permiso('El conductor A registra el pedido solo con el número de la factura',
  'select public.agregar_pedido((select token from tk where quien = ''A''), ''PRUEBA-F1'', 1, ''Efectivo'')');
select pg_temp.debe_fallar('El mismo número de pedido NO se registra dos veces en la ruta',
  'select public.agregar_pedido((select token from tk where quien = ''A''), ''PRUEBA-F1'', 85642, ''Efectivo'')');
select pg_temp.debe_fallar('El visitante NO llama la función interna de facturas',
  'select public._facturas_json(null::public.jornadas)');
-- Sesiones independientes (migración sesiones_independientes, 30-12-2026): el auxiliar ya no se enlaza
-- ni lo confirma el conductor; las facturas de la ruta se comparten y cada una la quita quien la cargó.
select pg_temp.con_permiso('Un auxiliar (C) se registra e inicia su propia jornada en la ruta de A',
  'insert into tk select ''C'', (public.registrar(''99999000004'', ''Auxiliar Prueba C'', ''3000000004'', ''1234'', ''auxiliar'')->>''token'')::uuid; select public.iniciar_jornada((select token from tk where quien = ''C''), ''ZZPRUEBA1'')');
insert into r (prueba, resultado, detalle)
select 'El auxiliar ve las facturas de su ruta sin depender del conductor',
  case when jsonb_array_length(public.estado((select token from tk where quien = 'C'))->'facturas') = 1 then 'OK' else 'FALLA' end, '';
insert into r (prueba, resultado, detalle)
select 'El conductor ya no recibe al auxiliar enlazado ni el auxiliar al conductor',
  case when not (public.estado((select token from tk where quien = 'A')) ? 'auxiliares')
        and not (public.estado((select token from tk where quien = 'C')) ? 'conductor') then 'OK' else 'FALLA' end, '';
select pg_temp.con_permiso('El auxiliar carga una factura en la ruta',
  'select public.agregar_factura((select token from tk where quien = ''C''), ''PRUEBA-F3'', ''PRUEBA-COD3'', 1000)');
select pg_temp.debe_fallar('El conductor NO quita una factura que cargó el auxiliar',
  'select public.eliminar_factura((select token from tk where quien = ''A''), (select f->>''id'' from jsonb_array_elements(public.estado((select token from tk where quien = ''A''))->''facturas'') f where f->>''numero'' = ''PRUEBA-F3'')::uuid)');
select pg_temp.debe_fallar('El auxiliar NO registra un pedido que el conductor ya registró en la ruta',
  'select public.agregar_pedido((select token from tk where quien = ''C''), ''PRUEBA-F1'', 1, ''Efectivo'')');
insert into r (prueba, resultado, detalle)
select 'Los dos ven el total de toda la ruta (dos personas)',
  case when (public.estado((select token from tk where quien = 'C'))->'ruta'->>'personas')::int = 2
        and (public.estado((select token from tk where quien = 'A'))->'ruta'->>'personas')::int = 2 then 'OK' else 'FALLA' end, '';
select pg_temp.debe_fallar('El conductor NO ve la jornada del auxiliar',
  'select public.ver_jornada((select token from tk where quien = ''A''), (public.estado((select token from tk where quien = ''C''))->''jornada''->>''id'')::uuid)');
select pg_temp.debe_fallar('Ya no existe el código del conductor',
  'select public.codigo_autorizacion((select token from tk where quien = ''A''))');
select pg_temp.con_permiso('El auxiliar quita la factura que él cargó',
  'select public.eliminar_factura((select token from tk where quien = ''C''), (select f->>''id'' from jsonb_array_elements(public.estado((select token from tk where quien = ''C''))->''facturas'') f where f->>''numero'' = ''PRUEBA-F3'')::uuid)');

select pg_temp.salir();
create temp table ids on commit drop as
select j.id as jornada, (select p.id from public.pedidos p where p.jornada_id = j.id and p.numero = 'PRUEBA-1') as pedido
from public.jornadas j join public.usuarios u on u.id = j.usuario_id where u.cedula = '99999000001';
grant select on ids to anon;

select pg_temp.visitante();
select pg_temp.debe_fallar('El conductor B NO ve la jornada de A',
  'select public.ver_jornada((select token from tk where quien = ''B''), (select jornada from ids))');
select pg_temp.debe_fallar('El conductor B NO edita los pedidos de A',
  'select public.editar_pedido((select token from tk where quien = ''B''), (select pedido from ids), ''PRUEBA-1'', 1, ''Efectivo'', false, null, null, null, null)');
select pg_temp.debe_fallar('El conductor B NO ve todas las jornadas (solo el administrador)',
  'select public.admin_jornadas((select token from tk where quien = ''B''))');
select pg_temp.debe_fallar('El conductor B NO reabre jornadas (solo el administrador)',
  'select public.admin_reabrir((select token from tk where quien = ''B''), (select jornada from ids))');
insert into r (prueba, resultado, detalle)
select 'El historial de B no muestra jornadas de A',
  case when jsonb_array_length(public.mis_jornadas((select token from tk where quien = 'B'))) = 0 then 'OK' else 'FALLA' end, '';
insert into r (prueba, resultado, detalle)
select 'El conductor A sí ve su jornada',
  case when public.ver_jornada((select token from tk where quien = 'A'), (select jornada from ids)) ? 'pedidos' then 'OK' else 'FALLA' end, '';
insert into r (prueba, resultado, detalle)
select 'El pedido toma el valor de la factura con sus descuentos, no el que manda la página',
  case when (select (p->>'valor')::bigint from jsonb_array_elements(public.estado((select token from tk where quien = 'A'))->'jornada'->'pedidos') p
    where p->>'numero' = 'PRUEBA-F1') = 85642 then 'OK' else 'FALLA' end, '';
-- Reabrir la jornada con autorización del conductor (el conductor con su PIN).
select pg_temp.con_permiso('El conductor A cierra su jornada', 'select public.cerrar_jornada((select token from tk where quien = ''A''))');
insert into r (prueba, resultado, detalle)
select 'Con un PIN equivocado NO se reabre la jornada',
  case when public.reabrir_jornada((select token from tk where quien = 'A'), '0000') ? 'error' then 'OK' else 'FALLA' end, '';
select pg_temp.debe_fallar('El conductor B NO reabre jornadas ajenas (solo la suya)',
  'select public.reabrir_jornada((select token from tk where quien = ''B''), ''5678'')');
insert into r (prueba, resultado, detalle)
select 'Con su PIN el conductor A reabre su jornada',
  case when public.reabrir_jornada((select token from tk where quien = 'A'), '1234')->'jornada'->>'cerrada' = 'false' then 'OK' else 'FALLA' end, '';

-- Devoluciones y cambios (migración devoluciones_y_cambios, 22-12-2026). PRUEBA-1 vale 15.000 en efectivo.
select pg_temp.sin_lectura('El visitante NO lee devoluciones ni cambios', 'select count(*) from public.novedades');
select pg_temp.sin_escritura('El visitante NO escribe devoluciones directamente en la tabla',
  'insert into public.novedades (pedido_id, tipo, producto, valor, usuario_id) values ((select pedido from ids), ''devolucion'', ''Prueba'', 1, gen_random_uuid())');
select pg_temp.con_permiso('El conductor A registra una devolución de 5.000 en su pedido',
  'select public.registrar_novedad((select token from tk where quien = ''A''), (select pedido from ids), ''devolucion'', ''Producto Prueba'', null, 5000)');
select pg_temp.debe_fallar('Una devolución mayor que lo que falta por cobrar NO se acepta',
  'select public.registrar_novedad((select token from tk where quien = ''A''), (select pedido from ids), ''devolucion'', ''Producto Prueba'', null, 20000)');
select pg_temp.debe_fallar('Un cambio sin el producto que se entrega NO se acepta',
  'select public.registrar_novedad((select token from tk where quien = ''A''), (select pedido from ids), ''cambio'', ''Producto Prueba'', null, 1000)');
select pg_temp.debe_fallar('El conductor B NO registra devoluciones en pedidos de A',
  'select public.registrar_novedad((select token from tk where quien = ''B''), (select pedido from ids), ''devolucion'', ''Producto Prueba'', null, 100)');
select pg_temp.debe_fallar('El visitante NO llama la función interna que reparte el pago neto',
  'select public._pago_neto(''Efectivo'', null, 1)');
insert into r (prueba, resultado, detalle)
select 'Con la devolución, el pedido cobra el neto (15.000 − 5.000 = 10.000 en efectivo)',
  case when (select p->'pagos' from jsonb_array_elements(public.estado((select token from tk where quien = 'A'))->'jornada'->'pedidos') p
    where p->>'numero' = 'PRUEBA-1') = '{"Efectivo":10000}'::jsonb then 'OK' else 'FALLA' end, '';
select pg_temp.salir();
create temp table nov on commit drop as select id from public.novedades where pedido_id = (select pedido from ids);
grant select on nov to anon;
select pg_temp.visitante();
select pg_temp.debe_fallar('El conductor B NO quita devoluciones de A',
  'select public.quitar_novedad((select token from tk where quien = ''B''), (select id from nov))');
select pg_temp.con_permiso('El conductor A quita su devolución',
  'select public.quitar_novedad((select token from tk where quien = ''A''), (select id from nov))');

select pg_temp.con_permiso('El conductor A cierra sesión', 'select public.salir((select token from tk where quien = ''A''))');
select pg_temp.debe_fallar('Después de cerrar sesión, ese token ya no sirve',
  'select public.estado((select token from tk where quien = ''A''))');

-- Límite general de intentos de ingreso (migración limite_intentos_ingreso, 23-12-2026).
-- Va al final porque deja el ingreso en pausa dentro de esta transacción (que se deshace).
select pg_temp.visitante();
select pg_temp.sin_lectura('El visitante NO lee los intentos de ingreso (direcciones IP)', 'select count(*) from public.intentos_ingreso');
select pg_temp.sin_escritura('El visitante NO borra los intentos de ingreso', 'delete from public.intentos_ingreso');
select pg_temp.debe_fallar('El visitante NO llama la función interna que anota los fallos', 'select public._fallo_ingreso(''203.0.113.50'')');
-- La IP sale de cf-connecting-ip (la pone Cloudflare); el primer valor de x-forwarded-for lo inventa quien llama.
select set_config('request.headers', '{"cf-connecting-ip":"203.0.113.77","x-forwarded-for":"198.51.100.1, 203.0.113.77"}', true);
select count(public.ingresar('99999000077', '0000')) as fallos_de_prueba from generate_series(1, 10);
insert into r (prueba, resultado, detalle)
select 'Tras 10 fallos desde una misma IP, esa IP NO entra ni con el PIN correcto',
  case when public.ingresar('99999000002', '5678')->>'error' like '%este equipo%' then 'OK' else 'FALLA' end, '';
select set_config('request.headers', '{"cf-connecting-ip":"203.0.113.78","x-forwarded-for":"203.0.113.77, 203.0.113.78"}', true);
insert into r (prueba, resultado, detalle)
select 'Desde otra IP sí se entra con el PIN correcto (inventar la IP bloqueada en la cabecera no cuenta)', case when public.ingresar('99999000002', '5678') ? 'token' then 'OK' else 'FALLA' end, '';
select pg_temp.salir();
insert into r (prueba, resultado, detalle)
select 'Cada fallo queda anotado con la IP de quien llama', case when count(*) = 10 then 'OK' else 'FALLA' end, count(*) || ' de 10'
from public.intentos_ingreso where ip = '203.0.113.77';
insert into public.intentos_ingreso (ip) select 'PRUEBA-GLOBAL' from generate_series(1, 60);
select pg_temp.visitante();
select set_config('request.headers', '{"cf-connecting-ip":"203.0.113.79"}', true);
insert into r (prueba, resultado, detalle)
select 'Con 60 fallos en total en 10 minutos, el ingreso se pausa para todos',
  case when public.ingresar('99999000002', '5678')->>'error' like '%en este momento%' then 'OK' else 'FALLA' end, '';
select set_config('request.headers', '{"cf-connecting-ip":"203.0.113.78"}', true);
insert into r (prueba, resultado, detalle)
select 'En la pausa general sí entra quien ya entró bien con esa cuenta desde esa conexión',
  case when public.ingresar('99999000002', '5678') ? 'token' then 'OK' else 'FALLA' end, '';
-- Migración pausa_ingreso_por_cuenta: la excepción vale solo para la misma cuenta.
insert into r (prueba, resultado, detalle)
select 'En la pausa, entrar con la cuenta B NO libra los intentos contra la cuenta A desde esa conexión',
  case when public.ingresar('99999000001', '1234')->>'error' like '%en este momento%' then 'OK' else 'FALLA' end, '';
insert into r (prueba, resultado, detalle)
select 'En la pausa, una cédula que no existe recibe el mismo mensaje (no se revela qué cédulas hay)',
  case when public.ingresar('99999000077', '0000')->>'error' like '%en este momento%' then 'OK' else 'FALLA' end, '';
select pg_temp.debe_fallar('El visitante NO llama la función interna que anota los ingresos correctos', 'select public._exito_ingreso(''203.0.113.50'', gen_random_uuid())');
-- Un fallo no borra el bloqueo de 10 minutos de una cuenta (antes, «else null» lo podía quitar).
select set_config('request.headers', '{"cf-connecting-ip":"203.0.113.78"}', true);
select count(public.ingresar('99999000002', '0000')) as fallos_de_prueba from generate_series(1, 5);
select pg_temp.salir();
insert into r (prueba, resultado, detalle)
select 'Tras 5 PIN equivocados la cuenta queda bloqueada 10 minutos', case when (select bloqueado_hasta > now() from public.usuarios where cedula = '99999000002') then 'OK' else 'FALLA' end, '';
-- IPv6: una persona tiene un bloque /64 entero; todas sus direcciones cuentan como una sola.
select set_config('request.headers', '{"cf-connecting-ip":"2001:db8:1:2::5"}', true);
create temp table ip6 on commit drop as select public._ip_cliente() as v;
select set_config('request.headers', '{"cf-connecting-ip":"2001:db8:1:2:ffff::9"}', true);
insert into r (prueba, resultado, detalle)
select 'Las direcciones IPv6 del mismo bloque cuentan como una sola conexión',
  case when public._ip_cliente() = (select v from ip6) then 'OK' else 'FALLA' end, (select v from ip6);
-- Migración pausa_ingreso_sin_tope_total: aun con 300 fallos, quien ya entró con esa cuenta desde esa
-- conexión sigue entrando (un ataque grande no deja por fuera a los trabajadores); los demás, no.
update public.usuarios set intentos = 0, bloqueado_hasta = null where cedula = '99999000002';
insert into public.intentos_ingreso (ip) select 'PRUEBA-GLOBAL' from generate_series(1, 240);
select pg_temp.visitante();
select set_config('request.headers', '{"cf-connecting-ip":"203.0.113.78"}', true);
insert into r (prueba, resultado, detalle)
select 'Con 300 fallos, quien ya entró con esa cuenta desde esa conexión sigue entrando',
  case when public.ingresar('99999000002', '5678') ? 'token' then 'OK' else 'FALLA' end, '';
insert into r (prueba, resultado, detalle)
select 'Con 300 fallos, la cuenta A desde esa misma conexión sigue en pausa',
  case when public.ingresar('99999000001', '1234')->>'error' like '%en este momento%' then 'OK' else 'FALLA' end, '';
select set_config('request.headers', '{"cf-connecting-ip":"203.0.113.79"}', true);
insert into r (prueba, resultado, detalle)
select 'Con 300 fallos, la cuenta B desde otra conexión sigue en pausa',
  case when public.ingresar('99999000002', '5678')->>'error' like '%en este momento%' then 'OK' else 'FALLA' end, '';
select set_config('request.headers', '', true);

-- ===================================================== Resultado
select pg_temp.salir();
select n, resultado, prueba, detalle from r order by n;
rollback;
