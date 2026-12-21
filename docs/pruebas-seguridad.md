# Pruebas de seguridad

Repetir después de cada cambio grande y cada trimestre.

## 1. Prueba automática de permisos (base de datos)

1. Entra a Supabase → tu proyecto → **SQL Editor** → **New query**.
2. Copia y pega completo el archivo `supabase/tests/permisos.sql` y pulsa **Run**.
3. Revisa la tabla de resultados: **todas las filas deben decir «OK»**. Si alguna dice «FALLA», no publiques cambios y revisa esa regla.

El script crea usuarios de prueba, intenta todo lo que no deberían poder hacer y al final **deshace todo**: no deja datos de prueba. También corre solo cada lunes (ver `docs/mantenimiento.md`).

**Si sale un error en rojo o una FALLA:**
- **«permission denied for table …»** con la sugerencia «GRANT … TO anon»: **no apliques ese GRANT**. Es la base de datos bloqueando lo que debe bloquear; la prueba no lo esperaba. Pide que se corrija la prueba usando `pg_temp.sin_lectura()` o `pg_temp.sin_escritura()`.
- **FALLA en «Nadie desde la API puede vaciar tablas…» o «El visitante no puede cambiar ni borrar…»**: una tabla se creó sin `revoke all`. Se corrige con una migración nueva (ver `supabase/MODELO-TABLA-SEGURA.sql`, punto 6).
- **Una cuenta distinta a la esperada** (por ejemplo «4 visibles, debe ser 3»): la prueba está contando datos reales; debe contar solo los de prueba.
- **Un dato de prueba que «no aparece»**: la prueba no lo creó como lo haría la app (fechas, estados, aprobaciones). Se ajusta la prueba, no las reglas, salvo que se confirme que la regla está mal.

## 2. Pruebas manuales en el navegador

Usa una ventana de incógnito para cada tipo de usuario. Agrega las pruebas propias del proyecto al final.

| # | Prueba | Qué debe pasar |
|---|---|---|
| 1 | Sin iniciar sesión, abre cada página privada | Pide iniciar sesión, sin mostrar ningún dato |
| 2 | Con una cuenta sin permisos, abre las páginas de administración | «Acceso no autorizado», sin datos |
| 3 | En cada formulario, escribe `<script>alert(1)</script><img src=x onerror=alert(2)>` y envíalo | Donde se muestre, se ve como texto; **no** sale ninguna alerta |
| 4 | Adjunta un archivo de tipo o tamaño no permitido | Mensaje claro en español; no se envía |
| 5 | Registro con correo temporal o contraseña débil | Mensaje claro; no crea la cuenta |
| 6 | Pulsa dos veces rápido un botón que guarda algo | Se ejecuta una sola vez |
| 7 | Entra a una página privada, cierra sesión y pulsa «atrás» | Vuelve a pedir sesión; no se ven datos |
| 8 | F12 → **Aplicación** → Almacenamiento local | Solo la sesión; ningún dato de otras personas ni contraseñas |
| 8b | Revisa que `CUENTAS*.md`, `.env` y `.vscode/` no estén en GitHub | No aparecen en el repositorio (están en `.gitignore`) |
| 9 | F12 → **Red** en una página privada | Las respuestas solo traen lo que ese usuario puede ver |
| 10 | F12 → **Consola** en cada página | Sin errores rojos de «Content Security Policy» |
| 11 | En el celular: menú, inicio de sesión y formularios | Todo cabe en la pantalla y responde |

## 3. Revisión de secretos (antes de publicar)

En la carpeta del proyecto, en la terminal de VS Code:

```
git log -p --all | findstr /R "sb_secret_ service_role xkeysib- xsmtpsib- sk_live_"
```

No debe aparecer ninguna clave (solo menciones en la documentación).

## 4. Revisión de cabeceras del sitio publicado

En cualquier ventana de PowerShell (cambia la dirección):

```
curl.exe -sI http://midominio.com
curl.exe -sI https://www.midominio.com/panel
```

El primero debe redirigir (301 o 308) a `https://www.`; el segundo debe traer `strict-transport-security`,
`content-security-policy`, `x-robots-tag: noindex` y `cache-control: no-store`.
