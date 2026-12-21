# Mantenimiento complementario

Complemento del plan de `docs/mantenimiento.md`, según la «Guía de pruebas y mantenimiento de
sitios web» del 2026-12-20. No cambia `mantenimiento.yml`: agrega
`.github/workflows/mantenimiento-complementario.yml` y las tareas manuales que faltaban.

**Meta:** Lighthouse en 100 en las cuatro categorías (los mínimos de `lighthouserc.json` son el piso
que no se puede bajar; se suben a medida que el sitio mejora), cero errores de accesibilidad,
cero vulnerabilidades altas, nota A o A+ en cabeceras y TLS, y respaldo comprobado.

## 1. Qué agrega el proceso automático

| Revisión | Cuándo | Qué hace |
|---|---|---|
| Accesibilidad | Cada envío a `main` | axe-core (`scripts/accesibilidad.cjs`, WCAG 2.2 AA) en cada página del sitio compilado, en computador y celular; lo «por revisar» sale como aviso |
| Buscadores | Cada envío a `main` | `lang="es"`, título, descripción, `viewport` y dirección canónica en cada página pública; `robots.txt` y `sitemap.xml` con la dirección oficial |
| Pruebas de JavaScript | Cada envío a `main` | `npm test`, si `package.json` tiene ese script |
| Dominio | Lunes | Certificado con más de 21 días, vencimiento del dominio, SPF, DMARC, CAA, DNSSEC y dirección provisional redirigida |
| Vigilancia | Todos los días | El sitio responde 200 y Supabase recibe actividad para que el plan gratis no lo pause |
| Aviso | Si algo falla | Abre una incidencia en GitHub (una sola abierta; las siguientes fallas se suman como comentario) |

## 2. Configuración (una sola vez, en PowerShell dentro de la carpeta del proyecto)

```powershell
gh variable set SITIO_PROVISIONAL --body "https://PROYECTO.pages.dev"
gh variable set SUPABASE_URL --body "https://REFERENCIA.supabase.co"
gh variable set SUPABASE_PUBLICA --body "sb_publishable_..."
gh workflow run "Mantenimiento complementario"
```

- `SUPABASE_PUBLICA` es la clave pública (la misma que ya va en el sitio); nunca la `sb_secret_`.
- Si accesibilidad falla por errores que se están corrigiendo, se puede tolerar un número
  temporal con `gh variable set A11Y_MAX_ERRORES --body "5"` y bajarlo a 0 al terminar.

## 3. Registros de correo del dominio (si el dominio no envía correos)

En el DNS del dominio, dos registros TXT:

| Nombre | Contenido |
|---|---|
| `@` | `v=spf1 -all` |
| `_dmarc` | `v=DMARC1; p=reject; sp=reject; adkim=s; aspf=s` |

Si algún día el dominio envía correos (Brevo u otro), se cambian por los que indique ese servicio.

## 4. Tareas manuales nuevas

| Frecuencia | Tarea |
|---|---|
| Una vez | Monitor externo gratis (UptimeRobot o Better Stack) cada 5 minutos, con aviso al correo |
| Una vez | Enviar `sitemap.xml` a Google Search Console |
| Mensual | Google Search Console: páginas indexadas y errores de rastreo |
| Mensual | securityheaders.com y SSL Labs: nota A o A+ |
| Trimestral | Recorrer el sitio solo con teclado y con NVDA (lector de pantalla) |
| Trimestral | Revisar la lista de Ley 1581 (sección 5) |
| Anual | Actualizar versiones mayores (Node, librerías) |

## 5. Datos personales (Ley 1581 de 2012), si el sitio recoge datos

- [ ] Política de tratamiento de datos publicada y enlazada en cada formulario
- [ ] Casilla de autorización expresa, sin marcar por defecto
- [ ] Autorización del acudiente cuando hay menores de edad
- [ ] Solo se piden los datos necesarios
- [ ] Canal para consultar, corregir o borrar datos
- [ ] Aviso de cookies si hay analítica o publicidad con cookies
- [ ] Plan para avisar a la SIC y a los afectados si hay una filtración
