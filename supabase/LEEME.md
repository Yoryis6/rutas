# Base de datos (Supabase)

| Archivo o carpeta | Para qué sirve |
|---|---|
| `migrations/` | Cada cambio de la base, en orden (un archivo nuevo por cambio). Las que ya se aplicaron **no se modifican**: se crea otra. |
| `MODELO-TABLA-SEGURA.sql` | Modelo para crear tablas nuevas sin dejar puertas abiertas (copiar a `migrations/`, ajustar y aplicar). |
| `tests/permisos.sql` | Ataques simulados: comprueba qué puede y qué NO puede hacer cada tipo de usuario. Corre solo cada lunes y se puede correr a mano. Se deshace solo. |
| `functions/` | Funciones del servidor (Edge Functions), si el proyecto las usa. Sus claves van en los secretos de Supabase. |

## Cómo aplicar una migración
1. Supabase → tu proyecto → **SQL Editor** → **New query**.
2. Pega el archivo completo de la migración y pulsa **Run**.
3. Pega `tests/permisos.sql` completo y pulsa **Run**: todas las filas deben decir **OK**.

## Si una prueba sale en FALLA o con error
- **FALLA** en una regla general (permisos o RLS): la base tiene una puerta abierta; se corrige con una migración nueva.
- **Error «permission denied»**: casi siempre es la protección funcionando y la prueba no lo esperaba. Se corrige la prueba usando `pg_temp.sin_lectura()` o `pg_temp.sin_escritura()`. **No** se aplica el `GRANT` que sugiere Supabase.
- **Cuenta distinta a la esperada**: revisa que la prueba cuente solo sus datos de prueba (en la base real ya hay datos).
