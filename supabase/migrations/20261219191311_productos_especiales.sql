-- Migración aplicada en Supabase (proyecto cuentas-ruta) — versión 20261219191311
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

alter table public.pedidos alter column numero drop not null;
alter table public.pedidos add column if not exists tipo text not null default 'pedido' check (tipo in ('pedido','especial'));
alter table public.pedidos add column if not exists descripcion text;
alter table public.pedidos add column if not exists cantidad int not null default 1 check (cantidad > 0);
alter table public.pedidos add column if not exists valor_unitario bigint;
update public.pedidos set valor_unitario = valor where valor_unitario is null;
alter table public.pedidos add constraint pedidos_tipo_datos check (
  (tipo = 'pedido' and numero is not null) or (tipo = 'especial' and descripcion is not null));

create or replace function public._pedido_json(p public.pedidos) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object('tipo',p.tipo,'numero',p.numero,'descripcion',p.descripcion,'cantidad',p.cantidad,
    'valor_unitario',p.valor_unitario,'valor',p.valor,'metodo',p.metodo)
$$;

create or replace function public._jornada_json(j public.jornadas) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', j.id, 'fecha', j.fecha, 'rol', j.rol, 'ruta', j.ruta, 'placa', j.placa,
    'auxiliar_nombre', j.auxiliar_nombre, 'cerrada', j.cerrada, 'cerrada_en', j.cerrada_en, 'creada', j.creada,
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

create or replace function public.agregar_especial(p_token uuid, p_descripcion text, p_cantidad int, p_valor_unitario bigint, p_metodo text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; solo el administrador puede modificarla'; end if;
  p_descripcion := btrim(regexp_replace(coalesce(p_descripcion,''), '\s+', ' ', 'g'));
  if p_descripcion = '' then raise exception 'Escribe qué producto es (por ejemplo, Ancheta)'; end if;
  if coalesce(p_cantidad,0) <= 0 then raise exception 'La cantidad debe ser mayor que cero'; end if;
  if coalesce(p_valor_unitario,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
  if p_metodo not in ('Efectivo','Nequi') then raise exception 'Método de pago no válido'; end if;
  insert into public.pedidos (jornada_id, tipo, descripcion, cantidad, valor_unitario, valor, metodo)
  values (j.id, 'especial', p_descripcion, p_cantidad, p_valor_unitario, p_cantidad * p_valor_unitario, p_metodo) returning * into p;
  insert into public.historial (pedido_id, usuario_id, accion, despues) values (p.id, u.id, 'creado', public._pedido_json(p));
  return public.estado(p_token);
end $$;

create or replace function public.agregar_pedido(p_token uuid, p_numero text, p_valor bigint, p_metodo text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; solo el administrador puede modificarla'; end if;
  p_numero := btrim(coalesce(p_numero,''));
  if p_numero = '' then raise exception 'Escribe el número de pedido'; end if;
  if coalesce(p_valor,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
  if p_metodo not in ('Efectivo','Nequi') then raise exception 'Método de pago no válido'; end if;
  if exists (select 1 from public.pedidos where jornada_id = j.id and numero = p_numero and not anulado) then
    raise exception 'El pedido % ya está registrado', p_numero; end if;
  insert into public.pedidos (jornada_id, numero, valor, valor_unitario, metodo) values (j.id, p_numero, p_valor, p_valor, p_metodo) returning * into p;
  insert into public.historial (pedido_id, usuario_id, accion, despues) values (p.id, u.id, 'creado', public._pedido_json(p));
  return public.estado(p_token);
end $$;

drop function if exists public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text);
-- p_valor: para pedidos es el valor total; para productos especiales es el valor unitario
create or replace function public.editar_pedido(p_token uuid, p_pedido uuid, p_numero text, p_valor bigint, p_metodo text,
  p_anular boolean default false, p_codigo text default null, p_descripcion text default null, p_cantidad int default null)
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
    if p_metodo not in ('Efectivo','Nequi') then raise exception 'Método de pago no válido'; end if;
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
  end if;
  insert into public.historial (pedido_id, usuario_id, accion, antes, despues, autorizado_por)
  values (p.id, u.id, case when p_anular then 'anulado' else 'editado' end, public._pedido_json(p),
    case when p_anular then null else public._pedido_json(n) end, v_aut);
  if p_anular then
    update public.pedidos set anulado = true, ediciones = ediciones + 1, actualizado = now() where id = p.id;
  else
    update public.pedidos set numero = n.numero, descripcion = n.descripcion, cantidad = n.cantidad, valor_unitario = n.valor_unitario,
      valor = n.valor, metodo = n.metodo, ediciones = ediciones + 1, actualizado = now() where id = p.id;
  end if;
  return jsonb_build_object('ok', true);
end $$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.registrar(text,text,text,text,text), public.ingresar(text,text), public.salir(uuid),
  public.estado(uuid), public.iniciar_jornada(uuid,text,text,text), public.agregar_pedido(uuid,text,bigint,text),
  public.agregar_especial(uuid,text,int,bigint,text),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int), public.codigo_autorizacion(uuid),
  public.guardar_arqueo(uuid,jsonb,bigint), public.cerrar_jornada(uuid), public.mis_jornadas(uuid),
  public.ver_jornada(uuid,uuid), public.admin_reabrir(uuid,uuid) to anon;
