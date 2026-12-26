# 7. Seguimiento

Solo para sitios publicados. Un sitio nuevo o con pocas visitas varía mucho: di cuándo los datos no alcanzan.

## diagnostico — qué etapa está rota
*Original: seo-diagnostic. Datos: Search Console; para las etapas 3 y 4, formularios o pedidos. Semanal.*

Revisa en orden y detente en la primera que falle:
1. **Pocas impresiones:** no está indexado, o aparece para cosas que nadie busca.
2. **Impresiones bien, pocos clics:** título y descripción, o resultado que responde sin clic.
3. **Clics bien, sin contactos:** la página no responde a lo que la persona buscaba, o la acción principal no se entiende.
4. **Contactos bien, personas equivocadas:** la intención de las búsquedas.
5. **Todo bien, pero estancado:** se agotaron los temas; hay que ampliarlos.

**Límite:** no informes las cinco si la primera falla, ni hagas un segundo cambio en la misma semana. Si falta el dato de una etapa, detente ahí y dilo.

## revision-semanal — qué se movió y qué se apagó
*Original: visibility-review. Datos: Search Console. Lunes.*

1. Señala páginas con menos impresiones y clics estables, cambios de más de 3 posiciones, salidas de los 10 primeros y caídas en la misma fecha.
2. Ordena por impresiones, que se mueven antes que los clics.
3. Termina con hasta tres páginas para trabajar esta semana.

**Límite:** una semana es ruido. Solo cuenta lo que se movió igual dos semanas seguidas.

## misma-fecha — varias caídas, una causa
*Original: same-date-cluster. Datos: Search Console e historial de git.*

1. Busca el primer día de caída de cada página y agrúpalas por fecha.
2. Por grupo, mira qué cambió: `git log --since --until`, `robots.txt`, redirecciones, cabeceras, dominio o una actualización conocida de Google.
3. Investiga primero el grupo más grande.

**Límite:** no trates las páginas de un mismo grupo como problemas separados. Coincidir en fecha es una pista, no una prueba.

## cambio-de-resultados — cambió Google, no la página
*Original: serp-change-watch. Datos: página de resultados de cada búsqueda seguida.*

Anota cada semana qué aparece: respuesta con IA, fragmento destacado, videos, foros, anuncios, mapa. Si bajan los clics y la posición se mantiene, busca qué apareció encima. Eso pide la tarea `citable`, no más enlaces.

**Límite:** no llames pérdida de posición a una caída sin mirar la página de resultados.

## competidores — qué cambiaron
*Original: competitor-watch. Datos: sus páginas públicas. Semanal.*

Guarda en `docs/seo/datos/competidores/` el texto de su inicio, precios y páginas principales, y compara con la semana anterior. Informa solo cambios de fondo: promesas, precios, secciones y páginas nuevas o retiradas.

**Límite:** cada cambio con el texto de antes y el de después. La primera vez solo se guarda la base. Visita pocas páginas y con calma.

## lo-que-dejaron — lo que abandonaron
*Original: what-they-stopped. Datos: sus mapas del sitio y páginas en el tiempo.*

Compara 3 a 6 meses: secciones, tipos de página y temas que dejaron de publicar, y promesas que quitaron. Di si queda un espacio que valga la pena.

**Límite:** separa páginas borradas de redirigidas. Sin copias anteriores no hay comparación: dilo.
