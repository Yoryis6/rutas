-- Migración aplicada en Supabase (proyecto rutas) — versión 20261222135802
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

-- Fase 3 (22-12-2026): devoluciones y cambios imprevistos en la entrega.
--
-- Decisiones del usuario (22-12-2026):
--   * Devolución: se anota el pedido, el producto y el valor devuelto. Lo que se cobra baja:
--     cobro neto = valor de la factura − devoluciones. La factura conserva su valor.
--   * Cambio: se anota el producto que sale, el que entra y su valor, para control. El cobro no cambia.
--   * Los registran el conductor y el auxiliar, cada uno en sus propios pedidos, sin código.
--   * El arqueo y el Excel muestran el valor de la factura, las devoluciones, el neto y el gran total.
-- El pago del pedido se ajusta solo: con un único método queda en el neto; en mixto, la devolución
-- se descuenta del efectivo (si no alcanza, primero se corrige el pago del pedido).

alter table public.pedidos add column if not exists devuelto bigint not null default 0;
alter table public.pedidos add constraint pedidos_devuelto_valido check (devuelto >= 0 and devuelto <= valor);
-- Los pagos cuadran con lo que se cobra (el neto), ya no con el valor completo de la factura.
alter table public.pedidos drop constraint pedidos_pagos_cuadran;
alter table public.pedidos add constraint pedidos_pagos_cuadran check (public._suma_pagos(pagos) = valor - devuelto);

create table public.novedades (
  id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null references public.pedidos(id) on delete cascade,
  tipo text not null check (tipo in ('devolucion', 'cambio')),
  producto text not null check (length(producto) between 1 and 80),
  producto_nuevo text check (length(producto_nuevo) <= 80),
  valor bigint not null check (valor > 0),
  usuario_id uuid not null references public.usuarios(id),
  creada timestamptz not null default now(),
  check (tipo = 'devolucion' or producto_nuevo is not null)
);
create index if not exists novedades_pedido on public.novedades (pedido_id);
-- Igual que las demás tablas: RLS sin reglas y sin permisos directos. Todo pasa por funciones.
alter table public.novedades enable row level security;
revoke all on table public.novedades from anon, authenticated;

-- El pedido incluye lo devuelto y sus novedades (para la lista, el historial y el Excel).
create or replace function public._pedido_json(p public.pedidos) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('tipo',p.tipo,'numero',p.numero,'descripcion',p.descripcion,'cantidad',p.cantidad,
    'valor_unitario',p.valor_unitario,'valor',p.valor,'devuelto',p.devuelto,'metodo',p.metodo,'pagos',p.pagos,
    'cliente_negocio',p.cliente_negocio,'cliente_nombre',p.cliente_nombre,'cliente_direccion',p.cliente_direccion,
    'cliente_telefono',p.cliente_telefono,
    'novedades', coalesce((select jsonb_agg(jsonb_build_object('id',nv.id,'tipo',nv.tipo,'producto',nv.producto,
        'producto_nuevo',nv.producto_nuevo,'valor',nv.valor,'creada',nv.creada,
        'por',(select u.nombre from public.usuarios u where u.id = nv.usuario_id)) order by nv.creada)
      from public.novedades nv where nv.pedido_id = p.id), '[]'::jsonb))
$$;

-- Pago de un pedido para un valor neto: con un único método, todo en ese método; en mixto se
-- conserva lo de billeteras y el efectivo es el resto. Neto 0 (todo devuelto): sin pagos.
create or replace function public._pago_neto(p_metodo text, p_pagos jsonb, p_neto bigint) returns jsonb
language plpgsql stable set search_path = '' as $$
declare dig bigint;
begin
  if p_neto <= 0 then return '{}'::jsonb; end if;
  if p_metodo <> 'Mixto' then return jsonb_build_object(p_metodo, p_neto); end if;
  select coalesce(sum(value::bigint), 0) into dig from jsonb_each_text(coalesce(p_pagos,'{}'::jsonb)) where key <> 'Efectivo';
  if dig > p_neto then
    raise exception 'En este pedido mixto lo pagado por billeteras supera el nuevo valor; primero edita el pago del pedido'; end if;
  return (coalesce(p_pagos,'{}'::jsonb) - 'Efectivo') || case when p_neto - dig > 0 then jsonb_build_object('Efectivo', p_neto - dig) else '{}'::jsonb end;
end $$;

-- Registrar una devolución o un cambio en un pedido propio de una jornada abierta.
create or replace function public.registrar_novedad(p_token uuid, p_pedido uuid, p_tipo text, p_producto text,
  p_producto_nuevo text default null, p_valor bigint default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos; n public.pedidos;
begin
  u := public._usuario(p_token);
  select * into p from public.pedidos where id = p_pedido for update;
  if p.id is null then raise exception 'Pedido no encontrado'; end if;
  select * into j from public.jornadas where id = p.jornada_id;
  if j.usuario_id <> u.id then raise exception 'Solo puedes registrar devoluciones y cambios en tus propios pedidos'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; reábrela con autorización del conductor'; end if;
  if p.anulado then raise exception 'Este pedido está anulado'; end if;
  if p_tipo not in ('devolucion', 'cambio') then raise exception 'Elige si es devolución o cambio'; end if;
  p_producto := btrim(regexp_replace(coalesce(p_producto,''), '\s+', ' ', 'g'));
  p_producto_nuevo := nullif(btrim(regexp_replace(coalesce(p_producto_nuevo,''), '\s+', ' ', 'g')), '');
  if p_producto = '' then raise exception 'Escribe el nombre del producto'; end if;
  if length(p_producto) > 80 or length(p_producto_nuevo) > 80 then raise exception 'El nombre del producto es muy largo (máximo 80 letras)'; end if;
  if coalesce(p_valor,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
  n := p;
  if p_tipo = 'devolucion' then
    if p_valor > p.valor - p.devuelto then
      raise exception 'Lo devuelto no puede superar lo que falta por cobrar (%)', p.valor - p.devuelto; end if;
    n.devuelto := p.devuelto + p_valor;
    n.pagos := public._pago_neto(p.metodo, p.pagos, n.valor - n.devuelto);
    update public.pedidos set devuelto = n.devuelto, pagos = n.pagos, actualizado = now() where id = p.id;
  else
    if p_producto_nuevo is null then raise exception 'Escribe el producto que se entrega a cambio'; end if;
  end if;
  insert into public.novedades (pedido_id, tipo, producto, producto_nuevo, valor, usuario_id)
  values (p.id, p_tipo, p_producto, case when p_tipo = 'cambio' then p_producto_nuevo end, p_valor, u.id);
  select * into n from public.pedidos where id = p.id;
  insert into public.historial (pedido_id, usuario_id, accion, antes, despues)
  values (p.id, u.id, p_tipo, public._pedido_json(p), public._pedido_json(n));
  return public.estado(p_token);
end $$;

-- Quitar una devolución o un cambio anotado por error (jornada abierta, pedido propio).
create or replace function public.quitar_novedad(p_token uuid, p_novedad uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos; n public.pedidos; nv public.novedades;
begin
  u := public._usuario(p_token);
  select * into nv from public.novedades where id = p_novedad;
  if nv.id is null then raise exception 'Esa devolución o cambio ya no existe'; end if;
  select * into p from public.pedidos where id = nv.pedido_id for update;
  select * into j from public.jornadas where id = p.jornada_id;
  if j.usuario_id <> u.id then raise exception 'Solo puedes quitar devoluciones y cambios de tus propios pedidos'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; reábrela con autorización del conductor'; end if;
  if p.anulado then raise exception 'Este pedido está anulado'; end if;
  if nv.tipo = 'devolucion' then
    update public.pedidos set devuelto = devuelto - nv.valor,
      pagos = public._pago_neto(p.metodo, p.pagos, p.valor - (p.devuelto - nv.valor)), actualizado = now() where id = p.id;
  end if;
  delete from public.novedades where id = nv.id;
  select * into n from public.pedidos where id = p.id;
  insert into public.historial (pedido_id, usuario_id, accion, antes, despues)
  values (p.id, u.id, case when nv.tipo = 'devolucion' then 'devolución quitada' else 'cambio quitado' end,
    public._pedido_json(p), public._pedido_json(n));
  return public.estado(p_token);
end $$;

-- Editar pedido: igual que antes, pero el pago se reparte sobre el neto (valor − devuelto).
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
    if n.valor < p.devuelto then
      raise exception 'El valor no puede ser menor que lo ya devuelto (%); quita primero la devolución', p.devuelto; end if;
    n.pagos := case when n.valor - p.devuelto > 0 then public._reparto(p_metodo, n.valor - p.devuelto, p_pagos) else '{}'::jsonb end;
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

-- Historial de jornadas: el total es lo cobrado (neto) y se agrega lo devuelto.
create or replace function public._fila_jornada(j public.jornadas, u public.usuarios) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id',j.id,'fecha',j.fecha,'rol',j.rol,'ruta',j.ruta,'cerrada',j.cerrada,
    'placa',j.placa,'propia',(j.usuario_id = u.id),
    'nombre',(select nombre from public.usuarios where id = j.usuario_id),
    'total',(select coalesce(sum(valor - devuelto),0) from public.pedidos where jornada_id = j.id and not anulado),
    'devuelto',(select coalesce(sum(devuelto),0) from public.pedidos where jornada_id = j.id and not anulado),
    'efectivo',(select coalesce(sum(coalesce((pagos->>'Efectivo')::bigint,0)),0) from public.pedidos where jornada_id = j.id and not anulado),
    'pedidos',(select count(*) from public.pedidos where jornada_id = j.id and not anulado))
$$;

-- Permisos: las funciones internas cerradas; las de la página, solo para anon (la clave publicable).
revoke execute on function public._pedido_json(public.pedidos), public._pago_neto(text,jsonb,bigint),
  public._fila_jornada(public.jornadas, public.usuarios) from public, anon, authenticated;
revoke execute on function public.registrar_novedad(uuid,uuid,text,text,text,bigint), public.quitar_novedad(uuid,uuid),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb,jsonb) from public, authenticated;
grant execute on function public.registrar_novedad(uuid,uuid,text,text,text,bigint), public.quitar_novedad(uuid,uuid),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb,jsonb) to anon;
