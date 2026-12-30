-- Migración aplicada en Supabase (proyecto rutas) — versión 20261230132050, el 30-12-2026 con el «sí» del usuario.
-- =====================================================================
-- Migración: sesiones independientes del conductor y del auxiliar (30-12-2026)
-- =====================================================================
-- Decisión del usuario (30-12-2026): se anula todo lo que ligaba al auxiliar con el conductor.
--   * Cada uno inicia y lleva su propia jornada en su ruta; no hay enlace, ni confirmación del
--     auxiliar, ni código del conductor.
--   * Las facturas de la ruta del día siguen compartidas: las ven y las cargan los dos; cada factura
--     la quita solo quien la cargó (si todavía no es un pedido).
--   * Cuando los dos trabajan la misma ruta, los dos ven el total de toda la ruta (la suma de los dos),
--     pero cada uno hace su propio arqueo.
--   * Editar un pedido: una edición libre; desde la segunda, solo el administrador (igual para los dos).
--   * Reabrir una jornada cerrada: cada uno con su propio PIN (o el administrador).
-- Los enlaces que ya existían en jornadas anteriores se conservan como historia, pero ya no dan
-- permisos: solo el dueño y el administrador ven una jornada.
-- =====================================================================

-- 1) Mensajes: «reábrela con autorización del conductor» pasa a «reábrela con tu PIN» en todas las
--    funciones que lo dicen. Se reescriben con su misma definición; solo cambia ese texto.
do $$
declare r record;
begin
  for r in select p.oid from pg_proc p
           where p.pronamespace = 'public'::regnamespace and p.prosrc like '%autorización del conductor%' loop
    execute replace(pg_get_functiondef(r.oid), 'reábrela con autorización del conductor', 'reábrela con tu PIN');
  end loop;
end $$;

-- 2) Facturas de la ruta: cualquiera con jornada en esa ruta y día las ve y las carga.
create or replace function public._facturas_ok(j public.jornadas) returns boolean
language sql stable set search_path = '' as $$
  select j.id is not null
$$;

-- 3) Ver una jornada: solo su dueño o el administrador.
create or replace function public._puede_ver(u public.usuarios, j public.jornadas) returns boolean
language sql stable security definer set search_path = '' as $$
  select u.rol = 'admin' or u.es_admin or j.usuario_id = u.id
$$;

-- 4) Lista de facturas: se agrega «mia» (la cargó esta persona) para mostrar el botón «Quitar».
create or replace function public._facturas_json(j public.jornadas) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id',f.id,'numero',f.numero,'codigo',f.codigo,'valor',f.valor,
    'valor_bruto',coalesce(f.valor_bruto,f.valor),'descuentos',f.descuentos,'negocio',f.negocio,
    'encargado',f.encargado,'direccion',f.direccion,'telefono',f.telefono,'creada',f.creada,
    'por',(select u.nombre from public.usuarios u where u.id = f.cargada_por),
    'mia', f.cargada_por = j.usuario_id,
    'usada', exists (select 1 from public.pedidos p join public.jornadas jj on jj.id = p.jornada_id
      where jj.fecha = f.fecha and jj.ruta = f.ruta and p.numero = f.numero and not p.anulado)) order by f.creada), '[]'::jsonb)
  from public.facturas f where f.fecha = j.fecha and f.ruta = j.ruta
$$;

-- 5) Total de toda la ruta del día: la suma de lo que lleva cada persona (neto = valor − devoluciones).
create or replace function public._ruta_json(j public.jornadas) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'total', coalesce(sum(t.total),0), 'pedidos', coalesce(sum(t.pedidos),0), 'personas', count(*),
    'detalle', coalesce(jsonb_agg(jsonb_build_object('nombre',t.nombre,'rol',t.rol,'total',t.total,'pedidos',t.pedidos,
      'propia',t.usuario_id = j.usuario_id) order by t.rol, t.nombre), '[]'::jsonb))
  from (select jj.usuario_id, jj.rol, u.nombre,
          coalesce(sum(p.valor - p.devuelto) filter (where not p.anulado),0) as total,
          count(p.id) filter (where not p.anulado) as pedidos
        from public.jornadas jj join public.usuarios u on u.id = jj.usuario_id
        left join public.pedidos p on p.jornada_id = jj.id
        where jj.fecha = j.fecha and jj.ruta = j.ruta
        group by jj.usuario_id, jj.rol, u.nombre) t
$$;

-- 6) Estado: ya no trae al auxiliar enlazado ni al conductor; trae el total de la ruta.
create or replace function public.estado(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; res jsonb;
begin
  u := public._usuario(p_token);
  res := jsonb_build_object('usuario', jsonb_build_object('nombre',u.nombre,'cedula',u.cedula,'celular',u.celular,'rol',u.rol,
           'admin', (u.rol = 'admin' or u.es_admin)), 'hoy', public._hoy(),
           'metodos', (select jsonb_agg(nombre order by orden) from public.metodos_pago where activo));
  if u.rol = 'admin' then return res; end if;
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then return res; end if;
  return res || jsonb_build_object('jornada', public._jornada_json(j),
    'facturas', public._facturas_json(j), 'facturas_ok', true, 'ruta', public._ruta_json(j));
end $$;

-- 7) Iniciar jornada: el conductor con su placa; ya no se pide ni se enlaza al auxiliar.
create or replace function public.iniciar_jornada(p_token uuid, p_ruta text, p_placa text default null, p_auxiliar text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios;
begin
  u := public._usuario(p_token);
  if u.rol = 'admin' then raise exception 'El administrador no inicia jornadas'; end if;
  p_ruta := upper(btrim(coalesce(p_ruta,'')));
  if p_ruta = '' then raise exception 'Escribe el número de ruta'; end if;
  if exists (select 1 from public.jornadas where usuario_id = u.id and fecha = public._hoy()) then
    raise exception 'Ya tienes una jornada registrada hoy'; end if;
  if u.rol = 'conductor' then
    p_placa := upper(regexp_replace(coalesce(p_placa,''), '[^A-Za-z0-9]', '', 'g'));
    if length(p_placa) < 5 then raise exception 'Escribe la placa del vehículo'; end if;
    if exists (select 1 from public.jornadas where fecha = public._hoy() and ruta = p_ruta and rol = 'conductor') then
      raise exception 'La ruta % ya tiene un conductor registrado hoy', p_ruta; end if;
    insert into public.jornadas (usuario_id, rol, ruta, placa) values (u.id, 'conductor', p_ruta, p_placa);
  else
    insert into public.jornadas (usuario_id, rol, ruta) values (u.id, 'auxiliar', p_ruta);
  end if;
  return public.estado(p_token);
end $$;

-- 8) Quitar una factura: solo quien la cargó, si todavía no es un pedido.
create or replace function public.eliminar_factura(p_token uuid, p_factura uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; f public.facturas;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada'; end if;
  select * into f from public.facturas where id = p_factura;
  if f.id is null or f.fecha <> j.fecha or f.ruta <> j.ruta then raise exception 'Esa factura no es de tu ruta de hoy'; end if;
  if f.cargada_por <> u.id then raise exception 'Solo quien cargó la factura la puede quitar'; end if;
  if exists (select 1 from public.pedidos p join public.jornadas jj on jj.id = p.jornada_id
      where jj.fecha = f.fecha and jj.ruta = f.ruta and p.numero = f.numero and not p.anulado) then
    raise exception 'La factura % ya se registró como pedido; no se puede quitar', f.numero; end if;
  delete from public.facturas where id = f.id;
  return public.estado(p_token);
end $$;

-- 9) Reabrir la jornada: cada uno con su propio PIN (5 intentos fallidos la bloquean 10 minutos).
create or replace function public.reabrir_jornada(p_token uuid, p_autorizacion text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas;
begin
  u := public._usuario(p_token);
  -- FOR UPDATE: los intentos simultáneos esperan en fila y cada uno ve el contador ya actualizado.
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy() for update;
  if j.id is null then raise exception 'No tienes jornada hoy'; end if;
  if not j.cerrada then return public.estado(p_token); end if;
  if j.reab_bloqueo is not null and j.reab_bloqueo > now() then
    return jsonb_build_object('error', 'Demasiados intentos. Espera 10 minutos.'); end if;
  if u.pin_hash <> extensions.crypt(coalesce(p_autorizacion,''), u.pin_hash) then
    update public.jornadas set
      reab_bloqueo = case when reab_intentos + 1 >= 5 then now() + interval '10 minutes' else reab_bloqueo end,
      reab_intentos = case when reab_intentos + 1 >= 5 then 0 else reab_intentos + 1 end
    where id = j.id;
    return jsonb_build_object('error', 'PIN incorrecto');
  end if;
  update public.jornadas set cerrada = false, cerrada_en = null, reabierta_en = now(),
    reabierta_por = initcap(j.rol) || ': ' || u.nombre, reab_intentos = 0, reab_bloqueo = null where id = j.id;
  return public.estado(p_token);
end $$;

-- 10) Editar pedido: la segunda edición ya no se autoriza con el código del conductor; desde la
--     segunda edición, solo el administrador (igual para el conductor y el auxiliar).
do $$
declare d text; o oid;
begin
  select p.oid into o from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = 'editar_pedido';
  d := pg_get_functiondef(o);
  d := regexp_replace(d,
    'if p\.ediciones >= 1 then.*?v_aut := ''Conductor: '' \|\| \(select nombre from public\.usuarios where id = c\.usuario_id\);\s*end if;',
    'if p.ediciones >= 1 then raise exception ''Ya editaste este pedido una vez. Pide al administrador que lo corrija.''; end if;', 's');
  if d ~ '_codigo\(' then raise exception 'No se pudo quitar el código del conductor de editar_pedido'; end if;
  execute d;
end $$;

-- 11) Se retiran el código del conductor y la confirmación del auxiliar.
drop function if exists public.codigo_autorizacion(uuid);
drop function if exists public.confirmar_auxiliar(uuid, uuid, boolean);

-- Permisos: las funciones internas no las llama el visitante; las públicas siguen como antes.
revoke execute on function public._facturas_ok(public.jornadas), public._puede_ver(public.usuarios, public.jornadas),
  public._facturas_json(public.jornadas), public._ruta_json(public.jornadas) from public, anon, authenticated;
revoke execute on function public.estado(uuid), public.iniciar_jornada(uuid, text, text, text),
  public.eliminar_factura(uuid, uuid), public.reabrir_jornada(uuid, text) from public, authenticated;
grant execute on function public.estado(uuid), public.iniciar_jornada(uuid, text, text, text),
  public.eliminar_factura(uuid, uuid), public.reabrir_jornada(uuid, text) to anon;
