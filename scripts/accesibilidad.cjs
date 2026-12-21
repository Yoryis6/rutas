// Revisión de accesibilidad (WCAG 2.2 AA) con axe-core sobre el sitio compilado.
// La usa .github/workflows/mantenimiento-complementario.yml (2026-12-20).
//
// Por qué no pa11y: pa11y convierte los resultados «por revisar» de axe (incomplete) en errores
// según su gravedad. axe los da cuando el texto está sobre una foto o un video y no puede medir
// el contraste; no son fallas. Aquí solo las violaciones cuentan como error; lo «por revisar» se
// lista como aviso para la revisión manual trimestral (docs/mantenimiento-complementario.md).
//
// Se revisa con «reducir movimiento» activo: así todas las secciones que aparecen al bajar ya
// están visibles y axe también las revisa (con la animación quedarían transparentes y las saltaría).
//
// Uso: node scripts/accesibilidad.cjs http://localhost:8099/index.html ...
// Variables: MAX (violaciones toleradas, por defecto 0) y CHROME (ruta de Chrome, opcional).
const fs = require("fs");
const puppeteer = require("puppeteer");

const ETIQUETAS = ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"];
const maximo = Number(process.env.MAX || 0);
// Solo se abren páginas .html del servidor local de la prueba: nunca otra dirección (evita que el
// script sirva para visitar sitios ajenos si alguien le pasa otra cosa; Semgrep, regla SSRF).
const PERMITIDA = /^http:\/\/(localhost|127\.0\.0\.1):8099\/[\w-]+\.html$/;

(async () => {
  // Se revisan todas las direcciones antes de abrir el navegador
  for (const url of process.argv.slice(2)) {
    if (!PERMITIDA.test(url)) throw new Error("Dirección no permitida: " + url);
  }
  const navegador = await puppeteer.launch({
    executablePath: process.env.CHROME || undefined,
    args: ["--no-sandbox", "--disable-dev-shm-usage"]
  });
  const axe = fs.readFileSync(require.resolve("axe-core/axe.min.js"), "utf8");
  let total = 0;
  for (const url of process.argv.slice(2)) {
    for (const ancho of [1280, 390]) {
      const pagina = await navegador.newPage();
      await pagina.setViewport({ width: ancho, height: ancho === 390 ? 844 : 900 });
      await pagina.emulateMediaFeatures([{ name: "prefers-reduced-motion", value: "reduce" }]);
      // La dirección ya pasó por PERMITIDA (solo localhost:8099); ver docs/mantenimiento.md, «Falsos positivos»
      await pagina.goto(url, { waitUntil: "networkidle0", timeout: 60000 }); // nosemgrep: javascript.puppeteer.security.audit.puppeteer-goto-injection.puppeteer-goto-injection
      await new Promise((r) => setTimeout(r, 1500));
      await pagina.addScriptTag({ content: axe });
      const r = await pagina.evaluate((etiquetas) =>
        axe.run(document, { runOnly: { type: "tag", values: etiquetas } }), ETIQUETAS);
      console.log(`\n== ${url} (${ancho} px): ${r.violations.length} violaciones, ${r.incomplete.length} por revisar`);
      for (const v of r.violations) {
        for (const n of v.nodes) {
          total++;
          console.log(`::error::${url} (${ancho} px) ${v.id}: ${v.help} → ${n.target.join(" ")}\n   ${n.failureSummary.replace(/\n/g, " ")}`);
        }
      }
      for (const v of r.incomplete) {
        console.log(`   por revisar: ${v.id} (${v.nodes.length}) ${v.help}`);
      }
      await pagina.close();
    }
  }
  await navegador.close();
  console.log(`\nViolaciones: ${total} (máximo permitido: ${maximo})`);
  process.exit(total > maximo ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
