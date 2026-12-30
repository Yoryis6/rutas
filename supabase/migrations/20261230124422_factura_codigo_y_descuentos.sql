-- Migración aplicada en Supabase (proyecto rutas) — versión 20261230124422, el 30-12-2026 con el «sí» del usuario.
-- =====================================================================
-- Migración: factura con código y descuentos (30-12-2026)
-- =====================================================================
-- Decisión del usuario (30-12-2026): al cargar la factura del cliente solo se escriben el número de
-- pedido, el código de la factura (obligatorio) y el valor total de la factura. Si algún producto
-- llegó roto o el cliente no lo pidió, se pueden anotar uno o varios descuentos (producto y valor),
-- y la app muestra el total que queda por pagar. Los descuentos son opcionales.
-- La factura ya no pide los datos del cliente (negocio, dueño, dirección, teléfono); las facturas
-- cargadas antes conservan los que tenían.
--
-- Cómo se guarda:
--   * valor_bruto = valor total impreso en la factura.
--   * descuentos  = lista [{producto, valor}] (máximo 20).
--   * valor       = valor_bruto − descuentos: es lo que se cobra. Se deja en la misma columna que ya
--                   usan el registro y la edición del pedido, así ninguna otra función cambia.
--   * codigo      = código de la factura; no se repite en la ruta del día (sin importar mayúsculas).
--     Las facturas viejas quedan sin código ni valor_bruto (se muestra solo su valor).
-- =====================================================================

alter table public.facturas
  add column codigo text check (length(codigo) between 1 and 40),
  add column valor_bruto bigint check (valor_bruto > 0),
  add column descuentos jsonb not null default '[]'::jsonb check (jsonb_typeof(descuentos) = 'array');

create unique index facturas_codigo_ruta_dia on public.facturas (fecha, ruta, upper(codigo)) where codigo is not null;

-- La tabla sigue cerrada para el visitante y los usuarios (todo pasa por las funciones).
revoke all on table public.facturas from anon, authenticated;

-- Lo que ven el conductor y su auxiliar confirmado: se suman el código, el valor de la factura y los descuentos.
create or replace function public._facturas_json(j public.jornadas) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id',f.id,'numero',f.numero,'codigo',f.codigo,'valor',f.valor,
    'valor_bruto',coalesce(f.valor_bruto,f.valor),'descuentos',f.descuentos,'negocio',f.negocio,
    'encargado',f.encargado,'direccion',f.direccion,'telefono',f.telefono,'creada',f.creada,
    'por',(select u.nombre from public.usuarios u where u.id = f.cargada_por),
    'usada', exists (select 1 from public.pedidos p join public.jornadas jj on jj.id = p.jornada_id
      where jj.fecha = f.fecha and jj.ruta = f.ruta and p.numero = f.numero and not p.anulado)) order by f.creada), '[]'::jsonb)
  from public.facturas f where f.fecha = j.fecha and f.ruta = j.ruta
$$;
revoke execute on function public._facturas_json(public.jornadas) from public, anon, authenticated;

-- La forma anterior (con datos del cliente) se retira: la reemplaza la nueva.
drop function if exists public.agregar_factura(uuid, text, bigint, jsonb);

create or replace function public.agregar_factura(p_token uuid, p_numero text, p_codigo text, p_valor bigint,
  p_descuentos jsonb default '[]'::jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; v_id uuid; d jsonb; lista jsonb := '[]'::jsonb;
  prod text; val bigint; total_desc bigint := 0;
begin
  u := public._usuario(p_token);
  select * into j from public.jornadas where usuario_id = u.id and fecha = public._hoy();
  if j.id is null then raise exception 'Primero inicia tu jornada'; end if;
  if not public._facturas_ok(j) then raise exception 'Pide al conductor que te confirme como su auxiliar para cargar facturas'; end if;
  if j.cerrada then raise exception 'Tu jornada está cerrada; ya no se pueden cargar facturas'; end if;
  p_numero := btrim(coalesce(p_numero,''));
  if p_numero = '' then raise exception 'Escribe el número de pedido de la factura'; end if;
  if length(p_numero) > 30 then raise exception 'El número de pedido es muy largo'; end if;
  p_codigo := btrim(coalesce(p_codigo,''));
  if p_codigo = '' then raise exception 'Escribe el código de la factura'; end if;
  if length(p_codigo) > 40 then raise exception 'El código de la factura es muy largo'; end if;
  if coalesce(p_valor,0) <= 0 then raise exception 'El valor total de la factura debe ser mayor que cero'; end if;
  -- Descuentos opcionales: cada uno con producto y valor mayor que cero; juntos, menores que la factura.
  if p_descuentos is null then p_descuentos := '[]'::jsonb; end if;
  if jsonb_typeof(p_descuentos) <> 'array' then raise exception 'Los descuentos no tienen el formato correcto'; end if;
  if jsonb_array_length(p_descuentos) > 20 then raise exception 'Una factura admite hasta 20 descuentos'; end if;
  for d in select * from jsonb_array_elements(p_descuentos) loop
    if jsonb_typeof(d) <> 'object' then raise exception 'Los descuentos no tienen el formato correcto'; end if;
    prod := btrim(coalesce(d->>'producto',''));
    if prod = '' then raise exception 'Escribe el producto de cada descuento'; end if;
    if length(prod) > 80 then raise exception 'El nombre del producto del descuento es muy largo'; end if;
    begin val := (d->>'valor')::bigint; exception when others then val := null; end;
    if coalesce(val,0) <= 0 then raise exception 'El valor de cada descuento debe ser mayor que cero'; end if;
    total_desc := total_desc + val;
    lista := lista || jsonb_build_array(jsonb_build_object('producto', prod, 'valor', val));
  end loop;
  if total_desc >= p_valor then raise exception 'Los descuentos no pueden ser iguales o mayores que el valor de la factura'; end if;
  if exists (select 1 from public.facturas where fecha = j.fecha and ruta = j.ruta and upper(codigo) = upper(p_codigo)) then
    raise exception 'El código de factura % ya está cargado en la ruta; se deja la primera', p_codigo;
  end if;
  insert into public.facturas (fecha, ruta, numero, codigo, valor_bruto, descuentos, valor, cargada_por)
  values (j.fecha, j.ruta, p_numero, p_codigo, p_valor, lista, p_valor - total_desc, u.id)
  on conflict do nothing
  returning id into v_id;
  if v_id is null then raise exception 'La factura del pedido % ya estaba cargada en la ruta; se deja la primera', p_numero; end if;
  return public.estado(p_token);
end $$;
revoke execute on function public.agregar_factura(uuid, text, text, bigint, jsonb) from public, authenticated;
grant execute on function public.agregar_factura(uuid, text, text, bigint, jsonb) to anon;
