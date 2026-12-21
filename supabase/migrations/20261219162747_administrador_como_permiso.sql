-- Migración aplicada en Supabase (proyecto cuentas-ruta) — versión 20261219162747
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

alter table public.usuarios add column if not exists es_admin boolean not null default false;

create or replace function public._puede_ver(u public.usuarios, j public.jornadas) returns boolean
language sql stable security definer set search_path = '' as $$
  select u.rol = 'admin' or u.es_admin or j.usuario_id = u.id
      or (j.conductor_jornada is not null and exists (select 1 from public.jornadas c where c.id = j.conductor_jornada and c.usuario_id = u.id))
$$;

create or replace function public.estado(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; c public.jornadas; res jsonb;
begin
  u := public._usuario(p_token);
  res := jsonb_build_object('usuario', jsonb_build_object('nombre',u.nombre,'cedula',u.cedula,'celular',u.celular,'rol',u.rol,
           'admin', (u.rol = 'admin' or u.es_admin)), 'hoy', public._hoy());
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

create or replace function public.editar_pedido(p_token uuid, p_pedido uuid, p_numero text, p_valor bigint, p_metodo text,
  p_anular boolean default false, p_codigo text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; p public.pedidos; j public.jornadas; c public.jornadas; v_aut text; w bigint;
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
  if not coalesce(p_anular,false) then
    p_numero := btrim(coalesce(p_numero,''));
    if p_numero = '' then raise exception 'Escribe el número de pedido'; end if;
    if coalesce(p_valor,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
    if p_metodo not in ('Efectivo','Nequi') then raise exception 'Método de pago no válido'; end if;
    if exists (select 1 from public.pedidos where jornada_id = j.id and numero = p_numero and not anulado and id <> p.id) then
      raise exception 'El pedido % ya está registrado', p_numero; end if;
  end if;
  insert into public.historial (pedido_id, usuario_id, accion, antes, despues, autorizado_por)
  values (p.id, u.id, case when p_anular then 'anulado' else 'editado' end,
    jsonb_build_object('numero',p.numero,'valor',p.valor,'metodo',p.metodo),
    case when p_anular then null else jsonb_build_object('numero',p_numero,'valor',p_valor,'metodo',p_metodo) end, v_aut);
  if p_anular then
    update public.pedidos set anulado = true, ediciones = ediciones + 1, actualizado = now() where id = p.id;
  else
    update public.pedidos set numero = p_numero, valor = p_valor, metodo = p_metodo,
      ediciones = ediciones + 1, actualizado = now() where id = p.id;
  end if;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.mis_jornadas(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios;
begin
  u := public._usuario(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('id',j.id,'fecha',j.fecha,'rol',j.rol,'ruta',j.ruta,'cerrada',j.cerrada,
    'nombre',(select nombre from public.usuarios where id = j.usuario_id),
    'total',(select coalesce(sum(valor),0) from public.pedidos where jornada_id = j.id and not anulado)) order by j.fecha desc, j.creada desc)
    from public.jornadas j
    where (u.rol = 'admin' or u.es_admin) or j.usuario_id = u.id
       or j.conductor_jornada in (select id from public.jornadas where usuario_id = u.id)), '[]'::jsonb);
end $$;

create or replace function public.admin_reabrir(p_token uuid, p_jornada uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios;
begin
  u := public._usuario(p_token);
  if not (u.rol = 'admin' or u.es_admin) then raise exception 'Solo el administrador'; end if;
  update public.jornadas set cerrada = false, cerrada_en = null where id = p_jornada;
  return jsonb_build_object('ok', true);
end $$;

update public.usuarios set es_admin = true, correo = 'yoryis6@gmail.com' where cedula = '72235502';
