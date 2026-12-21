-- Migración aplicada en Supabase (proyecto cuentas-ruta) — versión 20261219192046
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

alter table public.pedidos drop constraint if exists pedidos_metodo_check;
alter table public.pedidos add constraint pedidos_metodo_check check (metodo in ('Efectivo','Nequi','Mixto'));
alter table public.pedidos add column if not exists pago_efectivo bigint not null default 0;
alter table public.pedidos add column if not exists pago_nequi bigint not null default 0;
update public.pedidos set pago_efectivo = case when metodo = 'Efectivo' then valor else 0 end,
                          pago_nequi = case when metodo = 'Nequi' then valor else 0 end;
alter table public.pedidos add constraint pedidos_pago_cuadra check (pago_efectivo >= 0 and pago_nequi >= 0 and pago_efectivo + pago_nequi = valor);

-- reparte el valor según el método; en Mixto p_nequi es lo pagado por Nequi y el resto va a efectivo
create or replace function public._reparto(p_metodo text, p_valor bigint, p_nequi bigint, out ef bigint, out nq bigint)
language plpgsql immutable set search_path = '' as $$
begin
  if p_metodo = 'Efectivo' then ef := p_valor; nq := 0;
  elsif p_metodo = 'Nequi' then ef := 0; nq := p_valor;
  elsif p_metodo = 'Mixto' then
    if coalesce(p_nequi,0) <= 0 or p_nequi >= p_valor then
      raise exception 'En pago mixto, lo pagado por Nequi debe ser mayor que cero y menor que el valor total'; end if;
    nq := p_nequi; ef := p_valor - p_nequi;
  else raise exception 'Método de pago no válido'; end if;
end $$;

create or replace function public._pedido_json(p public.pedidos) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object('tipo',p.tipo,'numero',p.numero,'descripcion',p.descripcion,'cantidad',p.cantidad,
    'valor_unitario',p.valor_unitario,'valor',p.valor,'metodo',p.metodo,'pago_efectivo',p.pago_efectivo,'pago_nequi',p.pago_nequi)
$$;

drop function if exists public.agregar_pedido(uuid,text,bigint,text);
create or replace function public.agregar_pedido(p_token uuid, p_numero text, p_valor bigint, p_metodo text, p_nequi bigint default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos; r record;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; solo el administrador puede modificarla'; end if;
  p_numero := btrim(coalesce(p_numero,''));
  if p_numero = '' then raise exception 'Escribe el número de pedido'; end if;
  if coalesce(p_valor,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
  r := public._reparto(p_metodo, p_valor, p_nequi);
  if exists (select 1 from public.pedidos where jornada_id = j.id and numero = p_numero and not anulado) then
    raise exception 'El pedido % ya está registrado', p_numero; end if;
  insert into public.pedidos (jornada_id, numero, valor, valor_unitario, metodo, pago_efectivo, pago_nequi)
  values (j.id, p_numero, p_valor, p_valor, p_metodo, r.ef, r.nq) returning * into p;
  insert into public.historial (pedido_id, usuario_id, accion, despues) values (p.id, u.id, 'creado', public._pedido_json(p));
  return public.estado(p_token);
end $$;

drop function if exists public.agregar_especial(uuid,text,int,bigint,text);
create or replace function public.agregar_especial(p_token uuid, p_descripcion text, p_cantidad int, p_valor_unitario bigint, p_metodo text, p_nequi bigint default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos; r record;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; solo el administrador puede modificarla'; end if;
  p_descripcion := btrim(regexp_replace(coalesce(p_descripcion,''), '\s+', ' ', 'g'));
  if p_descripcion = '' then raise exception 'Escribe qué producto es (por ejemplo, Ancheta)'; end if;
  if coalesce(p_cantidad,0) <= 0 then raise exception 'La cantidad debe ser mayor que cero'; end if;
  if coalesce(p_valor_unitario,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
  r := public._reparto(p_metodo, p_cantidad * p_valor_unitario, p_nequi);
  insert into public.pedidos (jornada_id, tipo, descripcion, cantidad, valor_unitario, valor, metodo, pago_efectivo, pago_nequi)
  values (j.id, 'especial', p_descripcion, p_cantidad, p_valor_unitario, p_cantidad * p_valor_unitario, p_metodo, r.ef, r.nq) returning * into p;
  insert into public.historial (pedido_id, usuario_id, accion, despues) values (p.id, u.id, 'creado', public._pedido_json(p));
  return public.estado(p_token);
end $$;

drop function if exists public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int);
create or replace function public.editar_pedido(p_token uuid, p_pedido uuid, p_numero text, p_valor bigint, p_metodo text,
  p_anular boolean default false, p_codigo text default null, p_descripcion text default null, p_cantidad int default null, p_nequi bigint default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; p public.pedidos; n public.pedidos; j public.jornadas; c public.jornadas; v_aut text; w bigint; r record;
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
    r := public._reparto(p_metodo, n.valor, p_nequi);
    n.pago_efectivo := r.ef; n.pago_nequi := r.nq;
  end if;
  insert into public.historial (pedido_id, usuario_id, accion, antes, despues, autorizado_por)
  values (p.id, u.id, case when p_anular then 'anulado' else 'editado' end, public._pedido_json(p),
    case when p_anular then null else public._pedido_json(n) end, v_aut);
  if p_anular then
    update public.pedidos set anulado = true, ediciones = ediciones + 1, actualizado = now() where id = p.id;
  else
    update public.pedidos set numero = n.numero, descripcion = n.descripcion, cantidad = n.cantidad, valor_unitario = n.valor_unitario,
      valor = n.valor, metodo = n.metodo, pago_efectivo = n.pago_efectivo, pago_nequi = n.pago_nequi,
      ediciones = ediciones + 1, actualizado = now() where id = p.id;
  end if;
  return jsonb_build_object('ok', true);
end $$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.registrar(text,text,text,text,text), public.ingresar(text,text), public.salir(uuid),
  public.estado(uuid), public.iniciar_jornada(uuid,text,text,text), public.agregar_pedido(uuid,text,bigint,text,bigint),
  public.agregar_especial(uuid,text,int,bigint,text,bigint),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,bigint), public.codigo_autorizacion(uuid),
  public.guardar_arqueo(uuid,jsonb,bigint), public.cerrar_jornada(uuid), public.mis_jornadas(uuid),
  public.ver_jornada(uuid,uuid), public.admin_reabrir(uuid,uuid) to anon;
