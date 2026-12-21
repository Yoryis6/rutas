-- Migración aplicada en Supabase (proyecto rutas) — versión 20261221183100
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

-- Fase 3 (21-12-2026): el conductor confirma a su auxiliar antes de que vea las facturas.
--
-- Correcciones de la revisión de seguridad del 21-12-2026 (decisión del usuario):
--   1) Cualquiera podía registrarse como auxiliar, iniciar jornada en una ruta y ver las facturas
--      (datos de los clientes). Ahora el auxiliar enlazado queda pendiente hasta que el conductor lo
--      confirme; sin confirmación no ve facturas, no las carga ni registra pedidos que tengan factura.
--      Ya confirmado, ve y carga facturas, pero no las cambia ni las quita (solo el conductor).
--   2) Al editar un pedido con factura se podía cambiar su valor: ahora el valor y el cliente salen
--      siempre de la factura.
--   3) Reabrir la jornada: la fila se bloquea (FOR UPDATE) mientras se revisa cada intento, para que
--      varios intentos al mismo tiempo no se salten el límite de 5.

alter table public.jornadas add column if not exists aux_confirmada boolean not null default false;

-- ¿Esta jornada puede usar las facturas de su ruta? El conductor siempre; el auxiliar, si su
-- conductor lo confirmó.
create or replace function public._facturas_ok(j public.jornadas) returns boolean
language sql stable set search_path = '' as $$
  select j.rol = 'conductor' or (j.conductor_jornada is not null and j.aux_confirmada)
$$;

create or replace function public._jornada_json(j public.jornadas) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', j.id, 'fecha', j.fecha, 'rol', j.rol, 'ruta', j.ruta, 'placa', j.placa,
    'auxiliar_nombre', j.auxiliar_nombre, 'cerrada', j.cerrada, 'cerrada_en', j.cerrada_en, 'creada', j.creada,
    'aux_confirmada', j.aux_confirmada,
    'usuario', (select jsonb_build_object('nombre', u.nombre, 'cedula', u.cedula, 'celular', u.celular) from public.usuarios u where u.id = j.usuario_id),
    'pedidos', coalesce((select jsonb_agg(public._pedido_json(p) || jsonb_build_object('id',p.id,
        'anulado',p.anulado,'ediciones',p.ediciones,'creado',p.creado,'actualizado',p.actualizado) order by p.creado)
        from public.pedidos p where p.jornada_id = j.id), '[]'::jsonb),
    'arqueo', (select jsonb_build_object('cantidades',a.cantidades,'monedas',a.monedas,'actualizado',a.actualizado) from public.arqueos a where a.jornada_id = j.id),
    'historial', coalesce((select jsonb_agg(jsonb_build_object('fecha',h.fecha,'accion',h.accion,'antes',h.antes,'despues',h.despues,
        'autorizado_por',h.autorizado_por,'por',(select u2.nombre from public.usuarios u2 where u2.id = h.usuario_id)) order by h.fecha)
        from public.historial h join public.pedidos p2 on p2.id = h.pedido_id where p2.jornada_id = j.id), '[]'::jsonb),
    'sugerencias', coalesce((select jsonb_agg(d order by d) from (select distinct p3.descripcion d from public.pedidos p3
        join public.jornadas j3 on j3.id = p3.jornada_id where j3.usuario_id = j.usuario_id and p3.tipo = 'especial') s), '[]'::jsonb)
  )
$$;

create or replace function public.estado(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; c public.jornadas; res jsonb;
begin
  u := public._usuario(p_token);
  res := jsonb_build_object('usuario', jsonb_build_object('nombre',u.nombre,'cedula',u.cedula,'celular',u.celular,'rol',u.rol,
           'admin', (u.rol = 'admin' or u.es_admin)), 'hoy', public._hoy(),
           'metodos', (select jsonb_agg(nombre order by orden) from public.metodos_pago where activo));
  if u.rol = 'admin' then return res; end if;
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then return res; end if;
  res := res || jsonb_build_object('jornada', public._jornada_json(j),
    'facturas', case when public._facturas_ok(j) then public._facturas_json(j) else '[]'::jsonb end,
    'facturas_ok', public._facturas_ok(j));
  if j.rol = 'conductor' then
    res := res || jsonb_build_object('auxiliares', coalesce((select jsonb_agg(public._jornada_json(a) order by a.creada)
      from public.jornadas a where a.conductor_jornada = j.id), '[]'::jsonb));
  else
    select * into c from public.jornadas where id = j.conductor_jornada;
    if c.id is not null then
      res := res || jsonb_build_object('conductor', jsonb_build_object('placa', c.placa, 'ruta', c.ruta,
        'nombre', (select nombre from public.usuarios where id = c.usuario_id)));
    end if;
  end if;
  return res;
end $$;

-- El conductor confirma o rechaza al auxiliar que se enlazó a su jornada de hoy. Rechazar lo desenlaza.
create or replace function public.confirmar_auxiliar(p_token uuid, p_jornada uuid, p_acepta boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; c public.jornadas;
begin
  u := public._usuario(p_token);
  select * into c from public.jornadas where usuario_id = u.id and fecha = public._hoy() and rol = 'conductor';
  if c.id is null then raise exception 'Solo el conductor con jornada de hoy confirma a su auxiliar'; end if;
  if not exists (select 1 from public.jornadas where id = p_jornada and conductor_jornada = c.id and rol = 'auxiliar') then
    raise exception 'Ese auxiliar no está enlazado a tu jornada'; end if;
  if coalesce(p_acepta, false) then
    update public.jornadas set aux_confirmada = true where id = p_jornada;
  else
    update public.jornadas set aux_confirmada = false, conductor_jornada = null where id = p_jornada;
  end if;
  return public.estado(p_token);
end $$;

create or replace function public.agregar_factura(p_token uuid, p_numero text, p_valor bigint, p_cliente jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; cl jsonb; v_id uuid;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if not public._facturas_ok(j) then raise exception 'Pide al conductor que te confirme como su auxiliar para cargar facturas'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; ya no se pueden cargar facturas'; end if;
  p_numero := btrim(coalesce(p_numero,''));
  if p_numero = '' then raise exception 'Escribe el número de pedido de la factura'; end if;
  if length(p_numero) > 30 then raise exception 'El número de pedido es muy largo'; end if;
  if coalesce(p_valor,0) <= 0 then raise exception 'El valor de la factura debe ser mayor que cero'; end if;
  cl := public._cliente(p_cliente);
  insert into public.facturas (fecha, ruta, numero, valor, negocio, encargado, direccion, telefono, cargada_por)
  values (j.fecha, j.ruta, p_numero, p_valor, cl->>'negocio', cl->>'nombre', cl->>'direccion', cl->>'telefono', u.id)
  on conflict (fecha, ruta, numero) do nothing
  returning id into v_id;
  if v_id is null then raise exception 'La factura % ya estaba cargada en la ruta; se deja la primera', p_numero; end if;
  return public.estado(p_token);
end $$;

-- Quitar una factura: solo el conductor de la ruta, y solo si todavía no se registró como pedido.
create or replace function public.eliminar_factura(p_token uuid, p_factura uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; f public.facturas;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.rol <> 'conductor' then raise exception 'Solo el conductor puede quitar facturas'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada'; end if;
  select * into f from public.facturas where id = p_factura;
  if f.id is null or f.fecha <> j.fecha or f.ruta <> j.ruta then raise exception 'Esa factura no es de tu ruta de hoy'; end if;
  if exists (select 1 from public.pedidos p join public.jornadas jj on jj.id = p.jornada_id
      where jj.fecha = f.fecha and jj.ruta = f.ruta and p.numero = f.numero and not p.anulado) then
    raise exception 'La factura % ya se registró como pedido; no se puede quitar', f.numero; end if;
  delete from public.facturas where id = f.id;
  return public.estado(p_token);
end $$;

create or replace function public.agregar_pedido(p_token uuid, p_numero text, p_valor bigint, p_metodo text,
  p_pagos jsonb default null, p_cliente jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos; f public.facturas; pg jsonb; cl jsonb; quien text;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; reábrela con autorización del conductor'; end if;
  p_numero := btrim(coalesce(p_numero,''));
  if p_numero = '' then raise exception 'Escribe el número de pedido'; end if;
  select * into f from public.facturas where fecha = j.fecha and ruta = j.ruta and numero = p_numero;
  if f.id is not null then
    if not public._facturas_ok(j) then
      raise exception 'Ese pedido tiene factura en la ruta. Pide al conductor que te confirme como su auxiliar.'; end if;
    p_valor := f.valor;
    cl := jsonb_build_object('negocio', f.negocio, 'nombre', f.encargado, 'direccion', f.direccion, 'telefono', f.telefono);
  else
    cl := public._cliente(p_cliente);
  end if;
  if coalesce(p_valor,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
  select us.nombre into quien from public.pedidos pp join public.jornadas jj on jj.id = pp.jornada_id join public.usuarios us on us.id = jj.usuario_id
   where jj.fecha = j.fecha and jj.ruta = j.ruta and pp.numero = p_numero and not pp.anulado limit 1;
  if quien is not null then raise exception 'El pedido % ya lo registró % en esta ruta', p_numero, quien; end if;
  pg := public._reparto(p_metodo, p_valor, p_pagos);
  insert into public.pedidos (jornada_id, numero, valor, valor_unitario, metodo, pagos,
    cliente_negocio, cliente_nombre, cliente_direccion, cliente_telefono)
  values (j.id, p_numero, p_valor, p_valor, p_metodo, pg, cl->>'negocio', cl->>'nombre', cl->>'direccion', cl->>'telefono')
  returning * into p;
  insert into public.historial (pedido_id, usuario_id, accion, despues) values (p.id, u.id, 'creado', public._pedido_json(p));
  return public.estado(p_token);
end $$;

create or replace function public.editar_pedido(p_token uuid, p_pedido uuid, p_numero text, p_valor bigint, p_metodo text,
  p_anular boolean default false, p_codigo text default null, p_descripcion text default null, p_cantidad int default null,
  p_pagos jsonb default null, p_cliente jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; p public.pedidos; n public.pedidos; j public.jornadas; c public.jornadas; f public.facturas;
  v_aut text; w bigint; cl jsonb;
begin
  u := public._usuario(p_token);
  select * into p from public.pedidos where id = p_pedido;
  if p.id is null then raise exception 'Pedido no encontrado'; end if;
  select * into j from public.jornadas where id = p.jornada_id;
  if not (u.rol = 'admin' or u.es_admin) then
    if j.usuario_id <> u.id then raise exception 'Solo puedes editar tus propios pedidos'; end if;
    if j.cerrada then raise exception 'La jornada está cerrada; reábrela con autorización del conductor'; end if;
    if p.anulado then raise exception 'Este pedido ya fue anulado'; end if;
    if p.ediciones >= 1 then
      if j.rol = 'conductor' then raise exception 'Ya editaste este pedido una vez. Pide al administrador que lo corrija.'; end if;
      select * into c from public.jornadas where id = j.conductor_jornada;
      if c.id is null then raise exception 'No estás enlazado a un conductor; no se puede autorizar la edición'; end if;
      w := floor(extract(epoch from now()) / 30)::bigint;
      if coalesce(p_codigo,'') not in (public._codigo(c.secreto, w), public._codigo(c.secreto, w - 1)) then
        raise exception 'CODIGO: Código de autorización incorrecto o vencido'; end if;
      v_aut := 'Conductor: ' || (select nombre from public.usuarios where id = c.usuario_id);
    end if;
  else
    v_aut := 'Administrador: ' || u.nombre;
  end if;
  n := p;
  if not coalesce(p_anular,false) then
    n.metodo := p_metodo;
    if p.tipo = 'especial' then
      if coalesce(p_valor,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
      n.descripcion := btrim(regexp_replace(coalesce(p_descripcion,''), '\s+', ' ', 'g'));
      if n.descripcion = '' then raise exception 'Escribe qué producto es'; end if;
      if coalesce(p_cantidad,0) <= 0 then raise exception 'La cantidad debe ser mayor que cero'; end if;
      n.cantidad := p_cantidad; n.valor_unitario := p_valor; n.valor := p_cantidad * p_valor;
    else
      n.numero := btrim(coalesce(p_numero,''));
      if n.numero = '' then raise exception 'Escribe el número de pedido'; end if;
      if exists (select 1 from public.pedidos pp join public.jornadas jj on jj.id = pp.jornada_id
          where jj.fecha = j.fecha and jj.ruta = j.ruta and pp.numero = n.numero and not pp.anulado and pp.id <> p.id) then
        raise exception 'El pedido % ya está registrado en esta ruta', n.numero; end if;
      -- Con factura, el valor y el cliente salen de la factura (no se pueden cambiar).
      select * into f from public.facturas where fecha = j.fecha and ruta = j.ruta and numero = n.numero;
      if f.id is not null then
        if not (u.rol = 'admin' or u.es_admin) and not public._facturas_ok(j) then
          raise exception 'Ese pedido tiene factura en la ruta. Pide al conductor que te confirme como su auxiliar.'; end if;
        n.valor := f.valor; n.valor_unitario := f.valor;
        n.cliente_negocio := f.negocio; n.cliente_nombre := f.encargado;
        n.cliente_direccion := f.direccion; n.cliente_telefono := f.telefono;
      else
        if coalesce(p_valor,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
        n.valor := p_valor; n.valor_unitario := p_valor;
      end if;
    end if;
    n.pagos := public._reparto(p_metodo, n.valor, p_pagos);
    if p_cliente is not null and f.id is null then
      cl := public._cliente(p_cliente);
      n.cliente_negocio := cl->>'negocio'; n.cliente_nombre := cl->>'nombre';
      n.cliente_direccion := cl->>'direccion'; n.cliente_telefono := cl->>'telefono';
    end if;
  end if;
  insert into public.historial (pedido_id, usuario_id, accion, antes, despues, autorizado_por)
  values (p.id, u.id, case when p_anular then 'anulado' else 'editado' end, public._pedido_json(p),
    case when p_anular then null else public._pedido_json(n) end, v_aut);
  if p_anular then
    update public.pedidos set anulado = true, ediciones = ediciones + 1, actualizado = now() where id = p.id;
  else
    update public.pedidos set numero = n.numero, descripcion = n.descripcion, cantidad = n.cantidad, valor_unitario = n.valor_unitario,
      valor = n.valor, metodo = n.metodo, pagos = n.pagos, cliente_negocio = n.cliente_negocio, cliente_nombre = n.cliente_nombre,
      cliente_direccion = n.cliente_direccion, cliente_telefono = n.cliente_telefono,
      ediciones = ediciones + 1, actualizado = now() where id = p.id;
  end if;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.reabrir_jornada(p_token uuid, p_autorizacion text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; c public.jornadas; w bigint; ok boolean; v_aut text;
begin
  u := public._usuario(p_token);
  -- FOR UPDATE: los intentos simultáneos esperan en fila y cada uno ve el contador ya actualizado.
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy() for update;
  if j.id is null then raise exception 'No tienes jornada hoy'; end if;
  if not j.cerrada then return public.estado(p_token); end if;
  if j.reab_bloqueo is not null and j.reab_bloqueo > now() then
    return jsonb_build_object('error', 'Demasiados intentos. Espera 10 minutos.'); end if;
  if j.rol = 'conductor' then
    ok := u.pin_hash = extensions.crypt(coalesce(p_autorizacion,''), u.pin_hash);
    v_aut := 'Conductor: ' || u.nombre;
  else
    select * into c from public.jornadas where id = j.conductor_jornada;
    if c.id is null then
      return jsonb_build_object('error', 'No estás enlazado a un conductor; pide al administrador que la reabra.'); end if;
    w := floor(extract(epoch from now()) / 30)::bigint;
    ok := coalesce(p_autorizacion,'') in (public._codigo(c.secreto, w), public._codigo(c.secreto, w - 1));
    v_aut := 'Conductor: ' || (select nombre from public.usuarios where id = c.usuario_id);
  end if;
  if not ok then
    update public.jornadas set
      reab_bloqueo = case when reab_intentos + 1 >= 5 then now() + interval '10 minutes' else reab_bloqueo end,
      reab_intentos = case when reab_intentos + 1 >= 5 then 0 else reab_intentos + 1 end
    where id = j.id;
    return jsonb_build_object('error', case when j.rol = 'conductor' then 'PIN incorrecto' else 'Código del conductor incorrecto o vencido' end);
  end if;
  update public.jornadas set cerrada = false, cerrada_en = null, reabierta_en = now(), reabierta_por = v_aut,
    reab_intentos = 0, reab_bloqueo = null where id = j.id;
  return public.estado(p_token);
end $$;

-- Permisos: las funciones internas cerradas; las de la página, solo para anon (la clave publicable).
revoke execute on function public._facturas_ok(public.jornadas), public._jornada_json(public.jornadas) from public, anon, authenticated;
revoke execute on function public.estado(uuid), public.confirmar_auxiliar(uuid,uuid,boolean),
  public.agregar_factura(uuid,text,bigint,jsonb), public.eliminar_factura(uuid,uuid),
  public.agregar_pedido(uuid,text,bigint,text,jsonb,jsonb),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb,jsonb), public.reabrir_jornada(uuid,text) from public, authenticated;
grant execute on function public.estado(uuid), public.confirmar_auxiliar(uuid,uuid,boolean),
  public.agregar_factura(uuid,text,bigint,jsonb), public.eliminar_factura(uuid,uuid),
  public.agregar_pedido(uuid,text,bigint,text,jsonb,jsonb),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb,jsonb), public.reabrir_jornada(uuid,text) to anon;
