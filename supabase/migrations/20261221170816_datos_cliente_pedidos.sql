-- Migración aplicada en Supabase (proyecto rutas) — versión 20261221170816
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

-- Fase 3, parte A (21-12-2026): datos del cliente en cada pedido.
--
-- Decisión del usuario: mientras la empresa aprueba el proyecto, el conductor y el auxiliar
-- escriben el nombre, la dirección y el celular o teléfono del cliente al registrar el pedido.
-- Cuando la empresa apruebe, estos datos llegarán solos desde su base de clientes.
-- Los tres datos son opcionales (no frenan el registro en la calle) y el servidor los limpia y
-- valida. Las funciones reciben un parámetro nuevo p_cliente con valor por defecto, así que la
-- versión publicada de la página sigue funcionando mientras se publica la nueva.

alter table public.pedidos add column if not exists cliente_nombre text;
alter table public.pedidos add column if not exists cliente_direccion text;
alter table public.pedidos add column if not exists cliente_telefono text;
alter table public.pedidos add constraint pedidos_cliente_largos check (
  coalesce(length(cliente_nombre), 0) <= 80
  and coalesce(length(cliente_direccion), 0) <= 160
  and (cliente_telefono is null or cliente_telefono ~ '^\d{7,10}$'));

-- Limpia y valida los datos del cliente que llegan de la página: {nombre, direccion, telefono}.
-- Devuelve null en cada dato vacío.
create or replace function public._cliente(p jsonb) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare v_nom text; v_dir text; v_tel text;
begin
  v_nom := nullif(btrim(regexp_replace(coalesce(p->>'nombre', ''), '\s+', ' ', 'g')), '');
  v_dir := nullif(btrim(regexp_replace(coalesce(p->>'direccion', ''), '\s+', ' ', 'g')), '');
  v_tel := nullif(regexp_replace(coalesce(p->>'telefono', ''), '\D', '', 'g'), '');
  if length(v_nom) > 80 then raise exception 'El nombre del cliente es muy largo (máximo 80 letras)'; end if;
  if length(v_dir) > 160 then raise exception 'La dirección es muy larga (máximo 160 letras)'; end if;
  if v_tel is not null and length(v_tel) not between 7 and 10 then
    raise exception 'El teléfono del cliente debe tener entre 7 y 10 dígitos'; end if;
  return jsonb_build_object('nombre', v_nom, 'direccion', v_dir, 'telefono', v_tel);
end $$;

-- El pedido en JSON (lista, historial de cambios y Excel) ahora incluye el cliente.
create or replace function public._pedido_json(p public.pedidos) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object('tipo',p.tipo,'numero',p.numero,'descripcion',p.descripcion,'cantidad',p.cantidad,
    'valor_unitario',p.valor_unitario,'valor',p.valor,'metodo',p.metodo,'pagos',p.pagos,
    'cliente_nombre',p.cliente_nombre,'cliente_direccion',p.cliente_direccion,'cliente_telefono',p.cliente_telefono)
$$;

drop function if exists public.agregar_pedido(uuid,text,bigint,text,jsonb);
create or replace function public.agregar_pedido(p_token uuid, p_numero text, p_valor bigint, p_metodo text,
  p_pagos jsonb default null, p_cliente jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos; pg jsonb; cl jsonb;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; solo el administrador puede modificarla'; end if;
  p_numero := btrim(coalesce(p_numero,''));
  if p_numero = '' then raise exception 'Escribe el número de pedido'; end if;
  if coalesce(p_valor,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
  pg := public._reparto(p_metodo, p_valor, p_pagos);
  cl := public._cliente(p_cliente);
  if exists (select 1 from public.pedidos where jornada_id = j.id and numero = p_numero and not anulado) then
    raise exception 'El pedido % ya está registrado', p_numero; end if;
  insert into public.pedidos (jornada_id, numero, valor, valor_unitario, metodo, pagos, cliente_nombre, cliente_direccion, cliente_telefono)
  values (j.id, p_numero, p_valor, p_valor, p_metodo, pg, cl->>'nombre', cl->>'direccion', cl->>'telefono') returning * into p;
  insert into public.historial (pedido_id, usuario_id, accion, despues) values (p.id, u.id, 'creado', public._pedido_json(p));
  return public.estado(p_token);
end $$;

drop function if exists public.agregar_especial(uuid,text,int,bigint,text,jsonb);
create or replace function public.agregar_especial(p_token uuid, p_descripcion text, p_cantidad int, p_valor_unitario bigint,
  p_metodo text, p_pagos jsonb default null, p_cliente jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos; pg jsonb; cl jsonb;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; solo el administrador puede modificarla'; end if;
  p_descripcion := btrim(regexp_replace(coalesce(p_descripcion,''), '\s+', ' ', 'g'));
  if p_descripcion = '' then raise exception 'Escribe qué producto es (por ejemplo, Ancheta)'; end if;
  if coalesce(p_cantidad,0) <= 0 then raise exception 'La cantidad debe ser mayor que cero'; end if;
  if coalesce(p_valor_unitario,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
  pg := public._reparto(p_metodo, p_cantidad * p_valor_unitario, p_pagos);
  cl := public._cliente(p_cliente);
  insert into public.pedidos (jornada_id, tipo, descripcion, cantidad, valor_unitario, valor, metodo, pagos, cliente_nombre, cliente_direccion, cliente_telefono)
  values (j.id, 'especial', p_descripcion, p_cantidad, p_valor_unitario, p_cantidad * p_valor_unitario, p_metodo, pg,
    cl->>'nombre', cl->>'direccion', cl->>'telefono') returning * into p;
  insert into public.historial (pedido_id, usuario_id, accion, despues) values (p.id, u.id, 'creado', public._pedido_json(p));
  return public.estado(p_token);
end $$;

-- p_cliente null = no cambia los datos del cliente (así sigue funcionando la página anterior).
drop function if exists public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb);
create or replace function public.editar_pedido(p_token uuid, p_pedido uuid, p_numero text, p_valor bigint, p_metodo text,
  p_anular boolean default false, p_codigo text default null, p_descripcion text default null, p_cantidad int default null,
  p_pagos jsonb default null, p_cliente jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; p public.pedidos; n public.pedidos; j public.jornadas; c public.jornadas; v_aut text; w bigint; cl jsonb;
begin
  u := public._usuario(p_token);
  select * into p from public.pedidos where id = p_pedido;
  if p.id is null then raise exception 'Pedido no encontrado'; end if;
  select * into j from public.jornadas where id = p.jornada_id;
  if not (u.rol = 'admin' or u.es_admin) then
    if j.usuario_id <> u.id then raise exception 'Solo puedes editar tus propios pedidos'; end if;
    if j.cerrada then raise exception 'La jornada está cerrada; solo el administrador puede modificarla'; end if;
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
    if coalesce(p_valor,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
    n.metodo := p_metodo;
    if p.tipo = 'especial' then
      n.descripcion := btrim(regexp_replace(coalesce(p_descripcion,''), '\s+', ' ', 'g'));
      if n.descripcion = '' then raise exception 'Escribe qué producto es'; end if;
      if coalesce(p_cantidad,0) <= 0 then raise exception 'La cantidad debe ser mayor que cero'; end if;
      n.cantidad := p_cantidad; n.valor_unitario := p_valor; n.valor := p_cantidad * p_valor;
    else
      n.numero := btrim(coalesce(p_numero,''));
      if n.numero = '' then raise exception 'Escribe el número de pedido'; end if;
      if exists (select 1 from public.pedidos where jornada_id = j.id and numero = n.numero and not anulado and id <> p.id) then
        raise exception 'El pedido % ya está registrado', n.numero; end if;
      n.valor := p_valor; n.valor_unitario := p_valor;
    end if;
    n.pagos := public._reparto(p_metodo, n.valor, p_pagos);
    if p_cliente is not null then
      cl := public._cliente(p_cliente);
      n.cliente_nombre := cl->>'nombre'; n.cliente_direccion := cl->>'direccion'; n.cliente_telefono := cl->>'telefono';
    end if;
  end if;
  insert into public.historial (pedido_id, usuario_id, accion, antes, despues, autorizado_por)
  values (p.id, u.id, case when p_anular then 'anulado' else 'editado' end, public._pedido_json(p),
    case when p_anular then null else public._pedido_json(n) end, v_aut);
  if p_anular then
    update public.pedidos set anulado = true, ediciones = ediciones + 1, actualizado = now() where id = p.id;
  else
    update public.pedidos set numero = n.numero, descripcion = n.descripcion, cantidad = n.cantidad, valor_unitario = n.valor_unitario,
      valor = n.valor, metodo = n.metodo, pagos = n.pagos, cliente_nombre = n.cliente_nombre,
      cliente_direccion = n.cliente_direccion, cliente_telefono = n.cliente_telefono,
      ediciones = ediciones + 1, actualizado = now() where id = p.id;
  end if;
  return jsonb_build_object('ok', true);
end $$;

-- Permisos: Supabase deja ejecutar cada función nueva a todos (PUBLIC). Se cierran las internas y
-- se abren solo las que usa la página, igual que en las migraciones anteriores.
revoke execute on function public._cliente(jsonb), public._pedido_json(public.pedidos) from public, anon, authenticated;
revoke execute on function public.agregar_pedido(uuid,text,bigint,text,jsonb,jsonb),
  public.agregar_especial(uuid,text,int,bigint,text,jsonb,jsonb),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb,jsonb) from public, authenticated;
grant execute on function public.agregar_pedido(uuid,text,bigint,text,jsonb,jsonb),
  public.agregar_especial(uuid,text,int,bigint,text,jsonb,jsonb),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb,jsonb) to anon;
