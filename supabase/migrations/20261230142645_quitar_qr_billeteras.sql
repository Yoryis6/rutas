-- =====================================================================
-- Migración: quitar la tabla de QR de billeteras (30-12-2026)
-- =====================================================================
-- Migración aplicada en Supabase (proyecto rutas) — versión 20261230142645, el 30-12-2026 con el «sí» del usuario.
-- El usuario entregó el QR oficial de pago (Bre-B de Bancolombia, cuenta Alp Supernova), que sirve para
-- todos los bancos y billeteras. Va guardado sin cambios en el sitio (assets/img/qr-pago.jpg), así que la
-- tabla y las funciones de 20261230142545_qr_billeteras.sql ya no se usan y se quitan.
drop function if exists public.admin_guardar_qr(uuid, text, text);
drop function if exists public.qr_billeteras(uuid);
drop table if exists public.qr_billeteras;
