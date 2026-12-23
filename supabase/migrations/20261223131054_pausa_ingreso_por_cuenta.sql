-- Migración aplicada en Supabase (proyecto rutas) — versión 20261223131054
-- Copia exacta de lo que está en la base; no modificar: los cambios nuevos van en otro archivo.

-- Seguridad (23-12-2026): la excepción de la pausa general vale solo para la misma cuenta.
--
-- Hallazgo de la revisión de seguridad: como cualquiera puede registrarse, un atacante podía crear su
-- cuenta, entrar con ella y así librar su conexión de la pausa general para seguir probando PIN en las
-- cuentas de los demás. Aprobado por el usuario el 23-12-2026. Ahora:
--   * Durante la pausa general (60 fallos en 10 minutos) solo entra quien ya había entrado bien con ESA
--     MISMA cuenta desde esa conexión en los últimos 7 días.
--   * Durante la pausa, una cédula que no existe (o una cuenta sin esa excepción) recibe el mismo mensaje
--     de pausa: no se revela qué cédulas están registradas.
--   * Con 300 fallos en 10 minutos (un ataque muy grande) el ingreso se pausa para todos, sin excepción.
--   * El ingreso correcto se anota con la cuenta (usuario_id); se borra a los 7 días como antes.

alter table public.intentos_ingreso add column usuario_id uuid references public.usuarios(id) on delete cascade;
drop index public.intentos_ingreso_exito;
create index intentos_ingreso_exito on public.intentos_ingreso (ip, usuario_id) where exito;
-- Las excepciones anotadas sin cuenta ya no sirven para nada.
delete from public.intentos_ingreso where exito;

drop function public._exito_ingreso(text);
create function public._exito_ingreso(p_ip text, p_usuario uuid) returns void
language sql security definer set search_path = '' as $$
  delete from public.intentos_ingreso where exito and ip = p_ip and usuario_id = p_usuario;
  insert into public.intentos_ingreso (ip, exito, usuario_id) select p_ip, true, p_usuario where p_ip <> 'sin-ip';
$$;

create or replace function public.ingresar(p_cedula text, p_pin text)
returns jsonb language plpgsql security definer set search_path = '' set lock_timeout = '5s' as $$
declare u public.usuarios; v_tok uuid; v_ip text := public._ip_cliente(); v_fallos bigint;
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
  select count(*) into v_fallos from public.intentos_ingreso where not exito and creado > now() - interval '10 minutes';
  if v_fallos >= 300 then
    return jsonb_build_object('error', 'Hay demasiados intentos fallidos en este momento. Espera unos minutos y vuelve a intentarlo.');
  end if;
  p_cedula := regexp_replace(coalesce(p_cedula,''), '\D', '', 'g');
  select * into u from public.usuarios where cedula = p_cedula for update;
  if v_fallos >= 60 and (u.id is null or not exists (
       select 1 from public.intentos_ingreso
       where exito and ip = v_ip and usuario_id = u.id and creado > now() - interval '7 days')) then
    return jsonb_build_object('error', 'Hay demasiados intentos fallidos en este momento. Espera unos minutos y vuelve a intentarlo.');
  end if;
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
  perform public._exito_ingreso(v_ip, u.id);
  delete from public.tokens where usuario_id = u.id and expira < now();
  insert into public.tokens (usuario_id) values (u.id) returning token into v_tok;
  return jsonb_build_object('token', v_tok);
end $$;

-- Las funciones internas no se llaman desde la API. ingresar() conserva sus permisos (solo anon).
revoke execute on function public._exito_ingreso(text, uuid) from public, anon, authenticated;
