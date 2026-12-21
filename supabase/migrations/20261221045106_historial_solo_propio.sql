-- Migración aplicada en Supabase (proyecto rutas) — versión 20261221045106
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.
-- Cada usuario (conductor o auxiliar) ve en su historial solo sus propias jornadas.
-- El administrador ve todas, pero por una función aparte (admin_jornadas).
create or replace function public._fila_jornada(j public.jornadas, u public.usuarios) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id',j.id,'fecha',j.fecha,'rol',j.rol,'ruta',j.ruta,'cerrada',j.cerrada,
    'placa',j.placa,'propia',(j.usuario_id = u.id),
    'nombre',(select nombre from public.usuarios where id = j.usuario_id),
    'total',(select coalesce(sum(valor),0) from public.pedidos where jornada_id = j.id and not anulado),
    'efectivo',(select coalesce(sum(coalesce((pagos->>'Efectivo')::bigint,0)),0) from public.pedidos where jornada_id = j.id and not anulado),
    'pedidos',(select count(*) from public.pedidos where jornada_id = j.id and not anulado))
$$;
revoke execute on function public._fila_jornada(public.jornadas, public.usuarios) from public, anon, authenticated;

create or replace function public.mis_jornadas(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios;
begin
  u := public._usuario(p_token);
  return coalesce((select jsonb_agg(public._fila_jornada(j, u) order by j.fecha desc, j.creada desc)
    from public.jornadas j where j.usuario_id = u.id), '[]'::jsonb);
end $$;
revoke execute on function public.mis_jornadas(uuid) from public, authenticated;
grant execute on function public.mis_jornadas(uuid) to anon;

create or replace function public.admin_jornadas(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios;
begin
  u := public._usuario(p_token);
  if not (u.rol = 'admin' or u.es_admin) then raise exception 'Solo el administrador puede ver todas las jornadas'; end if;
  return coalesce((select jsonb_agg(public._fila_jornada(j, u) order by j.fecha desc, j.creada desc)
    from public.jornadas j), '[]'::jsonb);
end $$;
revoke execute on function public.admin_jornadas(uuid) from public, authenticated;
grant execute on function public.admin_jornadas(uuid) to anon;

-- Ver el detalle de una jornada: solo el dueño o el administrador.
-- Las jornadas de los auxiliares enlazados solo se incluyen para el administrador.
create or replace function public.ver_jornada(p_token uuid, p_jornada uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; j public.jornadas; adm boolean;
begin
  u := public._usuario(p_token);
  adm := (u.rol = 'admin' or u.es_admin);
  select * into j from public.jornadas where id = p_jornada;
  if j.id is null or not (adm or j.usuario_id = u.id) then raise exception 'No tienes acceso a esa jornada'; end if;
  return public._jornada_json(j) || jsonb_build_object('auxiliares', case when adm then coalesce((select jsonb_agg(public._jornada_json(a)) from public.jornadas a where a.conductor_jornada = j.id), '[]'::jsonb) else '[]'::jsonb end);
end $$;
revoke execute on function public.ver_jornada(uuid, uuid) from public, authenticated;
grant execute on function public.ver_jornada(uuid, uuid) to anon;
