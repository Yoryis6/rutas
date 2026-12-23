-- Migración aplicada en Supabase (proyecto rutas) — versión 20261223114022
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

-- Seguridad (23-12-2026): límite general de intentos de ingreso fallidos.
--
-- Antes solo había un bloqueo por cuenta (5 intentos fallidos = 10 minutos). Con un PIN de 4 dígitos,
-- alguien con una lista de cédulas podía probar unos pocos PIN en muchas cuentas a la vez sin
-- bloquear ninguna. Aprobado por el usuario el 23-12-2026. Ahora, además:
--   * Cada intento fallido (cédula que no existe, PIN equivocado o cuenta bloqueada) se anota con la
--     dirección IP de quien llama (cabecera x-forwarded-for, como indica la guía de Supabase).
--   * Una misma IP con 10 fallos en 10 minutos espera 10 minutos (también con el PIN correcto, para
--     que no pueda seguir adivinando).
--   * Si en total hay 60 fallos en 10 minutos (ataque repartido en muchas IP, o con la cabecera
--     falsificada), el ingreso se pausa para todos hasta que baje. Quien ya tiene sesión abierta no
--     se ve afectado (las sesiones duran 7 días).
--   * Los registros de más de un día se borran solos en cada intento fallido.

create table public.intentos_ingreso (
  id bigint generated always as identity primary key,
  ip text not null,
  creado timestamptz not null default now()
);
create index intentos_ingreso_ip_creado on public.intentos_ingreso (ip, creado desc);
create index intentos_ingreso_creado on public.intentos_ingreso (creado desc);
alter table public.intentos_ingreso enable row level security;
revoke all on table public.intentos_ingreso from anon, authenticated;

-- Dirección IP de quien llama: la primera de x-forwarded-for, limpia y recortada.
create or replace function public._ip_cliente() returns text
language sql stable security definer set search_path = '' as $$
  select coalesce(nullif(left(btrim(split_part(
    coalesce(nullif(current_setting('request.headers', true), ''), '{}')::json->>'x-forwarded-for', ',', 1)), 64), ''),
    'sin-ip')
$$;

create or replace function public._fallo_ingreso(p_ip text) returns void
language sql security definer set search_path = '' as $$
  delete from public.intentos_ingreso where creado < now() - interval '1 day';
  insert into public.intentos_ingreso (ip) values (p_ip);
$$;

create or replace function public.ingresar(p_cedula text, p_pin text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.usuarios; v_tok uuid; v_ip text := public._ip_cliente();
begin
  if (select count(*) from public.intentos_ingreso
      where ip = v_ip and creado > now() - interval '10 minutes') >= 10 then
    return jsonb_build_object('error', 'Demasiados intentos fallidos desde este equipo. Espera 10 minutos.');
  end if;
  if (select count(*) from public.intentos_ingreso where creado > now() - interval '10 minutes') >= 60 then
    return jsonb_build_object('error', 'Hay demasiados intentos fallidos en este momento. Espera unos minutos y vuelve a intentarlo.');
  end if;
  p_cedula := regexp_replace(coalesce(p_cedula,''), '\D', '', 'g');
  select * into u from public.usuarios where cedula = p_cedula;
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
      bloqueado_hasta = case when intentos + 1 >= 5 then now() + interval '10 minutes' else null end,
      intentos = case when intentos + 1 >= 5 then 0 else intentos + 1 end
    where id = u.id;
    perform public._fallo_ingreso(v_ip);
    return jsonb_build_object('error', 'Cédula o PIN incorrectos');
  end if;
  update public.usuarios set intentos = 0, bloqueado_hasta = null where id = u.id;
  delete from public.tokens where usuario_id = u.id and expira < now();
  insert into public.tokens (usuario_id) values (u.id) returning token into v_tok;
  return jsonb_build_object('token', v_tok);
end $$;

-- Las funciones internas no se llaman desde la API. ingresar() conserva sus permisos (solo anon).
revoke execute on function public._ip_cliente(), public._fallo_ingreso(text) from public, anon, authenticated;
