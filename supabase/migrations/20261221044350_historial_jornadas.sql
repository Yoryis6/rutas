-- Migración aplicada en Supabase (proyecto rutas) — versión 20261221044350
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.
-- Historial de jornadas pasadas: mis_jornadas devuelve además si la jornada es propia,
-- la placa, el efectivo y lo recibido en billeteras, para poder agruparlas y resumirlas por día.
create or replace function public.mis_jornadas(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios;
begin
  u := public._usuario(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('id',j.id,'fecha',j.fecha,'rol',j.rol,'ruta',j.ruta,'cerrada',j.cerrada,
    'placa',j.placa,'propia',(j.usuario_id = u.id),
    'nombre',(select nombre from public.usuarios where id = j.usuario_id),
    'total',(select coalesce(sum(valor),0) from public.pedidos where jornada_id = j.id and not anulado),
    'efectivo',(select coalesce(sum(coalesce((pagos->>'Efectivo')::bigint,0)),0) from public.pedidos where jornada_id = j.id and not anulado),
    'pedidos',(select count(*) from public.pedidos where jornada_id = j.id and not anulado)) order by j.fecha desc, j.creada desc)
    from public.jornadas j
    where (u.rol = 'admin' or u.es_admin) or j.usuario_id = u.id
       or j.conductor_jornada in (select id from public.jornadas where usuario_id = u.id)), '[]'::jsonb);
end $$;
revoke execute on function public.mis_jornadas(uuid) from public, authenticated;
grant execute on function public.mis_jornadas(uuid) to anon;
