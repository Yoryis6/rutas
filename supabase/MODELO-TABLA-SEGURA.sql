-- =====================================================================
-- MODELO para crear una tabla nueva de forma segura en Supabase
-- =====================================================================
-- Este archivo NO se aplica: se copia a supabase/migrations/ con un nombre nuevo
-- (por ejemplo 20270115_solicitudes.sql), se ajusta y se aplica en Supabase → SQL Editor.
--
-- Por qué así (aprendido en Infinity Systems y en la Iglesia Roca de Salvación):
--   1. Supabase le da por defecto TODOS los permisos de cada tabla nueva al visitante sin
--      sesión (anon) y a cualquier usuario con sesión (authenticated), incluido TRUNCATE,
--      que vacía la tabla saltándose RLS. Por eso SIEMPRE se empieza con «revoke all».
--   2. Luego se concede solo lo que la app necesita (y a quien lo necesita).
--   3. RLS activado y políticas que dicen QUIÉN puede ver o cambiar CADA fila.
--   4. Lo que el navegador no debe decidir (fecha, autor, estado) lo pone el servidor.
--   5. Toda tabla nueva suma sus pruebas en supabase/tests/permisos.sql.
--   6. Si al probar sale «permission denied» y Supabase sugiere «GRANT … TO anon», NO se
--      aplica sin pensarlo: casi siempre el bloqueo es justo la protección que se quiere.

-- 1) La tabla (ejemplo: solicitudes de cada cliente)
create table public.solicitudes (
  id          bigint generated always as identity primary key,
  usuario_id  uuid not null default auth.uid() references auth.users (id) on delete cascade,
  mensaje     text not null check (char_length(mensaje) between 1 and 5000),
  estado      text not null default 'nueva',
  creada_en   timestamptz not null default now()
);

-- 2) Sin permisos por defecto para nadie que entre por la API
revoke all on public.solicitudes from anon, authenticated;

-- 3) Solo lo necesario: el cliente con sesión lee y crea; solo puede escribir «mensaje»
--    (usuario_id, estado y creada_en los pone el servidor con sus valores por defecto).
grant select on public.solicitudes to authenticated;
grant insert (mensaje) on public.solicitudes to authenticated;

-- 4) RLS: cada cliente solo ve y crea lo suyo
alter table public.solicitudes enable row level security;

create policy "cliente lee lo suyo" on public.solicitudes
  for select to authenticated using (usuario_id = auth.uid());

create policy "cliente crea lo suyo" on public.solicitudes
  for insert to authenticated with check (usuario_id = auth.uid());

-- 5) Si necesitas un formulario público (visitante sin sesión), concede SOLO insert de
--    las columnas del formulario y agrega la tabla a la lista de formularios públicos de
--    supabase/tests/permisos.sql:
-- grant insert (nombre, correo, mensaje) on public.contacto to anon;
-- create policy "visitante envía" on public.contacto for insert to anon with check (true);

-- 6) Limpieza general (se puede repetir sin daño): nadie desde la API vacía tablas,
--    crea disparadores ni referencias.
do $$
declare t record;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('revoke truncate, trigger, references on public.%I from anon, authenticated', t.tablename);
  end loop;
end $$;
