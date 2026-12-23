-- Migración aplicada en Supabase (proyecto rutas) — versión 20261223124508
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

-- Seguridad (23-12-2026): correcciones al límite de intentos de ingreso tras la revisión de seguridad.
--
-- 1) Intentos en paralelo: si se mandaban muchos intentos a la vez, todos contaban antes de que se
--    anotara el primero y se saltaban el límite. Ahora cada intento espera su turno (un candado de la
--    base, pg_advisory_xact_lock) antes de contar; si espera más de 5 segundos, se le pide reintentar.
--    De paso, un fallo ya no puede borrar el bloqueo de 10 minutos que otro intento acaba de poner
--    ('else bloqueado_hasta' en vez de 'else null'; el fallo venía del esquema inicial).
-- 2) La pausa general (60 fallos en 10 minutos) ya no deja afuera a quien entró bien desde esa misma
--    conexión en los últimos 7 días: un atacante no puede sacar a todos los trabajadores con solo llenar
--    el contador. El límite por conexión (10 fallos) sigue valiendo para todos.
-- 3) IPv6: una persona tiene millones de direcciones IPv6 (un bloque /64), así que se agrupan por
--    bloque; de lo contrario podía cambiar de dirección en cada intento. Un valor que no es IP cae en 'sin-ip'.
-- Los ingresos correctos se anotan (exito = true, una fila por conexión) y se borran a los 7 días;
-- los fallos, a 1 día.

alter table public.intentos_ingreso add column exito boolean not null default false;
create index intentos_ingreso_exito on public.intentos_ingreso (ip) where exito;

create or replace function public._ip_cliente() returns text
language plpgsql stable security definer set search_path = '' as $$
declare h json; t text; v inet;
begin
  h := coalesce(nullif(current_setting('request.headers', true), ''), '{}')::json;
  t := coalesce(nullif(btrim(h->>'cf-connecting-ip'), ''),
                nullif(btrim(reverse(split_part(reverse(coalesce(h->>'x-forwarded-for', '')), ',', 1))), ''));
  if t is null then return 'sin-ip'; end if;
  begin
    v := t::inet;
  exception when others then
    return 'sin-ip';
  end;
  if family(v) = 6 then return network(set_masklen(v, 64))::text; end if;
  return host(v);
end $$;

create or replace function public._fallo_ingreso(p_ip text) returns void
language sql security definer set search_path = '' as $$
  delete from public.intentos_ingreso
  where (not exito and creado < now() - interval '1 day') or (exito and creado < now() - interval '7 days');
  insert into public.intentos_ingreso (ip) values (p_ip);
$$;

create or replace function public._exito_ingreso(p_ip text) returns void
language sql security definer set search_path = '' as $$
  delete from public.intentos_ingreso where exito and ip = p_ip;
  insert into public.intentos_ingreso (ip, exito) select p_ip, true where p_ip <> 'sin-ip';
$$;

create or replace function public.ingresar(p_cedula text, p_pin text)
returns jsonb language plpgsql security definer set search_path = '' set lock_timeout = '5s' as $$
declare u public.usuarios; v_tok uuid; v_ip text := public._ip_cliente();
begin
  begin
    perform pg_advisory_xact_lock(hashtext('rutas.ingresar'));
  exception when lock_not_available then
    return jsonb_build_object('error', 'Hay muchos ingresos al mismo tiempo. Intenta de nuevo en unos segundos.');
  end;
  if (select count(*) from public.intentos_ingreso
      where ip = v_ip and not exito and creado > now() - interval '10 minutes') >= 10 then
    return jsonb_build_object('error', 'Demasiados intentos fallidos desde este equipo. Espera 10 minutos.');
  end if;
  if (select count(*) from public.intentos_ingreso where not exito and creado > now() - interval '10 minutes') >= 60
     and not exists (select 1 from public.intentos_ingreso
                     where exito and ip = v_ip and creado > now() - interval '7 days') then
    return jsonb_build_object('error', 'Hay demasiados intentos fallidos en este momento. Espera unos minutos y vuelve a intentarlo.');
  end if;
  p_cedula := regexp_replace(coalesce(p_cedula,''), '\D', '', 'g');
  select * into u from public.usuarios where cedula = p_cedula for update;
  if u.id is null then
    perform public._fallo_ingreso(v_ip);
    return jsonb_build_object('error', 'Cédula o PIN incorrectos');
  end if;
  if u.bloqueado_hasta is not null and u.bloqueado_hasta > now() then
    perform public._fallo_ingreso(v_ip);
    return jsonb_build_object('error', 'Demasiados intentos. Espera 10 minutos.');
  end if;
  if u.pin_hash <> extensions.crypt(coalesce(p_pin,''), u.pin_hash) then
    update public.usuarios set
      bloqueado_hasta = case when intentos + 1 >= 5 then now() + interval '10 minutes' else bloqueado_hasta end,
      intentos = case when intentos + 1 >= 5 then 0 else intentos + 1 end
    where id = u.id;
    perform public._fallo_ingreso(v_ip);
    return jsonb_build_object('error', 'Cédula o PIN incorrectos');
  end if;
  update public.usuarios set intentos = 0, bloqueado_hasta = null where id = u.id;
  perform public._exito_ingreso(v_ip);
  delete from public.tokens where usuario_id = u.id and expira < now();
  insert into public.tokens (usuario_id) values (u.id) returning token into v_tok;
  return jsonb_build_object('token', v_tok);
end $$;

-- Las funciones internas no se llaman desde la API. ingresar() conserva sus permisos (solo anon).
revoke execute on function public._ip_cliente(), public._fallo_ingreso(text), public._exito_ingreso(text)
  from public, anon, authenticated;
