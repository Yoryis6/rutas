-- Migración aplicada en Supabase (proyecto cuentas-ruta) — versión 20261219192754
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

create table if not exists public.metodos_pago (
  nombre text primary key,
  orden int not null,
  activo boolean not null default true
);
alter table public.metodos_pago enable row level security;
insert into public.metodos_pago (nombre, orden) values ('Efectivo',0),('Nequi',1),('Bold',2),('Daviplata',3),('Bancolombia',4)
on conflict (nombre) do nothing;

alter table public.pedidos add column if not exists pagos jsonb not null default '{}'::jsonb;
update public.pedidos set pagos = jsonb_strip_nulls(jsonb_build_object('Efectivo', nullif(pago_efectivo,0), 'Nequi', nullif(pago_nequi,0)));
alter table public.pedidos drop constraint if exists pedidos_pago_cuadra;
alter table public.pedidos drop constraint if exists pedidos_metodo_check;
alter table public.pedidos drop column if exists pago_efectivo;
alter table public.pedidos drop column if exists pago_nequi;

create or replace function public._suma_pagos(p jsonb) returns bigint language sql immutable set search_path = '' as $$
  select coalesce(sum(value::bigint),0)::bigint from jsonb_each_text(p)
$$;
alter table public.pedidos add constraint pedidos_pagos_cuadran check (public._suma_pagos(pagos) = valor);

drop function if exists public._reparto(text,bigint,bigint);
-- Devuelve cuánto se pagó por cada método. En 'Mixto', p_pagos trae lo pagado por billeteras y el resto va a Efectivo.
create or replace function public._reparto(p_metodo text, p_valor bigint, p_pagos jsonb) returns jsonb
language plpgsql stable set search_path = '' as $$
declare k text; v text; res jsonb := '{}'::jsonb; total bigint := 0; ef bigint;
begin
  if p_metodo = 'Mixto' then
    for k, v in select key, value from jsonb_each_text(coalesce(p_pagos,'{}'::jsonb)) loop
      if k = 'Efectivo' then continue; end if;
      if not exists (select 1 from public.metodos_pago where nombre = k and activo) then raise exception 'Método de pago no válido: %', k; end if;
      if v !~ '^\d+$' then raise exception 'Valor no válido para %', k; end if;
      if v::bigint > 0 then res := res || jsonb_build_object(k, v::bigint); total := total + v::bigint; end if;
    end loop;
    if total = 0 then raise exception 'En pago mixto escribe cuánto se pagó por cada billetera'; end if;
    ef := p_valor - total;
    if ef < 0 then raise exception 'Lo pagado por billeteras supera el valor del pedido'; end if;
    if ef > 0 then res := res || jsonb_build_object('Efectivo', ef); end if;
    if (select count(*) from jsonb_object_keys(res)) < 2 then
      raise exception 'Un pago mixto necesita al menos dos métodos; si fue todo por una billetera, elige esa billetera'; end if;
    return res;
  end if;
  if not exists (select 1 from public.metodos_pago where nombre = p_metodo and activo) then raise exception 'Método de pago no válido'; end if;
  return jsonb_build_object(p_metodo, p_valor);
end $$;

create or replace function public._pedido_json(p public.pedidos) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object('tipo',p.tipo,'numero',p.numero,'descripcion',p.descripcion,'cantidad',p.cantidad,
    'valor_unitario',p.valor_unitario,'valor',p.valor,'metodo',p.metodo,'pagos',p.pagos)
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
  res := res || jsonb_build_object('jornada', public._jornada_json(j));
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

drop function if exists public.agregar_pedido(uuid,text,bigint,text,bigint);
create or replace function public.agregar_pedido(p_token uuid, p_numero text, p_valor bigint, p_metodo text, p_pagos jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos; pg jsonb;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; solo el administrador puede modificarla'; end if;
  p_numero := btrim(coalesce(p_numero,''));
  if p_numero = '' then raise exception 'Escribe el número de pedido'; end if;
  if coalesce(p_valor,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
  pg := public._reparto(p_metodo, p_valor, p_pagos);
  if exists (select 1 from public.pedidos where jornada_id = j.id and numero = p_numero and not anulado) then
    raise exception 'El pedido % ya está registrado', p_numero; end if;
  insert into public.pedidos (jornada_id, numero, valor, valor_unitario, metodo, pagos)
  values (j.id, p_numero, p_valor, p_valor, p_metodo, pg) returning * into p;
  insert into public.historial (pedido_id, usuario_id, accion, despues) values (p.id, u.id, 'creado', public._pedido_json(p));
  return public.estado(p_token);
end $$;

drop function if exists public.agregar_especial(uuid,text,int,bigint,text,bigint);
create or replace function public.agregar_especial(p_token uuid, p_descripcion text, p_cantidad int, p_valor_unitario bigint, p_metodo text, p_pagos jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos; pg jsonb;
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
  insert into public.pedidos (jornada_id, tipo, descripcion, cantidad, valor_unitario, valor, metodo, pagos)
  values (j.id, 'especial', p_descripcion, p_cantidad, p_valor_unitario, p_cantidad * p_valor_unitario, p_metodo, pg) returning * into p;
  insert into public.historial (pedido_id, usuario_id, accion, despues) values (p.id, u.id, 'creado', public._pedido_json(p));
  return public.estado(p_token);
end $$;

drop function if exists public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,bigint);
create or replace function public.editar_pedido(p_token uuid, p_pedido uuid, p_numero text, p_valor bigint, p_metodo text,
  p_anular boolean default false, p_codigo text default null, p_descripcion text default null, p_cantidad int default null, p_pagos jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; p public.pedidos; n public.pedidos; j public.jornadas; c public.jornadas; v_aut text; w bigint;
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
  end if;
  insert into public.historial (pedido_id, usuario_id, accion, antes, despues, autorizado_por)
  values (p.id, u.id, case when p_anular then 'anulado' else 'editado' end, public._pedido_json(p),
    case when p_anular then null else public._pedido_json(n) end, v_aut);
  if p_anular then
    update public.pedidos set anulado = true, ediciones = ediciones + 1, actualizado = now() where id = p.id;
  else
    update public.pedidos set numero = n.numero, descripcion = n.descripcion, cantidad = n.cantidad, valor_unitario = n.valor_unitario,
      valor = n.valor, metodo = n.metodo, pagos = n.pagos, ediciones = ediciones + 1, actualizado = now() where id = p.id;
  end if;
  return jsonb_build_object('ok', true);
end $$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.registrar(text,text,text,text,text), public.ingresar(text,text), public.salir(uuid),
  public.estado(uuid), public.iniciar_jornada(uuid,text,text,text), public.agregar_pedido(uuid,text,bigint,text,jsonb),
  public.agregar_especial(uuid,text,int,bigint,text,jsonb),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb), public.codigo_autorizacion(uuid),
  public.guardar_arqueo(uuid,jsonb,bigint), public.cerrar_jornada(uuid), public.mis_jornadas(uuid),
  public.ver_jornada(uuid,uuid), public.admin_reabrir(uuid,uuid) to anon;
