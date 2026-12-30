-- =====================================================================
-- Migración: códigos QR de las billeteras (30-12-2026)
-- =====================================================================
-- Migración aplicada en Supabase (proyecto rutas) — versión 20261230142545, el 30-12-2026 con el «sí» del usuario.
-- Decisión del usuario (30-12-2026): al liquidar una factura, si se escoge una billetera (Nequi,
-- Bold, Daviplata, Bancolombia…) o un pago mixto, la app muestra el código QR de esa billetera para
-- que el cliente lo escanee y pague. Los QR son de la empresa: los sube el administrador como
-- imagen (foto o captura del QR que da cada billetera) y los ven todos los que tienen sesión.
--
-- Seguridad:
--   * Tabla con RLS y sin permisos para el visitante ni para los usuarios: todo pasa por funciones.
--   * Solo el administrador guarda o quita un QR; la imagen debe ser PNG, JPEG o WEBP en base64
--     (máximo unos 400 KB) y la billetera debe existir en metodos_pago (no se acepta «Efectivo»).
--   * Ver los QR exige una sesión válida (token).
-- =====================================================================

create table public.qr_billeteras (
  metodo text primary key references public.metodos_pago(nombre) on update cascade on delete cascade,
  imagen text not null check (imagen ~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$' and length(imagen) <= 560000),
  actualizado timestamptz not null default now(),
  actualizado_por uuid references public.usuarios(id)
);
alter table public.qr_billeteras enable row level security;
revoke all on table public.qr_billeteras from anon, authenticated;

-- Todos los QR, para quien tenga sesión: { "Nequi": "data:image/png;base64,…", … }
create or replace function public.qr_billeteras(p_token uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare u public.usuarios;
begin
  u := public._usuario(p_token);
  return coalesce((select jsonb_object_agg(q.metodo, q.imagen) from public.qr_billeteras q
    join public.metodos_pago m on m.nombre = q.metodo where m.activo), '{}'::jsonb);
end $$;

-- Guardar (o quitar, con p_imagen vacía) el QR de una billetera: solo el administrador.
create or replace function public.admin_guardar_qr(p_token uuid, p_metodo text, p_imagen text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u public.usuarios;
begin
  u := public._usuario(p_token);
  if not (u.rol = 'admin' or u.es_admin) then raise exception 'Solo el administrador puede cambiar los códigos QR'; end if;
  if p_metodo is null or p_metodo = 'Efectivo' or not exists (select 1 from public.metodos_pago where nombre = p_metodo) then
    raise exception 'Billetera no válida'; end if;
  if coalesce(p_imagen,'') = '' then
    delete from public.qr_billeteras where metodo = p_metodo;
  else
    if p_imagen !~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$' then raise exception 'La imagen del QR debe ser PNG, JPG o WEBP'; end if;
    if length(p_imagen) > 560000 then raise exception 'La imagen del QR es muy pesada (máximo 400 KB)'; end if;
    insert into public.qr_billeteras (metodo, imagen, actualizado, actualizado_por) values (p_metodo, p_imagen, now(), u.id)
    on conflict (metodo) do update set imagen = excluded.imagen, actualizado = now(), actualizado_por = u.id;
  end if;
  return public.qr_billeteras(p_token);
end $$;

revoke execute on function public.qr_billeteras(uuid), public.admin_guardar_qr(uuid, text, text) from public, authenticated;
grant execute on function public.qr_billeteras(uuid), public.admin_guardar_qr(uuid, text, text) to anon;
