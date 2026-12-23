-- Migración aplicada en Supabase (proyecto rutas) — versión 20261223114207
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

-- Seguridad (23-12-2026): la IP del límite de ingreso se toma de una cabecera que no se puede falsificar.
--
-- La migración limite_intentos_ingreso usaba el primer valor de x-forwarded-for (como sugiere la guía de
-- Supabase), pero se comprobó con una petición real que ese valor lo pone quien llama: cambiándolo en cada
-- intento se podía esquivar el límite por IP (el tope general de 60 fallos sí seguía funcionando).
-- Comprobado el mismo día contra la API real:
--   * cf-connecting-ip la pone Cloudflare (delante de Supabase) y una petición que intenta mandarla
--     es rechazada (error 1000), así que es la IP real.
--   * El último valor de x-forwarded-for coincide con cf-connecting-ip (lo agrega el servidor).
-- Orden: cf-connecting-ip; si falta, el último valor de x-forwarded-for; si tampoco, 'sin-ip'.

create or replace function public._ip_cliente() returns text
language sql stable security definer set search_path = '' as $$
  with h as (select coalesce(nullif(current_setting('request.headers', true), ''), '{}')::json as j)
  select coalesce(
    nullif(left(btrim(h.j->>'cf-connecting-ip'), 64), ''),
    nullif(left(btrim(reverse(split_part(reverse(coalesce(h.j->>'x-forwarded-for', '')), ',', 1))), 64), ''),
    'sin-ip')
  from h
$$;

revoke execute on function public._ip_cliente() from public, anon, authenticated;
