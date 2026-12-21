-- Migración aplicada en Supabase (proyecto rutas) — versión 20261221181151
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

-- Fase 3 (21-12-2026): facturas de la ruta.
--
-- Decisión del usuario: el conductor y el auxiliar de una misma ruta cargan las facturas del día
-- (número de pedido, valor total, negocio, encargado, dirección y teléfono). Los dos ven la misma
-- lista. Si un número ya está cargado se rechaza y se deja la primera. Al registrar el pedido basta
-- con el número: el servidor toma de la factura el valor completo y los datos del cliente.
-- El valor de la factura no se cambia; el redondeo del efectivo (a $00, $50 o $100) se hace solo en
-- el arqueo, en la página. También: reabrir la jornada propia con autorización del conductor.

alter table public.pedidos add column if not exists cliente_negocio text;
alter table public.pedidos add constraint pedidos_cliente_negocio_largo check (coalesce(length(cliente_negocio), 0) <= 80);

create table public.facturas (
  id uuid primary key default gen_random_uuid(),
  fecha date not null default public._hoy(),
  ruta text not null,
  numero text not null check (length(numero) between 1 and 30),
  valor bigint not null check (valor > 0),
  negocio text check (length(negocio) <= 80),
  encargado text check (length(encargado) <= 80),
  direccion text check (length(direccion) <= 160),
  telefono text check (telefono ~ '^\d{7,10}$'),
  cargada_por uuid not null references public.usuarios(id),
  creada timestamptz not null default now(),
  unique (fecha, ruta, numero)
);
-- Igual que las demás tablas: RLS sin reglas y sin permisos directos. Todo pasa por funciones.
alter table public.facturas enable row level security;
revoke all on table public.facturas from anon, authenticated;

-- Datos del cliente: ahora también el nombre del negocio.
create or replace function public._cliente(p jsonb) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare v_neg text; v_nom text; v_dir text; v_tel text;
begin
  v_neg := nullif(btrim(regexp_replace(coalesce(p->>'negocio', ''), '\s+', ' ', 'g')), '');
  v_nom := nullif(btrim(regexp_replace(coalesce(p->>'nombre', ''), '\s+', ' ', 'g')), '');
  v_dir := nullif(btrim(regexp_replace(coalesce(p->>'direccion', ''), '\s+', ' ', 'g')), '');
  v_tel := nullif(regexp_replace(coalesce(p->>'telefono', ''), '\D', '', 'g'), '');
  if length(v_neg) > 80 then raise exception 'El nombre del negocio es muy largo (máximo 80 letras)'; end if;
  if length(v_nom) > 80 then raise exception 'El nombre del encargado es muy largo (máximo 80 letras)'; end if;
  if length(v_dir) > 160 then raise exception 'La dirección es muy larga (máximo 160 letras)'; end if;
  if v_tel is not null and length(v_tel) not between 7 and 10 then
    raise exception 'El teléfono del cliente debe tener entre 7 y 10 dígitos'; end if;
  return jsonb_build_object('negocio', v_neg, 'nombre', v_nom, 'direccion', v_dir, 'telefono', v_tel);
end $$;

create or replace function public._pedido_json(p public.pedidos) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object('tipo',p.tipo,'numero',p.numero,'descripcion',p.descripcion,'cantidad',p.cantidad,
    'valor_unitario',p.valor_unitario,'valor',p.valor,'metodo',p.metodo,'pagos',p.pagos,
    'cliente_negocio',p.cliente_negocio,'cliente_nombre',p.cliente_nombre,'cliente_direccion',p.cliente_direccion,
    'cliente_telefono',p.cliente_telefono)
$$;

-- Facturas de la ruta y del día de una jornada, con quién la cargó y si ya se usó en un pedido.
create or replace function public._facturas_json(j public.jornadas) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id',f.id,'numero',f.numero,'valor',f.valor,'negocio',f.negocio,
    'encargado',f.encargado,'direccion',f.direccion,'telefono',f.telefono,'creada',f.creada,
    'por',(select u.nombre from public.usuarios u where u.id = f.cargada_por),
    'usada', exists (select 1 from public.pedidos p join public.jornadas jj on jj.id = p.jornada_id
      where jj.fecha = f.fecha and jj.ruta = f.ruta and p.numero = f.numero and not p.anulado)) order by f.creada), '[]'::jsonb)
  from public.facturas f where f.fecha = j.fecha and f.ruta = j.ruta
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
  res := res || jsonb_build_object('jornada', public._jornada_json(j), 'facturas', public._facturas_json(j));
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

-- Cargar una factura en la ruta de la jornada de hoy (conductor o auxiliar).
create or replace function public.agregar_factura(p_token uuid, p_numero text, p_valor bigint, p_cliente jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; cl jsonb; v_id uuid;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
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

-- Quitar una factura cargada por error, solo si todavía no se registró como pedido.
create or replace function public.eliminar_factura(p_token uuid, p_factura uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; f public.facturas;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada'; end if;
  select * into f from public.facturas where id = p_factura;
  if f.id is null or f.fecha <> j.fecha or f.ruta <> j.ruta then raise exception 'Esa factura no es de tu ruta de hoy'; end if;
  if exists (select 1 from public.pedidos p join public.jornadas jj on jj.id = p.jornada_id
      where jj.fecha = f.fecha and jj.ruta = f.ruta and p.numero = f.numero and not p.anulado) then
    raise exception 'La factura % ya se registró como pedido; no se puede quitar', f.numero; end if;
  delete from public.facturas where id = f.id;
  return public.estado(p_token);
end $$;

-- Registrar pedido: si el número tiene factura cargada, el valor y el cliente salen de la factura.
-- Un mismo número no se registra dos veces en la ruta del día (ni entre conductor y auxiliar).
drop function if exists public.agregar_pedido(uuid,text,bigint,text,jsonb,jsonb);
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

drop function if exists public.agregar_especial(uuid,text,int,bigint,text,jsonb,jsonb);
create or replace function public.agregar_especial(p_token uuid, p_descripcion text, p_cantidad int, p_valor_unitario bigint,
  p_metodo text, p_pagos jsonb default null, p_cliente jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; p public.pedidos; pg jsonb; cl jsonb;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; reábrela con autorización del conductor'; end if;
  p_descripcion := btrim(regexp_replace(coalesce(p_descripcion,''), '\s+', ' ', 'g'));
  if p_descripcion = '' then raise exception 'Escribe qué producto es (por ejemplo, Ancheta)'; end if;
  if coalesce(p_cantidad,0) <= 0 then raise exception 'La cantidad debe ser mayor que cero'; end if;
  if coalesce(p_valor_unitario,0) <= 0 then raise exception 'El valor debe ser mayor que cero'; end if;
  pg := public._reparto(p_metodo, p_cantidad * p_valor_unitario, p_pagos);
  cl := public._cliente(p_cliente);
  insert into public.pedidos (jornada_id, tipo, descripcion, cantidad, valor_unitario, valor, metodo, pagos,
    cliente_negocio, cliente_nombre, cliente_direccion, cliente_telefono)
  values (j.id, 'especial', p_descripcion, p_cantidad, p_valor_unitario, p_cantidad * p_valor_unitario, p_metodo, pg,
    cl->>'negocio', cl->>'nombre', cl->>'direccion', cl->>'telefono') returning * into p;
  insert into public.historial (pedido_id, usuario_id, accion, despues) values (p.id, u.id, 'creado', public._pedido_json(p));
  return public.estado(p_token);
end $$;

drop function if exists public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb,jsonb);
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
      if exists (select 1 from public.pedidos pp join public.jornadas jj on jj.id = pp.jornada_id
          where jj.fecha = j.fecha and jj.ruta = j.ruta and pp.numero = n.numero and not pp.anulado and pp.id <> p.id) then
        raise exception 'El pedido % ya está registrado en esta ruta', n.numero; end if;
      n.valor := p_valor; n.valor_unitario := p_valor;
    end if;
    n.pagos := public._reparto(p_metodo, n.valor, p_pagos);
    if p_cliente is not null then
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

-- Reabrir la jornada propia de hoy con autorización del conductor (decisión del usuario, 21-12-2026):
-- el auxiliar escribe el código de 4 dígitos del conductor (cambia cada 30 s); el conductor, su PIN.
-- 5 intentos fallidos bloquean la reapertura 10 minutos. Los fallos se devuelven como {error} (no como
-- excepción) para que el contador de intentos quede guardado.
alter table public.jornadas
  add column if not exists reabierta_en timestamptz,
  add column if not exists reabierta_por text,
  add column if not exists reab_intentos int not null default 0,
  add column if not exists reab_bloqueo timestamptz;

create or replace function public.reabrir_jornada(p_token uuid, p_autorizacion text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; c public.jornadas; w bigint; ok boolean; v_aut text;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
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
      reab_bloqueo = case when reab_intentos + 1 >= 5 then now() + interval '10 minutes' else null end,
      reab_intentos = case when reab_intentos + 1 >= 5 then 0 else reab_intentos + 1 end
    where id = j.id;
    return jsonb_build_object('error', case when j.rol = 'conductor' then 'PIN incorrecto' else 'Código del conductor incorrecto o vencido' end);
  end if;
  update public.jornadas set cerrada = false, cerrada_en = null, reabierta_en = now(), reabierta_por = v_aut,
    reab_intentos = 0, reab_bloqueo = null where id = j.id;
  return public.estado(p_token);
end $$;

-- Permisos: las funciones internas cerradas; las de la página, solo para anon (la clave publicable).
revoke execute on function public._cliente(jsonb), public._pedido_json(public.pedidos),
  public._facturas_json(public.jornadas) from public, anon, authenticated;
revoke execute on function public.estado(uuid), public.agregar_factura(uuid,text,bigint,jsonb), public.eliminar_factura(uuid,uuid),
  public.agregar_pedido(uuid,text,bigint,text,jsonb,jsonb), public.agregar_especial(uuid,text,int,bigint,text,jsonb,jsonb),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb,jsonb), public.reabrir_jornada(uuid,text) from public, authenticated;
grant execute on function public.estado(uuid), public.agregar_factura(uuid,text,bigint,jsonb), public.eliminar_factura(uuid,uuid),
  public.agregar_pedido(uuid,text,bigint,text,jsonb,jsonb), public.agregar_especial(uuid,text,int,bigint,text,jsonb,jsonb),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text,text,int,jsonb,jsonb), public.reabrir_jornada(uuid,text) to anon;
