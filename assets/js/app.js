{
const URL_SB='https://jynblbunspdkfjdxgjme.supabase.co';
const KEY_SB='sb_publishable_xpaRhtY54yeuKH16HJ84aw_F9mmdqXY';
const DEN=[100000,50000,20000,10000,5000,2000];
const TZ='America/Bogota';
const $=i=>document.getElementById(i);
const fmt=n=>'$'+Math.round(n||0).toLocaleString('es-CO');
const num=s=>parseInt(String(s??'').replace(/\D/g,''),10)||0;
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const hora=t=>t?new Date(t).toLocaleTimeString('es-CO',{timeZone:TZ,hour:'numeric',minute:'2-digit'}):'';
const fechaHora=t=>t?new Date(t).toLocaleString('es-CO',{timeZone:TZ,day:'2-digit',month:'2-digit',year:'numeric',hour:'numeric',minute:'2-digit',second:'2-digit'}):'';
const fechaLarga=d=>new Date(d+'T12:00:00').toLocaleDateString('es-CO',{weekday:'long',day:'numeric',month:'long',year:'numeric'});

let token=null;try{token=localStorage.getItem('ruta_token')}catch(e){}
let E=null; // estado actual
let poll=null;
/* ajusta el tamaño de cada cifra grande para que quepa en su casilla */
const ajustar=()=>requestAnimationFrame(()=>document.querySelectorAll('.big,.den .st,.ped .v').forEach(e=>{if(!e.offsetParent)return;const w=e.clientWidth;if(!w)return;let s=+(e.dataset.max||(e.dataset.max=parseFloat(getComputedStyle(e).fontSize)));e.style.fontSize=s+'px';while(e.scrollWidth>w&&s>14){s-=1;e.style.fontSize=s+'px'}}));
addEventListener('resize',ajustar);
/* Redondeo del efectivo en el arqueo (decisión del usuario, 21-12-2026): se miran los dos últimos
   dígitos; de 00 a 25 baja a 00, de 26 a 75 queda en 50 y de 76 a 99 sube al siguiente 100.
   Ejemplos: 500.025 → 500.000; 85.642 → 85.650; 85.680 → 85.700. La factura conserva su valor exacto. */
const red50=v=>{v=Math.round(Number(v)||0);const r=v%100,b=v-r;return r<=25?b:r<=75?b+50:b+100};
const efRed=ps=>(ps||[]).filter(p=>!p.anulado).reduce((s,p)=>s+red50(pEf(p)),0);
/* Negocio · encargado · dirección · teléfono (enlace para llamar). Todo escapado con esc(). */
const cliTxt=(neg,nom,dir,telefono)=>{const tel=String(telefono||'').replace(/\D/g,''),t=[neg,nom,dir].filter(Boolean).map(esc).join(' · ');return t+(tel?`${t?' · ':''}<a href="tel:${tel}">${tel}</a>`:'')};
const esAdmin=()=>!!(E&&E.usuario&&(E.usuario.rol==='admin'||E.usuario.admin));

async function rpc(fn,args={}){
  const r=await fetch(`${URL_SB}/rest/v1/rpc/${fn}`,{method:'POST',headers:{apikey:KEY_SB,'Content-Type':'application/json'},body:JSON.stringify(args)});
  const d=await r.json().catch(()=>null);
  if(!r.ok){const m=(d&&d.message)||'Error de conexión';if(m.startsWith('SESION_VENCIDA')){salir(true)}throw new Error(m.replace(/^[A-Z_]+: /,''))}
  if(d&&d.error)throw new Error(d.error);
  return d;
}
const ver=id=>{for(const v of['vAuth','vBar','vIni','vMain','vHist'])$(v).classList.toggle('hidden',!id.includes(v));
  // botones del final (30-12-2026): Historial, Administración, Exportar, Cerrar o Reabrir jornada y Salir van abajo; los de la jornada solo con ella a la vista
  $('vPie').classList.toggle('hidden',!id.includes('vBar'));$('bExcel').classList.toggle('hidden',!id.includes('vMain'));
  if(!id.includes('vMain')){$('bCerrar').classList.add('hidden');$('bReab').classList.add('hidden')}};
const seg=(id,cb)=>{const bs=[...$(id).querySelectorAll('button')];const set=v=>bs.forEach(b=>b.setAttribute('aria-pressed',b.dataset.v===v));bs.forEach(b=>b.addEventListener('click',()=>{set(b.dataset.v);cb&&cb(b.dataset.v)}));return{get:()=>bs.find(b=>b.getAttribute('aria-pressed')==='true').dataset.v,set}};
const money=el=>el.addEventListener('input',()=>{const n=num(el.value);el.value=n?n.toLocaleString('es-CO'):''});
/* Los productos se anotan por su ítem (número), no por nombre (30-12-2026); los anotados antes con nombre se muestran igual. */
const itm=v=>/^\d+$/.test(String(v??''))?'ítem '+v:esc(v);
const digits=el=>el.addEventListener('input',()=>{el.value=el.value.replace(/\D/g,'')});

/* ===== ingreso y registro ===== */
const rol=seg('rRol');
const tab=reg=>{$('tIng').setAttribute('aria-selected',!reg);$('tReg').setAttribute('aria-selected',reg);$('fIng').classList.toggle('hidden',reg);$('fReg').classList.toggle('hidden',!reg)};
$('tIng').onclick=()=>tab(false);$('tReg').onclick=()=>tab(true);
['iCed','iPin','rCed','rCel','rPin','rPin2','pNum','cTel','edCTel','fNum','raCod','jRuta','fCod','nvNum','edNum','dlProd','dlNuevo','nvProd','nvNuevo'].forEach(i=>digits($(i)));
/* Al completar una casilla de largo fijo pasa sola a la siguiente (30-12-2026): # de pedido (2 dígitos) →
   código de la factura (6) → valor; en el registro, celular (10) → PIN (4) → repetir PIN. */
const saltar=(de,a)=>$(de).addEventListener('input',()=>{const el=$(de);if(el.value.length>=el.maxLength)$(a).focus()});
saltar('rCel','rPin');saltar('rPin','rPin2');
/* Datos del cliente (opcionales). El servidor los vuelve a limpiar y validar. */
const leerCli=(g,n,d,t)=>({negocio:$(g).value.trim(),nombre:$(n).value.trim(),direccion:$(d).value.trim(),telefono:$(t).value.replace(/\D/g,'')});
const errCli=c=>c.telefono&&(c.telefono.length<7||c.telefono.length>10)?'El teléfono del cliente debe tener entre 7 y 10 dígitos.':'';
const borrarCli=()=>['cNeg','cNom','cDir','cTel'].forEach(i=>$(i).value='');
const entrar=t=>{token=t;try{localStorage.setItem('ruta_token',t)}catch(e){}cargar()};
$('fIng').addEventListener('submit',async e=>{e.preventDefault();$('eIng').textContent='';
  try{const d=await rpc('ingresar',{p_cedula:$('iCed').value,p_pin:$('iPin').value});$('iPin').value='';entrar(d.token)}catch(x){$('eIng').textContent=x.message}});
$('fReg').addEventListener('submit',async e=>{e.preventDefault();$('eReg').textContent='';
  if($('rPin').value!==$('rPin2').value){$('eReg').textContent='Los PIN no coinciden';return}
  try{const d=await rpc('registrar',{p_cedula:$('rCed').value,p_nombre:$('rNom').value,p_celular:$('rCel').value,p_pin:$('rPin').value,p_rol:rol.get()});$('fReg').reset();entrar(d.token)}catch(x){$('eReg').textContent=x.message}});
async function salir(silencioso){clearInterval(poll);if(token&&!silencioso)rpc('salir',{p_token:token}).catch(()=>{});token=null;E=null;try{localStorage.removeItem('ruta_token')}catch(e){}ver(['vAuth'])}
$('bSalir').onclick=()=>salir();

/* ===== carga y refresco ===== */
async function cargar(){
  if(!token){ver(['vAuth']);return}
  try{E=await rpc('estado',{p_token:token})}catch(x){if(token){$('aviso').textContent=x.message}return}
  preguntar=true;pintar();
  clearInterval(poll);
  poll=setInterval(()=>{if(document.visibilityState==='visible'&&$('vHist').classList.contains('hidden'))refrescar()},4000);
}
async function refrescar(){try{E=await rpc('estado',{p_token:token});pintar()}catch(x){}}
document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible'&&token)refrescar()});

let preguntar=false,avHtml=null,facHtml=null;
function pintar(){
  const u=E.usuario,j=E.jornada,preg=preguntar;preguntar=false;
  $('bHist').textContent='Historial';$('bAdm').classList.toggle('hidden',!esAdmin()||u.rol==='admin');
  if(E.metodos&&E.metodos.join()!==METODOS.join()){METODOS=E.metodos;armarMetodos()}
  $('bWho').innerHTML=`${esc(u.nombre)} · ${u.rol==='admin'?'Administrador':u.rol==='conductor'?'Conductor':'Auxiliar'}`;
  if(u.rol==='admin'){$('bTit').textContent='Administración';if($('vHist').classList.contains('hidden'))abrirHist(true);return}
  if(!j){avHtml=null;ver(['vBar','vIni']);$('iniFecha').textContent=fechaLarga(E.hoy);$('jCond').classList.toggle('hidden',u.rol!=='conductor');return}
  if(!$('vHist').classList.contains('hidden'))return;
  ver(['vBar','vMain']);
  $('bTit').textContent='Ruta '+j.ruta;
  let chips=`<span class="chip">${fechaLarga(j.fecha)}</span>`;
  if(j.rol==='conductor')chips+=`<span class="chip">Placa ${esc(j.placa)}</span>`;
  if(j.cerrada)chips+=`<span class="chip warn">Jornada cerrada</span>`;
  $('bWho').innerHTML+=`<div class="mt6">${chips}</div>`;
  let av='';
  // aviso para cargar las facturas de la ruta si todavía no hay ninguna
  $('facDet').classList.toggle('hidden',!E.facturas_ok);
  if(E.facturas_ok&&!j.cerrada&&!(E.facturas||[]).length)av+=`<div class="card compacta aviso-fac"><span>Todavía no hay facturas cargadas para la ruta <b>${esc(j.ruta)}</b>. Cárgalas y luego liquida cada una al entregarla.</span><button type="button" id="avFac">Cargar facturas</button></div>`;
  // solo se vuelve a pintar si cambió, para no perder el foco del botón con el refresco
  if(avHtml!==av){avHtml=av;$('aviso').innerHTML=av}
  $('fPed').querySelectorAll('input,button').forEach(el=>el.disabled=j.cerrada);
  $('bCerrar').classList.toggle('hidden',j.cerrada);$('bReab').classList.toggle('hidden',!j.cerrada);
  pintarFacturas(j);verFactura();
  const T=totales(j.pedidos);
  $('tEf').textContent=fmt(T.ef);$('cEf').textContent=pl(T.cef);
  $('tNq').textContent=fmt(T.dig);$('cNq').textContent=desgl(T);
  $('tAll').textContent=fmt(T.ef+T.dig);$('cAll').textContent=(T.dev?`Devoluciones ${fmt(T.dev)} · `:'')+(T.ult?'Último: '+hora(T.ult):'Sin pedidos aún');
  $('tCnt').textContent=T.n;$('cCnt').textContent=detCnt(T);
  // resumen en los botones del menú
  const pend=(E.facturas||[]).filter(f=>!f.usada).length;
  $('mFac').textContent=(E.facturas||[]).length?`${pend} por liquidar de ${(E.facturas||[]).length}`:'Sin facturas';
  // en rojo mientras haya facturas por liquidar (30-12-2026)
  $('mFac').parentElement.classList.toggle('pendiente',pend>0&&!j.cerrada);
  $('mPed').textContent=pl(T.n);
  $('lista').innerHTML=listaPedidos(j.pedidos,!j.cerrada,j.rol);
  $('bNov').classList.toggle('hidden',j.cerrada||!j.pedidos.some(p=>!p.anulado));
  $('sugList').innerHTML=[...new Set(['Ancheta',...(j.sugerencias||[])])].map(d=>`<option value="${esc(d)}">`).join('');
  // total de toda la ruta (30-12-2026): si conductor y auxiliar trabajan la misma ruta, los dos ven la suma;
  // cada uno sigue con su propio arqueo
  const R=E.ruta;$('tRuta').classList.toggle('hidden',!R||R.personas<2);
  if(R&&R.personas>1){const h=`<span>Total de toda la ruta ${esc(j.ruta)}</span><div class="big num">${fmt(R.total)}</div><small>${pl(R.pedidos)} · ${R.detalle.map(d=>`${d.propia?'Tú':esc(d.nombre)} (${d.rol==='conductor'?'conductor':'auxiliar'}) ${fmt(d.total)}`).join(' · ')}</small>`;
    if($('tRuta').dataset.h!==h){$('tRuta').dataset.h=h;$('tRuta').innerHTML=h}}
  // arqueo
  if(!arqListo||j.cerrada){const a=j.arqueo||{cantidades:{},monedas:0};DEN.forEach(d=>{const el=$('b'+d);if(document.activeElement!==el)el.value=a.cantidades[d]||''});if(document.activeElement!==$('mon'))$('mon').value=a.monedas?Number(a.monedas).toLocaleString('es-CO'):'';arqListo=true}
  DEN.forEach(d=>$('b'+d).disabled=j.cerrada);$('mon').disabled=j.cerrada;
  arqueo();ajustar();
  if(preg&&!$('dJor').open)preguntarJornada();
}
const norm=s=>String(s||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/\s+/g,' ').trim();
/* Neto a cobrar = valor de la factura − devoluciones. Los pagos guardados ya suman el neto. */
const neto=p=>Number(p.valor)-Number(p.devuelto||0);
const pagosDe=p=>p.pagos&&Object.keys(p.pagos).length?p.pagos:neto(p)>0?{[p.metodo==='Mixto'?'Efectivo':p.metodo]:neto(p)}:{};
const pEf=p=>Number(pagosDe(p).Efectivo||0);
const totales=ps=>{const a=(ps||[]).filter(p=>!p.anulado),por={};a.forEach(p=>Object.entries(pagosDe(p)).forEach(([k,v])=>por[k]=(por[k]||0)+Number(v)));
  const ef=por.Efectivo||0,dig=Object.entries(por).filter(([k])=>k!=='Efectivo').reduce((t,[,v])=>t+v,0);
  const es=a.filter(p=>p.tipo==='especial'),ult=a.reduce((m,p)=>p.creado>m?p.creado:m,'');
  const nvs=a.flatMap(p=>p.novedades||[]),devs=nvs.filter(n=>n.tipo==='devolucion'),cams=nvs.filter(n=>n.tipo==='cambio');
  return{ef,dig,nq:dig,por,bruto:a.reduce((t,p)=>t+Number(p.valor),0),dev:a.reduce((t,p)=>t+Number(p.devuelto||0),0),ndev:devs.length,cam:cams.reduce((t,n)=>t+Number(n.valor),0),ncam:cams.length,
    cef:a.filter(p=>pEf(p)>0).length,cnq:a.filter(p=>neto(p)>pEf(p)).length,n:a.length,ncon:a.length-es.length,nesp:es.length,und:es.reduce((t,p)=>t+Number(p.cantidad||1),0),nanul:(ps||[]).filter(p=>p.anulado).length,ult}};
const detCnt=T=>[`${T.ncon} con número`,...(T.nesp?[`${T.nesp} ${T.nesp===1?'especial':'especiales'} (${T.und} und.)`]:[]),...(T.nanul?[`${T.nanul} ${T.nanul===1?'anulado':'anulados'}`]:[])].join(' · ');
const desgl=T=>{const l=Object.entries(T.por).filter(([k,v])=>k!=='Efectivo'&&v>0).map(([k,v])=>`${k} ${fmt(v)}`);return l.length?l.join(' · '):pl(T.cnq)};
const pl=n=>n+(n===1?' pedido':' pedidos');
const arqTot=a=>a?DEN.reduce((s,d)=>s+(num(a.cantidades?.[d])*d),0)+Number(a.monedas||0):0;
const arqTxt=j=>j.arqueo?`<p class="mute fs14">Arqueo contado: <b class="num">${fmt(arqTot(j.arqueo))}</b> · actualizado ${hora(j.arqueo.actualizado)}</p>`:'';
const VP={};
function listaPedidos(ps,editable,rolJ,admin){
  if(!ps||!ps.length)return '<p class="empty">Sin pedidos todavía.</p>';
  return ps.slice().reverse().map(p=>{
    const nota=p.anulado?'Anulado':p.ediciones?`Editado ${p.ediciones} ${p.ediciones===1?'vez':'veces'}`:'';
    VP[p.id]={p,editable,admin};
    const ed=(editable&&!p.anulado)||admin?`<button type="button" data-ed="${esc(p.id)}">${!admin&&p.ediciones>=1?'Editar (admin)':'Editar'}</button>`:'';
    const btn=`<span class="acc"><button type="button" class="pri" data-vp="${esc(p.id)}">Ver</button>${ed}</span>`;
    const tit=p.tipo==='especial'?`${esc(p.descripcion)} × ${p.cantidad}`:`Pedido ${esc(p.numero)}`;
    const cli=cliTxt(p.cliente_negocio,p.cliente_nombre,p.cliente_direccion,p.cliente_telefono);
    const det=(p.tipo==='especial'?` · ${p.cantidad} × ${fmt(p.valor_unitario)}`:'')+(p.metodo==='Mixto'?' · '+Object.entries(pagosDe(p)).map(([k,v])=>`${esc(k)} ${fmt(v)}`).join(' + '):'');
    // devoluciones (bajan el cobro) y cambios (solo control), con «Quitar» mientras la jornada está abierta
    const nov=(p.novedades||[]).map(n=>`<div class="s nov">${n.tipo==='devolucion'?`Devolución: ${itm(n.producto)} · <b class="num">−${fmt(n.valor)}</b>`:`Cambio: ${itm(n.producto)} → ${itm(n.producto_nuevo)} · ${fmt(n.valor)}`}${editable&&!p.anulado&&!admin?` <button type="button" class="mini" data-nq="${esc(n.id)}">Quitar</button>`:''}</div>`).join('');
    const bnv=editable&&!p.anulado&&!admin?`<button type="button" class="mini" data-nv="${esc(p.id)}">Devolución o cambio</button>`:'';
    const dev=Number(p.devuelto||0)?`<small class="mute num">de ${fmt(p.valor)}</small>`:'';
    return `<div class="ped ${p.anulado?'anul':''}" data-vfila="${esc(p.id)}"><div><b>${tit}</b>${cli?`<div class="s cli-l">${cli}</div>`:''}<div class="s">${hora(p.creado)}${det}${nota?' · '+nota:''}</div>${nov}${bnv}</div><div class="valor"><span class="v num">${fmt(neto(p))}</span>${dev}<span class="tag ${esc(p.metodo)}">${esc(p.metodo)}</span></div>${btn}</div>`}).join('');
}

/* Ver un pedido completo (30-12-2026): al tocar el pedido o su botón «Ver» en «Mis pedidos» (o en el historial)
   se abre una ventana solo para consultar, sin entrar a editar. Todo texto que viene de la base pasa por esc(). */
function verPedido(id){const r=VP[id];if(!r)return;const {p,editable,admin}=r,esp=p.tipo==='especial';
  const f=!esp&&E&&(E.facturas||[]).find(x=>String(x.numero).trim()===String(p.numero).trim());
  const fila=(k,v)=>`<div class="vp-f"><span class="mute">${k}</span><b>${v}</b></div>`;
  const devs=(p.novedades||[]).filter(n=>n.tipo==='devolucion'),cams=(p.novedades||[]).filter(n=>n.tipo!=='devolucion');
  const pagos=Object.entries(pagosDe(p));
  let h='';
  h+=fila('Estado',p.anulado?'Anulado':'Activo');
  h+=fila('Registrado',esc(fechaHora(p.creado)));
  if(p.actualizado&&p.actualizado!==p.creado)h+=fila('Última modificación',esc(fechaHora(p.actualizado)));
  h+=fila('Ediciones',p.ediciones?`${p.ediciones} ${p.ediciones===1?'vez':'veces'}`:'Ninguna');
  if(esp){h+=fila('Producto',esc(p.descripcion));h+=fila('Cantidad',esc(p.cantidad));h+=fila('Valor por unidad',fmt(p.valor_unitario))}
  else{h+=fila('# de pedido',esc(p.numero));if(f&&f.codigo)h+=fila('Código de la factura',esc(f.codigo))}
  const cli=cliTxt(p.cliente_negocio,p.cliente_nombre,p.cliente_direccion,p.cliente_telefono);if(cli)h+=fila('Cliente',cli);
  if(f&&(f.descuentos||[]).length&&f.valor_bruto){h+=fila('Valor de la factura',`<span class="num">${fmt(f.valor_bruto)}</span>`);
    h+=`<h3 class="vp-t">Descuentos de la factura</h3>`+f.descuentos.map(d=>fila(itm(d.producto),`<span class="num">−${fmt(d.valor)}</span>`)).join('');
    h+=fila('Factura con descuentos',`<span class="num">${fmt(p.valor)}</span>`)}
  else h+=fila(esp?'Valor total':'Valor de la factura',`<span class="num">${fmt(p.valor)}</span>`);
  if(devs.length)h+=`<h3 class="vp-t">Descuentos y devoluciones</h3>`+devs.map(n=>fila(itm(n.producto),`<span class="num">−${fmt(n.valor)}</span>`)).join('');
  if(cams.length)h+=`<h3 class="vp-t">Cambios (solo control)</h3>`+cams.map(n=>fila(`${itm(n.producto)} → ${itm(n.producto_nuevo)}`,`<span class="num">${fmt(n.valor)}</span>`)).join('');
  h+=`<h3 class="vp-t">Pago</h3>`+fila('Método',esc(p.metodo))+(p.metodo==='Mixto'?pagos.map(([k,v])=>fila(esc(k),`<span class="num">${fmt(v)}</span>`)).join(''):'');
  h+=`<div class="vp-tot"><span>Total cobrado</span><b class="num">${fmt(neto(p))}</b></div>`;
  $('vpTit').textContent=esp?`${p.descripcion} × ${p.cantidad}`:`Pedido ${p.numero}`;
  $('vpCuerpo').innerHTML=h;
  const ed=(editable&&!p.anulado)||admin;$('vpEd').classList.toggle('hidden',!ed);$('vpEd').dataset.ed=p.id;
  $('vpEd').textContent=!admin&&p.ediciones>=1?'Editar (admin)':'Editar';
  $('dVer').showModal()}
document.addEventListener('click',e=>{const b=e.target.closest('[data-vp]');if(b){verPedido(b.dataset.vp);return}
  if(e.target.closest('button,a,input,select,label,textarea'))return;const r=e.target.closest('[data-vfila]');if(r)verPedido(r.dataset.vfila)});
$('vpEd').addEventListener('click',()=>$('dVer').close(),true);

/* ===== iniciar jornada ===== */
$('fIni').addEventListener('submit',async e=>{e.preventDefault();$('eIni').textContent='';
  try{E=await rpc('iniciar_jornada',{p_token:token,p_ruta:$('jRuta').value,p_placa:$('jPlaca').value||null,p_auxiliar:null});arqListo=false;pintar()}catch(x){$('eIni').textContent=x.message}});

/* ===== pedidos ===== */
let METODOS=['Efectivo','Nequi','Bold','Daviplata','Bancolombia'];const BILL=()=>METODOS.filter(m=>m!=='Efectivo');
const getM=id=>{const b=$(id).querySelector('[aria-pressed=true]');return b?b.dataset.v:'Efectivo'};
const MIXDE={pMet:'pMix',edMet:'edMix',dlMet:'dlMix'};
const setM=(id,v)=>{$(id).querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',b.dataset.v===v));$(MIXDE[id]).classList.toggle('hidden',v!=='Mixto');if(id==='dlMet')$('dlVerQr').classList.toggle('hidden',v==='Efectivo')};
function armarMetodos(){for(const [id,f] of [['pMet','pMixF'],['edMet','edMixF'],['dlMet','dlMixF']]){const cur=getM(id),todos=[...METODOS,'Mixto'];
  $(id).innerHTML=todos.map(m=>`<button type="button" data-v="${esc(m)}" aria-pressed="false">${esc(m)}</button>`).join('');setM(id,todos.includes(cur)?cur:'Efectivo');
  $(f).innerHTML=BILL().map(m=>`<div><label>${esc(m)}</label><input class="num mixIn" data-m="${esc(m)}" inputmode="numeric" placeholder="$0" aria-label="Pagado por ${esc(m)}"></div>`).join('')}}
const leerMix=f=>{const o={};$(f).querySelectorAll('.mixIn').forEach(i=>{const n=num(i.value);if(n)o[i.dataset.m]=n});return o};
const sumO=o=>Object.values(o).reduce((a,b)=>a+b,0);
const validaMix=(o,total)=>{const s=sumO(o);if(!s)return 'En pago mixto escribe cuánto se pagó por cada billetera.';if(s>total)return 'Lo pagado por billeteras supera el valor.';if(Object.keys(o).length+(total-s>0?1:0)<2)return 'Si fue todo por una sola billetera, elige esa billetera en vez de Mixto.';return ''};
const textoPago=(m,o,total)=>m!=='Mixto'?m:[...Object.entries(o).map(([k,v])=>`${k} ${fmt(v)}`),...(total-sumO(o)>0?[`efectivo ${fmt(total-sumO(o))}`]:[])].join(' + ');
armarMetodos();
const totalActual=()=>tipo.get()==='especial'?num($('eCant').value)*num($('eVal').value):num($('pVal').value);
const pMixR=()=>{$('pEfR').textContent=fmt(Math.max(0,totalActual()-sumO(leerMix('pMixF'))))};
['pMet','edMet','dlMet'].forEach(id=>$(id).addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;setM(id,b.dataset.v);id==='pMet'?pMixR():id==='dlMet'?dlMixR():edMixR()}));
/* QR de pago en pantalla completa (30-12-2026): se abre solo al escoger una billetera o Mixto al liquidar,
   y con «Mostrar código QR de pago» se vuelve a abrir; al cerrarlo se sigue con la liquidación. */
const qrAbrir=()=>{if(!$('dQr').open)$('dQr').showModal();$('qrCerrar').focus()};
$('dlMet').addEventListener('click',e=>{const b=e.target.closest('button');if(b&&b.dataset.v!=='Efectivo')qrAbrir()});
$('dlVerQr').onclick=qrAbrir;
$('qrCerrar').onclick=()=>$('dQr').close();
$('dQr').addEventListener('close',()=>{const m=getM('dlMet');m==='Mixto'?$('dlMixF').querySelector('input')?.focus():$('dlOk').focus()});
document.addEventListener('input',e=>{if(!e.target.classList.contains('mixIn'))return;const n=num(e.target.value);e.target.value=n?n.toLocaleString('es-CO'):'';e.target.closest('#pMixF')?pMixR():e.target.closest('#dlMixF')?dlMixR():edMixR()});
money($('pVal'));
['pVal','eCant','eVal'].forEach(i=>$(i).addEventListener('input',()=>pMixR()));money($('eVal'));digits($('eCant'));digits($('edCant'));
let tipo;tipo=seg('pTipo',v=>{verFactura();pMixR();$('fNorm').classList.toggle('hidden',v!=='pedido');$('fEsp').classList.toggle('hidden',v!=='especial');$('ePed').textContent=''});
const eTot=()=>{$('eTot').textContent=fmt(num($('eCant').value)*num($('eVal').value))};
$('eCant').addEventListener('input',eTot);$('eVal').addEventListener('input',eTot);
$('qMenos').onclick=()=>{$('eCant').value=Math.max(1,num($('eCant').value)-1);eTot();pMixR()};
$('qMas').onclick=()=>{$('eCant').value=num($('eCant').value)+1;eTot();pMixR()};
$('fPed').addEventListener('submit',async e=>{e.preventDefault();const m=getM('pMet'),pg=m==='Mixto'?leerMix('pMixF'):null;
  if(pg){const er=validaMix(pg,totalActual());if(er){$('ePed').textContent=er;return}}
  const pago=textoPago(m,pg||{},totalActual());
  const fac=tipo.get()==='pedido'?facDe($('pNum').value):null;
  const cl=null,ec='';if(ec){$('ePed').textContent=ec;return}
  try{
    if(tipo.get()==='especial'){
      const d=$('eDesc').value.trim(),c=num($('eCant').value),v=num($('eVal').value);
      if(!d||!c||!v){$('ePed').textContent='Completa producto, cantidad y valor.';return}
      E=await rpc('agregar_especial',{p_token:token,p_descripcion:d,p_cantidad:c,p_valor_unitario:v,p_metodo:m,p_pagos:pg,p_cliente:cl});
      $('ePed').textContent='';msgMenu(`${d} × ${c} registrado: ${fmt(c*v)} en ${pago} · ${hora(new Date())}`);$('eDesc').value='';$('eCant').value='1';$('eVal').value='';eTot();$('dReg').close();
    }else{
      const n=$('pNum').value.trim(),v=num($('pVal').value);
      if(!n||!v){$('ePed').textContent='Completa número y valor.';return}
      E=await rpc('agregar_pedido',{p_token:token,p_numero:n,p_valor:v,p_metodo:m,p_pagos:pg,p_cliente:cl});
      $('ePed').textContent=`Pedido ${n} agregado: ${fmt(v)} en ${pago} · ${hora(new Date())}`;$('pNum').value='';$('pVal').value='';facAuto=false;$('pNum').focus();
    }
    borrarCli();$('pMixF').querySelectorAll('input').forEach(i=>i.value='');pMixR();pintar()}catch(x){$('ePed').textContent=x.message}});

/* ===== edición ===== */
const edTotal=()=>edP&&edP.tipo==='especial'?num($('edCant').value)*num($('edVal').value):num($('edVal').value);
/* Con devoluciones, el pago se reparte sobre el neto (valor − lo devuelto). */
const edNeto=()=>edTotal()-Number(edP&&edP.devuelto||0);
const edMixR=()=>{$('edEfR').textContent=fmt(Math.max(0,edNeto()-sumO(leerMix('edMixF'))))};
money($('edVal'));
['edVal','edCant'].forEach(i=>$(i).addEventListener('input',()=>edMixR()));let edP=null,edJornada=null;
document.addEventListener('click',e=>{const b=e.target.closest('[data-ed]');if(!b)return;
  const fuente=edJornada&&!$('vHist').classList.contains('hidden')?edJornada:E.jornada;
  const p=fuente.pedidos.find(x=>x.id===b.dataset.ed);if(!p)return;edP=p;
  const admin=esAdmin();
  const esp=p.tipo==='especial';$('edNorm').classList.toggle('hidden',esp);$('edEsp').classList.toggle('hidden',!esp);
  $('edValL').textContent=esp?'Valor por unidad ($)':'Valor ($)';$('edDesc').value=p.descripcion||'';$('edCant').value=p.cantidad||1;
  $('edNum').value=p.numero||'';$('edVal').value=Number(esp?p.valor_unitario:p.valor).toLocaleString('es-CO');setM('edMet',p.metodo);const pgs=pagosDe(p);$('edMixF').querySelectorAll('.mixIn').forEach(i=>{const v=p.metodo==='Mixto'?Number(pgs[i.dataset.m]||0):0;i.value=v?v.toLocaleString('es-CO'):''});edMixR();$('edCNeg').value=p.cliente_negocio||'';$('edCNom').value=p.cliente_nombre||'';$('edCDir').value=p.cliente_direccion||'';$('edCTel').value=p.cliente_telefono||'';$('edAnu').checked=false;$('eEd').textContent='';
  // con factura, el valor y el cliente no se cambian (el servidor también lo impide)
  const conFac=!esp&&!!facDe(p.numero);$('edVal').readOnly=conFac;$('edFac').classList.toggle('hidden',!conFac);
    $('edInfo').textContent=admin?'Como administrador puedes corregir cualquier pedido.':p.ediciones===0?'Tienes una sola edición libre para este pedido.':'Ya usaste la edición libre. Solo el administrador puede corregirlo.';
  $('edOk').disabled=!admin&&p.ediciones>=1;
  $('dEd').showModal()});
$('edCan').onclick=()=>$('dEd').close();
$('fEd').addEventListener('submit',async e=>{e.preventDefault();const em=getM('edMet'),epg=em==='Mixto'?leerMix('edMixF'):null;
  if(epg&&!$('edAnu').checked){const er=validaMix(epg,edNeto());if(er){$('eEd').textContent=er;return}}
  const ecl=leerCli('edCNeg','edCNom','edCDir','edCTel'),ece=$('edAnu').checked?'':errCli(ecl);if(ece){$('eEd').textContent=ece;return}
  try{await rpc('editar_pedido',{p_token:token,p_pedido:edP.id,p_numero:$('edNum').value,p_valor:num($('edVal').value),p_metodo:em,p_anular:$('edAnu').checked,p_codigo:null,p_descripcion:$('edDesc').value||null,p_cantidad:num($('edCant').value)||null,p_pagos:epg,p_cliente:ecl});
    $('dEd').close();if(!$('vHist').classList.contains('hidden')&&edJornada)verJornada(edJornada.id);else refrescar()}catch(x){$('eEd').textContent=x.message}});


/* ===== arqueo ===== */
let arqListo=false,arqT=null,arqPend=false;
$('billetes').innerHTML=DEN.map(d=>`<div class="den"><div class="num b6">${fmt(d)}</div><input class="num" id="b${d}" inputmode="numeric" pattern="[0-9]*" placeholder="0" aria-label="Cantidad de billetes de ${fmt(d)}"><div class="st num" id="s${d}">$0</div></div>`).join('');
money($('mon'));
DEN.forEach(d=>$('b'+d).addEventListener('input',e=>{e.target.value=num(e.target.value)||'';arqCambio()}));
$('mon').addEventListener('input',arqCambio);
function arqCambio(){arqueo();$('arqEst').textContent='Guardando…';clearTimeout(arqT);arqPend=true;arqT=setTimeout(guardarArq,800)}
async function guardarArq(){arqPend=false;const c={};DEN.forEach(d=>{const n=num($('b'+d).value);if(n)c[d]=n});
  try{await rpc('guardar_arqueo',{p_token:token,p_cantidades:c,p_monedas:num($('mon').value)});$('arqEst').textContent='Guardado a las '+hora(new Date())}catch(x){$('arqEst').textContent=x.message}}
function arqueo(){
  let c=0;DEN.forEach(d=>{const t=num($('b'+d).value)*d;c+=t;$('s'+d).textContent=fmt(t)});
  const m=num($('mon').value);$('sMon').textContent=fmt(m);$('tBil').textContent=fmt(c);$('tMon').textContent=fmt(m);c+=m;
  const ps=E&&E.jornada?E.jornada.pedidos:[],esp=efRed(ps),ex=totales(ps).ef,dif=c-esp;
  $('contado').textContent=fmt(c);$('esperado').textContent=fmt(esp);
  $('espEx').textContent=esp!==ex?'Exacto: '+fmt(ex):'';
  $('dif').className='big num'+(dif<0?' falta':dif>0?' sobra':'');$('dif').textContent=fmt(Math.abs(dif));
  $('difL').textContent=dif<0?'Falta':dif>0?'Sobra':'Diferencia (cuadra)';
  $('mArq').textContent=c?`Contado ${fmt(c)} · ${dif<0?'falta '+fmt(-dif):dif>0?'sobra '+fmt(dif):'cuadra'}`:'Sin contar';
  ajustar();
}

/* ===== cerrar jornada ===== */
$('bCerrar').onclick=()=>{const t=totales(E.jornada.pedidos);
  $('crRes').textContent=`${pl(t.n)} · Total ${fmt(t.ef+t.dig)} · Arqueo: ${$('difL').textContent} ${$('dif').textContent}`;
  $('eCr').textContent='';$('dCerrar').showModal()};
$('crNo').onclick=()=>$('dCerrar').close();
$('crSi').onclick=async()=>{const b=$('crSi');b.disabled=true;$('eCr').textContent='';
  try{if(arqPend){clearTimeout(arqT);await guardarArq()}E=await rpc('cerrar_jornada',{p_token:token});arqListo=false;$('dCerrar').close();pintar()}
  catch(x){$('eCr').textContent=x.message}finally{b.disabled=false}};
const alertar=m=>{avHtml=null;$('aviso').innerHTML=`<div class="card compacta alerta">${esc(m)}</div>`};

/* ===== al entrar: continuar con la jornada de hoy o reabrirla con el PIN propio ===== */
function preguntarJornada(){const j=E.jornada,t=totales(j.pedidos);
  $('djTxt').textContent=j.cerrada?`Tu jornada de hoy en la ruta ${j.ruta} está cerrada (${pl(t.n)}). Puedes verla o reabrirla para continuar.`:`Tienes una jornada abierta hoy en la ruta ${j.ruta} con ${pl(t.n)}. ¿Deseas continuar con ella?`;
  $('djAbierta').classList.toggle('hidden',j.cerrada);$('fReab').classList.toggle('hidden',!j.cerrada);
  $('raCod').value='';$('eRa').textContent='';
  $('raInfo').textContent='Para reabrirla escribe tu propio PIN.';$('raOk').disabled=false;$('raCod').disabled=false;
  $('dJor').showModal()}
$('djSeguir').onclick=()=>$('dJor').close();
$('raVer').onclick=()=>$('dJor').close();
$('bReab').onclick=preguntarJornada;
$('fReab').addEventListener('submit',async e=>{e.preventDefault();$('eRa').textContent='';
  if(!/^\d{4}$/.test($('raCod').value)){$('eRa').textContent='Escribe los 4 dígitos.';return}
  $('raOk').disabled=true;
  try{E=await rpc('reabrir_jornada',{p_token:token,p_autorizacion:$('raCod').value});arqListo=false;$('dJor').close();pintar()}
  catch(x){$('eRa').textContent=x.message;$('raCod').value=''}finally{$('raOk').disabled=false}});

/* ===== facturas de la ruta (las cargan el conductor y el auxiliar; las ven los dos) ===== */
const facDe=n=>{n=String(n||'').trim();return n?(E&&E.facturas||[]).find(f=>f.numero===n):null};
/* Aviso en el momento de pedido o código repetido (30-12-2026): al completar los 2 dígitos del pedido o los 6
   del código, si ya está cargado en la ruta del día la casilla se pone en rojo con el aviso y no pasa a la siguiente. */
function repetida(){const n=$('fNum').value,c=$('fCod').value;
  const fn=n.length===2?facDe(n):null,fc=c.length===6?(E&&E.facturas||[]).find(f=>f.codigo&&f.codigo.toUpperCase()===c.toUpperCase()):null;
  $('fNum').setAttribute('aria-invalid',fn?'true':'false');$('fCod').setAttribute('aria-invalid',fc?'true':'false');
  const t=fn?`El pedido ${n} ya está cargado${fn.codigo?' con la factura '+fn.codigo:''}. No lo digites otra vez.`:fc?`El código de factura ${c} ya está cargado en el pedido ${fc.numero}. No lo digites otra vez.`:'';
  $('fRep').textContent=t;return {fn,fc}}
$('fNum').addEventListener('input',()=>{const r=repetida();if(r.fn)$('fNum').select();else if($('fNum').value.length>=2)$('fCod').focus()});
$('fCod').addEventListener('input',()=>{const r=repetida();if(r.fc)$('fCod').select();else if($('fCod').value.length>=6)$('fVal').focus()});
function pintarFacturas(j){const fs=E.facturas||[];
  $('facCnt').textContent=fs.length?`(${fs.length})`:'';
  $('fFac').querySelectorAll('input,button').forEach(el=>el.disabled=j.cerrada);
  const h=fs.length?fs.slice().reverse().map(f=>`<div class="ped fac${f.usada?' usada':''}"><div><b>Pedido ${esc(f.numero)}</b>${f.codigo?` <span class="mute">· factura ${esc(f.codigo)}</span>`:''}<div class="s cli-l">${cliTxt(f.negocio,f.encargado,f.direccion,f.telefono)}</div>${descTxt(f)}<div class="s">Cargada por ${esc(f.por)} · ${hora(f.creada)}${f.usada?' · Ya liquidada':''}</div></div><div class="valor"><span class="v num">${fmt(f.valor)}</span></div>${botonesFac(f,j)}</div>`).join(''):'<p class="empty">Aún no hay facturas cargadas en esta ruta.</p>';
  if(facHtml!==h){facHtml=h;$('facLista').innerHTML=h}}
/* Al escribir el número del pedido: si tiene factura, el valor sale de ella y no se piden los datos del cliente. */
let facAuto=false;
function verFactura(){const f=tipo.get()==='pedido'?facDe($('pNum').value):null;
  $('pFac').classList.toggle('hidden',!f);$('pVal').readOnly=!!f;
  if(f){$('pVal').value=Number(f.valor).toLocaleString('es-CO');
    $('pFac').innerHTML=`<b>Factura cargada${f.codigo?' '+esc(f.codigo):''}</b>${descTxt(f)}${cliTxt(f.negocio,f.encargado,f.direccion,f.telefono)?'<br>'+cliTxt(f.negocio,f.encargado,f.direccion,f.telefono):''}<br>Total a pagar <b class="num">${fmt(f.valor)}</b>${red50(f.valor)!==Number(f.valor)?` · en efectivo se cobra <b class="num">${fmt(red50(f.valor))}</b>`:''}${f.usada?'<br>Este pedido ya está registrado.':''}`}
  else if(facAuto)$('pVal').value='';
  facAuto=!!f}
$('pNum').addEventListener('input',()=>{verFactura();pMixR()});
/* Descuentos de la factura (30-12-2026): opcionales; cada uno con el producto y el valor a descontar. */
const descTxt=f=>(f.descuentos||[]).length?`<div class="s">Factura ${fmt(f.valor_bruto)} · descuentos: ${f.descuentos.map(d=>`${itm(d.producto)} ${fmt(d.valor)}`).join(' · ')}</div>`:'';
/* Dos botones (30-12-2026): «Registrar nuevo pedido» abre el formulario de la factura (número, código y valor)
   y «Registrar pedido especial» el de los productos sin número, como anchetas. Hasta elegir, no se ve ninguno. */
function regVer(v){document.querySelectorAll('#regTipo [data-v]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.v===v));
  $('fFac').classList.toggle('hidden',v!=='factura');$('fPed').classList.toggle('hidden',v!=='especial');
  $('dRegTit').textContent=v==='especial'?'Registrar pedido especial':'Registrar nuevo pedido';
  if(!$('dReg').open)$('dReg').showModal();
  const f=v==='factura'?$('fNum'):v==='especial'?$('eDesc'):null;if(f&&!f.disabled)f.focus()}
/* Pantalla limpia (30-12-2026): cada apartado se abre en su propia ventana desde el menú y se cierra con «Cerrar». */
document.addEventListener('click',e=>{const b=e.target.closest('[data-abre]');if(b){const v=b.dataset.abre;
    if(v==='factura'||v==='especial')regVer(v);else{$(v).showModal();ajustar()}return}
  const c=e.target.closest('[data-cierra]');if(c)c.closest('dialog').close()});
/* Mensaje bajo el formulario de facturas: verde si salió bien, rojo si es un error. */
/* Mensaje en la pantalla principal tras registrar (la ventana se cierra sola, 30-12-2026); se borra a los 8 s. */
let msgT=null;const msgMenu=t=>{$('eMenu').textContent=t;clearTimeout(msgT);msgT=setTimeout(()=>$('eMenu').textContent='',8000)};
const msgFac=(t,ok)=>{$('eFac').textContent=t;$('eFac').classList.toggle('bien',!!ok)};
$('fFac').addEventListener('submit',async e=>{e.preventDefault();msgFac('');
  const n=$('fNum').value.trim(),c=$('fCod').value.trim().toUpperCase(),v=num($('fVal').value);
  if(!n||!c||!v){$('eFac').classList.remove('bien'),$('eFac').textContent='Escribe el número de pedido, el código y el valor total de la factura.';return}
  if(n.length!==2){msgFac('El número de pedido tiene 2 dígitos.');$('fNum').focus();return}
  if(c.length!==6){msgFac('El código de la factura tiene 6 dígitos.');$('fCod').focus();return}
  if(facDe(n)){$('eFac').classList.remove('bien'),$('eFac').textContent=`La factura del pedido ${n} ya está cargada; se deja la primera.`;return}
  if((E.facturas||[]).some(f=>f.codigo&&f.codigo.toUpperCase()===c.toUpperCase())){$('eFac').classList.remove('bien'),$('eFac').textContent=`El código de factura ${c} ya está cargado; se deja la primera.`;return}
  const b=$('fFac').querySelector('[type=submit]');b.disabled=true;
  try{E=await rpc('agregar_factura',{p_token:token,p_numero:n,p_codigo:c,p_valor:v});['fNum','fCod','fVal'].forEach(i=>$(i).value='');
    pintar();msgFac('');$('dReg').close();msgMenu(`Pedido ${n} registrado con la factura ${c} por ${fmt(v)}. Cuando lo entregues, liquídalo en «Facturas de la ruta».`)}catch(x){$('eFac').classList.remove('bien'),$('eFac').textContent=x.message}finally{b.disabled=false}});
money($('fVal'));
/* ===== liquidar una factura (30-12-2026): primero se carga la factura; después, desde ella, se anotan
   las devoluciones o cambios (opcionales) y el método de pago, y al guardar queda registrado el pedido. ===== */
/* Botones de cada factura: «Liquidar factura» si falta registrarla; «Devolución o cambio» si ya es un pedido propio. */
function botonesFac(f,j){if(j.cerrada)return '<span></span>';
  if(!f.usada)return `<span class="dos-b"><button type="button" class="pri" data-fd="${esc(f.id)}">Liquidar factura</button>${f.mia?`<button type="button" data-fq="${esc(f.id)}">Quitar</button>`:''}</span>`;
  const p=(j.pedidos||[]).find(x=>x.tipo!=='especial'&&!x.anulado&&String(x.numero).trim()===f.numero);
  return p?`<button type="button" data-nv="${esc(p.id)}">Devolución o cambio</button>`:'<span></span>'}
let dlF=null,dlNov=[];
const dlTipo=seg('dlTipo',()=>dlModo());
function dlModo(){const dev=dlTipo.get()==='devolucion';$('dlFormTit').textContent=dev?'Descuento':'Cambio';
  $('dlFormAyuda').textContent=dev?'Ítem del producto devuelto, roto o que el cliente no pidió. Se resta del total a cobrar.':'Ítem del producto que sale y del que entra. Queda anotado para control; el total no cambia.';
  $('dlProdL').textContent=dev?'Ítem del producto que se descuenta':'Ítem del producto que sale';
  $('dlNuevoBox').classList.toggle('hidden',dev);$('dlValL').textContent=dev?'Valor a descontar ($)':'Valor del producto ($)'}
/* «Agregar descuento» y «Agregar cambio» abren el formulario; mientras no se elijan, no se pide nada. */
function dlFormVer(tipo){const ver=!!tipo;$('dlForm').classList.toggle('hidden',!ver);$('dlAgregar').classList.toggle('hidden',ver);
  ['dlProd','dlNuevo','dlVal'].forEach(i=>$(i).value='');$('eDil').textContent='';
  if(ver){dlTipo.set(tipo);dlModo();$('dlProd').focus()}}
$('dlMasDesc').onclick=()=>dlFormVer('devolucion');$('dlMasCam').onclick=()=>dlFormVer('cambio');
$('dlFormCan').onclick=()=>{dlFormVer(null);$('dlMasDesc').focus()};
const dlDev=()=>dlNov.filter(n=>n.tipo==='devolucion').reduce((t,n)=>t+n.valor,0);
const dlNeto=()=>dlF?Number(dlF.valor)-dlDev():0;
const dlMixR=()=>{$('dlEfR').textContent=fmt(Math.max(0,dlNeto()-sumO(leerMix('dlMixF'))))};
function dlPintar(){const n=dlNeto();
  $('dlNovLista').innerHTML=dlNov.map((x,i)=>`<div class="ped nov-p"><div>${x.tipo==='devolucion'?`Descuento: ${itm(x.producto)} · <b class="num">−${fmt(x.valor)}</b>`:`Cambio: ${itm(x.producto)} → ${itm(x.producto_nuevo)} · ${fmt(x.valor)}`}</div><button type="button" class="mini" data-dq="${i}">Quitar</button></div>`).join('');
  $('dlTot').querySelector('b').textContent=fmt(n);
  $('dlRed').textContent=red50(n)!==n?`En efectivo se cobra ${fmt(red50(n))}.`:'';dlMixR()}
function dlAbrir(f){dlF=f;dlNov=[];['dlProd','dlNuevo','dlVal'].forEach(i=>$(i).value='');$('dlMixF').querySelectorAll('input').forEach(i=>i.value='');
  $('eDil').textContent='';dlFormVer(null);setM('dlMet','Efectivo');
  $('dlTit').textContent=`Liquidar factura · pedido ${f.numero}`;
  $('dlInfo').innerHTML=`<b>Factura${f.codigo?' '+esc(f.codigo):''}</b>${descTxt(f)}<br>Total de la factura a pagar <b class="num">${fmt(f.valor)}</b>`;
  dlPintar();$('dDil').showModal()}
document.addEventListener('click',e=>{const b=e.target.closest('[data-fd]');if(!b||!E)return;const f=(E.facturas||[]).find(x=>x.id===b.dataset.fd);if(f)dlAbrir(f)});
money($('dlVal'));
$('dlNovMas').onclick=()=>{$('eDil').textContent='';const dev=dlTipo.get()==='devolucion',pr=$('dlProd').value.trim(),nu=$('dlNuevo').value.trim(),v=num($('dlVal').value);
  const er=!pr?'Escribe el ítem del producto.':!dev&&!nu?'Escribe el ítem del producto que se entrega a cambio.':!v?'Escribe el valor.':dev&&v>=dlNeto()?'Los descuentos no pueden igualar ni pasar lo que queda por cobrar. Si devolvieron todo, no liquides la factura.':dlNov.length>=20?'Máximo 20 descuentos o cambios por factura.':'';
  if(er){$('eDil').textContent=er;return}
  dlNov.push({tipo:dev?'devolucion':'cambio',producto:pr,producto_nuevo:dev?null:nu,valor:v});
  dlFormVer(null);dlPintar();$('dlMasDesc').focus()};
$('dlNovLista').addEventListener('click',e=>{const q=e.target.closest('[data-dq]');if(!q)return;dlNov.splice(Number(q.dataset.dq),1);dlPintar();$('dlProd').focus()});
$('dlCan').onclick=()=>$('dDil').close();
$('fDil').addEventListener('submit',async e=>{e.preventDefault();$('eDil').textContent='';if(!dlF)return;
  // lo escrito en devolución o cambio sin agregar se avisa, para que no se pierda
  if(!$('dlForm').classList.contains('hidden')&&($('dlProd').value.trim()||num($('dlVal').value))){$('eDil').textContent='Toca «Agregar» para sumar el descuento o el cambio que escribiste, o «Cancelar» para dejarlo.';return}
  const m=getM('dlMet'),pg=m==='Mixto'?leerMix('dlMixF'):null,n=dlNeto();
  if(pg){const er=validaMix(pg,n);if(er){$('eDil').textContent=er;return}}
  const b=$('dlOk');b.disabled=true;const num_=dlF.numero;
  try{
    E=await rpc('agregar_pedido',{p_token:token,p_numero:num_,p_valor:Number(dlF.valor),p_metodo:m,p_pagos:pg});
    const p=E.jornada.pedidos.find(x=>x.tipo!=='especial'&&!x.anulado&&String(x.numero).trim()===num_);
    // las devoluciones y cambios se anotan en el pedido recién creado; el pago se ajusta solo en el servidor
    for(const x of dlNov){E=await rpc('registrar_novedad',{p_token:token,p_pedido:p.id,p_tipo:x.tipo,p_producto:x.producto,p_producto_nuevo:x.producto_nuevo,p_valor:x.valor})}
    $('dDil').close();pintar();
    $('eLiq').textContent=(`Factura del pedido ${num_} liquidada: ${fmt(n)} en ${textoPago(m,pg||{},n)}${dlNov.length?` (con ${dlNov.length} ${dlNov.length===1?'descuento o cambio':'descuentos o cambios'})`:''} · ${hora(new Date())}`);
  }catch(x){
    // si el pedido ya quedó registrado pero falló una novedad, se avisa para anotarla desde la lista
    const ya=E&&E.jornada&&E.jornada.pedidos.some(q=>q.tipo!=='especial'&&!q.anulado&&String(q.numero).trim()===num_);
    if(ya){$('dDil').close();pintar();alertar(`La factura del pedido ${num_} quedó liquidada, pero no se pudo anotar un descuento o cambio: ${x.message}. Anótalo con «Devolución o cambio».`)}
    else $('eDil').textContent=x.message}
  finally{b.disabled=false}});
/* Quitar una factura sin usar: se toca dos veces para confirmar. */
document.addEventListener('click',async e=>{const b=e.target.closest('[data-fq]');if(!b)return;
  if(!b.classList.contains('sure')){b.classList.add('sure');b.textContent='¿Quitar?';setTimeout(()=>{b.classList.remove('sure');b.textContent='Quitar'},4000);return}
  b.disabled=true;try{E=await rpc('eliminar_factura',{p_token:token,p_factura:b.dataset.fq});pintar()}catch(x){$('eFac').classList.remove('bien'),$('eFac').textContent=x.message;b.disabled=false}});
/* Botón del aviso: abre la tarjeta de facturas y lleva al primer campo. */
document.addEventListener('click',e=>{if(e.target.closest('#avFac'))regVer('factura')});

/* ===== devoluciones y cambios (imprevistos en la entrega) ===== */
let nvP=null;
const nvTipo=seg('nvTipo',()=>nvModo());
function nvModo(){const dev=nvTipo.get()==='devolucion';$('nvProdL').textContent=dev?'Ítem del producto devuelto':'Ítem del producto que sale';
  $('nvNuevoBox').classList.toggle('hidden',dev);$('nvValL').textContent=dev?'Valor devuelto ($)':'Valor del producto ($)';nvResumen()}
function nvResumen(){if(!nvP){$('nvRes').textContent='';return}const v=num($('nvVal').value),n=neto(nvP);
  $('nvRes').textContent=nvTipo.get()==='devolucion'?(v?`A cobrar: ${fmt(n)} → ${fmt(Math.max(0,n-v))}`:`Falta por cobrar: ${fmt(n)}`):'El cambio queda anotado para control; el valor a cobrar no cambia.'}
money($('nvVal'));$('nvVal').addEventListener('input',()=>{$('eNv').textContent='';nvResumen()});
/* La devolución o el cambio se aplica a un pedido concreto: se pide su número y se busca en la jornada. */
function nvInfoDe(p){const c=[p.cliente_negocio,p.cliente_nombre].filter(Boolean).join(' · ');
  return (p.tipo==='especial'?`${p.descripcion} × ${p.cantidad}`:`Pedido ${p.numero}`)+` · factura ${fmt(p.valor)}`+(Number(p.devuelto||0)?` · falta por cobrar ${fmt(neto(p))}`:'')+(c?` · ${c}`:'')}
function nvBuscar(){const v=$('nvNum').value.trim();$('eNv').textContent='';
  nvP=v&&E.jornada?E.jornada.pedidos.find(p=>p.tipo!=='especial'&&!p.anulado&&String(p.numero).trim()===v)||null:null;
  $('nvInfo').textContent=nvP?nvInfoDe(nvP):v?'No hay un pedido con ese número en tu jornada de hoy. Primero regístralo.':'Escribe el número del pedido al que se le aplica.';nvResumen()}
$('nvNum').addEventListener('input',nvBuscar);
function nvAbrir(p){['nvProd','nvNuevo','nvVal'].forEach(i=>$(i).value='');$('eNv').textContent='';nvTipo.set('devolucion');
  const n=$('nvNum');n.readOnly=!!(p&&p.tipo==='especial');n.value=p?(p.tipo==='especial'?p.descripcion:p.numero):'';
  if(p&&p.tipo==='especial'){nvP=p;$('nvInfo').textContent=nvInfoDe(p)}else nvBuscar();
  nvModo();$('dNov').showModal();if(!p)n.focus()}
$('bNov').onclick=()=>{if(E&&E.jornada)nvAbrir(null)};
document.addEventListener('click',e=>{const b=e.target.closest('[data-nv]');if(!b||!E.jornada)return;const p=E.jornada.pedidos.find(x=>x.id===b.dataset.nv);if(p)nvAbrir(p)});
$('nvCan').onclick=()=>$('dNov').close();
$('fNov').addEventListener('submit',async e=>{e.preventDefault();$('eNv').textContent='';
  const dev=nvTipo.get()==='devolucion',pr=$('nvProd').value.trim(),nu=$('nvNuevo').value.trim(),v=num($('nvVal').value);
  const er=!nvP?'Escribe un número de pedido de tu jornada de hoy.':!pr?'Escribe el ítem del producto.':!dev&&!nu?'Escribe el ítem del producto que se entrega a cambio.':!v?'Escribe el valor.':dev&&v>neto(nvP)?`Lo devuelto no puede superar lo que falta por cobrar (${fmt(neto(nvP))}).`:'';
  if(er){$('eNv').textContent=er;return}
  $('nvOk').disabled=true;
  try{E=await rpc('registrar_novedad',{p_token:token,p_pedido:nvP.id,p_tipo:nvTipo.get(),p_producto:pr,p_producto_nuevo:dev?null:nu,p_valor:v});$('dNov').close();pintar()}
  catch(x){$('eNv').textContent=x.message}finally{$('nvOk').disabled=false}});
/* Quitar una devolución o un cambio anotado por error: se toca dos veces para confirmar. */
document.addEventListener('click',async e=>{const b=e.target.closest('[data-nq]');if(!b)return;
  if(!b.classList.contains('sure')){b.classList.add('sure');b.textContent='¿Quitar?';setTimeout(()=>{b.classList.remove('sure');b.textContent='Quitar'},4000);return}
  b.disabled=true;try{E=await rpc('quitar_novedad',{p_token:token,p_novedad:b.dataset.nq});pintar()}catch(x){alertar(x.message);b.disabled=false}});

/* ===== Excel ===== */
function hojaPedidos(j){return [['Fecha','Hora de registro','Tipo','# Pedido o producto','Negocio','Dueño o encargado','Dirección','Teléfono','Cantidad','Valor unitario','Valor factura','Devoluciones','Valor neto','Método de pago','Pagado en efectivo',...BILL().map(m=>'Pagado por '+m),'Estado','Ediciones','Última modificación'],
  ...j.pedidos.map(p=>{const es=p.tipo==='especial';return [new Date(p.creado).toLocaleDateString('es-CO',{timeZone:TZ}),hora(p.creado),es?'Producto especial':'Pedido',es?p.descripcion:p.numero,p.cliente_negocio||'',p.cliente_nombre||'',p.cliente_direccion||'',p.cliente_telefono||'',p.cantidad||1,Number(p.valor_unitario||p.valor),Number(p.valor),Number(p.devuelto||0),neto(p),p.metodo,pEf(p),...BILL().map(m=>Number(pagosDe(p)[m]||0)),p.anulado?'Anulado':'Activo',p.ediciones,fechaHora(p.actualizado)]})]}
function hojaHistorial(j){const mp=o=>o.metodo!=='Mixto'?o.metodo:o.pagos?`Mixto (${Object.entries(o.pagos).map(([k,v])=>k+' '+fmt(v)).join(' + ')})`:`Mixto (Nequi ${fmt(o.pago_nequi)} + efectivo ${fmt(o.pago_efectivo)})`;const f=o=>!o?'':o.tipo==='especial'?`${o.descripcion} × ${o.cantidad} (${fmt(o.valor_unitario)} c/u) · ${fmt(o.valor)} · ${mp(o)}`:`#${o.numero} · ${fmt(o.valor)} · ${mp(o)}`;return [['Fecha y hora','Acción','Antes','Después','Hecho por','Autorizado por'],...j.historial.map(h=>[fechaHora(h.fecha),h.accion,f(h.antes),f(h.despues),h.por,h.autorizado_por||''])]}
/* Hoja con cada devolución y cambio de la jornada. */
function hojaNovedades(j){return [['Hora','# Pedido o producto','Tipo','Ítem del producto','Ítem entregado a cambio','Valor','Registrado por','Estado del pedido'],
  ...j.pedidos.flatMap(p=>(p.novedades||[]).map(n=>[hora(n.creada),p.tipo==='especial'?p.descripcion:p.numero,n.tipo==='devolucion'?'Devolución':'Cambio',n.producto,n.producto_nuevo||'',Number(n.valor),n.por||'',p.anulado?'Anulado':'Activo']))]}
function hojaResumen(j){const t=totales(j.pedidos),a=j.arqueo,c=arqTot(a),er=efRed(j.pedidos);
  const r=[['Rutas de Reparto'],[],['Fecha',fechaLarga(j.fecha)],['Nombre',j.usuario.nombre],['Cédula',j.usuario.cedula],['Celular',j.usuario.celular],['Rol',j.rol==='conductor'?'Conductor':'Auxiliar'],['Ruta',j.ruta]];
  if(j.rol==='conductor')r.push(['Placa',j.placa]);
  r.push(['Inicio de jornada',fechaHora(j.creada)],['Cierre de jornada',j.cerrada?fechaHora(j.cerrada_en):'Abierta'],[],['Valor de las facturas',t.bruto],['Devoluciones',t.dev,t.ndev+(t.ndev===1?' devolución':' devoluciones')],['Total neto a cobrar',t.bruto-t.dev],['Cambios (control; no cambian el cobro)',t.cam,t.ncam+(t.ncam===1?' cambio':' cambios')],[],['Efectivo',t.ef,pl(t.cef)],...BILL().map(m=>[m,t.por[m]||0]),['Total billeteras',t.dig],['Gran total cobrado',t.ef+t.dig],[],['Pedidos realizados',t.n],['Con número',t.ncon],['Productos especiales',t.nesp,t.und+' unidades'],['Anulados',t.nanul],[],['Arqueo','Cantidad','Total']);
  DEN.forEach(d=>{const n=num(a?.cantidades?.[d]);r.push([fmt(d),n,n*d])});
  r.push(['Monedas','',Number(a?.monedas||0)],['Total contado','',c],['Efectivo esperado (redondeado a $00, $50 o $100)','',er],[c-er<0?'Falta':c-er>0?'Sobra':'Cuadra','',Math.abs(c-er)]);return r}
function exportar(j,auxs){
  const wb=XLSX.utils.book_new(),add=(rows,n,w)=>{const ws=XLSX.utils.aoa_to_sheet(rows);ws['!cols']=(w||[22,18,14,14,16,12,10,22]).map(x=>({wch:x}));XLSX.utils.book_append_sheet(wb,ws,n.slice(0,31))};
  add(hojaResumen(j),'Resumen',[22,28,16]);add(hojaPedidos(j),'Pedidos',[12,14,16,22,24,24,32,13,9,13,13,13,13,14,14,...BILL().map(()=>14),10,10,20]);add(hojaHistorial(j),'Historial',[22,10,28,28,24,28]);add(hojaNovedades(j),'Devoluciones y cambios',[10,20,14,28,28,12,24,14]);
  (auxs||[]).forEach((a,i)=>{const s=auxs.length>1?' '+(i+1):'';add(hojaResumen(a),'Auxiliar resumen'+s,[22,28,16]);add(hojaPedidos(a),'Auxiliar pedidos'+s,[12,14,16,22,24,24,32,13,9,13,13,13,13,14,14,...BILL().map(()=>14),10,10,20]);add(hojaHistorial(a),'Auxiliar historial'+s,[22,10,28,28,24,28]);add(hojaNovedades(a),'Auxiliar devoluciones'+s,[10,20,14,28,28,12,24,14])});
  XLSX.writeFile(wb,`Ruta_${j.ruta}_${j.usuario.nombre.replace(/[^A-Za-zÁÉÍÓÚÑáéíóúñ0-9]+/g,'_')}_${j.fecha}.xlsx`);
}
// La librería de Excel (310 KB) se descarga solo al exportar, no en cada visita: así la página abre más rápido.
let promesaXLSX=null;
function cargarXLSX(){
  if(window.XLSX)return Promise.resolve();
  if(!promesaXLSX)promesaXLSX=new Promise((ok,mal)=>{const s=document.createElement('script');s.src='assets/vendor/xlsx/xlsx.full.min.js?v=0.20.3';s.onload=ok;s.onerror=()=>{promesaXLSX=null;s.remove();mal()};document.head.appendChild(s)});
  return promesaXLSX}
async function exportarExcel(btn,j,auxs){
  const txt=btn.textContent;btn.disabled=true;btn.textContent='Preparando Excel…';
  try{await cargarXLSX();exportar(j,auxs)}
  catch(e){alertar('No se pudo cargar el generador de Excel. Revisa la conexión.')}
  finally{btn.disabled=false;btn.textContent=txt}}
$('bExcel').onclick=()=>exportarExcel($('bExcel'),E.jornada,[]);

/* ===== historial y administración ===== */
let todas=[],hAdm=false;
/* Historial: cada usuario ve solo sus jornadas. Administración: el administrador ve todas. */
async function abrirHist(adm){hAdm=adm===true&&esAdmin();ver(['vBar','vHist']);$('hDet').classList.add('hidden');edJornada=null;
  $('hTit').textContent=hAdm?'Administración: todas las jornadas':'Mi historial de jornadas';$('hVolver').classList.toggle('hidden',E.usuario.rol==='admin');
  $('hLista').innerHTML='<p class="empty">Cargando…</p>';$('hRes').textContent='';
  try{todas=await rpc(hAdm?'admin_jornadas':'mis_jornadas',{p_token:token})}catch(x){$('hLista').innerHTML=`<p class="err">${esc(x.message)}</p>`;return}
  pintarHist()}
function pintarHist(){const d=$('hDesde').value,h=$('hHasta').value,q=$('hRuta').value.trim().toLowerCase();
  let l=todas.filter(j=>(hAdm||j.propia!==false)&&(!d||j.fecha>=d)&&(!h||j.fecha<=h)
    &&(!q||String(j.ruta).toLowerCase()===q||String(j.nombre||'').toLowerCase().includes(q)||String(j.placa||'').toLowerCase().includes(q)));
  $('hLimpiar').classList.toggle('hidden',!(d||h||q));
  if(!l.length){$('hRes').textContent='';$('hLista').innerHTML=`<p class="empty">${todas.length?'No hay jornadas con esos filtros.':'Todavía no hay jornadas guardadas.'}</p>`;return}
  const sum=(a,k)=>a.reduce((s,j)=>s+Number(j[k]||0),0),dias=[...new Set(l.map(j=>j.fecha))];
  $('hRes').innerHTML=`<b>${l.length} ${l.length===1?'jornada':'jornadas'}</b> en ${dias.length} ${dias.length===1?'día':'días'} · ${pl(sum(l,'pedidos'))} · ${fmt(sum(l,'total'))}`;
  $('hLista').innerHTML=dias.map(f=>{const g=l.filter(j=>j.fecha===f);
    return `<div class="hdia"><b>${fechaLarga(f)}</b><span>${pl(sum(g,'pedidos'))} · ${fmt(sum(g,'total'))}</span></div>`+g.map(j=>{const ef=Number(j.efectivo||0),tot=Number(j.total||0);
      return `<div class="jl"><div><b>Ruta ${esc(j.ruta)}${hAdm?' · '+esc(j.nombre):''}</b> <span class="est${j.cerrada?'':' ab'}">${j.cerrada?'Cerrada':'Abierta'}</span><div class="mute fs14">${j.rol==='conductor'?'Conductor'+(j.placa?' · '+esc(j.placa):''):'Auxiliar'} · ${pl(j.pedidos||0)} · <b class="tinta">${fmt(tot)}</b></div><div class="mute fs13">Efectivo ${fmt(ef)} · Billeteras ${fmt(tot-ef)}${Number(j.devuelto)?' · Devoluciones '+fmt(j.devuelto):''}</div></div><button type="button" data-jv="${esc(j.id)}">Ver</button></div>`}).join('')}).join('')}
['hDesde','hHasta'].forEach(id=>$(id).addEventListener('change',pintarHist));
$('hRuta').addEventListener('input',pintarHist);
$('hLimpiar').onclick=()=>{$('hDesde').value='';$('hHasta').value='';$('hRuta').value='';pintarHist()};
$('bHist').onclick=()=>abrirHist(false);$('iniHist').onclick=()=>abrirHist(false);$('bAdm').onclick=()=>abrirHist(true);
$('hVolver').onclick=()=>{edJornada=null;pintar()};
document.addEventListener('click',e=>{const b=e.target.closest('[data-jv]');if(b)verJornada(b.dataset.jv)});
async function verJornada(id){let j;try{j=await rpc('ver_jornada',{p_token:token,p_jornada:id})}catch(x){$('hDet').innerHTML=`<p class="err">${esc(x.message)}</p>`;$('hDet').classList.remove('hidden');return}
  edJornada=j;const admin=esAdmin(),t=totales(j.pedidos);
  $('hDet').innerHTML=`<h2>Ruta ${esc(j.ruta)} · ${esc(j.usuario.nombre)}</h2><p class="mute sube">${fechaLarga(j.fecha)} · ${j.rol==='conductor'?'Conductor, placa '+esc(j.placa):'Auxiliar'} · inició ${hora(j.creada)}${j.cerrada?' · cerró '+hora(j.cerrada_en):''}</p>
    <div class="pair my12"><div><span class="mute fs14">Efectivo</span><div class="big num fs26">${fmt(t.ef)}</div></div><div><span class="mute fs14">Billeteras</span><div class="big num fs26">${fmt(t.dig)}</div><small class="mute">${esc(desgl(t))}</small></div></div>
    <p class="mb8"><b>${pl(t.n)}</b> <span class="mute">· ${detCnt(t)}</span></p>${arqTxt(j)}${listaPedidos(j.pedidos,false,j.rol,admin)}
    <div class="botones-det"><button type="button" id="hExcel">Exportar a Excel</button>${admin&&j.cerrada?'<button type="button" id="hReabrir">Reabrir jornada</button>':''}</div>`;
  $('hDet').classList.remove('hidden');ajustar();$('hDet').scrollIntoView({behavior:'smooth'});
  $('hExcel').onclick=()=>exportarExcel($('hExcel'),j,j.auxiliares);
  if($('hReabrir'))$('hReabrir').onclick=async()=>{await rpc('admin_reabrir',{p_token:token,p_jornada:j.id});verJornada(j.id)};
}

cargar();
}
