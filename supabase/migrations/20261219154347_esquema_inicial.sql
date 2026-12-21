-- Migración aplicada en Supabase (proyecto cuentas-ruta) — versión 20261219154347
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

create extension if not exists pgcrypto with schema extensions;

create table public.usuarios (
  id uuid primary key default gen_random_uuid(),
  cedula text not null unique,
  nombre text not null,
  celular text not null,
  pin_hash text not null,
  rol text not null check (rol in ('conductor','auxiliar','admin')),
  correo text,
  intentos int not null default 0,
  bloqueado_hasta timestamptz,
  creado timestamptz not null default now()
);

create table public.tokens (
  token uuid primary key default gen_random_uuid(),
  usuario_id uuid not null references public.usuarios(id) on delete cascade,
  creado timestamptz not null default now(),
  expira timestamptz not null default now() + interval '7 days'
);

create table public.jornadas (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null references public.usuarios(id),
  fecha date not null default (now() at time zone 'America/Bogota')::date,
  rol text not null check (rol in ('conductor','auxiliar')),
  ruta text not null,
  placa text,
  auxiliar_nombre text,
  conductor_jornada uuid references public.jornadas(id),
  secreto text not null default encode(extensions.gen_random_bytes(16),'hex'),
  cerrada boolean not null default false,
  cerrada_en timestamptz,
  creada timestamptz not null default now(),
  unique (usuario_id, fecha)
);
create unique index jornadas_conductor_ruta_dia on public.jornadas (fecha, ruta) where rol = 'conductor';

create table public.pedidos (
  id uuid primary key default gen_random_uuid(),
  jornada_id uuid not null references public.jornadas(id),
  numero text not null,
  valor bigint not null check (valor > 0),
  metodo text not null check (metodo in ('Efectivo','Nequi')),
  anulado boolean not null default false,
  ediciones int not null default 0,
  creado timestamptz not null default now(),
  actualizado timestamptz
);
create unique index pedidos_numero_activo on public.pedidos (jornada_id, numero) where not anulado;

create table public.historial (
  id bigint generated always as identity primary key,
  pedido_id uuid not null references public.pedidos(id),
  usuario_id uuid not null references public.usuarios(id),
  accion text not null,
  antes jsonb,
  despues jsonb,
  autorizado_por text,
  fecha timestamptz not null default now()
);

create table public.arqueos (
  jornada_id uuid primary key references public.jornadas(id),
  cantidades jsonb not null default '{}'::jsonb,
  monedas bigint not null default 0,
  actualizado timestamptz not null default now()
);

alter table public.usuarios enable row level security;
alter table public.tokens enable row level security;
alter table public.jornadas enable row level security;
alter table public.pedidos enable row level security;
alter table public.historial enable row level security;
alter table public.arqueos enable row level security;

create or replace function public._hoy() returns date language sql stable
set search_path = '' as $$ select (now() at time zone 'America/Bogota')::date $$;

create or replace function public._usuario(p_token uuid) returns public.usuarios
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios;
begin
  select us.* into u from public.tokens t join public.usuarios us on us.id = t.usuario_id
   where t.token = p_token and t.expira > now();
  if u.id is null then raise exception 'SESION_VENCIDA: Inicia sesión de nuevo'; end if;
  return u;
end $$;

create or replace function public._codigo(p_secreto text, p_ventana bigint) returns text
language sql immutable set search_path = '' as $$
  select lpad((((hashtextextended(p_secreto || ':' || p_ventana, 0) % 10000) + 10000) % 10000)::text, 4, '0')
$$;

create or replace function public._jornada_json(j public.jornadas) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', j.id, 'fecha', j.fecha, 'rol', j.rol, 'ruta', j.ruta, 'placa', j.placa,
    'auxiliar_nombre', j.auxiliar_nombre, 'cerrada', j.cerrada, 'cerrada_en', j.cerrada_en, 'creada', j.creada,
    'usuario', (select jsonb_build_object('nombre', u.nombre, 'cedula', u.cedula, 'celular', u.celular) from public.usuarios u where u.id = j.usuario_id),
    'pedidos', coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'numero',p.numero,'valor',p.valor,'metodo',p.metodo,
        'anulado',p.anulado,'ediciones',p.ediciones,'creado',p.creado,'actualizado',p.actualizado) order by p.creado)
        from public.pedidos p where p.jornada_id = j.id), '[]'::jsonb),
    'arqueo', (select jsonb_build_object('cantidades',a.cantidades,'monedas',a.monedas,'actualizado',a.actualizado) from public.arqueos a where a.jornada_id = j.id),
    'historial', coalesce((select jsonb_agg(jsonb_build_object('fecha',h.fecha,'accion',h.accion,'antes',h.antes,'despues',h.despues,
        'autorizado_por',h.autorizado_por,'por',(select u2.nombre from public.usuarios u2 where u2.id = h.usuario_id)) order by h.fecha)
        from public.historial h join public.pedidos p2 on p2.id = h.pedido_id where p2.jornada_id = j.id), '[]'::jsonb)
  )
$$;

create or replace function public._puede_ver(u public.usuarios, j public.jornadas) returns boolean
language sql stable security definer set search_path = '' as $$
  select u.rol = 'admin' or j.usuario_id = u.id
      or (j.conductor_jornada is not null and exists (select 1 from public.jornadas c where c.id = j.conductor_jornada and c.usuario_id = u.id))
$$;

create or replace function public.registrar(p_cedula text, p_nombre text, p_celular text, p_pin text, p_rol text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_tok uuid;
begin
  p_cedula := regexp_replace(coalesce(p_cedula,''), '\D', '', 'g');
  p_celular := regexp_replace(coalesce(p_celular,''), '\D', '', 'g');
  p_nombre := btrim(regexp_replace(coalesce(p_nombre,''), '\s+', ' ', 'g'));
  if length(p_cedula) not between 5 and 12 then raise exception 'La cédula debe tener entre 5 y 12 dígitos'; end if;
  if length(p_nombre) < 5 or p_nombre !~ ' ' then raise exception 'Escribe nombre y apellido completos'; end if;
  if length(p_celular) <> 10 then raise exception 'El celular debe tener 10 dígitos'; end if;
  if coalesce(p_pin,'') !~ '^\d{4}$' then raise exception 'El PIN debe ser de 4 dígitos'; end if;
  if p_rol not in ('conductor','auxiliar') then raise exception 'Rol no válido'; end if;
  if exists (select 1 from public.usuarios where cedula = p_cedula) then raise exception 'Esa cédula ya está registrada. Inicia sesión.'; end if;
  insert into public.usuarios (cedula, nombre, celular, pin_hash, rol)
  values (p_cedula, p_nombre, p_celular, extensions.crypt(p_pin, extensions.gen_salt('bf')), p_rol)
  returning id into v_id;
  insert into public.tokens (usuario_id) values (v_id) returning token into v_tok;
  return jsonb_build_object('token', v_tok);
end $$;

create or replace function public.ingresar(p_cedula text, p_pin text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; v_tok uuid;
begin
  p_cedula := regexp_replace(coalesce(p_cedula,''), '\D', '', 'g');
  select * into u from public.usuarios where cedula = p_cedula;
  if u.id is null then return jsonb_build_object('error', 'Cédula o PIN incorrectos'); end if;
  if u.bloqueado_hasta is not null and u.bloqueado_hasta > now() then
    return jsonb_build_object('error', 'Demasiados intentos. Espera 10 minutos.'); end if;
  if u.pin_hash <> extensions.crypt(coalesce(p_pin,''), u.pin_hash) then
    update public.usuarios set
      bloqueado_hasta = case when intentos + 1 >= 5 then now() + interval '10 minutes' else null end,
      intentos = case when intentos + 1 >= 5 then 0 else intentos + 1 end
    where id = u.id;
    return jsonb_build_object('error', 'Cédula o PIN incorrectos');
  end if;
  update public.usuarios set intentos = 0, bloqueado_hasta = null where id = u.id;
  delete from public.tokens where usuario_id = u.id and expira < now();
  insert into public.tokens (usuario_id) values (u.id) returning token into v_tok;
  return jsonb_build_object('token', v_tok);
end $$;

create or replace function public.salir(p_token uuid) returns void
language sql security definer set search_path = '' as $$ delete from public.tokens where token = p_token $$;

create or replace function public.estado(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; c public.jornadas; res jsonb;
begin
  u := public._usuario(p_token);
  res := jsonb_build_object('usuario', jsonb_build_object('nombre',u.nombre,'cedula',u.cedula,'celular',u.celular,'rol',u.rol), 'hoy', public._hoy());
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

create or replace function public.iniciar_jornada(p_token uuid, p_ruta text, p_placa text default null, p_auxiliar text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; v_id uuid; v_c uuid;
begin
  u := public._usuario(p_token);
  if u.rol = 'admin' then raise exception 'El administrador no inicia jornadas'; end if;
  p_ruta := upper(btrim(coalesce(p_ruta,'')));
  if p_ruta = '' then raise exception 'Escribe el número de ruta'; end if;
  if exists (select 1 from public.jornadas where usuario_id = u.id and fecha = public._hoy()) then
    raise exception 'Ya tienes una jornada registrada hoy'; end if;
  if u.rol = 'conductor' then
    p_placa := upper(regexp_replace(coalesce(p_placa,''), '[^A-Za-z0-9]', '', 'g'));
    p_auxiliar := btrim(regexp_replace(coalesce(p_auxiliar,''), '\s+', ' ', 'g'));
    if length(p_placa) < 5 then raise exception 'Escribe la placa del vehículo'; end if;
    if length(p_auxiliar) < 5 or p_auxiliar !~ ' ' then raise exception 'Escribe nombre y apellido del auxiliar'; end if;
    if exists (select 1 from public.jornadas where fecha = public._hoy() and ruta = p_ruta and rol = 'conductor') then
      raise exception 'La ruta % ya tiene un conductor registrado hoy', p_ruta; end if;
    insert into public.jornadas (usuario_id, rol, ruta, placa, auxiliar_nombre)
    values (u.id, 'conductor', p_ruta, p_placa, p_auxiliar) returning id into v_id;
    update public.jornadas set conductor_jornada = v_id
     where fecha = public._hoy() and ruta = p_ruta and rol = 'auxiliar' and conductor_jornada is null;
  else
    select id into v_c from public.jornadas where fecha = public._hoy() and ruta = p_ruta and rol = 'conductor';
    insert into public.jornadas (usuario_id, rol, ruta, conductor_jornada)
    values (u.id, 'auxiliar', p_ruta, v_c) returning id into v_id;
  end if;
  return public.estado(p_token);
end $$;

create or replace function public.agregar_pedido(p_token uuid, p_numero text, p_valor bigint, p_metodo text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; v_id uuid;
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
  insert into public.pedidos (jornada_id, numero, valor, metodo) values (j.id, p_numero, p_valor, p_metodo) returning id into v_id;
  insert into public.historial (pedido_id, usuario_id, accion, despues)
  values (v_id, u.id, 'creado', jsonb_build_object('numero',p_numero,'valor',p_valor,'metodo',p_metodo));
  return public.estado(p_token);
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
  if u.rol <> 'admin' then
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
    v_aut := 'Administrador';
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

create or replace function public.codigo_autorizacion(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; e numeric;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy() and rol = 'conductor';
  if j.id is null then raise exception 'Solo el conductor con jornada activa tiene código'; end if;
  e := extract(epoch from now());
  return jsonb_build_object('codigo', public._codigo(j.secreto, floor(e/30)::bigint), 'restante', 30 - floor(e)::bigint % 30);
end $$;

create or replace function public.guardar_arqueo(p_token uuid, p_cantidades jsonb, p_monedas bigint)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada'; end if;
  insert into public.arqueos (jornada_id, cantidades, monedas, actualizado) values (j.id, coalesce(p_cantidades,'{}'), greatest(coalesce(p_monedas,0),0), now())
  on conflict (jornada_id) do update set cantidades = excluded.cantidades, monedas = excluded.monedas, actualizado = now();
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.cerrar_jornada(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios;
begin
  u := public._usuario(p_token);
  update public.jornadas set cerrada = true, cerrada_en = now()
   where usuario_id = u.id and fecha = public._hoy() and not cerrada;
  return public.estado(p_token);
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
    where (u.rol = 'admin') or j.usuario_id = u.id
       or j.conductor_jornada in (select id from public.jornadas where usuario_id = u.id)), '[]'::jsonb);
end $$;

create or replace function public.ver_jornada(p_token uuid, p_jornada uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where id = p_jornada;
  if j.id is null or not public._puede_ver(u, j) then raise exception 'No tienes acceso a esa jornada'; end if;
  return public._jornada_json(j) || jsonb_build_object('auxiliares', coalesce((select jsonb_agg(public._jornada_json(a)) from public.jornadas a where a.conductor_jornada = j.id), '[]'::jsonb));
end $$;

create or replace function public.admin_reabrir(p_token uuid, p_jornada uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios;
begin
  u := public._usuario(p_token);
  if u.rol <> 'admin' then raise exception 'Solo el administrador'; end if;
  update public.jornadas set cerrada = false, cerrada_en = null where id = p_jornada;
  return jsonb_build_object('ok', true);
end $$;

revoke all on all tables in schema public from anon, authenticated;
revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.registrar(text,text,text,text,text), public.ingresar(text,text), public.salir(uuid),
  public.estado(uuid), public.iniciar_jornada(uuid,text,text,text), public.agregar_pedido(uuid,text,bigint,text),
  public.editar_pedido(uuid,uuid,text,bigint,text,boolean,text), public.codigo_autorizacion(uuid),
  public.guardar_arqueo(uuid,jsonb,bigint), public.cerrar_jornada(uuid), public.mis_jornadas(uuid),
  public.ver_jornada(uuid,uuid), public.admin_reabrir(uuid,uuid) to anon;
