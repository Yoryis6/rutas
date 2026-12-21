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
const esAdmin=()=>!!(E&&E.usuario&&(E.usuario.rol==='admin'||E.usuario.admin));

async function rpc(fn,args={}){
  const r=await fetch(`${URL_SB}/rest/v1/rpc/${fn}`,{method:'POST',headers:{apikey:KEY_SB,'Content-Type':'application/json'},body:JSON.stringify(args)});
  const d=await r.json().catch(()=>null);
  if(!r.ok){const m=(d&&d.message)||'Error de conexión';if(m.startsWith('SESION_VENCIDA')){salir(true)}throw new Error(m.replace(/^[A-Z_]+: /,''))}
  if(d&&d.error)throw new Error(d.error);
  return d;
}
const ver=id=>{for(const v of['vAuth','vBar','vIni','vMain','vHist'])$(v).classList.toggle('hidden',!id.includes(v))};
const seg=(id,cb)=>{const bs=[...$(id).querySelectorAll('button')];const set=v=>bs.forEach(b=>b.setAttribute('aria-pressed',b.dataset.v===v));bs.forEach(b=>b.addEventListener('click',()=>{set(b.dataset.v);cb&&cb(b.dataset.v)}));return{get:()=>bs.find(b=>b.getAttribute('aria-pressed')==='true').dataset.v,set}};
const money=el=>el.addEventListener('input',()=>{const n=num(el.value);el.value=n?n.toLocaleString('es-CO'):''});
const digits=el=>el.addEventListener('input',()=>{el.value=el.value.replace(/\D/g,'')});
const dosToques=(b,txt,fn)=>b.addEventListener('click',()=>{if(!b.classList.contains('sure')){const o=b.textContent;b.classList.add('sure');b.textContent=txt;setTimeout(()=>{b.classList.remove('sure');b.textContent=o},4000);return}b.classList.remove('sure');fn()});

/* ===== ingreso y registro ===== */
const rol=seg('rRol');
const tab=reg=>{$('tIng').setAttribute('aria-selected',!reg);$('tReg').setAttribute('aria-selected',reg);$('fIng').classList.toggle('hidden',reg);$('fReg').classList.toggle('hidden',!reg)};
$('tIng').onclick=()=>tab(false);$('tReg').onclick=()=>tab(true);
['iCed','iPin','rCed','rCel','rPin','rPin2','edCod','pNum','cTel','edCTel'].forEach(i=>digits($(i)));
/* Datos del cliente (opcionales). El servidor los vuelve a limpiar y validar. */
const leerCli=(n,d,t)=>({nombre:$(n).value.trim(),direccion:$(d).value.trim(),telefono:$(t).value.replace(/\D/g,'')});
const errCli=c=>c.telefono&&(c.telefono.length<7||c.telefono.length>10)?'El teléfono del cliente debe tener entre 7 y 10 dígitos.':'';
const borrarCli=()=>['cNom','cDir','cTel'].forEach(i=>$(i).value='');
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
  pintar();
  clearInterval(poll);
  poll=setInterval(()=>{if(document.visibilityState==='visible'&&$('vHist').classList.contains('hidden'))refrescar()},4000);
}
async function refrescar(){try{E=await rpc('estado',{p_token:token});pintar()}catch(x){}}
document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible'&&token)refrescar()});

function pintar(){
  const u=E.usuario,j=E.jornada;
  $('bHist').textContent='Historial';$('bAdm').classList.toggle('hidden',!esAdmin()||u.rol==='admin');
  if(E.metodos&&E.metodos.join()!==METODOS.join()){METODOS=E.metodos;armarMetodos()}
  $('bWho').innerHTML=`${esc(u.nombre)} · ${u.rol==='admin'?'Administrador':u.rol==='conductor'?'Conductor':'Auxiliar'}`;
  if(u.rol==='admin'){$('bTit').textContent='Administración';if($('vHist').classList.contains('hidden'))abrirHist(true);return}
  if(!j){ver(['vBar','vIni']);$('iniFecha').textContent=fechaLarga(E.hoy);$('jCond').classList.toggle('hidden',u.rol!=='conductor');return}
  if(!$('vHist').classList.contains('hidden'))return;
  ver(['vBar','vMain']);
  $('bTit').textContent='Ruta '+j.ruta;
  let chips=`<span class="chip">${fechaLarga(j.fecha)}</span>`;
  if(j.rol==='conductor')chips+=`<span class="chip">Placa ${esc(j.placa)}</span>`;
  if(j.cerrada)chips+=`<span class="chip warn">Jornada cerrada</span>`;
  $('bWho').innerHTML+=`<div class="mt6">${chips}</div>`;
  // aviso de enlace
  let av='';
  if(j.rol==='auxiliar')av=E.conductor?`<div class="card compacta">Enlazado con el conductor <b>${esc(E.conductor.nombre)}</b> · placa ${esc(E.conductor.placa)}</div>`:`<div class="card compacta">Aún no hay conductor registrado en la ruta ${esc(j.ruta)} hoy. Te enlazamos apenas inicie su jornada.</div>`;
  else{const a=E.auxiliares||[];av=a.length?'':`<div class="card compacta">Esperando que <b>${esc(j.auxiliar_nombre)}</b> se registre en la ruta ${esc(j.ruta)}.</div>`;
    const dif=a.filter(x=>norm(x.usuario.nombre)!==norm(j.auxiliar_nombre));if(dif.length)av+=`<div class="card compacta alerta">Atención: se enlazó <b>${esc(dif[0].usuario.nombre)}</b>, pero declaraste como auxiliar a <b>${esc(j.auxiliar_nombre)}</b>.</div>`}
  $('aviso').innerHTML=av;
  $('fPed').querySelectorAll('input,button').forEach(el=>el.disabled=j.cerrada);
  $('bCerrar').classList.toggle('hidden',j.cerrada);
  const T=totales(j.pedidos);
  $('tEf').textContent=fmt(T.ef);$('cEf').textContent=pl(T.cef);
  $('tNq').textContent=fmt(T.dig);$('cNq').textContent=desgl(T);
  $('tAll').textContent=fmt(T.ef+T.dig);$('cAll').textContent=T.ult?'Último: '+hora(T.ult):'Sin pedidos aún';
  $('tCnt').textContent=T.n;$('cCnt').textContent=detCnt(T);
  $('lista').innerHTML=listaPedidos(j.pedidos,!j.cerrada,j.rol);
  $('sugList').innerHTML=[...new Set(['Ancheta',...(j.sugerencias||[])])].map(d=>`<option value="${esc(d)}">`).join('');
  // conductor: código y auxiliar en vivo
  $('codBox').classList.toggle('hidden',j.rol!=='conductor'||j.cerrada);
  const auxs=E.auxiliares||[];
  $('auxBox').classList.toggle('hidden',j.rol!=='conductor'||!auxs.length);
  $('tRuta').classList.toggle('hidden',j.rol!=='conductor'||!auxs.length);
  if(j.rol==='conductor'&&auxs.length){
    $('auxCont').innerHTML=auxs.map(a=>{const t=totales(a.pedidos);return `<h3>${esc(a.usuario.nombre)} · ${pl(t.n)} ${a.cerrada?'<span class="chip warn">Cerrada</span>':''}</h3><div class="pair pie8"><div><span class="mute fs14">Efectivo</span><div class="big num fs26">${fmt(t.ef)}</div></div><div><span class="mute fs14">Billeteras</span><div class="big num fs26">${fmt(t.dig)}</div><small class="mute">${esc(desgl(t))}</small></div></div>${listaPedidos(a.pedidos,false)}${arqTxt(a)}`}).join('');
    const ta=auxs.reduce((s,a)=>{const t=totales(a.pedidos);s.ef+=t.ef;s.dig+=t.dig;s.n+=t.n;return s},{ef:0,dig:0,n:0});
    $('tRuta').innerHTML=`<span>Total de la ruta (conductor + auxiliar)</span><div class="big num">${fmt(T.ef+T.dig+ta.ef+ta.dig)}</div><small>${pl(T.n+ta.n)} · Efectivo ${fmt(T.ef+ta.ef)} · Billeteras ${fmt(T.dig+ta.dig)}</small>`;
  }
  // arqueo
  if(!arqListo||j.cerrada){const a=j.arqueo||{cantidades:{},monedas:0};DEN.forEach(d=>{const el=$('b'+d);if(document.activeElement!==el)el.value=a.cantidades[d]||''});if(document.activeElement!==$('mon'))$('mon').value=a.monedas?Number(a.monedas).toLocaleString('es-CO'):'';arqListo=true}
  DEN.forEach(d=>$('b'+d).disabled=j.cerrada);$('mon').disabled=j.cerrada;
  arqueo();ajustar();
}
const norm=s=>String(s||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/\s+/g,' ').trim();
const pagosDe=p=>p.pagos&&Object.keys(p.pagos).length?p.pagos:{[p.metodo==='Mixto'?'Efectivo':p.metodo]:Number(p.valor)};
const pEf=p=>Number(pagosDe(p).Efectivo||0);
const totales=ps=>{const a=(ps||[]).filter(p=>!p.anulado),por={};a.forEach(p=>Object.entries(pagosDe(p)).forEach(([k,v])=>por[k]=(por[k]||0)+Number(v)));
  const ef=por.Efectivo||0,dig=Object.entries(por).filter(([k])=>k!=='Efectivo').reduce((t,[,v])=>t+v,0);
  const es=a.filter(p=>p.tipo==='especial'),ult=a.reduce((m,p)=>p.creado>m?p.creado:m,'');
  return{ef,dig,nq:dig,por,cef:a.filter(p=>pEf(p)>0).length,cnq:a.filter(p=>Number(p.valor)>pEf(p)).length,n:a.length,ncon:a.length-es.length,nesp:es.length,und:es.reduce((t,p)=>t+Number(p.cantidad||1),0),nanul:(ps||[]).filter(p=>p.anulado).length,ult}};
const detCnt=T=>[`${T.ncon} con número`,...(T.nesp?[`${T.nesp} ${T.nesp===1?'especial':'especiales'} (${T.und} und.)`]:[]),...(T.nanul?[`${T.nanul} ${T.nanul===1?'anulado':'anulados'}`]:[])].join(' · ');
const desgl=T=>{const l=Object.entries(T.por).filter(([k,v])=>k!=='Efectivo'&&v>0).map(([k,v])=>`${k} ${fmt(v)}`);return l.length?l.join(' · '):pl(T.cnq)};
const pl=n=>n+(n===1?' pedido':' pedidos');
const arqTot=a=>a?DEN.reduce((s,d)=>s+(num(a.cantidades?.[d])*d),0)+Number(a.monedas||0):0;
const arqTxt=j=>j.arqueo?`<p class="mute fs14">Arqueo contado: <b class="num">${fmt(arqTot(j.arqueo))}</b> · actualizado ${hora(j.arqueo.actualizado)}</p>`:'';
function listaPedidos(ps,editable,rolJ,admin){
  if(!ps||!ps.length)return '<p class="empty">Sin pedidos todavía.</p>';
  return ps.slice().reverse().map(p=>{
    const nota=p.anulado?'Anulado':p.ediciones?`Editado ${p.ediciones} ${p.ediciones===1?'vez':'veces'}`:'';
    const btn=(editable&&!p.anulado)||admin?`<button type="button" data-ed="${esc(p.id)}">${!admin&&p.ediciones>=1?(rolJ==='auxiliar'?'Editar (código)':'Editar (admin)'):'Editar'}</button>`:'<span></span>';
    const tit=p.tipo==='especial'?`${esc(p.descripcion)} × ${p.cantidad}`:`Pedido ${esc(p.numero)}`;
    const tel=String(p.cliente_telefono||'').replace(/\D/g,'');
    const cli=[p.cliente_nombre,p.cliente_direccion].filter(Boolean).map(esc).join(' · ')+(tel?`${p.cliente_nombre||p.cliente_direccion?' · ':''}<a href="tel:${tel}">${tel}</a>`:'');
    const det=(p.tipo==='especial'?` · ${p.cantidad} × ${fmt(p.valor_unitario)}`:'')+(p.metodo==='Mixto'?' · '+Object.entries(pagosDe(p)).map(([k,v])=>`${esc(k)} ${fmt(v)}`).join(' + '):'');
    return `<div class="ped ${p.anulado?'anul':''}"><div><b>${tit}</b>${cli?`<div class="s cli-l">${cli}</div>`:''}<div class="s">${hora(p.creado)}${det}${nota?' · '+nota:''}</div></div><div class="valor"><span class="v num">${fmt(p.valor)}</span><span class="tag ${esc(p.metodo)}">${esc(p.metodo)}</span></div>${btn}</div>`}).join('');
}

/* ===== iniciar jornada ===== */
$('fIni').addEventListener('submit',async e=>{e.preventDefault();$('eIni').textContent='';
  try{E=await rpc('iniciar_jornada',{p_token:token,p_ruta:$('jRuta').value,p_placa:$('jPlaca').value||null,p_auxiliar:$('jAux').value||null});arqListo=false;pintar()}catch(x){$('eIni').textContent=x.message}});

/* ===== pedidos ===== */
let METODOS=['Efectivo','Nequi','Bold','Daviplata','Bancolombia'];const BILL=()=>METODOS.filter(m=>m!=='Efectivo');
const getM=id=>{const b=$(id).querySelector('[aria-pressed=true]');return b?b.dataset.v:'Efectivo'};
const setM=(id,v)=>{$(id).querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',b.dataset.v===v));$(id==='pMet'?'pMix':'edMix').classList.toggle('hidden',v!=='Mixto')};
function armarMetodos(){for(const [id,f] of [['pMet','pMixF'],['edMet','edMixF']]){const cur=getM(id),todos=[...METODOS,'Mixto'];
  $(id).innerHTML=todos.map(m=>`<button type="button" data-v="${esc(m)}" aria-pressed="false">${esc(m)}</button>`).join('');setM(id,todos.includes(cur)?cur:'Efectivo');
  $(f).innerHTML=BILL().map(m=>`<div><label>${esc(m)}</label><input class="num mixIn" data-m="${esc(m)}" inputmode="numeric" placeholder="$0" aria-label="Pagado por ${esc(m)}"></div>`).join('')}}
const leerMix=f=>{const o={};$(f).querySelectorAll('.mixIn').forEach(i=>{const n=num(i.value);if(n)o[i.dataset.m]=n});return o};
const sumO=o=>Object.values(o).reduce((a,b)=>a+b,0);
const validaMix=(o,total)=>{const s=sumO(o);if(!s)return 'En pago mixto escribe cuánto se pagó por cada billetera.';if(s>total)return 'Lo pagado por billeteras supera el valor.';if(Object.keys(o).length+(total-s>0?1:0)<2)return 'Si fue todo por una sola billetera, elige esa billetera en vez de Mixto.';return ''};
const textoPago=(m,o,total)=>m!=='Mixto'?m:[...Object.entries(o).map(([k,v])=>`${k} ${fmt(v)}`),...(total-sumO(o)>0?[`efectivo ${fmt(total-sumO(o))}`]:[])].join(' + ');
armarMetodos();
const totalActual=()=>tipo.get()==='especial'?num($('eCant').value)*num($('eVal').value):num($('pVal').value);
const pMixR=()=>{$('pEfR').textContent=fmt(Math.max(0,totalActual()-sumO(leerMix('pMixF'))))};
['pMet','edMet'].forEach(id=>$(id).addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;setM(id,b.dataset.v);id==='pMet'?pMixR():edMixR()}));
document.addEventListener('input',e=>{if(!e.target.classList.contains('mixIn'))return;const n=num(e.target.value);e.target.value=n?n.toLocaleString('es-CO'):'';e.target.closest('#pMixF')?pMixR():edMixR()});
money($('pVal'));
['pVal','eCant','eVal'].forEach(i=>$(i).addEventListener('input',()=>pMixR()));money($('eVal'));digits($('eCant'));digits($('edCant'));
let tipo;tipo=seg('pTipo',v=>{pMixR();$('fNorm').classList.toggle('hidden',v!=='pedido');$('fEsp').classList.toggle('hidden',v!=='especial');$('ePed').textContent=''});
const eTot=()=>{$('eTot').textContent=fmt(num($('eCant').value)*num($('eVal').value))};
$('eCant').addEventListener('input',eTot);$('eVal').addEventListener('input',eTot);
$('qMenos').onclick=()=>{$('eCant').value=Math.max(1,num($('eCant').value)-1);eTot();pMixR()};
$('qMas').onclick=()=>{$('eCant').value=num($('eCant').value)+1;eTot();pMixR()};
$('fPed').addEventListener('submit',async e=>{e.preventDefault();const m=getM('pMet'),pg=m==='Mixto'?leerMix('pMixF'):null;
  if(pg){const er=validaMix(pg,totalActual());if(er){$('ePed').textContent=er;return}}
  const pago=textoPago(m,pg||{},totalActual());
  const cl=leerCli('cNom','cDir','cTel'),ec=errCli(cl);if(ec){$('ePed').textContent=ec;return}
  try{
    if(tipo.get()==='especial'){
      const d=$('eDesc').value.trim(),c=num($('eCant').value),v=num($('eVal').value);
      if(!d||!c||!v){$('ePed').textContent='Completa producto, cantidad y valor.';return}
      E=await rpc('agregar_especial',{p_token:token,p_descripcion:d,p_cantidad:c,p_valor_unitario:v,p_metodo:m,p_pagos:pg,p_cliente:cl});
      $('ePed').textContent=`${d} × ${c} agregado: ${fmt(c*v)} en ${pago} · ${hora(new Date())}`;$('eDesc').value='';$('eCant').value='1';$('eVal').value='';eTot();
    }else{
      const n=$('pNum').value.trim(),v=num($('pVal').value);
      if(!n||!v){$('ePed').textContent='Completa número y valor.';return}
      E=await rpc('agregar_pedido',{p_token:token,p_numero:n,p_valor:v,p_metodo:m,p_pagos:pg,p_cliente:cl});
      $('ePed').textContent=`Pedido ${n} agregado: ${fmt(v)} en ${pago} · ${hora(new Date())}`;$('pNum').value='';$('pVal').value='';$('pNum').focus();
    }
    borrarCli();$('pMixF').querySelectorAll('input').forEach(i=>i.value='');pMixR();pintar()}catch(x){$('ePed').textContent=x.message}});

/* ===== edición ===== */
const edTotal=()=>edP&&edP.tipo==='especial'?num($('edCant').value)*num($('edVal').value):num($('edVal').value);
const edMixR=()=>{$('edEfR').textContent=fmt(Math.max(0,edTotal()-sumO(leerMix('edMixF'))))};
money($('edVal'));
['edVal','edCant'].forEach(i=>$(i).addEventListener('input',()=>edMixR()));let edP=null,edJornada=null;
document.addEventListener('click',e=>{const b=e.target.closest('[data-ed]');if(!b)return;
  const fuente=edJornada&&!$('vHist').classList.contains('hidden')?edJornada:E.jornada;
  const p=fuente.pedidos.find(x=>x.id===b.dataset.ed);if(!p)return;edP=p;
  const admin=esAdmin();
  const esp=p.tipo==='especial';$('edNorm').classList.toggle('hidden',esp);$('edEsp').classList.toggle('hidden',!esp);
  $('edValL').textContent=esp?'Valor por unidad ($)':'Valor ($)';$('edDesc').value=p.descripcion||'';$('edCant').value=p.cantidad||1;
  $('edNum').value=p.numero||'';$('edVal').value=Number(esp?p.valor_unitario:p.valor).toLocaleString('es-CO');setM('edMet',p.metodo);const pgs=pagosDe(p);$('edMixF').querySelectorAll('.mixIn').forEach(i=>{const v=p.metodo==='Mixto'?Number(pgs[i.dataset.m]||0):0;i.value=v?v.toLocaleString('es-CO'):''});edMixR();$('edCNom').value=p.cliente_nombre||'';$('edCDir').value=p.cliente_direccion||'';$('edCTel').value=p.cliente_telefono||'';$('edAnu').checked=false;$('edCod').value='';$('eEd').textContent='';
  const pideCod=!admin&&p.ediciones>=1&&fuente.rol==='auxiliar';
  $('edCodBox').classList.toggle('hidden',!pideCod);
  $('edInfo').textContent=admin?'Como administrador puedes corregir cualquier pedido.':p.ediciones===0?'Tienes una sola edición libre para este pedido.':fuente.rol==='auxiliar'?'Ya usaste la edición libre. Pide al conductor el código de 4 dígitos.':'Ya usaste la edición libre. Solo el administrador puede corregirlo.';
  $('edOk').disabled=!admin&&p.ediciones>=1&&fuente.rol==='conductor';
  $('dEd').showModal()});
$('edCan').onclick=()=>$('dEd').close();
$('fEd').addEventListener('submit',async e=>{e.preventDefault();const em=getM('edMet'),epg=em==='Mixto'?leerMix('edMixF'):null;
  if(epg&&!$('edAnu').checked){const er=validaMix(epg,edTotal());if(er){$('eEd').textContent=er;return}}
  const ecl=leerCli('edCNom','edCDir','edCTel'),ece=$('edAnu').checked?'':errCli(ecl);if(ece){$('eEd').textContent=ece;return}
  try{await rpc('editar_pedido',{p_token:token,p_pedido:edP.id,p_numero:$('edNum').value,p_valor:num($('edVal').value),p_metodo:em,p_anular:$('edAnu').checked,p_codigo:$('edCod').value||null,p_descripcion:$('edDesc').value||null,p_cantidad:num($('edCant').value)||null,p_pagos:epg,p_cliente:ecl});
    $('dEd').close();if(!$('vHist').classList.contains('hidden')&&edJornada)verJornada(edJornada.id);else refrescar()}catch(x){$('eEd').textContent=x.message}});

/* ===== código del conductor (cambia cada 30 s) ===== */
let codFin=0;
async function pedirCodigo(){try{const c=await rpc('codigo_autorizacion',{p_token:token});$('codNum').textContent=c.codigo;codFin=Date.now()+c.restante*1000}catch(x){}}
setInterval(()=>{if($('codBox').classList.contains('hidden')||$('vMain').classList.contains('hidden'))return;const r=Math.ceil((codFin-Date.now())/1000);if(r<=0){codFin=Date.now()+30000;pedirCodigo();return}$('codSeg').textContent=r;$('codRing').style.setProperty('--p',r/30*100)},1000);

/* ===== arqueo ===== */
let arqListo=false,arqT=null;
$('billetes').innerHTML=DEN.map(d=>`<div class="den"><div class="num b6">${fmt(d)}</div><input class="num" id="b${d}" inputmode="numeric" placeholder="0" aria-label="Cantidad de billetes de ${fmt(d)}"><div class="st num" id="s${d}">$0</div></div>`).join('');
money($('mon'));
DEN.forEach(d=>$('b'+d).addEventListener('input',e=>{e.target.value=num(e.target.value)||'';arqCambio()}));
$('mon').addEventListener('input',arqCambio);
function arqCambio(){arqueo();$('arqEst').textContent='Guardando…';clearTimeout(arqT);arqT=setTimeout(async()=>{const c={};DEN.forEach(d=>{const n=num($('b'+d).value);if(n)c[d]=n});
  try{await rpc('guardar_arqueo',{p_token:token,p_cantidades:c,p_monedas:num($('mon').value)});$('arqEst').textContent='Guardado a las '+hora(new Date())}catch(x){$('arqEst').textContent=x.message}},800)}
function arqueo(){
  let c=0;DEN.forEach(d=>{const t=num($('b'+d).value)*d;c+=t;$('s'+d).textContent=fmt(t)});
  const m=num($('mon').value);$('sMon').textContent=fmt(m);c+=m;
  const esp=E&&E.jornada?totales(E.jornada.pedidos).ef:0,dif=c-esp;
  $('contado').textContent=fmt(c);$('esperado').textContent=fmt(esp);
  $('dif').className='big num'+(dif<0?' falta':dif>0?' sobra':'');$('dif').textContent=fmt(Math.abs(dif));
  $('difL').textContent=dif<0?'Falta':dif>0?'Sobra':'Diferencia (cuadra)';
  ajustar();
}

/* ===== cerrar jornada ===== */
dosToques($('bCerrar'),'Toca otra vez: ya no podrás modificarla',async()=>{try{E=await rpc('cerrar_jornada',{p_token:token});arqListo=false;pintar()}catch(x){alertar(x.message)}});
const alertar=m=>{$('aviso').innerHTML=`<div class="card compacta alerta">${esc(m)}</div>`};

/* ===== Excel ===== */
function hojaPedidos(j){return [['Fecha','Hora de registro','Tipo','# Pedido o producto','Cliente','Dirección','Teléfono','Cantidad','Valor unitario','Valor total','Método de pago','Pagado en efectivo',...BILL().map(m=>'Pagado por '+m),'Estado','Ediciones','Última modificación'],
  ...j.pedidos.map(p=>{const es=p.tipo==='especial';return [new Date(p.creado).toLocaleDateString('es-CO',{timeZone:TZ}),hora(p.creado),es?'Producto especial':'Pedido',es?p.descripcion:p.numero,p.cliente_nombre||'',p.cliente_direccion||'',p.cliente_telefono||'',p.cantidad||1,Number(p.valor_unitario||p.valor),Number(p.valor),p.metodo,pEf(p),...BILL().map(m=>Number(pagosDe(p)[m]||0)),p.anulado?'Anulado':'Activo',p.ediciones,fechaHora(p.actualizado)]})]}
function hojaHistorial(j){const mp=o=>o.metodo!=='Mixto'?o.metodo:o.pagos?`Mixto (${Object.entries(o.pagos).map(([k,v])=>k+' '+fmt(v)).join(' + ')})`:`Mixto (Nequi ${fmt(o.pago_nequi)} + efectivo ${fmt(o.pago_efectivo)})`;const f=o=>!o?'':o.tipo==='especial'?`${o.descripcion} × ${o.cantidad} (${fmt(o.valor_unitario)} c/u) · ${fmt(o.valor)} · ${mp(o)}`:`#${o.numero} · ${fmt(o.valor)} · ${mp(o)}`;return [['Fecha y hora','Acción','Antes','Después','Hecho por','Autorizado por'],...j.historial.map(h=>[fechaHora(h.fecha),h.accion,f(h.antes),f(h.despues),h.por,h.autorizado_por||''])]}
function hojaResumen(j){const t=totales(j.pedidos),a=j.arqueo,c=arqTot(a);
  const r=[['Rutas de Reparto'],[],['Fecha',fechaLarga(j.fecha)],['Nombre',j.usuario.nombre],['Cédula',j.usuario.cedula],['Celular',j.usuario.celular],['Rol',j.rol==='conductor'?'Conductor':'Auxiliar'],['Ruta',j.ruta]];
  if(j.rol==='conductor')r.push(['Placa',j.placa],['Auxiliar declarado',j.auxiliar_nombre]);
  r.push(['Inicio de jornada',fechaHora(j.creada)],['Cierre de jornada',j.cerrada?fechaHora(j.cerrada_en):'Abierta'],[],['Efectivo',t.ef,pl(t.cef)],...BILL().map(m=>[m,t.por[m]||0]),['Total billeteras',t.dig],['Total',t.ef+t.dig],[],['Pedidos realizados',t.n],['Con número',t.ncon],['Productos especiales',t.nesp,t.und+' unidades'],['Anulados',t.nanul],[],['Arqueo','Cantidad','Total']);
  DEN.forEach(d=>{const n=num(a?.cantidades?.[d]);r.push([fmt(d),n,n*d])});
  r.push(['Monedas','',Number(a?.monedas||0)],['Total contado','',c],[c-t.ef<0?'Falta':c-t.ef>0?'Sobra':'Cuadra','',Math.abs(c-t.ef)]);return r}
function exportar(j,auxs){
  const wb=XLSX.utils.book_new(),add=(rows,n,w)=>{const ws=XLSX.utils.aoa_to_sheet(rows);ws['!cols']=(w||[22,18,14,14,16,12,10,22]).map(x=>({wch:x}));XLSX.utils.book_append_sheet(wb,ws,n.slice(0,31))};
  add(hojaResumen(j),'Resumen',[22,28,16]);add(hojaPedidos(j),'Pedidos',[12,14,16,22,24,32,13,9,13,13,14,14,...BILL().map(()=>14),10,10,20]);add(hojaHistorial(j),'Historial',[22,10,28,28,24,28]);
  (auxs||[]).forEach((a,i)=>{const s=auxs.length>1?' '+(i+1):'';add(hojaResumen(a),'Auxiliar resumen'+s,[22,28,16]);add(hojaPedidos(a),'Auxiliar pedidos'+s,[12,14,16,22,24,32,13,9,13,13,14,14,...BILL().map(()=>14),10,10,20]);add(hojaHistorial(a),'Auxiliar historial'+s,[22,10,28,28,24,28])});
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
$('bExcel').onclick=()=>exportarExcel($('bExcel'),E.jornada,E.jornada.rol==='conductor'?E.auxiliares:[]);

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
      return `<div class="jl"><div><b>Ruta ${esc(j.ruta)}${hAdm?' · '+esc(j.nombre):''}</b> <span class="est${j.cerrada?'':' ab'}">${j.cerrada?'Cerrada':'Abierta'}</span><div class="mute fs14">${j.rol==='conductor'?'Conductor'+(j.placa?' · '+esc(j.placa):''):'Auxiliar'} · ${pl(j.pedidos||0)} · <b class="tinta">${fmt(tot)}</b></div><div class="mute fs13">Efectivo ${fmt(ef)} · Billeteras ${fmt(tot-ef)}</div></div><button type="button" data-jv="${esc(j.id)}">Ver</button></div>`}).join('')}).join('')}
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
