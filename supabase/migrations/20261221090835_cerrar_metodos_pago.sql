-- Migración aplicada en Supabase (proyecto rutas) — versión 20261221090835
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.
-- Nota (21-12-2026): repite la orden de 20261221090343_cerrar_metodos_pago.sql porque dos sesiones
-- la aplicaron a la vez; no tiene efecto doble. Se guarda para que esta carpeta sea igual a la base.

-- Cierra la tabla de billeteras (metodos_pago) para la API: conservaba los permisos por defecto de
-- Supabase para anon y authenticated, incluido TRUNCATE (que se salta RLS). La página no usa la
-- tabla directamente: lee las billeteras con estado(), que es «security definer».
revoke all on table public.metodos_pago from anon, authenticated;
