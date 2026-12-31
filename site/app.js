/* Circuito do Comércio · site real. Uma única aplicação para as quatro páginas:
   /  (cliente)   /loja   /entidade   /adm   — o modo vem de <body data-mode="...">. */
(function () {
'use strict';
var cfg = window.CIRCUITO || {}, MODE = document.body.dataset.mode || 'cliente';
/* PAGINA é o endereço aberto e não muda. Em /entidade/, quem tem o painel completo da cidade passa a usar as telas do painel (MODE vira 'adm');
   o acesso antigo, só de sorteio, continua na tela simples. O endereço /adm/ fica só para a administração da plataforma. */
var PAGINA = MODE;
/* Ambiente de testes (homologação): o config.js do site de testes traz ambiente: 'testes'. A faixa vermelha evita confundir com o site real. */
if (cfg.ambiente === 'testes') { try { var fxT = document.createElement('div'); fxT.id = 'ambTeste'; fxT.textContent = 'AMBIENTE DE TESTES · nada aqui vale para o Circuito real'; document.body.appendChild(fxT); document.body.classList.add('amb-teste'); document.title = '[TESTES] ' + document.title; } catch (e) {} }
/* ---------- cidades ----------
   Um site e um banco para várias cidades. A pasta do endereço escolhe a cidade (/nome-da-cidade/); sem pasta é São Borja. Hoje só São Borja está no ar.
   O site só avisa o banco (cabeçalho x-cidade); quem decide o que cada um vê é o banco.
   Os textos são escritos para São Borja; nas outras cidades as frases abaixo são trocadas na tela (cidNode). */
var CIDADES = {
  'sao-borja': { nome: 'São Borja', uf: 'RS', centro: [-28.6606, -56.0044] },
  'exemplo': { nome: 'Cidade Exemplo', uf: 'RS', centro: [-28.6578, -56.0045], ent: 'Entidade Exemplo', demo: true }   /* demonstração: só existe no banco de testes e não oferece módulos */
};
var CID = (function () { var p = (location.pathname.split('/')[1] || '').toLowerCase(); return (p !== 'sao-borja' && Object.prototype.hasOwnProperty.call(CIDADES, p)) ? p : 'sao-borja'; })();
var CIDX = CIDADES[CID], BASE = CID === 'sao-borja' ? '' : '/' + CID;
function basede(c) { return c && c !== 'sao-borja' && CIDADES[c] ? '/' + c : ''; }
var CID_RX = CID === 'sao-borja' ? [] : (function (N, E) { return [
  ['com o apoio da Associação Comercial, Industrial, de Prestação de Serviços e Agropecuária de São Borja (ACISB) e do Sindilojas São Borja, responsáveis pela', 'com o apoio da ' + E + ', responsável pela'],
  ['con el apoyo de la Associação Comercial, Industrial, de Prestação de Serviços e Agropecuária de São Borja (ACISB) y del Sindilojas São Borja, responsables de', 'con el apoyo de la ' + E + ', responsable de'],
  ['A ACISB e o Sindilojas São Borja terão acesso', 'A ' + E + ' terá acesso'],
  ['La ACISB y el Sindilojas São Borja acceden', 'La ' + E + ' accede'],
  ['A ACISB e o Sindilojas, na sede da ACISB', 'A ' + E + ', na sua sede'],
  ['da ACISB e do Sindilojas', 'da ' + E], ['de la ACISB y del Sindilojas', 'de la ' + E], ['ACISB ou Sindilojas', E],
  ['São Borja · Edição de Natal', N], ['São Borja · Edición de Navidad', N],
  ['Circuito do Comércio de São Borja', 'Circuito do Comércio de ' + N],
  ['São Borja · ', N + ' · '], ['São Borja, ______', N + ', ______']
]; })(CIDX.nome, CIDX.ent || 'entidade organizadora');
function cidTxt(s) {
  if (!CID_RX.length || !s || (s.indexOf('São Borja') < 0 && s.indexOf('ACISB') < 0)) return s;
  for (var i = 0; i < CID_RX.length; i++) if (s.indexOf(CID_RX[i][0]) >= 0) s = s.split(CID_RX[i][0]).join(CID_RX[i][1]);
  return s;
}
function cidNode(root) {
  if (!CID_RX.length || !root) return;
  if (root.nodeType === 3) { var v0 = cidTxt(root.nodeValue); if (v0 !== root.nodeValue) root.nodeValue = v0; return; }
  if (root.nodeType !== 1) return;
  var w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT), n = root;
  do {
    if (n.nodeType === 3) {
      if (n.parentNode && /^(SCRIPT|STYLE|TEXTAREA)$/.test(n.parentNode.nodeName)) continue;
      var v = cidTxt(n.nodeValue); if (v !== n.nodeValue) n.nodeValue = v;
    } else ['placeholder', 'aria-label', 'title'].forEach(function (a) { var x = n.getAttribute(a); if (x) { var y = cidTxt(x); if (y !== x) n.setAttribute(a, y); } });
  } while ((n = w.nextNode()));
}
var TERMO_V = '4.0';
var $ = function (id) { return document.getElementById(id); };
var esc = function (s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (m) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[m]; }); };
var hhmm = function (t) { return new Date(t).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' }); };
var dia = function (t) { return new Date(t).toLocaleDateString('pt-BR'); };
var pad = function (n) { return String(n).padStart(4, '0'); };
var digits = function (s) { return String(s || '').replace(/\D/g, ''); };
var dm = function (s) { return s ? s.slice(8, 10) + '/' + s.slice(5, 7) : ''; };
var fone = function (d) { d = digits(d); if (d.length === 13 && d.indexOf('549') === 0) return '+54 9 ' + d.slice(3, 7) + ' ' + d.slice(7); return d.length === 11 ? '(' + d.slice(0, 2) + ') ' + d.slice(2, 7) + '-' + d.slice(7) : d.length === 10 ? '(' + d.slice(0, 2) + ') ' + d.slice(2, 6) + '-' + d.slice(6) : d; };
var brl = function (v) { return Number(v || 0).toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' }); };
var horaTxt = function (h) { h = String(h || '').split(':'); return (+h[0]) + 'h' + (h[1] && h[1] !== '00' ? h[1] : ''); };
var edDays = function (e) { return (e.d1 === e.d2 ? 'em ' + dm(e.d1) : 'de ' + dm(e.d1) + ' a ' + dm(e.d2)) + (e.hora_abre && e.hora_fecha ? ', das ' + horaTxt(e.hora_abre) + ' às ' + horaTxt(e.hora_fecha) : ''); };
/* A edição já terminou? Carimbos fechados e o último dia já passou (ou já passou a hora de fechar no último dia), no horário de Brasília. */
/* Tipo da edição (script 81 do banco): 'circuito' usa os carimbos; 'liquida' acontece na vitrine de ofertas e não tem carimbos. */
function edLiquida(e) { return !!e && e.tipo === 'liquida'; }
function edEncerrada(e) {
  try {
    if (!e || e.aberta || !e.d2) return false;
    var p = {}; new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Sao_Paulo', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' }).formatToParts(new Date()).forEach(function (x) { p[x.type] = x.value; });
    var hoje = p.year + '-' + p.month + '-' + p.day, agora = p.hour + ':' + p.minute, d2 = String(e.d2).slice(0, 10);
    return hoje > d2 || (hoje === d2 && !!e.hora_fecha && agora >= e.hora_fecha);
  } catch (err) { return false; }
}
/* Regras da edição (script 56 do banco): carimbos para um cupom, se a visita sem compra vale carimbo e se o limite por loja é por dia.
   Sem o script, ou sem edição, vale a regra de sempre: 5 carimbos, visita vale, limite por edição. */
function regra(ed) {
  var e = ed || (data && data.edicao) || {}, n = +e.por_cupom;
  if (!(n >= 3 && n <= 10)) n = 5;
  return { n: n, visita: e.visita_vale !== false, dia: e.limite_dia === true };
}
function carimbosQueValem(lista, R) { return R.visita ? lista : lista.filter(function (x) { return x.tipo === 'compra'; }); }
var NUM_EXT = { 3: 'Três', 4: 'Quatro', 5: 'Cinco', 6: 'Seis', 7: 'Sete', 8: 'Oito', 9: 'Nove', 10: 'Dez' };
function regraFrase(R) {   /* o limite por loja em uma frase (passaporte e painel do adm) */
  return R.visita ? 'Cada loja carimba no máximo 2 vezes por pessoa ' + (R.dia ? 'por dia' : 'na edição') + ': 1 visita e 1 compra.'
    : 'Cada loja carimba 1 vez por pessoa ' + (R.dia ? 'por dia' : 'na edição') + ', na compra.';
}
function regraMinLojas(R) { return Math.ceil(R.n / (R.visita ? 2 : 1)); }
/* Aviso de fim de edição no passaporte: quem tem cupom aguarda o sorteio; quem não completou vê quantos carimbos faltaram. */
function fimClienteHtml(nCar, nCup, premios, ganhos, N) {
  N = N || 5;
  var falta = N - (nCar % N), ps = premios || [], sorteados = ps.length > 0 && ps.every(function (x) { return x.sorteado; });
  var msg = (ganhos || []).length ? 'Você foi sorteado! Veja o comprovante e retire seus prêmios nas lojas.'
    : nCup ? (sorteados ? 'O sorteio já foi realizado e, desta vez, o seu cupom não foi sorteado. Obrigado por participar!'
      : nCup === 1 ? 'Aguarde o sorteio: você concorre com 1 cupom.' : 'Aguarde o sorteio: você concorre com ' + nCup + ' cupons.')
    : nCar ? (falta === 1 ? 'Que pena, faltou 1 carimbo para você concorrer aos prêmios.' : 'Que pena, faltaram ' + falta + ' carimbos para você concorrer aos prêmios.')
    : 'Você não chegou a carimbar nesta edição.';
  return '<div class="fimed"><h2>Edição encerrada</h2><p>' + msg + '</p><p class="fimprox">Em breve, novas edições.</p></div>';
}
/* Boletim de participação no painel da loja, depois do fim da edição: só os números dela e as médias gerais.
   Com o script 53 no banco vem completo; sem ele, mostra as visitas e as compras que o painel já recebe. */
function boletimLojaHtml() {
  var b = ui.lBol, d = function (r) { return '<div class="dado"><dt>' + r[0] + '</dt><dd>' + r[1] + '</dd></div>'; }, linhas, nota = 'Números da sua loja e médias gerais. Dados de outras lojas e de clientes não são divulgados.';
  if (b && b.clientes != null) {
    var conv = function (c, v) { return v ? Math.round(c / v * 100) + '%' : '0%'; };
    linhas = [['Clientes diferentes na loja', b.clientes + (b.media_clientes != null ? ' <span class="muted">· média das lojas que operaram: ' + String(b.media_clientes).replace('.', ',') + '</span>' : '')],
      ['Visitas carimbadas', b.visitas], ['Compras carimbadas', b.compras],
      ['Visitas que viraram compra', conv(b.compras, b.visitas) + (b.visitas_geral ? ' <span class="muted">· no Circuito todo: ' + conv(b.compras_geral, b.visitas_geral) + '</span>' : '')],
      ['Participou com', (b.tem_item ? 'brinde ou vale' : '') + (b.tem_item && b.tem_exp ? ' e ' : '') + (b.tem_exp ? 'experiência' : '') || 'sem brinde nem experiência']];
    if (b.clientes > 0 && b.operaram) linhas.splice(1, 0, ['Posição em clientes', b.posicao + 'º de ' + b.operaram + ' lojas que operaram']);
  } else if (data && data.visitas != null) { linhas = [['Visitas carimbadas', data.visitas], ['Compras carimbadas', data.compras]]; nota = 'Números da sua loja nesta edição.'; }
  else return '';
  return '<div class="card"><div id="lBolIn" class="stack" style="gap:10px"><div><p class="eyebrow" style="margin:0">Circuito do Comércio · ' + esc(data.edicao.nome) + '</p><h2 style="margin:0">Boletim de participação</h2><p style="margin:4px 0 0;font-weight:700">' + esc(data.loja.nome) + '</p></div>' +
    '<dl class="dados">' + linhas.map(d).join('') + '</dl><p class="muted" style="margin:0">' + nota + '</p></div>' +
    '<button class="btn ghost noprint" type="button" id="lBolPrint" style="margin-top:12px">Imprimir boletim</button></div>';
}
function boletimLojaLiga() { if ($('lBolPrint')) $('lBolPrint').onclick = function () { printEl($('lBolIn')); }; }
function boletimLojaCarrega() {
  if (ui.lBol !== undefined) return; ui.lBol = null;
  crpc('loja_boletim').then(function (b) { ui.lBol = b || false; if ($('lBolet')) { $('lBolet').innerHTML = boletimLojaHtml(); boletimLojaLiga(); } }).catch(function () { ui.lBol = false; });
}

/* Um site só. Quem decide o que cada pessoa vê da vitrine de ofertas é o banco, não o endereço:
     - vitrine fechada: o público vê "em preparação"; a administração e os clientes de teste veem a prévia;
     - loja liberada (ou de teste): vê a parte de ofertas e a equipe no painel; as outras lojas não veem nada disso.
   A linha ambiente: 'teste' do config.js do antigo site de testes continua aceita, mas não liga mais nada:
   só mantém a faixa de testes sempre à vista nas páginas da vitrine daquele endereço. */
var AMBIENTE = (cfg.ambiente === 'teste') ? 'teste' : 'producao';
/* O painel do adm é só do Circuito (Painel, Relatórios, Alertas).
   A administração da Liquida e dos dados de teste fica num endereço à parte: /adm/?liquida */
var ADM_EXTRAS = /[?&]liquida(=|&|$)/.test(location.search);
/* Faixa "em testes" no alto das páginas da vitrine: aparece para quem está vendo a prévia. */
function faixaTeste(liga, texto) {
  var f = document.getElementById('faixaTeste');
  if (!liga) { if (f) f.parentNode.removeChild(f); document.documentElement.classList.remove('teste'); return; }
  if (!f) { f = document.createElement('div'); f.id = 'faixaTeste'; f.className = 'faixa-teste'; document.body.insertBefore(f, document.body.firstChild); }
  f.textContent = texto || 'Liquida em testes — as ofertas desta vitrine são de teste';
  document.documentElement.classList.add('teste');
}
/* Enquanto a vitrine não abre ao público, a página pede aos buscadores para não ser listada. */
function semIndice(liga) {
  var m = document.querySelector('meta[name="robots"]');
  if (liga) { if (!m) { m = document.createElement('meta'); m.setAttribute('name', 'robots'); document.head.appendChild(m); } m.setAttribute('content', 'noindex'); }
  else if (m) m.parentNode.removeChild(m);
}
if (AMBIENTE === 'teste' && document.body.getAttribute('data-mode') === 'liquida') faixaTeste(true);
/* A entrada da equipe ("Sou da equipe") só aparece onde faz sentido: no endereço /loja/?equipe, que o responsável passa aos funcionários,
   e nos aparelhos em que alguém da equipe já entrou. A tela de entrada das outras lojas continua igual. */
function equipeAqui() {
  if (AMBIENTE === 'teste' || /[?&]equipe(=|&|$)/.test(location.search)) return true;
  try { return localStorage.getItem('cc-equipe') === '1'; } catch (e) { return false; }
}

/* ---------- idioma: português / español (só a área do cliente) ---------- */
var LANG = (function () {
  if (MODE !== 'cliente' && MODE !== 'liquida') return 'pt';      /* espanhol: no passaporte e na vitrine de ofertas (o que o cliente vê) */
  try {
    var q = new URLSearchParams(location.search).get('lang');
    if (q === 'es' || q === 'pt') localStorage.setItem('cc-lang', q);
    var s = localStorage.getItem('cc-lang'); if (s === 'es' || s === 'pt') return s;
  } catch (e) {}
  return /^es/i.test(navigator.language || '') ? 'es' : 'pt';
})();
var ES = {
  'Deixe o Circuito na tela inicial': 'Dejá el Circuito en la pantalla de inicio', 'Abre direto no seu passaporte, sem procurar a aba.': 'Se abre directo en tu pasaporte, sin buscar la pestaña.',
  'Adicionar': 'Agregar', 'Instalar': 'Instalar', 'Agora não': 'Ahora no', 'Adicionar à tela inicial': 'Agregar a la pantalla de inicio',
  'O Circuito vira um ícone no seu celular, como um aplicativo. Não precisa baixar nada.': 'El Circuito queda como un ícono en tu celular, como una aplicación. No hace falta descargar nada.',
  'No Safari, toque no botão Compartilhar (o quadrado com a seta para cima).': 'En Safari, tocá el botón Compartir (el cuadrado con la flecha hacia arriba).',
  'Role a lista e toque em "Adicionar à Tela de Início".': 'Bajá en la lista y tocá "Agregar a inicio".', 'Toque em "Adicionar".': 'Tocá "Agregar".',
  'Toque nos três pontinhos do navegador, no canto da tela.': 'Tocá los tres puntitos del navegador, en la esquina de la pantalla.',
  'Toque em "Adicionar à tela inicial" ou "Instalar aplicativo".': 'Tocá "Agregar a la pantalla principal" o "Instalar aplicación".', 'Confirme em "Adicionar" ou "Instalar".': 'Confirmá en "Agregar" o "Instalar".',
  'Na primeira vez que abrir pelo ícone, entre com seu WhatsApp e sua senha. Depois ele já abre no seu passaporte.': 'La primera vez que abras desde el ícono, ingresá con tu WhatsApp y tu clave. Después ya se abre en tu pasaporte.',
  'Entendi': 'Entendido',
  'Esqueci minha senha': 'Olvidé mi clave', 'Redefinir a senha': 'Restablecer la clave', 'Nova senha de 6 números': 'Nueva clave de 6 números', 'Voltar': 'Volver', 'Salvar nova senha': 'Guardar la nueva clave',
  'Informe o WhatsApp do seu passaporte e o seu documento. Você cria uma senha nova na hora.': 'Ingresá el WhatsApp de tu pasaporte y tu documento. Creás una clave nueva en el momento.',
  'WhatsApp ou documento não conferem.': 'El WhatsApp o el documento no coinciden.', 'Muitas tentativas. Tente de novo em uma hora.': 'Demasiados intentos. Probá de nuevo en una hora.',
  'Por segurança, quem já foi sorteado redefine a senha com a organização do Circuito.': 'Por seguridad, quien ya fue sorteado restablece la clave con la organización del Circuito.',
  'Trocar senha': 'Cambiar clave', 'Senha atual': 'Clave actual', 'Senha nova (6 números)': 'Clave nueva (6 números)', 'Trocar a senha': 'Cambiar la clave', 'Senha trocada.': 'Clave cambiada.',
  'A senha atual não confere.': 'La clave actual no coincide.', 'A senha nova precisa ter 6 números.': 'La clave nueva debe tener 6 números.', 'A senha nova é igual à atual.': 'La clave nueva es igual a la actual.',
  'Senha nova criada. Você já está no seu passaporte.': 'Clave nueva creada. Ya estás en tu pasaporte.',
  'Passaporte do cliente': 'Pasaporte del cliente', 'São Borja · Edição de Natal': 'São Borja · Edición de Navidad',
  'Lojas para o seu próximo carimbo': 'Comercios para tu próximo sello', 'Ver todas as lojas': 'Ver todos los comercios', 'As 2 mais perto de': 'Los 2 más cerca de',
  'e 1 sorteada entre as demais. Nenhuma loja paga para aparecer aqui.': 'y 1 sorteado entre los demás. Ningún comercio paga por aparecer acá.',
  'Lojas que você ainda não visitou. Nenhuma loja paga para aparecer aqui.': 'Comercios que todavía no visitaste. Ningún comercio paga por aparecer acá.',
  'É empresa participante?': '¿Sos un comercio participante?', 'Acesso da empresa ›': 'Acceso del comercio ›',
  'Meu passaporte': 'Mi pasaporte', 'Lojas participantes': 'Comercios participantes', 'Carregando…': 'Cargando…', 'Fechar': 'Cerrar',
  'Não foi possível abrir': 'No se pudo abrir', 'Tentar de novo': 'Intentar de nuevo', 'Sair desta conta': 'Salir de esta cuenta',
  'Não foi possível carregar o site': 'No se pudo cargar el sitio', 'Verifique sua conexão com a internet e recarregue a página.': 'Revisá tu conexión a internet y recargá la página.',
  'Antes do cadastro': 'Antes de registrarte', 'Concordar e continuar': 'Aceptar y continuar', 'Marque a caixa para concordar com o termo.': 'Marcá la casilla para aceptar los términos.',
  'Passaporte digital': 'Pasaporte digital', 'Sua rota de Natal começa aqui': 'Tu ruta de Navidad empieza acá', 'Sua rota começa aqui': 'Tu ruta empieza acá',
  'Você leu o QR de uma loja. Crie seu passaporte para pedir o carimbo.': 'Leíste el QR de un comercio. Creá tu pasaporte para pedir el sello.',
  'Você leu o QR de uma loja. Entre para pedir o carimbo.': 'Leíste el QR de un comercio. Entrá para pedir el sello.',
  'Criar passaporte': 'Crear pasaporte', 'Já tenho': 'Ya tengo', 'Nome completo': 'Nombre completo', 'País': 'País',
  'Crie uma senha de 6 números': 'Creá una clave de 6 números', 'Senha de 6 números': 'Clave de 6 números',
  'Termo de uso aceito. Guarde sua senha: é com ela e o WhatsApp que você entra de novo.': 'Términos aceptados. Guardá tu clave: con ella y tu celular volvés a entrar.',
  'Criar meu passaporte': 'Crear mi pasaporte', 'WhatsApp com DDD': 'WhatsApp con DDD', 'Celular com WhatsApp': 'Celular con WhatsApp',
  'Código de área + número, sem 0 e sem 15. Ex.: 3756 123456': 'Característica + número, sin 0 y sin 15. Ej.: 3756 123456',
  'Informe nome e sobrenome.': 'Ingresá nombre y apellido.', 'CPF inválido. Confira os 11 números.': 'CPF inválido. Revisá los 11 números.',
  'DNI inválido. Confira os números.': 'DNI inválido. Revisá los números.', 'Informe o WhatsApp com DDD.': 'Ingresá el WhatsApp con DDD.',
  'Informe o celular com código de área, sem 0 e sem 15.': 'Ingresá el celular con característica, sin 0 y sin 15.',
  'A senha precisa ter 6 números.': 'La clave debe tener 6 números.', 'Não foi possível entrar. Tente de novo.': 'No se pudo entrar. Intentá de nuevo.',
  'WhatsApp ou senha não conferem.': 'Celular o clave incorrectos.', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.': 'Demasiados intentos. Esperá 15 minutos e intentá de nuevo.',
  'Sessão expirada. Entre de novo com seu WhatsApp e senha.': 'Sesión vencida. Entrá de nuevo con tu celular y clave.', 'Entre na sua conta para continuar.': 'Entrá a tu cuenta para continuar.',
  'Crie seu passaporte para carimbar.': 'Creá tu pasaporte para sellar.', 'Esta loja não está participando desta edição.': 'Este comercio no participa de esta edición.',
  'Os carimbos só são liberados nos dias do Circuito.': 'Los sellos solo se habilitan en los días del Circuito.',
  'Nesta edição não há carimbos.': 'En esta edición no hay sellos.', 'Ver as ofertas': 'Ver las ofertas', 'Liquida · vitrine de ofertas': 'Liquida · vidriera de ofertas', 'aproveite as ofertas': 'aprovechá las ofertas',
  'Ofertas das lojas da cidade': 'Ofertas de los comercios de la ciudad', 'Veja as ofertas': 'Mirá las ofertas', 'Cada loja participante mostra as suas na vitrine.': 'Cada comercio participante muestra las suyas en la vidriera.', 'Fale com a loja': 'Hablá con el comercio', 'Pelo WhatsApp, direto da oferta. Nada é pago pelo site.': 'Por WhatsApp, directo desde la oferta. Nada se paga por el sitio.', 'Compre na loja': 'Comprá en el comercio', 'Você retira e paga na própria loja.': 'Retirás y pagás en el mismo comercio.',
  'Muitos pedidos de carimbo em pouco tempo. Tente de novo mais tarde.': 'Demasiados pedidos de sello en poco tiempo. Intentá de nuevo más tarde.',
  'Carimbos bloqueados. A administração libera nos dias do Circuito.': 'Sellos bloqueados. La organización los habilita en los días del Circuito.',
  'QR Code ou código de loja não reconhecido.': 'Código QR o código de comercio no reconocido.', 'Você já tem os dois carimbos desta loja.': 'Ya tenés los dos sellos de este comercio.', 'Você já tem os dois carimbos desta loja hoje.': 'Ya tenés los dos sellos de este comercio hoy.',
  'Você já tem o carimbo desta loja.': 'Ya tenés el sello de este comercio.', 'Você já tem o carimbo desta loja hoje.': 'Ya tenés el sello de este comercio hoy.',
  'Comprou, carimbou': 'Si comprás, sellás', 'Só a compra vale carimbo. A visita fica registrada, mas não conta.': 'Solo la compra vale sello. La visita queda registrada, pero no cuenta.',
  'Nesta edição só a compra vale carimbo. As visitas ficam registradas.': 'En esta edición solo la compra vale sello. Las visitas quedan registradas.',
  'Leitura não encontrada. Ela pode ter sido cancelada.': 'Pedido no encontrado. Puede haber sido cancelado.',
  'Este CPF já tem um passaporte. Toque em "Já tenho" para entrar.': 'Este CPF ya tiene un pasaporte. Tocá "Ya tengo" para entrar.',
  'Este WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.': 'Este WhatsApp ya tiene pasaporte. Tocá "Ya tengo" para entrar.',
  'Este CPF ou WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.': 'Este CPF o WhatsApp ya tiene pasaporte. Tocá "Ya tengo" para entrar.',
  'É preciso aceitar o termo de adesão.': 'Tenés que aceptar los términos de uso.',
  'Sem conexão com a internet. Tente de novo.': 'Sin conexión a internet. Intentá de nuevo.', 'Algo deu errado. Tente de novo.': 'Algo salió mal. Intentá de nuevo.',
  'Muitas tentativas seguidas. Aguarde um minuto e tente de novo.': 'Demasiados intentos seguidos. Esperá un minuto e intentá de nuevo.',
  'Aponte para o QR Code da loja': 'Apuntá al código QR del comercio', 'Abrindo a câmera…': 'Abriendo la cámara…',
  'Enquadre o QR Code do cartaz.': 'Encuadrá el código QR del cartel.', 'Este QR Code não é de uma loja do Circuito.': 'Este código QR no es de un comercio del Circuito.',
  'Onde carimbar seu passaporte': 'Dónde sellar tu pasaporte', 'Carregando as lojas…': 'Cargando los comercios…',
  'As lojas participantes aparecem aqui assim que forem aprovadas.': 'Los comercios participantes aparecen acá cuando sean aprobados.',
  'Experiência:': 'Experiencia:', 'Como chegar': 'Cómo llegar', 'Visita e compra carimbadas': 'Visita y compra selladas', 'Visita carimbada': 'Visita sellada',
  'Endereço': 'Dirección', 'Endereço ainda não informado.': 'Dirección todavía no informada.', 'Horário': 'Horario', 'Contato': 'Contacto',
  'Experiência no Circuito': 'Experiencia en el Circuito', 'Ver no mapa': 'Ver en el mapa',
  'Parabéns!': '¡Felicitaciones!', 'Ver comprovante': 'Ver comprobante',
  'Mostre esta tela no balcão. A loja confirma seu carimbo com um clique.': 'Mostrá esta pantalla en el mostrador. El comercio confirma tu sello con un clic.',
  'siga a rota': 'seguí la ruta', 'Leia o QR de uma loja para começar': 'Leé el QR de un comercio para empezar',
  'Ler QR Code da loja': 'Leer el código QR del comercio', 'Ou digite o código da loja': 'O escribí el código del comercio', 'Pedir carimbo': 'Pedir sello',
  'Edição encerrada': 'Edición finalizada', 'Em breve, novas edições.': 'Pronto, nuevas ediciones.', 'Aguarde o sorteio: você concorre com 1 cupom.': 'Esperá el sorteo: participás con 1 cupón.',
  'Que pena, faltou 1 carimbo para você concorrer aos prêmios.': 'Qué lástima, te faltó 1 sello para participar por los premios.', 'Você não chegou a carimbar nesta edição.': 'No llegaste a sellar en esta edición.',
  'Você foi sorteado! Veja o comprovante e retire seus prêmios nas lojas.': '¡Saliste sorteado! Mirá el comprobante y retirá tus premios en los comercios.',
  'O sorteio já foi realizado e, desta vez, o seu cupom não foi sorteado. Obrigado por participar!': 'El sorteo ya se realizó y, esta vez, tu cupón no salió sorteado. ¡Gracias por participar!',
  'Cupom do sorteio': 'Cupón del sorteo', 'Concorrendo': 'Participando', 'Seus carimbos': 'Tus sellos', 'Nenhum carimbo ainda.': 'Todavía no tenés sellos.',
  'Como funciona': 'Cómo funciona', 'Cinco carimbos, um cupom': 'Cinco sellos, un cupón', 'Leia o QR da loja': 'Leé el QR del comercio',
  'Cada loja participante tem um cartaz com QR Code.': 'Cada comercio participante tiene un cartel con código QR.', 'A loja confirma': 'El comercio confirma',
  'Seu nome aparece no painel da loja, que confirma com um clique.': 'Tu nombre aparece en el panel del comercio, que confirma con un clic.',
  'Comprou, carimbo em dobro': 'Si comprás, sello doble', 'Visita vale 1 carimbo. Visita com compra vale 2.': 'La visita vale 1 sello. Visita con compra vale 2.',
  'Completou, está concorrendo': 'Completaste, ya participás',
  'Com 5 carimbos o cupom numerado sai na hora e vai para o sorteio da entidade da cidade.': 'Con 5 sellos el cupón numerado sale en el momento y entra en el sorteo de la entidad de la ciudad.',
  'Sorteio': 'Sorteo', 'Prêmios desta edição': 'Premios de esta edición', '1 item': '1 ítem', 'Brinde': 'Regalo',
  'Cada passaporte completo é um cupom no sorteio. Cada brinde ou vale-compras é retirado na loja que o ofereceu. Os vale-compras não se somam.': 'Cada pasaporte completo es un cupón en el sorteo. Cada regalo o vale de compra se retira en el comercio que lo ofreció. Los vales de compra no se suman.',
  'Regras': 'Reglas',
  'Cada loja carimba no máximo 2 vezes por pessoa na edição: 1 visita e 1 compra. Os carimbos só funcionam nos dias do Circuito. Carimbos que passam de 5 já contam para o passaporte seguinte.': 'Cada comercio sella como máximo 2 veces por persona en la edición: 1 visita y 1 compra. Los sellos solo funcionan en los días del Circuito. Los sellos que pasan de 5 cuentan para el pasaporte siguiente.',
  'Ver termo de uso': 'Ver términos de uso', 'Ver prêmios': 'Ver premios', 'Ver': 'Ver', 'O que só a loja física oferece': 'Lo que solo el comercio físico ofrece', 'Só na loja física': 'Solo en el comercio físico', 'Experiências do Circuito': 'Experiencias del Circuito',
  'O que as lojas preparam para quem visita nos dias do Circuito.': 'Lo que los comercios preparan para quienes los visitan en los días del Circuito.', 'Falta 1 carimbo para concorrer aos prêmios': 'Te falta 1 sello para participar por los premios', 'Junte 5 carimbos e concorra aos prêmios': 'Juntá 5 sellos y participá por los premios', 'Meus dados': 'Mis datos', 'Nome': 'Nombre', 'País': 'País', 'Cadastro feito em': 'Registro realizado el', 'Termo de uso aceito': 'Términos de uso aceptados',
  'Novidades e ofertas no WhatsApp': 'Novedades y ofertas por WhatsApp', 'Autorizado': 'Autorizado', 'Não autorizado': 'No autorizado', 'Nesta edição': 'En esta edición', 'Não informado': 'No informado',
  'Para corrigir ou apagar os seus dados, fale com a organização do Circuito. O seu nome só aparece para a loja no momento do carimbo e, se você for sorteado, no resultado do sorteio.': 'Para corregir o borrar tus datos, hablá con la organización del Circuito. Tu nombre solo aparece para el comercio en el momento del sello y, si salís sorteado, en el resultado del sorteo.', 'Digite o código que aparece no cartaz da loja.': 'Escribí el código que aparece en el cartel del comercio.',
  'Comprovante de premiação': 'Comprobante de premio', 'Prêmio': 'Premio', 'Cupom sorteado': 'Cupón sorteado', 'Ganhador': 'Ganador', 'Sorteado em': 'Sorteado el',
  'Itens': 'Ítems', 'Retirar na loja': 'Retirar en el comercio', 'A retirar': 'Para retirar', 'Lojas onde o ganhador comprou no Circuito': 'Comercios donde el ganador compró en el Circuito',
  'Nenhuma compra carimbada, só visitas.': 'Ninguna compra sellada, solo visitas.', 'Imprimir ou salvar em PDF': 'Imprimir o guardar en PDF',
  'Cada brinde ou vale-compras é retirado na loja que o ofereceu. Os vale-compras não se somam.': 'Cada regalo o vale de compra se retira en el comercio que lo ofreció. Los vales de compra no se suman.'
};
var ES_RX = [
  [/^cerca de ([\d,]+) (m|km)$/, 'a unos $1 $2'], [/^Próxima parada: veja 1 loja$/, 'Próxima parada: mirá 1 comercio'], [/^Próxima parada: veja (\d+) lojas$/, 'Próxima parada: mirá $1 comercios'],
  [/^Natal (\d{4})$/, 'Navidad $1'], [/^Versão (.+)$/, 'Versión $1'],
  [/^Pedido enviado para (.+)\. Aguarde a confirmação da loja\.$/, 'Pedido enviado a $1. Esperá la confirmación del comercio.'],
  [/^Aguarde (\d+) segundos para pedir carimbo em outra loja\.$/, 'Esperá $1 segundos para pedir el sello en otro comercio.'],
  [/^Aguardando (.+)$/, 'Esperando a $1'], [/^Passaporte nº (\d+)$/, 'Pasaporte n.º $1'], [/^Faltam (\d+) para o cupom$/, 'Faltan $1 para el cupón'],
  [/^Aguarde o sorteio: você concorre com (\d+) cupons\.$/, 'Esperá el sorteo: participás con $1 cupones.'], [/^Que pena, faltaram (\d+) carimbos para você concorrer aos prêmios\.$/, 'Qué lástima, te faltaron $1 sellos para participar por los premios.'],
  [/^Carimbos liberados em (\S+), das (\S+) às (\S+)$/, 'Sellos habilitados el $1, de $2 a $3'], [/^Carimbos liberados de (\S+) a (\S+), das (\S+) às (\S+)$/, 'Sellos habilitados del $1 al $2, de $3 a $4'],
  [/^Carimbos liberados em (.+)$/, 'Sellos habilitados el $1'], [/^Carimbos liberados de (\S+) a (\S+)$/, 'Sellos habilitados del $1 al $2'],
  [/^(\d+) carimbos · (\d+) cupons$/, '$1 sellos · $2 cupones'], [/^Autorizado · /, 'Autorizado · '],
  [/^Sair de (.+)$/, 'Salir de $1'], [/^Você ganhou o (\d+)º prêmio$/, 'Ganaste el $1º premio'], [/^(\d+)º prêmio$/, '$1º premio'],
  [/(\d+) vale-compras · cupom nº/, '$1 vales de compra · cupón n.º'], [/^(\d+) itens$/, '$1 ítems'],
  [/^Vale-compras de /, 'Vale de compra de '], [/^Brinde · /, 'Regalo · '], [/^Oferecido por /, 'Ofrecido por '],
  [/^Faltam (\d+) carimbos para concorrer a (.+) em prêmios$/, 'Te faltan $1 sellos para participar por $2 en premios'], [/^Falta 1 carimbo para concorrer a (.+) em prêmios$/, 'Te falta 1 sello para participar por $1 en premios'],
  [/^Faltam (\d+) carimbos para concorrer aos prêmios$/, 'Te faltan $1 sellos para participar por los premios'], [/^Junte (\d+) carimbos e concorra a (.+) em prêmios$/, 'Juntá $1 sellos y participá por $2 en premios'], [/^Junte (\d+) carimbos e concorra aos prêmios$/, 'Juntá $1 sellos y participá por los premios'],
  [/^(Três|Quatro|Seis|Sete|Oito|Nove|Dez) carimbos, um cupom$/, function (m, w) { return { 'Três': 'Tres', 'Quatro': 'Cuatro', 'Seis': 'Seis', 'Sete': 'Siete', 'Oito': 'Ocho', 'Nove': 'Nueve', 'Dez': 'Diez' }[w] + ' sellos, un cupón'; }],
  [/^Com (\d+) carimbos o cupom numerado sai na hora e vai para o sorteio da entidade da cidade\.$/, 'Con $1 sellos el cupón numerado sale en el momento y entra en el sorteo de la entidad de la ciudad.'],
  [/^Cada loja carimba no máximo 2 vezes por pessoa (na edição|por dia): 1 visita e 1 compra\. Os carimbos só funcionam nos dias do Circuito\. Carimbos que passam de (\d+) já contam para o passaporte seguinte\.$/, function (m, p, n) { return 'Cada comercio sella como máximo 2 veces por persona ' + (p === 'por dia' ? 'por día' : 'en la edición') + ': 1 visita y 1 compra. Los sellos solo funcionan en los días del Circuito. Los sellos que pasan de ' + n + ' cuentan para el pasaporte siguiente.'; }],
  [/^Cada loja carimba 1 vez por pessoa (na edição|por dia), na compra\. Os carimbos só funcionam nos dias do Circuito\. Carimbos que passam de (\d+) já contam para o passaporte seguinte\.$/, function (m, p, n) { return 'Cada comercio sella 1 vez por persona ' + (p === 'por dia' ? 'por día' : 'en la edición') + ', con la compra. Los sellos solo funcionan en los días del Circuito. Los sellos que pasan de ' + n + ' cuentan para el pasaporte siguiente.'; }],
  [/^(?:Concorra a )?(R\$\s?[\d.,]+) em vale[-\u2011]compras$/, function (m, v) { return (m.indexOf('Concorra') === 0 ? 'Participá por ' : '') + v + ' en vales de compra'; }], [/^(?:Concorra a )?(\d+) brindes? no sorteio$/, function (m, n) { return (m.indexOf('Concorra') === 0 ? 'Participá por ' : '') + n + (n === '1' ? ' regalo en el sorteo' : ' regalos en el sorteo'); }],
  [/^(\d+) experiências? nas lojas$/, function (m, n) { return n + (n === '1' ? ' experiencia en los comercios' : ' experiencias en los comercios'); }],
  [/(\d+) brindes?\b/, function (m, n) { return n + (n === '1' ? ' regalo' : ' regalos'); }], [/(\d+) lojas?$/, function (m, n) { return n + (n === '1' ? ' comercio' : ' comercios'); }],
  [/^Passaporte com (\d+) de (\d+) carimbos$/, 'Pasaporte con $1 de $2 sellos'], [/^Entregue em (.+)$/, 'Entregado el $1'],
  [/(\d+) lojas participantes\./, '$1 comercios participantes.'], [/1 loja participante\./, '1 comercio participante.'], [/(\d+) ainda sem ponto no mapa\./, '$1 todavía sin ubicación en el mapa.'],
  [/(\d+) de (\d+) itens entregues\. /, '$1 de $2 ítems entregados. '],
  [/Apresente este comprovante em cada loja para retirar o seu brinde ou vale-compras; a loja registra a entrega no painel dela\. /, 'Presentá este comprobante en cada comercio para retirar tu regalo o vale de compra; el comercio registra la entrega en su panel. '],
  [/ às (\d\d:\d\d)/, ' a las $1'],
  [/Este navegador não permite abrir a câmera aqui\. /, 'Este navegador no permite abrir la cámara acá. '], [/O leitor não carregou neste aparelho\. /, 'El lector no cargó en este dispositivo. '],
  [/A câmera está bloqueada para este site\. Libere a câmera nas permissões do navegador e tente de novo\. /, 'La cámara está bloqueada para este sitio. Habilitala en los permisos del navegador e intentá de nuevo. '],
  [/Não foi possível abrir a câmera\. /, 'No se pudo abrir la cámara. '],
  [/Você também pode usar o aplicativo de câmera do celular ou digitar o código da loja\./, 'También podés usar la app de cámara del celular o escribir el código del comercio.']
];
/* ---------- espanhol da vitrine de ofertas ----------
   Mesma regra do passaporte: traduz os textos do site; o que a loja escreveu (produto, descrição, endereço, horário) fica como está.
   A mensagem pronta do WhatsApp continua em português, porque quem lê é o lojista. */
var ES_VIT = {
  'Vitrine de ofertas': 'Vidriera de ofertas', 'Buscar oferta': 'Buscar oferta', 'Buscar': 'Buscar', 'ofertas': 'ofertas', 'oferta': 'oferta', 'lojas': 'comercios', 'loja': 'comercio',
  'Todas': 'Todas', 'Por loja': 'Por comercio', 'Favoritas': 'Favoritas', 'Serviços': 'Servicios', 'Abertas agora': 'Abiertos ahora', 'Faz entrega': 'Hace envíos', 'Minhas reservas': 'Mis reservas', 'Ver': 'Ver', 'Filtros': 'Filtros',
  'Todas as ofertas': 'Todas las ofertas', 'Ordenar': 'Ordenar', 'Uma de cada loja': 'Una de cada comercio', 'Maior desconto': 'Mayor descuento', 'Menor preço': 'Menor precio', 'Mais recentes': 'Más recientes',
  'Termina primeiro': 'Termina primero', 'Mais relevantes': 'Más relevantes', 'De': 'De', 'antes': 'antes', 'Aberta agora': 'Abierto ahora', 'Fechada agora': 'Cerrado ahora',
  'Oferta de verdade': 'Oferta de verdad', 'Toda oferta mostra o preço anterior praticado pela loja.': 'Toda oferta muestra el precio anterior del comercio.',
  'Ordem das ofertas': 'Orden de las ofertas', 'Uma oferta de cada loja por vez. A ordem das lojas é sorteada a cada visita, e nenhuma loja paga para aparecer na frente.': 'Una oferta de cada comercio por vez. El orden de los comercios se sortea en cada visita, y ningún comercio paga para aparecer primero.',
  'Achou algo errado?': '¿Encontraste algo mal?', 'Abra a oferta e toque em "Avisar sobre esta oferta". A organização confere e, se for o caso, retira a oferta.': 'Abrí la oferta y tocá "¿Precio distinto en el comercio? Avisá acá". La organización revisa y, si corresponde, retira la oferta.',
  'Onde ficam as lojas': 'Dónde están los comercios', 'Ver no mapa as lojas com oferta': 'Ver en el mapa los comercios con oferta', 'Conheça o Circuito do Comércio': 'Conocé el Circuito do Comércio',
  'Ofertas reais das lojas da cidade, com o preço anterior informado. Veja se a loja está aberta, chame no WhatsApp ou trace a rota.': 'Ofertas reales de los comercios de la ciudad, con el precio anterior informado. Mirá si el comercio está abierto, escribile por WhatsApp o trazá la ruta.',
  'Uma cidade inteira em liquidação.': 'Una ciudad entera en liquidación.', 'Preços baixos de verdade, com o preço anterior informado. Encontre a oferta, veja a loja e chame no WhatsApp.': 'Precios bajos de verdad, con el precio anterior informado. Encontrá la oferta, mirá el comercio y escribile por WhatsApp.',
  'Vem aí:': 'Se viene:', 'relâmpago agora': 'relámpago ahora', 'Ofertas-relâmpago': 'Ofertas relámpago', 'Valem por poucas horas ou até acabar o estoque.': 'Valen por pocas horas o hasta agotar stock.',
  'Termina em': 'Termina en', 'Última unidade': 'Última unidad', 'Destaque da loja': 'Destacada del comercio', 'Serviço': 'Servicio', 'Sob orçamento': 'A presupuestar', 'a partir de': 'desde',
  'Guardar nas favoritas': 'Guardar en favoritas', 'Tirar das favoritas': 'Quitar de favoritas', 'Compartilhar': 'Compartir', 'Compre com segurança.': 'Comprá con seguridad.',
  'Pague só na loja. O Circuito do Comércio não recebe pagamentos nem pede Pix adiantado.': 'Pagá solo en el comercio. El Circuito do Comércio no recibe pagos ni pide Pix por adelantado.',
  'Preço diferente na loja? Avise aqui': '¿Precio distinto en el comercio? Avisá acá', 'Ligar para a loja': 'Llamar al comercio', 'Chamar no WhatsApp': 'Escribir por WhatsApp', 'Como chegar à loja': 'Cómo llegar al comercio',
  'Diga na loja que você viu esta oferta no Circuito do Comércio.': 'Decí en el comercio que viste esta oferta en el Circuito do Comércio.',
  'Vale para quem ligar para a loja por aqui. Toque para ligar.': 'Vale para quien llame al comercio desde acá. Tocá para llamar.',
  'Vale para quem chamar a loja por aqui. Toque para chamar no WhatsApp.': 'Vale para quien le escriba al comercio desde acá. Tocá para escribir por WhatsApp.',
  'Você economiza': 'Ahorrás', 'Só dentro da cidade: não vale para o interior nem para a Argentina.': 'Solo dentro de la ciudad: no vale para el interior ni para Argentina.',
  'Disponível': 'Disponible', 'Válida': 'Válida', 'Pagamento': 'Pago', 'No Pix': 'Con Pix', 'Enquanto durar': 'Hasta agotar stock', 'Ver mais': 'Ver más', 'Ver mais ofertas': 'Ver más ofertas',
  'O que está errado?': '¿Qué está mal?', 'Ex.: o preço anterior não confere, a oferta já acabou…': 'Ej.: el precio anterior no coincide, la oferta ya se terminó…', 'Enviar aviso': 'Enviar aviso',
  'Conte em poucas palavras o que está errado.': 'Contá en pocas palabras qué está mal.', 'Obrigado. A organização vai conferir.': 'Gracias. La organización lo va a revisar.',
  'Link copiado. É só colar no WhatsApp.': 'Enlace copiado. Solo pegalo en WhatsApp.', 'Copie o link da oferta:': 'Copiá el enlace de la oferta:', 'Guardada nas favoritas.': 'Guardada en favoritas.', 'Tirada das favoritas.': 'Quitada de favoritas.',
  'Mostrar só lojas abertas agora': 'Mostrar solo comercios abiertos ahora', 'Mostrar só lojas que fazem entrega': 'Mostrar solo comercios que hacen envíos', 'Limpar filtros': 'Limpiar filtros', 'Ver ofertas': 'Ver ofertas', 'Ver as ofertas': 'Ver las ofertas',
  'Lojas com ofertas': 'Comercios con ofertas', 'Suas favoritas': 'Tus favoritas', 'Toque no coração de uma oferta para guardar aqui. Fica salvo só neste celular.': 'Tocá el corazón de una oferta para guardarla acá. Queda guardada solo en este celular.',
  'Limpar filtros e ver ofertas': 'Limpiar filtros y ver ofertas', 'Limpar busca e ver todas as ofertas': 'Limpiar búsqueda y ver todas las ofertas', 'Ofertas com maior desconto': 'Ofertas con mayor descuento',
  'Confira a escrita, tente uma palavra só ou escolha uma categoria:': 'Revisá cómo está escrito, probá con una sola palabra o elegí una categoría:', 'Nenhuma oferta encontrada': 'No se encontró ninguna oferta',
  'Nenhuma loja destas ofertas está aberta agora.': 'Ningún comercio de estas ofertas está abierto ahora.', 'Nenhuma loja aberta agora.': 'Ningún comercio abierto ahora.', 'Nenhuma loja com oferta no ar ainda.': 'Todavía no hay comercios con ofertas publicadas.',
  'Voltar para as lojas': 'Volver a los comercios', 'Carregando o mapa…': 'Cargando el mapa…', 'O mapa não carregou. Confira a internet e': 'El mapa no cargó. Revisá tu internet e', 'tente de novo': 'intentá de nuevo',
  'Não foi possível carregar as ofertas': 'No se pudieron cargar las ofertas', 'Ir para o Circuito do Comércio': 'Ir al Circuito do Comércio',
  'A vitrine de ofertas das lojas da cidade está em preparação. Em breve, ofertas reais com o preço anterior informado, a loja no mapa e o WhatsApp a um toque.': 'La vidriera de ofertas de los comercios de la ciudad está en preparación. Muy pronto, ofertas reales con el precio anterior informado, el comercio en el mapa y el WhatsApp a un toque.',
  'Aguardando a loja': 'Esperando al comercio', 'Confirmada': 'Confirmada', 'Cancelada': 'Cancelada', 'A loja não tem': 'El comercio no tiene', 'Não retirada': 'No retirada', 'Retirada': 'Retirada', 'Vencida': 'Vencida',
  'Sua vantagem:': 'Tu ventaja:', 'WhatsApp da loja': 'WhatsApp del comercio', 'Cancelar reserva': 'Cancelar reserva', 'Cancelar mesmo? Toque de novo': '¿Cancelar igual? Tocá de nuevo', 'Reserva cancelada.': 'Reserva cancelada.',
  'Diga o número da reserva no balcão. O pagamento é na loja.': 'Decí el número de la reserva en el mostrador. El pago es en el comercio.', 'Recado da loja:': 'Mensaje del comercio:',
  'O prazo passou. Se ainda quiser o produto, fale com a loja.': 'El plazo venció. Si todavía querés el producto, hablá con el comercio.', 'Você não tem reservas neste aparelho.': 'No tenés reservas en este dispositivo.'
};
Object.keys(ES_VIT).forEach(function (k) { if (!Object.prototype.hasOwnProperty.call(ES, k)) ES[k] = ES_VIT[k]; });
/* Segmentos: palavras comuns ("Brinquedos", "Livros", "Presentes") que também podem ser o NOME de uma loja ou de um produto.
   Por isso só são traduzidas onde o site mostra um segmento: no chip do filtro, na etiqueta da oferta e no botão Filtros. */
var ES_SEG = {
  'Moda e calçados': 'Moda y calzado', 'Moda íntima e praia': 'Ropa interior y playa', 'Bolsas e acessórios': 'Carteras y accesorios', 'Joias, relógios e óculos': 'Joyas, relojes y anteojos', 'Bebês e infantil': 'Bebés y niños',
  'Brinquedos': 'Juguetes', 'Papelaria': 'Librería y papelería', 'Livros': 'Libros', 'Casa e decoração': 'Casa y decoración', 'Cama, mesa e banho': 'Blanquería', 'Utilidades domésticas': 'Bazar', 'Presentes': 'Regalos',
  'Móveis e colchões': 'Muebles y colchones', 'Eletrodomésticos': 'Electrodomésticos', 'Eletrônicos e celulares': 'Electrónica y celulares', 'Informática e games': 'Informática y videojuegos', 'Perfumaria e cosméticos': 'Perfumería y cosméticos',
  'Beleza e serviços': 'Belleza y servicios', 'Saúde e bem-estar': 'Salud y bienestar', 'Esporte e fitness': 'Deportes y fitness', 'Bicicletas, camping e pesca': 'Bicicletas, camping y pesca', 'Pet': 'Mascotas', 'Jardim e flores': 'Jardín y flores',
  'Ferramentas e construção': 'Herramientas y construcción', 'Automotivo': 'Automotor', 'Alimentos e bebidas': 'Alimentos y bebidas', 'Doces e chocolates': 'Dulces y chocolates', 'Gastronomia': 'Gastronomía', 'Festas': 'Fiestas',
  'Artesanato e regionais': 'Artesanías y regionales', 'Instrumentos musicais': 'Instrumentos musicales', 'Outros': 'Otros'
};
/* vantagens da loja (lista fixa do banco), em minúsculas como aparecem depois dos dois-pontos */
var ES_VANT = { 'brinde na retirada': 'regalo al retirar', 'embrulho para presente': 'envoltorio para regalo', 'entrega grátis na cidade': 'envío gratis en la ciudad', 'parcelamento sem juros': 'cuotas sin interés', 'ajuste ou montagem grátis': 'ajuste o armado gratis', 'troca facilitada': 'cambio fácil' };
var ES_VROT = { 'Chame e ganhe': 'Escribí y ganá', 'Ligue e ganhe': 'Llamá y ganá', 'Vantagem': 'Ventaja' };
var ES_DIA = { hoje: 'hoy', dom: 'dom', seg: 'lun', ter: 'mar', qua: 'mié', qui: 'jue', sex: 'vie', 'sáb': 'sáb' };
function esPal(s) { return Object.prototype.hasOwnProperty.call(ES_SEG, s) ? ES_SEG[s] : Object.prototype.hasOwnProperty.call(ES, s) ? ES[s] : s; }
function trTexto(n) {      /* um nó de texto: segmento só no lugar de segmento; o resto pelo dicionário */
  var s = n.nodeValue, pe = n.parentNode, k = s.trim();
  if (k && pe && pe.matches && pe.matches('.ofseg,[data-seg],.vazia > span') && Object.prototype.hasOwnProperty.call(ES_SEG, k)) return s.replace(k, ES_SEG[k]);
  if (pe && pe.matches && pe.matches('.ofgr > span') && (k === 'Tamanhos' || k === 'Cores')) return s.replace(k, k === 'Cores' ? 'Colores' : 'Talles');      /* rótulos da grade da oferta */
  return tr(s);
}
function esVant(s) { return Object.prototype.hasOwnProperty.call(ES_VANT, s) ? ES_VANT[s] : s; }
function esQuando(q) { return q === 'hoje' ? 'hoy' : q === 'amanhã' ? 'mañana' : 'el ' + q; }
var ES_RXV = MODE !== 'liquida' ? [] : [      /* só na vitrine: frases montadas com números, datas e nomes; valem para o texto inteiro, sem os espaços das pontas */
  [/^(Chame e ganhe|Ligue e ganhe|Vantagem): (.+)$/, function (m, a, b) { return ES_VROT[a] + ': ' + esVant(b); }],
  [/^(brinde na retirada|embrulho para presente|entrega grátis na cidade|parcelamento sem juros|ajuste ou montagem grátis|troca facilitada)$/, function (m) { return esVant(m); }],
  [/^Filtros · (.+)$/, function (m, a) { return 'Filtros · ' + esPal(a); }], [/^Por loja \((\d+)\)$/, 'Por comercio ($1)'], [/^Favoritas \((\d+)\)$/, 'Favoritas ($1)'],
  [/^Abre (hoje|dom|seg|ter|qua|qui|sex|sáb) (\d+h\d*)$/, function (m, d, h) { return 'Abre ' + ES_DIA[d] + ' ' + h; }],
  [/^Últimas (\d+) unidades$/, 'Últimas $1 unidades'], [/^1 unidade$/, '1 unidad'], [/^(\d+) unidades$/, '$1 unidades'], [/^-(\d+)% no Pix$/, '-$1% con Pix'], [/^(\d+)% de desconto a mais \((.+)\)$/, '$1% de descuento extra ($2)'],
  [/^Este preço até (hoje|amanhã|\d\d\/\d\d) às (\S+)$/, function (m, q, h) { return 'Este precio hasta ' + esQuando(q) + ' a las ' + h; }],
  [/^(R\$\s?[\d.,]+) até (hoje|amanhã|\d\d\/\d\d) às (\S+)$/, function (m, p, q, h) { return p + ' hasta ' + esQuando(q) + ' a las ' + h; }],
  [/^Depois do relâmpago, o preço normal da oferta vale até (.+)$/, 'Después del relámpago, el precio normal de la oferta vale hasta el $1'],
  [/^De (\d\d\/\d\d) a (\d\d\/\d\d) ou até acabar$/, 'Del $1 al $2 o hasta agotar stock'], [/ · (\d\d\/\d\d) a (\d\d\/\d\d)$/, ' · del $1 al $2'],
  [/^Ver mais (\d+) (oferta|ofertas) desta loja$/, function (m, n) { return n === '1' ? 'Ver 1 oferta más de este comercio' : 'Ver ' + n + ' ofertas más de este comercio'; }],
  [/^Até (\d\d\/\d\d\/\d{4}) ou enquanto durar$/, 'Hasta el $1 o hasta agotar stock'], [/^Até (\d\d\/\d\d\/\d{4})$/, 'Hasta el $1'], [/ · até (\d\d\/\d\d)$/, ' · hasta el $1'], [/^até -(\d+)%$/, 'hasta -$1%'],
  [/^(\d+) (oferta|ofertas)( · (\d+) (serviço|serviços))?( · a partir de (.+))?$/, function (m, n, o, _s, ns, _p, _a, pr) { return n + ' ' + o + (ns ? ' · ' + ns + (ns === '1' ? ' servicio' : ' servicios') : '') + (pr ? ' · desde ' + pr : ''); }],
  [/^(oferta|ofertas) · (\d+) (serviço|serviços)( · a partir de (.+))?$/, function (m, o, ns, _p, _a, pr) { return o + ' · ' + ns + (ns === '1' ? ' servicio' : ' servicios') + (pr ? ' · desde ' + pr : ''); }],
  [/^(oferta|ofertas) · a partir de (.+)$/, '$1 · desde $2'], [/^(\d+) (serviço|serviços)( · a partir de (.+))?$/, function (m, n, _p, _a, pr) { return n + (n === '1' ? ' servicio' : ' servicios') + (pr ? ' · desde ' + pr : ''); }],
  [/^Ofertas do comércio de (.+)\.$/, 'Ofertas del comercio de $1.'], [/ · Ofertas do comércio$/, ' · Ofertas del comercio'], [/^, de (\S+) a (\S+)\.$/, ', del $1 al $2.'], [/^Ofertas de (.+)$/, 'Ofertas de $1'],
  [/^Buscar: (.+)$/, 'Buscar: $1'], [/^Resultado para "(.*)"$/, 'Resultado para "$1"'], [/^Não encontramos nada para "(.*)"( com os filtros escolhidos)?\.$/, function (m, q, f) { return 'No encontramos nada para "' + q + '"' + (f ? ' con los filtros elegidos' : '') + '.'; }],
  [/^Não achamos ofertas com todas as palavras de "(.*)"\. Estas têm parte delas\.$/, 'No encontramos ofertas con todas las palabras de "$1". Estas tienen algunas.'],
  [/^Buscamos em todas as categorias\. O filtro "(.*)" foi desligado\.$/, function (m, a) { return 'Buscamos en todas las categorías. Se desactivó el filtro "' + esPal(a) + '".'; }],
  [/^Nenhuma oferta de loja que faz entrega(.*)$/, 'Ninguna oferta de comercio que hace envíos$1'], [/^Ver todas as (\d+) ofertas-relâmpago$/, 'Ver las $1 ofertas relámpago'],
  [/^Guardar (.+) nas favoritas$/, 'Guardar $1 en favoritas'], [/^Tirar (.+) das favoritas$/, 'Quitar $1 de favoritas'], [/^Fotos da oferta: (.+)$/, 'Fotos de la oferta: $1'], [/^Ver foto (\d+)$/, 'Ver foto $1'],
  [/^A loja responde até (\S+) às (\S+)\.$/, 'El comercio responde hasta el $1 a las $2.'], [/^Retire até (\S+) às (\S+)\.$/, 'Retirá hasta el $1 a las $2.'], [/ · reserva nº$/, ' · reserva n.º']
];
function tr(s) {
  if (LANG !== 'es' || !s) return s;
  var k = s.trim(); if (!k) return s;
  if (Object.prototype.hasOwnProperty.call(ES, k)) return s.replace(k, ES[k]);
  for (var i = 0; i < ES_RXV.length; i++) { var kv = k.replace(ES_RXV[i][0], ES_RXV[i][1]); if (kv !== k) return s.replace(k, function () { return kv; }); }
  var o = s; ES_RX.forEach(function (r) { o = o.replace(r[0], r[1]); }); return o;
}
function trNode(root) {
  if (LANG !== 'es' || !root) return;
  if (root.nodeType === 3) { var v0 = trTexto(root); if (v0 !== root.nodeValue) root.nodeValue = v0; return; }
  if (root.nodeType !== 1) return;
  var w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT), n = root;
  do {
    if (n.nodeType === 3) {
      if (n.parentNode && /^(SCRIPT|STYLE|TEXTAREA)$/.test(n.parentNode.nodeName)) continue;
      var v = trTexto(n); if (v !== n.nodeValue) n.nodeValue = v;
    } else ['placeholder', 'aria-label', 'title'].forEach(function (a) { var x = n.getAttribute(a); if (x) { var y = tr(x); if (y !== x) n.setAttribute(a, y); } });
  } while ((n = w.nextNode()));
}
var BANDEIRA = {
  ar: '<svg viewBox="0 0 30 20" width="30" height="20" aria-hidden="true"><rect width="30" height="20" fill="#74acdf"/><rect y="6.67" width="30" height="6.67" fill="#fff"/><circle cx="15" cy="10" r="2.2" fill="#f6b40e" stroke="#85340a" stroke-width=".4"/></svg>',
  br: '<svg viewBox="0 0 30 20" width="30" height="20" aria-hidden="true"><rect width="30" height="20" fill="#009b3a"/><path d="M15 2.5 27 10 15 17.5 3 10z" fill="#fedf00"/><circle cx="15" cy="10" r="4.2" fill="#002776"/></svg>'
};

/* ---------- moldura ---------- */
var TITLES = { cliente: 'Passaporte do cliente', loja: 'Painel da loja', entidade: 'Painel da entidade', adm: 'Administração', liquida: 'Vitrine de ofertas' };
$('app').innerHTML =
  '<header class="top"><div class="wrap"><div class="brand">' +
  '<svg viewBox="0 -4 126 60" aria-hidden="true" fill="none" stroke-width="5" stroke-linecap="round"><path d="M40 16A18 18 0 1 0 42 34" stroke="#1d2a44"/><path d="M52 34A18 18 0 1 0 50 18" stroke="#f0532d"/><path d="M82 40h10l6-6h14" stroke="#f7a823"/><path d="M96 4a9 9 0 0 0-9 9c0 7 9 15 9 15s9-8 9-15a9 9 0 0 0-9-9z" fill="#f0532d" stroke="none"/><circle cx="96" cy="13" r="3.5" fill="#fff" stroke="none"/><g fill="#fff" stroke-width="3.5"><circle cx="32" cy="9" r="4.5" stroke="#f0532d"/><circle cx="14" cy="42" r="4.5" stroke="#1d2a44"/><circle cx="50" cy="26" r="4.5" stroke="#f7a823"/><circle cx="80" cy="40" r="4.5" stroke="#f0532d"/><circle cx="114" cy="34" r="4.5" stroke="#f7a823"/></g></svg>' +
  '<div><b>CIRCUITO <i>DO COMÉRCIO</i><sup class="tm">™</sup></b><span>' + (MODE === 'liquida' ? esc(CIDX.nome) + ' · Ofertas do comércio' : esc(CIDX.nome)) + '</span></div></div><span class="pill pine">' + TITLES[MODE] + '</span>' + (MODE === 'cliente' || MODE === 'liquida' ? '<button class="lang" type="button" id="lang" lang="' + (LANG === 'es' ? 'pt-BR' : 'es') + '">' + (LANG === 'es' ? BANDEIRA.br + '<span>Português</span>' : BANDEIRA.ar + '<span>Español</span>') + '</button>' : '') + '</div></header>' +
  '<main class="wrap">' + (MODE === 'cliente' ? '<div class="seg abas" id="abas"><button type="button" data-aba="pass" aria-pressed="true">Meu passaporte</button><button type="button" data-aba="lojas" aria-pressed="false">Lojas participantes</button></div>' : '') + '<div id="view"><p class="spin">Carregando…</p></div></main>' +
  '<div class="sheet-bg" id="sheetBg"><div class="sheet" role="dialog" aria-modal="true" id="sheet"></div></div><div class="toast" id="toast" role="status"></div>';
var view = $('view');
if (MODE === 'cliente' || MODE === 'liquida') {
  $('lang').onclick = function () { try { localStorage.setItem('cc-lang', LANG === 'es' ? 'pt' : 'es'); } catch (e) {} location.reload(); };
  if (LANG === 'es') {
    document.documentElement.lang = 'es';
    trNode(document.body);
    new MutationObserver(function (ms) { ms.forEach(function (m) { if (m.type === 'childList') Array.prototype.forEach.call(m.addedNodes, trNode); else trNode(m.target); }); })
      .observe(document.body, { childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ['placeholder', 'aria-label', 'title'] });
  }
}
if (CID_RX.length) {   /* fora de São Borja: troca na tela as frases que citam a cidade e as entidades */
  cidNode(document.body);
  new MutationObserver(function (ms) { ms.forEach(function (m) { if (m.type === 'childList') Array.prototype.forEach.call(m.addedNodes, cidNode); else cidNode(m.target); }); })
    .observe(document.body, { childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ['placeholder', 'aria-label', 'title'] });
}

var toastT;
function toast(msg, kind) { var t = $('toast'); t.textContent = msg; t.className = 'toast on ' + (kind || ''); clearTimeout(toastT); toastT = setTimeout(function () { t.className = 'toast'; }, 4200); }
var scan = { stream: null, raf: 0 };
function pararScan() { if (scan.raf) cancelAnimationFrame(scan.raf); scan.raf = 0; if (scan.stream) { scan.stream.getTracks().forEach(function (t) { t.stop(); }); scan.stream = null; } }
/* ---------- o site como aplicativo ----------
   O site pode ficar na tela inicial do celular (ícone, tela cheia). No Android o navegador oferece "Instalar";
   no iPhone é pelo Compartilhar do Safari. O convite aparece só para quem já entrou e some depois de instalado. */
var appEvento = null;
window.addEventListener('beforeinstallprompt', function (e) { e.preventDefault(); appEvento = e; var b = document.getElementById('appBtn'); if (b) b.textContent = 'Instalar'; });
window.addEventListener('appinstalled', function () { appEvento = null; appSome(); });
function appInstalado() { try { return (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches) || window.navigator.standalone === true; } catch (e) { return false; } }
function appDispensado() { try { return localStorage.getItem('cc-app-nao') === '1'; } catch (e) { return false; } }
function appSome() { var c = document.getElementById('appConv'); if (c && c.parentNode) c.parentNode.removeChild(c); }
function appConviteHtml() {
  if (appInstalado() || appDispensado()) return '';
  return '<div class="appconv" id="appConv"><svg viewBox="0 0 64 64" width="44" height="44" aria-hidden="true"><rect width="64" height="64" rx="14" fill="#1d2a44"/><path d="M32 11a15.5 15.5 0 0 0-15.5 15.5C16.5 38.5 32 53 32 53s15.5-14.5 15.5-26.5A15.5 15.5 0 0 0 32 11z" fill="#f0532d"/><circle cx="32" cy="26.5" r="6.5" fill="#fff"/><circle cx="32" cy="26.5" r="2.6" fill="#f7a823"/></svg>' +
    '<div><b>Deixe o Circuito na tela inicial</b><span>' + (MODE === 'loja' ? 'Abre direto no painel da loja, sem procurar a aba.' : 'Abre direto no seu passaporte, sem procurar a aba.') + '</span></div>' +
    '<div class="appbt"><button class="btn sm" type="button" id="appBtn">' + (appEvento ? 'Instalar' : 'Adicionar') + '</button><button class="link" type="button" id="appNao">Agora não</button></div></div>';
}
function appConviteLiga() {
  var b = document.getElementById('appBtn'); if (!b) return;
  b.onclick = function () {
    if (appEvento) { var e = appEvento; appEvento = null; try { e.prompt(); if (e.userChoice) e.userChoice.then(function (r) { if (r && r.outcome === 'accepted') appSome(); }); } catch (x) { appComo(); } return; }
    appComo();
  };
  document.getElementById('appNao').onclick = function () { try { localStorage.setItem('cc-app-nao', '1'); } catch (e) {} appSome(); };
}
function appComo() {
  var ua = navigator.userAgent || '', ios = /iphone|ipad|ipod/i.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1);
  var passos = ios
    ? ['No Safari, toque no botão Compartilhar (o quadrado com a seta para cima).', 'Role a lista e toque em "Adicionar à Tela de Início".', 'Toque em "Adicionar".']
    : ['Toque nos três pontinhos do navegador, no canto da tela.', 'Toque em "Adicionar à tela inicial" ou "Instalar aplicativo".', 'Confirme em "Adicionar" ou "Instalar".'];
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Adicionar à tela inicial</h2><p class="muted">O Circuito vira um ícone no seu celular, como um aplicativo. Não precisa baixar nada.</p>' +
    '<ol class="steps">' + passos.map(function (t) { return '<li><div><b>' + t + '</b></div></li>'; }).join('') + '</ol>' +
    '<p class="muted">' + (MODE === 'loja' ? 'Na primeira vez que abrir pelo ícone, entre com o CNPJ e a senha da loja. Depois ele já abre no painel.' : 'Na primeira vez que abrir pelo ícone, entre com seu WhatsApp e sua senha. Depois ele já abre no seu passaporte.') + '</p>' +
    '<button class="btn" type="button" id="appOk">Entendi</button>';
  $('shX').onclick = closeSheet; $('appOk').onclick = closeSheet; $('sheetBg').classList.add('on');
}
function closeSheet() {
  pararScan(); $('sheetBg').classList.remove('on');
  if (MODE === 'liquida' && ui.ofAberta) {
    ui.ofAberta = null;
    try { if (history.state && history.state.o && ui.ofPorClique) history.back(); else history.replaceState({ v: 1 }, '', ui.v ? vUrl(ui.v) : location.pathname); } catch (e) {}
    ui.ofPorClique = false;
  }
}
window.addEventListener('popstate', function () {
  if (MODE !== 'liquida') return;
  var id = (history.state && history.state.o) || 0;
  if (!id && ui.ofAberta) { ui.ofAberta = null; pararScan(); $('sheetBg').classList.remove('on'); }
  var u = vDaUrl();                                  /* voltar/avançar: refaz a busca e os filtros que estão no endereço */
  if (ui.v && vChave(u) !== vChave(ui.v)) {
    ui.v.seg = u.seg; ui.v.busca = u.busca; ui.v.ordem = u.ordem; ui.v.entrega = u.entrega; ui.v.abertas = u.abertas; ui.v.loja = u.loja;
    carregarVitrine().then(function () { if (id && !ui.ofAberta) abrirOferta(id, true); }); return;
  }
  if (id && !ui.ofAberta) abrirOferta(id, true);
});
$('sheetBg').addEventListener('click', function (e) { if (e.target === $('sheetBg')) closeSheet(); });
document.addEventListener('keydown', function (e) { if (e.key === 'Escape') closeSheet(); });
function card(title, text, extra) { return '<div class="card stack auth"><h2 style="font-size:22px;font-weight:900">' + esc(title) + '</h2><p class="muted" style="margin:0">' + esc(text) + '</p>' + (extra || '') + '</div>'; }

if (!window.supabase) { view.innerHTML = card('Não foi possível carregar o site', 'Verifique sua conexão com a internet e recarregue a página.'); return; }
if (!cfg.url || !cfg.key || /COLE/.test(cfg.url + cfg.key)) {
  view.innerHTML = card('Site ainda não configurado', 'Abra o arquivo config.js e cole o endereço (Project URL) e a chave pública (Publishable key) do seu projeto Supabase. Depois publique a pasta de novo.');
  return;
}
var sb = BASE ? window.supabase.createClient(cfg.url, cfg.key, { global: { headers: { 'x-cidade': CID } } }) : window.supabase.createClient(cfg.url, cfg.key);
/* Link de divulgação marcado (?via=ig, wa, loja, qr, tela ou fb): conta a chegada uma vez por dia neste aparelho e tira a marca do endereço,
   para ela não seguir adiante quando a pessoa compartilha a página. Para o banco vai só o canal e a página: nenhum dado de quem chegou. */
var VIAS = [['ig', 'Instagram'], ['wa', 'WhatsApp'], ['loja', 'Lojas'], ['qr', 'QR Code'], ['tela', 'Telão'], ['fb', 'Facebook']];
(function () {
  var m = /[?&]via=([a-z]{2,4})(&|$)/.exec(location.search); if (!m) return;
  var pg = MODE === 'liquida' ? 'liquida' : MODE === 'cliente' ? 'passaporte' : null;
  try { var q = new URLSearchParams(location.search); q.delete('via'); var t = q.toString(); history.replaceState(null, '', location.pathname + (t ? '?' + t : '') + location.hash); } catch (e) {}
  if (!pg || !VIAS.some(function (v) { return v[0] === m[1]; })) return;
  var marca = m[1] + ':' + pg + ':' + new Date().toISOString().slice(0, 10);
  try { if (localStorage.getItem('cc-via') === marca) return; localStorage.setItem('cc-via', marca); } catch (e) {}
  try { sb.rpc('visita_origem', { p_origem: m[1], p_pagina: pg }).then(function () {}, function () {}); } catch (e) {}
})();
/* Cria um usuário de e-mail e senha sem mexer no login de quem está no painel: usa uma segunda conexão, que não guarda sessão.
   Só usa a chave pública; depende de o projeto aceitar novos cadastros (Authentication > Sign In / Providers). */
function criarUsuario(email, senha) {
  var outro;
  try { outro = window.supabase.createClient(cfg.url, cfg.key, { auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false, storageKey: 'cc-criar-usuario' } }); }
  catch (e) { return Promise.resolve({ erro: 'Não foi possível abrir a conexão para criar o usuário.' }); }
  return outro.auth.signUp({ email: email, password: senha }).then(function (r) {
    var e = r.error, u = r.data && r.data.user, m = e ? String(e.message || '') : '';
    if (e) {
      if (/already registered|already been registered|user_already_exists/i.test(m + ' ' + (e.code || ''))) return { jaExiste: true };
      if (/signups? not allowed|signup is disabled|signup_disabled/i.test(m + ' ' + (e.code || ''))) return { erro: 'O Supabase está com novos cadastros desligados. Ligue "Allow new users to sign up" em Authentication > Sign In / Providers e tente de novo.' };
      if (/not authorized|confirmation email|sending/i.test(m)) return { erro: 'O Supabase tentou mandar um e-mail de confirmação e não conseguiu. Desligue "Confirm email" em Authentication > Sign In / Providers > Email e tente de novo.' };
      if (/password/i.test(m)) return { erro: 'O Supabase recusou a senha: use uma mais longa, com letras e números.' };
      if (/rate limit|too many/i.test(m)) return { erro: 'Muitas tentativas em pouco tempo. Espere alguns minutos e tente de novo.' };
      return { erro: 'Não foi possível criar o usuário: ' + m };
    }
    if (!u) return { erro: 'O Supabase não devolveu o usuário criado.' };
    if (u.identities && u.identities.length === 0) return { jaExiste: true };      /* com confirmação ligada, e-mail repetido volta assim */
    try { outro.auth.signOut(); } catch (x) {}
    return { ok: true, confirmar: !r.data.session };
  }).catch(function (x) { return { erro: 'Sem conexão com o Supabase: ' + (x && x.message || x) }; });
}
var session = null, data = null, lastJson = '', ui = { fresh: 0 };
/* Cliente e loja não usam o login do Supabase: entram com WhatsApp ou CNPJ e senha guardados no banco e recebem um token. */
var token = null, TOK = MODE === 'cliente' || MODE === 'loja', TKEY = MODE === 'loja' ? 'cc-token-loja' : 'cc-token';
function setToken(t) { token = t || null; try { if (t) localStorage.setItem(TKEY, t); else localStorage.removeItem(TKEY); } catch (e) {} session = token ? { user: { id: MODE } } : null; }
function crpc(fn, args) { var a = { p_token: token }; for (var k in (args || {})) a[k] = args[k]; return rpc(fn, a); }

/* ---------- acesso ao banco ---------- */
function human(m) {
  m = String(m || '');
  if (/Invalid login credentials/i.test(m)) return 'Os dados de acesso não conferem.';
  if (/already registered|already been registered/i.test(m)) return 'Já existe um cadastro com estes dados. Use a opção de entrar.';
  if (/Failed to fetch|NetworkError|Load failed/i.test(m)) return 'Sem conexão com a internet. Tente de novo.';
  if (/rate limit|too many/i.test(m)) return 'Muitas tentativas seguidas. Aguarde um minuto e tente de novo.';
  if (/Password should|weak/i.test(m)) return 'Senha fraca. Use pelo menos 6 caracteres.';
  if (/Signups not allowed/i.test(m)) return 'Novos cadastros estão desativados no momento.';
  if (/Email not confirmed/i.test(m)) return 'Cadastro ainda não confirmado. Avise a administração do Circuito.';
  if (/valid email|invalid format/i.test(m)) return 'Informe um e-mail válido.';
  return m || 'Algo deu errado. Tente de novo.';
}
function rpc0(fn, args) { return sb.rpc(fn, args || {}).then(function (r) { if (r.error) throw new Error(human(r.error.message)); return r.data; }); }
/* Consulta de edição encerrada no painel do adm (script 58 do banco): somente leitura. A escolha vale para esta aba do navegador.
   As leituras da lista ED_LE passam pela função adm_edicao; as de ED_LIVRE seguem normais; qualquer outra chamada (uma alteração) é barrada aqui. */
var ED_CHAVE = 'cc-ed-vista' + BASE, ED_VISTA = (function () { try { return (MODE === 'adm' || MODE === 'entidade') ? sessionStorage.getItem(ED_CHAVE) : null; } catch (e) { return null; } })();
var ED_LE = { painel_adm: 'painel', adm_resultados: 'resultados', adm_crm: 'crm', adm_carimbos: 'carimbos', adm_experiencias: 'experiencias' };
var ED_LIVRE = ['adm_sorteio_ata', 'adm_cidades', 'adm_recados_novas', 'adm_alertas', 'adm_dados_pedidos', 'adm_senha_pedidos', 'adm_contatos_autorizados', 'adm_recados', 'adm_reservas', 'adm_reservas_arquivo', 'adm_vendas', 'adm_origens', 'adm_liquida', 'adm_loja_ofertas', 'adm_oferta_historico', 'adm_teste_lista', 'adm_historico', 'adm_entidade', 'adm_plataforma', 'adm_modulos'];
function edVistaIr(id) { try { if (id) sessionStorage.setItem(ED_CHAVE, id); else sessionStorage.removeItem(ED_CHAVE); } catch (e) {} location.reload(); }
function rpc(fn, args) {
  if (ED_VISTA) {
    if (ED_LE[fn]) return rpc0('adm_edicao', { p_edicao: +ED_VISTA, p_o_que: ED_LE[fn], p_args: args || {} }).catch(function (e) {
      if (fn === 'adm_experiencias' && /Consulta desconhecida/.test(e.message)) return rpc0(fn, args);   /* banco ainda sem o script 68: mostra as do cadastro, como antes */
      if (/Edição não encontrada|adm_edicao/.test(e.message)) edVistaIr(null); throw e; });
    if (ED_LIVRE.indexOf(fn) < 0) return Promise.reject(new Error('Você está consultando uma edição encerrada, que é só para leitura. Volte à edição atual para alterar.'));
  }
  return rpc0(fn, args);
}
function edVistaLiga() {
  if (data && data.consulta && !$('edVista')) {
    /* fica preso no rodapé da janela, para aparecer em todas as abas do painel */
    document.body.insertAdjacentHTML('beforeend', '<div class="card" id="edVista" style="position:fixed;left:50%;bottom:14px;transform:translateX(-50%);z-index:300;width:min(720px,calc(100% - 24px));border:2px solid #f7a823;box-shadow:0 8px 28px rgba(29,42,68,.25);display:flex;gap:12px;align-items:center;justify-content:space-between;flex-wrap:wrap"><div><b>Consulta: ' + esc(data.edicao.nome) + '</b><br><span class="muted">Edição encerrada, somente leitura. Resultados, participantes, relatórios, sorteio e ata são os desta edição.</span></div><button class="btn sm" type="button" id="edVolta">Voltar à edição atual</button></div>');
    $('edVolta').onclick = function () { edVistaIr(null); };
  }
  [].forEach.call(document.querySelectorAll('[data-ver-ed]'), function (b) { b.onclick = function () { edVistaIr(b.getAttribute('data-ver-ed')); }; });
}
function oferta(v) { return v.valor == null ? esc(v.nome || 'Brinde') : 'Vale-compras de ' + brl(v.valor); }
/* Link de WhatsApp para avisar o ganhador, com a mensagem pronta. Só a organização usa: o termo de uso não dá o WhatsApp dos clientes às entidades. */
/* Lembrete "não deixe de concorrer" na aba Participantes do adm, só para quem autorizou novidades no WhatsApp (cláusula 9 do termo).
   A lista de autorizados vem da função adm_contatos_autorizados (script 52); sem ela, a coluna fica vazia e nada mais muda.
   O botão só abre a conversa com o texto pronto: quem envia é o adm. O que já foi aberto fica marcado neste navegador. */
function lembreteLink(c) {
  var d = digits(c.whatsapp), ar = d.length === 13 && d.indexOf('549') === 0, nome = String(c.nome || '').trim().split(/\s+/)[0];
  var site = ((cfg.site || location.origin) + BASE).replace(/^https?:\/\//, ''), ate = data.edicao && data.edicao.d2 ? dm(data.edicao.d2) : '';
  var N = regra().n, f = N - (c.carimbos % N);
  var msg = 'Olá, ' + nome + '! Aqui é a organização do Circuito do Comércio de ' + CIDX.nome + '. ' +
    (c.carimbos === 0 ? 'Seu passaporte está aberto e ainda sem carimbos. Não deixe de concorrer: com ' + N + ' carimbos você ganha um cupom para o sorteio.'
      : 'Não deixe de concorrer! ' + (f === 1 ? 'Só falta 1 carimbo' : 'Só faltam ' + f + ' carimbos') + ' para o seu ' + (c.cupons ? 'próximo ' : '') + 'cupom do sorteio.') +
    (ate ? ' Os carimbos valem até ' + ate + '.' : '') + ' Seu passaporte: ' + site;
  if (!ar && d.length > 11 && d.indexOf('55') === 0) d = d.slice(2);
  return 'https://wa.me/' + (ar ? d : '55' + d) + '?text=' + encodeURIComponent(msg);
}
/* Ordenação da tabela de participantes do adm: toque no título da coluna. O índice original de cada cliente é mantido em data-lemb. */
var PART_COLS = [['nome', 'Nome', ''], ['whatsapp', 'WhatsApp', ''], ['carimbos', 'Carimbos', 'n'], ['cupons', 'Cupons', 'n'], ['lembrete', 'Contato', '']];
function partOrd() { return ui.partOrd || (ui.partOrd = { k: 'nome', desc: false }); }
function partCabHtml() {
  var o = partOrd();
  return PART_COLS.map(function (c) { return '<th' + (c[2] ? ' class="n"' : '') + '><button type="button" class="thord' + (o.k === c[0] ? ' on' : '') + '" data-pord="' + c[0] + '">' + c[1] + (o.k === c[0] ? (o.desc ? ' ▼' : ' ▲') : '') + '</button></th>'; }).join('');
}
function partLinhasHtml() {
  var o = partOrd(), env = lembEnviados(), ok = ui.lembOk || {};
  var val = function (c) {
    if (o.k === 'carimbos' || o.k === 'cupons') return c[o.k] || 0;
    if (o.k === 'termo') return c.termo_em || '';
    if (o.k === 'whatsapp') return digits(c.whatsapp);
    if (o.k === 'lembrete') return !ok[c.whatsapp] ? 0 : env[c.whatsapp] ? 1 : 2;   /* primeiro quem autorizou e ainda não foi chamado */
    return String(c.nome || '');
  };
  var idx = data.clientes.map(function (c, i) { return i; });
  idx.sort(function (a, b) {
    var x = val(data.clientes[a]), y = val(data.clientes[b]), r = typeof x === 'number' ? x - y : String(x).localeCompare(String(y), 'pt-BR', { sensitivity: 'base' });
    if (o.desc) r = -r;
    return r || String(data.clientes[a].nome || '').localeCompare(String(data.clientes[b].nome || ''), 'pt-BR', { sensitivity: 'base' }) || a - b;
  });
  return idx.map(function (i) { var c = data.clientes[i]; return '<tr><td>' + esc(c.nome) + '</td><td>' + esc(fone(c.whatsapp)) + '</td><td class="n">' + c.carimbos + '</td><td class="n">' + c.cupons + '</td><td data-lemb="' + i + '"></td></tr>'; }).join('');
}
function partLiga() {
  var cab = $('partCab'); if (!cab) return;
  Array.prototype.forEach.call(cab.querySelectorAll('[data-pord]'), function (b) { b.onclick = function () {
    var o = partOrd(), k = b.dataset.pord;
    if (o.k === k) o.desc = !o.desc; else { o.k = k; o.desc = k === 'carimbos' || k === 'cupons' || k === 'termo' || k === 'lembrete'; }   /* números e datas começam do maior */
    cab.innerHTML = partCabHtml(); $('partCorpo').innerHTML = partLinhasHtml(); partLiga(); lembretesPinta();
  }; });
}
function lembEnviados() { try { return JSON.parse(localStorage.getItem('cc-lembretes') || '{}') || {}; } catch (e) { return {}; } }
function lembretesPinta() {
  if (!ui.lembOk) return;
  var env = lembEnviados();
  Array.prototype.forEach.call(view.querySelectorAll('[data-lemb]'), function (td) {
    var c = data.clientes[+td.dataset.lemb]; if (!c) return;
    if (!ui.lembOk[c.whatsapp]) { td.innerHTML = '<span class="muted">não autorizou</span>'; return; }
    var ja = env[c.whatsapp];
    td.innerHTML = '<a class="btn sm ghost" href="' + esc(lembreteLink(c)) + '" target="_blank" rel="noopener" style="text-decoration:none;white-space:nowrap">WhatsApp</a>' + (ja ? ' <span class="muted" style="white-space:nowrap">aberto ' + dia(ja) + ' ' + hhmm(ja) + '</span>' : '');
    td.querySelector('a').onclick = function () { var m = lembEnviados(); m[c.whatsapp] = new Date().toISOString(); try { localStorage.setItem('cc-lembretes', JSON.stringify(m)); } catch (e) {} setTimeout(lembretesPinta, 50); };
  });
}
function lembretesLiga() {
  if (ui.lembOk) { lembretesPinta(); return; }
  if (ui.lembPed) return; ui.lembPed = true;
  rpc('adm_contatos_autorizados').then(function (l) { ui.lembPed = false; var m = {}; (l || []).forEach(function (w) { m[w] = 1; }); ui.lembOk = m; lembretesPinta(); }).catch(function () { ui.lembPed = false; });
}
/* Botão "Oferecer ajuda" ao lado de cada loja ativa, na aba Lojas do adm. Abre o WhatsApp do contato da loja com a mensagem pronta
   (ou o telefone, quando o contato é fixo). A mensagem muda se a loja ainda não registrou nenhum carimbo. Quem envia é o adm. */
function ajudaLoja(l) {
  if (l.situacao !== 'ativa' || !l.contato) return '';
  var nome = String(l.responsavel || '').trim().split(/[\s\/]+/)[0], sem = !(l.visitas + l.compras);
  var msg = 'Olá' + (nome ? ', ' + nome.charAt(0).toUpperCase() + nome.slice(1).toLowerCase() : '') + '! Aqui é o Renato, da organização do Circuito do Comércio. ' +
    (sem ? 'Vi que a ' + l.nome + ' ainda não registrou carimbos. Está tudo certo com o cartaz do QR Code no balcão e com o painel da loja? Se precisar de ajuda para entrar ou confirmar os carimbos, é só me chamar por aqui.'
      : 'Passando para saber se está tudo certo com os carimbos na ' + l.nome + '. Se precisar de qualquer ajuda com o painel, é só me chamar por aqui.') +
    (l.codigo ? ' O código da sua loja é ' + l.codigo + '.' : '');
  var u = waLink(l.contato, msg); if (!u) return '';
  return ' <a class="link" href="' + esc(u) + '"' + (u.indexOf('tel:') === 0 ? '' : ' target="_blank" rel="noopener"') + ' data-ajuda="' + l.id + '" style="white-space:nowrap">' + (u.indexOf('tel:') === 0 ? 'Ligar' : 'Oferecer ajuda') + '</a>';
}
function avisoGanhador(s, ed) {
  var w = s.ganhador, d = digits(w.whatsapp), ar = d.length === 13 && d.indexOf('549') === 0, nome = String(w.nome || '').trim().split(/\s+/)[0];
  var itens = s.vales.map(function (v) { return '- ' + (v.valor == null ? (v.nome || 'Brinde') : (ar ? 'Vale de compra de ' : 'Vale-compras de ') + brl(v.valor)) + (v.loja ? ' (' + v.loja + ')' : ''); }).join('\n');
  var site = ((cfg.site || location.origin) + BASE).replace(/^https?:\/\//, '');
  var msg = ar
    ? '¡Hola, ' + nome + '! Te escribe la organización del Circuito do Comércio de ' + CIDX.nome + '. ¡Felicitaciones! Tu cupón nº ' + pad(w.numero) + ' fue sorteado y ganaste el ' + s.ordem + 'º premio de la edición ' + ed.nome + ':\n' + itens + '\n\nAbrí tu pasaporte en ' + site + ' para ver el comprobante. Cada ítem se retira en el comercio indicado, con un documento.'
    : 'Olá, ' + nome + '! Aqui é a organização do Circuito do Comércio de ' + CIDX.nome + '. Parabéns: o seu cupom nº ' + pad(w.numero) + ' foi sorteado e você ganhou o ' + ord(s.ordem) + ' da edição ' + ed.nome + ':\n' + itens + '\n\nAbra o seu passaporte em ' + site + ' para ver o comprovante. Cada item é retirado na loja indicada, com um documento.';
  if (!ar && d.length > 11 && d.indexOf('55') === 0) d = d.slice(2);
  return 'https://wa.me/' + (ar ? d : '55' + d) + '?text=' + encodeURIComponent(msg);
}
function act(fn, okMsg) { return Promise.resolve().then(fn).then(function (r) { if (okMsg) toast(okMsg, 'ok'); return refresh(true).then(function () { return r; }); }).catch(function (e) { toast(e.message, 'bad'); }); }
function signIn(email, password) { return sb.auth.signInWithPassword({ email: email, password: password }).then(function (r) { if (r.error) throw new Error(human(r.error.message)); session = r.data.session; }); }
function signUp(email, password) {
  return sb.auth.signUp({ email: email, password: password }).then(function (r) {
    if (r.error) throw new Error(human(r.error.message));
    if (!r.data.session) throw new Error('Cadastro criado, mas o acesso automático está desligado. Avise a administração do Circuito.');
    session = r.data.session;
  });
}
function sair() {
  fecharLojas(); ui = { fresh: 0, tab: 'entrar' }; data = null; lastJson = '';
  if (PAGINA === 'entidade') { MODE = 'entidade'; admNavTira(); }
  MODS = null; MODS_PED = false;
  if (TOK) { var t = token; setToken(null); render(); return rpc(MODE === 'loja' ? 'sair_loja' : 'sair_cliente', { p_token: t }).catch(function () {}); }
  return sb.auth.signOut().then(function () { session = null; render(); });
}

function LOAD() { return { cliente: 'passaporte', loja: 'painel_loja', entidade: 'painel_entidade', adm: 'painel_adm' }[MODE]; }
function refresh(force) {
  if (MODE === 'liquida') return carregarVitrine().then(function () {
    if (ui.deepLink) return;                        /* só na primeira carga */
    ui.deepLink = 1;
    var m = /[?&]o=(\d+)/.exec(location.search);   /* link direto de uma oferta */
    if (m) abrirOferta(+m[1], true);
  });
  if (!session) { data = null; lastJson = ''; render(); return Promise.resolve(); }
  if (PAGINA === 'entidade' && !ui.entTipo) {      /* primeira carga em /entidade/: descobre se a conta tem o painel completo ou só o sorteio */
    return rpc0('painel_adm').then(function () { ui.entTipo = 'painel'; MODE = 'adm'; return refresh(force); }, function (e) {
      if (/Acesso restrito à administração/.test(e.message)) { ui.entTipo = 'sorteio'; ED_VISTA = null; return refresh(force); }
      if (!data) { ui.err = e.message; render(); }
    });
  }
  return (TOK ? crpc(LOAD()) : rpc(LOAD())).then(function (d) {
    if (PAGINA === 'adm' && d && d.eu && d.eu.papel !== 'adm') { location.replace(basede(d.eu.cidade) + '/entidade/'); return; }   /* a entidade usa o endereço /entidade/ */
    var dc = d && (MODE === 'adm' ? (d.eu && d.eu.papel !== 'adm' ? d.eu.cidade : null) : (MODE === 'loja' || MODE === 'entidade') ? d.cidade : null);
    if (dc && dc !== CID && CIDADES[dc]) { location.replace(basede(dc) + '/' + PAGINA + '/' + location.search); return; }   /* loja, entidade ou organizador que entrou pelo endereço de outra cidade */
    var j = JSON.stringify(d);
    if (!force && j === lastJson) return;
    if (MODE === 'cliente' && data && data.carimbos && d.carimbos) ui.fresh = Math.max(0, carimbosQueValem(d.carimbos, regra(d.edicao)).length - carimbosQueValem(data.carimbos, regra(data.edicao)).length);
    data = d; lastJson = j; ui.err = null; render();
    if (MODE === 'cliente') pedirPendente();
  }).catch(function (e) {
    if (TOK && /Sessão expirada/.test(e.message)) { setToken(null); data = null; lastJson = ''; ui.tab = 'entrar'; render(); toast(e.message, 'bad'); return; }
    if (!data) { ui.err = e.message; render(); }
  });
}

/* ---------- peças comuns ---------- */
function segTabs(cur, a, b) { return '<div class="seg"><button type="button" data-auth="' + a[0] + '" aria-pressed="' + (cur === a[0]) + '">' + a[1] + '</button><button type="button" data-auth="' + b[0] + '" aria-pressed="' + (cur === b[0]) + '">' + b[1] + '</button></div>'; }
function sigEl(s, kind) { return s.logo ? '<img class="sig ' + (kind || '') + '" src="' + esc(s.logo) + '" alt="">' : '<span class="sig ' + (kind || '') + '">' + esc(s.sigla || '') + '</span>'; }
function qrSvg(text) { try { var q = qrcode(0, 'M'); q.addData(text); q.make(); return q.createSvgTag({ cellSize: 4, margin: 0, scalable: true }); } catch (e) { return '<span class="muted">QR Code indisponível</span>'; } }
function starPts(cx, cy, R, r) { var o = ''; for (var i = 0; i < 10; i++) { var a = Math.PI / 5 * i - Math.PI / 2, q = i % 2 ? r : R; o += (cx + q * Math.cos(a)).toFixed(1) + ',' + (cy + q * Math.sin(a)).toFixed(1) + ' '; } return o; }
function readLogo(file, cb) {
  if (!file || !/^image\//.test(file.type)) return cb(null);
  var fr = new FileReader();
  fr.onerror = function () { cb(null); };
  fr.onload = function () {
    var im = new Image(); im.onerror = function () { cb(null); };
    im.onload = function () {
      try {
        var c = document.createElement('canvas'), N = 112; c.width = c.height = N; var x = c.getContext('2d'); x.fillStyle = '#fff'; x.fillRect(0, 0, N, N);
        var k = Math.min(N / im.width, N / im.height), w = im.width * k, h = im.height * k; x.drawImage(im, (N - w) / 2, (N - h) / 2, w, h); cb(c.toDataURL('image/jpeg', .82));
      } catch (e) { cb(null); }
    };
    im.src = fr.result;
  };
  fr.readAsDataURL(file);
}
/* Texto que começa com = + - @ viraria fórmula ao abrir no Excel: um apóstrofo na frente faz a planilha tratar como texto. */
function csvSeguro(v) { v = String(v == null ? '' : v); return /^[=+\-@\t\r]/.test(v) && !/^-?\d+([.,]\d+)?%?$/.test(v) ? "'" + v : v; }
/* há quanto tempo o cliente leu o QR: ajuda o lojista a desconfiar de pedido antigo */
function haMin(t) { var m = Math.round((Date.now() - new Date(t).getTime()) / 60000); return m < 1 || m > 30 ? ' · agora há pouco' : ' · há ' + m + ' min'; }
function csv(nome, rows) {
  var t = '﻿' + rows.map(function (r) { return r.map(function (v) { return '"' + csvSeguro(v).replace(/"/g, '""') + '"'; }).join(';'); }).join('\r\n');
  var a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([t], { type: 'text/csv;charset=utf-8' })); a.download = nome + '.csv'; document.body.appendChild(a); a.click(); a.remove();
}
var ord = function (n) { return n + 'º prêmio'; };
function printEl(el) {
  if (!el) return; el.classList.add('printme');
  var done = function () { el.classList.remove('printme'); window.removeEventListener('afterprint', done); };
  window.addEventListener('afterprint', done); setTimeout(done, 60000); window.print();
}
/* Comprovante do prêmio: g = { edicao, nome, whatsapp, numero, ordem, sorteado_em, vales:[{loja, valor, nome, entregue_em}] } */
function docPremio(g) {
  var ent = g.vales.filter(function (v) { return v.entregue_em; }).length;
  return '<div class="doc" id="doc"><div class="doc-head"><b>CIRCUITO <i>DO COMÉRCIO</i><sup class="tm">™</sup></b><span>São Borja · ' + esc(g.edicao) + '</span></div>' +
    '<h2>Comprovante de premiação</h2>' +
    '<dl><div><dt>Prêmio</dt><dd>' + ord(g.ordem) + '</dd></div><div><dt>Cupom sorteado</dt><dd>Nº ' + pad(g.numero) + '</dd></div><div><dt>Ganhador</dt><dd>' + esc(g.nome) + '</dd></div>' + (g.whatsapp ? '<div><dt>WhatsApp</dt><dd>' + esc(fone(g.whatsapp)) + '</dd></div>' : '') + '<div><dt>Sorteado em</dt><dd>' + (g.sorteado_em ? dia(g.sorteado_em) + ' às ' + hhmm(g.sorteado_em) : '') + '</dd></div><div><dt>Itens</dt><dd>' + g.vales.length + '</dd></div></dl>' +
    '<div class="tw"><table><thead><tr><th>Retirar na loja</th><th class="n">Valor</th>' + (g.semEntrega ? '' : '<th>Entrega</th>') + '</tr></thead><tbody>' +
    g.vales.map(function (v) { return '<tr><td>' + esc(v.loja || '') + (v.valor == null && v.nome ? '<br><span class="muted">' + esc(v.nome) + '</span>' : '') + '</td><td class="n">' + (v.valor == null ? '' : brl(v.valor)) + '</td>' + (g.semEntrega ? '' : '<td>' + (v.entregue_em ? '<span class="tag a">Entregue em ' + dia(v.entregue_em) + '</span>' : '<span class="tag p">A retirar</span>') + '</td>') + '</tr>'; }).join('') +
    '</tbody></table></div>' + (g.compras ? '<div class="docbox"><dt>Lojas onde o ganhador comprou no Circuito</dt><dd>' + (g.compras.length ? g.compras.map(esc).join(' · ') : 'Nenhuma compra carimbada, só visitas.') + '</dd></div>' : '') + '<p class="muted" style="margin:0">' + (g.semEntrega ? '' : ent + ' de ' + g.vales.length + ' itens entregues. ') + 'Apresente este comprovante em cada loja para retirar o seu brinde ou vale-compras; a loja registra a entrega no painel dela. <b>Cada brinde ou vale-compras é retirado na loja que o ofereceu. Os vale-compras não se somam.</b></p>' + (g.assina ? docAssina(g) : '') + '</div>';
}
/* Assinaturas para formalizar o sorteio: só na via da entidade. */
function docAssina(g) {
  var l = function (nome, papel) { return '<div class="assin"><i></i><b>' + (nome ? esc(nome) : '&nbsp;') + '</b><span>' + papel + '</span></div>'; };
  return '<div class="assins"><p>São Borja, ______ de ____________________ de ________.</p><div class="assgrid">' +
    g.assina.map(function (n, i) { return l(n, n ? 'Nome, cargo e assinatura' : 'Outra entidade: nome, cargo e assinatura'); }).join('') +
    l(g.nome, 'Ganhador(a): assinatura e documento') + '</div></div>';
}
function abrirDoc(g) {
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button>' + docPremio(g) + '<button class="btn" type="button" id="docPrint">Imprimir ou salvar em PDF</button>';
  $('shX').onclick = closeSheet; $('docPrint').onclick = function () { printEl($('doc')); }; $('sheetBg').classList.add('on');
}
/* Ata do sorteio (adm): quem concorreu, quem sorteou, quando, e a impressão digital da lista.
   O navegador refaz a conta da impressão digital para conferir que a lista gravada não foi alterada. */
function sha256Hex(txt) {
  if (!(window.crypto && crypto.subtle && window.TextEncoder)) return Promise.reject(new Error('sem suporte'));
  return crypto.subtle.digest('SHA-256', new TextEncoder().encode(txt)).then(function (b) { return Array.prototype.map.call(new Uint8Array(b), function (x) { return ('0' + x.toString(16)).slice(-2); }).join(''); });
}
function abrirAta(sorteioId) {
  var topo = '<button class="close" type="button" id="shX">Fechar</button>';
  $('sheet').innerHTML = topo + '<p class="spin">Carregando…</p>'; $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  rpc('adm_sorteio_ata', { p_sorteio: sorteioId }).then(function (a) {
    if (!a) { $('sheet').innerHTML = topo + '<h2>Ata do sorteio</h2><p class="muted">Este prêmio foi sorteado antes de as atas existirem, então não há registro da lista de cupons.</p>'; $('shX').onclick = closeSheet; return; }
    var quando = new Date(a.em).toLocaleString('pt-BR', { timeZone: 'America/Sao_Paulo', day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit', second: '2-digit' });
    $('sheet').innerHTML = topo + '<div class="doc" id="doc"><div class="doc-head"><b>CIRCUITO <i>DO COMÉRCIO</i><sup class="tm">™</sup></b><span>São Borja · ' + esc(a.edicao_nome) + '</span></div>' +
      '<h2>Ata do sorteio · ' + ord(a.ordem) + '</h2>' +
      (a.vigente ? '' : '<p class="err" style="margin:0">Atenção: o ganhador que está hoje neste prêmio não é o desta ata. O sorteio foi desfeito ou refeito depois.</p>') +
      '<dl><div><dt>Cupom sorteado</dt><dd>Nº ' + pad(a.cupom_numero) + '</dd></div><div><dt>Ganhador</dt><dd>' + esc(a.ganhador) + '</dd></div>' +
      '<div><dt>Data e hora (Brasília)</dt><dd>' + quando + '</dd></div><div><dt>Sorteado por</dt><dd>' + esc(a.por_email || '') + (a.por_papel ? ' (' + esc(a.por_papel === 'adm' ? 'administrador' : a.por_papel) + ')' : '') + '</dd></div>' +
      '<div><dt>Cupons que concorreram</dt><dd>' + a.participantes + '</dd></div><div><dt>Cupons emitidos na edição</dt><dd>' + a.cupons_total + '</dd></div></dl>' +
      '<p class="muted" style="margin:0">Ficaram de fora: ' + a.fora_ja_ganhou + ' de quem já tinha ganhado outro prêmio nesta edição' + (a.fora_teste ? ' e ' + a.fora_teste + ' de cadastros de teste' : '') + '. Todos os cupons que concorreram tiveram a mesma chance; a escolha foi feita pelo gerador de números aleatórios do banco de dados.</p>' +
      '<div class="docbox"><dt>Itens do prêmio</dt><dd>' + a.premios.map(function (v) { return oferta(v) + ' (' + esc(v.loja || '') + ')'; }).join(' · ') + '</dd></div>' +
      '<div class="docbox"><dt>Impressão digital da lista (SHA-256)</dt><dd class="mono">' + esc(a.digital_lista) + '</dd><dt style="margin-top:8px">Impressão digital desta ata</dt><dd class="mono">' + esc(a.digital_ata) + '</dd>' +
      (a.digital_anterior ? '<dt style="margin-top:8px">Ata anterior</dt><dd class="mono">' + esc(a.digital_anterior) + '</dd>' : '') + '<p class="muted" id="ataConf" style="margin:8px 0 0">Conferindo…</p></div>' +
      '<h3 style="margin:0">Cupons que concorreram (' + a.participantes + ')</h3>' +
      '<div class="tw"><table><thead><tr><th class="n">Cupom</th><th>Nome</th></tr></thead><tbody>' + a.lista.map(function (x) { return '<tr' + (x.numero === a.cupom_numero ? ' class="ataganhou"' : '') + '><td class="n">' + pad(x.numero) + '</td><td>' + esc(x.nome) + (x.numero === a.cupom_numero ? ' <span class="tag a">Sorteado</span>' : '') + '</td></tr>'; }).join('') + '</tbody></table></div>' +
      '<p class="muted" style="margin:0">Como conferir: a impressão digital da lista é o SHA-256 do texto com uma linha por cupom, no formato "número;nome", em ordem de número. A desta ata é o SHA-256 de "ata anterior|edição|prêmio|data e hora UTC|impressão da lista|cupom sorteado".</p></div>' +
      '<p class="muted" style="margin:0">Este documento tem nome de clientes: guarde com cuidado e não divulgue a lista.</p><button class="btn" type="button" id="docPrint">Imprimir ou salvar em PDF</button>';
    $('shX').onclick = closeSheet; $('docPrint').onclick = function () { printEl($('doc')); };
    var txt = a.lista.map(function (x) { return x.numero + ';' + x.nome; }).join('\n');
    Promise.all([sha256Hex(txt), sha256Hex((a.digital_anterior || '') + '|' + a.edicao + '|' + a.ordem + '|' + a.em_utc + '|' + a.digital_lista + '|' + a.cupom_numero)]).then(function (h) {
      var okL = h[0] === a.digital_lista, okA = h[1] === a.digital_ata, dentro = a.lista.some(function (x) { return x.numero === a.cupom_numero; });
      var c = $('ataConf'); if (!c) return;
      c.className = okL && okA && dentro ? 'ok' : 'err';
      c.textContent = okL && okA && dentro ? 'Conferido agora neste aparelho: a lista e a ata batem com as impressões digitais, e o cupom sorteado está na lista.'
        : 'ATENÇÃO: a conferência falhou (' + [okL ? '' : 'lista alterada', okA ? '' : 'ata alterada', dentro ? '' : 'cupom sorteado fora da lista'].filter(Boolean).join(', ') + ').';
    }).catch(function () { if ($('ataConf')) $('ataConf').textContent = 'Este navegador não consegue refazer a conta. Abra em outro para conferir.'; });
  }).catch(function (x) { toast(x.message, 'bad'); closeSheet(); });
}
/* ---------- mapa (Leaflet + OpenStreetMap) ---------- */
var CENTRO = CIDX.centro;   // centro da cidade do endereço
function temMapa() { return !!(window.L && window.L.map); }
/* A página da vitrine (/liquida/; o endereço antigo /ofertas/ só redireciona para ela) não traz o Leaflet no cabeçalho, para abrir mais rápido no celular.
   O mapa é baixado na hora em que a lista de lojas aparece: primeiro do unpkg, se falhar do jsDelivr. */
var LEAFLET_BASES = ['https://unpkg.com/leaflet@1.9.4/dist/', 'https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/'];
var leafletCarregando = null;
function carregarLeaflet() {
  if (temMapa()) return Promise.resolve(true);
  if (leafletCarregando) return leafletCarregando;
  if (!document.querySelector('link[href*="leaflet"]')) {
    var css = document.createElement('link'); css.rel = 'stylesheet'; css.href = LEAFLET_BASES[0] + 'leaflet.css';
    css.onerror = function () { css.onerror = null; css.href = LEAFLET_BASES[1] + 'leaflet.css'; };
    document.head.insertBefore(css, document.querySelector('link[href$="style.css"]'));   /* antes do style.css, como nas outras páginas */
  }
  var tenta = function (i) {
    return new Promise(function (fim) {
      var feito = false, acaba = function (v) { if (!feito) { feito = true; fim(v); } };
      var sc = document.createElement('script'); sc.src = LEAFLET_BASES[i] + 'leaflet.js';
      sc.onload = function () { acaba(temMapa()); };
      sc.onerror = function () { sc.remove(); acaba(false); };
      setTimeout(function () { acaba(temMapa()); }, 15000);
      document.head.appendChild(sc);
    }).then(function (ok) { return ok || temMapa() || (i + 1 < LEAFLET_BASES.length ? tenta(i + 1) : false); });
  };
  leafletCarregando = tenta(0).then(function (ok) { if (!ok) leafletCarregando = null; return ok; });
  return leafletCarregando;
}
function pinIcon(s) { return L.divIcon({ className: '', html: s && s.logo && /^data:image\/[a-z+]+;base64,[A-Za-z0-9+\/=]+$/.test(s.logo) ? '<div class="pin" style="background-image:url(' + s.logo + ')"></div>' : '<div class="pin"><span>' + esc((s && s.sigla) || '') + '</span></div>', iconSize: [48, 48], iconAnchor: [24, 24], popupAnchor: [0, -26] }); }
function criarMapa(el, centro, zoom) {
  var m = L.map(el, { scrollWheelZoom: false }).setView(centro, zoom);
  L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', { maxZoom: 19, attribution: '&copy; OpenStreetMap' }).addTo(m);
  setTimeout(function () { try { m.invalidateSize(); } catch (e) {} }, 200);
  return m;
}
/* Celular (11 dígitos, começando por 9 depois do DDD) abre o WhatsApp; telefone fixo abre a discagem. */
function contatoLink(c) {
  var d = digits(c); if (d.length > 11 && d.indexOf('55') === 0) d = d.slice(2);
  if (d.length === 11 && d.charAt(2) === '9') return '<a href="https://wa.me/55' + d + '" target="_blank" rel="noopener">' + esc(c) + '</a> <span class="tag a">WhatsApp</span>';
  if (d.length >= 10) return '<a href="tel:+55' + d + '">' + esc(c) + '</a>';
  return esc(c);
}
function rota(s) { return 'https://www.google.com/maps/dir/?api=1&destination=' + (s.lat != null ? s.lat + ',' + s.lng : encodeURIComponent((s.endereco || s.nome) + ', ' + CIDX.nome + ', ' + CIDX.uf)); }
/* Campos de endereço, horário, contato e posição no mapa, usados no cadastro e no painel da loja. */
function mapaCampos(v, comExp) {
  v = v || {};
  return (comExp ? '<label class="f" for="lexp">Experiência para o cliente nos dias do Circuito (opcional; a organização confere antes de publicar)<textarea id="lexp" rows="3" maxlength="300" placeholder="Ex.: degustação de chás, oficina de pintura para crianças, brinde para quem visitar">' + esc(v.experiencia || '') + '</textarea></label>' : '') +
    (comExp ? '<label class="f" for="lexpes">Experiência em espanhol, para os clientes argentinos (opcional)<textarea id="lexpes" rows="3" maxlength="300" placeholder="Ej.: degustación de tés, taller de pintura para niños, regalo para quien visite" disabled></textarea><span class="hint" style="font-weight:400">Se ficar em branco, o site mostra o texto em português.</span></label>' : '') +
    '<label class="f" for="lend">Endereço da loja<input type="text" id="lend" autocomplete="street-address" placeholder="Rua, número e bairro" value="' + esc(v.endereco || '') + '"></label>' +
    '<label class="f" for="lhor">Horário de funcionamento<input type="text" id="lhor" placeholder="Ex.: seg. a sex. 9h às 18h30, sáb. 9h às 13h" value="' + esc(v.horario || '') + '"></label>' +
    '<label class="f" for="lcon">Telefone ou WhatsApp da loja<input type="tel" id="lcon" inputmode="tel" placeholder="(55) 99999-9999" value="' + esc(v.contato || '') + '"></label>' +
    (temMapa() ? '<div class="stack" style="gap:8px"><div class="mapbox" id="lmap"></div><button class="btn sm ghost" type="button" id="lloc" style="align-self:flex-start">Localizar o endereço no mapa</button><div class="hint" id="lposmsg">Clique em Localizar e depois arraste o marcador até a porta da loja. Também dá para tocar direto no mapa.</div></div>'
      : '<div class="hint">O mapa não carregou neste aparelho. A loja será listada com o endereço, e o ponto no mapa pode ser marcado depois, pelo painel.</div>') +
    '<div class="hint">Endereço, horário e contato aparecem para todos no mapa de lojas participantes.</div>';
}
function mapaLigar(v) {
  v = v || {}; ui.pos = v.lat != null ? { lat: v.lat, lng: v.lng } : null;
  if (!temMapa() || !$('lmap')) return;
  var m = criarMapa($('lmap'), ui.pos ? [ui.pos.lat, ui.pos.lng] : CENTRO, ui.pos ? 17 : 14), mk = null;
  var por = function (ll, zoom) {
    ui.pos = { lat: +(+ll.lat).toFixed(6), lng: +(+ll.lng).toFixed(6) };
    if (!mk) { mk = L.marker([ui.pos.lat, ui.pos.lng], { draggable: true, icon: pinIcon({ sigla: '•' }) }).addTo(m); mk.on('dragend', function () { var q = mk.getLatLng(); ui.pos = { lat: +q.lat.toFixed(6), lng: +q.lng.toFixed(6) }; }); }
    else mk.setLatLng([ui.pos.lat, ui.pos.lng]);
    if (zoom) m.setView([ui.pos.lat, ui.pos.lng], zoom);
    if ($('lposmsg')) $('lposmsg').textContent = 'Ponto marcado. Se não estiver na porta da loja, arraste o marcador.';
  };
  if (ui.pos) por(ui.pos);
  m.on('click', function (e) { por(e.latlng); });
  $('lloc').onclick = function () {
    var end = $('lend').value.trim(); if (end.length < 5) { toast('Digite o endereço antes de localizar.', 'bad'); return; }
    $('lloc').disabled = true;
    fetch('https://nominatim.openstreetmap.org/search?format=json&limit=1&countrycodes=br&q=' + encodeURIComponent(end + ', ' + CIDX.nome + ', ' + CIDX.uf + ', Brasil'))
      .then(function (r) { return r.json(); })
      .then(function (j) { $('lloc').disabled = false; if (!j || !j.length) { toast('Não encontrei esse endereço. Toque no mapa para marcar o ponto.', 'bad'); return; } por({ lat: j[0].lat, lng: j[0].lon }, 17); })
      .catch(function () { $('lloc').disabled = false; toast('Não foi possível localizar agora. Toque no mapa para marcar o ponto.', 'bad'); });
  };
}
function mapaLer() {
  var end = $('lend').value.trim(), hor = $('lhor').value.trim(), con = $('lcon').value.trim();
  var err = end.length < 5 ? 'Informe o endereço da loja.' : hor.length < 3 ? 'Informe o horário de funcionamento.' : digits(con).length < 8 ? 'Informe um telefone de contato da loja.' : temMapa() && !ui.pos ? 'Marque a loja no mapa: clique em Localizar o endereço ou toque no mapa.' : '';
  var args = { p_endereco: end, p_horario: hor, p_contato: con, p_lat: ui.pos ? ui.pos.lat : null, p_lng: ui.pos ? ui.pos.lng : null };
  if ($('lexp')) args.p_experiencia = $('lexp').value.trim();
  if ($('lexpes') && !$('lexpes').disabled) args.p_experiencia_es = $('lexpes').value.trim();
  return { err: err, args: args };
}
function lock(form, on) { Array.prototype.forEach.call(form.querySelectorAll('button,input,select'), function (x) { x.disabled = on; }); }
function carregando() {
  view.innerHTML = ui.err ? card('Não foi possível abrir', ui.err, '<div class="btns"><button class="btn sm" type="button" id="again">Tentar de novo</button><button class="btn sm ghost" type="button" id="out">Sair desta conta</button></div>') : '<p class="spin">Carregando…</p>';
  if (ui.err) { $('again').onclick = function () { ui.err = null; render(); refresh(true); }; $('out').onclick = sair; }
}

/* ---------- termos de adesão ---------- */
var TERMS = {
  cliente: { title: 'Termo de uso, participação e política de privacidade', sub: 'Circuito do Comércio de São Borja — passaporte digital', secs: [
    ['Responsável', ['Responsável pelo aplicativo e pelo tratamento dos dados: RENATO CÉSAR PRAUCHNER, inscrito no CPF sob nº 007.925.400-42, com contato pelo WhatsApp (55) 99601-9064, doravante denominado ORGANIZADOR.', 'O Circuito do Comércio de São Borja é uma iniciativa que utiliza um passaporte digital para incentivar a participação dos consumidores nos estabelecimentos comerciais participantes, contando com o apoio da entidade da cidade, responsável pela realização dos sorteios, conforme as atribuições estabelecidas no regulamento da campanha.', 'Ao realizar seu cadastro e aceitar este instrumento, o participante declara estar ciente das condições de utilização do aplicativo e das regras de tratamento de seus dados pessoais, observada a Lei nº 13.709/2018 (Lei Geral de Proteção de Dados Pessoais — LGPD).']],
    ['Cláusula primeira — Do objeto', ['1.1. O presente instrumento estabelece as condições para utilização do aplicativo Circuito do Comércio de São Borja, incluindo o cadastro de participantes, a emissão de carimbos digitais, a geração de cupons e a participação nos sorteios promocionais.', '1.2. A participação é gratuita, voluntária e destinada a pessoas físicas maiores de 18 (dezoito) anos.', '1.3. A utilização do aplicativo pressupõe a aceitação deste termo e do regulamento específico da campanha, que deverá informar as condições de participação, a quantidade de cupons, os prêmios, as datas e os critérios dos sorteios.']],
    ['Cláusula segunda — Dos dados pessoais coletados', ['2.1. Para permitir a utilização do aplicativo, poderão ser coletados e tratados os seguintes dados:', 'a) Nome completo do participante;', 'b) Número de telefone vinculado ao WhatsApp;', 'c) Senha de acesso, armazenada de maneira segura, preferencialmente mediante mecanismo criptográfico de hash;', 'd) Histórico do passaporte digital, incluindo estabelecimentos visitados, datas e horários;', 'e) Registros dos carimbos digitais, classificados como visita ou compra;', 'f) Números dos cupons gerados e informações necessárias à participação nos sorteios;', 'g) Número de CPF, utilizado exclusivamente para impedir mais de um passaporte por pessoa, armazenado apenas como código irreversível, sem possibilidade de recuperação do número original;', 'h) Documento de identidade estrangeiro (DNI) e país de origem, nos mesmos termos da alínea anterior, para participantes não residentes no Brasil.', '2.2. Serão coletados apenas os dados necessários ao funcionamento do aplicativo e às finalidades previstas neste instrumento.']],
    ['Cláusula terceira — Das finalidades do tratamento', ['3.1. Os dados pessoais serão utilizados exclusivamente para:', 'a) Criar e administrar a conta do participante;', 'b) Registrar e validar os carimbos digitais;', 'c) Identificar as visitas e compras realizadas nos estabelecimentos participantes;', 'd) Gerar, administrar e validar os cupons;', 'e) Viabilizar a realização dos sorteios e a identificação dos contemplados;', 'f) Entrar em contato com os ganhadores para informar o resultado e organizar a entrega dos prêmios;', 'g) Prevenir fraudes, duplicidades e utilização irregular do aplicativo;', 'h) Elaborar estatísticas sobre a campanha, sem identificação individual dos participantes;', 'i) Impedir que a mesma pessoa mantenha mais de um passaporte na mesma edição da campanha.', '3.2. O tratamento dos dados para funcionamento do aplicativo e participação na campanha observará as bases legais aplicáveis previstas no artigo 7º da LGPD, especialmente a execução das condições de participação aceitas pelo usuário e, quando cabível, o consentimento.', '3.3. O envio de publicidade, novidades, ofertas ou promoções dependerá de autorização específica, facultativa e independente da aceitação deste termo.']],
    ['Cláusula quarta — Do compartilhamento dos dados', ['4.1. Os dados pessoais não serão vendidos, comercializados ou disponibilizados para finalidades publicitárias sem autorização específica do titular.', '4.2. Os estabelecimentos participantes terão acesso ao nome do participante no momento da leitura do QR Code, na relação dos últimos carimbos concedidos pelo próprio estabelecimento e, quando houver prêmio a entregar, no comprovante de entrega. O acesso limita-se ao atendimento e à entrega de prêmios naquele estabelecimento.', '4.3. A entidade organizadora do Circuito do Comércio na cidade do participante atua sob licença do ORGANIZADOR e terá acesso ao nome, ao número de WhatsApp e ao histórico de participação (carimbos, cupons e prêmios) dos participantes da sua cidade, exclusivamente para organizar o evento, realizar os sorteios, entregar os prêmios e prestar contas dos resultados. A entidade não terá acesso ao CPF nem à senha do participante e somente poderá enviar comunicações publicitárias a quem as tiver autorizado.', '4.4. O nome dos participantes contemplados poderá ser divulgado nos canais oficiais do Circuito do Comércio de São Borja, exclusivamente para comunicação e transparência dos resultados.', '4.5. Eventuais prestadores de serviços tecnológicos necessários à hospedagem, manutenção e segurança do aplicativo somente poderão tratar os dados dentro dos limites necessários à execução desses serviços, observadas as obrigações legais de proteção de dados.']],
    ['Cláusula quinta — Do prazo de armazenamento', ['5.1. Os dados pessoais serão armazenados durante a realização da campanha e pelo prazo de até 90 (noventa) dias após a entrega dos prêmios da respectiva edição.', '5.2. Encerrado esse período, os dados serão eliminados ou anonimizados, ressalvadas as informações cuja conservação seja necessária ao cumprimento de obrigações legais ou regulatórias, ao exercício regular de direitos ou às demais hipóteses previstas no artigo 16 da LGPD.', '5.3. Os dados utilizados exclusivamente para envio de comunicações promocionais serão mantidos enquanto existir autorização válida do participante, observadas as demais condições legais aplicáveis.']],
    ['Cláusula sexta — Dos direitos dos participantes', ['6.1. Nos termos do artigo 18 da LGPD, o participante poderá solicitar, conforme aplicável: a) confirmação da existência de tratamento de seus dados; b) acesso aos dados pessoais armazenados; c) correção de informações incompletas, inexatas ou desatualizadas; d) eliminação de dados tratados com fundamento no consentimento, observadas as exceções legais; e) informações sobre o compartilhamento de seus dados; f) revogação do consentimento, quando essa for a base legal utilizada; g) demais direitos assegurados pela legislação de proteção de dados.', '6.2. As solicitações deverão ser encaminhadas ao responsável pelo aplicativo, por meio do seguinte canal: WhatsApp (55) 99601-9064.', '6.3. O participante poderá solicitar o encerramento de sua conta e o cancelamento de seu passaporte digital. Nesse caso, os carimbos e cupons vinculados à conta serão cancelados, impossibilitando sua utilização nos sorteios ainda não realizados.', '6.4. A revogação da autorização para recebimento de publicidade não implicará cancelamento da conta, dos carimbos ou dos cupons.']],
    ['Cláusula sétima — Das regras de participação', ['7.1. Cada participante deverá realizar seu cadastro com informações verdadeiras e atualizadas, sendo responsável pela confidencialidade de suas credenciais de acesso.', '7.2. Cada estabelecimento participante poderá conceder, por pessoa e por edição da campanha: a) um carimbo digital pela visita ao estabelecimento; b) um carimbo digital pela realização de compra, observadas as condições do regulamento da campanha.', '7.3. É proibida a utilização de cadastros falsos, contas duplicadas, mecanismos automatizados ou quaisquer procedimentos destinados a obter carimbos ou cupons de maneira irregular.', '7.4. Constatadas irregularidades, o ORGANIZADOR poderá cancelar os carimbos e cupons indevidamente obtidos, mediante critérios objetivos e possibilidade de contestação pelo participante.', '7.5. A geração de cupons não assegura premiação, constituindo apenas possibilidade de participação nos sorteios, conforme o regulamento específico.', '7.6. A realização dos sorteios deverá observar a legislação aplicável às promoções comerciais, inclusive quanto à eventual necessidade de autorização prévia do órgão federal competente.']],
    ['Cláusula oitava — Da segurança das informações', ['8.1. O ORGANIZADOR adotará medidas técnicas e administrativas razoáveis e adequadas para proteger os dados pessoais contra acessos não autorizados, perda, alteração, divulgação indevida e outras formas de tratamento irregular, conforme o artigo 46 da LGPD.', '8.2. O acesso às informações será limitado às pessoas e entidades que necessitem utilizá-las para o funcionamento do aplicativo e a realização da campanha.', '8.3. Eventuais incidentes de segurança serão avaliados e tratados conforme a legislação e as normas aplicáveis da Autoridade Nacional de Proteção de Dados — ANPD.']],
    ['Cláusula nona — Das comunicações promocionais', ['9.1. O participante poderá autorizar, de maneira livre e facultativa, o recebimento de mensagens sobre novidades, campanhas, eventos, ofertas e promoções relacionadas ao Circuito do Comércio de São Borja.', '9.2. Essa autorização será solicitada em campo separado, não sendo requisito para utilização do aplicativo ou participação nos sorteios.', '9.3. O participante poderá cancelar o recebimento dessas comunicações a qualquer momento, sem prejuízo de sua participação na campanha.', '9.4. A autorização não permite o compartilhamento do contato com estabelecimentos comerciais para publicidade própria, salvo mediante informação adequada e autorização específica para essa finalidade.']],
    ['Cláusula décima — Das disposições finais', ['10.1. O ORGANIZADOR poderá atualizar este instrumento para adequação à legislação ou às funcionalidades do aplicativo, assegurando aos participantes informação sobre alterações relevantes.', '10.2. Eventuais alterações não poderão modificar retroativamente as condições essenciais de participação em sorteios já iniciados, em prejuízo dos participantes, ressalvadas as exigências legais.', '10.3. Este instrumento deverá permanecer disponível para consulta no aplicativo, de maneira clara e acessível.', '10.4. A aceitação eletrônica será registrada pelo sistema, com indicação da versão do termo e da data e horário da manifestação do participante.', '10.5. Aplicam-se a este instrumento a legislação brasileira, especialmente a LGPD, o Código de Defesa do Consumidor, quando cabível, e as normas pertinentes às promoções comerciais.']],
  ] },
  loja: { title: 'Termo de uso do lojista', sub: 'Adesão da loja e proteção de dados', secs: [
    ['1. Adesão da loja', ['Ao aderir ao Circuito do Comércio de São Borja, a empresa participa da edição conforme este termo e o respectivo regulamento. Renato César Prauchner é o responsável pelo site e atende pelo WhatsApp (55) 99601-9064.', 'A entidade da cidade apoia a edição e participa da apuração do sorteio. A pessoa jurídica promotora, seu CNPJ, o número do certificado de autorização e as regras de premiação devem constar do regulamento da edição.']],
    ['2. Dados para operar o painel', ['O cadastro reúne nome da loja, CNPJ, nome do responsável, e-mail, senha de acesso, logotipo, endereço, horário de funcionamento, telefone e a experiência oferecida aos visitantes. Também registramos os carimbos da loja e os prêmios que ela se compromete a entregar.', 'Usamos esses dados para habilitar o painel, identificar a loja no passaporte, validar carimbos, prestar suporte e tratar da premiação. Os dados pessoais do representante servem para identificar quem pode agir pela empresa e tratar com essa pessoa sobre a edição. Esse uso se apoia no interesse legítimo de administrar o acesso da loja, limitado ao necessário.', 'A equipe do site e os prestadores de hospedagem ou suporte só podem usar os dados necessários para operar o painel, sob dever de sigilo. As entidades recebem as informações da loja necessárias à conferência e à entrega dos prêmios.']],
    ['3. O que aparece no mapa e nos materiais', ['O mapa público apresenta o nome, o logotipo, o endereço, o horário de funcionamento, o telefone de contato e a experiência cadastrada pela loja. Informe um telefone comercial destinado ao público. O nome do responsável, o e-mail de acesso e a senha ficam fora do mapa.', 'A empresa declara que tem direito de usar o nome e o logotipo enviados. Autoriza o Circuito a reproduzi-los no passaporte, no mapa, nos cartazes, na lista de participantes e nos materiais de divulgação desta edição.']],
    ['4. Carimbos e compromissos da loja', ['Mantenha o cartaz com o QR Code do Circuito visível na loja e o painel aberto durante o atendimento, sob supervisão da equipe autorizada. Confirme carimbos somente para clientes presentes. Use a opção de visita com compra apenas quando houver compra. Cada loja concede, por pessoa e por edição, até um carimbo de visita e um de compra.', 'Oriente a equipe a manter a senha em sigilo, não compartilhar o painel com terceiros nem enviar fotos do QR Code para uso à distância. A loja deve cumprir a experiência anunciada e entregar os prêmios que ofereceu conforme o regulamento.']],
    ['5. Privacidade de quem visita a loja', ['A única informação pessoal do cliente que aparece para a loja é o nome: na confirmação do carimbo, na lista dos últimos carimbos da própria loja e, para a entrega de prêmio oferecido pela loja, junto com o número do cupom sorteado. A consulta se limita ao atendimento e à entrega de prêmios naquele estabelecimento. É proibido copiar, fotografar ou guardar esse nome, montar listas, procurar o cliente para enviar ofertas ou repassar seus dados a terceiros.', 'Se a equipe visualizar dados de outra loja, receber uma lista indevida ou perceber que terceiros acessaram o painel, deve interromper o uso dessas informações e avisar Renato pelo WhatsApp (55) 99601-9064.']],
    ['6. Conferência de irregularidades', ['A administração pode verificar registros, cancelar carimbos comprovadamente irregulares e desativar a participação da loja quando houver descumprimento. A loja pode pedir o motivo da medida e apresentar esclarecimentos pelo WhatsApp do responsável. A conferência de cupons e a entrega dos prêmios seguem o regulamento da edição.']],
    ['7. Prazo de guarda e direitos', ['O cadastro é mantido enquanto a loja participar do Circuito e por até 12 meses após o encerramento da última edição de que participou, para concluir atendimentos, conferir carimbos e resolver pendências de premiação. Depois, os dados são eliminados ou anonimizados. Só ficam por mais tempo os registros indispensáveis a uma obrigação legal, à prestação de contas exigida ou ao exercício de direitos, pelo prazo aplicável.', 'Pelo WhatsApp (55) 99601-9064, a empresa pode corrigir o perfil público ou solicitar a retirada da edição. O representante pode pedir gratuitamente a confirmação do uso de seus dados pessoais, acesso, correção e informações sobre compartilhamento. Pode também pedir bloqueio, anonimização ou exclusão nas hipóteses da LGPD e recorrer à ANPD se o pedido não for resolvido. Os contatos do cadastro não serão vendidos nem utilizados para publicidade.']]
  ] }
};
if (LANG === 'es') TERMS.cliente = { title: 'Términos de uso, participación y política de privacidad', sub: 'Circuito do Comércio de São Borja — pasaporte digital', secs: [
  ['Responsable', ['Responsable de la aplicación y del tratamiento de los datos: RENATO CÉSAR PRAUCHNER, inscripto en el CPF nº 007.925.400-42, contacto por WhatsApp +55 55 99601-9064, en adelante denominado ORGANIZADOR.', 'El Circuito do Comércio de São Borja es una iniciativa que utiliza un pasaporte digital para incentivar la participación de los consumidores en los comercios participantes, con el apoyo de la entidad de la ciudad, responsable de los sorteos, conforme al reglamento de la campaña.', 'Al registrarte y aceptar este instrumento, declarás conocer las condiciones de uso de la aplicación y las reglas de tratamiento de tus datos personales, conforme a la Ley brasileña nº 13.709/2018 (Ley General de Protección de Datos — LGPD).']],
  ['Cláusula primera — Del objeto', ['1.1. Este instrumento establece las condiciones de uso de la aplicación Circuito do Comércio de São Borja, incluyendo el registro de participantes, la emisión de sellos digitales, la generación de cupones y la participación en los sorteos promocionales.', '1.2. La participación es gratuita, voluntaria y destinada a personas físicas mayores de 18 (dieciocho) años.', '1.3. El uso de la aplicación supone la aceptación de estos términos y del reglamento específico de la campaña, que informa las condiciones de participación, la cantidad de cupones, los premios, las fechas y los criterios de los sorteos.']],
  ['Cláusula segunda — De los datos personales recolectados', ['2.1. Para permitir el uso de la aplicación, podrán ser recolectados y tratados los siguientes datos:', 'a) Nombre completo del participante;', 'b) Número de teléfono vinculado a WhatsApp;', 'c) Clave de acceso, almacenada de manera segura, preferentemente mediante mecanismo criptográfico de hash;', 'd) Historial del pasaporte digital, incluyendo comercios visitados, fechas y horarios;', 'e) Registros de los sellos digitales, clasificados como visita o compra;', 'f) Números de los cupones generados e información necesaria para participar en los sorteos;', 'g) Número de CPF, utilizado exclusivamente para impedir más de un pasaporte por persona, almacenado solo como código irreversible, sin posibilidad de recuperar el número original;', 'h) Documento de identidad extranjero (DNI) y país de origen, en los mismos términos del inciso anterior, para participantes no residentes en Brasil.', '2.2. Solo se recolectan los datos necesarios para el funcionamiento de la aplicación y para las finalidades previstas en este instrumento.']],
  ['Cláusula tercera — De las finalidades del tratamiento', ['3.1. Los datos personales se utilizan exclusivamente para:', 'a) Crear y administrar la cuenta del participante;', 'b) Registrar y validar los sellos digitales;', 'c) Identificar las visitas y compras realizadas en los comercios participantes;', 'd) Generar, administrar y validar los cupones;', 'e) Viabilizar los sorteos y la identificación de los ganadores;', 'f) Contactar a los ganadores para informar el resultado y organizar la entrega de los premios;', 'g) Prevenir fraudes, duplicidades y uso irregular de la aplicación;', 'h) Elaborar estadísticas sobre la campaña, sin identificación individual de los participantes;', 'i) Impedir que la misma persona mantenga más de un pasaporte en la misma edición de la campaña.', '3.2. El tratamiento de los datos observa las bases legales del artículo 7º de la LGPD, especialmente la ejecución de las condiciones de participación aceptadas por el usuario y, cuando corresponda, el consentimiento.', '3.3. El envío de publicidad, novedades, ofertas o promociones depende de una autorización específica, facultativa e independiente de la aceptación de estos términos.']],
  ['Cláusula cuarta — Del compartir los datos', ['4.1. Los datos personales no serán vendidos, comercializados ni puestos a disposición con fines publicitarios sin autorización específica del titular.', '4.2. Los comercios participantes acceden al nombre del participante en el momento de la lectura del código QR, en la lista de los últimos sellos otorgados por ese mismo comercio y, cuando haya premio para entregar, en el comprobante de entrega. El acceso se limita a la atención y a la entrega de premios en ese establecimiento.', '4.3. La entidad organizadora del Circuito do Comércio en la ciudad del participante actúa bajo licencia del ORGANIZADOR y accede al nombre, al número de WhatsApp y al historial de participación (sellos, cupones y premios) de los participantes de su ciudad, exclusivamente para organizar el evento, realizar los sorteos, entregar los premios y rendir cuentas de los resultados. La entidad no accede al documento ni a la clave del participante y solo podrá enviar comunicaciones publicitarias a quienes las hayan autorizado.', '4.4. El nombre de los participantes ganadores puede ser divulgado en los canales oficiales del Circuito do Comércio de São Borja, exclusivamente para comunicar los resultados.', '4.5. Eventuales prestadores de servicios tecnológicos necesarios para el alojamiento, mantenimiento y seguridad de la aplicación solo pueden tratar los datos dentro de los límites necesarios para esos servicios, observadas las obligaciones legales de protección de datos.']],
  ['Cláusula quinta — Del plazo de almacenamiento', ['5.1. Los datos personales se almacenan durante la campaña y por hasta 90 (noventa) días después de la entrega de los premios de la respectiva edición.', '5.2. Cumplido ese plazo, los datos son eliminados o anonimizados, salvo la información cuya conservación sea necesaria para cumplir obligaciones legales o regulatorias, para el ejercicio regular de derechos o en las demás hipótesis del artículo 16 de la LGPD.', '5.3. Los datos usados exclusivamente para comunicaciones promocionales se mantienen mientras exista autorización válida del participante.']],
  ['Cláusula sexta — De los derechos de los participantes', ['6.1. Conforme al artículo 18 de la LGPD, podés solicitar: a) confirmación de la existencia de tratamiento de tus datos; b) acceso a los datos personales almacenados; c) corrección de información incompleta, inexacta o desactualizada; d) eliminación de datos tratados con base en el consentimiento, con las excepciones legales; e) información sobre con quién se comparten tus datos; f) revocación del consentimiento, cuando esa sea la base legal; g) los demás derechos de la legislación de protección de datos.', '6.2. Las solicitudes se envían al responsable de la aplicación por este canal: WhatsApp +55 55 99601-9064.', '6.3. Podés solicitar el cierre de tu cuenta y la cancelación de tu pasaporte digital. En ese caso, los sellos y cupones vinculados a la cuenta quedan cancelados y no pueden usarse en los sorteos aún no realizados.', '6.4. Revocar la autorización de publicidad no implica cancelar la cuenta, los sellos ni los cupones.']],
  ['Cláusula séptima — De las reglas de participación', ['7.1. Cada participante debe registrarse con información verdadera y actualizada, y es responsable por la confidencialidad de sus credenciales de acceso.', '7.2. Cada comercio participante puede otorgar, por persona y por edición de la campaña: a) un sello digital por la visita; b) un sello digital por la compra, según el reglamento de la campaña.', '7.3. Está prohibido el uso de registros falsos, cuentas duplicadas, mecanismos automatizados o cualquier procedimiento destinado a obtener sellos o cupones de manera irregular.', '7.4. Constatadas irregularidades, el ORGANIZADOR puede cancelar los sellos y cupones obtenidos indebidamente, con criterios objetivos y posibilidad de reclamo por parte del participante.', '7.5. Generar cupones no asegura premio: es solo la posibilidad de participar en los sorteos, según el reglamento específico.', '7.6. Los sorteos observan la legislación brasileña aplicable a las promociones comerciales, inclusive en cuanto a la eventual necesidad de autorización previa del órgano federal competente.']],
  ['Cláusula octava — De la seguridad de la información', ['8.1. El ORGANIZADOR adopta medidas técnicas y administrativas razonables y adecuadas para proteger los datos personales contra accesos no autorizados, pérdida, alteración, divulgación indebida y otras formas de tratamiento irregular, conforme al artículo 46 de la LGPD.', '8.2. El acceso a la información se limita a las personas y entidades que necesiten utilizarla para el funcionamiento de la aplicación y la realización de la campaña.', '8.3. Eventuales incidentes de seguridad se evalúan y tratan conforme a la legislación y a las normas de la Autoridade Nacional de Proteção de Dados — ANPD.']],
  ['Cláusula novena — De las comunicaciones promocionales', ['9.1. Podés autorizar, de manera libre y facultativa, el envío de mensajes sobre novedades, campañas, eventos, ofertas y promociones del Circuito do Comércio de São Borja.', '9.2. Esa autorización se pide en un campo separado y no es requisito para usar la aplicación ni para participar en los sorteos.', '9.3. Podés cancelar esas comunicaciones en cualquier momento, sin perjuicio de tu participación en la campaña.', '9.4. La autorización no permite compartir tu contacto con comercios para publicidad propia, salvo información adecuada y autorización específica para esa finalidad.']],
  ['Cláusula décima — De las disposiciones finales', ['10.1. El ORGANIZADOR puede actualizar este instrumento para adecuarlo a la legislación o a las funcionalidades de la aplicación, informando a los participantes sobre cambios relevantes.', '10.2. Los cambios no modifican retroactivamente las condiciones esenciales de participación en sorteos ya iniciados, en perjuicio de los participantes, salvo exigencia legal.', '10.3. Este instrumento permanece disponible para consulta en la aplicación, de manera clara y accesible.', '10.4. La aceptación electrónica queda registrada por el sistema, con indicación de la versión de los términos y de la fecha y hora de la manifestación del participante.', '10.5. Se aplica la legislación brasileña, en especial la LGPD, el Código de Defensa del Consumidor, cuando corresponda, y las normas de promociones comerciales.']],
] };
function termHtml(who) { var T = TERMS[who]; return (T.sub ? '<p class="muted" style="margin-top:0">' + T.sub + '</p>' : '') + T.secs.map(function (x) { return '<h4>' + x[0] + '</h4>' + [].concat(x[1]).map(function (t) { return '<p>' + t + '</p>'; }).join(''); }).join('') + '<p class="muted" style="margin-top:12px">Versão ' + TERMO_V + '</p>'; }
function termStep(who, tabs, onTab, onOk) {
  view.innerHTML = '<div class="card stack auth"><div><p class="eyebrow">Antes do cadastro</p><h2 style="font-size:24px;font-weight:900">' + TERMS[who].title + '</h2></div>' + (tabs || '') +
    '<div class="term" tabindex="0">' + termHtml(who) + '</div>' +
    '<label class="chk" for="tk"><input type="checkbox" id="tk"><span>' + (who === 'loja'
      ? 'Li e concordo com o ' + TERMS[who].title.toLowerCase() + ' e tenho poderes para representar a empresa.'
      : LANG === 'es'
        ? 'Declaro que tengo 18 años o más, leí y acepto los Términos de Uso, las Reglas de Participación y la Política de Privacidad del Circuito do Comércio de São Borja, y conozco el tratamiento de mis datos personales para el funcionamiento del pasaporte digital y la participación en los sorteos.'
        : 'Declaro que tenho 18 anos ou mais, li e aceito os Termos de Uso, as Regras de Participação e a Política de Privacidade do Circuito do Comércio de São Borja, estando ciente do tratamento dos meus dados pessoais para funcionamento do passaporte digital e participação nos sorteios.') + '</span></label>' +
    (who === 'cliente' ? '<label class="chk" for="tkp"><input type="checkbox" id="tkp"><span>' + (LANG === 'es'
      ? 'Autorizo al Circuito do Comércio de São Borja a usar mi número de WhatsApp para enviar novedades, ofertas, eventos y promociones del Circuito, pudiendo cancelar esta autorización en cualquier momento. <b>Opcional.</b>'
      : 'Autorizo o Circuito do Comércio de São Borja a utilizar meu número de WhatsApp para enviar novidades, ofertas, eventos e promoções relacionadas ao Circuito, podendo cancelar essa autorização a qualquer momento. <b>Opcional.</b>') + '</span></label>' : '') +
    '<div class="err" id="te" role="alert"></div><button class="btn hot" type="button" id="tb">Concordar e continuar</button>' + (session ? '<button class="link" type="button" id="tout">Sair desta conta</button>' : '') + '</div>' +
    (session ? '' : '<p class="muted" style="text-align:center;margin:14px 0 0;font-size:14px"><a href="/sobre/" style="color:inherit">' + (LANG === 'es' ? 'Conocé el Circuito do Comércio' : 'Conheça o Circuito do Comércio') + '</a></p>');
  Array.prototype.forEach.call(view.querySelectorAll('[data-auth]'), function (b) { b.onclick = function () { onTab(b.dataset.auth); }; });
  $('tb').onclick = function () {
    if (!$('tk').checked) { $('te').textContent = 'Marque a caixa para concordar com o termo.'; return; }
    ui.publi = !!($('tkp') && $('tkp').checked);   /* autorização facultativa de publicidade */
    onOk();
  };
  if (session) $('tout').onclick = sair;
}
function showTerm(who) { $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>' + TERMS[who].title + '</h2><div class="term" style="max-height:none">' + termHtml(who) + '</div>'; $('shX').onclick = closeSheet; $('sheetBg').classList.add('on'); }

/* ====================== CLIENTE ====================== */
function guardarCodigoDaUrl() {
  try {
    var c = new URLSearchParams(location.search).get('l');
    if (c) { sessionStorage.setItem('cc-loja', c); history.replaceState(null, '', location.pathname); }
  } catch (e) {}
}
function pedir(codigo) {
  return crpc('pedir_carimbo', { p_codigo: codigo }).then(function (r) { toast('Pedido enviado para ' + r.loja + '. Aguarde a confirmação da loja.', 'ok'); return refresh(true); })
    .catch(function (e) { toast(e.message, 'bad'); });
}
function pedirPendente() {
  if (!data || !data.cliente || ui.asking) return;
  var c = null; try { c = sessionStorage.getItem('cc-loja'); sessionStorage.removeItem('cc-loja'); } catch (e) {}
  if (!c) return;
  ui.asking = true; pedir(c).then(function () { ui.asking = false; });
}
/* Leitor de QR dentro do site: usa o detector do navegador quando existe e a biblioteca jsQR nos demais. */
function codigoDoQr(txt) { txt = String(txt || '').trim(); var m = /[?&]l=([A-Za-z0-9]+)/.exec(txt); if (m) return m[1]; return /^[A-Za-z0-9]{3,10}$/.test(txt) ? txt : null; }
function abrirScan() {
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Aponte para o QR Code da loja</h2><div class="cam"><video id="vid" playsinline muted></video></div><p class="muted" id="scanMsg" style="margin:0">Abrindo a câmera…</p>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  var msg = function (t) { if ($('scanMsg')) $('scanMsg').textContent = t; };
  var semCam = 'Você também pode usar o aplicativo de câmera do celular ou digitar o código da loja.';
  if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) { msg('Este navegador não permite abrir a câmera aqui. ' + semCam); return; }
  navigator.mediaDevices.getUserMedia({ video: { facingMode: { ideal: 'environment' } }, audio: false }).then(function (s) {
    var v = $('vid'); if (!v || !$('sheetBg').classList.contains('on')) { s.getTracks().forEach(function (t) { t.stop(); }); return; }
    scan.stream = s; v.srcObject = s; var pl = v.play(); if (pl && pl.catch) pl.catch(function () {});
    msg('Enquadre o QR Code do cartaz.');
    var cv = document.createElement('canvas'), cx = cv.getContext('2d', { willReadFrequently: true }), det = null, busy = false, last = 0;
    try { if ('BarcodeDetector' in window) det = new window.BarcodeDetector({ formats: ['qr_code'] }); } catch (e) { det = null; }
    var achou = function (txt) { var c = codigoDoQr(txt); if (!c) { msg('Este QR Code não é de uma loja do Circuito.'); return; } closeSheet(); pedir(c); };
    var tick = function (t) {
      if (!scan.stream) return;
      scan.raf = requestAnimationFrame(tick);
      if (busy || t - last < 200 || v.readyState < 2 || !v.videoWidth) return; last = t;
      if (det) { busy = true; det.detect(v).then(function (r) { busy = false; if (scan.stream && r && r.length) achou(r[0].rawValue); }).catch(function () { busy = false; det = null; }); return; }
      if (window.jsQR) {
        var w = Math.min(640, v.videoWidth), h = Math.round(w * v.videoHeight / v.videoWidth); cv.width = w; cv.height = h; cx.drawImage(v, 0, 0, w, h);
        var r = window.jsQR(cx.getImageData(0, 0, w, h).data, w, h); if (r && r.data) achou(r.data);
      } else msg('O leitor não carregou neste aparelho. ' + semCam);
    };
    scan.raf = requestAnimationFrame(tick);
  }).catch(function (e) {
    msg((e && (e.name === 'NotAllowedError' || e.name === 'SecurityError') ? 'A câmera está bloqueada para este site. Libere a câmera nas permissões do navegador e tente de novo. ' : 'Não foi possível abrir a câmera. ') + semCam);
  });
}
function temCodigo() { try { return !!sessionStorage.getItem('cc-loja'); } catch (e) { return false; } }

/* Dados que a loja escreveu em português: horário vira espanhol por palavras; experiência usa o texto em espanhol da loja. */
var HOR_ES = { segunda: 'lunes', 'segunda-feira': 'lunes', terca: 'martes', 'terca-feira': 'martes', quarta: 'miércoles', 'quarta-feira': 'miércoles',
  quinta: 'jueves', 'quinta-feira': 'jueves', sexta: 'viernes', 'sexta-feira': 'viernes', sabado: 'sábado', domingo: 'domingo',
  seg: 'lun', ter: 'mar', qua: 'mié', qui: 'jue', sex: 'vie', sab: 'sáb', dom: 'dom', das: 'de', dos: 'de los', as: 'a', ate: 'hasta', e: 'y',
  fechado: 'cerrado', fechada: 'cerrado', aberto: 'abierto', aberta: 'abierto', os: 'los', dias: 'días', diariamente: 'todos los días', horario: 'horario', intervalo: 'pausa', ao: 'al' };
function horTxt(s) {
  if (LANG !== 'es' || !s.horario) return s.horario || '';
  return s.horario.replace(/-feira/gi, '').replace(/[A-Za-zÀ-ÿ]+/g, function (w) {
    var k = w.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, ''), v = HOR_ES[k];
    return v ? (w.charAt(0) === w.charAt(0).toUpperCase() && w.charAt(0) !== w.charAt(0).toLowerCase() ? v.charAt(0).toUpperCase() + v.slice(1) : v) : w;
  });
}
function expTxt(s) { return LANG === 'es' ? s.experiencia_es || expCache(s.experiencia || '') || s.experiencia || '' : s.experiencia || ''; }
function expNota(s) { return LANG === 'es' && s.experiencia && !s.experiencia_es && !expCache(s.experiencia) ? ' <span class="muted">(texto del comercio en portugués)</span>' : ''; }
function expChave(t) { var h = 0; for (var i = 0; i < t.length; i++) h = (h * 31 + t.charCodeAt(i)) | 0; return 'cc-exp-es:' + h; }
function expCache(t) { try { return localStorage.getItem(expChave(t)) || ''; } catch (e) { return ''; } }
/* Traduz, uma por vez, as experiências que ainda não têm texto em espanhol e troca o texto na tela. */
function traduzirExperienciasNaTela(lista) {
  if (LANG !== 'es' || typeof traduzirES !== 'function') return;
  var fila = lista.filter(function (s) { return s.experiencia && !s.experiencia_es && !expCache(s.experiencia); }).slice(0, 25);
  var prox = function () {
    var s = fila.shift(); if (!s) return;
    traduzirES(s.experiencia).then(function (t) {
      if (!t) return;
      try { localStorage.setItem(expChave(s.experiencia), t); } catch (e) {}
      Array.prototype.forEach.call(document.querySelectorAll('[data-exp="' + s.id + '"]'), function (el) { el.textContent = t; var n = el.nextElementSibling; if (n && n.classList.contains('muted')) n.remove(); });
    }).catch(function () { fila = []; }).then(function () { setTimeout(prox, 250); });
  };
  prox();
}
function fecharLojas() { if (ui.mapa) { try { ui.mapa.remove(); } catch (e) {} ui.mapa = null; } }
function rLojas() {
  if ($('lojasView')) return;
  view.innerHTML = '<div id="lojasView" class="stack"><div class="card"><p class="eyebrow">Lojas participantes</p><h2>Onde carimbar seu passaporte</h2>' + (temMapa() ? '<div class="mapbox big" id="cmap"></div>' : '') + '<p class="muted" id="cmsg" style="margin:10px 0 0">Carregando as lojas…</p></div><div id="clista" class="lojas"></div></div>';
  Promise.all([rpc('lojas_publicas'), rpc0('lojas_associadas').catch(function () { return null; })]).then(function (rr) {
    var lista = rr[0], sel = rr[1] && rr[1].ativo ? rr[1] : null, assoc = {}; if (sel) sel.ids.forEach(function (id) { assoc[id] = 1; });
    if (!$('lojasView')) return;
    var tenho = {}; ((data && data.carimbos) || []).forEach(function (k) { tenho[k.loja_id] = (tenho[k.loja_id] || 0) + 1; });
    var com = lista.filter(function (s) { return s.lat != null; });
    $('cmsg').textContent = lista.length ? lista.length + (lista.length === 1 ? ' loja participante.' : ' lojas participantes.') + (com.length < lista.length && temMapa() ? ' ' + (lista.length - com.length) + ' ainda sem ponto no mapa.' : '') : 'As lojas participantes aparecem aqui assim que forem aprovadas.';
    var marcas = {};
    if (temMapa() && $('cmap')) {
      fecharLojas(); ui.mapa = criarMapa($('cmap'), CENTRO, 14);
      com.forEach(function (s) { marcas[s.id] = L.marker([s.lat, s.lng], { icon: pinIcon(s) }).addTo(ui.mapa).bindPopup('<b>' + esc(s.nome) + '</b>' + (s.endereco ? '<br>' + esc(s.endereco) : '') + (s.horario ? '<br>' + esc(horTxt(s)) : '') + (s.contato ? '<br>' + contatoLink(s.contato) : '') + (s.experiencia ? '<br><b>Experiência:</b> ' + esc(expTxt(s)) + expNota(s) : '') + '<br><a href="' + rota(s) + '" target="_blank" rel="noopener">Como chegar</a>'); });
      if (com.length) try { ui.mapa.fitBounds(L.latLngBounds(com.map(function (s) { return [s.lat, s.lng]; })), { padding: [40, 40], maxZoom: 16 }); } catch (e) {}
    }
    $('clista').innerHTML = lista.map(function (s) {
      var n = tenho[s.id] || 0;
      return '<div class="card loja"><div class="headrow" style="gap:10px">' + sigEl(s) + '<h3 style="margin:0 auto 0 0;font-size:17px">' + esc(s.nome) + '</h3>' + (assoc[s.id] ? seloAssoc(sel.entidade) : '') + (n ? '<span class="tag a">' + (n === 2 ? 'Visita e compra carimbadas' : 'Visita carimbada') + '</span>' : '') + '</div>' +
        (s.endereco ? '<p><b>Endereço</b> ' + esc(s.endereco) + '</p>' : '<p class="muted">Endereço ainda não informado.</p>') +
        (s.horario ? '<p><b>Horário</b> ' + esc(horTxt(s)) + '</p>' : '') +
        (s.contato ? '<p><b>Contato</b> ' + contatoLink(s.contato) + '</p>' : '') +
        (s.experiencia ? '<div class="exp"><b>Experiência no Circuito</b> <span data-exp="' + s.id + '">' + esc(expTxt(s)) + '</span>' + expNota(s) + '</div>' : '') +
        '<div class="btns">' + (marcas[s.id] ? '<button class="btn sm ghost" type="button" data-ver="' + s.id + '">Ver no mapa</button>' : '') + (s.endereco || s.lat != null ? '<a class="btn sm" href="' + rota(s) + '" target="_blank" rel="noopener" style="text-decoration:none">Como chegar</a>' : '') + '</div></div>';
    }).join('');
    traduzirExperienciasNaTela(lista);
    Array.prototype.forEach.call($('clista').querySelectorAll('[data-ver]'), function (b) { b.onclick = function () { var mk = marcas[b.dataset.ver]; if (!mk) return; ui.mapa.setView(mk.getLatLng(), 17); mk.openPopup(); $('cmap').scrollIntoView({ behavior: 'smooth', block: 'center' }); }; });
  }).catch(function (e) { if ($('cmsg')) $('cmsg').textContent = e.message; });
}
function abaCliente(v) {
  ui.aba = v; try { history.replaceState(null, '', location.pathname + (v === 'lojas' ? '#lojas' : '')); } catch (e) {}
  if (v !== 'lojas') fecharLojas();
  view.innerHTML = ''; render(); if (v !== 'lojas' && session && !data) refresh(true);
}
function rCliente() {
  Array.prototype.forEach.call(document.querySelectorAll('#abas [data-aba]'), function (b) { b.setAttribute('aria-pressed', String((ui.aba || 'pass') === b.dataset.aba)); });
  if (ui.aba === 'lojas') return rLojas();
  if (!session) return cAuth();
  if (!data) return carregando();
  cPass();
}
/* CPF: confere os dígitos verificadores (o banco confere de novo). */
function cpfValido(s) {
  s = digits(s);
  if (s.length !== 11 || /^(\d)\1{10}$/.test(s)) return false;
  var i, soma = 0;
  for (i = 0; i < 9; i++) soma += +s.charAt(i) * (10 - i);
  if (+s.charAt(9) !== (soma * 10) % 11 % 10) return false;
  soma = 0;
  for (i = 0; i < 10; i++) soma += +s.charAt(i) * (11 - i);
  return +s.charAt(10) === (soma * 10) % 11 % 10;
}
function cpfMascara(v) {
  var d = digits(v).slice(0, 11);
  return d.replace(/^(\d{3})(\d)/, '$1.$2').replace(/^(\d{3})\.(\d{3})(\d)/, '$1.$2.$3').replace(/\.(\d{3})(\d)/, '.$1-$2');
}
/* Entrada do passaporte: atalho para a empresa que caiu aqui em vez de abrir o painel dela. É só um link para /loja/. */
function cAuth() {
  cAuthCorpo(); premiosNaEntrada();
  try { if (!$('empAcesso')) view.insertAdjacentHTML('afterbegin', '<a class="empacesso" id="empAcesso" href="' + BASE + '/loja/"><span>É empresa participante?</span><b>Acesso da empresa ›</b></a>'); } catch (e) {}
}
function cAuthCorpo() {
  var novo = (ui.tab || 'novo') === 'novo';
  var tabs = segTabs(novo ? 'novo' : 'entrar', ['novo', 'Criar passaporte'], ['entrar', 'Já tenho']);
  var onTab = function (v) { ui.tab = v; render(); };
  var ar = (ui.pais || (LANG === 'es' ? 'AR' : 'BR')) === 'AR';
  if (novo && !ui.term) return termStep('cliente', tabs, onTab, function () { ui.term = true; render(); });
  if (!novo && ui.esqueci) return cEsqueci(ar);
  view.innerHTML = '<form class="card stack auth" id="f" novalidate><div><p class="eyebrow">Passaporte digital</p><h2 style="font-size:26px;font-weight:900">Sua rota começa aqui</h2>' +
    (temCodigo() ? '<p class="muted" style="margin:8px 0 0">Você leu o QR de uma loja. ' + (novo ? 'Crie seu passaporte' : 'Entre') + ' para pedir o carimbo.</p>' : '') + '</div>' + tabs +
    (novo ? '<label class="f" for="nome">Nome completo<input type="text" id="nome" autocomplete="name"></label>' : '') +
    '<div class="f" style="font-weight:600;font-size:14px">País<div class="seg paises" role="group" aria-label="País" style="margin-top:6px"><button type="button" data-pais="BR" aria-pressed="' + (ar ? 'false' : 'true') + '">' + BANDEIRA.br + ' Brasil</button><button type="button" data-pais="AR" aria-pressed="' + (ar ? 'true' : 'false') + '">' + BANDEIRA.ar + ' Argentina</button></div></div>' +
    (novo ? (ar ? '<label class="f" for="cpf">DNI<input type="tel" id="cpf" inputmode="numeric" placeholder="30.123.456" autocomplete="off" maxlength="10"></label>'
      : '<label class="f" for="cpf">CPF<input type="tel" id="cpf" inputmode="numeric" placeholder="000.000.000-00" autocomplete="off" maxlength="14"></label>') : '') +
    (ar ? '<label class="f" for="fone">Celular com WhatsApp<input type="tel" id="fone" inputmode="tel" placeholder="3756 123456" autocomplete="tel"><span class="hint" style="font-weight:400">Código de área + número, sem 0 e sem 15. Ex.: 3756 123456</span></label>'
      : '<label class="f" for="fone">WhatsApp com DDD<input type="tel" id="fone" inputmode="tel" placeholder="(55) 99999-9999" autocomplete="tel"></label>') +
    '<label class="f" for="pin">' + (novo ? 'Crie uma senha de 6 números' : 'Senha de 6 números') + '<input type="password" id="pin" inputmode="numeric" maxlength="6" autocomplete="off"></label>' +
    (novo ? '<div class="hint">Termo de uso aceito. Guarde sua senha: é com ela e o WhatsApp que você entra de novo.</div>' : '') +
    '<div class="err" id="err" role="alert"></div><button class="btn hot" type="submit">' + (novo ? 'Criar meu passaporte' : 'Entrar') + '</button>' +
    (novo ? '' : '<button class="link" type="button" id="esq" style="align-self:center">Esqueci minha senha</button>') + '</form>' +
    '<p class="muted" style="text-align:center;margin:14px 0 0;font-size:14px"><a href="/sobre/" style="color:inherit">' + (LANG === 'es' ? 'Conocé el Circuito do Comércio' : 'Conheça o Circuito do Comércio') + '</a></p>';
  Array.prototype.forEach.call(view.querySelectorAll('[data-auth]'), function (b) { b.onclick = function () { ui.esqueci = false; onTab(b.dataset.auth); }; });
  Array.prototype.forEach.call(view.querySelectorAll('[data-pais]'), function (b) { b.onclick = function () { ui.pais = b.dataset.pais; render(); }; });
  if ($('esq')) $('esq').onclick = function () { ui.esqueci = true; render(); };
  if (novo && !ar) $('cpf').addEventListener('input', function () { this.value = cpfMascara(this.value); });
  $('f').addEventListener('submit', function (e) {
    e.preventDefault();
    var d = digits($('fone').value), pin = $('pin').value.trim(), n = novo ? $('nome').value.trim() : '', cpf = novo ? digits($('cpf').value) : '';
    if (ar) { if (d.indexOf('54') === 0 && d.length > 10) d = d.slice(2); if (d.length === 11 && d.charAt(0) === '9') d = d.slice(1); if (d.charAt(0) === '0') d = d.slice(1); }
    else if (d.length > 11 && d.indexOf('55') === 0) d = d.slice(2);
    var err = novo && (n.length < 5 || n.indexOf(' ') < 0) ? 'Informe nome e sobrenome.' :
      novo && ar && (!/^\d{7,8}$/.test(cpf) || /^(\d)\1+$/.test(cpf)) ? 'DNI inválido. Confira os números.' : novo && !ar && !cpfValido(cpf) ? 'CPF inválido. Confira os 11 números.' :
      ar && d.length !== 10 ? 'Informe o celular com código de área, sem 0 e sem 15.' : !ar && (d.length < 10 || d.length > 11) ? 'Informe o WhatsApp com DDD.' : !/^\d{6}$/.test(pin) ? 'A senha precisa ter 6 números.' : '';
    if (ar) d = '549' + d;
    if (err) { $('err').textContent = err; return; }
    var form = e.target;
    lock(form, true);
    (novo ? rpc('cadastrar_cliente', { p_nome: n, p_whatsapp: d, p_senha: pin, p_termo: TERMO_V, p_cpf: cpf, p_pais: ar ? 'AR' : 'BR', p_publicidade: !!ui.publi }) : rpc('entrar_cliente', { p_whatsapp: d, p_senha: pin }))
      .then(function (r) { if (!r || r.erro || !r.token) throw new Error((r && r.erro) || 'Não foi possível entrar. Tente de novo.'); setToken(r.token); ui.term = false; return refresh(true); })
      .catch(function (x) { lock(form, false); $('err').textContent = x.message; });
  });
}
/* Esqueci a senha: o cliente prova quem é com o WhatsApp e o documento do cadastro e cria a senha nova na hora. */
function cEsqueci(ar) {
  view.innerHTML = '<form class="card stack auth" id="f" novalidate><div><p class="eyebrow">Passaporte digital</p><h2 style="font-size:26px;font-weight:900">Redefinir a senha</h2>' +
    '<p class="muted" style="margin:8px 0 0">Informe o WhatsApp do seu passaporte e o seu documento. Você cria uma senha nova na hora.</p></div>' +
    '<div class="f" style="font-weight:600;font-size:14px">País<div class="seg paises" role="group" aria-label="País" style="margin-top:6px"><button type="button" data-pais="BR" aria-pressed="' + (ar ? 'false' : 'true') + '">' + BANDEIRA.br + ' Brasil</button><button type="button" data-pais="AR" aria-pressed="' + (ar ? 'true' : 'false') + '">' + BANDEIRA.ar + ' Argentina</button></div></div>' +
    (ar ? '<label class="f" for="fone">Celular com WhatsApp<input type="tel" id="fone" inputmode="tel" placeholder="3756 123456" autocomplete="tel"></label><label class="f" for="cpf">DNI<input type="tel" id="cpf" inputmode="numeric" placeholder="30.123.456" autocomplete="off" maxlength="10"></label>'
      : '<label class="f" for="fone">WhatsApp com DDD<input type="tel" id="fone" inputmode="tel" placeholder="(55) 99999-9999" autocomplete="tel"></label><label class="f" for="cpf">CPF<input type="tel" id="cpf" inputmode="numeric" placeholder="000.000.000-00" autocomplete="off" maxlength="14"></label>') +
    '<label class="f" for="pin">Nova senha de 6 números<input type="password" id="pin" inputmode="numeric" maxlength="6" autocomplete="off"></label>' +
    '<div class="err" id="err" role="alert"></div><button class="btn hot" type="submit">Salvar nova senha</button><button class="link" type="button" id="esqV" style="align-self:center">Voltar</button></form>';
  Array.prototype.forEach.call(view.querySelectorAll('[data-pais]'), function (b) { b.onclick = function () { ui.pais = b.dataset.pais; render(); }; });
  if (!ar) $('cpf').addEventListener('input', function () { this.value = cpfMascara(this.value); });
  $('esqV').onclick = function () { ui.esqueci = false; render(); };
  $('f').addEventListener('submit', function (e) {
    e.preventDefault();
    var d = digits($('fone').value), doc = digits($('cpf').value), pin = $('pin').value.trim();
    if (ar) { if (d.indexOf('54') === 0 && d.length > 10) d = d.slice(2); if (d.length === 11 && d.charAt(0) === '9') d = d.slice(1); if (d.charAt(0) === '0') d = d.slice(1); }
    else if (d.length > 11 && d.indexOf('55') === 0) d = d.slice(2);
    var err = ar && d.length !== 10 ? 'Informe o celular com código de área, sem 0 e sem 15.' : !ar && (d.length < 10 || d.length > 11) ? 'Informe o WhatsApp com DDD.' :
      ar && !/^\d{7,8}$/.test(doc) ? 'DNI inválido. Confira os números.' : !ar && !cpfValido(doc) ? 'CPF inválido. Confira os 11 números.' : !/^\d{6}$/.test(pin) ? 'A senha precisa ter 6 números.' : '';
    if (ar) d = '549' + d;
    if (err) { $('err').textContent = err; return; }
    var form = e.target; lock(form, true);
    rpc('cliente_redefinir_senha', { p_whatsapp: d, p_doc: doc, p_senha: pin })
      .then(function (r) { if (!r || r.erro || !r.token) throw new Error((r && r.erro) || 'Não foi possível redefinir. Tente de novo.'); setToken(r.token); ui.esqueci = false; ui.tab = 'entrar'; toast('Senha nova criada. Você já está no seu passaporte.', 'ok'); return refresh(true); })
      .catch(function (x) { lock(form, false); $('err').textContent = x.message; });
  });
}
/* Trocar a senha estando logado (cliente e loja): pede a atual e a nova. */
function senhaForm(quem) {
  var cli = quem === 'cliente';
  return '<form class="stack senhaf" id="sf" style="gap:10px" novalidate><h3 style="margin:0">Trocar senha</h3>' +
    '<label class="f" for="sA">Senha atual<input type="password" id="sA" autocomplete="current-password"' + (cli ? ' inputmode="numeric" maxlength="6"' : '') + '></label>' +
    '<label class="f" for="sN">' + (cli ? 'Senha nova (6 números)' : 'Senha nova (6 ou mais caracteres)') + '<input type="password" id="sN" autocomplete="new-password"' + (cli ? ' inputmode="numeric" maxlength="6"' : ' maxlength="72"') + '></label>' +
    '<p class="err" id="sErr" role="alert"></p><button class="btn sm" type="submit" style="align-self:flex-start">Trocar a senha</button></form>';
}
function senhaFormLiga(quem) {
  var f = $('sf'); if (!f) return;
  f.onsubmit = function (e) {
    e.preventDefault(); var a = $('sA').value, n = $('sN').value, cli = quem === 'cliente', b = f.querySelector('button[type=submit]');
    var err = !a ? 'Informe a senha atual.' : cli && !/^\d{6}$/.test(n) ? 'A senha nova precisa ter 6 números.' : !cli && n.length < 6 ? 'A senha nova precisa ter pelo menos 6 caracteres.' : '';
    $('sErr').textContent = err; if (err) return;
    b.disabled = true;
    crpc(cli ? 'cliente_trocar_senha' : 'loja_trocar_senha', { p_atual: a, p_nova: n }).then(function () { b.disabled = false; $('sA').value = ''; $('sN').value = ''; toast('Senha trocada.', 'ok'); })
      .catch(function (x) { b.disabled = false; $('sErr').textContent = x.message; });
  };
}
/* A rota do passaporte para N carimbos por cupom. Até 5, um carimbo em cada curva (com 5, é o desenho de sempre);
   de 6 a 10, a mesma rota de 4 faixas, com os carimbos repartidos por igual ao longo dela. */
var ROTA_ROT = [-10, 7, -5, 11, -8, 9, -6, 8, -11, 6];
function rotaGeo(N) {
  N = N >= 3 && N <= 10 ? N : 5;
  var R = N <= 5 ? N - 1 : 4, segs = [], nodes = [], k, y;
  for (k = 0; k < R; k++) {
    y = 52 + 70 * k;
    var ini = k === 0 ? 'M40 52' : k % 2 ? 'M285 ' + (y - 35) + 'A35 35 0 0 1 250 ' + y : 'M35 ' + (y - 35) + 'A35 35 0 0 0 70 ' + y;
    var fim = k === R - 1 ? (k % 2 ? 'H40' : 'H280') : k % 2 ? 'H70A35 35 0 0 0 35 ' + (y + 35) : 'H250A35 35 0 0 1 285 ' + (y + 35);
    segs.push([ini + fim, k === R - 1 ? '#f7a823' : k % 2 ? '#f0532d' : '#1d2a44']);
  }
  if (N <= 5) {
    nodes.push([40, 52]);
    for (k = 0; k < R - 1; k++) nodes.push([k % 2 ? 35 : 285, 87 + 70 * k]);
    nodes.push([(R - 1) % 2 ? 40 : 280, 52 + 70 * (R - 1)]);
  } else {
    var P = [], x0 = 40;   /* pedaços da rota em ordem: retas e meias-voltas de raio 35 */
    for (k = 0; k < R; k++) {
      y = 52 + 70 * k;
      var vai = k % 2 === 0, x1 = k === R - 1 ? (vai ? 280 : 40) : (vai ? 250 : 70);
      P.push({ l: Math.abs(x1 - x0), x0: x0, x1: x1, y: y });
      if (k < R - 1) { P.push({ l: Math.PI * 35, cx: x1, cy: y + 35, d: vai ? 1 : -1 }); x0 = x1; }
    }
    var L = P.reduce(function (a, p) { return a + p.l; }, 0);
    for (var i = 0; i < N; i++) {
      var t = L * i / (N - 1), j = 0;
      while (j < P.length - 1 && t > P[j].l) { t -= P[j].l; j++; }
      var p = P[j];
      if (p.cx == null) nodes.push([Math.round(p.x0 + (p.x1 - p.x0) * Math.min(1, t / p.l)), p.y]);
      else { var a = -Math.PI / 2 + p.d * t / 35; nodes.push([Math.round(p.cx + 35 * Math.cos(a)), Math.round(p.cy + 35 * Math.sin(a))]); }
    }
  }
  return { n: N, h: 90 + 70 * (R - 1), segs: segs, nodes: nodes };
}
function routeSvg(slots, fresh, N) {
  var G = rotaGeo(N), segs = G.segs, NODES = G.nodes;
  var o = '<svg class="route" viewBox="0 0 320 ' + G.h + '" role="img" aria-label="Passaporte com ' + slots.length + ' de ' + G.n + ' carimbos">';
  segs.forEach(function (s) { o += '<path d="' + s[0] + '" fill="none" stroke="' + s[1] + '" stroke-width="7" stroke-linecap="round"/>'; });
  NODES.forEach(function (p, i) {
    var st = slots[i];
    if (!st) {
      o += '<circle cx="' + p[0] + '" cy="' + p[1] + '" r="25" fill="#fff" stroke="' + (i === G.n - 1 ? '#f7a823' : '#b9b29f') + '" stroke-width="2" stroke-dasharray="4 4"/>' +
        (i === G.n - 1 ? '<polygon points="' + starPts(p[0], p[1] + 1, 13, 5.5) + '" fill="#f7a823"/>' : '<text x="' + p[0] + '" y="' + (p[1] + 6) + '" text-anchor="middle" font-size="17" fill="#b9b29f">' + (i + 1) + '</text>');
      return;
    }
    var col = st.tipo === 'compra' ? '#f0532d' : '#1d2a44', rot = ROTA_ROT[i % ROTA_ROT.length];
    o += '<g class="stamp' + (i >= slots.length - fresh ? ' new' : '') + '"><g transform="rotate(' + rot + ' ' + p[0] + ' ' + p[1] + ')">' +
      '<circle cx="' + p[0] + '" cy="' + p[1] + '" r="27" fill="#fff" stroke="' + col + '" stroke-width="3"/>' +
      (st.logo
        ? '<clipPath id="cl' + i + '"><circle cx="' + p[0] + '" cy="' + p[1] + '" r="23"/></clipPath><image href="' + esc(st.logo) + '" x="' + (p[0] - 23) + '" y="' + (p[1] - 23) + '" width="46" height="46" preserveAspectRatio="xMidYMid slice" clip-path="url(#cl' + i + ')"/>'
        : '<circle cx="' + p[0] + '" cy="' + p[1] + '" r="21" fill="none" stroke="' + col + '" stroke-width="1" stroke-dasharray="2 3"/>' +
          '<text x="' + p[0] + '" y="' + (p[1] + 2) + '" text-anchor="middle" font-size="14" fill="' + col + '">' + esc(st.sigla) + '</text>' +
          '<text x="' + p[0] + '" y="' + (p[1] + 13) + '" text-anchor="middle" font-size="6.5" fill="' + col + '" letter-spacing=".5">' + (st.tipo === 'compra' ? 'COMPRA' : 'VISITA') + '</text>') +
      '</g></g>';
  });
  return o + '</svg>';
}
/* ===== Prêmios em destaque: uma faixa curta no topo e a lista completa numa janela ===== */
var reais = function (v) { return brl(v).replace(/,00$/, ''); };
var PREMIO_ICO = '<svg viewBox="0 0 24 24" width="26" height="26" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="9" width="18" height="12" rx="2"/><path d="M3 13h18M12 9v12M12 9c-1.500-4-6-4-6-1.500S9 9 12 9zm0 0c1.500-4 6-4 6-1.500S15 9 12 9z"/></svg>';
function premiosResumoDe(ps) {         /* soma a partir da lista que o passaporte já recebe */
  var r = { total: 0, vales: 0, brindes: 0, lojas: 0, premios: (ps || []).length }, lj = {};
  (ps || []).forEach(function (s) { (s.vales || []).forEach(function (v) { if (v.valor == null) r.brindes++; else { r.vales++; r.total += Number(v.valor) || 0; } if (v.loja) lj[v.loja] = 1; }); (s.lojas || []).forEach(function (n) { lj[n] = 1; }); });
  r.lojas = Object.keys(lj).length; return r;
}
function premiosFrase(r) {             /* [linha forte, brindes (também em destaque), linha fina] */
  if (!r || !(r.vales + r.brindes)) return null;
  var forte = r.total > 0 ? reais(r.total) + ' em vale\u2011compras' :      /* hífen que não quebra a linha */ r.brindes + (r.brindes === 1 ? ' brinde no sorteio' : ' brindes no sorteio');
  var mais = r.total > 0 && r.brindes ? '+ ' + r.brindes + (r.brindes === 1 ? ' brinde' : ' brindes') : '';
  var fina = r.lojas ? r.lojas + (r.lojas === 1 ? ' loja' : ' lojas') : '';
  return [forte, mais, fina];
}
function premiosTxt(f, antes) {        /* vale-compras e brindes com o mesmo peso; o número de lojas em letra menor */
  return '<span class="premt"><b>' + (antes || '') + f[0] + '</b>' + (f[1] || f[2] ? '<span class="prem2"><span class="prem2i">' + (f[1] ? '<span class="premb">' + f[1] + '</span>' : '') +
    (f[2] ? '<small>' + f[2] + '</small>' : '') + '</span></span>' : '') + '</span>';      /* o "·" entre os dois é do CSS: some quando a linha quebra */
}
function premiosAlvo(r) { return !r || !(r.vales + r.brindes) ? '' : r.total > 0 ? 'a ' + reais(r.total) + ' em prêmios' : 'aos prêmios'; }
function abrirPremios() {
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><p class="eyebrow" style="margin:0">Sorteio</p><h2>Prêmios desta edição</h2>' +
    '<ul class="log">' + data.premios.map(function (s) { return '<li><span class="sig">' + s.ordem + 'º</span><span class="who"><b>' + ord(s.ordem) + '</b><br><span class="muted">' + s.qtd + (s.qtd === 1 ? ' item' : ' itens') + '</span>' + ((s.vales || []).length ? s.vales.map(function (v) { return '<br><span class="muted">' + oferta(v) + ' · ' + esc(v.loja || '') + '</span>'; }).join('') : (s.lojas || []).length ? '<br><span class="muted">Oferecido por ' + s.lojas.map(esc).join(' · ') + '</span>' : '') + '</span>' + (s.sorteado ? '<span class="pill g">Sorteado</span>' : '') + '</li>'; }).join('') + '</ul>' +
    '<p class="muted" style="margin:10px 0 0">Cada passaporte completo é um cupom no sorteio. Cada brinde ou vale-compras é retirado na loja que o ofereceu. Os vale-compras não se somam.</p>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
}
/* Tela de entrada (antes do cadastro): só os números, como motivo para se cadastrar. */
function premiosNaEntrada() {
  var poe = function () {
    var f = premiosFrase(ui.premR); if (!f || $('premEnt') || MODE !== 'cliente' || token) return;
    view.insertAdjacentHTML('afterbegin', '<div class="premio ent" id="premEnt">' + PREMIO_ICO + premiosTxt(f, 'Concorra a ') + '</div>');
  };
  if (ui.premR !== undefined) { poe(); return; }
  ui.premR = null;
  rpc('premios_resumo').then(function (r) { ui.premR = r; poe(); }).catch(function () {});
}
/* Experiências: o que só a loja física oferece. Faixa fina no passaporte e lista numa janela. */
function expLista() { return (ui.expL || []).filter(function (l) { return l.experiencia; }); }
function expFaixaHtml() {
  var n = expLista().length; if (!n) return '';
  return '<button class="premio exp" type="button" id="expVer">' + EXP_ICO + '<span class="premt"><b>' + n + (n === 1 ? ' experiência nas lojas' : ' experiências nas lojas') + '</b><small>O que só a loja física oferece</small></span><span class="premv">Ver</span></button>';
}
function expFaixaLiga() {
  if ($('expVer')) $('expVer').onclick = abrirExpCliente;
  if (ui.expL !== undefined) return;
  ui.expL = null;
  rpc('lojas_publicas').then(function (l) {
    ui.expL = l || []; if ($('expFaixa')) { $('expFaixa').innerHTML = expFaixaHtml(); if ($('expVer')) $('expVer').onclick = abrirExpCliente; }
    try { proxPoe(); } catch (e) {}
  }).catch(function () { ui.expL = undefined; });
}
function abrirExpCliente() {
  var ls = expLista().slice().sort(function (a, b) { return String(a.nome).localeCompare(String(b.nome)); });
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><p class="eyebrow" style="margin:0">Só na loja física</p><h2>Experiências do Circuito</h2>' +
    '<p class="muted" style="margin:0">O que as lojas preparam para quem visita nos dias do Circuito.</p>' +
    '<div class="hist">' + ls.map(function (l) { return '<div class="histi"><b>' + esc(l.nome) + '</b><span><span data-exp="' + l.id + '">' + esc(expTxt(l)) + '</span>' + expNota(l) + '</span>' + (l.endereco ? '<span class="muted">' + esc(l.endereco) + '</span>' : '') + '</div>'; }).join('') + '</div>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  traduzirExperienciasNaTela(ls);
}
/* Próxima parada: depois de um carimbo, o passaporte indica até 3 lojas que a pessoa ainda não visitou.
   Regra igual para todas as lojas: as 2 mais próximas da última loja carimbada (pelo ponto no mapa) e 1 sorteada entre as demais,
   para que loja afastada ou sem ponto no mapa também seja indicada. Nenhuma loja escolhe nem paga para aparecer.
   Usa só o que o passaporte já carregou (lista pública de lojas e carimbos da pessoa): nada é enviado nem gravado.
   Qualquer falha esconde o cartão, sem afetar o passaporte. */
var PROX_N = 3;
function proxSemente() {
  var s = '';
  try { s = sessionStorage.getItem('cc-prox-sorte') || ''; if (!s) { s = String(Math.random()).slice(2, 12); sessionStorage.setItem('cc-prox-sorte', s); } } catch (e) {}
  if (!s) s = ui.proxS = ui.proxS || String(Math.random()).slice(2, 12);
  return s;
}
function proxHash(t) { var h = 2166136261, i; for (i = 0; i < t.length; i++) { h ^= t.charCodeAt(i); h = Math.imul(h, 16777619); } h ^= h >>> 15; h = Math.imul(h, 2246822507); h ^= h >>> 13; return h >>> 0; }
function proxDist(a, b) {                           /* metros, em linha reta */
  var r = Math.PI / 180, dLa = (b.lat - a.lat) * r, dLo = (b.lng - a.lng) * r;
  var x = Math.sin(dLa / 2) * Math.sin(dLa / 2) + Math.cos(a.lat * r) * Math.cos(b.lat * r) * Math.sin(dLo / 2) * Math.sin(dLo / 2);
  return 2 * 6371000 * Math.asin(Math.min(1, Math.sqrt(x)));
}
function proxDistTxt(m) { return m < 950 ? 'cerca de ' + Math.max(50, Math.round(m / 50) * 50) + ' m' : 'cerca de ' + (Math.round(m / 100) / 10).toFixed(1).replace('.', ',') + ' km'; }
function proxTemPonto(l) { return !!l && typeof l.lat === 'number' && typeof l.lng === 'number' && isFinite(l.lat) && isFinite(l.lng); }
function proxEscolhe() {
  var lojas = ui.expL, mine = (data && data.carimbos) || [];
  if (!lojas || !lojas.length || !mine.length || !data.edicao || !data.edicao.aberta) return null;
  var tenho = {}, esp = {}, porId = {};
  mine.forEach(function (k) { tenho[k.loja_id] = 1; });
  (data.leituras || []).forEach(function (p) { esp[p.loja] = 1; });   /* pedido aguardando a loja: a pessoa já está nela */
  lojas.forEach(function (l) { porId[l.id] = l; });
  var ult = porId[mine[mine.length - 1].loja_id], ref = proxTemPonto(ult) ? ult : null;
  var cand = lojas.filter(function (l) { return l && l.id && !tenho[l.id] && !esp[l.nome]; });
  if (!cand.length) return null;
  var perto = !ref ? [] : cand.filter(proxTemPonto).map(function (l) { return { l: l, d: proxDist(ref, l) }; })
    .sort(function (a, b) { return a.d - b.d || String(a.l.nome).localeCompare(String(b.l.nome)); }).slice(0, PROX_N - 1);
  var ja = {}; perto.forEach(function (x) { ja[x.l.id] = 1; });
  var sem = proxSemente() + '|' + mine.length + '|';   /* o sorteio muda a cada carimbo novo e a cada visita, e não a cada atualização da tela */
  var resto = cand.filter(function (l) { return !ja[l.id]; }).map(function (l) { return { l: l, d: ref && proxTemPonto(l) ? proxDist(ref, l) : null, s: proxHash(sem + l.id) }; })
    .sort(function (a, b) { return a.s - b.s || String(a.l.id).localeCompare(String(b.l.id)); }).slice(0, PROX_N - perto.length);
  return { ref: ref, perto: perto, resto: resto };
}
var PROX_ICO = '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 21s-6.500-5.600-6.500-10.500a6.500 6.500 0 0 1 13 0C18.500 15.400 12 21 12 21z"/><circle cx="12" cy="10.500" r="2.200"/></svg>';
/* devolve o cartão (abaixo do passaporte) e o atalho (dentro do passaporte, que rola a tela até o cartão) */
function proxPartes() {
  try {
    var p = proxEscolhe(); if (!p) return { card: '', atalho: '' };
    var itens = p.perto.concat(p.resto), n = itens.length; if (!n) return { card: '', atalho: '' };
    var regra = p.ref && p.perto.length === PROX_N - 1 && p.resto.length === 1
      ? 'As 2 mais perto de <b>' + esc(p.ref.nome) + '</b> e 1 sorteada entre as demais. Nenhuma loja paga para aparecer aqui.'
      : 'Lojas que você ainda não visitou. Nenhuma loja paga para aparecer aqui.';
    return {
      atalho: '<button class="proxa" type="button" id="proxIr">' + PROX_ICO + '<span>Próxima parada: veja ' + n + (n === 1 ? ' loja' : ' lojas') + '</span><i aria-hidden="true">↓</i></button>',
      card: '<div class="card prox"><p class="eyebrow" style="margin:0">Próxima parada</p><h3>Lojas para o seu próximo carimbo</h3><ul class="proxl">' +
        itens.map(function (x) {
          var l = x.l;
          return '<li>' + sigEl(l) + '<div class="proxt"><b>' + esc(l.nome) + '</b>' + (l.endereco ? '<span class="muted">' + esc(l.endereco) + '</span>' : '') + (x.d != null ? '<span class="proxd">' + proxDistTxt(x.d) + '</span>' : '') + '</div>' +
            (l.endereco || proxTemPonto(l) ? '<a class="btn sm" href="' + esc(rota(l)) + '" target="_blank" rel="noopener" style="text-decoration:none">Como chegar</a>' : '') + '</li>';
        }).join('') + '</ul><p class="muted proxr">' + regra + '</p><button class="link" type="button" id="proxTodas">Ver todas as lojas</button></div>'
    };
  } catch (e) { return { card: '', atalho: '' }; }
}
function proxLiga() {
  if ($('proxTodas')) $('proxTodas').onclick = function () { abaCliente('lojas'); try { window.scrollTo(0, 0); } catch (e) {} };
  if ($('proxIr')) $('proxIr').onclick = function () { var c = $('proxFaixa'); if (!c) return; try { c.scrollIntoView({ behavior: 'smooth', block: 'center' }); } catch (e) { c.scrollIntoView(); } };
}
function proxPoe() { var p = proxPartes(); if ($('proxFaixa')) $('proxFaixa').innerHTML = p.card; if ($('proxAtalho')) $('proxAtalho').innerHTML = p.atalho; proxLiga(); }
function cPass() {
  var me = data.cliente, ed = data.edicao, mine = data.carimbos, RG = regra(ed), N = RG.n, val = carimbosQueValem(mine, RG), done = Math.floor(val.length / N), slots = val.slice(done * N);
  var px = proxPartes(), fim = edEncerrada(ed), LQ = edLiquida(ed) && !fim;      /* LQ: edição da Liquida, sem carimbos; o passaporte dá lugar ao convite para a vitrine */
  var h = '<div class="cols"><div class="stack">' + appConviteHtml();   /* convite para instalar: primeira coisa da tela */
  if (fim) h += fimClienteHtml(val.length, data.cupons.length, data.premios, data.ganhos, N);
  h += (data.ganhos || []).map(function (g, i) { return '<div class="won"><div><small>Parabéns!</small><b>Você ganhou o ' + ord(g.ordem) + '</b><span>' + g.vales.length + ' vale-compras · cupom nº ' + pad(g.numero) + '</span></div><button class="btn sm" type="button" data-ganho="' + i + '">Ver comprovante</button></div>'; }).join('');
  h += data.leituras.map(function (p) { return '<div class="wait"><div><b>Aguardando ' + esc(p.loja) + '</b><br><span class="muted">Mostre esta tela no balcão. A loja confirma seu carimbo com um clique.</span></div><button class="link" type="button" data-cancel="' + p.id + '">Cancelar</button></div>'; }).join('');
  if (ui.cTeste === undefined) { ui.cTeste = null; crpc('cliente_teste').then(function (v) { ui.cTeste = !!(v && v.teste); if (ui.cTeste) render(); }).catch(function () {}); }
  if (ui.cTeste) h += '<div class="wait"><div><b>Passaporte de teste</b><br><span class="muted">Este cadastro é de teste e não carimba no Circuito. Use para ver a vitrine de ofertas das lojas de teste.</span></div><a class="btn sm" href="' + BASE + '/liquida/" style="text-decoration:none">Abrir vitrine</a></div>';
  var premR = premiosResumoDe(data.premios), premF = premiosFrase(premR), premA = premiosAlvo(premR), falta = N - slots.length;
  if (!LQ && premF && !(fim && !data.cupons.length)) h += '<button class="premio" type="button" id="premVer">' + PREMIO_ICO + premiosTxt(premF) + '<span class="premv">Ver prêmios</span></button>';
  if (LQ) h += '<div class="pass"><div class="pass-head"><div><p class="eyebrow" style="margin:0 0 4px">Liquida · vitrine de ofertas</p><h2>' + esc(me.nome.split(' ')[0]) + ', <i>aproveite as ofertas</i></h2></div><span class="pill pine">' + esc(ed.nome) + '</span></div>' +
    '<div class="liqed"><b>Nesta edição não há carimbos.</b><span>As lojas participantes estão com ofertas na vitrine, ' + edDays(ed) + '. Seu passaporte volta na próxima edição do Circuito.</span></div>' +
    '<div class="pass-foot"><a class="btn hot" href="' + BASE + '/liquida/" style="text-decoration:none;text-align:center">Ver as ofertas</a></div></div>';
  if (!LQ) h += '<div id="expFaixa">' + expFaixaHtml() + '</div>';
  if (!LQ) h += '<div class="pass"><div class="pass-head"><div><p class="eyebrow" style="margin:0 0 4px">Passaporte nº ' + (done + 1) + '</p><h2>' + esc(me.nome.split(' ')[0]) + ', <i>siga a rota</i></h2></div><span class="pill pine">' + esc(ed.nome) + '</span></div>' +
    '<div id="proxAtalho">' + px.atalho + '</div>' +
    routeSvg(slots, ui.fresh, N) +
    '<div class="progress"><div><b>' + slots.length + ' de ' + N + '</b><div class="muted">' + (fim ? 'Edição encerrada' : slots.length ? (premA ? (falta === 1 ? 'Falta 1 carimbo para concorrer ' : 'Faltam ' + falta + ' carimbos para concorrer ') + premA : 'Faltam ' + falta + ' para o cupom') : premA ? 'Junte ' + N + ' carimbos e concorra ' + premA : 'Leia o QR de uma loja para começar') + '</div></div></div>' +
    '<div class="pass-foot">' + (ed.aberta
      ? '<div class="stack" style="gap:12px"><button class="btn hot" type="button" id="scan">Ler QR Code da loja</button><div class="hint"><form class="inline" id="cf"><label class="f" for="cod" style="font-weight:400">Ou digite o código da loja<input type="text" id="cod" maxlength="8" autocomplete="off" style="text-transform:uppercase"></label><button class="btn sm" type="submit" style="height:50px">Pedir carimbo</button></form></div></div>'
      : fim ? '<button class="btn" type="button" disabled>Edição encerrada</button>'
      : '<button class="btn" type="button" disabled>Carimbos liberados ' + edDays(ed) + '</button>') + '</div></div>';
  if (data.cupons.length) h += '<div class="stack" style="gap:8px">' + data.cupons.map(function (k) { return '<div class="ticket"><div><small>Cupom do sorteio</small><b>Nº ' + pad(k.numero) + '</b></div><span style="margin-left:auto;font-size:13px;font-weight:600;text-align:right">Concorrendo<br>desde ' + hhmm(k.em) + '</span></div>'; }).join('') + '</div>';
  if (!LQ) h += '<div id="proxFaixa">' + px.card + '</div>';
  h += (LQ ? '' : '<div class="card"><h3>Seus carimbos</h3>' + (RG.visita ? '' : '<p class="muted" style="margin:0 0 8px">Nesta edição só a compra vale carimbo. As visitas ficam registradas.</p>') + (mine.length ? '<ul class="log">' + mine.slice().reverse().map(function (x) { return '<li>' + sigEl(x, x.tipo) + '<span class="who">' + esc(x.loja) + '</span><span class="pill ' + (x.tipo === 'compra' ? 'o' : '') + '">' + x.tipo + '</span><time>' + hhmm(x.em) + '</time></li>'; }).join('') + '</ul>' : '<p class="muted" style="margin:0">Nenhum carimbo ainda.</p>') + '</div>') +
    '<div class="btns" style="gap:16px"><button class="link" type="button" id="meusDados">Meus dados</button><button class="link" type="button" id="out">Sair de ' + esc(fone(me.whatsapp)) + '</button></div></div>' +
    '<aside class="stack">' + (LQ ? '<div class="card"><p class="eyebrow">Como funciona</p><h2>Ofertas das lojas da cidade</h2><ol class="steps">' +
      '<li><div><b>Veja as ofertas</b><span class="muted">Cada loja participante mostra as suas na vitrine.</span></div></li>' +
      '<li><div><b>Fale com a loja</b><span class="muted">Pelo WhatsApp, direto da oferta. Nada é pago pelo site.</span></div></li>' +
      '<li><div><b>Compre na loja</b><span class="muted">Você retira e paga na própria loja.</span></div></li></ol>' +
      '<button class="link" type="button" id="vt" style="padding-left:0;margin-top:8px">Ver termo de uso</button></div>' : '<div class="card"><p class="eyebrow">Como funciona</p><h2>' + NUM_EXT[N] + ' carimbos, um cupom</h2><ol class="steps">' +
    '<li><div><b>Leia o QR da loja</b><span class="muted">Cada loja participante tem um cartaz com QR Code.</span></div></li>' +
    '<li><div><b>A loja confirma</b><span class="muted">Seu nome aparece no painel da loja, que confirma com um clique.</span></div></li>' +
    (RG.visita ? '<li><div><b>Comprou, carimbo em dobro</b><span class="muted">Visita vale 1 carimbo. Visita com compra vale 2.</span></div></li>'
      : '<li><div><b>Comprou, carimbou</b><span class="muted">Só a compra vale carimbo. A visita fica registrada, mas não conta.</span></div></li>') +
    '<li><div><b>Completou, está concorrendo</b><span class="muted">Com ' + N + ' carimbos o cupom numerado sai na hora e vai para o sorteio da entidade da cidade.</span></div></li></ol></div>' +
    '<div class="card"><h3>Regras</h3><p class="muted" style="margin:0">' + regraFrase(RG) + ' Os carimbos só funcionam nos dias do Circuito. Carimbos que passam de ' + N + ' já contam para o passaporte seguinte.</p><button class="link" type="button" id="vt" style="padding-left:0;margin-top:8px">Ver termo de uso</button></div>') +
    '<div class="card"><h3>Novidades e ofertas</h3><label class="chk" for="cpub"><input type="checkbox" id="cpub"><span>Quero receber no WhatsApp novidades, ofertas e promoções do Circuito. É opcional e não muda em nada a sua participação. Pode desmarcar quando quiser.</span></label><p class="muted" id="cpubm" style="margin:6px 0 0" aria-live="polite"></p></div></aside></div>';
  view.innerHTML = h; ui.fresh = 0;
  $('out').onclick = sair; $('vt').onclick = function () { showTerm('cliente'); };
  if ($('premVer')) $('premVer').onclick = abrirPremios;
  expFaixaLiga(); proxLiga();
  $('meusDados').onclick = function () { abrirMeusDados('cliente'); }; appConviteLiga();
  if ($('cpub')) {
    crpc('cliente_publicidade').then(function (r) { if ($('cpub')) $('cpub').checked = !!(r && r.publicidade); }).catch(function () {});
    $('cpub').onchange = function () {
      var on = $('cpub').checked; $('cpub').disabled = true;
      crpc('cliente_publicidade', { p_on: on })
        .then(function () { $('cpubm').textContent = on ? 'Autorização registrada.' : 'Autorização cancelada.'; })
        .catch(function (e) { $('cpub').checked = !on; $('cpubm').textContent = e.message; })
        .then(function () { if ($('cpub')) $('cpub').disabled = false; });
    };
  }
  if ($('scan')) $('scan').onclick = abrirScan;
  Array.prototype.forEach.call(view.querySelectorAll('[data-ganho]'), function (b) { b.onclick = function () { var g = data.ganhos[+b.dataset.ganho]; var cs = []; mine.forEach(function (k) { if (k.tipo === 'compra' && cs.indexOf(k.loja) < 0) cs.push(k.loja); }); cs.sort(); abrirDoc({ edicao: ed.nome, nome: me.nome, whatsapp: me.whatsapp, numero: g.numero, ordem: g.ordem, sorteado_em: g.sorteado_em, vales: g.vales, compras: cs }); }; });
  if ($('cf')) $('cf').addEventListener('submit', function (e) { e.preventDefault(); var c = $('cod').value.trim(); if (c.length < 3) { toast('Digite o código que aparece no cartaz da loja.', 'bad'); return; } pedir(c); });
  Array.prototype.forEach.call(view.querySelectorAll('[data-cancel]'), function (b) { b.onclick = function () { act(function () { return crpc('cancelar_leitura', { p_id: +b.dataset.cancel }); }); }; });
}

/* ====================== LOJA ====================== */
function rLoja() {
  if (!session) { admNavTira(); return lAuth(); }
  if (!data) return carregando();
  lPainel();
}
function lojaCampos() {
  return '<label class="f" for="lnome">Nome da loja<input type="text" id="lnome" autocomplete="organization"></label><label class="f" for="lcnpj">CNPJ<input type="text" id="lcnpj" inputmode="numeric" placeholder="00.000.000/0000-00"></label>' +
    '<label class="f" for="lresp">Responsável<input type="text" id="lresp" autocomplete="name"></label><label class="f" for="lmail">E-mail de contato<input type="email" id="lmail" autocomplete="email"></label>' + mapaCampos() + '<label class="f" for="llogo">Logotipo da loja (vira o carimbo no passaporte)<input type="file" id="llogo" accept="image/*"></label><div class="prev" id="lprev"></div>';
}
function lojaLigar() {
  ui.logo = null; mapaLigar();
  $('llogo').onchange = function (e) { readLogo(e.target.files[0], function (d) { ui.logo = d; $('lprev').innerHTML = d ? '<img class="sig" src="' + d + '" alt=""><span>Assim o carimbo aparece para o cliente.</span>' : '<span class="err">Não foi possível ler a imagem. Tente um PNG ou JPG.</span>'; }); };
}
var cnpjLimpo = function (s) { return String(s || '').replace(/[^0-9A-Za-z]/g, '').toUpperCase(); };
function lojaLer() {
  var n = $('lnome').value.trim(), cnpj = cnpjLimpo($('lcnpj').value), resp = $('lresp').value.trim(), mail = $('lmail').value.trim().toLowerCase(), pass = $('pass').value;
  var err = n.length < 3 ? 'Informe o nome da loja.' : cnpj.length !== 14 ? 'O CNPJ precisa ter 14 caracteres.' : resp.length < 3 ? 'Informe o responsável.' : !/^\S+@\S+\.\S+$/.test(mail) ? 'Informe um e-mail de contato válido.' : '';
  var M = mapaLer(); err = err || M.err || (!ui.logo ? 'Envie o logotipo da loja.' : pass.length < 6 ? 'A senha precisa ter pelo menos 6 caracteres.' : '');
  var args = { p_nome: n, p_cnpj: cnpj, p_responsavel: resp, p_email: mail, p_senha: pass, p_logo: ui.logo, p_termo: TERMO_V };
  for (var k in M.args) args[k] = M.args[k];
  return { err: err, args: args };
}
/* Funcionário entra com o CNPJ da loja e o código pessoal de 6 números que o responsável entregou. */
function lAuthEquipe() {
  view.innerHTML = '<form class="card stack auth" id="f" novalidate><div><p class="eyebrow">Painel da loja · equipe</p><h2 style="font-size:24px;font-weight:900">Entre com o seu código</h2>' +
    '<p class="muted" style="margin:8px 0 0">O código de 6 números é pessoal: quem entrega é o responsável pela loja.</p></div>' +
    '<label class="f" for="cnpj">CNPJ da loja<input type="text" id="cnpj" inputmode="numeric" placeholder="00.000.000/0000-00" autocomplete="username"></label>' +
    '<label class="f" for="cod">Seu código<input type="password" id="cod" inputmode="numeric" maxlength="6" autocomplete="current-password"></label>' +
    '<div class="err" id="err" role="alert"></div><button class="btn" type="submit">Entrar</button><button class="link" type="button" id="lEqV" style="align-self:center">Sou o responsável: entrar com a senha da loja</button></form>';
  $('lEqV').onclick = function () { ui.lEq = false; render(); };
  $('f').addEventListener('submit', function (e) {
    e.preventDefault(); var cnpj = cnpjLimpo($('cnpj').value), cod = $('cod').value.trim();
    var err = cnpj.length !== 14 ? 'O CNPJ precisa ter 14 caracteres.' : !/^\d{6}$/.test(cod) ? 'O código tem 6 números.' : '';
    if (err) { $('err').textContent = err; return; }
    var form = e.target; lock(form, true);
    rpc('entrar_funcionario', { p_cnpj: cnpj, p_codigo: cod }).then(function (r) { if (!r || r.erro || !r.token) throw new Error((r && r.erro) || 'Não foi possível entrar.'); try { localStorage.setItem('cc-equipe', '1'); } catch (e) {} setToken(r.token); ui.lEq = false; return refresh(true); })
      .catch(function (x) { lock(form, false); $('err').textContent = x.message; });
  });
}
function lAuth() {
  if (LOJAS_FECHADAS) ui.tab = 'entrar';
  var novo = ui.tab === 'novo';
  var tabs = LOJAS_FECHADAS ? '<div class="hint" id="lojasFech" style="margin:0"><b>O cadastro de empresas desta edição está encerrado.</b> Se a sua loja já participa, entre com o CNPJ e a senha. Para a próxima edição, fale com a administração: <a href="https://wa.me/' + FAQ_ZAP + '" target="_blank" rel="noopener">WhatsApp ' + FAQ_ZAP_TXT + '</a>.</div>'
    : segTabs(novo ? 'novo' : 'entrar', ['entrar', 'Entrar'], ['novo', 'Cadastrar loja']);
  var onTab = function (v) { ui.tab = v; render(); };
  if (novo && !ui.term) return termStep('loja', tabs, onTab, function () { ui.term = true; render(); });
  if (ui.lEq == null) ui.lEq = /[?&]equipe(=|&|$)/.test(location.search);      /* quem chega pelo endereço da equipe já cai na entrada com código */
  if (!novo && ui.lEq && equipeAqui()) return lAuthEquipe();
  view.innerHTML = '<form class="card stack auth" id="f" novalidate><div><p class="eyebrow">Painel da loja</p><h2 style="font-size:24px;font-weight:900">' + (novo ? 'Cadastre sua empresa' : 'Entre para confirmar carimbos') + '</h2></div>' + tabs +
    (novo ? lojaCampos() : '<label class="f" for="cnpj">CNPJ<input type="text" id="cnpj" inputmode="numeric" placeholder="00.000.000/0000-00" autocomplete="username"></label>') +
    '<label class="f" for="pass">' + (novo ? 'Crie uma senha (mínimo 6 caracteres)' : 'Senha') + '<input type="password" id="pass" autocomplete="' + (novo ? 'new-password' : 'current-password') + '"></label>' +
    (novo ? '<div class="hint">Você vai entrar no painel com o CNPJ e esta senha.</div>' : '<button class="link" type="button" id="lEsq" style="align-self:flex-start;padding-left:0">Esqueci a senha</button>') +
    '<div class="err" id="err" role="alert"></div><button class="btn" type="submit">' + (novo ? 'Cadastrar loja' : 'Entrar') + '</button>' +
    (!novo && equipeAqui() ? '<button class="link" type="button" id="lEq" style="align-self:center">Sou da equipe: entrar com meu código</button>' : '') + '</form>' +
    '<p class="muted" style="text-align:center;margin:14px 0 0;font-size:14px"><a href="/sobre/" style="color:inherit">Conheça o Circuito do Comércio</a></p>';
  if ($('lEq')) $('lEq').onclick = function () { ui.lEq = true; render(); };
  Array.prototype.forEach.call(view.querySelectorAll('[data-auth]'), function (b) { b.onclick = function () { onTab(b.dataset.auth); }; });
  if (novo) lojaLigar();
  if ($('lEsq')) $('lEsq').onclick = function () {
    var cnpj = cnpjLimpo($('cnpj').value);
    if (cnpj.length !== 14) { $('err').className = 'err'; $('err').textContent = 'Digite o CNPJ da loja acima e toque de novo em "Esqueci a senha".'; $('cnpj').focus(); return; }
    $('lEsq').disabled = true;
    rpc('loja_pedir_senha', { p_cnpj: cnpj }).then(function (r) {
      $('lEsq').disabled = false; var bom = !(r && r.erro);
      $('err').className = bom ? 'hint' : 'err';
      $('err').textContent = bom ? 'Pedido enviado. A organização do Circuito vai mandar uma senha provisória para o telefone cadastrado da loja.' : r.erro;
    }).catch(function (x) { $('lEsq').disabled = false; $('err').className = 'err'; $('err').textContent = x.message; });
  };
  $('f').addEventListener('submit', function (e) {
    e.preventDefault(); $('err').className = 'err';
    var L = novo ? lojaLer() : null, cnpj = novo ? '' : cnpjLimpo($('cnpj').value), pass = $('pass').value;
    var err = novo ? L.err : cnpj.length !== 14 ? 'O CNPJ precisa ter 14 caracteres.' : !pass ? 'Informe a senha.' : '';
    if (err) { $('err').textContent = err; return; }
    var form = e.target; lock(form, true);
    (novo ? rpc('cadastrar_loja', L.args) : rpc('entrar_loja', { p_cnpj: cnpj, p_senha: pass }))
      .then(function (r) { if (!r || r.erro || !r.token) throw new Error((r && r.erro) || 'Não foi possível entrar. Tente de novo.'); setToken(r.token); ui.term = false; return refresh(true); })
      .catch(function (x) { lock(form, false); $('err').textContent = x.message; });
  });
}
/* ===== Recados: canal entre a organização e as lojas =====
   Loja: uma caixa no painel com os recados não lidos (botão "Li") e a conversa com a organização.
   Nada de janela na frente da tela nem de mensagem fora do site. */
function quando(t) { return dia(t) + ' ' + hhmm(t); }
/* "Meus dados": o cliente e a loja veem o que o Circuito guarda sobre eles. Só leitura. */
function abrirMeusDados(quem) {
  var topo = '<button class="close" type="button" id="shX">Fechar</button><h2>Meus dados</h2>';
  $('sheet').innerHTML = topo + '<p class="spin">Carregando…</p>'; $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  var dh = function (t) { return t ? dia(t) + ' ' + hhmm(t) : ''; };
  var linha = function (r) { return r[1] === null || r[1] === undefined || r[1] === '' ? '' : '<div class="dado"><dt>' + r[0] + '</dt><dd>' + r[1] + '</dd></div>'; };
  crpc(quem === 'cliente' ? 'cliente_dados' : 'loja_meus_dados').then(function (d) {
    var linhas, rodape;
    if (quem === 'cliente') {
      linhas = [['Nome', esc(d.nome)], ['WhatsApp', esc(fone(d.whatsapp))], ['País', d.pais === 'AR' ? 'Argentina' : 'Brasil'],
        ['CPF', d.pais === 'AR' ? null : d.cpf_informado ? 'Informado no cadastro. Fica guardado só como um código de conferência, que não permite ler o número.' : 'Não informado'],
        ['Cadastro feito em', dh(d.cadastro_em)], ['Termo de uso aceito', d.termo_em ? '<span>Versão ' + esc(d.termo_versao || '') + '</span> · ' + dh(d.termo_em) : null],
        ['Novidades e ofertas no WhatsApp', d.publicidade ? 'Autorizado' + (d.publicidade_em ? ' · ' + dh(d.publicidade_em) : '') : 'Não autorizado'],
        ['Nesta edição', d.carimbos + ' carimbos · ' + d.cupons + ' cupons']];
      rodape = 'Para corrigir ou apagar os seus dados, fale com a organização do Circuito. O seu nome só aparece para a loja no momento do carimbo e, se você for sorteado, no resultado do sorteio.';
    } else {
      linhas = [['Loja', esc(d.nome)], ['Código da loja', esc(d.codigo)], ['CNPJ', cnpjTxt(d.cnpj) || esc(d.cnpj || '')], ['Responsável', esc(d.responsavel || '')], ['E-mail', esc(d.email || '')],
        ['Telefone de contato', esc(d.contato || '')], ['Endereço', d.endereco ? esc(d.endereco) + (d.no_mapa ? '' : ' (ainda sem ponto no mapa)') : null], ['Horário', esc(d.horario || '')],
        ['Situação', { ativa: 'Ativa', pendente: 'Aguardando aprovação', desativada: 'Desativada' }[d.situacao] || esc(d.situacao)],
        ['Cadastro feito em', dh(d.cadastro_em)], ['Termo de adesão aceito', d.termo_em ? '<span>Versão ' + esc(d.termo_versao || '') + '</span> · ' + dh(d.termo_em) : null],
        ['Compromisso da vitrine aceito', d.liquida_termo_em ? '<span>Versão ' + esc(d.liquida_termo_versao || '') + '</span> · ' + dh(d.liquida_termo_em) : null]];
      rodape = 'Endereço, horário, telefone e experiência você altera em "Minha loja", no menu. Nome, CNPJ, responsável e e-mail você pede para mudar em "Meus dados", no menu; a organização confere e aceita.';
    }
    $('sheet').innerHTML = topo + '<dl class="dados">' + linhas.map(linha).join('') + '</dl><p class="muted" style="margin:0">' + rodape + '</p>' + (quem === 'cliente' ? senhaForm('cliente') : '');
    $('shX').onclick = closeSheet; senhaFormLiga('cliente'); if (typeof traduzir === 'function') traduzir($('sheet'));
  }).catch(function (e) { toast(e.message, 'bad'); closeSheet(); });
}
/* Sugestões para a loja, numa caixa só: oferecer um vale-compras e contar a experiência.
   Cada uma aparece enquanto faltar; "Agora não" esconde aquela até o dia seguinte, neste aparelho. */
var EXP_ICO = '<svg viewBox="0 0 24 24" width="26" height="26" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3l2.600 5.600 6.100.700-4.500 4.200 1.200 6-5.400-3-5.400 3 1.200-6L3.300 9.300l6.100-.700z"/></svg>';
function sugFechada(k) { if ((ui.sugOff || {})[k]) return true; try { var t = Number(localStorage.getItem('cc_sug_' + k) || (k === 'vale' && localStorage.getItem('cc_sugvale')) || 0); return !!t && new Date(t).toDateString() === new Date().toDateString(); } catch (e) { return false; } }   /* escondida só no dia em que a loja clicou; cc_sugvale: nome antigo da mesma marca */
function sugFechar(k) { ui.sugOff = ui.sugOff || {}; ui.sugOff[k] = true; try { localStorage.setItem('cc_sug_' + k, String(Date.now())); } catch (e) {} }
/* A loja edita um brinde ou vale. Antes do aceite muda na hora; depois, vira pedido para a administração. */
function abrirPremioEdit(o) {
  if (!o) return;
  var vale = o.valor != null, atual = o.alteracao_em ? { nome: o.novo_nome, valor: o.novo_valor } : o;
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>' + (vale ? 'Editar vale-compras' : 'Editar brinde') + '</h2>' +
    '<p class="muted" style="margin:0">' + (o.situacao === 'pendente' ? 'Este item ainda aguarda o aceite, então a mudança vale na hora.' : 'Este item já foi aceito. A mudança vai para a administração e o item continua valendo como está até ela aceitar.') + '</p>' +
    '<form class="stack" id="pe" style="gap:12px" novalidate>' +
    (vale ? '<label class="f" for="pev">Valor do vale-compras (R$)<input type="text" id="pev" inputmode="decimal" autocomplete="off" value="' + esc(String(Number(atual.valor).toFixed(2)).replace('.', ',')) + '"></label>'
          : '<label class="f" for="ped">Descrição do brinde<input type="text" id="ped" maxlength="80" autocomplete="off" value="' + esc(atual.nome || '') + '"></label>') +
    '<div class="err" id="peErr" role="alert"></div><button class="btn" type="submit">' + (o.situacao === 'pendente' ? 'Salvar' : 'Pedir alteração') + '</button></form>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  $('pe').onsubmit = function (e) {
    e.preventDefault(); var b = this.querySelector('button[type=submit]'), v = vale ? precoNum($('pev').value) : null;
    if (vale && !v) { $('peErr').textContent = 'Informe o valor do vale-compras.'; return; }
    b.disabled = true;
    crpc('loja_premio_editar', { p_id: o.id, p_valor: v, p_descricao: vale ? null : $('ped').value.trim() }).then(function (r) {
      closeSheet(); toast(r === 'igual' ? 'Nada mudou.' : o.situacao === 'pendente' ? 'Item alterado.' : 'Pedido enviado para a administração.', 'ok'); return refresh(true);
    }).catch(function (x) { b.disabled = false; $('peErr').textContent = x.message; });
  };
}
function sugestoesLoja(s) {
  if (s.situacao !== 'ativa' || /^TESTE\d/.test(s.codigo || '')) return '';
  if (edLiquida(data.edicao)) return '';      /* vale no sorteio e experiência são do Circuito com carimbos */
  var vale = !PREMIOS_FECHADOS && !(data.ofertas || []).length && !sugFechada('vale'), exp = !s.experiencia && !sugFechada('exp');
  if (!vale && !exp) return '';
  var tit = vale && exp ? 'Traga mais clientes para a sua loja' : vale ? 'Que tal oferecer um vale-compras?' : 'Conte a experiência da sua loja';
  var txt = vale && exp ? 'Ofereça um vale-compras no sorteio e conte a experiência que só a sua loja tem: os dois aparecem para o cliente. Leva um minuto.'
    : vale ? 'Um vale-compras no sorteio traz o ganhador para dentro da sua loja. Qualquer valor ajuda, e leva um minuto.'
    : 'Uma degustação, um mimo, um atendimento especial: aparece no mapa e no passaporte do cliente.';
  return '<div class="sugvale" id="sugBox"><div class="sugitem">' + (vale ? PREMIO_ICO : EXP_ICO) + '<div class="who"><b>' + tit + '</b><span>' + txt + '</span>' +
    '<div class="btns" style="gap:10px 14px;margin-top:6px;flex-wrap:wrap">' + (vale ? '<button class="btn sm hot" type="button" id="sugValeVai">Cadastrar vale-compras</button>' : '') +
    (exp ? '<button class="btn sm hot" type="button" id="sugExpVai">Contar a experiência</button>' : '') +
    '<button class="link" type="button" data-sugnao="' + (vale ? 'vale' : '') + (vale && exp ? ' ' : '') + (exp ? 'exp' : '') + '">Agora não</button></div></div></div></div>';
}
/* ---------- menu lateral do painel da loja (usa o mesmo desenho do menu da administração) ---------- */
var LOJA_TIT = { inicio: 'Carimbos', recados: 'Recados', brindes: 'Brindes e vales', vitrine: 'Vitrine de ofertas', cartaz: 'Cartaz e QR Code', loja: 'Minha loja', dados: 'Meus dados', equipe: 'Equipe' };
function lojaIco(k) { return LOJA_ICO[k] || ADM_ICO[{ recados: 'recados', brindes: 'premios', vitrine: 'liquida', loja: 'lojas', equipe: 'participantes' }[k]]; }
var LOJA_ICO = { inicio: '<circle cx="12" cy="12" r="9"/><path d="M8 12.500l3 3 5-6"/>', cartaz: '<path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h2v2h-2zM18 14h2M14 18h2M18 18h2v2h-2z"/>',
  dados: '<circle cx="12" cy="8" r="4"/><path d="M4 21c.6-4.500 3.600-7 8-7s7.400 2.500 8 7"/>' };
/* Quem está usando o painel: o responsável (acesso principal) ou alguém da equipe. Só é perguntado ao banco nas lojas com a vitrine liberada
   (ou no aparelho em que a equipe já entrou), para o painel das outras lojas não fazer nenhuma chamada a mais. */
function souFunc() { return !!(ui.quem && ui.quem.funcionario); }
function lojaQuem(forcar) {
  if (!token || !(lojaTemVitrine() || equipeAqui())) return;
  if (!forcar && ui.quemTok === token) return;
  ui.quemTok = token;
  crpc('loja_quem').then(function (r) {
    var antes = souFunc(); ui.quem = r || null;
    if (souFunc()) { var f = r.funcionario, k = 'cc-func-aviso-' + f.id, visto = false; try { visto = localStorage.getItem(k) === '1'; localStorage.setItem(k, '1'); } catch (e) {}
      if (!visto) toast('Olá, ' + f.apelido + '! O que você publicar e atender aqui fica registrado no seu nome, para o responsável pela loja acompanhar.', 'ok'); }
    if (antes !== souFunc() || forcar) { if (MODE === 'loja' && data && data.loja && !ui.lock && !$('sheetBg').classList.contains('on')) render(); else { lojaNav(); lojaMeus(); } }
  }).catch(function (x) { if (/desativado/i.test(x.message)) { toast(x.message, 'bad'); sair(); } });      /* script da equipe ainda não rodado: segue como acesso principal */
}
function lojaMeus() {
  var box = $('lMeus'); if (!box) return;
  if (!souFunc()) { box.innerHTML = ''; return; }
  var n = ui.quem.semana || {};
  box.innerHTML = '<div class="card"><h2 style="font-size:20px">Seus números nesta semana</h2><div class="tiles"><div class="tile"><b>' + (n.ofertas || 0) + '</b><span>ofertas publicadas</span></div><div class="tile"><b>' + (n.com_foto || 0) + '</b><span>com foto</span></div>' +
    (n.respondidas || n.retiradas ? '<div class="tile"><b>' + (n.respondidas || 0) + '</b><span>reservas atendidas</span></div><div class="tile"><b>' + (n.retiradas || 0) + '</b><span>retiradas registradas</span></div>' : '') + '</div></div>';      /* reservas: só para quem atendeu alguma das antigas */
}
function lojaMini() { try { return localStorage.getItem('cc-loja-mini') === '1'; } catch (e) { return false; } }
/* Aviso da tela inicial da loja numa edição da Liquida. O convite e o botão "Minhas ofertas" dependem de a vitrine estar liberada para a loja,
   e essa resposta chega depois da primeira pintura da tela: por isso o aviso é repintado quando ela chega (liqLojaDesenha). */
function edLiqAvisoHtml(ed) {
  var tem = lojaTemVitrine();
  return '<div><b>Nesta edição não há carimbos.</b><br><span class="muted">A ' + esc(ed.nome) + ' acontece na vitrine de ofertas, ' + edDays(ed) + '.' + (tem ? ' Cadastre suas ofertas para aparecer para os clientes.' : '') + '</span></div>' +
    (tem ? '<button class="btn sm hot" type="button" id="edLiqVit">Minhas ofertas</button>' : '');
}
function edLiqAvisoPinta() {
  var el = $('edLiqAviso'); if (!el || !data || !edLiquida(data.edicao)) return;
  el.innerHTML = edLiqAvisoHtml(data.edicao);
  if ($('edLiqVit')) $('edLiqVit').onclick = function () { lojaIr('vitrine'); };
}
function lojaTemVitrine() { return !!(ui.liqL && ui.liqL.liberada); }      /* resposta do banco: loja liberada para a vitrine (ou loja de teste) */
function lojaPend() {
  if (!data || !data.loja) return {};
  return { inicio: (data.leituras || []).length, recados: ui.recNLoja || 0, brindes: (data.entregas || []).filter(function (v) { return !v.entregue_em; }).length, vitrine: (ui.liqR && ui.liqR.abertas) || 0 };
}
/* Perguntas frequentes do painel da loja. Abrem numa folha, a partir do botão da tela inicial e do menu. */
var FAQ_ZAP = '5555996019064', FAQ_ZAP_TXT = '(55) 99601-9064';
function faqLoja() {
  var RG = regra(), N = RG.n, quando = RG.dia ? 'Por dia' : 'Em toda a edição';
  return [
  ['Carimbos no balcão', [
    ['Como o cliente pega o carimbo?', 'Ele aponta a câmera do celular para o QR Code da sua loja e pede o carimbo. O pedido aparece na tela inicial do seu painel e você confirma.'],
    ['Qual a diferença entre "visita" e "compra"?', RG.visita ? '"Visita" é para quem entrou na loja. "Compra" é para quem comprou. Cada cliente pode ter um carimbo de cada tipo na sua loja.'
      : '"Só visita" é para quem entrou na loja e não comprou: fica registrada no seu boletim, mas não vale carimbo. "Compra" é para quem comprou e vale 1 carimbo.'],
    RG.visita ? ['O cliente pode pegar mais de dois carimbos na minha loja?', 'Não. ' + quando + ', o máximo é um carimbo de visita e um de compra por cliente em cada loja.']
      : ['O cliente pode pegar mais de um carimbo na minha loja?', 'Não. ' + quando + ', só a compra vale carimbo: um por cliente em cada loja.'],
    ['Posso confirmar o pedido de quem não está na loja?', 'Não. Confirme só quem está na sua frente. Pedido de quem não está na loja deve ser recusado.'],
    ['O pedido do cliente não apareceu no painel. O que faço?', 'O painel se atualiza sozinho em poucos segundos. Se não aparecer, atualize a página e peça para o cliente ler o QR Code de novo.'],
    ['O cliente não consegue ler o QR Code.', 'Ele pode digitar o código da loja direto no passaporte, em "Ou digite o código da loja". O código está no seu cartaz e no rodapé do menu do painel.'],
    ['O cliente ainda não tem cadastro. E agora?', 'Ao ler o QR Code pela primeira vez, o próprio site pede o cadastro. Leva menos de um minuto.'],
    ['Posso usar o painel em mais de um celular ou computador?', 'Sim. O mesmo acesso funciona em vários aparelhos ao mesmo tempo.']]],
  ['QR Code e cartaz', [
    ['Onde encontro o QR Code da minha loja?', 'No alto da tela inicial do painel, em "QR fixo da loja", e no menu "Cartaz e QR Code". O botão de imprimir gera o cartaz para o balcão.'],
    ['O QR Code muda de um dia para o outro?', 'Não. É sempre o mesmo durante toda a edição.']]],
  ['Sorteio e prêmios', [
    ['Como o cliente concorre?', 'A cada ' + N + ' carimbos ele ganha 1 cupom para o sorteio. Quanto mais lojas visitar, mais cupons.'],
    ['Quem faz o sorteio, e quando?', 'A entidade da cidade, em data a definir. As lojas não participam do sorteio nem veem a lista de clientes.'],
    ['Um ganhador veio retirar o prêmio na minha loja. Como entrego?', 'Abra "Brindes e vales" no menu, confira o nome e o número do cupom no comprovante do cliente e registre a entrega.'],
    ['O vale-compras da minha loja pode ser usado em outra loja?', 'Não. Ele vale só na loja que ofereceu.'],
    ['Ainda posso incluir ou alterar brindes e vale-compras?', 'Não. Os prêmios desta edição já foram montados. Para qualquer ajuste, fale com a administração.']]],
  ['Cadastro da loja', [
    ['Como mudo o horário, o endereço ou o ponto no mapa?', 'No menu "Minha loja". O ponto no mapa é o que leva o cliente até você: confira se está no lugar certo.'],
    ['Esqueci a senha do painel.', 'Na tela de entrada, digite o CNPJ e toque em "Esqueci a senha". A administração envia uma senha provisória para o telefone cadastrado da loja.'],
    ['Que dados do cliente eu vejo?', 'Só o nome de quem pediu ou recebeu carimbo na sua loja. Telefone e demais dados não aparecem.']]]
  ];
}
function abrirFaqLoja() {
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Perguntas frequentes</h2>' +
    faqLoja().map(function (g) { return '<h3 class="faqg">' + esc(g[0]) + '</h3>' + g[1].map(function (q) { return '<details class="faq"><summary>' + esc(q[0]) + '</summary><p>' + esc(q[1]) + '</p></details>'; }).join(''); }).join('') +
    '<div class="faqfim"><b>Não achou sua dúvida?</b> Fale com a administração: <a href="https://wa.me/' + FAQ_ZAP + '" target="_blank" rel="noopener">WhatsApp ' + FAQ_ZAP_TXT + '</a></div>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
}
var FAQ_ICO = '<svg viewBox="0 0 24 24" width="26" height="26" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9.500"/><path d="M9.300 9.200a2.800 2.800 0 1 1 4.200 2.400c-.900.600-1.500 1.100-1.500 2.200"/><path d="M12 17.200v.100"/></svg>';
/* Segmento da loja (script 71 do banco): a loja escolhe numa lista. Sem segmento, o pedido aparece na tela inicial; depois, fica em Minha loja > Cadastro.
   Em banco sem o script, nada aparece. */
function lojaSegPinta() {
  if (souFunc()) return;
  if (ui.lClasse === undefined) {
    if (ui.lClasseEm && Date.now() - ui.lClasseEm < 60000) return;
    ui.lClasseEm = Date.now();
    crpc('loja_classe').then(function (g) { ui.lClasse = g; lojaSegPinta(); }).catch(function () { ui.lClasse = null; });
    return;
  }
  var g = ui.lClasse, casa = $('lsegHome'), cad = $('lsegCad'); if (!g) return;
  var campo = function (id) { return '<select id="' + id + '" aria-label="Segmento da loja"><option value="">Escolha o segmento</option>' + g.segmentos.map(function (x) { return '<option' + (x === g.segmento ? ' selected' : '') + '>' + esc(x) + '</option>'; }).join('') + '</select>'; };
  var liga = function (sel, bt) {
    $(bt).onclick = function () { var v = $(sel).value; if (!v) { toast('Escolha o segmento da sua loja.', 'bad'); return; }
      $(bt).disabled = true;
      crpc('loja_segmento_salvar', { p_segmento: v }).then(function () { g.segmento = v; toast('Segmento salvo. Obrigado!', 'ok'); lojaSegPinta(); }).catch(function (x) { $(bt).disabled = false; toast(x.message, 'bad'); }); };
  };
  if (casa) { casa.hidden = !!g.segmento;
    if (!g.segmento) { casa.innerHTML = '<h3 style="margin:0 0 4px">Qual é o segmento da sua loja?</h3><p class="muted" style="margin:0 0 10px">Leva um toque e ajuda a organização a entender o comércio da cidade.</p><div class="frow" style="align-items:center">' + campo('lsegH') + '<button class="btn" type="button" id="lsegHOk">Salvar</button></div>'; liga('lsegH', 'lsegHOk'); } }
  if (cad) { cad.hidden = false;
    cad.innerHTML = '<h2 style="font-size:20px;margin-bottom:4px">Segmento da loja</h2><p class="muted" style="margin:0 0 10px">O ramo principal da sua loja.</p><div class="frow" style="align-items:center">' + campo('lsegC') + '<button class="btn sm" type="button" id="lsegCOk">Salvar</button></div>'; liga('lsegC', 'lsegCOk'); }
}
/* Convite de associação (script 72): só aparece se a organização ligou o convite e a loja não é associada. */
/* Selo premium de loja associada: medalha dourada (desenho próprio) + "Associada". */
var MEDALHA = (function () { var p = [], i, a, r; for (i = 0; i < 32; i++) { a = Math.PI * i / 16 - Math.PI / 2; r = i % 2 ? 10.2 : 12; p.push((12 + r * Math.cos(a)).toFixed(2) + ',' + (12 + r * Math.sin(a)).toFixed(2)); }
  return '<svg class="medalha" viewBox="0 0 24 24" aria-hidden="true"><polygon points="' + p.join(' ') + '" fill="#b8860b"/><circle cx="12" cy="12" r="8.6" fill="#f3cf5e" stroke="#fff6cf" stroke-width="1"/><path d="M12 6.6l1.6 3.3 3.6.5-2.6 2.5.6 3.6L12 14.8l-3.2 1.7.6-3.6-2.6-2.5 3.6-.5z" fill="#1d2a44"/></svg>'; })();
function seloAssoc(ent, grande) {
  var nome = LANG === 'es' ? 'Asociada' : 'Associada', tit = (LANG === 'es' ? 'Tienda asociada' : 'Loja associada') + (!ent || ent === 'a entidade' ? '' : ' · ' + ent);
  return '<span class="selop' + (grande ? ' g' : '') + '" title="' + esc(tit) + '">' + MEDALHA + '<span>' + nome + '</span></span>';
}
function lojaAssocPinta() {
  if (souFunc()) return;
  if (ui.lAssoc === undefined) {
    if (ui.lAssocEm && Date.now() - ui.lAssocEm < 60000) return;
    ui.lAssocEm = Date.now();
    crpc('loja_associacao').then(function (g) { ui.lAssoc = g; lojaAssocPinta(); }).catch(function () { ui.lAssoc = null; });
    return;
  }
  var g = ui.lAssoc, box = $('lassocHome'); if (!box) return;
  var depois = false; try { depois = sessionStorage.getItem('cc-assoc-depois') === '1'; } catch (e) {}
  if (g && g.associada) {
    box.hidden = false; box.className = 'card selocard';
    box.innerHTML = '<div class="selotopo">' + MEDALHA + '<div><p class="eyebrow" style="margin:0">Selo premium</p><h3 style="margin:2px 0 4px">Loja associada' + (g.entidade === 'a entidade' ? '' : ' · ' + esc(g.entidade)) + '</h3>' +
      '<p class="selotx" style="margin:0">Sua loja faz parte da rede que fortalece o comércio da cidade.</p></div></div>';
    return;
  }
  box.className = 'card assoc';
  if (!g || !g.mostrar || (depois && !g.pedido)) { box.hidden = true; return; }
  var ent = esc(g.entidade), res = g.resultado || {}, pedido = g.pedido && g.pedido.situacao === 'pedido';
  box.hidden = false;
  box.innerHTML = '<p class="eyebrow" style="margin:0">Convite' + (g.entidade === 'a entidade' ? '' : ' · ' + ent) + '</p><h3 style="margin:2px 0 6px">Associe sua loja</h3>' +
    (res.clientes ? '<p style="margin:0 0 6px"><b>Sua loja recebeu ' + res.clientes + (res.clientes === 1 ? ' cliente' : ' clientes') + '</b>' + (res.edicao ? ' no Circuito ' + esc(res.edicao) : ' no Circuito') + '.</p>' : '') +
    (g.convite ? '<p class="muted" style="margin:0 0 10px;white-space:pre-line">' + esc(g.convite) + '</p>' : '') +
    (pedido ? '<p class="ok" style="margin:0"><b>Pedido enviado.</b> Em breve ' + (g.entidade === 'a entidade' ? 'a entidade' : ent) + ' entra em contato.</p>'
      : '<div class="btns"><button class="btn hot" type="button" id="assocOk">Quero me associar</button><button class="link" type="button" id="assocDepois">Agora não</button></div>');
  if ($('assocOk')) $('assocOk').onclick = function () { $('assocOk').disabled = true;
    crpc('loja_associacao_pedir').then(function () { g.pedido = { situacao: 'pedido' }; toast('Pedido enviado. Obrigado!', 'ok'); lojaAssocPinta(); })
      .catch(function (x) { $('assocOk').disabled = false; toast(x.message, 'bad'); }); };
  if ($('assocDepois')) $('assocDepois').onclick = function () { try { sessionStorage.setItem('cc-assoc-depois', '1'); } catch (e) {} box.hidden = true; };
}
var LOJA_MINHA = ['loja', 'dados', 'equipe', 'cartaz'];
function lojaMinhaAbas() { return LOJA_MINHA.filter(function (k) { return k !== 'equipe' || lojaTemVitrine(); }); }
function lojaTitulo(k) { return !souFunc() && LOJA_MINHA.indexOf(k) >= 0 ? 'Minha loja' : LOJA_TIT[k]; }
function lojaSubPinta() {
  var el = $('admSub'); if (!el) return;
  var onde = ui.lSec || 'inicio', abas = !souFunc() && LOJA_MINHA.indexOf(onde) >= 0 ? lojaMinhaAbas() : [];
  el.innerHTML = abas.map(function (k) { return '<button type="button" data-ir="' + k + '"' + (k === onde ? ' aria-current="page"' : '') + '>' + (k === 'loja' ? 'Cadastro' : LOJA_TIT[k]) + '</button>'; }).join('');
  el.hidden = !abas.length;
  Array.prototype.forEach.call(el.querySelectorAll('[data-ir]'), function (x) { x.onclick = function () { lojaIr(x.dataset.ir); }; });
}
function lojaNav() {
  if (MODE !== 'loja' || !data || !data.loja) return;
  var nav = $('admNav'), P = lojaPend(), mini = lojaMini();
  if ((ui.lSec === 'vitrine' || ui.lSec === 'equipe') && ui.liqL && !lojaTemVitrine()) ui.lSec = 'inicio';      /* loja sem a vitrine liberada não tem essas telas */
  var func = souFunc();
  if (func && ['recados', 'brindes', 'loja', 'dados', 'equipe'].indexOf(ui.lSec) >= 0) ui.lSec = 'inicio';      /* a equipe cuida dos carimbos e da vitrine; o resto é do responsável */
  if (ui.lSec === 'equipe' && !lojaTemVitrine()) ui.lSec = 'inicio';
  var onde = ui.lSec || 'inicio';
  if (!nav) {
    nav = document.createElement('aside'); nav.id = 'admNav'; nav.setAttribute('aria-label', 'Menu do painel da loja'); document.body.appendChild(nav);
    var veu = document.createElement('div'); veu.id = 'admVeu'; veu.onclick = function () { document.body.classList.remove('admnav-open'); }; document.body.appendChild(veu);
  }
  document.body.classList.add('admnav'); document.body.classList.toggle('admnav-mini', mini);
  var it = function (k) { return '<button type="button" class="ami" data-ir="' + k + '" data-laba="' + (k === 'inicio' ? 'inicio' : k === 'recados' ? 'mais' : k) + '" title="' + LOJA_TIT[k] + '"' + (onde === k ? ' aria-current="page"' : '') + '><svg viewBox="0 0 24 24" aria-hidden="true">' + lojaIco(k) + '</svg><span>' + LOJA_TIT[k] + '</span>' + (P[k] ? '<i class="amn">' + P[k] + '</i>' : '') + '</button>'; };
  nav.innerHTML = '<div class="amtopo"><b>' + esc(data.loja.nome) + '<small>Painel da loja · ' + esc(data.edicao.nome) + '</small></b><button type="button" id="admRec" aria-label="' + (mini ? 'Abrir o menu' : 'Recolher o menu') + '" title="' + (mini ? 'Abrir o menu' : 'Recolher o menu') + '">' + (mini ? '»' : '«') + '</button></div><div class="amrol">' +
    (func ? '<p class="amg">Olá, ' + esc(ui.quem.funcionario.apelido) + '</p>' + it('inicio') + (lojaTemVitrine() ? it('vitrine') : '') + it('cartaz')
      : it('inicio') + (lojaTemVitrine() ? it('vitrine') : '') + it('brindes') + it('recados') +
        '<button type="button" class="ami" data-ir="loja" data-laba="loja" title="Minha loja"' + (LOJA_MINHA.indexOf(onde) >= 0 ? ' aria-current="page"' : '') + '><svg viewBox="0 0 24 24" aria-hidden="true">' + lojaIco('loja') + '</svg><span>Minha loja</span>' + (function (n) { return n ? '<i class="amn">' + n + '</i>' : ''; })(LOJA_MINHA.reduce(function (t, k) { return t + (P[k] || 0); }, 0)) + '</button>') +
    '<button type="button" class="ami amcfg" id="navFaq" title="Perguntas frequentes"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="9.500"/><path d="M9.300 9.200a2.800 2.800 0 1 1 4.200 2.400c-.900.600-1.500 1.100-1.500 2.200"/><path d="M12 17.200v.100"/></svg><span>Perguntas frequentes</span></button>' +
    '</div><div class="ampe"><span>Loja ' + esc(data.loja.codigo) + '</span><button type="button" id="admSair">Sair</button></div>';
  Array.prototype.forEach.call(nav.querySelectorAll('[data-ir]'), function (b) { b.onclick = function () { lojaIr(b.dataset.ir); }; });
  $('admRec').onclick = function () { if (document.body.classList.contains('admnav-open')) { document.body.classList.remove('admnav-open'); return; } try { localStorage.setItem('cc-loja-mini', mini ? '0' : '1'); } catch (e) {} lojaNav(); };
  if ($('navFaq')) $('navFaq').onclick = function () { document.body.classList.remove('admnav-open'); abrirFaqLoja(); };
  $('admSair').onclick = sair;
  if ($('admMenu')) $('admMenu').classList.toggle('tem', Object.keys(P).some(function (k) { return P[k] > 0; }));
}
function lojaIr(k) {
  document.body.classList.remove('admnav-open');
  ui.lSec = LOJA_TIT[k] ? k : 'inicio';
  lojaSecAplica(); lojaNav(); window.scrollTo(0, 0);
  if (ui.lSec === 'dados') lojaDados(true);
  if (ui.lSec === 'equipe') lojaEquipe(true);
  if (ui.lSec === 'vitrine' && souFunc()) lojaQuem(true);
}
/* Equipe: o responsável cadastra quem trabalha na loja e acompanha o que cada um publicou e atendeu na vitrine. */
function lojaEquipe(forcar) {
  if (!$('lEquipe')) return;
  if (ui.eq && !forcar) return lojaEquipeDesenha();
  if (!ui.eq) $('lEquipe').innerHTML = '<p class="spin">Carregando…</p>';
  crpc('loja_equipe').then(function (r) { ui.eq = r; lojaEquipeDesenha(); }).catch(function (x) { if ($('lEquipe')) $('lEquipe').innerHTML = '<p class="err">' + esc(x.message) + '</p>'; });
}
function lojaEquipeDesenha() {
  var box = $('lEquipe'), E = ui.eq; if (!box || !E) return;
  var per = ui.eqPer === 'mes' ? 'mes' : 'semana', cod = ui.eqCod, f0 = ui.eqForm || {};
  var pct = function (a, b) { return b ? Math.round(a / b * 100) + '%' : '–'; };
  var tempo = function (m) { return m == null ? '–' : m < 60 ? Math.max(1, m) + ' min' : Math.round(m / 60 * 10) / 10 + ' h'; };
  /* A vitrine não reserva mais: as colunas de reserva só aparecem enquanto alguém da loja tiver reserva antiga no período. */
  var temRes = E.equipe.map(function (f) { return f[per]; }).concat([E.principal[per]]).some(function (n) { return n && (n.respondidas || n.retiradas || n.reservas_das_ofertas); });
  var linha = function (nome, sub, n, acoes) { return '<tr><td><b>' + nome + '</b>' + (sub ? '<br><span class="muted" style="font-size:13px">' + sub + '</span>' : '') + '</td><td class="n">' + n.ofertas + (n.ofertas ? '<br><span class="muted" style="font-size:12px">' + n.com_foto + ' com foto</span>' : '') + '</td>' +
    (temRes ? '<td class="n">' + n.respondidas + '</td><td class="n">' + tempo(n.minutos) + '</td><td class="n">' + n.retiradas + '</td><td class="n">' + reais(n.valor) + '</td><td class="n">' + pct(n.retiradas_das_ofertas, n.reservas_das_ofertas) + '</td>' : '') + '<td>' + (acoes || '') + '</td></tr>'; };
  box.innerHTML = '<div class="headrow" style="margin:0"><h2 style="font-size:20px;margin:0">Equipe na vitrine</h2><div class="seg" role="group" aria-label="Período"><button type="button" data-eqper="semana" aria-pressed="' + (per === 'semana') + '">7 dias</button><button type="button" data-eqper="mes" aria-pressed="' + (per === 'mes') + '">30 dias</button></div></div>' +
    (cod ? '<div class="wait" style="display:block"><b>Código de ' + esc(cod.apelido) + ': <span class="provis">' + esc(cod.codigo) + '</span></b><br><span class="muted">Anote e entregue só a esta pessoa: o código não aparece de novo. Ela entra em <b>' + esc((cfg.site || location.origin).replace(/^https?:\/\//, '')) + '/loja/?equipe</b> e usa o CNPJ da loja com este código.</span></div>' : '') +
    (E.equipe.length ? '<div class="tw"><table><thead><tr><th style="min-width:170px">Quem</th><th class="n">Ofertas</th>' + (temRes ? '<th class="n">Reservas atendidas</th><th class="n">Resposta</th><th class="n">Retiradas</th><th class="n">Valor</th><th class="n">Conversão</th>' : '') + '<th></th></tr></thead><tbody>' +
      E.equipe.map(function (f, i) { return linha(esc(f.apelido) + (f.ativo ? '' : ' <span class="tag d">Desativado</span>'), esc(f.nome) + (f.ultimo_acesso ? ' · entrou em ' + dia(f.ultimo_acesso) : ' · ainda não entrou'), f[per],
        '<div class="btns" style="gap:10px;flex-wrap:nowrap">' + (f.ativo ? '<button class="link" type="button" data-eqcod="' + i + '">Novo código</button><button class="link" type="button" data-eqoff="' + i + '">Desativar</button>' : '<button class="link" type="button" data-eqon="' + i + '">Reativar</button>') + '</div>'); }).join('') +
      linha('Acesso principal', 'CNPJ e senha da loja', E.principal[per], '') + '</tbody></table></div>' +
      '<p class="muted" style="margin:0"><b>Ofertas:</b> publicadas pela pessoa.' + (temRes ? ' <b>Reservas atendidas</b> e <b>Resposta:</b> quantas ela respondeu e em quanto tempo, em média. <b>Retiradas</b> e <b>Valor:</b> vendas que ela registrou. <b>Conversão:</b> das reservas recebidas pelas ofertas que ela cadastrou, quantas terminaram em venda.' : '') + '</p>'
      : '<p class="muted" style="margin:0">Cadastre quem trabalha na loja. Cada pessoa ganha um código próprio para entrar, e o painel passa a mostrar quem publicou cada oferta.</p>') +
    '<form class="stack" id="eqF" style="gap:10px;border-top:1px solid var(--line);padding-top:14px" novalidate><h3 style="margin:0">Adicionar à equipe</h3><div class="frow"><label class="f" for="eqN">Nome<input type="text" id="eqN" maxlength="60" autocomplete="off" value="' + esc(f0.nome || '') + '"></label>' +
    '<label class="f" for="eqA">Apelido (como aparece na tabela)<input type="text" id="eqA" maxlength="20" autocomplete="off" placeholder="opcional" value="' + esc(f0.apelido || '') + '"></label></div><p class="err" id="eqErr" role="alert"></p><button class="btn sm" type="submit" style="align-self:flex-start">Adicionar e gerar código</button></form>' +
    '<p class="muted" style="margin:0">A equipe confirma carimbos, publica ofertas e registra vendas. Recados, brindes, dados e senha da loja continuam só com você. Avise cada pessoa de que o que ela faz no painel fica registrado no nome dela.</p>';
  Array.prototype.forEach.call(box.querySelectorAll('[data-eqper]'), function (b) { b.onclick = function () { ui.eqPer = b.dataset.eqper; lojaEquipeDesenha(); }; });
  ['eqN', 'eqA'].forEach(function (id) { $(id).oninput = function () { ui.eqForm = { nome: $('eqN').value, apelido: $('eqA').value }; }; });
  var falhou = function (x) { toast(x.message, 'bad'); lojaEquipe(true); };
  Array.prototype.forEach.call(box.querySelectorAll('[data-eqcod]'), function (b) { b.onclick = function () { var f = E.equipe[+b.dataset.eqcod];
    if (b.dataset.certo !== '1') { b.dataset.certo = '1'; b.textContent = 'O código atual deixa de valer: confirmar'; return; }
    b.disabled = true; crpc('loja_func_codigo', { p_id: f.id }).then(function (c) { ui.eqCod = { apelido: f.apelido, codigo: String(c) }; lojaEquipe(true); }).catch(falhou); }; });
  Array.prototype.forEach.call(box.querySelectorAll('[data-eqoff]'), function (b) { b.onclick = function () { var f = E.equipe[+b.dataset.eqoff];
    if (b.dataset.certo !== '1') { b.dataset.certo = '1'; b.textContent = 'Desativar: confirmar'; return; }
    b.disabled = true; crpc('loja_func_ativo', { p_id: f.id, p_ativo: false }).then(function () { toast(f.apelido + ' não entra mais no painel. Os números continuam guardados.', 'ok'); lojaEquipe(true); }).catch(falhou); }; });
  Array.prototype.forEach.call(box.querySelectorAll('[data-eqon]'), function (b) { b.onclick = function () { var f = E.equipe[+b.dataset.eqon]; b.disabled = true;
    crpc('loja_func_ativo', { p_id: f.id, p_ativo: true }).then(function () { return crpc('loja_func_codigo', { p_id: f.id }); }).then(function (c) { ui.eqCod = { apelido: f.apelido, codigo: String(c) }; lojaEquipe(true); }).catch(falhou); }; });
  $('eqF').onsubmit = function (e) {
    e.preventDefault(); var nome = $('eqN').value.trim(), bt = this.querySelector('button[type=submit]');
    if (nome.length < 2) { $('eqErr').textContent = 'Informe o nome.'; return; }
    bt.disabled = true;
    crpc('loja_func_salvar', { p_id: null, p_nome: nome, p_apelido: $('eqA').value.trim() }).then(function (r) { ui.eqForm = null; ui.eqCod = { apelido: $('eqA').value.trim() || nome.split(/\s+/)[0], codigo: String(r.codigo) }; lojaEquipe(true); })
      .catch(function (x) { bt.disabled = false; $('eqErr').textContent = x.message; });
  };
}
/* "Meus dados": a loja pede a mudança e ela só vale depois do aceite da organização. */
function lojaDados(forcar) {
  if (!$('lDados')) return;
  if (ui.lDados && !forcar) return lojaDadosDesenha();
  if (!ui.lDados) $('lDados').innerHTML = '<p class="spin">Carregando…</p>';
  crpc('loja_meus_dados').then(function (d) { ui.lDados = d; lojaDadosDesenha(); }).catch(function (x) { if ($('lDados')) $('lDados').innerHTML = '<p class="err">' + esc(x.message) + '</p>'; });
}
function lojaDadosDesenha() {
  var box = $('lDados'), d = ui.lDados; if (!box || !d) return;
  var p = d.pedido, aberto = p && !p.recusado_em, f = ui.lDadosForm || (aberto ? p : d);
  var dh = function (t) { return t ? dia(t) + ' às ' + hhmm(t) : ''; };
  var mud = !aberto ? [] : [['Nome da loja', d.nome, p.nome], ['CNPJ', cnpjTxt(d.cnpj) || d.cnpj, cnpjTxt(p.cnpj) || p.cnpj], ['Responsável', d.responsavel, p.responsavel], ['E-mail', d.email, p.email]].filter(function (m) { return (m[1] || '') !== (m[2] || ''); });
  var linha = function (r) { return r[1] ? '<div class="dado"><dt>' + r[0] + '</dt><dd>' + r[1] + '</dd></div>' : ''; };
  box.innerHTML =
    (aberto ? '<div class="wait" style="display:block"><b>Alteração aguardando a organização</b><br><span class="muted">Pedida em ' + dh(p.em) + '. Até o aceite, continuam valendo os dados atuais, inclusive o CNPJ de acesso.</span>' +
        mud.map(function (m) { return '<div class="dmud"><span>' + m[0] + '</span><s>' + esc(m[1] || 'em branco') + '</s><b>' + esc(m[2] || '') + '</b></div>'; }).join('') +
        '<button class="link" type="button" id="dCanc" style="padding-left:0;margin-top:8px">Cancelar o pedido</button></div>'
      : p ? '<div class="wait"><div><b>A organização não aceitou a alteração pedida em ' + dh(p.em) + '.</b><br><span class="muted">Seus dados continuam como estavam. Se precisar, explique o motivo da mudança em Recados.</span></div><button class="btn sm ghost" type="button" id="dCanc">Entendi</button></div>' : '') +
    '<form class="stack" id="dForm" style="gap:12px" novalidate><h2 style="font-size:20px;margin:0">Dados do cadastro</h2>' +
    '<p class="muted" style="margin:0">Mude o que precisar e envie. A organização confere e aceita; até lá nada muda.</p>' +
    '<label class="f" for="dNome">Nome da loja<input type="text" id="dNome" maxlength="80" autocomplete="organization" value="' + esc(f.nome || '') + '"></label>' +
    '<label class="f" for="dCnpj">CNPJ (é o seu acesso ao painel)<input type="text" id="dCnpj" maxlength="18" inputmode="text" autocomplete="off" value="' + esc(cnpjTxt(f.cnpj) || f.cnpj || '') + '"></label>' +
    '<div class="frow"><label class="f" for="dResp">Responsável<input type="text" id="dResp" maxlength="80" autocomplete="name" value="' + esc(f.responsavel || '') + '"></label>' +
    '<label class="f" for="dMail">E-mail de contato<input type="email" id="dMail" maxlength="120" autocomplete="email" value="' + esc(f.email || '') + '"></label></div>' +
    '<p class="err" id="dErr" role="alert"></p><button class="btn hot" type="submit" style="align-self:flex-start">' + (aberto ? 'Enviar de novo com estas mudanças' : 'Pedir alteração') + '</button></form>' +
    '<dl class="dados" style="border-top:1px solid var(--line);padding-top:6px">' + [['Código da loja', esc(d.codigo)], ['Telefone de contato', esc(d.contato || '')], ['Endereço', d.endereco ? esc(d.endereco) + (d.no_mapa ? '' : ' (ainda sem ponto no mapa)') : ''], ['Horário', esc(d.horario || '')],
      ['Situação', { ativa: 'Ativa', pendente: 'Aguardando aprovação', desativada: 'Desativada' }[d.situacao] || esc(d.situacao)], ['Cadastro feito em', dh(d.cadastro_em)],
      ['Termo de adesão aceito', d.termo_em ? 'Versão ' + esc(d.termo_versao || '') + ' · ' + dh(d.termo_em) : ''], ['Compromisso da vitrine aceito', d.liquida_termo_em ? 'Versão ' + esc(d.liquida_termo_versao || '') + ' · ' + dh(d.liquida_termo_em) : '']].map(linha).join('') + '</dl>' +
    '<p class="muted" style="margin:0">Telefone, endereço, horário e experiência mudam na hora, sem aprovação: <button class="link" type="button" id="dLoja" style="padding:0">abrir Minha loja</button>.</p>' +
    senhaForm('loja');
  senhaFormLiga('loja');
  var guarda = function () { ui.lDadosForm = { nome: $('dNome').value, cnpj: $('dCnpj').value, responsavel: $('dResp').value, email: $('dMail').value }; };
  ['dNome', 'dCnpj', 'dResp', 'dMail'].forEach(function (id) { $(id).oninput = guarda; });   /* o painel se redesenha quando chega carimbo: o que foi digitado não se perde */
  $('dLoja').onclick = function () { lojaIr('loja'); };
  if ($('dCanc')) $('dCanc').onclick = function () { $('dCanc').disabled = true; crpc('loja_dados_pedido_cancelar').then(function () { ui.lDadosForm = null; toast(aberto ? 'Pedido cancelado.' : 'Certo.', 'ok'); lojaDados(true); }).catch(function (x) { toast(x.message, 'bad'); lojaDados(true); }); };
  $('dForm').onsubmit = function (e) {
    e.preventDefault(); var b = this.querySelector('button[type=submit]'); $('dErr').textContent = '';
    if ($('dNome').value.trim().length < 3) { $('dErr').textContent = 'Informe o nome da loja.'; return; }
    if (cnpjLimpo($('dCnpj').value).length !== 14) { $('dErr').textContent = 'O CNPJ precisa ter 14 caracteres.'; return; }
    b.disabled = true;
    crpc('loja_dados_pedir', { p_nome: $('dNome').value, p_cnpj: $('dCnpj').value, p_responsavel: $('dResp').value, p_email: $('dMail').value })
      .then(function () { ui.lDadosForm = null; toast('Pedido enviado. A organização vai conferir.', 'ok'); lojaDados(true); })
      .catch(function (x) { b.disabled = false; $('dErr').textContent = x.message; });
  };
}
/* Todos os quadros são montados de uma vez; aqui só aparece o da seção escolhida. */
function lojaSecAplica() {
  var sec = ui.lSec || 'inicio', r = $('lRaiz'); if (!r) return;
  Array.prototype.forEach.call(r.querySelectorAll('[data-sec]'), function (el) { el.classList.toggle('sec-off', el.dataset.sec.split(' ').indexOf(sec) < 0); });   /* um bloco pode valer para mais de uma tela */
  Array.prototype.forEach.call(r.querySelectorAll('.gsec'), function (g) { g.classList.toggle('sec-off', !g.querySelector(':scope > [data-sec]:not(.sec-off)')); });
  if ($('admTit')) $('admTit').textContent = lojaTitulo(sec);
  lojaSubPinta(); lojaSegPinta(); lojaAssocPinta(); lojaSlPinta();
  /* cliente esperando carimbo nunca fica escondido: fora da tela de carimbos, um aviso leva até lá */
  var n = (data.leituras || []).length, bar = $('lPendBar');
  if (bar) { bar.classList.toggle('sec-off', !n || sec === 'inicio'); if (n) bar.querySelector('b').textContent = n === 1 ? '1 cliente aguardando a confirmação do carimbo.' : n + ' clientes aguardando a confirmação do carimbo.'; }
}
function lAbaIr(a) { lojaIr(a === 'mais' ? 'recados' : 'inicio'); }
function recLoja() {
  var box = $('recBox'); if (!box) return;
  if (ui.rec) recLojaDesenha();
  if (ui.recEm && Date.now() - ui.recEm < 60000) return;      /* confere de novo no máximo uma vez por minuto */
  ui.recEm = Date.now();
  crpc('loja_recados').then(function (r) { ui.rec = r; recLojaDesenha(); }).catch(function () { ui.recEm = 0; });
}
function recLojaDesenha() {
  var box = $('recBox'), R = ui.rec; if (!box || !R) return;
  var novos = R.recados.filter(function (r) { return !r.lido; }), lidos = R.recados.filter(function (r) { return r.lido; });
  var nAba = novos.length + (R.respostas_novas || 0), imp = novos.filter(function (r) { return r.importante; });
  if (nAba !== (ui.recNLoja || 0)) { ui.recNLoja = nAba; lojaNav(); }
  if ($('recAviso')) {
    $('recAviso').innerHTML = imp.length ? '<div class="wait"><div><b>Recado importante da organização</b><br><span class="muted">' + esc(imp[0].titulo) + (imp.length > 1 ? ' e mais ' + (imp.length - 1) : '') + '</span></div><button class="btn sm" type="button" id="recVer">Ver</button></div>' : '';
    if ($('recVer')) $('recVer').onclick = function () { lAbaIr('mais'); };
  }
  var item = function (r) {
    return '<div class="rec' + (r.importante && !r.lido ? ' imp' : '') + '"><div class="who"><b>' + esc(r.titulo) + (r.importante ? ' <span class="tag d">Importante</span>' : '') + (r.so_voce ? ' <span class="tag">Só para sua loja</span>' : '') + '</b>' +
      '<span class="muted">' + quando(r.em) + '</span><span class="rectxt">' + esc(r.texto) + '</span></div>' + (r.lido ? '' : '<button class="btn sm" type="button" data-reclido="' + r.id + '">Li</button>') + '</div>';
  };
  box.innerHTML = '<div class="card' + (novos.some(function (r) { return r.importante; }) ? ' alert' : '') + '"><div class="headrow" style="margin-bottom:8px"><h2 style="font-size:20px;margin-bottom:0">Recados da organização' + (novos.length ? ' <span class="pill o">' + novos.length + '</span>' : '') + '</h2>' +
    '<button class="btn sm ghost" type="button" id="recFalar">' + (R.respostas_novas ? 'Ver resposta <span class="pill o">' + R.respostas_novas + '</span>' : R.tem_conversa ? 'Conversa com a organização' : 'Falar com a organização') + '</button></div>' +
    (novos.length ? novos.map(item).join('') : '<p class="muted" style="margin:0">Nenhum recado novo.</p>') +
    (lidos.length ? '<details class="recant"><summary>Recados já lidos (' + lidos.length + ')</summary>' + lidos.map(item).join('') + '</details>' : '') + '</div>';
  Array.prototype.forEach.call(box.querySelectorAll('[data-reclido]'), function (b) { b.onclick = function () {
    b.disabled = true; var id = +b.dataset.reclido;
    crpc('loja_recado_lido', { p_id: id }).then(function () { R.recados.forEach(function (r) { if (r.id === id) r.lido = true; }); recLojaDesenha(); })
      .catch(function (e) { b.disabled = false; toast(e.message, 'bad'); });
  }; });
  $('recFalar').onclick = function () { abrirConversa({ titulo: 'Conversa com a organização', eu: 'loja', carregar: function () { return crpc('loja_conversa'); }, enviar: function (t) { return crpc('loja_mensagem', { p_texto: t }); },
    depois: function () { R.respostas_novas = 0; R.tem_conversa = true; recLojaDesenha(); } }); };
}
/* Conversa (serve para a loja e para a organização). */
function abrirConversa(o) {
  var desenha = function (ms) {
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>' + esc(o.titulo) + '</h2>' +
      '<div class="conv" id="convL">' + (ms.length ? ms.map(function (m) { return '<div class="msg ' + (m.de === o.eu ? 'eu' : 'ele') + '"><span class="msgt">' + esc(m.texto) + '</span><span class="muted">' + (m.de === o.eu ? 'Você' : m.de === 'adm' ? 'Organização' : 'Loja') + ' · ' + quando(m.em) + '</span></div>'; }).join('')
        : '<p class="muted" style="margin:0">Nenhuma mensagem ainda. Escreva abaixo: a resposta aparece aqui e no painel.</p>') + '</div>' +
      '<form class="stack" id="convF" style="gap:8px" novalidate><label class="f" for="convT">Sua mensagem<textarea id="convT" rows="3" maxlength="1000"></textarea></label><p class="err" id="convErr" role="alert"></p><button class="btn hot" type="submit">Enviar</button></form>';
    $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
    var L = $('convL'); L.scrollTop = L.scrollHeight;
    $('convF').onsubmit = function (e) {
      e.preventDefault(); var t = $('convT').value.trim();
      if (t.length < 2) { $('convErr').textContent = 'Escreva a mensagem.'; return; }
      var b = this.querySelector('button[type=submit]'); b.disabled = true;
      o.enviar(t).then(function (ms2) { desenha(ms2); if (o.depois) o.depois(); }).catch(function (x) { b.disabled = false; $('convErr').textContent = x.message; });
    };
  };
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>' + esc(o.titulo) + '</h2><p class="spin">Carregando…</p>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  o.carregar().then(function (ms) { desenha(ms); if (o.depois) o.depois(); }).catch(function (x) { toast(x.message, 'bad'); closeSheet(); });
}
/* Organização: aba Recados. */
function rRecados() {
  if (!ui.recA) {
    if (!ui.recACarregando) { ui.recACarregando = true;
      rpc('adm_recados').then(function (r) { ui.recACarregando = false; ui.recA = r; ui.recN = r.novas; if (ui.admAba === 'recados') rRecados(); })
        .catch(function (x) { ui.recACarregando = false; ui.recA = { lojas: [], recados: [], conversas: [], novas: 0 }; toast(x.message, 'bad'); if (ui.admAba === 'recados') rRecados(); }); }
    view.innerHTML = '<div class="stack"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('recados') + '<p class="spin">Carregando…</p></div>';
    $('out').onclick = sair; ligaAdmAbas(); return;
  }
  var A = ui.recA, rasc = ui.recRasc || {};
  view.innerHTML = '<div class="stack"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('recados') +
    '<div class="card"><h2>Novo recado</h2><p class="muted">Aparece no painel da loja, que confirma com "Li". Nada é enviado por WhatsApp ou e-mail.</p>' +
    '<form class="stack" id="recF" style="gap:10px" novalidate><label class="f" for="recPara">Para<select id="recPara"><option value="">Todas as lojas</option>' + A.lojas.map(function (l) { return '<option value="' + l.id + '">' + esc(l.nome) + '</option>'; }).join('') + '</select></label>' +
    '<label class="f" for="recTit">Título<input type="text" id="recTit" maxlength="80" placeholder="Ex.: Horário do sorteio"></label>' +
    '<label class="f" for="recTxt">Recado<textarea id="recTxt" rows="4" maxlength="1000"></textarea></label>' +
    '<label class="chk" for="recImp"><input type="checkbox" id="recImp"><span><b>Importante</b>: fica destacado no painel até a loja marcar "Li"</span></label>' +
    '<p class="err" id="recErr" role="alert"></p><button class="btn hot" type="submit">Enviar recado</button></form></div>' +
    '<div class="card"><h2>Conversas com as lojas' + (A.novas ? ' <span class="pill o">' + A.novas + '</span>' : '') + '</h2>' + (A.conversas.length ? A.conversas.map(function (c) {
      return '<div class="pend"><div class="who"><b>' + esc(c.nome) + (c.nao_lidas ? ' <span class="tag d">' + c.nao_lidas + ' nova' + (c.nao_lidas > 1 ? 's' : '') + '</span>' : '') + '</b><span class="muted">' + (c.de === 'adm' ? 'Você: ' : '') + esc(String(c.ultima).slice(0, 110)) + ' · ' + quando(c.ultima_em) + '</span></div><button class="btn sm' + (c.nao_lidas ? '' : ' ghost') + '" type="button" data-conv="' + c.loja + '" data-nome="' + esc(c.nome) + '">' + (c.nao_lidas ? 'Responder' : 'Abrir') + '</button></div>'; }).join('')
      : '<p class="muted" style="margin:0">Nenhuma loja escreveu ainda. Para falar com uma loja, envie um recado só para ela.</p>') + '</div>' +
    '<div class="card"><h2>Recados enviados</h2>' + (A.recados.length ? A.recados.map(function (r) {
      return '<div class="rec"><div class="who"><b>' + esc(r.titulo) + (r.importante ? ' <span class="tag d">Importante</span>' : '') + '</b><span class="muted">' + quando(r.em) + ' · para ' + (r.loja ? esc(r.loja) : 'todas as lojas') + '</span><span class="rectxt">' + esc(r.texto) + '</span>' +
        '<span><span class="tag ' + (r.lidos >= r.alvo && r.alvo ? 'a' : 'p') + '">Lido por ' + r.lidos + ' de ' + r.alvo + '</span></span>' +
        (r.faltam.length ? '<details class="recant"><summary>Quem ainda não leu (' + r.faltam.length + ')</summary><p class="muted" style="margin:6px 0 0">' + r.faltam.map(esc).join(' · ') + '</p></details>' : '') + '</div>' +
        '<button class="link" type="button" data-recarq="' + r.id + '">Arquivar</button></div>'; }).join('')
      : '<p class="muted" style="margin:0">Nenhum recado enviado.</p>') + '<p class="muted" style="margin:10px 0 0">A contagem considera as lojas ativas. Arquivar tira o recado do painel das lojas.</p></div></div>';
  $('out').onclick = sair; ligaAdmAbas();
  $('recPara').value = rasc.para || ''; $('recTit').value = rasc.tit || ''; $('recTxt').value = rasc.txt || ''; $('recImp').checked = !!rasc.imp;
  var guarda = function () { ui.recRasc = { para: $('recPara').value, tit: $('recTit').value, txt: $('recTxt').value, imp: $('recImp').checked }; };
  ['recPara', 'recTit', 'recTxt', 'recImp'].forEach(function (k) { $(k).oninput = guarda; $(k).onchange = guarda; });
  var recarrega = function () { ui.recA = null; if (ui.admAba === 'recados') rRecados(); };
  $('recF').onsubmit = function (e) {
    e.preventDefault(); var tit = $('recTit').value.trim(), txt = $('recTxt').value.trim(), para = $('recPara').value;
    if (tit.length < 3) { $('recErr').textContent = 'Escreva o título.'; return; }
    if (txt.length < 3) { $('recErr').textContent = 'Escreva o recado.'; return; }
    var b = this.querySelector('button[type=submit]'); b.disabled = true;
    rpc('adm_recado_enviar', { p_titulo: tit, p_texto: txt, p_loja: para || null, p_importante: $('recImp').checked })
      .then(function () { ui.recRasc = null; toast(para ? 'Recado enviado para a loja.' : 'Recado enviado para todas as lojas.', 'ok'); recarrega(); })
      .catch(function (x) { b.disabled = false; $('recErr').textContent = x.message; });
  };
  Array.prototype.forEach.call(view.querySelectorAll('[data-recarq]'), function (b) { b.onclick = function () { b.disabled = true; rpc('adm_recado_arquivar', { p_id: +b.dataset.recarq }).then(function () { toast('Recado arquivado.', 'ok'); recarrega(); }).catch(function (x) { b.disabled = false; toast(x.message, 'bad'); }); }; });
  Array.prototype.forEach.call(view.querySelectorAll('[data-conv]'), function (b) { b.onclick = function () {
    var loja = b.dataset.conv;
    abrirConversa({ titulo: b.dataset.nome, eu: 'adm', carregar: function () { return rpc('adm_conversa', { p_loja: loja }); }, enviar: function (t) { return rpc('adm_responder', { p_loja: loja, p_texto: t }); },
      depois: function () { ui.recA = null; ui.recN = 0; ui.recNEm = 0; } });
  }; });
}
/* Etiqueta na aba Recados quando alguma loja escreveu (confere uma vez por minuto). */
function recadosNovas() {
  if (MODE !== 'adm' || ADM_EXTRAS || !session) return;
  if (ui.recNEm && Date.now() - ui.recNEm < 60000) return;
  ui.recNEm = Date.now();
  rpc('adm_recados_novas').then(function (n) { if (n !== ui.recN) { ui.recN = n; admNav(); } }).catch(function () {});
}
function lPainel() {
  var s = data.loja, ed = data.edicao, pend = data.leituras, url = (cfg.site || location.origin) + BASE + '/?l=' + s.codigo, fim = edEncerrada(ed);
  if (fim) { boletimLojaCarrega(); setTimeout(boletimLojaLiga, 0); }
  var aviso = s.situacao === 'pendente' ? '<div class="wait"><div><b>Cadastro em análise.</b><br><span class="muted">A administração do Circuito precisa aprovar sua loja. Assim que aprovar, os clientes já podem ler seu QR Code.</span></div></div>'
    : s.situacao === 'desativada' ? '<div class="wait"><div><b>Loja desativada pela administração.</b><br><span class="muted">Os clientes não conseguem pedir carimbo aqui nesta edição.</span></div></div>'
    : fim ? '<div class="fimed"><h2>Edição encerrada</h2><p>Obrigado por participar do Circuito do Comércio, ' + esc(ed.nome) + '. Veja abaixo o boletim de participação da sua loja.</p><p class="fimprox">Nos vemos na próxima edição!</p></div><div id="lBolet">' + boletimLojaHtml() + '</div>'
    : edLiquida(ed) ? '<div class="wait" id="edLiqAviso">' + edLiqAvisoHtml(ed) + '</div>'
    : !ed.aberta ? '<div class="wait"><div><b>Carimbos bloqueados.</b><br><span class="muted">Eles abrem sozinhos nos dias do Circuito, ' + edDays(ed) + '. Você já pode imprimir o cartaz.</span></div></div>' : '';
  var LQL = edLiquida(ed) && !fim;      /* edição da Liquida: sem pedidos de carimbo; o QR fica só em "Cartaz e QR Code" */
  lojaNav();
  view.innerHTML = '<div class="stack" id="lRaiz"><div class="headrow">' + sigEl(s) + '<h2>' + esc(s.nome) + '</h2><span class="pill">' + esc(ed.nome) + '</span><button class="link" type="button" id="meusDados">Meus dados</button><button class="link" type="button" id="out">Sair</button></div>' +
    '<div class="admtop"><button type="button" id="admMenu" aria-label="Abrir o menu">☰</button><h2 id="admTit">' + lojaTitulo(ui.lSec || 'inicio') + '</h2></div>' +
    '<div class="admsub" id="admSub" role="navigation" aria-label="Telas deste item" hidden></div>' +
    '<div class="wait sec-off" id="lPendBar"><div><b></b><br><span class="muted">O cliente está no balcão esperando.</span></div><button class="btn sm hot" type="button" id="lPendVai">Confirmar agora</button></div>' +
    (aviso ? '<div class="stack" data-sec="inicio">' + aviso + '</div>' : '') +
    /* Tela inicial: os pedidos de carimbo de um lado e o QR da loja do outro, sempre à vista (no celular, o QR vem logo abaixo). */
    '<div class="grid2 gsec lhome"><div class="stack" data-sec="inicio"' + (LQL ? ' hidden' : '') + '>' +
    '<div class="card' + (pend.length ? ' alert' : '') + '"><h2>Aguardando sua confirmação' + (pend.length ? ' <span class="pill o">' + pend.length + '</span>' : '') + '</h2>' +
    (pend.length ? pend.map(function (p) { return '<div class="pend"><div class="who"><b>' + esc(p.nome) + '</b><span class="muted">Leu o QR às ' + hhmm(p.em) + haMin(p.em) + (p.tem_visita ? ' · já tem a visita' : '') + '</span></div>' + (p.tem_visita ? '' : '<button class="btn sm" type="button" data-ok="' + p.id + '" data-k="visita">' + (regra().visita ? 'Visita' : 'Só visita') + '</button>') + '<button class="btn sm hot" type="button" data-ok="' + p.id + '" data-k="compra">' + (p.tem_visita || !regra().visita ? 'Compra' : 'Visita + compra') + '</button><button class="link" type="button" data-no="' + p.id + '">Recusar</button></div>'; }).join('') + '<p class="muted" style="margin:10px 0 0">Confirme só quem está na sua frente. O pedido some sozinho depois de 10 minutos.' + (regra().visita ? '' : ' Nesta edição só a compra vale carimbo; a visita fica registrada no seu boletim.') + '</p>'
      : '<p class="muted" style="margin:0">Nenhuma leitura no momento. Deixe esta tela aberta: quando um cliente ler o QR da loja, o nome dele aparece aqui.</p>') + '</div>' +
    '</div><div class="card lqr" data-sec="' + (LQL ? 'cartaz' : 'inicio cartaz') + '"><h2>QR fixo da loja</h2><p class="muted">É sempre o mesmo. O cliente pode ler daqui da tela ou do cartaz impresso.</p>' +
    '<div class="poster" id="cartaz"><span class="pill">Esta empresa faz parte do</span><h3>CIRCUITO <i>DO COMÉRCIO</i><sup class="tm">™</sup></h3><div class="qr">' + qrSvg(url) + '</div><b>' + esc(s.nome) + '</b><span class="muted">Aponte a câmera e peça seu carimbo</span><span class="muted">Código da loja: <span class="codebig">' + esc(s.codigo) + '</span></span></div>' +
    '<button class="btn ghost" type="button" id="print" style="margin-top:14px">Imprimir cartaz</button></div>' +
    '<div class="card lult" data-sec="inicio"' + (LQL ? ' hidden' : '') + '><h3>Últimos carimbos nesta loja</h3>' + (data.ultimos.length ? '<ul class="log">' + data.ultimos.map(function (x) { return '<li><span class="who">' + esc(x.nome) + '</span><span class="pill ' + (x.tipo === 'compra' ? 'o' : '') + '">' + x.tipo + '</span><time>' + hhmm(x.em) + '</time></li>'; }).join('') + '</ul>' : '<p class="muted" style="margin:0">Nenhum carimbo ainda.</p>') +
    '<button class="link" type="button" id="vt" style="padding-left:0;margin-top:10px">Ver termo de uso</button></div></div>' +
    /* Avisos e sugestões vêm depois, para o QR fixo não descer quando há muitos. */
    (s.situacao !== 'desativada' && (!s.endereco || s.lat == null) ? '<div class="wait" data-sec="inicio"><div><b>' + (s.endereco ? 'Falta marcar sua loja no mapa.' : 'Complete os dados da loja para aparecer no mapa.') + '</b><br><span class="muted">Os clientes veem no site o endereço, o horário e o contato das lojas participantes.</span></div><button class="btn sm" type="button" data-mapa="1">' + (s.endereco ? 'Marcar no mapa' : 'Completar agora') + '</button></div>' : '') +
    '<div class="card slcard" data-sec="inicio" id="lslHome" hidden></div><div class="card assoc" data-sec="inicio" id="lassocHome" hidden></div><div class="card" data-sec="inicio" id="lsegHome" hidden></div><div class="stack" data-sec="inicio"><button class="faqbtn" type="button" id="faqAbre">' + FAQ_ICO + '<span><b>Perguntas frequentes</b><small>Carimbos, QR Code, sorteio e prêmios: tire sua dúvida aqui</small></span><i aria-hidden="true">›</i></button>' + '<div id="recAviso"></div>' +
    (souFunc() ? '' : sugestoesLoja(s)) + '</div>' +
    '<div id="recBox" class="so-mais" data-sec="recados"></div><div class="stack" data-sec="brindes">' +
    ((data.entregas || []).length ? '<div class="card"><h2>Brindes e vale-compras para entregar</h2><p class="muted">Ganhadores do sorteio com itens da sua loja. Confira o nome e o número do cupom no comprovante do cliente e registre a entrega.</p>' +
      data.entregas.map(function (v) { return '<div class="pend"><div class="who"><b>' + esc(v.nome) + '</b><span class="muted">' + (v.valor == null ? esc(v.premio || 'Brinde') : 'Vale-compras de ' + brl(v.valor)) + ' · ' + ord(v.ordem) + ' · cupom nº ' + pad(v.numero) + (v.entregue_em ? ' · entregue em ' + dia(v.entregue_em) + ' às ' + hhmm(v.entregue_em) : '') + '</span></div>' + (v.entregue_em ? '<span class="pill g">Entregue</span><button class="link" type="button" data-ent="' + v.id + '" data-on="0">Desfazer</button>' : '<button class="btn sm hot" type="button" data-ent="' + v.id + '" data-on="1">Registrar entrega</button>') + '</div>'; }).join('') + '</div>' : '') +
    (function () { var os = data.ofertas || [], F = PREMIOS_FECHADOS;
      return '<div class="card so-mais"><div class="headrow" style="margin-bottom:8px"><h2 style="font-size:20px;margin-bottom:0">Brindes e vale-compras da sua loja' + (os.length ? ' <span class="pill">' + os.length + '</span>' : '') + '</h2>' + (F ? '<span class="tag">Cadastro encerrado</span>' : '<button class="btn sm" type="button" id="ofAdd">Adicionar</button>') + '</div>' +
        (F ? '<p class="muted" style="margin:0 0 8px"><b>Os prêmios desta edição já foram montados.</b> Não é mais possível incluir, alterar ou remover brindes e vale-compras. Para qualquer ajuste, fale com a administração.</p>' : '') +
        (os.length ? os.map(function (o, i) { return '<div class="pend"><div class="who"><b>' + oferta(o) + '</b>' + (o.alteracao_em ? '<span class="muted">Alteração pedida: <strong>' + oferta({ nome: o.novo_nome, valor: o.novo_valor }) + '</strong> · aguardando a administração</span>' : '') + '</div>' +
            (o.situacao === 'pendente' ? '<span class="tag p">Aguardando a administração</span>' : '<span class="tag a">' + (o.sorteado ? 'Sorteado' : o.ordem ? 'Aceito · ' + ord(o.ordem) : 'Aceito') + '</span>') +
            (o.sorteado || F ? '' : '<button class="link" type="button" data-ofed="' + i + '">Editar</button>') + (o.situacao === 'pendente' && !F ? '<button class="link" type="button" data-ofdel="' + o.id + '">Remover</button>' : '') + '</div>'; }).join('') +
          (F ? '' : '<p class="muted" style="margin:10px 0 0">A administração aceita cada item e monta os prêmios do sorteio. Você pode editar: antes do aceite a mudança vale na hora; depois do aceite, ela passa pela administração e o item continua valendo como está até lá. Depois de aceito, só a administração pode retirar.</p>')
          : (F ? '<p class="muted" style="margin:0">Nenhum item cadastrado nesta edição.</p>' : '<p class="muted" style="margin:0">Nenhum item cadastrado. Ofereça um brinde ou um vale-compras para o sorteio do Circuito.</p>')) + '</div>'; })() +
    '</div><div id="lMeus" data-sec="vitrine"></div><div id="liqBox" data-sec="vitrine"></div><div class="card stack" data-sec="equipe" id="lEquipe"></div>' +
    '<div class="tiles" data-sec="inicio"' + (LQL ? ' hidden' : '') + '><div class="tile"><b>' + data.visitas + '</b><span>visitas carimbadas</span></div><div class="tile"><b>' + data.compras + '</b><span>compras carimbadas</span></div><div class="tile"><b>' + (data.visitas ? Math.round(data.compras / data.visitas * 100) : 0) + '%</b><span>das visitas viraram compra</span></div></div>' +

    /* Logo da loja (script 86 do banco): só o dono troca; a nova vale na hora no carimbo, no mapa, na vitrine e no cartaz. */
    '<div class="card" data-sec="loja" id="lLogoCard"><div class="headrow" style="flex-wrap:nowrap">' + sigEl(s) + '<div style="margin-right:auto;min-width:0"><h2 style="font-size:20px;margin-bottom:2px">Logo da loja</h2><span class="muted">Aparece no carimbo, no mapa e na vitrine.</span></div>' +
      '<label class="btn sm ghost" for="lLogoNova" style="cursor:pointer;white-space:nowrap">Trocar logo</label><input type="file" id="lLogoNova" accept="image/*" hidden></div></div>' +
    '<div class="card" data-sec="loja" id="lsegCad" hidden></div><div class="card so-mais" data-sec="loja"><div class="headrow" style="margin-bottom:8px"><h2 style="font-size:20px;margin-bottom:0">Sua loja no mapa e experiência</h2><button class="btn sm ghost" type="button" data-mapa="1">Editar</button></div>' +
    '<div class="exp">' + (s.experiencia ? '<b>Experiência no Circuito</b> ' + esc(s.experiencia) + (s.experiencia_ok ? '' : '<br><span class="tag p">Aguardando a organização</span> <span class="muted">Aparece para os clientes depois de aceita.</span>') : '<b>Nenhuma experiência cadastrada.</b> Conte o que a loja oferece ao cliente nos dias do Circuito. Aparece para todos no mapa.') + '</div>' +
    (s.endereco ? '<p style="margin:0 0 4px"><b>Endereço</b> ' + esc(s.endereco) + '</p><p style="margin:0 0 4px"><b>Horário</b> ' + esc(s.horario || '') + '</p><p style="margin:0 0 4px"><b>Contato</b> ' + esc(s.contato || '') + '</p><p class="muted" style="margin:6px 0 0">' + (s.lat != null ? 'Ponto marcado no mapa.' : 'Ainda sem ponto no mapa.') + '</p>' : '<p class="muted" style="margin:0">Endereço, horário e contato ainda não informados.</p>') + '</div><div class="card stack" data-sec="dados" id="lDados"></div></div>';
  edLiqAvisoPinta();
  if ($('sugValeVai')) $('sugValeVai').onclick = function () { $('ofAdd').click(); };
  if ($('sugExpVai')) $('sugExpVai').onclick = function () { var b = view.querySelector('[data-mapa]'); if (b) { b.click(); setTimeout(function () { if ($('lexp')) { $('lexp').focus(); $('lexp').scrollIntoView({ block: 'center' }); } }, 400); } };
  Array.prototype.forEach.call(view.querySelectorAll('[data-sugnao]'), function (b) { b.onclick = function () {
    b.dataset.sugnao.split(' ').forEach(sugFechar); var it = b.closest('.sugitem'); if (it) it.remove();
    if ($('sugBox') && !$('sugBox').querySelector('.sugitem')) $('sugBox').remove();
  }; });
  Array.prototype.forEach.call(view.querySelectorAll('[data-ofed]'), function (b) { b.onclick = function () { abrirPremioEdit((data.ofertas || [])[+b.dataset.ofed]); }; });
  if ($('faqAbre')) $('faqAbre').onclick = abrirFaqLoja;
  if ($('ofAdd')) $('ofAdd').onclick = function () {
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Oferecer para o sorteio</h2><p class="muted" style="margin:0">O ganhador retira na sua loja. Vale-compras só pode ser usado na sua loja.</p>' +
      '<form class="stack" id="of" style="gap:12px" novalidate><div class="frow"><label class="chk" for="otV"><input type="radio" name="ot" id="otV" value="vale" checked><span>Vale-compras</span></label><label class="chk" for="otB"><input type="radio" name="ot" id="otB" value="brinde"><span>Brinde</span></label></div>' +
      '<label class="f" for="ov" id="ovL">Valor do vale-compras (R$)<input type="text" id="ov" inputmode="decimal" placeholder="100,00" autocomplete="off"></label>' +
      '<label class="f" for="od" id="odL" hidden>Descrição do brinde<input type="text" id="od" maxlength="80" placeholder="Ex.: Kit de material escolar" autocomplete="off"></label>' +
      '<label class="f" for="oq">Quantidade<input type="text" id="oq" inputmode="numeric" value="1" autocomplete="off"></label>' +
      '<div class="err" id="oErr" role="alert"></div><button class="btn" type="submit">Enviar para a administração</button></form>';
    $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
    var troca = function () { var b = $('otB').checked; $('ovL').hidden = b; $('odL').hidden = !b; };
    $('otV').onchange = troca; $('otB').onchange = troca;
    $('of').addEventListener('submit', function (ev) { ev.preventDefault();
      var b = $('otB').checked, q = parseInt($('oq').value, 10), v = null, d = null;
      if (b) { d = $('od').value.trim(); if (d.length < 3) { $('oErr').textContent = 'Descreva o brinde.'; return; } }
      else { var t = $('ov').value.replace(/[^0-9.,]/g, ''); if (t.indexOf(',') >= 0) t = t.replace(/\./g, '').replace(',', '.'); v = parseFloat(t); if (!(v > 0)) { $('oErr').textContent = 'Informe o valor do vale-compras.'; return; } }
      if (!(q >= 1 && q <= 20)) { $('oErr').textContent = 'A quantidade deve ficar entre 1 e 20.'; return; }
      crpc('loja_premio_add', { p_tipo: b ? 'brinde' : 'vale', p_valor: v, p_descricao: d, p_qtd: q }).then(function () { closeSheet(); toast('Enviado. Aguarde o aceite da administração.', 'ok'); return refresh(true); }).catch(function (x) { $('oErr').textContent = x.message; }); });
  };
  Array.prototype.forEach.call(view.querySelectorAll('[data-ofdel]'), function (b) { b.onclick = function () { b.disabled = true; crpc('loja_premio_del', { p_id: +b.dataset.ofdel }).then(function () { toast('Item removido.', 'ok'); return refresh(true); }).catch(function (x) { toast(x.message, 'bad'); refresh(true); }); }; });
  if ($('lLogoNova')) $('lLogoNova').onchange = function (e) {
    var arq = e.target.files[0]; e.target.value = ''; if (!arq) return;
    readLogo(arq, function (d) {
      if (!d) { toast('Não foi possível ler a imagem. Tente um PNG ou JPG.', 'bad'); return; }
      $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Trocar logo</h2><div class="stack">' +
        '<div class="headrow lgprev"><img class="sig" src="' + d + '" alt=""><span>Assim a logo aparece para o cliente.</span></div>' +
        '<div class="err" id="lgErr" role="alert"></div><button class="btn" type="button" id="lgSalvar">Usar esta logo</button></div>';
      $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
      $('lgSalvar').onclick = function () { var b = this; b.disabled = true;
        crpc('loja_logo_salvar', { p_logo: d }).then(function () { closeSheet(); toast('Logo trocada.', 'ok'); return refresh(true); })
          .catch(function (x) { b.disabled = false; $('lgErr').textContent = /loja_logo_salvar|schema cache|não encontrad/i.test(x.message || '') ? 'A troca de logo ainda não está ligada. Fale com a organização.' : x.message; }); };
    });
  };
  Array.prototype.forEach.call(view.querySelectorAll('[data-mapa]'), function (b) { b.onclick = function () {
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Sua loja no mapa</h2><form class="stack" id="mf" novalidate>' + mapaCampos(s, true) + '<div class="err" id="mErr" role="alert"></div><button class="btn" type="submit">Salvar</button></form>';
    $('shX').onclick = closeSheet; $('sheetBg').classList.add('on'); mapaLigar(s);
    if ($('lexpes')) crpc('loja_experiencia_es').then(function (r) { if ($('lexpes')) { $('lexpes').value = (r && r.texto) || ''; $('lexpes').disabled = false; } }).catch(function () {});
    $('mf').addEventListener('submit', function (ev) { ev.preventDefault(); var M = mapaLer(); if (M.err) { $('mErr').textContent = M.err; return; }
      var antes = M.args.p_experiencia && M.args.p_experiencia_es === '' ? traduzirES(M.args.p_experiencia).then(function (t) { M.args.p_experiencia_es = t; }).catch(function () { delete M.args.p_experiencia_es; }) : Promise.resolve();
      antes.then(function () { return crpc('loja_dados_salvar', M.args); }).then(function () { closeSheet(); toast('Dados do mapa salvos.', 'ok'); return refresh(true); }).catch(function (x) { $('mErr').textContent = x.message; }); });
  }; });
  $('out').onclick = sair; $('print').onclick = function () { printEl($('cartaz')); }; $('vt').onclick = function () { showTerm('loja'); };
  $('meusDados').onclick = function () { abrirMeusDados('loja'); };
  if (!document.getElementById('appConv')) { view.insertAdjacentHTML('afterbegin', appConviteHtml()); appConviteLiga(); }
  liqLoja();
  recLoja();
  lojaSecAplica(); lojaQuem(); lojaMeus();
  if (ui.lSec === 'equipe') lojaEquipe();
  if (ui.lSec === 'dados') lojaDados();
  $('admMenu').onclick = function () { document.body.classList.add('admnav-open'); };
  $('lPendVai').onclick = function () { lojaIr('inicio'); };
  Array.prototype.forEach.call(view.querySelectorAll('[data-ent]'), function (b) { b.onclick = function () { b.disabled = true; act(function () { return crpc('registrar_entrega', { p_premio: +b.dataset.ent, p_entregue: b.dataset.on === '1' }); }, b.dataset.on === '1' ? 'Entrega registrada.' : 'Entrega desfeita.'); }; });
  Array.prototype.forEach.call(view.querySelectorAll('[data-ok]'), function (b) { b.onclick = function () { b.disabled = true; crpc('confirmar_leitura', { p_id: +b.dataset.ok, p_tipo: b.dataset.k }).then(function (r) { if (r && r.espera) { toast(r.espera, 'bad'); b.disabled = false; return; }   /* freio automático: a loja espera uns segundos e confirma de novo */
    toast((r.carimbos === 2 ? '2 carimbos para ' : r.carimbos === 1 ? '1 carimbo para ' : 'Visita registrada para ') + r.cliente + '.', 'ok'); return refresh(true); }).catch(function (x) { toast(x.message, 'bad'); refresh(true); }); }; });
  Array.prototype.forEach.call(view.querySelectorAll('[data-no]'), function (b) { b.onclick = function () { act(function () { return crpc('recusar_leitura', { p_id: +b.dataset.no }); }, 'Leitura recusada.'); }; });
}

/* ====================== ENTIDADE e ADM: login ====================== */
function staffLogin(eyebrow, titulo) {
  view.innerHTML = '<form class="card stack auth" id="f" novalidate><div><p class="eyebrow">' + eyebrow + '</p><h2 style="font-size:24px;font-weight:900">' + titulo + '</h2></div>' +
    '<label class="f" for="mail">E-mail<input type="email" id="mail" autocomplete="email"></label><label class="f" for="pass">Senha<input type="password" id="pass" autocomplete="current-password"></label>' +
    '<div class="err" id="err" role="alert"></div><button class="btn" type="submit">Entrar</button></form>';
  $('f').addEventListener('submit', function (e) {
    e.preventDefault(); var form = e.target; lock(form, true);
    signIn($('mail').value.trim().toLowerCase(), $('pass').value).then(function () { return refresh(true); }).catch(function (x) { lock(form, false); $('err').textContent = x.message; });
  });
}

/* ====================== ENTIDADE ====================== */
/* Sorteio ao vivo: contagem 3-2-1 (dá para cancelar), sorteia no servidor e revela o ganhador com papel picado.
   O sorteio só acontece quando a contagem termina; a animação não escolhe nada, só mostra o que o banco devolveu. */
function sorteioAoVivo(s) {
  if ($('sortFx')) return;
  var calmo = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var fx = document.createElement('div'); fx.id = 'sortFx'; fx.setAttribute('role', 'dialog'); fx.setAttribute('aria-modal', 'true'); fx.setAttribute('aria-label', 'Sorteio do ' + ord(s.ordem));
  fx.innerHTML = '<canvas id="sortCv" aria-hidden="true"></canvas><div class="sortbox"><p class="sorteye">' + ord(s.ordem) + '</p><div id="sortMeio" aria-live="assertive"><b class="sortnum" id="sortN">3</b></div>' +
    '<p class="sortitens">' + s.vales.map(function (v) { return oferta(v) + ' (' + esc(v.loja || '') + ')'; }).join(' · ') + '</p><button class="btn ghost" type="button" id="sortX">Cancelar</button></div>';
  document.body.appendChild(fx); ui.lock = true;
  var n = 3, timer = null, fechar = function () { clearInterval(timer); confeteParar(); if (fx.parentNode) fx.parentNode.removeChild(fx); ui.lock = false; render(); };
  $('sortX').onclick = fechar; $('sortX').focus();
  var sortear = function () {
    $('sortX').hidden = true; $('sortMeio').innerHTML = '<b class="sortwait">Sorteando…</b>';
    rpc('sortear', { p_sorteio: s.id }).then(function (r) {
      $('sortMeio').innerHTML = '<span class="sortcup">Cupom nº ' + pad(r.numero) + '</span><b class="sortnome">' + esc(r.nome) + '</b>';
      fx.classList.add('revelou'); $('sortX').textContent = 'Continuar'; $('sortX').className = 'btn hot'; $('sortX').hidden = false; $('sortX').focus();
      $('sortX').onclick = function () { fechar(); };
      confete($('sortCv'));      /* o papel picado toca sempre: é o que a plateia espera ver; só os outros movimentos respeitam "reduzir animações" */
      refresh(true);
    }).catch(function (x) { fechar(); toast(x.message, 'bad'); refresh(true); });
  };
  timer = setInterval(function () {
    n -= 1;
    if (n > 0) { var e = $('sortN'); e.textContent = n; if (!calmo) { e.classList.remove('pulsa'); void e.offsetWidth; e.classList.add('pulsa'); } }
    else { clearInterval(timer); sortear(); }
  }, 1000);
  if (!calmo) $('sortN').classList.add('pulsa');
}
var confeteQuadro = 0;
function confeteParar() { if (confeteQuadro) { (window.cancelAnimationFrame || clearTimeout)(confeteQuadro); clearTimeout(confeteQuadro); } confeteQuadro = 0; }
function confete(cv) {
  var x = cv && cv.getContext && cv.getContext('2d'); if (!x) return;
  var dpr = Math.min(2, window.devicePixelRatio || 1), W = window.innerWidth, H = window.innerHeight;
  cv.width = Math.round(W * dpr); cv.height = Math.round(H * dpr); x.setTransform(dpr, 0, 0, dpr, 0, 0);
  var cores = ['#f0532d', '#f7a823', '#35b37e', '#4aa3ff', '#ffffff', '#ff5fa2', '#ffe14d'], ps = [], t0 = Date.now(), DUR = 9000, k = Math.max(1, Math.min(2.2, W / 1000));
  var n = Math.max(120, Math.min(420, Math.round(W * H / 4500)));
  for (var i = 0; i < n; i++) ps.push({ x: Math.random() * W, y: i % 3 === 0 ? Math.random() * H * 0.6 : -30 - Math.random() * H,      /* um terço já nasce na tela: o efeito aparece no mesmo instante */
    w: (8 + Math.random() * 9) * k, h: (12 + Math.random() * 12) * k, vx: (-1.5 + Math.random() * 3) * k, vy: (2.2 + Math.random() * 3.8) * k, r: Math.random() * 6.28, vr: -0.18 + Math.random() * 0.36, c: cores[i % cores.length], o: Math.random() * 6.28 });
  var passo = function () {
    var t = Date.now() - t0; x.clearRect(0, 0, W, H); x.globalAlpha = t > DUR - 1500 ? Math.max(0, (DUR - t) / 1500) : 1;
    for (var j = 0; j < ps.length; j++) { var p = ps[j]; p.x += p.vx + Math.sin(t / 400 + p.o) * 1.3 * k; p.y += p.vy; p.r += p.vr;
      if (p.y > H + 40 && t < DUR - 3000) { p.y = -30; p.x = Math.random() * W; }
      var f = 0.25 + 0.75 * Math.abs(Math.cos(t / 280 + p.o));
      x.save(); x.translate(p.x, p.y); x.rotate(p.r); x.fillStyle = p.c; x.fillRect(-p.w / 2, -p.h * f / 2, p.w, p.h * f); x.restore(); }
    if (t < DUR) confeteQuadro = (window.requestAnimationFrame || function (fn) { return setTimeout(fn, 33); })(passo); else { x.clearRect(0, 0, W, H); confeteQuadro = 0; }
  };
  confeteParar(); passo();
}
/* Entidade (e organização): trocar a própria senha de e-mail, já logado. */
function abrirSenhaStaff() {
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Trocar senha</h2><form class="stack" id="ssf" style="gap:12px" novalidate>' +
    '<label class="f" for="ss1">Senha nova (8 ou mais caracteres)<input type="password" id="ss1" maxlength="72" autocomplete="new-password"></label>' +
    '<label class="f" for="ss2">Repita a senha nova<input type="password" id="ss2" maxlength="72" autocomplete="new-password"></label>' +
    '<p class="err" id="ssErr" role="alert"></p><button class="btn" type="submit">Trocar a senha</button></form>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  $('ssf').onsubmit = function (e) {
    e.preventDefault(); var a = $('ss1').value, b = $('ss2').value, bt = this.querySelector('button[type=submit]');
    var err = a.length < 8 ? 'A senha precisa ter 8 ou mais caracteres.' : a !== b ? 'As duas senhas não são iguais.' : '';
    $('ssErr').textContent = err; if (err) return;
    bt.disabled = true;
    sb.auth.updateUser({ password: a }).then(function (r) {
      bt.disabled = false;
      if (r.error) { $('ssErr').textContent = /same|different from the old/i.test(r.error.message) ? 'A senha nova é igual à atual.' : /reauth|recent/i.test(r.error.message) ? 'Por segurança, saia, entre de novo e repita a troca.' : human(r.error.message); return; }
      closeSheet(); toast('Senha trocada. Use a nova no próximo acesso.', 'ok');
    }).catch(function (x) { bt.disabled = false; $('ssErr').textContent = human(x.message); });
  };
}
function rEnt(d, topo) {
  if (!d) {
    if (!session) return staffLogin('Painel da entidade', 'Acesso da entidade organizadora');
    if (!data) return carregando();
    d = data;
  }
  var ss = d.sorteios, feitos = ss.filter(function (s) { return s.ganhador; }).length;
  view.innerHTML = '<div class="stack">' + (topo || '<div class="headrow"><h2>' + esc(d.entidade) + '</h2><span class="pill">' + esc(d.edicao.nome) + '</span><button class="link" type="button" id="entSenha">Trocar senha</button><button class="link" type="button" id="out">Sair</button></div>') +
    '<div class="tiles"><div class="tile"><b>' + d.cupons_total + '</b><span>cupons concorrendo</span></div><div class="tile"><b>' + ss.length + '</b><span>' + (ss.length === 1 ? 'prêmio' : 'prêmios') + '</span></div><div class="tile"><b>' + feitos + '</b><span>já sorteados</span></div></div>' +
    '<div class="card"><h2>Sorteio</h2><p class="muted">Cada passaporte completo vale um cupom. Quem já ganhou um prêmio sai dos sorteios seguintes.</p>' +
    (ss.length ? ss.map(function (s, i) { var w = s.ganhador; return '<div class="prize"><div><b>' + ord(s.ordem) + '</b> · ' + s.qtd + (s.qtd === 1 ? ' item' : ' itens') + '<br><span class="muted">' + s.vales.map(function (v) { return oferta(v) + ' (' + esc(v.loja || '') + ')'; }).join(' · ') + '</span>' + (w ? '<br><span class="win">Cupom nº ' + pad(w.numero) + ' · ' + esc(w.nome) + '</span>' : '') + '</div>' + (w ? '<button class="btn sm ghost" type="button" data-doc="' + i + '">Comprovante</button>' : '<button class="btn sm hot" type="button" data-p="' + s.id + '"' + (s.qtd ? '' : ' disabled') + '>Sortear</button>') + '</div>'; }).join('') : '<p class="muted" style="margin:0">Nenhum prêmio montado ainda. ' + (topo ? 'Monte os prêmios no menu Prêmios.' : 'A organização do Circuito monta os prêmios.') + '</p>') + '</div></div>';
  $('out').onclick = sair; if ($('entSenha')) $('entSenha').onclick = abrirSenhaStaff;
  Array.prototype.forEach.call(view.querySelectorAll('[data-doc]'), function (b) { b.onclick = function () { var s = ss[+b.dataset.doc]; abrirDoc({ edicao: d.edicao.nome, nome: s.ganhador.nome, numero: s.ganhador.numero, ordem: s.ordem, sorteado_em: s.sorteado_em, vales: s.vales, semEntrega: true, assina: ui.ents && ui.ents.length ? ui.ents : [d.entidade || 'Entidade', null] }); }; });
  if (!ui.ents && !ui.entsPedido) { ui.entsPedido = true; rpc('entidades_do_sorteio').then(function (l) { ui.ents = l || []; }).catch(function () {}); }   /* nomes para as linhas de assinatura */
  Array.prototype.forEach.call(view.querySelectorAll('[data-p]'), function (b) { b.onclick = function () { var s = ss.filter(function (x) { return x.id === +b.dataset.p; })[0]; if (s) sorteioAoVivo(s); }; });
  if (topo) ligaAdmAbas();
}
/* O sorteio dentro do painel (menu Sorteio): a mesma tela, com os dados do sorteio buscados à parte e renovados quando o painel muda. */
function rSorteio() {
  var S = ui.sor || (ui.sor = {});
  if (S.j !== lastJson && !S.ped) {
    S.ped = true; var j = lastJson;
    rpc('painel_entidade').then(function (r) { S.ped = false; S.d = r; S.j = j; S.erro = ''; if (ui.admAba === 'sorteio') rSorteio(); })
      .catch(function (x) { S.ped = false; S.d = null; S.j = j; S.erro = x.message; if (ui.admAba === 'sorteio') rSorteio(); });
  }
  var topo = '<div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('sorteio');
  if (S.d) return rEnt(S.d, topo);
  view.innerHTML = '<div class="stack">' + topo + '<div class="card"><h2>Sorteio</h2><p class="muted" style="margin:0">' + (S.erro ? esc(S.erro) : 'Carregando…') + '</p></div></div>';
  $('out').onclick = sair; ligaAdmAbas();
}

/* ====================== ADM ====================== */
/* Cadastro de brindes e vale-compras pelas lojas. true = encerrado: os prêmios da edição já foram montados (03/12/2026),
   então o painel da loja não deixa mais incluir, alterar nem remover itens. Para reabrir na próxima edição, volte para false. */
var PREMIOS_FECHADOS = false;
/* Cadastro de empresas novas: sempre aberto (decisão de 16/12/2026). A loja nova entra como pendente e a organização aprova.
   true mostraria só "Entrar" na tela de entrada da loja. */
var LOJAS_FECHADAS = false;
/* Cartazes de balcão: uma folha A4 por loja ativa, com a logo que a loja cadastrou, o QR fixo dela e o código.
   Sai pela impressão do navegador ("Salvar como PDF"). Só lê dados: a lista de lojas do adm e as logos da lista pública. */
var QR_LIBS = ['https://cdn.jsdelivr.net/npm/qrcode-generator@1.4.4/qrcode.js', 'https://unpkg.com/qrcode-generator@1.4.4/qrcode.js'];
function qrCarrega() {
  if (window.qrcode) return Promise.resolve(true);
  var tenta = function (i) {
    return new Promise(function (fim) {
      var feito = false, acaba = function (v) { if (!feito) { feito = true; fim(v); } };
      var sc = document.createElement('script'); sc.src = QR_LIBS[i];
      sc.onload = function () { acaba(!!window.qrcode); }; sc.onerror = function () { sc.remove(); acaba(false); };
      setTimeout(function () { acaba(!!window.qrcode); }, 15000); document.head.appendChild(sc);
    }).then(function (ok) { return ok || (i + 1 < QR_LIBS.length ? tenta(i + 1) : false); });
  };
  return tenta(0);
}
var CZ_CSS = "#cartazes{display:none}@page cartaz{size:A4 portrait;margin:0}body.so-cartazes>*:not(#cartazes){display:none!important}body.so-cartazes{background:#e9e4d8!important;margin:0!important;padding:0!important}body.so-cartazes #cartazes{display:block!important}body.so-cartazes #cartazes,body.so-cartazes #cartazes *{visibility:visible!important}.cz-bar{position:sticky;top:0;z-index:5;display:flex;gap:10px;align-items:center;flex-wrap:wrap;padding:10px 14px;background:#1d2a44;color:#fff;font-family:Figtree,Arial,sans-serif;font-size:15px}.cz-bar span{flex:1;min-width:200px}.cz-bar button{font:inherit;font-weight:700;border:0;border-radius:10px;padding:9px 16px;cursor:pointer;background:#f5a623;color:#1d2a44}.cz-bar button+button{background:transparent;color:#fff;border:2px solid #fff}.cz{box-sizing:border-box;width:210mm;max-width:100%;margin:14px auto;background:#fff;padding:0 14mm 12mm;display:flex;flex-direction:column;align-items:center;gap:9mm;text-align:center;color:#1d2a44;font-family:Figtree,Arial,sans-serif;overflow:hidden}.cz-topo{align-self:stretch;margin:0 -14mm;background:#1d2a44;color:#fff;padding:8mm 10mm 7mm;display:flex;flex-direction:column;gap:1mm;align-items:center}.cz-topo span{font-size:15pt;font-weight:600}.cz-topo b{font-family:Montserrat,Arial,sans-serif;font-weight:900;font-size:36pt;line-height:1.05}.cz-topo b i{font-style:normal;color:#f04e23}.cz-topo b sup{font-size:12pt}.cz-topo em{font-style:normal;font-size:14pt;font-weight:700;color:#f5a623}.cz-loja{display:flex;flex-direction:column;align-items:center;gap:4mm}.cz-loja img{width:36mm;height:36mm;border-radius:50%;object-fit:cover;border:1mm solid #1d2a44}.cz-loja h1{font-family:Montserrat,Arial,sans-serif;font-weight:900;font-size:24pt;line-height:1.1;margin:0;max-width:170mm;overflow-wrap:anywhere}.cz-qr{width:84mm;height:84mm;padding:5mm;border:1.2mm solid #f04e23;border-radius:6mm;background:#fff;box-sizing:content-box}.cz-qr svg{width:100%;height:100%;display:block}.cz-ch{font-size:23pt;font-weight:700;line-height:1.2;margin:0}.cz-ch b{color:#f04e23}.cz-pe{font-size:13pt;line-height:1.5;margin:0;color:#3c4763}@media print{.cz-bar{display:none!important}body.so-cartazes{background:#fff!important}.cz{page:cartaz;width:auto;margin:0;padding-bottom:0;break-after:page;page-break-after:always;break-inside:avoid;page-break-inside:avoid;-webkit-print-color-adjust:exact;print-color-adjust:exact}.cz:last-child{break-after:auto;page-break-after:auto}}";
function cartazesHtml(lojas, logos, edicao) {
  var site = (cfg.site || location.origin) + BASE, mostra = site.replace(/^https?:\/\//, '');
  return lojas.map(function (l) {
    var lg = logos[l.id];
    return '<section class="cz"><div class="cz-topo"><span>Esta empresa faz parte do</span><b>CIRCUITO <i>DO COMÉRCIO</i><sup>™</sup></b>' + (edicao ? '<em>' + esc(edicao) + '</em>' : '') + '</div>' +
      '<div class="cz-loja">' + (logoOk(lg) ? '<img src="' + lg + '" alt="">' : '') + '<h1>' + esc(l.nome) + '</h1></div>' +
      '<div class="cz-qr">' + qrSvg(site + '/?l=' + l.codigo) + '</div>' +
      '<p class="cz-ch">Aponte a câmera do celular<br>e peça o seu <b>carimbo</b></p>' +
      '<p class="cz-pe">' + regra().n + ' carimbos = 1 cupom para o sorteio · Código da loja: <b>' + esc(l.codigo) + '</b><br>' + esc(mostra) + '</p></section>';
  }).join('');
}
function cartazesTodos(btn) {
  var txt = btn.textContent; btn.disabled = true; btn.textContent = 'Preparando…';
  var fim = function () { btn.disabled = false; btn.textContent = txt; };
  Promise.all([qrCarrega(), rpc('lojas_publicas')]).then(function (r) {
    if (!r[0]) throw new Error('Não foi possível carregar o gerador de QR Code. Confira a internet e tente de novo.');
    var logos = {}, publica = {}; (r[1] || []).forEach(function (l) { publica[l.id] = 1; logos[l.id] = l.logo; });
    var ls = data.lojas.filter(function (l) { return publica[l.id] && !l.demo; }).sort(function (a, b) { return String(a.nome).localeCompare(String(b.nome), 'pt-BR'); });
    if (!ls.length) throw new Error('Nenhuma loja ativa para gerar cartaz.');
    /* o estilo dos cartazes vai junto com o código, para não depender de o navegador ter baixado o style.css novo */
    if (!$('czCss')) { var stl = document.createElement('style'); stl.id = 'czCss'; stl.textContent = CZ_CSS; document.head.appendChild(stl); }
    var box = $('cartazes'); if (!box) { box = document.createElement('div'); box.id = 'cartazes'; document.body.appendChild(box); }
    /* Os cartazes abrem na tela, no lugar do painel, e ficam ali até o "Fechar": a impressão não depende do momento em que o navegador avisa que terminou. */
    box.innerHTML = '<div class="cz-bar"><span><b>' + ls.length + ' cartazes</b> · uma folha A4 por loja. Na impressão, escolha "Salvar como PDF".</span><button type="button" id="czImp">Imprimir ou salvar PDF</button><button type="button" id="czFechar">Fechar</button></div>' + cartazesHtml(ls, logos, data.edicao && data.edicao.nome);
    var imgs = Array.prototype.slice.call(box.querySelectorAll('img'));
    return Promise.all(imgs.map(function (im) { return im.decode ? im.decode().catch(function () {}) : null; })).then(function () {
      document.body.classList.add('so-cartazes'); try { window.scrollTo(0, 0); } catch (e) {}
      $('czImp').onclick = function () { window.print(); };
      $('czFechar').onclick = function () { document.body.classList.remove('so-cartazes'); box.innerHTML = ''; };
      fim();
    });
  }).catch(function (x) { fim(); toast(x.message, 'bad'); });
}
function rAdm() {
  if (!session) { admNavTira(); return staffLogin('Administração', 'Acesso do organizador'); }
  if (!data) return carregando();
  if (ADM_EXTRAS && ui.admAba !== 'testes') ui.admAba = 'liquida';
  if (!ADM_EXTRAS) modCarrega();
  if (!ADM_EXTRAS && (ui.admAba === 'testes' || (ui.admAba === 'liquida' && !modTem('liquida')))) ui.admAba = 'painel';
  if (ADM_EXTRAS && ui.admAba === 'resultados') ui.admAba = 'liquida';
  if (ui.admAba === 'relatorios') return rRelatorios();
  if (ui.admAba === 'alertas' && !ehPlataforma()) return admIr('inicio');
  if (ui.admAba === 'alertas') return rAlertas();
  if (ui.admAba === 'historico') return rHistorico();
  if (ui.admAba === 'sorteio') return rSorteio();
  if (ui.admAba === 'sorteiolojas') return rSorteioLojas();
  if (ui.admAba === 'plataforma') return rPlataforma();
  if (ui.admAba === 'resultados') return rResultados();
  if (ui.admAba === 'indicadores') return rIndicadores();
  if (ui.admAba === 'comparativo') return rComparativo();
  if (ui.admAba === 'comparageral') return ehPlataforma() ? rComparaGeral() : (ui.admAba = 'comparativo', rComparativo());
  if (ui.admAba === 'recados') return rRecados();
  if (ui.admAba === 'liquida') return rLiqAdm();
  if (ui.admAba === 'testes') return rTestes();
  var e = data.edicao, t = data.totais, modes = [['fechado', 'Bloqueado'], ['auto', 'Automático nas datas'], ['aberto', 'Liberado agora']];
  /* Tipo da edição (script 81): Circuito usa carimbos; Liquida acontece na vitrine. Em banco sem o script, e.tipo não vem e tudo fica como antes. */
  var LQ = edLiquida(e), TIPO = e.tipo !== undefined;
  var edPill = LQ ? '<span class="pill pine">Vitrine de ofertas</span>' : '<span class="pill ' + (e.aberta ? 'pine' : 'o') + '">' + (e.aberta ? 'Carimbos liberados' : 'Carimbos bloqueados') + '</span>';
  var tipoSeg = function (id, atual) { return '<div class="seg" id="' + id + '"><button type="button" data-tipo="circuito" aria-pressed="' + (atual === 'circuito') + '">Circuito · carimbos</button><button type="button" data-tipo="liquida" aria-pressed="' + (atual === 'liquida') + '">Liquida · vitrine de ofertas</button></div>'; };
  var sit = { pendente: ['p', 'Aguardando aprovação'], ativa: ['a', 'Ativa'], desativada: ['d', 'Desativada'] };
  view.innerHTML = '<div class="stack"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('painel') +
    (t.lojas_pendentes ? '<div class="wait" data-sec="lojas"><div><b>' + t.lojas_pendentes + (t.lojas_pendentes === 1 ? ' loja aguardando' : ' lojas aguardando') + ' sua aprovação.</b><br><span class="muted">Veja na tabela abaixo.</span></div></div>' : '') +
    '<div class="grid2" data-sec="inicio"><div class="card admat" id="admAt">' + admAtencao() + '</div>' +
      '<div class="card stack"><div class="headrow"><h2 style="font-size:20px;margin-bottom:0">' + esc(e.nome) + '</h2>' + edPill + '</div>' +
      '<p class="muted" style="margin:0">' + (LQ ? 'Edição da Liquida: acontece na vitrine de ofertas, ' + edDays(e) + '. Não há carimbos nesta edição.' : { fechado: 'Ninguém carimba. Clientes e lojas podem se cadastrar antes do evento.', auto: 'Abre e fecha sozinho: só carimba ' + edDays(e) + ' (horário de Brasília).', aberto: 'Carimbos liberados até você bloquear, mesmo fora das datas.' }[e.modo]) + '</p>' +
      '<button class="btn sm ghost" type="button" data-ir="datas" style="align-self:flex-start">' + (LQ ? 'Mudar datas' : 'Mudar datas e horários') + '</button></div></div>' +
    '<div class="card stack liqcard" data-sec="inicio" id="liqCard" hidden></div>' +
    '<div class="grid2 gsec"><div class="card stack" data-sec="datas"><div class="headrow"><h2 style="font-size:20px;margin-bottom:0">Edição atual: ' + esc(e.nome) + '</h2>' + edPill + '</div>' +
    (TIPO && e.id != null ? '<div><h3>Tipo da edição</h3>' + (t.carimbos ? '<p class="muted" style="margin:0">' + (LQ ? 'Liquida · vitrine de ofertas' : 'Circuito · carimbos') + '. Como a edição já tem carimbos, o tipo não muda mais.</p>' : tipoSeg('edTipo', e.tipo) +
      '<p class="muted" style="margin:8px 0 0">' + (LQ ? 'Acontece na vitrine de ofertas. Não há carimbos, cupons nem sorteio, e as datas abaixo são as mesmas da vitrine.' : 'O cliente junta carimbos nas lojas e concorre ao sorteio.') + '</p>') + '</div>' : '') +
    (LQ ? '' : '<div><h3>Liberação dos carimbos</h3><div class="seg">' + modes.map(function (m) { return '<button type="button" data-mode="' + m[0] + '" aria-pressed="' + (e.modo === m[0]) + '">' + m[1] + '</button>'; }).join('') + '</div>' +
    '<p class="muted" style="margin:8px 0 0">' + ({ fechado: 'Ninguém carimba. Clientes e lojas podem se cadastrar antes do evento.', auto: 'Abre e fecha sozinho: só carimba ' + edDays(e) + ' (horário de Brasília).', aberto: 'Carimbos liberados até você bloquear, mesmo fora das datas.' }[e.modo]) + '</p></div>') +
    '<div class="frow"><label class="f" for="ed1">Primeiro dia<input type="date" id="ed1" value="' + e.d1 + '"></label><label class="f" for="ed2">Último dia<input type="date" id="ed2" value="' + e.d2 + '"></label></div>' +
    (LQ ? '' : '<div class="frow"><label class="f" for="edh1">Carimbos abrem às<input type="time" id="edh1" value="' + (e.hora_abre || '') + '"></label><label class="f" for="edh2">Fecham às<input type="time" id="edh2" value="' + (e.hora_fecha || '') + '"></label></div>' +
    '<p class="muted" style="margin:0">Vale para cada dia, no modo "Automático nas datas", pelo horário de Brasília. Em branco, vale o dia inteiro. Depois de fechar, a loja ainda tem 30 minutos para confirmar quem já leu o QR Code.</p>') +
    '<button class="btn ghost" type="button" id="edSave">' + (LQ ? 'Salvar datas' : 'Salvar datas e horários') + '</button></div>' +
    '<div class="card stack" data-sec="edicoes"><h2 style="margin-bottom:0">Nova edição</h2><p class="muted" style="margin:0">Encerra a edição atual e guarda os números dela. Clientes e lojas continuam cadastrados; carimbos, cupons e prêmios começam do zero. A nova edição começa bloqueada.</p>' +
    (TIPO ? tipoSeg('nTipo', 'circuito') : '') +
    '<label class="f" for="nn">Nome da edição<input type="text" id="nn" placeholder="Ex.: Dia das Mães 2027"></label><div class="frow"><label class="f" for="n1">Primeiro dia<input type="date" id="n1"></label><label class="f" for="n2">Último dia<input type="date" id="n2"></label></div>' +
    '<div class="err" id="nErr" role="alert"></div><button class="btn hot" type="button" id="nGo">Encerrar a atual e criar nova edição</button></div></div>' +
    (LQ ? '<div class="card stack" data-sec="regras"><h2 style="font-size:20px;margin-bottom:0">Regras da edição: ' + esc(e.nome) + '</h2><p class="muted" style="margin:0">Esta é uma edição da Liquida: não há carimbos, cupons nem sorteio. As ofertas e os ajustes ficam em Liquida.</p></div>' : regrasCardHtml(e, t)) +
    '<div class="stack opsec" data-sec="inicio" id="opSec" hidden><div><h2 style="margin-bottom:4px">Oportunidades disponíveis</h2><p class="muted" style="margin:0">O que a entidade pode aproveitar agora, a partir dos dados do Circuito.</p></div>' +
      '<div class="card naobox" data-sec="inicio" id="naBox" hidden></div>' +
      '<div class="stack" data-sec="inicio" id="modOferta" hidden></div></div>' +
    '<div class="tiles" data-sec="inicio"><div class="tile"><b>' + t.clientes + '</b><span>clientes cadastrados</span></div><div class="tile"><b>' + t.lojas_ativas + '</b><span>lojas ativas</span></div>' + (LQ ? '' : (regra(e).visita ? '<div class="tile"><b>' + t.carimbos + '</b><span>carimbos</span></div><div class="tile"><b>' + t.compras + '</b><span>compras</span></div>' : '<div class="tile"><b>' + (t.carimbos - t.compras) + '</b><span>visitas registradas</span></div><div class="tile"><b>' + t.compras + '</b><span>carimbos de compra</span></div>') + '<div class="tile"><b>' + t.cupons + '</b><span>cupons</span></div><div class="tile"><b>' + t.leituras + '</b><span>leituras aguardando</span></div>') + '</div>' +
    '<div class="card stack" data-sec="experiencias"><h2 style="margin-bottom:0">Experiências das lojas</h2>' +
      '<div class="stack" id="expBox" style="gap:12px"><p class="spin">Carregando…</p></div></div>' +
    '<div id="admSenhas" data-sec="lojas"></div><div id="admDados" data-sec="lojas"></div>' +
    '<div class="card" data-sec="lojas"><div class="headrow" style="margin-bottom:8px"><h2 style="margin-bottom:0">Lojas</h2><button class="btn sm ghost" type="button" id="czTodos">Cartazes de balcão (PDF)</button></div><p class="muted" style="margin:0 0 8px">O botão gera uma folha A4 por loja ativa, com a logo e o QR Code dela, para imprimir e pôr no balcão.</p><div class="tw rol"><table class="ljt"><thead><tr><th></th><th>Loja</th><th class="n">Visitas</th><th class="n">Compras</th><th>Vale-compras</th><th></th></tr></thead><tbody>' +
    data.lojas.slice().sort(function (a, b) { var o = { pendente: 0, ativa: 1, desativada: 2 }; return o[a.situacao] - o[b.situacao]; }).map(function (l) { return '<tr class="lj-' + l.situacao + '" title="' + sit[l.situacao][1] + ' · código ' + esc(l.codigo) + '"><td class="ljseg" data-lseg="' + l.id + '">' + lojaSegIcone('') + '</td><td>' + esc(l.nome) + (l.demo ? ' <span class="tag">exemplo</span>' : '') + (l.no_mapa ? '' : ' <span class="tag p">fora do mapa</span>') + '</td><td class="n">' + l.visitas + '</td><td class="n">' + l.compras + '</td><td><button class="link" type="button" data-vales="' + l.id + '" style="padding-left:0;white-space:nowrap">' + (l.vales ? l.vales + (l.vales === 1 ? ' item' : ' itens') + (l.vales_pend ? ' · ' + l.vales_pend + ' a aceitar' : '') : 'Nenhum') + '</button></td><td>' +
      (l.situacao === 'ativa' ? '<button class="btn sm ghost" type="button" data-loja="' + l.id + '" data-s="desativada">Desativar</button>' : '<button class="btn sm" type="button" data-loja="' + l.id + '" data-s="ativa" style="background:var(--pine)">' + (l.situacao === 'pendente' ? 'Aprovar' : 'Reativar') + '</button>') + (l.cnpj ? ' <button class="link" type="button" data-senha="' + l.id + '" data-nome="' + esc(l.nome) + '">Nova senha</button>' : '') + ajudaLoja(l) + '</td></tr>'; }).join('') + '</tbody></table></div><p class="rolinfo"></p><p class="muted ljleg"><span class="ljc pen"></span>aguardando aprovação <span class="ljc des"></span>desativada. O ícone mostra o segmento da loja.</p></div>' +
    '<div class="card" data-sec="lojas" id="asBox" hidden></div><div class="card" data-sec="lojas" id="lcBox" hidden></div>' +
    '<div class="grid2 gsec"><div class="card stack" data-sec="premios"><h2 style="margin-bottom:0">Prêmios do sorteio</h2><p class="muted" style="margin:0">' + data.premios.length + ' brindes e vale-compras cadastrados pelas lojas, ' + data.sorteios.length + (data.sorteios.length === 1 ? ' prêmio montado. ' : ' prêmios montados. ') + 'As lojas cadastram; você aceita, exclui e agrupa em prêmios.</p>' +
    (function () { var ps = data.premios.filter(function (p) { return p.situacao === 'pendente'; }); if (!ps.length) return '';
      return '<div class="wait" style="display:block"><div class="headrow" style="margin-bottom:6px"><b>' + ps.length + (ps.length === 1 ? ' item aguardando seu aceite' : ' itens aguardando seu aceite') + '</b><button class="btn sm" type="button" data-acc="0">Aceitar todos</button></div>' +
        ps.map(function (p) { return '<div class="prize"><div><b>' + oferta(p) + '</b><br><span class="muted">' + esc(p.oferecido_por || '') + '</span></div><button class="btn sm ghost" type="button" data-acc="' + p.id + '">Aceitar</button><button class="link" type="button" data-delp="' + p.id + '">Excluir</button></div>'; }).join('') + '</div>'; })() +
    (function () { var as = data.premios.filter(function (p) { return p.alteracao_em; }); if (!as.length) return '';
      return '<div class="wait" style="display:block"><div class="headrow" style="margin-bottom:6px"><b>' + as.length + (as.length === 1 ? ' loja pediu para alterar um item' : ' pedidos de alteração de itens') + '</b></div>' +
        as.map(function (p) { return '<div class="prize"><div><b>' + oferta(p) + ' → ' + oferta({ nome: p.novo_nome, valor: p.novo_valor }) + '</b><br><span class="muted">' + esc(p.oferecido_por || '') + (p.sorteio_ordem ? ' · está no ' + ord(p.sorteio_ordem) : '') + '</span></div><button class="btn sm ghost" type="button" data-altok="' + p.id + '">Aceitar alteração</button><button class="link" type="button" data-altno="' + p.id + '">Recusar</button></div>'; }).join('') + '</div>'; })() +
    (data.sem_premio ? '<div class="wait"><div><b>' + data.sem_premio + (data.sem_premio === 1 ? ' item aceito ainda fora dos prêmios.' : ' itens aceitos ainda fora dos prêmios.') + '</b><br><span class="muted">Monte um novo prêmio com eles ou inclua em um prêmio existente.</span></div></div>' : '') +
    (data.sorteios.length ? '<div>' + data.sorteios.map(function (s, i) { var w = s.ganhador; return '<div class="prize"><div><b>' + ord(s.ordem) + '</b> · ' + s.qtd + (s.qtd === 1 ? ' item' : ' itens') + '<br><span class="muted">' + s.vales.map(function (v) { return oferta(v) + ' (' + esc(v.loja || '') + ')'; }).join(' · ') + '</span>' + (w ? '<br><span class="win">Cupom nº ' + pad(w.numero) + ' · ' + esc(w.nome) + '</span>' : '') + '</div>' + (w ? (w.whatsapp ? '<a class="btn sm" style="background:var(--pine);text-decoration:none" target="_blank" rel="noopener" data-avisar="' + i + '" href="' + esc(avisoGanhador(s, e)) + '">Avisar no WhatsApp</a>' : '') + '<button class="btn sm ghost" type="button" data-doc="' + i + '">Comprovante</button><button class="link" type="button" data-ata="' + s.id + '">Ata do sorteio</button>' : '<button class="btn sm ghost" type="button" data-edits="' + s.id + '">Escolher itens</button><button class="link" type="button" data-dels="' + s.id + '">Remover</button>') + '</div>'; }).join('') + '</div>' : '<p class="muted" style="margin:0">Nenhum prêmio montado. Aceite os itens das lojas e depois monte os prêmios aqui.</p>') +
    (function () { var ac = data.premios.filter(function (p) { return p.situacao !== 'pendente'; }); if (!ac.length) return '';
      ac.sort(function (x, y) { return (x.sorteio_ordem || 999) - (y.sorteio_ordem || 999) || String(x.oferecido_por || '').localeCompare(String(y.oferecido_por || '')); });
      return '<details class="itac" id="itAc"' + (ui.itAc ? ' open' : '') + '><summary>Vales e brindes aceitos (' + ac.length + ')</summary><p class="muted" style="margin:6px 0">Excluir um item tira ele do prêmio. Se o prêmio ficar sem itens, ele sai da lista. Item de prêmio já sorteado não pode ser excluído.</p>' +
        ac.map(function (p) { return '<div class="prize"><div><b>' + oferta(p) + '</b><br><span class="muted">' + esc(p.oferecido_por || '') + ' · ' + (p.sorteio_ordem ? ord(p.sorteio_ordem) : 'fora dos prêmios') + '</span></div>' +
          (p.ganhador ? '<span class="pill g">Sorteado</span>' : '<button class="link" type="button" data-delac="' + p.id + '">Excluir</button>') + '</div>'; }).join('') + '</details>'; })() +
    '<button class="btn sm" type="button" id="montar" style="align-self:flex-start">Montar ' + ord(data.sorteios.length + 1) + '</button><p class="muted" style="margin:0">Prêmio já sorteado não muda mais.</p><button class="btn sm hot" type="button" data-ir="sorteio" style="align-self:flex-start">Ir para o sorteio</button></div>' +
    '<div class="card stack" data-sec="entidades"><h2 style="margin-bottom:0">Acessos de entidade</h2>' +
    '<div>' + data.equipe.map(function (q) { return '<div class="prize"><div><b>' + esc(q.papel === 'adm' ? 'Administrador' : q.entidade) + (q.papel === 'entidade' ? ' <span class="tag">só sorteio (modelo antigo)</span>' : '') + '</b><br><span class="muted">' + esc(q.email) + '</span></div>' + (q.eu ? '<button class="link" type="button" id="admMinhaSenha">Trocar minha senha</button><span class="tag">você</span>' : '<button class="link" type="button" data-esen="' + q.usuario + '" data-nome="' + esc(q.entidade || q.email) + '">Trocar senha</button><button class="link" type="button" data-dele="' + q.usuario + '">Remover</button>') + '</div>'; }).join('') + '</div>' +
    '<form class="stack" id="ef" style="gap:10px"><h3 style="margin:6px 0 0">Novo acesso</h3><p class="muted" style="margin:0">Cada pessoa da entidade tem o seu próprio e-mail e senha, para o histórico mostrar quem fez o quê. O acesso vale para o painel completo de ' + esc(CIDX.nome) + ' e para o sorteio.</p>' +
      '<label class="f" for="ee">E-mail de quem vai entrar<input type="email" id="ee" autocomplete="off"></label>' +
      '<label class="f" for="es">Senha (8 ou mais letras ou números)<input type="text" id="es" maxlength="72" autocomplete="off" autocapitalize="off" spellcheck="false"></label>' +
      '<p class="err" id="efErr" role="alert"></p><button class="btn sm" type="submit" style="align-self:flex-start">Criar acesso da entidade</button></form>' +
      '<p class="muted" style="margin:0">O nome da entidade vem do cadastro e sai impresso no comprovante do sorteio. Anote a senha e entregue à pessoa; ela entra em <b>' + BASE + '/entidade/</b> com o e-mail e a senha. Se o e-mail já tiver usuário, a senha digitada aqui não é usada: depois de liberar, use "Trocar senha" na lista acima.</p></div></div>' +
    '<div class="card stack" data-sec="cadastro" id="entCad"><p class="muted" style="margin:0">Carregando…</p></div>' +
    '<div class="card stack" data-sec="entidades" id="cidCard" hidden><h2 style="margin-bottom:0">Cidades</h2><div id="cidL"></div><p class="muted" style="margin:0">Cada cidade tem o seu endereço, as suas lojas, a sua edição e os seus participantes. Os acessos acima são os da cidade deste painel.</p></div>' +
    '<div class="card" data-sec="participantes"><h2>Participantes</h2><div class="tw rol"><table><thead><tr id="partCab">' + partCabHtml() + '</tr></thead><tbody id="partCorpo">' + partLinhasHtml() + '</tbody></table></div><p class="rolinfo"></p>' +
    '<p class="muted" style="margin:8px 0 0">Toque no título de uma coluna para ordenar; toque de novo para inverter.</p>' +
    '<p class="muted" style="margin:8px 0 0">O botão de lembrete aparece só para quem autorizou receber novidades no WhatsApp. Ele abre a conversa com a mensagem pronta; quem envia é você.</p></div>' +
    '<div class="grid2 gsec"><div class="card" data-sec="edicoes"><h2>Edições anteriores</h2>' + (data.anteriores.length ? '<div class="tw"><table><thead><tr><th>Edição</th><th>Datas</th><th class="n">Pessoas</th><th class="n">Carimbos</th><th class="n">Compras</th><th class="n">Cupons</th><th></th></tr></thead><tbody>' + data.anteriores.map(function (a) { return '<tr><td>' + esc(a.nome) + '</td><td>' + dm(a.d1) + ' a ' + dm(a.d2) + '</td><td class="n">' + a.pessoas + '</td><td class="n">' + a.carimbos + '</td><td class="n">' + a.compras + '</td><td class="n">' + a.cupons + '</td><td>' + (a.id == null ? '' : data.consulta && a.id === data.edicao.id ? '<span class="muted">em consulta</span>' : '<button class="link" type="button" data-ver-ed="' + a.id + '">Consultar</button>') + '</td></tr>'; }).join('') + '</tbody></table></div>' : '<p class="muted" style="margin:0">Nenhuma edição encerrada ainda. Ao criar uma nova edição, os números da atual ficam guardados aqui.</p>') + '</div>' +
    '<div class="card" data-sec="termos"><h2>Termos de uso</h2><p class="muted">Versão ' + TERMO_V + '.</p>' +
    '<div class="prize"><div><b>Cliente</b><br><span class="muted">' + data.aceites.clientes + ' aceites registrados</span></div><button class="btn sm ghost" type="button" data-term="cliente">Ver termo</button></div>' +
    '<div class="prize"><div><b>Lojista</b><br><span class="muted">' + data.aceites.lojas + ' aceites registrados</span></div><button class="btn sm ghost" type="button" data-term="loja">Ver termo</button></div></div></div>' +
    (AMB_TESTES ? '<div class="card stack" data-sec="limpeza"><h2 style="margin-bottom:0">Limpeza (só no ambiente de testes)</h2><p class="muted" style="margin:0">Esta tela não existe no site real. Use para recomeçar os testes do zero. Estas ações não podem ser desfeitas.</p><div class="btns">' +
    '<button class="btn sm ghost" type="button" id="delDemo"' + (t.demo ? '' : ' disabled') + '>Apagar dados fictícios (' + t.demo + ')</button><button class="btn sm ghost" type="button" id="zerar">Zerar carimbos, cupons e sorteios desta edição</button></div></div>' : '') + '</div>';
  $('out').onclick = sair; admSecAplica(); admDados(); admSenhas(); partLiga(); lembretesLiga(); regrasLiga(); edVistaLiga();
  var each = function (sel, fn) { Array.prototype.forEach.call(view.querySelectorAll(sel), fn); };
  each('[data-mode]', function (b) { b.onclick = function () { act(function () { return rpc('adm_modo', { p_modo: b.dataset.mode }); }, b.dataset.mode === 'fechado' ? 'Carimbos bloqueados.' : b.dataset.mode === 'aberto' ? 'Carimbos liberados.' : 'Carimbos automáticos nas datas.'); }; });
  $('edSave').onclick = function () { act(function () { return rpc('adm_datas', { p_d1: $('ed1').value || null, p_d2: $('ed2').value || null, p_abre: ($('edh1') || {}).value || null, p_fecha: ($('edh2') || {}).value || null }); }, LQ ? 'Datas salvas. A vitrine usa as mesmas datas.' : 'Datas e horários salvos.'); };
  var LQ = edLiquida(data.edicao), nTipo = 'circuito';
  each('#edTipo [data-tipo]', function (b) { b.onclick = function () { if (b.getAttribute('aria-pressed') === 'true') return; ui.liqK = null; act(function () { return rpc('adm_edicao_tipo', { p_tipo: b.dataset.tipo }); }, b.dataset.tipo === 'liquida' ? 'Edição marcada como Liquida: sem carimbos, com as datas da vitrine.' : 'Edição marcada como Circuito, com carimbos.'); }; });
  each('#nTipo [data-tipo]', function (b) { b.onclick = function () { nTipo = b.dataset.tipo; each('#nTipo [data-tipo]', function (x) { x.setAttribute('aria-pressed', String(x === b)); }); }; });
  var armed = false;
  $('nGo').onclick = function () {
    var n = $('nn').value.trim(), a = $('n1').value, b = $('n2').value;
    var err = n.length < 3 ? 'Informe o nome da nova edição.' : !a || !b ? 'Informe as duas datas.' : a > b ? 'O primeiro dia vem antes do último.' : '';
    $('nErr').textContent = err; if (err) { armed = false; return; }
    if (!armed) { armed = true; $('nGo').textContent = 'Confirmar: encerrar ' + e.nome + ' e começar ' + n; return; }
    var args = { p_nome: n, p_d1: a, p_d2: b }; if ($('nTipo')) args.p_tipo = nTipo;      /* em banco sem o script 81 o tipo não é enviado */
    ui.liqK = null; act(function () { return rpc('adm_nova_edicao', args); }, 'Edição ' + n + ' criada. ' + (args.p_tipo === 'liquida' ? 'Ela acontece na vitrine de ofertas, sem carimbos.' : 'Os carimbos começam bloqueados.'));
  };
  each('[data-loja]', function (b) { b.onclick = function () { act(function () { return rpc('adm_loja_situacao', { p_id: b.dataset.loja, p_situacao: b.dataset.s }); }, b.dataset.s === 'ativa' ? 'Loja ativa.' : 'Loja desativada.'); }; });
  each('[data-senha]', function (b) { b.onclick = function () {
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Nova senha para ' + esc(b.dataset.nome) + '</h2><p class="muted" style="margin:0">A loja entra com o CNPJ e esta senha. Quem estiver com o painel aberto precisa entrar de novo.</p>' +
      '<form class="stack" id="sf" style="gap:12px"><label class="f" for="ns">Nova senha (mínimo 6 caracteres)<input type="text" id="ns" autocomplete="off"></label><div class="err" id="sErr" role="alert"></div><button class="btn" type="submit">Salvar senha</button></form>';
    $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
    $('sf').addEventListener('submit', function (ev) { ev.preventDefault(); rpc('adm_loja_senha', { p_id: b.dataset.senha, p_senha: $('ns').value }).then(function () { closeSheet(); toast('Senha de ' + b.dataset.nome + ' alterada.', 'ok'); }).catch(function (x) { $('sErr').textContent = x.message; }); });
  }; });
  var abrirVales = function (id) {
    var l = data.lojas.filter(function (x) { return x.id === id; })[0]; if (!l) { closeSheet(); return; }
    var vs = data.premios.filter(function (p) { return p.loja === id; });
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Itens de ' + esc(l.nome) + '</h2><p class="muted" style="margin:0">Brindes e vale-compras cadastrados pela loja no painel dela.</p>' +
      (vs.length ? '<div>' + vs.map(function (p) { return '<div class="prize"><div><b>' + oferta(p) + '</b> <span class="muted">· ' + (p.situacao === 'pendente' ? 'aguardando aceite' : p.sorteio_ordem ? ord(p.sorteio_ordem) : 'aceito, fora dos prêmios') + '</span>' + (p.ganhador ? '<br><span class="win">Cupom nº ' + pad(p.numero) + ' · ' + esc(p.ganhador) + (p.entregue_em ? ' · entregue em ' + dia(p.entregue_em) : ' · a retirar') + '</span>' : '') + '</div>' + (p.ganhador ? '<span class="pill g">Sorteado</span>' : (p.situacao === 'pendente' ? '<button class="btn sm ghost" type="button" data-vacc="' + p.id + '">Aceitar</button>' : '') + '<button class="link" type="button" data-vdel="' + p.id + '">Excluir</button>') + '</div>'; }).join('') + '</div>' : '<p class="muted" style="margin:0">Esta loja ainda não cadastrou nenhum item.</p>') +
      '<div class="err" id="vErr" role="alert"></div>';
    $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
    var depois = function () { return refresh(true).then(function () { abrirVales(id); }); };
    Array.prototype.forEach.call($('sheet').querySelectorAll('[data-vdel]'), function (b) { b.onclick = function () { rpc('adm_premio_del', { p_id: +b.dataset.vdel }).then(depois).catch(function (x) { $('vErr').textContent = x.message; }); }; });
    Array.prototype.forEach.call($('sheet').querySelectorAll('[data-vacc]'), function (b) { b.onclick = function () { rpc('adm_premio_aceitar', { p_id: +b.dataset.vacc }).then(depois).catch(function (x) { $('vErr').textContent = x.message; }); }; });
  };
  each('[data-altok]', function (b) { b.onclick = function () { act(function () { return rpc('adm_premio_alteracao', { p_id: +b.dataset.altok, p_aceitar: true }); }, 'Alteração aceita.'); }; });
  each('[data-altno]', function (b) { b.onclick = function () { act(function () { return rpc('adm_premio_alteracao', { p_id: +b.dataset.altno, p_aceitar: false }); }, 'Alteração recusada. O item continua como estava.'); }; });
  each('[data-acc]', function (b) { b.onclick = function () { var id = +b.dataset.acc; act(function () { return rpc('adm_premio_aceitar', { p_id: id || null }); }, id ? 'Item aceito.' : 'Itens aceitos.'); }; });
  each('[data-vales]', function (b) { b.onclick = function () { abrirVales(b.dataset.vales); }; });
  if ($('czTodos')) $('czTodos').onclick = function () { cartazesTodos($('czTodos')); };
  var abrirMontar = function (sid) {
    var s = sid ? data.sorteios.filter(function (x) { return x.id === sid; })[0] : null; if (sid && !s) return;
    var meus = {}; (s ? s.vales : []).forEach(function (v) { meus[v.id] = 1; });
    var ops = data.premios.filter(function (p) { return meus[p.id] || (!p.sorteio_ordem && p.situacao !== 'pendente'); }).sort(function (a, b) { return String(a.oferecido_por || '').localeCompare(String(b.oferecido_por || '')) || Number(b.valor || 0) - Number(a.valor || 0); });
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>' + (s ? 'Itens do ' + ord(s.ordem) : 'Montar ' + ord(data.sorteios.length + 1)) + '</h2><p class="muted" style="margin:0">Marque os itens que entram neste prêmio. Só aparecem os aceitos que ainda estão fora dos outros prêmios.</p>' +
      (ops.length ? '<form class="stack" id="mp" style="gap:6px">' + ops.map(function (p) { return '<label class="chk" for="mv' + p.id + '"><input type="checkbox" id="mv' + p.id + '" value="' + p.id + '"' + (meus[p.id] ? ' checked' : '') + '><span><b>' + esc(p.oferecido_por || '') + '</b> · ' + oferta(p) + '</span></label>'; }).join('') +
        '<p class="muted" id="mCnt" style="margin:6px 0 0"></p><div class="err" id="mErr" role="alert"></div><button class="btn" type="submit">' + (s ? 'Salvar prêmio' : 'Montar prêmio') + '</button></form>'
        : '<p class="muted" style="margin:0">Não há itens livres. Aceite itens das lojas ou tire de outro prêmio.</p>');
    $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
    if (!ops.length) return;
    var marcados = function () { return Array.prototype.filter.call($('mp').querySelectorAll('input[type=checkbox]'), function (c) { return c.checked; }).map(function (c) { return +c.value; }); };
    var conta = function () { var n = marcados().length; $('mCnt').textContent = n + (n === 1 ? ' item marcado.' : ' itens marcados.'); };
    $('mp').addEventListener('change', conta); conta();
    $('mp').addEventListener('submit', function (ev) { ev.preventDefault(); var ids = marcados(); if (!ids.length) { $('mErr').textContent = 'Marque pelo menos um item.'; return; }
      rpc('adm_sorteio_salvar', { p_id: s ? s.id : null, p_vales: ids }).then(function () { closeSheet(); toast(s ? 'Prêmio atualizado.' : 'Prêmio montado.', 'ok'); return refresh(true); }).catch(function (x) { $('mErr').textContent = x.message; }); });
  };
  $('montar').onclick = function () { abrirMontar(null); };
  each('[data-edits]', function (b) { b.onclick = function () { abrirMontar(+b.dataset.edits); }; });
  each('[data-dels]', function (b) { b.onclick = function () { act(function () { return rpc('adm_sorteio_del', { p_id: +b.dataset.dels }); }, 'Prêmio removido. Os itens dele ficaram livres.'); }; });
  each('[data-ata]', function (b) { b.onclick = function () { abrirAta(+b.dataset.ata); }; });
  each('[data-doc]', function (b) { b.onclick = function () { var s = data.sorteios[+b.dataset.doc]; abrirDoc({ edicao: e.nome, nome: s.ganhador.nome, whatsapp: s.ganhador.whatsapp, numero: s.ganhador.numero, ordem: s.ordem, sorteado_em: s.sorteado_em, vales: s.vales, compras: s.ganhador.compras }); }; });
  if ($('itAc')) $('itAc').addEventListener('toggle', function () { ui.itAc = $('itAc').open; });
  each('[data-delac]', function (b) { b.onclick = function () {
    if (b.dataset.certo !== '1') { b.dataset.certo = '1'; b.textContent = 'Excluir mesmo? Toque de novo'; return; }
    act(function () { return rpc('adm_premio_del', { p_id: +b.dataset.delac }); }, 'Item excluído.'); }; });
  each('[data-delp]', function (b) { b.onclick = function () { act(function () { return rpc('adm_premio_del', { p_id: +b.dataset.delp }); }, 'Item excluído.'); }; });
  if ($('admMinhaSenha')) $('admMinhaSenha').onclick = abrirSenhaStaff;
  each('[data-esen]', function (b) { b.onclick = function () {
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Trocar senha</h2><p class="muted" style="margin:0">Acesso de ' + esc(b.dataset.nome) + '. A senha antiga deixa de valer; entregue a nova direto à pessoa.</p><form class="stack" id="esf" style="gap:12px" novalidate>' +
      '<label class="f" for="es1">Senha nova (8 ou mais caracteres)<input type="text" id="es1" maxlength="72" autocomplete="off" autocapitalize="off" spellcheck="false"></label><p class="err" id="esErr" role="alert"></p><button class="btn" type="submit">Salvar senha</button></form>';
    $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
    $('esf').onsubmit = function (e) { e.preventDefault(); var v = $('es1').value, bt = this.querySelector('button[type=submit]');
      if (v.length < 8) { $('esErr').textContent = 'A senha precisa ter 8 ou mais caracteres.'; return; }
      bt.disabled = true; rpc('adm_entidade_senha', { p_usuario: b.dataset.esen, p_senha: v }).then(function () { closeSheet(); toast('Senha trocada. Entregue a nova à entidade.', 'ok'); }).catch(function (x) { bt.disabled = false; $('esErr').textContent = x.message; }); };
  }; });
  $('ef').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var email = $('ee').value.trim().toLowerCase(), zc = ui.entCad && ui.entCad.entidade, ent = zc ? zc.nome_fantasia : '', senha = $('es').value, erro = function (m) { $('efErr').textContent = m; }, b = this.querySelector('button[type=submit]');
    erro('');
    if (ent.length < 2) return erro('Cadastre antes a entidade desta cidade, em Configuração > Cadastro da entidade.');
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return erro('Informe um e-mail válido.');
    if (senha && senha.length < 8) return erro('A senha precisa ter 8 ou mais letras ou números.');
    var org = true;   /* todo acesso novo é da entidade organizadora: painel completo da cidade */
    var liberar = function (msg) { return act(function () { return org ? rpc('adm_organizador_add', { p_email: email, p_cidade: CID, p_entidade: ent }) : rpc('adm_equipe_add', { p_email: email, p_entidade: ent }); }, msg + ' A pessoa entra em ' + BASE + '/entidade/.'); };
    if (!senha) return liberar('Acesso liberado.');
    b.disabled = true;
    criarUsuario(email, senha).then(function (r) {
      b.disabled = false;
      if (r.erro) return erro(r.erro);
      if (r.jaExiste) return liberar('Atenção: este e-mail já tinha usuário, então a senha digitada NÃO foi gravada. O acesso foi liberado; use "Trocar senha" na lista para definir a senha.');
      return liberar(r.confirmar ? 'Acesso criado, mas o Supabase está exigindo confirmação por e-mail: a pessoa precisa clicar no link que recebeu antes de entrar.' : 'Acesso criado. Entregue o e-mail e a senha à entidade.');
    });
  });
  cidadesLiga(); entCadLiga(); modOfertaPinta();
  each('[data-dele]', function (b) { b.onclick = function () { act(function () { return rpc('adm_equipe_del', { p_usuario: b.dataset.dele }); }, 'Acesso removido.'); }; });
  each('[data-term]', function (b) { b.onclick = function () { showTerm(b.dataset.term); }; });
  var duas = function (btn, texto, fn, ok) { var on = false; btn.onclick = function () { if (!on) { on = true; btn.textContent = texto; return; } act(fn, ok); }; };
  if ($('delDemo')) duas($('delDemo'), 'Confirmar: apagar lojas, clientes e prêmios fictícios', function () { return rpc('adm_apagar_demo'); }, 'Dados fictícios apagados.');
  if (!ui.expPendEm || Date.now() - ui.expPendEm > 60000) { ui.expPendEm = Date.now();
    rpc('adm_experiencias').then(function (l) { ui.expL = l; var n = l.filter(function (x) { return !x.ok; }).length; if (n !== (ui.expPend || 0)) { ui.expPend = n; admNav(); } if ((ui.admSec || 'inicio') === 'experiencias') abrirExperiencias(true); }).catch(function () {}); }
  if ((ui.admSec || 'inicio') === 'experiencias') abrirExperiencias(true);
  limitarLinhas(12);
  if ($('zerar')) duas($('zerar'), 'Confirmar: apagar todos os carimbos desta edição', function () { return rpc('adm_zerar_edicao'); }, 'Edição zerada.');
  ligaAdmAbas();
}


/* ---------- administração: abas e relatórios ---------- */
var SIT_LOJA = { pendente: 'Aguardando aprovação', ativa: 'Ativa', desativada: 'Desativada' };
var REL_TITULO = { crm: 'CRM de participantes', carimbos: 'Carimbos', lojas: 'Lojas', cupons: 'Cupons e ganhadores', itens: 'Brindes e vale-compras' };
var REL_SERVIDOR = { crm: true, carimbos: true };
var REL_IDS = { rBusca: 'busca', rSeg: 'seg', rMin: 'min', rLoja: 'loja', rTipo: 'tipo', rDe: 'de', rAte: 'ate', rSit: 'sit', rMapa: 'mapa' };
var REL_MAX_TELA = 300;

/* ---------- menu lateral da administração ---------- */
var ADM_ICO = { plataforma: '<rect x="3" y="3" width="7" height="7" rx="1.500"/><rect x="14" y="3" width="7" height="7" rx="1.500"/><rect x="3" y="14" width="7" height="7" rx="1.500"/><rect x="14" y="14" width="7" height="7" rx="1.500"/>', inicio: '<path d="M3 11l9-8 9 8v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z"/>', lojas: '<path d="M3 9l1.5-5h15L21 9M4 9v11h16V9M3 9h18M9 20v-6h6v6"/>', recados: '<path d="M4 5h16v11H9l-5 4z"/>', alertas: '<path d="M12 3l10 17H2zM12 10v5M12 17.5v.5"/>',
  premios: '<path d="M4 9h16v11H4zM2 6h20v3H2zM12 6v14M12 6c-2-4-7-3-5 0M12 6c2-4 7-3 5 0"/>', sorteio: '<circle cx="12" cy="12" r="9"/><path d="M12 3v18M3 12h18M5.600 5.600l12.800 12.800M18.400 5.600L5.600 18.400"/>', experiencias: '<path d="M12 3l2.6 5.6 6 .8-4.4 4.2 1.1 6L12 16.8 6.7 19.6l1.1-6L3.4 9.4l6-.8z"/>', participantes: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c.5-4 3-6 6.5-6s6 2 6.5 6M16 5a3.500 3.500 0 0 1 0 7M18 14c2 .6 3.300 2.500 3.600 6"/>',
  relatorios: '<path d="M5 3h10l4 4v14H5zM9 13h6M9 17h6M9 9h3"/>', resultados: '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>', config: '<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2"/>', liquida: '<path d="M3 12l9-9h8v8l-9 9zM16 8v.01"/>', testes: '<path d="M9 3h6M10 3v6l-5 10a1.500 1.500 0 0 0 1.400 2h11.200a1.500 1.500 0 0 0 1.400-2L14 9V3"/>' };
var ADM_TIT = { sorteiolojas: 'Sorteio das lojas', indicadores: 'Indicadores', comparativo: 'Comparativo', comparageral: 'Comparativo geral', plataforma: 'Visão geral', inicio: 'Início', lojas: 'Lojas', recados: 'Recados', alertas: 'Alertas', premios: 'Prêmios', sorteio: 'Sorteio', experiencias: 'Experiências', participantes: 'Participantes', relatorios: 'Relatórios', resultados: 'Resultados', datas: 'Datas e horários', regras: 'Regras da edição', entidades: 'Acessos e cidades', termos: 'Termos de uso', edicoes: 'Edições', cadastro: 'Cadastro da entidade', limpeza: 'Limpeza', historico: 'Histórico', liquida: 'Liquida', testes: 'Testes' };
var ADM_ABA = { sorteiolojas: 1, recados: 1, alertas: 1, relatorios: 1, resultados: 1, indicadores: 1, comparativo: 1, comparageral: 1, historico: 1, sorteio: 1, plataforma: 1, liquida: 1, testes: 1 };   /* o resto são seções da tela "painel" */
/* A limpeza (zerar a edição, apagar dados fictícios) existe só no ambiente de testes: no site real ela não aparece e o banco recusa (script 63). */
var AMB_TESTES = cfg.ambiente === 'testes';
var ADM_CFG = ['datas', 'regras', 'cadastro', 'entidades', 'termos', 'edicoes'].concat(AMB_TESTES ? ['limpeza'] : []).concat(['historico']);
/* Módulos contratados pela cidade do painel (script 65). Sem o script, a lista vem vazia e nada muda. A plataforma enxerga todos os módulos. */
var MODS = null, MODS_PED = false;
function modCarrega() {
  if (MODS || MODS_PED || !session) return; MODS_PED = true;
  rpc('adm_modulos').then(function (m) { MODS = m || { modulos: [] }; MODS_PED = false; if (MODE === 'adm' && data) { admNav(); modOfertaPinta(); liqCardPinta(); } }, function () { MODS = { modulos: [] }; MODS_PED = false; });
}
function modTem(id) { return !!MODS && (MODS.modulos || []).some(function (m) { return m.id === id && (m.valendo || ehPlataforma()); }); }
/* Oferta de módulos na tela inicial da entidade (script 67): aparece para a cidade que ainda não contratou, ou cujo módulo venceu.
   Só a entidade vê; a plataforma não. "Agora não" esconde até o fim da visita. */
function modOfertaPinta() {
  var box = $('modOferta'); if (!box) return;
  var some = function () { box.hidden = true; box.innerHTML = ''; opSecPinta(); };
  if (ehPlataforma() || !MODS || ED_VISTA || CIDX.demo) return some();
  var fora = {}; try { fora = JSON.parse(sessionStorage.getItem('cc-mod-depois' + BASE) || '{}'); } catch (e) {}
  var L = (MODS.modulos || []).filter(function (m) { return !m.valendo && m.chamada && !fora[m.id]; });
  if (!L.length) return some();
  box.innerHTML = L.map(function (m) {
    var venc = m.contratado && m.ate, msg = 'Olá! Sou da entidade organizadora do Circuito do Comércio em ' + CIDX.nome + ' e quero ' + (venc ? 'renovar' : 'saber mais sobre') + ' o módulo ' + m.nome + '.';
    return '<div class="card stack modof"><p class="eyebrow" style="margin:0">' + (venc ? 'Módulo vencido' : 'Novo para a sua cidade') + '</p><h2 style="margin:0">' + esc(m.nome) + ': ' + esc(m.chamada) + '</h2>' +
      (venc ? '<p class="muted" style="margin:0">O módulo de ' + esc(CIDX.nome) + ' venceu em ' + entData(m.ate) + '. Renove para reabrir a vitrine e o painel, com tudo o que já estava cadastrado.</p>' : '') +
      '<ul class="modben">' + (m.beneficios || []).map(function (b) { return '<li>' + esc(b) + '</li>'; }).join('') + '</ul>' +
      (m.interesse_em ? '<p class="muted" style="margin:0">Você pediu informações em ' + entData(String(m.interesse_em).slice(0, 10)) + '. A administração do Circuito vai falar com você.</p>' : '') +
      '<div class="btns"><a class="btn sm hot" style="text-decoration:none" target="_blank" rel="noopener" data-modquero="' + esc(m.id) + '" href="https://wa.me/' + FAQ_ZAP + '?text=' + encodeURIComponent(msg) + '">' + (venc ? 'Quero renovar' : m.interesse_em ? 'Falar no WhatsApp' : 'Quero saber mais') + '</a>' +
      '<button class="btn sm ghost" type="button" data-moddepois="' + esc(m.id) + '">Agora não</button></div></div>';
  }).join('');
  box.hidden = false; opSecPinta();
  [].forEach.call(box.querySelectorAll('[data-modquero]'), function (a) { a.addEventListener('click', function () {      /* o link abre o WhatsApp; aqui só fica o registro do interesse */
    var id = a.getAttribute('data-modquero'); rpc('adm_modulo_interesse', { p_modulo: id }).then(function () { MODS = null; modCarrega(); }, function () {});
  }); });
  [].forEach.call(box.querySelectorAll('[data-moddepois]'), function (b) { b.onclick = function () {
    fora[b.getAttribute('data-moddepois')] = 1; try { sessionStorage.setItem('cc-mod-depois' + BASE, JSON.stringify(fora)); } catch (e) {} modOfertaPinta();
  }; });
}
function ehPlataforma() { return !data || !data.eu || data.eu.papel === 'adm'; }   /* a entidade organiza a sua cidade; só a plataforma cadastra entidades, mexe nos acessos e zera edições */
/* Menu enxuto: cada item do menu junta telas vizinhas, que viram abas no alto da tela.
   Nada saiu do painel: só mudou o caminho. A Configuração mostra as seções em três blocos (Edição, Entidade, Histórico). */
var ADM_GRUPOS = [['inicio', 'Início', ['inicio', 'alertas']], ['lojas', 'Lojas', ['lojas', 'recados', 'experiencias']], ['participantes', 'Participantes', ['participantes']],
  ['premios', 'Prêmios e sorteio', ['premios', 'sorteio', 'sorteiolojas']], ['resultados', 'Resultados', ['indicadores', 'comparativo', 'resultados', 'relatorios']]];
var ADM_BLOCOS = [['datas', 'Edição', ['datas', 'regras', 'edicoes']], ['cadastro', 'Entidade', ['cadastro', 'entidades', 'termos', 'limpeza']], ['historico', 'Histórico', ['historico']]];
function admGrupo(k) { return ADM_GRUPOS.filter(function (g) { return g[2].indexOf(k) >= 0; })[0] || null; }
function admBloco(k) { return ADM_BLOCOS.filter(function (g) { return g[2].indexOf(k) >= 0; })[0] || null; }
function admBlocoSecs(b) { var p = admCfgItens(); return b[2].filter(function (k) { return p.indexOf(k) >= 0; }); }   /* só o que este acesso pode ver */
function admTitulo(k) { var g = admGrupo(k); return k === 'comparageral' ? ADM_TIT.plataforma : g ? g[1] : admBloco(k) ? 'Configuração' : ADM_TIT[k]; }
function admSubHtml() {
  if (admOnde() === 'liquida') return liqSubHtml();      /* a tela da Liquida tem as suas duas partes */
  if (ADM_EXTRAS) return '';
  var onde = admOnde(), g = admGrupo(onde), b = admBloco(onde), P = admPend();
  var aba = function (k, rot, on, n) { return '<button type="button" data-ir="' + k + '"' + (on ? ' aria-current="page"' : '') + '>' + rot + (n ? ' <i class="amn">' + n + '</i>' : '') + '</button>'; };
  if ((onde === 'plataforma' || onde === 'comparageral') && ehPlataforma()) return aba('plataforma', 'Cidades e entidades', onde === 'plataforma', 0) + aba('comparageral', ADM_TIT.comparageral, onde === 'comparageral', 0);
  var secs = g ? g[2].filter(function (k) { return k !== 'alertas' || ehPlataforma(); }) : [];      /* Alertas é só da plataforma: para a entidade, os freios automáticos cuidam disso */
  if (secs.length > 1) return secs.map(function (k) { return aba(k, ADM_TIT[k], k === onde, P[k]); }).join('');
  if (b) return ADM_BLOCOS.filter(function (x) { return admBlocoSecs(x).length; }).map(function (x) { return aba(admBlocoSecs(x)[0], x[1], x === b, 0); }).join('');
  return '';
}
function admSubPinta() {
  var el = $('admSub'); if (!el) return;
  el.innerHTML = admSubHtml(); el.hidden = !el.innerHTML;
  Array.prototype.forEach.call(el.querySelectorAll('[data-ir]'), function (x) { x.onclick = function () { admIr(x.dataset.ir); }; });
}
/* Segmento e associação das lojas (script 71 do banco). Só a organização marca quem é associada. Em banco sem o script, o cartão não aparece. */
function admClassePinta(forcar) {
  var box = $('lcBox'); if (!box || ED_VISTA) return;
  if (ui.lcl === undefined || forcar) {
    if (!forcar && ui.lclEm && Date.now() - ui.lclEm < 60000) return;
    ui.lclEm = Date.now();
    rpc('adm_lojas_classe').then(function (g) { ui.lcl = g; admClassePinta(); }).catch(function () { ui.lcl = null; });
    return;
  }
  var g = ui.lcl; if (!g) return;
  admLojaSegPinta();
  var ativas = g.lojas.filter(function (l) { return l.situacao === 'ativa'; });
  var resumo = function () { return '<b>' + ativas.filter(function (x) { return x.associada; }).length + '</b> de ' + ativas.length + ' lojas ativas marcadas como associadas · <b>' + ativas.filter(function (x) { return !x.segmento; }).length + '</b> sem segmento'; };
  box.hidden = false;
  box.innerHTML = '<h2 style="margin-bottom:4px">Segmento e associação</h2>' +
    '<p class="muted" style="margin:0 0 10px">A loja informa o segmento no painel dela, e você pode corrigir aqui. A marcação de associada é sua: a loja não pode alterá-la. Com isso, os Resultados passam a comparar segmentos e associadas.</p>' +
    '<p style="margin:0 0 10px" id="lcRes">' + resumo() + '</p>' +
    '<div class="tw rol"><table><thead><tr><th>Loja</th><th>Segmento</th><th>Associada</th></tr></thead><tbody>' +
    ativas.map(function (l, i) { return '<tr><td>' + esc(l.nome) + '</td><td><select data-lcs="' + i + '" aria-label="Segmento de ' + esc(l.nome) + '"><option value="">Sem segmento</option>' +
      g.segmentos.map(function (x) { return '<option' + (x === l.segmento ? ' selected' : '') + '>' + esc(x) + '</option>'; }).join('') + '</select></td>' +
      '<td><label class="chk" style="margin:0"><input type="checkbox" data-lca="' + i + '"' + (l.associada ? ' checked' : '') + ' aria-label="' + esc(l.nome) + ' é associada"><span>Associada</span></label></td></tr>'; }).join('') +
    '</tbody></table></div><p class="rolinfo muted" style="margin:6px 0 0"></p>';
  var salva = function (i) {
    var l = ativas[i], seg = box.querySelector('[data-lcs="' + i + '"]').value, a = box.querySelector('[data-lca="' + i + '"]').checked;
    rpc('adm_loja_classificar', { p_loja: l.id, p_segmento: seg || null, p_associada: a }).then(function () {
      l.segmento = seg || null; l.associada = a; ui.resSeg = null; ui.na = undefined; ui.naEm = 0; $('lcRes').innerHTML = resumo(); toast('Salvo: ' + l.nome + '.', 'ok');
    }).catch(function (x) { toast(x.message, 'bad'); admClassePinta(true); });
  };
  Array.prototype.forEach.call(box.querySelectorAll('[data-lcs]'), function (el) { el.onchange = function () { salva(+el.dataset.lcs); }; });
  Array.prototype.forEach.call(box.querySelectorAll('[data-lca]'), function (el) { el.onchange = function () { salva(+el.dataset.lca); }; });
  limitarLinhas(12);
}
/* Convite de associação e selo (script 72): liga e desliga, texto do convite e pedidos das lojas. Em banco sem o script, o cartão não aparece. */
function admAssocPinta(forcar) {
  var box = $('asBox'); if (!box || ED_VISTA) return;
  if (ui.ass === undefined || forcar) {
    if (!forcar && ui.assEm && Date.now() - ui.assEm < 60000) return;
    ui.assEm = Date.now();
    rpc('adm_associacao').then(function (g) { ui.ass = g; admAssocPinta(); }).catch(function () { ui.ass = null; });
    return;
  }
  var g = ui.ass; if (!g) return;
  var res = function (r) { return r && r.clientes ? r.clientes + (r.clientes === 1 ? ' cliente' : ' clientes') + (r.edicao ? ' no ' + esc(r.edicao) : '') : 'sem carimbos ainda'; };
  box.hidden = false;
  box.innerHTML = '<h2 style="margin-bottom:4px">Convite para associação' + (g.pedidos.length ? ' <span class="pill o">' + g.pedidos.length + '</span>' : '') + '</h2>' +
    '<p class="muted" style="margin:0 0 10px">Com o convite ligado, cada loja que ainda não é associada vê no painel dela o texto abaixo, o número de clientes que recebeu e o botão "Quero me associar". O pedido chega aqui, com o contato da loja.</p>' +
    (g.pedidos.length ? '<h3 style="font-size:16px;margin:4px 0 8px">Pedidos para atender</h3>' + g.pedidos.map(function (p) {
        return '<div class="pend"><div class="who"><b>' + esc(p.loja) + '</b><span class="muted">' + [p.segmento ? esc(p.segmento) : '', p.responsavel ? esc(p.responsavel) : '', p.contato ? contatoLink(p.contato) : '', p.email ? esc(p.email) : ''].filter(Boolean).join(' · ') + '</span>' +
          '<span class="muted">Recebeu ' + res(p.resultado) + ' · pedido em ' + dia(p.em) + '</span></div>' +
          '<button class="btn sm" type="button" data-asok="' + p.id + '">Associou</button><button class="btn sm ghost" type="button" data-asno="' + p.id + '">Descartar</button></div>'; }).join('')
      : '<p class="muted" style="margin:0 0 10px">Nenhum pedido aguardando.</p>') +
    '<form class="stack" id="asF" style="gap:10px;margin-top:10px" novalidate>' +
      '<label class="f" for="asTx">Texto do convite (a loja vai ler)<textarea id="asTx" rows="4" maxlength="600" placeholder="Ex.: A entidade representa o comércio da cidade e organiza o Circuito. Associadas têm participação garantida nas próximas edições.">' + esc(g.convite || '') + '</textarea></label>' +
      '<label class="chk" for="asCv"><input type="checkbox" id="asCv"' + (g.convite_ativo ? ' checked' : '') + '><span><b>Mostrar o convite</b> às lojas não associadas</span></label>' +
      '<label class="chk" for="asSl"><input type="checkbox" id="asSl"' + (g.selo_ativo ? ' checked' : '') + '><span><b>Mostrar o selo "Associada"</b> ao cliente, na lista de lojas participantes</span></label>' +
      '<div class="err" id="asErr" role="alert"></div><button class="btn" type="submit">Salvar</button></form>';
  $('asF').addEventListener('submit', function (e) { e.preventDefault(); $('asErr').textContent = '';
    rpc('adm_associacao_config', { p_convite_ativo: $('asCv').checked, p_selo_ativo: $('asSl').checked, p_convite: $('asTx').value }).then(function () { toast('Convite e selo salvos.', 'ok'); admAssocPinta(true); })
      .catch(function (x) { $('asErr').textContent = x.message; }); });
  var resolve = function (id, sit) { rpc('adm_associacao_resolver', { p_pedido: id, p_situacao: sit }).then(function () {
      toast(sit === 'associou' ? 'Loja marcada como associada.' : 'Pedido descartado.', 'ok'); ui.lcl = undefined; ui.lclEm = 0; ui.na = undefined; ui.naEm = 0; admAssocPinta(true); admClassePinta(true); })
    .catch(function (x) { toast(x.message, 'bad'); }); };
  Array.prototype.forEach.call(box.querySelectorAll('[data-asok]'), function (b) { b.onclick = function () { resolve(+b.dataset.asok, 'associou'); }; });
  Array.prototype.forEach.call(box.querySelectorAll('[data-asno]'), function (b) { b.onclick = function () { resolve(+b.dataset.asno, 'descartado'); }; });
}
/* Tela inicial: lojas que ainda não são associadas, das que mais trouxeram clientes para as demais (script 73). Em banco sem o script, não aparece. */
/* "Oportunidades disponíveis" no Início: só aparece quando há pelo menos uma oportunidade dentro */
function opSecPinta() { var s = $('opSec'); if (s) s.hidden = !['naBox', 'modOferta'].some(function (i) { var e = $(i); return e && !e.hidden; }); }
function admNaPinta(forcar) {
  var box = $('naBox'); if (!box || ED_VISTA) return;
  if (ui.na === undefined || forcar) {
    if (!forcar && ui.naEm && Date.now() - ui.naEm < 60000) return;
    ui.naEm = Date.now();
    rpc('adm_nao_associadas').then(function (g) { ui.na = g; admNaPinta(); }).catch(function () { ui.na = null; });
    return;
  }
  var g = ui.na; if (!g || !g.ativas) { box.hidden = true; opSecPinta(); return; }
  var ls = g.lojas, com = ls.filter(function (l) { return l.clientes > 0; });
  var zap = function (l) {
    var d = digits(l.contato || ''); if (d.length > 11 && d.indexOf('55') === 0) d = d.slice(2);
    if (!(d.length === 11 && d.charAt(2) === '9')) return '';
    var msg = 'Olá! Aqui é da organização do Circuito do Comércio' + (g.entidade === 'a entidade' ? '' : ' (' + g.entidade + ')') + '. ' +
      (l.clientes ? 'A ' + l.nome + ' recebeu ' + l.clientes + (l.clientes === 1 ? ' cliente' : ' clientes') + ' no Circuito' + (l.edicao ? ' ' + l.edicao : '') + '. ' : '') +
      'Queremos convidar a sua loja para se associar. Podemos conversar?';
    return '<a class="btn sm ghost" href="https://wa.me/55' + d + '?text=' + encodeURIComponent(msg) + '" target="_blank" rel="noopener">Convidar pelo WhatsApp</a>';
  };
  var mostra = (com.length ? com : ls).slice(0, 6);
  box.hidden = false; opSecPinta();
  box.innerHTML = '<div class="headrow" style="margin-bottom:6px"><h2 style="margin-bottom:0">Lojas ainda não associadas</h2><span class="pill o">' + ls.length + '</span></div>' +
    (!g.associadas ? '<p class="ofseguro" style="margin:0 0 10px"><span><b>Nenhuma loja está marcada como associada.</b> Marque as associadas em Lojas, em "Segmento e associação", para esta lista ficar certa.</span></p>' : '') +
    '<p style="margin:0 0 10px"><b>' + ls.length + ' de ' + g.ativas + '</b> lojas participantes ainda não são associadas' + (g.entidade === 'a entidade' ? '' : ' (' + esc(g.entidade) + ')') + '.' +
      (com.length ? ' <b>' + com.length + '</b> delas trouxeram clientes no Circuito: são as melhores candidatas a um convite.' : '') + '</p>' +
    (g.pedidos ? '<p class="ok" style="margin:0 0 10px"><b>' + g.pedidos + (g.pedidos === 1 ? ' loja pediu' : ' lojas pediram') + ' para se associar.</b> <button class="link" type="button" data-naver>Atender agora</button></p>' : '') +
    (mostra.length ? mostra.map(function (l) {
      return '<div class="pend"><div class="who"><b>' + esc(l.nome) + '</b><span class="muted">' + [l.segmento ? esc(l.segmento) : '', l.clientes ? l.clientes + (l.clientes === 1 ? ' cliente' : ' clientes') + (l.edicao ? ' no ' + esc(l.edicao) : '') : 'sem clientes registrados'].filter(Boolean).join(' · ') + '</span>' +
        (l.pedido === 'pedido' ? '<span class="tag a" style="align-self:flex-start">Pediu para se associar</span>' : '') + '</div>' + zap(l) + '</div>'; }).join('') : '') +
    '<div class="btns" style="margin-top:10px"><button class="btn sm" type="button" data-naver>Ver todas e marcar associadas</button></div>' +
    (!g.convite_ativo ? '<p class="muted" style="margin:8px 0 0">Dica: em Lojas, ligue o "Convite para associação" para cada loja não associada ver o convite no painel dela.</p>' : '');
  Array.prototype.forEach.call(box.querySelectorAll('[data-naver]'), function (b) { b.onclick = function () { admIr('lojas'); var x = $('asBox'); if (x && x.scrollIntoView) setTimeout(function () { try { x.scrollIntoView({ block: 'start' }); } catch (e) {} }, 300); }; });
}
/* Resultados por segmento e por associação. Usa a edição em consulta, quando houver. */
function resSegPinta() {
  var raiz = view.querySelector('.stack'); if (!raiz || ui.admAba !== 'resultados') return;
  var box = $('segBox'); if (!box) { box = document.createElement('div'); box.id = 'segBox'; box.className = 'stack'; raiz.appendChild(box); }
  var k = ED_VISTA ? String(ED_VISTA) : 'atual';
  if (!ui.resSeg || ui.resSeg.k !== k) {
    if (ui.resSegPed === k) return;
    ui.resSegPed = k;
    rpc0('adm_segmentos', { p_edicao: ED_VISTA ? +ED_VISTA : null }).then(function (d) { ui.resSegPed = null; ui.resSeg = { k: k, d: d }; resSegPinta(); }).catch(function () { ui.resSegPed = null; ui.resSeg = { k: k, d: null }; });
    return;
  }
  var d = ui.resSeg.d; if (!d) { box.innerHTML = ''; return; }
  var linha = function (rot, x) { return '<tr><td>' + rot + '</td><td class="n">' + x.lojas + '</td><td class="n">' + x.lojas_com_carimbo + '</td><td class="n">' + x.visitas + '</td><td class="n">' + x.compras + '</td><td class="n">' + x.clientes + '</td></tr>'; };
  var cab = '<thead><tr><th></th><th class="n">Lojas</th><th class="n">Carimbaram</th><th class="n">Visitas</th><th class="n">Compras</th><th class="n">Clientes</th></tr></thead>';
  var a = d.por_associacao.filter(function (x) { return x.associada; })[0], n = d.por_associacao.filter(function (x) { return !x.associada; })[0];
  var media = function (x) { return x && x.lojas ? (x.clientes / x.lojas).toFixed(1).replace('.', ',') : '0'; };
  box.innerHTML =
    '<div class="card"><h2>Movimento por segmento</h2><p class="muted">Quantas lojas de cada segmento participaram, quantas carimbaram e quanto movimento tiveram.</p>' +
      (d.sem_segmento ? '<p class="ofseguro" style="margin:0 0 10px"><span><b>' + d.sem_segmento + (d.sem_segmento === 1 ? ' loja ainda está' : ' lojas ainda estão') + ' sem segmento.</b> Classifique em Lojas para completar este quadro.</span></p>' : '') +
      '<div class="tw"><table>' + cab + '<tbody>' + d.por_segmento.map(function (x) { return linha(x.segmento ? esc(x.segmento) : '<span class="muted">Sem segmento</span>', x); }).join('') + '</tbody></table></div></div>' +
    '<div class="card"><h2>Associadas e não associadas</h2>' +
      (d.associadas ? ((a && a.clientes) || (n && n.clientes) ? '<p class="muted">Em média, cada loja associada recebeu <b>' + media(a) + '</b> clientes, e cada não associada, <b>' + media(n) + '</b>. É uma média: varia bastante de loja para loja.</p>' : '<p class="muted">Ainda não há carimbos nesta edição para comparar.</p>') +
          '<div class="tw"><table>' + cab + '<tbody>' + (a ? linha('Associadas', a) : '') + (n ? linha('Não associadas', n) : '') + '</tbody></table></div>'
        : '<p class="muted" style="margin:0">Nenhuma loja está marcada como associada. Marque em Lojas para ver esta comparação.</p>') + '</div>';
}
/* ---------- Indicadores: os números da edição lidos em linguagem simples, cada um com uma ação sugerida ----------
   Tudo é calculado aqui, a partir do que Resultados já recebe (e dos segmentos, quando o banco tem o script 71).
   As leituras são regras fixas sobre os dados: pontos de partida para a entidade decidir, não conclusões. */
function indNum(n, casas) { return (+n || 0).toFixed(casas || 0).replace('.', ','); }
function indLeituras(R, S) {
  var F = R.funil, T = R.totais, out = [], L = R.lojas || [];
  var oper = L.filter(function (l) { return l.clientes > 0; }), paradas = T.lojas_ativas - T.lojas_com_carimbo;
  var media = function (arr) { return arr.length ? arr.reduce(function (t, l) { return t + l.clientes; }, 0) / arr.length : 0; };
  var add = function (tom, titulo, dado, acao) { out.push({ tom: tom, titulo: titulo, dado: dado, acao: acao }); };
  /* 1. engajamento das lojas */
  if (T.lojas_ativas) {
    var pct = Math.round(T.lojas_com_carimbo / T.lojas_ativas * 100);
    if (paradas > 0) add(pct < 60 ? 'at' : 'ok', 'Lojas que entraram no jogo', T.lojas_com_carimbo + ' de ' + T.lojas_ativas + ' lojas inscritas registraram carimbos (' + pct + '%). ' + paradas + (paradas === 1 ? ' não registrou nenhum.' : ' não registraram nenhum.'),
      'Fale com as lojas sem carimbo antes da próxima edição: quem não oferece o passaporte no balcão não aparece para o cliente. A lista está em Resultados, em "Lojas inscritas sem carimbos".');
    else add('ok', 'Lojas que entraram no jogo', 'Todas as ' + T.lojas_ativas + ' lojas inscritas registraram carimbos.', 'Use este número na divulgação da próxima edição: adesão total é um argumento forte para novas lojas e patrocinadores.');
  }
  /* 2. concentração do movimento */
  if (oper.length >= 4) {
    var tot = oper.reduce(function (t, l) { return t + l.clientes; }, 0), ac = 0, n = 0, ord = oper.slice().sort(function (a, b) { return b.clientes - a.clientes; });
    while (n < ord.length && ac < tot / 2) { ac += ord[n].clientes; n++; }
    if (n <= Math.ceil(oper.length / 3)) add('at', 'Movimento concentrado', n + (n === 1 ? ' loja respondeu' : ' lojas responderam') + ' por metade do movimento, entre ' + oper.length + ' que carimbaram.',
      'Descubra o que essas lojas fizeram (divulgação, brinde, equipe treinada) e leve como exemplo às demais numa reunião curta antes da próxima edição.');
  }
  /* 3. brinde, vale e experiência */
  [['tem_item', 'brinde ou vale-compra', 'Brindes e vales atraem cliente'], ['tem_exp', 'experiência', 'Experiências atraem cliente']].forEach(function (c) {
    var com = oper.filter(function (l) { return l[c[0]]; }), sem = oper.filter(function (l) { return !l[c[0]]; });
    if (com.length >= 2 && sem.length >= 2 && media(com) > media(sem) * 1.15)
      add('ok', c[2], 'Lojas com ' + c[1] + ' receberam em média ' + indNum(media(com), 1) + ' clientes; as sem, ' + indNum(media(sem), 1) + '. É uma média: varia de loja para loja.',
        'Incentive todas as lojas a oferecer ' + c[1] + ' na próxima edição. ' + sem.length + ' das que carimbaram ainda não ofereceram.');
  });
  /* 4. dia e hora de pico */
  if ((R.horas || []).length) {
    var pico = R.horas.slice().sort(function (a, b) { return (b.visitas + b.compras) - (a.visitas + a.compras); })[0], totH = R.horas.reduce(function (t, h) { return t + h.visitas + h.compras; }, 0);
    var dias = (R.dias || []).slice().sort(function (a, b) { return (b.visitas + b.compras) - (a.visitas + a.compras); });
    add('info', 'Quando o cliente circula', 'O horário mais movimentado foi ' + dataBr(pico.dia) + ', das ' + pico.hora + 'h às ' + (pico.hora + 1) + 'h, com ' + (pico.visitas + pico.compras) + ' de ' + totH + ' carimbos.' +
      (dias.length > 1 ? ' O dia mais forte foi ' + dataBr(dias[0].dia) + ', com ' + (dias[0].visitas + dias[0].compras) + ' carimbos.' : ''),
      'Concentre a divulgação e o reforço de equipe nesse horário. Se o pico ficou no fim do expediente, avalie horário estendido na próxima edição.');
  }
  /* 5. visita que vira compra */
  if (T.visitas >= 10) {
    var conv = T.compras / T.visitas * 10;
    add(conv < 3 ? 'at' : 'ok', 'Visita que vira compra', 'De cada 10 carimbos de visita, houve cerca de ' + indNum(conv, 1) + ' de compra (' + T.compras + ' compras e ' + T.visitas + ' visitas).',
      conv < 3 ? 'O cliente entra, mas compra pouco. Combine com as lojas uma oferta exclusiva para quem está com o passaporte.' : 'O passaporte está trazendo cliente que compra. Leve este número às lojas que ainda não aderiram.');
  }
  /* 6. circulação entre lojas */
  if (F.carimbaram >= 5 && T.media_lojas != null) {
    var par = (R.pares || [])[0];
    add(+T.media_lojas < 2 ? 'at' : 'ok', 'Circulação entre lojas', 'Cada cliente passou em média por ' + indNum(T.media_lojas, 1) + ' lojas.' + (par ? ' A dupla com mais clientes em comum foi ' + par.a + ' e ' + par.b + ' (' + par.clientes + ').' : ''),
      +T.media_lojas < 2 ? 'O cliente ainda fica em uma loja só. Teste roteiros prontos por rua ou por segmento, e ações em dupla entre lojas vizinhas.' : 'As duplas com clientes em comum (lista em Resultados) são boas candidatas a ações conjuntas.');
  }
  /* 7. clientes de fora */
  var fora = (R.origem || []).filter(function (o) { return o.pais !== 'BR' && o.participaram > 0; }), nFora = fora.reduce(function (t, o) { return t + o.participaram; }, 0);
  if (nFora > 0) add('info', 'Clientes de outro país', nFora + (nFora === 1 ? ' cliente de fora do Brasil participou' : ' clientes de fora do Brasil participaram') + ', com ' + fora.reduce(function (t, o) { return t + o.compras; }, 0) + ' compras carimbadas.',
    'Há público de fronteira. Vale divulgar em espanhol e orientar as lojas sobre atendimento e formas de pagamento para esse cliente.');
  /* 8. base de contatos autorizada */
  if (F.cadastrados >= 5) add('info', 'Base de clientes da cidade', T.publicidade + ' de ' + F.cadastrados + ' clientes cadastrados autorizaram receber novidades.',
    T.publicidade ? 'É o público para divulgar a próxima campanha sem custo de mídia. Use a lista de contatos autorizados com parcimônia, para não perder a autorização.' : 'Ninguém autorizou ainda. Reforce no balcão que o aceite garante o aviso das próximas edições.');
  /* 9 e 10. segmentos e associadas (script 71) */
  if (S) {
    var segs = S.por_segmento.filter(function (x) { return x.segmento; });
    if (S.lojas && S.sem_segmento / S.lojas > 0.3) add('at', 'Lojas sem segmento', S.sem_segmento + ' de ' + S.lojas + ' lojas ainda não têm segmento.', 'Classifique em Lojas, em "Segmento e associação". Sem isso, não dá para comparar os setores do comércio.');
    else if (segs.length >= 2) {
      var comMov = segs.filter(function (x) { return x.visitas + x.compras > 0; }).sort(function (a, b) { return (b.visitas + b.compras) / b.lojas - (a.visitas + a.compras) / a.lojas; });
      var frios = segs.filter(function (x) { return x.lojas >= 2 && x.visitas + x.compras === 0; });
      if (comMov.length) add('info', 'Segmentos que mais movimentam', 'O segmento com mais carimbos por loja foi ' + comMov[0].segmento + ' (' + (comMov[0].visitas + comMov[0].compras) + ' carimbos em ' + comMov[0].lojas + (comMov[0].lojas === 1 ? ' loja' : ' lojas') + ').' +
        (frios.length ? ' Sem nenhum carimbo: ' + frios.map(function (x) { return x.segmento + ' (' + x.lojas + ' lojas)'; }).join(', ') + '.' : ''),
        frios.length ? 'Converse com as lojas dos segmentos sem movimento: o formato pode precisar de ajuste para elas, como carimbo por orçamento ou por visita agendada.' : 'Use o segmento mais forte como âncora da divulgação e convide mais lojas dos segmentos com poucas participantes.');
    }
    var a = S.por_associacao.filter(function (x) { return x.associada; })[0], nn = S.por_associacao.filter(function (x) { return !x.associada; })[0];
    if (!S.associadas) add('at', 'Associadas ainda não marcadas', 'Nenhuma loja está marcada como associada à entidade.', 'Marque em Lojas, em "Segmento e associação". É o que permite mostrar o resultado dos associados e saber quem vale convidar.');
    else {
      if (nn && nn.lojas_com_carimbo > 0) add('ok', 'Lojas para convidar à associação', nn.lojas_com_carimbo + (nn.lojas_com_carimbo === 1 ? ' loja não associada carimbou' : ' lojas não associadas carimbaram') + ' nesta edição, com ' + nn.clientes + ' clientes.',
        'São lojas engajadas que ainda não são associadas: as melhores candidatas a um convite, com o resultado delas em mãos.');
      if (a && nn && a.lojas && nn.lojas && (a.clientes || nn.clientes)) add('info', 'Associadas e não associadas', 'Em média, cada associada recebeu ' + indNum(a.clientes / a.lojas, 1) + ' clientes, e cada não associada, ' + indNum(nn.clientes / nn.lojas, 1) + '.',
        'Use esta comparação com cuidado: é uma média e depende de quais lojas são associadas. Serve para acompanhar edição a edição.');
    }
  }
  return out;
}
function rIndicadores() {
  if (ui.res === undefined || ui.res === null) {
    if (!ui.resCarregando) { ui.resCarregando = true;
      rpc('adm_resultados').then(function (r) { ui.resCarregando = false; ui.res = r; if (ui.admAba === 'indicadores') rIndicadores(); })
        .catch(function (x) { ui.resCarregando = false; ui.res = { erro: x.message }; if (ui.admAba === 'indicadores') rIndicadores(); }); }
  }
  var k = ED_VISTA ? String(ED_VISTA) : 'atual';
  if ((!ui.resSeg || ui.resSeg.k !== k) && ui.resSegPed !== k) {
    ui.resSegPed = k;
    rpc0('adm_segmentos', { p_edicao: ED_VISTA ? +ED_VISTA : null }).then(function (d) { ui.resSegPed = null; ui.resSeg = { k: k, d: d }; if (ui.admAba === 'indicadores') rIndicadores(); })
      .catch(function () { ui.resSegPed = null; ui.resSeg = { k: k, d: null }; if (ui.admAba === 'indicadores') rIndicadores(); });   /* banco sem o script 71: segue sem segmentos */
  }
  var R = ui.res, S = ui.resSeg && ui.resSeg.k === k ? ui.resSeg.d : null;
  var topo = '<div class="stack" id="indRaiz"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('indicadores');
  if (!R || R.erro) {
    view.innerHTML = topo + '<div class="card"><p class="' + (R ? 'err' : 'muted') + '" style="margin:0">' + (R ? esc(R.erro) : 'Calculando…') + '</p></div></div>';
    $('out').onclick = sair; ligaAdmAbas(); return;
  }
  var F = R.funil, T = R.totais, tem = T.visitas + T.compras > 0, ls = tem ? indLeituras(R, S) : [];
  var tile = function (n, rot) { return '<div class="tile"><b>' + n + '</b><span>' + rot + '</span></div>'; };
  var TOM = { ok: ['a', 'Ponto forte'], at: ['p', 'Atenção'], info: ['', 'Para saber'] };
  view.innerHTML = topo +
    '<div class="card"><div class="headrow" style="margin-bottom:6px"><h2 style="margin-bottom:0">' + esc(R.edicao ? R.edicao.nome : 'Edição') + '</h2><button class="btn sm ghost noprint" type="button" id="indPrint">Imprimir ou salvar em PDF</button></div>' +
      '<p class="muted" style="margin:0">Os números da edição em linguagem direta, cada um com uma ação sugerida. São leituras automáticas dos dados: pontos de partida para decidir, não conclusões. Nenhum cliente é identificado aqui.</p></div>' +
    (tem ? '<div class="tiles">' + tile(T.lojas_com_carimbo + ' de ' + T.lojas_ativas, 'lojas carimbaram') + tile(F.carimbaram, 'clientes participaram') + tile(T.visitas + T.compras, 'carimbos registrados') +
        tile(T.compras, 'compras carimbadas') + tile(indNum(T.media_lojas, 1), 'lojas por cliente, em média') + (S && S.associadas ? tile(S.associadas + ' de ' + S.lojas, 'lojas associadas') : '') + '</div>' +
        '<div class="indl">' + ls.map(function (x) { return '<div class="card ind ' + x.tom + '"><span class="tag ' + TOM[x.tom][0] + '">' + TOM[x.tom][1] + '</span><h3>' + esc(x.titulo) + '</h3><p>' + esc(x.dado) + '</p><p class="indac"><b>O que fazer:</b> ' + esc(x.acao) + '</p></div>'; }).join('') + '</div>'
      : '<div class="card"><p style="margin:0"><b>Ainda não há carimbos nesta edição.</b> Os indicadores aparecem quando o Circuito começar. Para ver os de uma edição encerrada, abra Configuração, na aba Edição, e use "Consultar" em Edições anteriores.</p></div>') +
    '</div>';
  $('out').onclick = sair; ligaAdmAbas();
  if ($('indPrint')) $('indPrint').onclick = function () { $('indRaiz').classList.add('printme'); window.print(); };
}
/* ===== Sorteio entre as lojas (script 76 do banco) ===== */
/* cartão no início do painel da loja: quantos clientes diferentes já atendeu e quantos faltam para concorrer */
function lojaSlPinta() {
  var box = $('lslHome'); if (!box) return;
  if (!ui.lSlEm || Date.now() - ui.lSlEm > 60000) {
    ui.lSlEm = Date.now();
    crpc('loja_sorteio_lojas').then(function (g) { ui.lSl = g; lojaSlPinta(); }).catch(function () { ui.lSl = null; });
  }
  var g = ui.lSl; if (!g || !g.ativo) { box.hidden = true; return; }
  var ps = g.premios || [], meus = ps.filter(function (p) { return p.meu; }), ok = g.falta === 0, pct = Math.min(100, Math.round(100 * g.clientes / g.minimo));
  box.hidden = false;
  box.innerHTML = '<p class="eyebrow" style="margin:0">Sorteio entre as lojas</p>' +
    (meus.length ? '<h3 style="margin:2px 0 6px">Sua loja foi sorteada!</h3><p style="margin:0">Prêmio: <b>' + meus.map(function (p) { return esc(p.premio); }).join(', ') + '</b>. A organização entra em contato para a entrega.</p>'
      : '<h3 style="margin:2px 0 6px">' + (ok ? 'Sua loja já está concorrendo' : (g.falta === 1 ? 'Falta 1 cliente' : 'Faltam ' + g.falta + ' clientes') + ' para sua loja concorrer') + '</h3>' +
        '<div class="slbar" role="img" aria-label="' + g.clientes + ' de ' + g.minimo + ' clientes"><i style="width:' + pct + '%"></i></div>' +
        '<p style="margin:8px 0 0"><b>' + g.clientes + '</b> de <b>' + g.minimo + '</b> clientes diferentes atendidos nesta edição. Cada cliente conta uma vez, com visita ou compra.' +
        (ok ? '' : ' Ofereça o passaporte a quem entrar na loja.') + '</p>' +
        (ps.length ? '<p class="muted" style="margin:8px 0 0">' + (ps.length === 1 ? 'Prêmio' : 'Prêmios') + ' para as lojas: ' + ps.map(function (p) { return esc(p.premio) + (p.sorteado ? ' (sorteado' + (p.loja ? ': ' + esc(p.loja) : '') + ')' : ''); }).join(' · ') + '.</p>' : ''));
}
/* tela da organização: liga o sorteio, cadastra os prêmios e sorteia */
function rSorteioLojas() {
  var carrega = function () { rpc0('adm_sorteio_lojas').then(function (d) { ui.sl = { d: d, erro: '' }; if (ui.admAba === 'sorteiolojas') rSorteioLojas(); })
    .catch(function (x) { ui.sl = { d: null, erro: /adm_sorteio_lojas|schema cache|function/i.test(x.message) ? 'O sorteio entre as lojas ainda não está ativo no banco. Rode o script 76-sorteio-entre-lojas.sql.' : x.message }; if (ui.admAba === 'sorteiolojas') rSorteioLojas(); }); };
  if (!ui.sl) { ui.sl = { d: null, erro: '' }; carrega(); }
  var S = ui.sl, topo = '<div class="stack"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('sorteiolojas');
  if (S.erro || !S.d) { view.innerHTML = topo + '<div class="card"><p class="' + (S.erro ? 'err' : 'muted') + '" style="margin:0">' + (S.erro ? esc(S.erro) : 'Carregando…') + '</p></div></div>'; $('out').onclick = sair; ligaAdmAbas(); return; }
  var D = S.d;
  if (!D.edicao) { view.innerHTML = topo + '<div class="card"><p style="margin:0">Esta cidade ainda não tem edição.</p></div></div>'; $('out').onclick = sair; ligaAdmAbas(); return; }
  var L = D.lojas || [], P = D.premios || [], min = D.minimo, aptas = L.filter(function (x) { return x.apta; }), livres = aptas.filter(function (x) { return !x.ganhou; });
  var h = topo + '<div class="card stack" style="gap:10px"><h2 style="margin-bottom:0">Sorteio entre as lojas</h2>' +
    '<p class="muted" style="margin:0">Para incentivar as lojas e suas equipes a oferecer o passaporte. Concorre a loja que atender um mínimo de clientes diferentes em ' + esc(D.edicao.nome) + '. Cada cliente conta uma vez por loja, com visita ou compra. Cada loja tem uma chance e ganha no máximo um prêmio.</p>' +
    '<form id="slCfg" class="slcfg"><label class="f" for="slMin" style="margin:0">Mínimo de clientes diferentes por loja<input type="number" id="slMin" min="0" max="500" inputmode="numeric" value="' + (min || '') + '" placeholder="desligado"' + (D.travado ? ' disabled' : '') + '></label>' +
    (D.travado ? '' : '<button class="btn sm" type="submit">Salvar</button>') + '</form>' +
    '<p class="' + (min ? '' : 'muted') + '" style="margin:0">' + (D.travado ? 'Já houve sorteio nesta edição: o mínimo não muda mais.' : min ? '<b>Ligado.</b> As lojas veem no painel quantos clientes faltam. Deixe em branco para desligar.' : 'Desligado. Defina o mínimo para ligar: as lojas passam a ver no painel quantos clientes faltam.') + '</p><p class="err" id="slErr" role="alert"></p></div>';
  if (min) {
    h += '<div class="tiles"><div class="tile"><b>' + aptas.length + '</b><span>' + (aptas.length === 1 ? 'loja atingiu o mínimo' : 'lojas atingiram o mínimo') + '</span></div><div class="tile"><b>' + (L.length - aptas.length) + '</b><span>ainda abaixo do mínimo</span></div><div class="tile"><b>' + livres.length + '</b><span>' + (livres.length === 1 ? 'concorre ao próximo prêmio' : 'concorrem ao próximo prêmio') + '</span></div></div>';
    h += '<div class="card stack" style="gap:10px"><h3 style="margin:0">Prêmios das lojas</h3>' +
      (D.edicao.terminou ? '' : '<div class="wait"><div><b>A edição ainda não terminou.</b><br><span class="muted">O sorteio é definitivo. Para ser justo com todas as lojas, sorteie depois do último dia (' + dataBr(D.edicao.d2) + ').</span></div></div>') +
      (P.length ? '<div>' + P.map(function (p) { return '<div class="prize"><div><b>' + ord(p.ordem) + '</b> · ' + esc(p.premio) +
          (p.sorteado_em ? '<br><span class="win">' + esc(p.loja || '') + ' · ' + p.clientes + ' clientes</span><br><span class="muted">Sorteado em ' + dia(p.sorteado_em) + ' às ' + hhmm(p.sorteado_em) + ' entre ' + (p.concorrentes || []).length + ' lojas' + (p.por ? ' · por ' + esc(p.por) : '') + '</span>' : '') + '</div>' +
          (p.sorteado_em ? '<button class="link" type="button" data-slata="' + p.id + '">Quem concorreu</button>' : '<button class="btn sm hot" type="button" data-slsort="' + p.id + '"' + (livres.length ? '' : ' disabled') + '>Sortear</button><button class="link" type="button" data-sldel="' + p.id + '">Excluir</button>') + '</div>'; }).join('') + '</div>'
        : '<p class="muted" style="margin:0">Nenhum prêmio cadastrado ainda.</p>') +
      '<form id="slAdd" class="slcfg"><label class="f" for="slPr" style="margin:0;flex:1 1 260px">Novo prêmio para a loja<input type="text" id="slPr" maxlength="120" placeholder="Ex.: Jantar para a equipe"></label><button class="btn sm ghost" type="submit">Adicionar</button></form><p class="err" id="slPErr" role="alert"></p></div>';
  }
  h += '<div class="card"><h3 style="margin:0 0 8px">Clientes diferentes por loja</h3><div class="tw"><table class="cmpt"><thead><tr><th>Loja</th><th class="n">Clientes</th>' + (min ? '<th>Situação</th>' : '') + '</tr></thead><tbody>' +
    L.map(function (x) { return '<tr><td>' + esc(x.nome) + '</td><td class="n">' + x.clientes + '</td>' + (min ? '<td>' + (x.ganhou ? '<span class="pill g">Sorteada</span>' : x.apta ? '<span class="cmpv up">Concorre</span>' : '<span class="muted">Faltam ' + (min - x.clientes) + '</span>') + '</td>' : '') + '</tr>'; }).join('') + '</tbody></table></div></div>';
  view.innerHTML = h + '</div>';
  $('out').onclick = sair; ligaAdmAbas();
  var faz = function (fn, args, msg, errId, bt) { if (bt) bt.disabled = true; rpc0(fn, args).then(function (r) { toast(typeof msg === 'function' ? msg(r) : msg, 'ok'); carrega(); })
    .catch(function (x) { if (bt) bt.disabled = false; if ($(errId)) $(errId).textContent = x.message; else toast(x.message, 'err'); }); };
  if ($('slCfg')) $('slCfg').onsubmit = function (ev) { ev.preventDefault(); if (D.travado) return; var v = parseInt($('slMin').value, 10); faz('adm_sorteio_lojas_config', { p_min: isNaN(v) ? null : v }, isNaN(v) || !v ? 'Sorteio entre as lojas desligado.' : 'Mínimo salvo.', 'slErr'); };
  if ($('slAdd')) $('slAdd').onsubmit = function (ev) { ev.preventDefault(); faz('adm_sorteio_lojas_premio', { p_premio: $('slPr').value }, 'Prêmio adicionado.', 'slPErr'); };
  var each = function (sel, f) { Array.prototype.forEach.call(view.querySelectorAll(sel), f); };
  each('[data-sldel]', function (b) { b.onclick = function () { if (b.dataset.certo !== '1') { b.dataset.certo = '1'; b.textContent = 'Excluir mesmo? Toque de novo'; return; } faz('adm_sorteio_lojas_premio_del', { p_id: +b.dataset.sldel }, 'Prêmio excluído.', 'slPErr', b); }; });
  each('[data-slsort]', function (b) { b.onclick = function () { if (b.dataset.certo !== '1') { b.dataset.certo = '1'; b.textContent = 'Sortear agora? Toque de novo'; return; }
    faz('adm_sorteio_lojas_sortear', { p_id: +b.dataset.slsort }, function (r) { return 'Loja sorteada: ' + r.loja + '.'; }, 'slPErr', b); }; });
  each('[data-slata]', function (b) { b.onclick = function () { var p = P.filter(function (x) { return x.id === +b.dataset.slata; })[0]; if (!p) return;
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>' + ord(p.ordem) + ' das lojas</h2><p style="margin:0 0 6px"><b>' + esc(p.premio) + '</b><br>Loja sorteada: <b>' + esc(p.loja || '') + '</b></p>' +
      '<p class="muted" style="margin:0 0 10px">Sorteado em ' + dia(p.sorteado_em) + ' às ' + hhmm(p.sorteado_em) + (p.por ? ' por ' + esc(p.por) : '') + '. Mínimo de ' + p.minimo + ' clientes diferentes. Concorreram ' + (p.concorrentes || []).length + ' lojas, cada uma com uma chance:</p>' +
      '<div>' + (p.concorrentes || []).map(function (c) { return '<div class="prize"><div>' + esc(c.nome) + '</div><span class="muted">' + c.clientes + ' clientes</span></div>'; }).join('') + '</div>';
    $('shX').onclick = closeSheet; $('sheetBg').classList.add('on'); }; });
}
/* ===== Comparativos (script 74 do banco). Só números somados: nenhum participante é identificado. ===== */
function cmpN(v) { return Number(v || 0).toLocaleString('pt-BR'); }
function cmpPct(a, b) { return b > 0 ? Math.round(100 * a / b) + '%' : '–'; }
function cmpRaz(a, b, casas) { return b > 0 ? indNum(a / b, casas === undefined ? 1 : casas) : '–'; }
/* variação entre dois valores: seta, percentual e cor (verde sobe, vermelho desce) */
function cmpVar(antes, agora, emPontos) {
  if (antes === null || agora === null || isNaN(antes) || isNaN(agora)) return '<span class="muted">–</span>';
  if (emPontos) { var d = Math.round(agora - antes); return d === 0 ? '<span class="cmpv">=</span>' : '<span class="cmpv ' + (d > 0 ? 'up' : 'dn') + '">' + (d > 0 ? '▲ +' : '▼ ') + d + ' p.p.</span>'; }
  if (!antes) return agora ? '<span class="cmpv up">novo</span>' : '<span class="cmpv">=</span>';
  var p = Math.round(100 * (agora - antes) / antes);
  return p === 0 ? '<span class="cmpv">=</span>' : '<span class="cmpv ' + (p > 0 ? 'up' : 'dn') + '">' + (p > 0 ? '▲ +' : '▼ ') + p + '%</span>';
}
/* as linhas do quadro: [rótulo, valor numérico(r, edição), texto(valor), variação em pontos percentuais?] */
var CMP_LINHAS = [
  ['Participantes', function (r) { return +r.participantes; }, cmpN],
  ['Carimbos', function (r) { return +r.carimbos; }, cmpN],
  ['Compras carimbadas', function (r) { return +r.compras; }, cmpN],
  ['Visitas que viraram compra', function (r) { return r.visitas > 0 ? 100 * r.compras / r.visitas : null; }, function (v) { return v === null ? '–' : Math.round(v) + '%'; }, true],
  ['Lojas que carimbaram', function (r) { return +r.lojas; }, cmpN],
  ['Lojas por participante, em média', function (r) { return r.participantes > 0 ? +r.media_lojas : null; }, function (v) { return v === null ? '–' : indNum(v, 1); }],
  ['Carimbos por loja, em média', function (r) { return r.lojas > 0 ? r.carimbos / r.lojas : null; }, function (v) { return v === null ? '–' : indNum(v, 1); }],
  ['Carimbos por dia', function (r) { return r.dias > 0 ? r.carimbos / r.dias : null; }, function (v) { return v === null ? '–' : indNum(v, 0); }],
  ['Cupons gerados', function (r) { return +r.cupons; }, cmpN],
  ['Participantes que chegaram ao cupom', function (r) { return r.participantes > 0 ? 100 * r.com_cupom / r.participantes : null; }, function (v) { return v === null ? '–' : Math.round(v) + '%'; }, true],
  ['Participantes novos', function (r) { return r.tem_anterior ? +r.novos : null; }, function (v) { return v === null ? '–' : cmpN(v); }],
  ['Participantes que já conheciam o Circuito', function (r) { return r.tem_anterior ? +r.recorrentes : null; }, function (v) { return v === null ? '–' : cmpN(v); }],
  ['Lojas que ofereceram brinde ou vale', function (r) { return +r.lojas_com_item; }, cmpN],
  ['Lojas com experiência', function (r) { return +r.lojas_com_experiencia; }, cmpN]
];
function cmpPrazo(e) { return e.d1 === e.d2 ? dataBr(e.d1) : dataBr(e.d1) + ' a ' + dataBr(e.d2); }
function cmpTopo(aba, raiz) { return '<div class="stack" id="' + raiz + '"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas(aba); }
/* Comparativo entre as edições da cidade (entidade e plataforma) */
function rComparativo() {
  if (!ui.cmp) {
    ui.cmp = { d: null, erro: '' };
    rpc0('adm_comparativo').then(function (d) { ui.cmp.d = d; if (ui.admAba === 'comparativo') rComparativo(); })
      .catch(function (x) { ui.cmp.erro = /adm_comparativo|schema cache|function/i.test(x.message) ? 'O comparativo ainda não está ativo no banco. Rode o script 74-comparativos.sql.' : x.message; if (ui.admAba === 'comparativo') rComparativo(); });
  }
  var C = ui.cmp, topo = cmpTopo('comparativo', 'cmpRaiz');
  if (C.erro || !C.d) { view.innerHTML = topo + '<div class="card"><p class="' + (C.erro ? 'err' : 'muted') + '" style="margin:0">' + (C.erro ? esc(C.erro) : 'Calculando…') + '</p></div></div>'; $('out').onclick = sair; ligaAdmAbas(); return; }
  var D = C.d, com = (D.edicoes || []).filter(function (e) { return e.r && e.r.carimbos > 0; }), E = com.slice(-4);     /* até 4 edições, da mais antiga para a mais nova */
  var h = topo + '<div class="card"><div class="headrow" style="margin-bottom:6px"><h2 style="margin-bottom:0">Comparativo entre edições</h2>' + (E.length ? '<button class="btn sm ghost noprint" type="button" id="cmpPrint">Imprimir ou salvar em PDF</button>' : '') + '</div>' +
    '<p class="muted" style="margin:0">As edições do Circuito em ' + esc(D.cidade ? D.cidade.nome : CIDX.nome) + ' lado a lado. A última coluna compara a edição mais recente com a anterior. Nenhum cliente é identificado aqui.</p></div>';
  if (!E.length) h += '<div class="card"><p style="margin:0"><b>Ainda não há edição com carimbos.</b> O comparativo aparece depois da primeira edição.</p></div>';
  else {
    var A = E.length > 1 ? E[E.length - 2] : null, B = E[E.length - 1];
    if (!A) h += '<div class="card"><div class="wait"><div><b>Só uma edição com carimbos até agora.</b><br><span class="muted">Os números dela já estão abaixo. A comparação aparece a partir da segunda edição.</span></div></div></div>';
    h += '<div class="card"><div class="tw"><table class="cmpt"><thead><tr><th></th>' + E.map(function (e) { return '<th class="n">' + esc(e.nome) + '<small>' + cmpPrazo(e) + (e.atual ? ' · atual' : '') + '</small></th>'; }).join('') + (A ? '<th class="n">Variação</th>' : '') + '</tr></thead><tbody>' +
      CMP_LINHAS.map(function (L) {
        var vs = E.map(function (e) { return L[1](e.r); });
        return '<tr><td>' + L[0] + '</td>' + vs.map(function (v) { return '<td class="n">' + L[2](v) + '</td>'; }).join('') + (A ? '<td class="n">' + cmpVar(vs[vs.length - 2], vs[vs.length - 1], L[3]) + '</td>' : '') + '</tr>';
      }).join('') + '</tbody></table></div>' +
      (E.some(function (e) { return e.carimbos_por_cupom !== B.carimbos_por_cupom; }) ? '<p class="muted" style="margin:10px 0 0">Atenção ao comparar cupons: a regra mudou entre as edições (' + E.map(function (e) { return esc(e.nome) + ': ' + e.carimbos_por_cupom + ' carimbos por cupom'; }).join('; ') + ').</p>' : '') + '</div>';
    if (A) {
      var a = A.r, b = B.r, cards = [], card = function (tit, corpo) { cards.push('<div class="card ind info"><h3>' + tit + '</h3>' + corpo + '</div>'); };
      /* 1. clientes que voltaram */
      card('Clientes que voltaram', '<p><b>' + cmpN(b.da_anterior) + ' de ' + cmpN(a.participantes) + '</b> participantes de ' + esc(A.nome) + ' voltaram em ' + esc(B.nome) + ' (' + cmpPct(b.da_anterior, a.participantes) + '). ' +
        'Em ' + esc(B.nome) + ', ' + cmpN(b.novos) + ' participantes são novos e ' + cmpN(b.recorrentes) + ' já conheciam o Circuito.</p>' +
        '<p class="indac"><b>O que fazer:</b> ' + (a.participantes && b.da_anterior / a.participantes < 0.4 ? 'Avise quem participou antes quando a próxima edição abrir: é o público mais fácil de trazer de volta.' : 'O Circuito está formando um público fiel. Use os participantes novos como medida da divulgação de cada edição.') + '</p>');
      /* 2. lojas: quem cresceu e quem diminuiu (clientes diferentes atendidos) */
      var LJ = D.lojas || [], sobe = LJ.filter(function (x) { return x.agora > x.antes && x.antes > 0; }).slice(0, 3), desce = LJ.filter(function (x) { return x.agora < x.antes && x.agora > 0; }).slice(-3).reverse(),
        entrou = LJ.filter(function (x) { return !x.antes && x.agora > 0; }), saiu = LJ.filter(function (x) { return x.antes > 0 && !x.agora; });
      var lst = function (L, f) { return L.map(function (x) { return esc(x.nome) + ' (' + f(x) + ')'; }).join(', '); }, deA = function (x) { return 'de ' + x.antes + ' para ' + x.agora; };
      card('Lojas: quem cresceu e quem diminuiu', '<p>Pelo número de clientes diferentes atendidos em cada edição.</p>' +
        (sobe.length ? '<p><b>Mais cresceram:</b> ' + lst(sobe, deA) + '.</p>' : '') + (desce.length ? '<p><b>Mais diminuíram:</b> ' + lst(desce, deA) + '.</p>' : '') +
        (entrou.length ? '<p><b>Carimbaram pela primeira vez:</b> ' + lst(entrou.slice(0, 6), function (x) { return x.agora; }) + (entrou.length > 6 ? ' e mais ' + (entrou.length - 6) : '') + '.</p>' : '') +
        (saiu.length ? '<p><b>Carimbaram antes e agora não:</b> ' + lst(saiu.slice(0, 6), function (x) { return x.antes; }) + (saiu.length > 6 ? ' e mais ' + (saiu.length - 6) : '') + '.</p>' : '') +
        '<p class="indac"><b>O que fazer:</b> ' + (saiu.length ? 'Procure as lojas que pararam de carimbar antes da próxima edição. ' : '') + 'Pergunte às que cresceram o que mudaram e leve como exemplo às demais.</p>');
      /* 3. segmentos: participação de cada um nos carimbos */
      var segs = {}, soma = function (r) { return r.carimbos || 1; };
      [[a, 'a'], [b, 'b']].forEach(function (p) { (p[0].segmentos || []).forEach(function (x) { var k = x.segmento || 'Sem segmento'; segs[k] = segs[k] || { a: 0, b: 0 }; segs[k][p[1]] = x.carimbos; }); });
      var SL = Object.keys(segs).map(function (k) { return { k: k, a: 100 * segs[k].a / soma(a), b: 100 * segs[k].b / soma(b) }; }).sort(function (x, y) { return y.b - x.b; });
      if (SL.length > 1 || (SL.length === 1 && SL[0].k !== 'Sem segmento'))
        card('Segmentos: a fatia de cada um', '<table class="cmpt mini"><thead><tr><th>Segmento</th><th class="n">Antes</th><th class="n">Agora</th><th class="n">Mudou</th></tr></thead><tbody>' +
          SL.slice(0, 8).map(function (x) { return '<tr><td>' + esc(x.k) + '</td><td class="n">' + Math.round(x.a) + '%</td><td class="n">' + Math.round(x.b) + '%</td><td class="n">' + cmpVar(x.a, x.b, true) + '</td></tr>'; }).join('') + '</tbody></table>' +
          '<p class="muted" style="margin:6px 0 0">Parte dos carimbos que ficou com cada segmento. Antes: ' + esc(A.nome) + '. Agora: ' + esc(B.nome) + '.</p>' +
          '<p class="indac"><b>O que fazer:</b> Convide mais lojas dos segmentos que ganharam espaço e converse com os que perderam.</p>');
      /* 4. associadas e não associadas */
      var as = function (r) { return r.associadas || {}; }, na = function (r) { return r.nao_associadas || {}; };
      if ((as(a).lojas || 0) + (as(b).lojas || 0) > 0)
        card('Associadas e não associadas', '<table class="cmpt mini"><thead><tr><th>Carimbos por loja, em média</th><th class="n">Antes</th><th class="n">Agora</th></tr></thead><tbody>' +
          '<tr><td>Associadas</td><td class="n">' + cmpRaz(as(a).carimbos, as(a).lojas) + '</td><td class="n">' + cmpRaz(as(b).carimbos, as(b).lojas) + '</td></tr>' +
          '<tr><td>Não associadas</td><td class="n">' + cmpRaz(na(a).carimbos, na(a).lojas) + '</td><td class="n">' + cmpRaz(na(b).carimbos, na(b).lojas) + '</td></tr></tbody></table>' +
          '<p class="muted" style="margin:6px 0 0">Antes: ' + esc(A.nome) + '. Agora: ' + esc(B.nome) + '. Considera a situação de hoje de cada loja (associada ou não). É uma média: varia de loja para loja.</p>' +
          '<p class="indac"><b>O que fazer:</b> Leve estes números às lojas não associadas que mais carimbaram: são as melhores candidatas a um convite.</p>');
      h += '<div class="indl">' + cards.join('') + '</div>';
    }
  }
  view.innerHTML = h + '</div>';
  $('out').onclick = sair; ligaAdmAbas();
  if ($('cmpPrint')) $('cmpPrint').onclick = function () { $('cmpRaiz').classList.add('printme'); window.print(); };
}
/* Comparativo geral: cidades, regiões e edições (só a administração da plataforma) */
function cmpSoma(L) {
  var t = { participantes: 0, carimbos: 0, visitas: 0, compras: 0, lojas: 0, cupons: 0, novos: 0, somaLojasCli: 0 };
  L.forEach(function (r) { t.participantes += +r.participantes; t.carimbos += +r.carimbos; t.visitas += +r.visitas; t.compras += +r.compras; t.lojas += +r.lojas; t.cupons += +r.cupons; t.somaLojasCli += (+r.media_lojas || 0) * r.participantes; });
  t.media_lojas = t.participantes ? t.somaLojasCli / t.participantes : 0;
  return t;
}
function cmpCels(t) {
  return '<td class="n">' + cmpN(t.lojas) + '</td><td class="n">' + cmpN(t.participantes) + '</td><td class="n">' + cmpN(t.carimbos) + '</td><td class="n">' + cmpN(t.compras) + '</td><td class="n">' + cmpPct(t.compras, t.visitas) + '</td>' +
    '<td class="n">' + (t.participantes ? indNum(t.media_lojas, 1) : '–') + '</td><td class="n">' + cmpRaz(t.carimbos, t.lojas) + '</td><td class="n">' + cmpRaz(t.participantes, t.lojas) + '</td><td class="n">' + cmpN(t.cupons) + '</td>';
}
var CMP_CAB = '<th class="n">Lojas</th><th class="n">Partic.</th><th class="n">Carimbos</th><th class="n">Compras</th><th class="n">Conversão</th><th class="n">Lojas por partic.</th><th class="n">Carimbos por loja</th><th class="n">Partic. por loja</th><th class="n">Cupons</th>';
var CMP_LEG = '<p class="muted" style="margin:10px 0 0">Lojas: as que carimbaram. Partic.: participantes. Conversão: visitas que viraram compra. Lojas por partic.: em quantas lojas cada participante passou, em média.</p>';
function rComparaGeral() {
  if (!ui.cmpG) {
    ui.cmpG = { d: null, erro: '', modo: 'ultima' };
    rpc0('adm_comparativo_geral').then(function (d) { ui.cmpG.d = d; if (ui.admAba === 'comparageral') rComparaGeral(); })
      .catch(function (x) { ui.cmpG.erro = /adm_comparativo|schema cache|function/i.test(x.message) ? 'O comparativo geral ainda não está ativo no banco. Rode o script 74-comparativos.sql.' : x.message; if (ui.admAba === 'comparageral') rComparaGeral(); });
  }
  var G = ui.cmpG, topo = cmpTopo('comparageral', 'cmpgRaiz');
  if (G.erro || !G.d) { view.innerHTML = topo + '<div class="card"><p class="' + (G.erro ? 'err' : 'muted') + '" style="margin:0">' + (G.erro ? esc(G.erro) : 'Calculando…') + '</p></div></div>'; $('out').onclick = sair; ligaAdmAbas(); return; }
  var CID = G.d.cidades || [], ED = (G.d.edicoes || []).filter(function (e) { return e.r && e.r.carimbos > 0; }), ultima = G.modo !== 'todas';
  var porCid = CID.map(function (c) {
    var es = ED.filter(function (e) { return e.cidade === c.id; }), usa = ultima ? es.slice(-1) : es;
    return { c: c, es: es, usa: usa, t: cmpSoma(usa.map(function (e) { return e.r; })) };
  }).filter(function (x) { return x.es.length; });
  var semDados = CID.filter(function (c) { return !ED.some(function (e) { return e.cidade === c.id; }); });
  var REG = {}; porCid.forEach(function (x) { var k = x.c.regiao || 'Sem região'; (REG[k] = REG[k] || []).push(x); });
  var regs = Object.keys(REG).sort(function (a, b) { return (a === 'Sem região') - (b === 'Sem região') || a.localeCompare(b); });
  var total = cmpSoma([].concat.apply([], porCid.map(function (x) { return x.usa.map(function (e) { return e.r; }); })));
  var h = topo + '<div class="card"><div class="headrow" style="margin-bottom:6px"><h2 style="margin-bottom:0">Comparativo geral</h2><button class="btn sm ghost noprint" type="button" id="cmpgPrint">Imprimir ou salvar em PDF</button></div>' +
    '<p class="muted" style="margin:0 0 10px">Todas as cidades do Circuito, por cidade, por região e por edição. Só números somados: nenhum participante é identificado.</p>' +
    '<div class="seg noprint" role="group" aria-label="O que comparar" style="max-width:560px"><button type="button" data-cmpmodo="ultima"' + ' aria-pressed="' + ultima + '"' + '>Última edição de cada cidade</button><button type="button" data-cmpmodo="todas"' + ' aria-pressed="' + !ultima + '"' + '>Todas as edições somadas</button></div></div>';
  if (!porCid.length) h += '<div class="card"><p style="margin:0"><b>Ainda não há edição com carimbos em nenhuma cidade.</b></p></div>';
  else {
    h += '<div class="tiles"><div class="tile"><b>' + porCid.length + '</b><span>' + (porCid.length === 1 ? 'cidade com edição' : 'cidades com edição') + '</span></div><div class="tile"><b>' + regs.filter(function (r) { return r !== 'Sem região'; }).length + '</b><span>' + (regs.filter(function (r) { return r !== 'Sem região'; }).length === 1 ? 'região' : 'regiões') + '</span></div>' +
      '<div class="tile"><b>' + ED.length + '</b><span>' + (ED.length === 1 ? 'edição com carimbos' : 'edições com carimbos') + '</span></div><div class="tile"><b>' + cmpN(total.participantes) + '</b><span>participantes' + (ultima ? '' : ' (somando as edições)') + '</span></div>' +
      '<div class="tile"><b>' + cmpN(total.carimbos) + '</b><span>carimbos</span></div><div class="tile"><b>' + cmpN(total.compras) + '</b><span>compras carimbadas</span></div></div>';
    h += '<div class="card"><h3 style="margin:0 0 8px">Por cidade</h3><div class="tw"><table class="cmpt"><thead><tr><th>Cidade</th><th>Região</th><th>' + (ultima ? 'Edição' : 'Edições') + '</th>' + CMP_CAB + '</tr></thead><tbody>' +
      porCid.map(function (x) { return '<tr><td><b>' + esc(x.c.nome) + '</b>/' + esc(x.c.uf || '') + '</td><td>' + esc(x.c.regiao || '–') + '</td><td>' + (ultima ? esc(x.usa[0].nome) + '<small>' + cmpPrazo(x.usa[0]) + '</small>' : x.usa.length) + '</td>' + cmpCels(x.t) + '</tr>'; }).join('') +
      (porCid.length > 1 ? '<tr class="cmptot"><td colspan="3">Todas as cidades</td>' + cmpCels(total) + '</tr>' : '') + '</tbody></table></div>' + CMP_LEG +
      (semDados.length ? '<p class="muted" style="margin:10px 0 0">Ainda sem edição com carimbos: ' + semDados.map(function (c) { return esc(c.nome); }).join(', ') + '.</p>' : '') + '</div>';
    h += '<div class="card"><h3 style="margin:0 0 8px">Por região</h3><div class="tw"><table class="cmpt"><thead><tr><th>Região</th><th class="n">Cidades</th>' + CMP_CAB + '</tr></thead><tbody>' +
      regs.map(function (k) { var t = cmpSoma([].concat.apply([], REG[k].map(function (x) { return x.usa.map(function (e) { return e.r; }); })));
        return '<tr><td><b>' + esc(k) + '</b><small>' + REG[k].map(function (x) { return esc(x.c.nome); }).join(', ') + '</small></td><td class="n">' + REG[k].length + '</td>' + cmpCels(t) + '</tr>'; }).join('') + '</tbody></table></div></div>';
    h += '<div class="card"><h3 style="margin:0 0 8px">Por edição</h3><div class="tw"><table class="cmpt"><thead><tr><th>Edição</th><th>Cidade</th>' + CMP_CAB + '<th class="n">Partic. novos</th></tr></thead><tbody>' +
      ED.slice().reverse().map(function (e) { var c = CID.filter(function (x) { return x.id === e.cidade; })[0] || { nome: e.cidade };
        return '<tr><td><b>' + esc(e.nome) + '</b><small>' + cmpPrazo(e) + (e.atual ? ' · atual' : '') + '</small></td><td>' + esc(c.nome) + '</td>' + cmpCels(cmpSoma([e.r])) + '<td class="n">' + (e.r.tem_anterior ? cmpPct(e.r.novos, e.r.participantes) : '–') + '</td></tr>'; }).join('') + '</tbody></table></div>' +
      '<p class="muted" style="margin:10px 0 0">Partic. novos: parte de quem participou que nunca tinha carimbado em edição anterior da mesma cidade.</p></div>';
  }
  h += '<div class="card noprint"><h3 style="margin:0 0 4px">Regiões das cidades</h3><p class="muted" style="margin:0 0 10px">A região agrupa as cidades no quadro "Por região". Só a administração da plataforma define.</p>' +
    '<datalist id="cmpRegs">' + regs.filter(function (r) { return r !== 'Sem região'; }).map(function (r) { return '<option value="' + esc(r) + '">'; }).join('') + '</datalist>' +
    CID.map(function (c) { return '<form class="cmpreg" data-cid="' + esc(c.id) + '"><label for="rg-' + esc(c.id) + '">' + esc(c.nome) + '</label><input id="rg-' + esc(c.id) + '" list="cmpRegs" maxlength="60" value="' + esc(c.regiao || '') + '" placeholder="Sem região"><button class="btn sm ghost" type="submit">Salvar</button></form>'; }).join('') + '</div>';
  view.innerHTML = h + '</div>';
  $('out').onclick = sair; ligaAdmAbas();
  $('cmpgPrint').onclick = function () { $('cmpgRaiz').classList.add('printme'); window.print(); };
  Array.prototype.forEach.call(view.querySelectorAll('[data-cmpmodo]'), function (b) { b.onclick = function () { G.modo = b.dataset.cmpmodo; rComparaGeral(); }; });
  Array.prototype.forEach.call(view.querySelectorAll('form.cmpreg'), function (f) { f.onsubmit = function (ev) { ev.preventDefault(); var bt = f.querySelector('button'); bt.disabled = true;
    rpc0('adm_cidade_regiao', { p_cidade: f.dataset.cid, p_regiao: f.querySelector('input').value }).then(function () { toast('Região salva.', 'ok'); ui.cmpG = { d: null, erro: '', modo: G.modo };
      rpc0('adm_comparativo_geral').then(function (d) { ui.cmpG.d = d; if (ui.admAba === 'comparageral') rComparaGeral(); }); })
      .catch(function (x) { bt.disabled = false; toast(x.message, 'err'); }); }; });
}
function admCfgItens() { return ehPlataforma() ? ADM_CFG : ['datas', 'regras', 'cadastro', 'termos', 'edicoes', 'historico']; }
/* Regras da edição no painel do adm (script 56). Plataforma e entidade da cidade alteram, e só antes do primeiro carimbo. */
function regrasCardHtml(e, t) {
  var cab = '<div class="card stack" data-sec="regras"><h2 style="font-size:20px;margin-bottom:0">Regras da edição' + (e.nome ? ': ' + esc(e.nome) : '') + '</h2>';
  if (e.id == null) return cab + '<p class="muted" style="margin:0">Esta cidade ainda não tem edição. Crie a edição para definir as regras.</p></div>';
  if (e.por_cupom == null) return cab + '<p class="muted" style="margin:0">Hoje vale a regra fixa: 5 carimbos formam um cupom, a visita vale 1 carimbo e cada loja carimba até 2 vezes por pessoa na edição. Para ajustar por aqui, rode o script 56 no banco.</p></div>';
  var R = regra(e), trava = (t.carimbos || 0) > 0, pode = !trava, dis = pode ? '' : ' disabled', ns = '';
  for (var i = 3; i <= 10; i++) ns += '<option value="' + i + '"' + (R.n === i ? ' selected' : '') + '>' + i + ' carimbos</option>';
  return cab + '<p class="muted" style="margin:0">Valem só para esta edição, nesta cidade. Uma edição nova começa com as regras da anterior.</p>' +
    (trava ? '<div class="wait"><div><b>Regras travadas</b><br><span class="muted">Esta edição já tem carimbos. As regras só mudam antes do primeiro carimbo, para ninguém ser prejudicado no meio do evento.</span></div></div>'
      : '') +
    '<div class="frow3"><label class="f" for="rgN">Carimbos para um cupom<select id="rgN"' + dis + '>' + ns + '</select></label>' +
    '<label class="f" for="rgV">Visita sem compra<select id="rgV"' + dis + '><option value="1"' + (R.visita ? ' selected' : '') + '>Vale 1 carimbo</option><option value="0"' + (R.visita ? '' : ' selected') + '>Não vale carimbo (só registra)</option></select></label>' +
    '<label class="f" for="rgD">Limite por loja<select id="rgD"' + dis + '><option value="0"' + (R.dia ? '' : ' selected') + '>Por edição</option><option value="1"' + (R.dia ? ' selected' : '') + '>Por dia</option></select></label></div>' +
    '<p class="muted" id="rgRes" style="margin:0" aria-live="polite"></p>' +
    (pode ? '<button class="btn ghost" type="button" id="rgSave" style="align-self:flex-start">Salvar regras</button>' : '') + '</div>';
}
function regrasLiga() {
  if (!$('rgN')) return;
  var le = function () { return { n: +$('rgN').value, visita: $('rgV').value === '1', dia: $('rgD').value === '1' }; };
  var res = function () {
    var R = le();
    $('rgRes').textContent = 'Como fica: ' + R.n + ' carimbos formam 1 cupom. ' + regraFrase(R) +
      (R.visita ? ' Visita vale 1 carimbo; visita com compra vale 2.' : ' A visita fica registrada para as estatísticas, sem valer carimbo.') +
      (R.dia ? ' No mesmo dia, são pelo menos ' : ' São pelo menos ') + regraMinLojas(R) + ' lojas diferentes para completar um cupom.';
  };
  ['rgN', 'rgV', 'rgD'].forEach(function (k) { $(k).onchange = res; }); res();
  if ($('rgSave')) $('rgSave').onclick = function () { var R = le(); act(function () { return rpc('adm_regras', { p_por_cupom: R.n, p_visita_vale: R.visita, p_limite_dia: R.dia }); }, 'Regras da edição salvas.'); };
}
/* Cadastro da entidade organizadora da cidade (script 61). Uma por cidade. Só a plataforma grava e suspende; a entidade apenas vê. */
var ENT_CAMPOS = [['razao_social', 'Razão social'], ['nome_fantasia', 'Nome fantasia (sai no comprovante do sorteio)'], ['cnpj', 'CNPJ'], ['endereco', 'Endereço'], ['telefone', 'Telefone'], ['email', 'E-mail institucional'],
  ['rep_nome', 'Representante legal (nome completo)'], ['rep_cargo', 'Cargo do representante'], ['rep_whatsapp', 'WhatsApp do representante'], ['rep_email', 'E-mail do representante'], ['mandato_fim', 'Fim do mandato', 'date'],
  ['licenca_versao', 'Licença de uso: versão do termo aceito'], ['licenca_aceite_em', 'Licença: data do aceite', 'date'], ['licenca_ate', 'Licença: válida até', 'date']];
function entData(v) { return v ? String(v).slice(8, 10) + '/' + String(v).slice(5, 7) + '/' + String(v).slice(0, 4) : ''; }
function entAvisos(z) {
  var hoje = new Date().toISOString().slice(0, 10), em60 = new Date(Date.now() + 60 * 864e5).toISOString().slice(0, 10), l = [];
  if (z.situacao === 'suspensa') l.push(['Entidade suspensa', 'Os acessos da entidade estão bloqueados desde ' + entData(z.suspensa_em) + '. Nada foi apagado.']);
  if (!z.licenca_aceite_em) l.push(['Licença de uso não registrada', 'Registre a versão do termo e a data do aceite.']);
  else if (z.licenca_ate && z.licenca_ate < hoje) l.push(['Licença de uso vencida', 'Venceu em ' + entData(z.licenca_ate) + '.']);
  else if (z.licenca_ate && z.licenca_ate <= em60) l.push(['Licença de uso perto do fim', 'Vale até ' + entData(z.licenca_ate) + '.']);
  if (z.mandato_fim && z.mandato_fim < hoje) l.push(['Mandato do representante encerrado', 'Terminou em ' + entData(z.mandato_fim) + '. Confira quem responde pela entidade e revise os acessos.']);
  else if (z.mandato_fim && z.mandato_fim <= em60) l.push(['Mandato do representante perto do fim', 'Termina em ' + entData(z.mandato_fim) + '. Depois da troca de diretoria, revise os acessos.']);
  return l.map(function (a) { return '<div class="wait"><div><b>' + a[0] + '</b><br><span class="muted">' + a[1] + '</span></div></div>'; }).join('');
}
/* Módulos contratados pela cidade (script 65). Só a plataforma liga e desliga; a entidade apenas vê. */
function modSit(m) { return !m.contratado ? ['d', 'Não contratado'] : m.valendo ? ['a', 'Contratado' + (m.ate ? ' até ' + entData(m.ate) : '')] : ['p', 'Vencido em ' + entData(m.ate)]; }
function modBloco(R) {
  var M = R.mods; if (!M || !M.modulos || !M.modulos.length) return '';
  return '<div class="stack" id="modBox" style="gap:10px;border-top:1px solid var(--line);padding-top:14px"><h3 style="margin:0">Módulos</h3><p class="muted" style="margin:0">' + (M.pode_editar ? 'Recursos extras, contratados à parte por cidade. Só você liga e desliga.' : 'Recursos extras contratados para esta cidade. Para contratar um módulo, fale com a administração do Circuito.') + '</p>' +
    M.modulos.map(function (m) { var t = modSit(m);
      return '<div class="prize" style="flex-wrap:wrap;gap:8px"><div><b>' + esc(m.nome) + '</b> <span class="tag ' + t[0] + '">' + t[1] + '</span><br><span class="muted">' + esc(m.descricao) + (m.contratado && m.desde ? ' Desde ' + entData(m.desde) + '.' : '') + '</span></div>' +
        (M.pode_editar ? '<div class="btns" style="align-items:flex-end"><label class="f" style="margin:0">Válido até (opcional)<input type="date" data-modate="' + esc(m.id) + '" value="' + esc(m.ate || '') + '"></label>' +
          '<button class="btn sm" type="button" data-modon="' + esc(m.id) + '">' + (m.contratado ? 'Salvar validade' : 'Marcar como contratado') + '</button>' +
          (m.contratado ? '<button class="btn sm ghost" type="button" data-modoff="' + esc(m.id) + '">Desligar</button>' : '') + '</div>' : '') + '</div>'; }).join('') + '</div>';
}
function modLiga() {
  var box = $('modBox'); if (!box) return;
  var salva = function (id, ativo) { var d = box.querySelector('[data-modate="' + id + '"]');
    rpc('adm_modulo_salvar', { p_modulo: id, p_ativo: ativo, p_desde: null, p_ate: ativo && d && d.value ? d.value : null }).then(function () { ui.entCad = null; ui.plat = null; MODS = null; modCarrega(); toast(ativo ? 'Módulo salvo.' : 'Módulo desligado.', 'ok'); entCadLiga(); }).catch(function (x) { toast(x.message, 'bad'); }); };
  [].forEach.call(box.querySelectorAll('[data-modon]'), function (b) { b.onclick = function () { salva(b.getAttribute('data-modon'), true); }; });
  [].forEach.call(box.querySelectorAll('[data-modoff]'), function (b) { var arm = false; b.onclick = function () { if (!arm) { arm = true; b.textContent = 'Confirmar: desligar'; return; } salva(b.getAttribute('data-modoff'), false); }; });
}
function entCadPinta() {
  var box = $('entCad'), R = ui.entCad; if (!box || !R) return;
  var z = R.entidade || {}, tem = !!R.entidade, pode = R.pode_editar;
  var cab = '<h2 style="margin-bottom:0">Entidade organizadora de ' + esc(CIDX.nome) + '</h2>';
  if (!pode) {
    box.innerHTML = cab + (tem ? entAvisos(z) + '<p class="muted" style="margin:0">Estes são os dados da entidade no Circuito. Para corrigir algum, fale com a administração da plataforma.</p>' +
      (z.logo ? '<img src="' + esc(z.logo) + '" alt="Logotipo da entidade" style="max-width:140px;max-height:90px;align-self:flex-start">' : '') +
      '<div>' + ENT_CAMPOS.map(function (c) { var v = c[2] ? entData(z[c[0]]) : c[0] === 'rep_whatsapp' ? fone(z[c[0]]) : z[c[0]]; return v ? '<div class="prize"><div><span class="muted">' + c[1] + '</span><br><b>' + esc(v) + '</b></div></div>' : ''; }).join('') + '</div>'
      : '<p class="muted" style="margin:0">A entidade desta cidade ainda não foi cadastrada pela administração da plataforma.</p>') + modBloco(R);
    return;
  }
  box.innerHTML = cab + '<p class="muted" style="margin:0">Uma entidade por cidade. Ela organiza o Circuito em ' + esc(CIDX.nome) + ' e faz o sorteio, com o painel completo desta cidade. O representante legal responde também pela operação e pelos dados dos participantes. Se a mesma entidade atua em outra cidade, o cadastro e a licença são feitos de novo lá.</p>' +
    (tem ? entAvisos(z) : '') +
    '<form class="stack" id="entF" style="gap:10px">' +
    ENT_CAMPOS.map(function (c) { return '<label class="f" for="ent_' + c[0] + '">' + c[1] + '<input type="' + (c[2] || (c[0].indexOf('email') >= 0 ? 'email' : 'text')) + '" id="ent_' + c[0] + '" maxlength="160" value="' + esc(z[c[0]] == null ? '' : z[c[0]]) + '"></label>'; }).join('') +
    '<label class="f" for="entLogo">Logotipo (opcional)<input type="file" id="entLogo" accept="image/*"></label>' + (z.logo ? '<img src="' + esc(z.logo) + '" alt="Logotipo atual" style="max-width:140px;max-height:90px;align-self:flex-start">' : '') +
    '<p class="err" id="entErr" role="alert"></p><div class="btns"><button class="btn sm" type="submit">' + (tem ? 'Salvar cadastro' : 'Cadastrar entidade') + '</button>' +
    (tem ? '<button class="btn sm ghost" type="button" id="entSit">' + (z.situacao === 'suspensa' ? 'Reativar a entidade' : 'Suspender a entidade') + '</button>' : '') + '</div></form>' +
    (tem ? '<p class="muted" style="margin:0">' + R.acessos + (R.acessos === 1 ? ' pessoa com acesso' : ' pessoas com acesso') + ' (em Configuração > Acessos e cidades). Suspender bloqueia todos os acessos da entidade na hora, sem apagar nada; só você pode suspender e reativar.</p>' : '') + modBloco(R);
  modLiga();
  var logoNovo;
  $('entLogo').onchange = function () {
    var f = this.files && this.files[0]; logoNovo = undefined; if (!f) return;
    var fr = new FileReader(); fr.onload = function () { var im = new Image(); im.onload = function () {
      var k = Math.min(1, 240 / Math.max(im.width, im.height)), c = document.createElement('canvas'); c.width = Math.round(im.width * k); c.height = Math.round(im.height * k);
      c.getContext('2d').drawImage(im, 0, 0, c.width, c.height); logoNovo = c.toDataURL('image/png'); if (logoNovo.length > 80000) { logoNovo = undefined; $('entErr').textContent = 'Logotipo grande demais. Use uma imagem mais simples.'; }
    }; im.src = fr.result; }; fr.readAsDataURL(f);
  };
  $('entF').addEventListener('submit', function (ev) {
    ev.preventDefault(); var d = {}; ENT_CAMPOS.forEach(function (c) { d[c[0]] = $('ent_' + c[0]).value.trim(); });
    if (logoNovo) d.logo = logoNovo;
    var b = this.querySelector('button[type=submit]'); b.disabled = true; $('entErr').textContent = '';
    rpc('adm_entidade_salvar', { p: d }).then(function () { ui.entCad = null; toast('Cadastro da entidade salvo.', 'ok'); entCadLiga(); })
      .catch(function (x) { b.disabled = false; $('entErr').textContent = x.message; });
  });
  if ($('entSit')) { var arm = false, para = z.situacao === 'suspensa' ? 'ativa' : 'suspensa'; $('entSit').onclick = function () {
    if (!arm) { arm = true; this.textContent = para === 'suspensa' ? 'Confirmar: bloquear todos os acessos da entidade' : 'Confirmar: liberar os acessos da entidade'; return; }
    rpc('adm_entidade_situacao', { p_situacao: para }).then(function () { ui.entCad = null; toast(para === 'suspensa' ? 'Entidade suspensa.' : 'Entidade reativada.', 'ok'); entCadLiga(); }).catch(function (x) { toast(x.message, 'bad'); });
  }; }
}
function entCadLiga() {
  if (!$('entCad')) return;
  if (ui.entCad) return entCadPinta();
  if (ui.entCadPed) return; ui.entCadPed = true;
  rpc('adm_entidade').then(function (r) { return rpc('adm_modulos').then(function (m) { r.mods = m; return r; }, function () { return r; }); }).then(function (r) { ui.entCadPed = false; ui.entCad = r; entCadPinta(); })
    .catch(function (x) { ui.entCadPed = false; if ($('entCad')) $('entCad').innerHTML = '<h2 style="margin-bottom:0">Entidade organizadora</h2><p class="muted" style="margin:0">' + (/adm_entidade|schema cache|function/i.test(x.message) ? 'O cadastro da entidade ainda não está ativo no banco. Rode o script 61-entidade-organizadora.sql.' : esc(x.message)) + '</p>'; });
}
/* Visão geral da plataforma (script 62): só para a administração da plataforma, em /adm/. Uma linha por cidade: entidade, licença, mandato e edição em andamento. */
function platEdicao(e) {
  if (!e) return ['d', 'Sem edição'];
  var hoje = new Date(Date.now() - 3 * 36e5).toISOString().slice(0, 10);
  if (e.aberta) return ['a', 'Carimbos liberados'];
  if (hoje < e.d1) return ['p', 'Programada'];
  if (hoje > e.d2) return ['d', 'Datas encerradas'];
  return ['p', 'Nas datas, carimbos bloqueados'];
}
function platAvisos(z) {
  var hoje = new Date().toISOString().slice(0, 10), em60 = new Date(Date.now() + 60 * 864e5).toISOString().slice(0, 10), l = [];
  if (!z) return [['d', 'Sem entidade cadastrada']];
  if (z.situacao === 'suspensa') l.push(['d', 'Suspensa']);
  if (!z.licenca_aceite_em) l.push(['p', 'Licença não registrada']);
  else if (z.licenca_ate && z.licenca_ate < hoje) l.push(['d', 'Licença vencida em ' + entData(z.licenca_ate)]);
  else if (z.licenca_ate && z.licenca_ate <= em60) l.push(['p', 'Licença vence em ' + entData(z.licenca_ate)]);
  if (z.mandato_fim && z.mandato_fim < hoje) l.push(['d', 'Mandato encerrado em ' + entData(z.mandato_fim)]);
  else if (z.mandato_fim && z.mandato_fim <= em60) l.push(['p', 'Mandato termina em ' + entData(z.mandato_fim)]);
  return l;
}
function rPlataforma() {
  if (!ui.plat) {
    ui.plat = { l: null, erro: '' };
    rpc('adm_plataforma').then(function (r) { ui.plat.l = (r && r.cidades) || []; if (ui.admAba === 'plataforma') rPlataforma(); })
      .catch(function (x) { ui.plat.l = []; ui.plat.erro = /adm_plataforma|schema cache|function/i.test(x.message) ? 'A visão geral ainda não está ativa no banco. Rode o script 62-visao-geral-da-plataforma.sql.' : x.message; if (ui.admAba === 'plataforma') rPlataforma(); });
  }
  var L = ui.plat.l, n = function (v) { return Number(v || 0).toLocaleString('pt-BR'); }, tag = function (t) { return '<span class="tag ' + t[0] + '">' + esc(t[1]) + '</span>'; };
  /* Cidade com a Liquida contratada e edição sem carimbos nem prêmios: a edição é a vitrine de ofertas, então os números esperados são os dela. */
  var soLiq = function (c) { var e = c.edicao; if (c.id === CID && data && data.edicao && data.edicao.tipo) return data.edicao.tipo === 'liquida'; return (c.modulos || []).some(function (m) { return m.id === 'liquida' && m.valendo; }) && !(e && (Number(e.carimbos) || Number(e.premios))); };
  var liqLin = function (c) { return c.id === CID ? '<span id="platLiq">Vitrine de ofertas: carregando…</span>' : 'Edição com a vitrine de ofertas: os números estão no painel da cidade.'; };
  var corpo = '';
  if (ui.plat.erro) corpo = '<div class="card"><div class="wait"><div>' + esc(ui.plat.erro) + '</div></div></div>';
  else if (!L) corpo = '<div class="card"><p class="muted" style="margin:0">Carregando…</p></div>';
  else {
    var ents = L.filter(function (c) { return c.entidade; }), abertas = L.filter(function (c) { return c.edicao && c.edicao.aberta; }).length;
    var pend = L.reduce(function (t, c) { return t + (c.entidade ? platAvisos(c.entidade).length : 0); }, 0);
    corpo = '<div class="tiles"><div class="tile"><b>' + L.length + '</b><span>' + (L.length === 1 ? 'cidade' : 'cidades') + '</span></div><div class="tile"><b>' + ents.filter(function (c) { return c.entidade.situacao === 'ativa'; }).length + '</b><span>entidades ativas</span></div>' +
      '<div class="tile"><b>' + abertas + '</b><span>' + (abertas === 1 ? 'edição com carimbos liberados' : 'edições com carimbos liberados') + '</span></div><div class="tile"><b>' + pend + '</b><span>' + (pend === 1 ? 'aviso de entidade' : 'avisos de entidades') + '</span></div></div>' +
      L.map(function (c) {
        var z = c.entidade, e = c.edicao, link = c.id === CID ? '<button class="btn sm ghost" type="button" data-ir="inicio">Abrir painel</button>' : (CIDADES[c.id] || c.id === 'sao-borja') ? '<a class="btn sm ghost" style="text-decoration:none" href="' + basede(c.id) + '/adm/">Abrir painel</a>' : '<span class="muted">sem endereço no site</span>';
        return '<div class="card stack plat"><div class="headrow"><h2 style="margin-bottom:0;font-size:20px">' + esc(c.nome) + '/' + esc(c.uf) + '</h2>' + (c.ativa ? '' : '<span class="tag p">em preparação</span>') + link + '</div>' +
          '<div class="grid2"><div><h3 style="margin:0 0 4px">Entidade</h3>' + (z ? '<b>' + esc(z.nome) + '</b> ' + (z.situacao === 'ativa' ? '<span class="tag a">Ativa</span>' : '') + platAvisos(z).map(tag).join(' ') +
              '<br><span class="muted">' + esc(z.razao_social) + '<br>' + esc(z.rep_nome) + ', ' + esc(z.rep_cargo) + ' · ' + esc(fone(z.rep_whatsapp)) +
              '<br>Licença ' + (z.licenca_aceite_em ? esc(z.licenca_versao || '') + (z.licenca_ate ? ', até ' + entData(z.licenca_ate) : ', sem data de término') : 'não registrada') + ' · mandato ' + (z.mandato_fim ? 'até ' + entData(z.mandato_fim) : 'sem data') +
              '<br>' + c.acessos + (c.acessos === 1 ? ' pessoa com acesso' : ' pessoas com acesso') + '</span>'
            : platAvisos(null).map(tag).join(' ') + '<br><span class="muted">Abra o painel da cidade e vá em Configuração > Cadastro da entidade.</span>') + '</div>' +
          '<div><h3 style="margin:0 0 4px">Edição em andamento</h3>' + (e ? '<b>' + esc(e.nome) + '</b> ' + tag(platEdicao(e)) + '<br><span class="muted">' + dm(e.d1) + ' a ' + dm(e.d2) + ' · ' + n(c.lojas) + (c.lojas === 1 ? ' loja ativa' : ' lojas ativas') + (c.lojas_pendentes ? ' (' + c.lojas_pendentes + ' aguardando aprovação)' : '') +
              (soLiq(c) ? '<br>' + liqLin(c)
                : '<br>' + n(e.circularam) + ' pessoas circularam · ' + n(e.carimbos) + ' carimbos · ' + n(e.compras) + ' compras · ' + n(e.cupons) + ' cupons' +
                  '<br>Sorteio: ' + (e.premios ? e.sorteados + ' de ' + e.premios + (e.premios === 1 ? ' prêmio sorteado' : ' prêmios sorteados') : 'nenhum prêmio montado')) + '</span>'
            : tag(platEdicao(null)) + '<br><span class="muted">' + n(c.lojas) + (c.lojas === 1 ? ' loja ativa' : ' lojas ativas') + (soLiq(c) ? '<br>' + liqLin(c) : '') + '</span>') +
            '<br><span class="muted">' + n(c.participantes) + (c.participantes === 1 ? ' participante cadastrado' : ' participantes cadastrados') + ' · ' + c.encerradas + (c.encerradas === 1 ? ' edição encerrada' : ' edições encerradas') + '</span></div></div>' +
          (c.modulos && c.modulos.length ? '<div><h3 style="margin:0 0 4px">Módulos</h3>' + c.modulos.map(function (m) { var t = modSit(m); return '<b>' + esc(m.nome) + '</b> <span class="tag ' + t[0] + '">' + t[1] + '</span>' + (m.interesse_em && !m.valendo ? ' <span class="tag p">Pediu informações em ' + entData(String(m.interesse_em).slice(0, 10)) + '</span>' : ''); }).join(' &nbsp; ') + '</div>' : '') + '</div>';
      }).join('');
  }
  view.innerHTML = '<div class="stack"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('plataforma') +
    '<div class="headrow"><p class="muted" style="margin:0">Todas as cidades da plataforma. Só você vê esta tela.</p><button class="btn sm ghost" type="button" id="platRef">Atualizar</button></div>' + corpo + '</div>';
  $('out').onclick = sair; ligaAdmAbas();
  $('platRef').onclick = function () { ui.plat = null; ui.liqK = null; rPlataforma(); };
  platLiqPinta();
}
/* Visão geral: números da vitrine de ofertas (Liquida) da cidade aberta, os mesmos do cartão da Liquida no Início. */
function platLiqPinta() {
  var el = $('platLiq'); if (!el) return;
  var pinta = function (K) {
    var t = K.A.totais, f = liqFase(K.A.ajustes), p = [liqNum(t.lojas) + (t.lojas === 1 ? ' loja com ofertas' : ' lojas com ofertas'), liqNum(t.aprovadas) + (t.aprovadas === 1 ? ' oferta na vitrine' : ' ofertas na vitrine'), liqNum(t.ver) + ' visualizações'];
    if (t.guardadas) p.splice(2, 0, liqNum(t.guardadas) + ' ' + liqGdTxt(t));
    if (K.R && K.R.total) p.push(liqNum(K.R.total) + (K.R.total === 1 ? ' reserva' : ' reservas'));      /* a vitrine não reserva mais: o número só aparece enquanto houver reserva antiga */
    if (K.R || K.M) p.push(liqReais(liqMovimento(K.R, K.M)) + ' movimentado');
    el.innerHTML = 'Vitrine de ofertas <span class="pill ' + f.cor + '">' + f.txt + '</span><br>' + p.join(' · ');
  };
  if (ui.liqK && Date.now() - ui.liqK.em < 60000) return pinta(ui.liqK);
  if (ui.liqKPed) return; ui.liqKPed = true;
  var nada = function () { return null; };
  Promise.all([admLiquida(), rpc('adm_reservas').catch(nada), rpc('adm_vendas').catch(nada)]).then(function (v) {
    ui.liqKPed = false; ui.liqK = { em: Date.now(), A: v[0], R: v[1], M: v[2] }; if ($('platLiq')) pinta(ui.liqK);
  }, function () { ui.liqKPed = false; if ($('platLiq')) $('platLiq').textContent = 'Vitrine de ofertas: os números estão no painel da cidade, em Liquida.'; });
}
/* Lista das cidades (só a plataforma vê). Se o banco ainda não tiver o script 55, o cartão fica escondido. */
function cidadesLiga() {
  var c = $('cidCard'); if (!c || !ehPlataforma()) return;
  var pinta = function (l) {
    if (!$('cidL')) return;
    $('cidL').innerHTML = l.map(function (x) {
      return '<div class="prize"><div><b>' + esc(x.nome) + '/' + esc(x.uf) + '</b>' + (x.id === CID ? ' <span class="tag">este painel</span>' : '') + (x.ativa ? '' : ' <span class="tag">em preparação</span>') +
        '<br><span class="muted">' + esc(x.entidades || 'sem entidade') + ' · ' + x.lojas + (x.lojas === 1 ? ' loja' : ' lojas') + ' · ' + x.participantes + (x.participantes === 1 ? ' participante' : ' participantes') + ' · ' + (x.edicao ? 'edição: ' + esc(x.edicao) : 'sem edição') + ' · ' + x.organizadores + (x.organizadores === 1 ? ' organizador' : ' organizadores') + '</span></div>' +
        (x.id === CID ? '' : (CIDADES[x.id] || x.id === 'sao-borja' ? '<a class="btn sm ghost" style="text-decoration:none" href="' + basede(x.id) + '/adm/">Abrir painel</a>' : '<span class="muted">sem endereço no site</span>')) + '</div>';
    }).join('');
    $('cidCard').hidden = false;
  };
  if (ui.cids) pinta(ui.cids);
  if (!ui.cidsPedido) { ui.cidsPedido = true; rpc('adm_cidades').then(function (l) { ui.cids = l || []; pinta(ui.cids); }).catch(function () {}); }
}
function admOnde() { var a = ui.admAba || 'painel'; return a === 'painel' ? (ui.admSec || 'inicio') : a; }
function admPend() {
  if (ADM_EXTRAS || !data || !data.totais) return {};
  var ps = data.premios || [];
  return { lojas: (data.totais.lojas_pendentes || 0) + (ui.dadosPed || []).length + (ui.senhaPed || []).length, recados: ui.recN || 0, alertas: ehPlataforma() ? ui.alN || 0 : 0, experiencias: ui.expPend || 0,
    premios: ps.filter(function (p) { return p.situacao === 'pendente'; }).length + ps.filter(function (p) { return p.alteracao_em; }).length,
    liquida: modTem('liquida') ? liqPendN() : 0 };
}
function admMini() { try { return localStorage.getItem('cc-adm-mini') === '1'; } catch (e) { return false; } }
function admNavTira() { var n = $('admNav'); if (n) n.parentNode.removeChild(n); var v = $('admVeu'); if (v) v.parentNode.removeChild(v); document.body.classList.remove('admnav', 'admnav-mini', 'admnav-open'); }
function admNav() {
  var nav = $('admNav'), onde = admOnde(), P = admPend(), cfgAberta = ui.admCfg || ADM_CFG.indexOf(onde) >= 0;
  if (!nav) {
    nav = document.createElement('aside'); nav.id = 'admNav'; nav.setAttribute('aria-label', 'Menu da administração'); document.body.appendChild(nav);
    var veu = document.createElement('div'); veu.id = 'admVeu'; veu.onclick = function () { document.body.classList.remove('admnav-open'); }; document.body.appendChild(veu);
  }
  document.body.classList.add('admnav'); document.body.classList.toggle('admnav-mini', admMini());
  var it = function (k) { return '<button type="button" class="ami" data-adm="' + (ADM_ABA[k] ? k : 'painel') + '" data-ir="' + k + '" title="' + ADM_TIT[k] + '"' + (onde === k || (k === 'plataforma' && onde === 'comparageral') ? ' aria-current="page"' : '') + '><svg viewBox="0 0 24 24" aria-hidden="true">' + ADM_ICO[k] + '</svg><span>' + ADM_TIT[k] + '</span>' + (P[k] ? '<i class="amn">' + P[k] + '</i>' : '') + '</button>'; };
  nav.innerHTML = '<div class="amtopo"><b>Circuito do Comércio<small>' + (ehPlataforma() ? 'Administração' + (ADM_EXTRAS ? ' da Liquida' : '') : 'Painel da entidade') + '</small></b><button type="button" id="admRec" aria-label="' + (admMini() ? 'Abrir o menu' : 'Recolher o menu') + '" title="' + (admMini() ? 'Abrir o menu' : 'Recolher o menu') + '">' + (admMini() ? '»' : '«') + '</button></div><div class="amrol">' +
    (ADM_EXTRAS ? it('liquida') + it('testes')
      : (ehPlataforma() && PAGINA === 'adm' ? it('plataforma') : '') +
        ADM_GRUPOS.map(function (g) { var n = g[2].reduce(function (t, k) { return t + (P[k] || 0); }, 0);
          return '<button type="button" class="ami" data-adm="' + (ADM_ABA[g[2][0]] ? g[2][0] : 'painel') + '" data-ir="' + g[2][0] + '" title="' + g[1] + '"' + (g[2].indexOf(onde) >= 0 ? ' aria-current="page"' : '') + '><svg viewBox="0 0 24 24" aria-hidden="true">' + ADM_ICO[g[0]] + '</svg><span>' + g[1] + '</span>' + (n ? '<i class="amn">' + n + '</i>' : '') + '</button>'; }).join('') +
        (modTem('liquida') ? '<p class="amg">Módulos</p>' + it('liquida') : '') +      /* o que é contratado à parte fica com o seu título */
        '<button type="button" class="ami amcfg" data-adm="painel" data-ir="datas" title="Configuração"' + (admBloco(onde) ? ' aria-current="page"' : '') + '><svg viewBox="0 0 24 24" aria-hidden="true">' + ADM_ICO.config + '</svg><span>Configuração</span></button>') +
    '</div><div class="ampe"><span>' + (BASE || (data && data.eu && data.eu.papel !== 'adm') ? 'Organização · ' + esc(CIDX.nome) : 'Organizador') + '</span>' + (ehPlataforma() ? '' : '<button type="button" id="admSenhaEu">Senha</button>') + '<button type="button" id="admSair">Sair</button></div>';
  Array.prototype.forEach.call(nav.querySelectorAll('[data-ir]'), function (b) { b.onclick = function () { admIr(b.dataset.ir); }; });
  $('admRec').onclick = function () { if (document.body.classList.contains('admnav-open')) { document.body.classList.remove('admnav-open'); return; } try { localStorage.setItem('cc-adm-mini', admMini() ? '0' : '1'); } catch (e) {} admNav(); };
  if ($('admCfg')) $('admCfg').onclick = function () { if (admMini() && !document.body.classList.contains('admnav-open')) { try { localStorage.setItem('cc-adm-mini', '0'); } catch (e) {} ui.admCfg = true; } else ui.admCfg = !cfgAberta; admNav(); };
  $('admSair').onclick = sair; if ($('admSenhaEu')) $('admSenhaEu').onclick = abrirSenhaStaff;
  if ($('admMenu')) $('admMenu').classList.toggle('tem', Object.keys(P).some(function (k) { return P[k] > 0; }));
  if ($('admAt')) $('admAt').innerHTML = admAtencao();
}
function admIr(k) {
  document.body.classList.remove('admnav-open');
  if (k === 'liquida-res' || k === 'liquida-ges') {      /* as duas partes da tela da Liquida: trocar de parte não refaz a consulta */
    ui.liqParte = k.slice(8); k = 'liquida';
    if (ui.admAba === 'liquida' && ui.liqA) { rLiqAdm(); window.scrollTo(0, 0); return; }
  }
  var era = ui.admAba || 'painel';
  if (!ADM_ABA[k]) {
    ui.admAba = 'painel'; ui.admSec = k;
    if (era === 'painel' && view.querySelector('[data-sec]')) { admSecAplica(); admNav(); if (k === 'experiencias') abrirExperiencias(); } else render();
  } else {
    ui.admAba = k;
    if (k === 'relatorios' && !ui.rep) ui.rep = { k: 'crm', f: {}, rows: null };
    if (k === 'alertas') ui.alertas = null;
    if (k === 'historico') ui.hist = null;
    if (k === 'sorteio') ui.sor = null;
    if (k === 'sorteiolojas') ui.sl = null;
    if (k === 'plataforma') ui.plat = null;
    if (k === 'comparativo') ui.cmp = null;
    if (k === 'comparageral') ui.cmpG = null;
    if (k === 'resultados' || k === 'indicadores') { ui.res = null; if (k === 'indicadores') ui.resSeg = null; }
    if (k === 'recados') ui.recA = null;
    if (k === 'liquida') ui.liqA = null;
    if (k === 'testes') ui.testes = null;
    render();
  }
  window.scrollTo(0, 0);
}
/* Na tela "painel" todos os quadros são montados de uma vez; aqui só aparece o da seção escolhida. */
function admSecAplica() {
  var sec = ui.admSec || 'inicio', bl = admBloco(sec), juntas = bl ? admBlocoSecs(bl) : [sec];      /* na Configuração, as seções do bloco aparecem juntas */
  Array.prototype.forEach.call(view.querySelectorAll('[data-sec]'), function (el) { el.classList.toggle('sec-off', juntas.indexOf(el.dataset.sec) < 0); });
  Array.prototype.forEach.call(view.querySelectorAll('.gsec'), function (g) { g.classList.toggle('sec-off', !g.querySelector(':scope > [data-sec]:not(.sec-off)')); });
  if ($('admTit')) $('admTit').textContent = admTitulo(sec);
  admSubPinta();
  if (sec === 'lojas') { admClassePinta(); admAssocPinta(); }
  if (sec === 'inicio') { admNaPinta(); liqCardPinta(); }
  if (bl && sec !== juntas[0]) { var alvo = view.querySelector('[data-sec="' + sec + '"]'); if (alvo && alvo.scrollIntoView) try { alvo.scrollIntoView({ block: 'start' }); } catch (e) {} }   /* atalho para uma seção do meio do bloco */
  limitarLinhas(12);   /* as tabelas só têm altura para medir depois de aparecer */
}
function admAtencao() {
  var P = admPend(), sem = (data && data.sem_premio) || 0, ls = [];
  var l = function (n, um, varios, cor, k, acao) { if (n) ls.push('<div class="amat"><i class="' + cor + '"></i><span>' + (n === 1 ? um : n + ' ' + varios) + '</span><button class="link" type="button" data-ir="' + k + '">' + acao + '</button></div>'); };
  l(data.totais.lojas_pendentes || 0, '1 loja aguardando aprovação', 'lojas aguardando aprovação', 'r', 'lojas', 'Ver lojas');
  l((ui.senhaPed || []).length, '1 loja esqueceu a senha e pediu uma nova', 'lojas esqueceram a senha e pediram uma nova', 'r', 'lojas', 'Gerar senha');
  l((ui.dadosPed || []).length, '1 loja pediu para alterar os dados do cadastro', 'lojas pediram para alterar os dados do cadastro', 'y', 'lojas', 'Ver pedidos');
  l(P.premios, '1 brinde ou vale para aceitar', 'brindes e vales para aceitar', 'r', 'premios', 'Ver prêmios');
  l(P.experiencias, '1 experiência para aceitar', 'experiências para aceitar', 'r', 'experiencias', 'Ver');
  l(P.recados, '1 mensagem de loja sem leitura', 'mensagens de lojas sem leitura', 'y', 'recados', 'Responder');
  l(P.alertas, '1 alerta para conferir', 'alertas para conferir', 'y', 'alertas', 'Ver alertas');
  l(P.liquida, '1 item da Liquida para conferir', 'itens da Liquida para conferir', 'y', 'liquida-ges', 'Conferir');
  l(sem, '1 item aceito ainda fora dos prêmios', 'itens aceitos ainda fora dos prêmios', 'g', 'premios', 'Montar prêmio');
  return '<h2>Precisa da sua atenção</h2>' + (ls.length ? ls.join('') : '<p class="muted" style="margin:0">Tudo em dia. Nada esperando por você agora.</p>');
}
/* Lojas que esqueceram a senha: um clique gera a provisória e outro abre o WhatsApp da loja com a mensagem pronta. */
function admSenhas(forcar) {
  admSenhasDesenha();
  if (!forcar && ui.senhaPedEm && Date.now() - ui.senhaPedEm < 60000) return;
  ui.senhaPedEm = Date.now();
  rpc('adm_senha_pedidos').then(function (l) { ui.senhaPed = l || []; admSenhasDesenha(); admNav(); }).catch(function () {});
}
function admSenhasDesenha() {
  var box = $('admSenhas'), L = ui.senhaPed || [], G = ui.senhaGer || {}; if (!box) return;
  var feitas = Object.keys(G).map(function (k) { return G[k]; });
  box.innerHTML = !L.length && !feitas.length ? '' : '<div class="wait" style="display:block"><b>' + (L.length ? (L.length === 1 ? '1 loja esqueceu a senha' : L.length + ' lojas esqueceram a senha') : 'Senha provisória gerada') + '</b>' +
    feitas.map(function (x) { var msg = 'Olá! Aqui é a organização do Circuito do Comércio. A senha provisória do painel da ' + x.nome + ' é ' + x.senha + '. Entre com o CNPJ e essa senha e troque em "Meus dados".';
      return '<div class="prize"><div><b>' + esc(x.nome) + '</b> <span class="muted">· ' + esc(x.codigo) + '</span><br>Senha provisória: <b class="provis">' + esc(x.senha) + '</b><br><span class="muted">Mande só para o telefone cadastrado da loja' + (x.contato ? ': ' + esc(x.contato) : ' (esta loja não tem telefone cadastrado)') + '. Ela some desta tela ao sair daqui.</span></div>' +
        (x.contato ? '<a class="btn sm" style="background:var(--pine);text-decoration:none" target="_blank" rel="noopener" href="' + esc(waLink(x.contato, msg)) + '">Enviar pelo WhatsApp</a>' : '') + '</div>'; }).join('') +
    L.map(function (x, i) { return '<div class="prize"><div><b>' + esc(x.nome) + '</b> <span class="muted">· ' + esc(x.codigo) + ' · pediu em ' + dia(x.em) + ' às ' + hhmm(x.em) + '</span><br><span class="muted">' + esc(x.responsavel || '') + (x.contato ? ' · ' + esc(x.contato) : ' · sem telefone cadastrado') + '</span></div>' +
      '<button class="btn sm" type="button" data-sger="' + i + '">Gerar senha provisória</button><button class="link" type="button" data-sign="' + i + '">Ignorar</button></div>'; }).join('') +
    (L.length ? '<p class="muted" style="margin:8px 0 0">Qualquer pessoa que saiba o CNPJ consegue fazer este pedido. Por isso a senha vai só para o telefone que a loja cadastrou; se o pedido parecer estranho, ignore.</p>' : '') + '</div>';
  Array.prototype.forEach.call(box.querySelectorAll('[data-sger]'), function (b) { b.onclick = function () { var x = L[+b.dataset.sger]; b.disabled = true;
    rpc('adm_loja_senha_provisoria', { p_loja: x.loja }).then(function (senha) { if (!/^\d{6}$/.test(String(senha))) throw new Error('A senha foi gerada, mas não voltou para a tela. Gere de novo.'); ui.senhaGer = ui.senhaGer || {}; ui.senhaGer[x.loja] = { nome: x.nome, codigo: x.codigo, contato: x.contato, senha: String(senha) }; ui.senhaPed = L.filter(function (y) { return y !== x; }); admSenhasDesenha(); admNav(); toast('Senha provisória gerada.', 'ok'); })
      .catch(function (e) { toast(e.message, 'bad'); admSenhas(true); }); }; });
  Array.prototype.forEach.call(box.querySelectorAll('[data-sign]'), function (b) { b.onclick = function () { var x = L[+b.dataset.sign]; b.disabled = true;
    rpc('adm_senha_pedido_ignorar', { p_loja: x.loja }).then(function () { ui.senhaPed = L.filter(function (y) { return y !== x; }); admSenhasDesenha(); admNav(); }).catch(function (e) { toast(e.message, 'bad'); admSenhas(true); }); }; });
}
/* Pedidos das lojas para mudar nome, CNPJ, responsável ou e-mail. */
function admDados(forcar) {
  admDadosDesenha();
  if (!forcar && ui.dadosPedEm && Date.now() - ui.dadosPedEm < 60000) return;
  ui.dadosPedEm = Date.now();
  rpc('adm_dados_pedidos').then(function (l) { ui.dadosPed = l || []; admDadosDesenha(); admNav(); }).catch(function () {});
}
function admDadosDesenha() {
  var box = $('admDados'), L = ui.dadosPed || []; if (!box) return;
  var campos = [['nome', 'Nome'], ['cnpj', 'CNPJ'], ['responsavel', 'Responsável'], ['email', 'E-mail']];
  box.innerHTML = !L.length ? '' : '<div class="wait" style="display:block"><b>' + (L.length === 1 ? '1 loja pediu para alterar os dados do cadastro' : L.length + ' lojas pediram para alterar os dados do cadastro') + '</b>' +
    L.map(function (x, i) {
      return '<div class="prize"><div><b>' + esc(x.atual.nome) + '</b> <span class="muted">· ' + esc(x.codigo) + ' · pedido em ' + dia(x.em) + ' às ' + hhmm(x.em) + '</span>' +
        campos.filter(function (c) { return (x.atual[c[0]] || '') !== (x.novo[c[0]] || ''); }).map(function (c) { var fm = c[0] === 'cnpj' ? function (v) { return cnpjTxt(v) || v; } : function (v) { return v; };
          return '<div class="dmud"><span>' + c[1] + '</span><s>' + esc(fm(x.atual[c[0]]) || 'em branco') + '</s><b>' + esc(fm(x.novo[c[0]]) || '') + '</b></div>'; }).join('') +
        '</div><button class="btn sm" type="button" data-dadok="' + i + '" style="background:var(--pine)">Aceitar</button><button class="link" type="button" data-dadno="' + i + '">Recusar</button></div>'; }).join('') +
    '<p class="muted" style="margin:8px 0 0">Ao aceitar, os dados novos passam a valer na hora. Se o CNPJ mudar, a loja passa a entrar no painel com o CNPJ novo e a mesma senha.</p></div>';
  var liga = function (sel, aceitar) { Array.prototype.forEach.call(box.querySelectorAll(sel), function (b) { b.onclick = function () {
    if (!aceitar && b.dataset.certo !== '1') { b.dataset.certo = '1'; b.textContent = 'Recusar: confirmar'; return; }
    b.disabled = true; var x = L[+(aceitar ? b.dataset.dadok : b.dataset.dadno)];
    rpc('adm_dados_pedido', { p_loja: x.loja, p_aceitar: aceitar }).then(function () { toast(aceitar ? 'Dados da loja atualizados.' : 'Pedido recusado.', 'ok'); ui.dadosPed = L.filter(function (y) { return y !== x; }); ui.dadosPedEm = 0; return aceitar ? refresh(true) : admDados(true); })
      .catch(function (e) { toast(e.message, 'bad'); admDados(true); });
  }; }); };
  liga('[data-dadok]', true); liga('[data-dadno]', false);
}
function admAbas(a) {
  admNav();
  var sub = admSubHtml();
  return '<div class="admtop"><button type="button" id="admMenu" aria-label="Abrir o menu">☰</button><h2 id="admTit">' + admTitulo(admOnde()) + '</h2></div>' +
    '<div class="admsub" id="admSub" role="navigation" aria-label="Telas deste item"' + (sub ? '' : ' hidden') + '>' + sub + '</div>';
}
function ligaAdmAbas() {
  recadosNovas();
  if ($('admMenu')) $('admMenu').onclick = function () { document.body.classList.add('admnav-open'); };
  Array.prototype.forEach.call(view.querySelectorAll('[data-ir]'), function (b) { b.onclick = function () { admIr(b.dataset.ir); }; });
  if ($('admAt')) $('admAt').onclick = function (e) { var b = e.target.closest ? e.target.closest('[data-ir]') : null; if (b) admIr(b.dataset.ir); };
  if (!ADM_EXTRAS && session && ehPlataforma() && (!ui.alNEm || Date.now() - ui.alNEm > 60000)) { ui.alNEm = Date.now();
    rpc('adm_alertas').then(function (l) { var n = alNovos(l).filter(function (x) { return x.nivel !== 'baixo'; }).length; if (n !== (ui.alN || 0)) { ui.alN = n; admNav(); } }).catch(function () {}); }
}

/* Colunas de cada relatório: [título, valor, é numérico?]. A mesma definição serve à tela e ao CSV. */
var REL_COLUNAS = {
  crm: [['Nome', function (r) { return r.nome; }], ['WhatsApp', function (r) { return fone(r.whatsapp); }], ['Cadastro', function (r) { return dia(r.criado_em); }],
        ['Visitas', function (r) { return r.visitas; }, 1], ['Compras', function (r) { return r.compras; }, 1], ['Carimbos', function (r) { return r.carimbos; }, 1], ['Cupons', function (r) { return r.cupons; }, 1],
        ['Último carimbo', function (r) { return r.ultimo ? dia(r.ultimo) + ' às ' + hhmm(r.ultimo) : ''; }], ['Lojas visitadas', function (r) { return r.lojas || ''; }],
        ['Lojas com compra', function (r) { return r.lojas_compra || ''; }], ['Prêmio', function (r) { return r.premio ? ord(r.premio) : ''; }], ['Termo aceito em', function (r) { return r.termo_em ? dia(r.termo_em) : ''; }]],
  carimbos: [['Data', function (r) { return dia(r.em); }], ['Hora', function (r) { return hhmm(r.em); }], ['Cliente', function (r) { return r.cliente; }], ['WhatsApp', function (r) { return fone(r.whatsapp); }],
             ['Loja', function (r) { return r.loja; }], ['Tipo', function (r) { return r.tipo === 'compra' ? 'Compra' : 'Visita'; }]],
  lojas: [['Loja', function (r) { return r.nome; }], ['Código', function (r) { return r.codigo; }], ['CNPJ', function (r) { return r.cnpj || ''; }], ['Responsável', function (r) { return r.responsavel || ''; }],
          ['E-mail', function (r) { return r.email || ''; }], ['Contato', function (r) { return r.contato || ''; }], ['Endereço', function (r) { return r.endereco || ''; }], ['Horário', function (r) { return r.horario || ''; }],
          ['Visitas', function (r) { return r.visitas; }, 1], ['Compras', function (r) { return r.compras; }, 1], ['Itens', function (r) { return r.vales; }, 1],
          ['Situação', function (r) { return SIT_LOJA[r.situacao]; }], ['No mapa', function (r) { return r.no_mapa ? 'Sim' : 'Não'; }]],
  cupons: [['Cupom', function (r) { return pad(r.numero); }], ['Nome', function (r) { return r.nome; }], ['WhatsApp', function (r) { return fone(r.whatsapp); }], ['Gerado em', function (r) { return dia(r.em); }],
           ['Situação', function (r) { return r.ordem ? 'Ganhou o ' + ord(r.ordem) : 'Concorrendo'; }], ['Lojas onde comprou', function (r) { return (r.compras || []).join(' · '); }]],
  itens: [['Loja', function (r) { return r.oferecido_por || ''; }], ['Item', function (r) { return r.valor == null ? (r.nome || 'Brinde') : 'Vale-compras de ' + brl(r.valor); }],
          ['Valor', function (r) { return r.valor == null ? '' : brl(r.valor); }], ['Situação', function (r) { return r.situacao === 'pendente' ? 'Aguardando aceite' : 'Aceito'; }],
          ['Prêmio', function (r) { return r.sorteio_ordem ? ord(r.sorteio_ordem) : 'Fora dos prêmios'; }], ['Cupom', function (r) { return r.numero ? pad(r.numero) : ''; }],
          ['Ganhador', function (r) { return r.ganhador || ''; }], ['Entregue em', function (r) { return r.entregue_em ? dia(r.entregue_em) : ''; }]]
};

/* Filtros da tela, por relatório. Cada um é [id, rótulo, tipo, opções?]. */
function relFiltros(k, f) {
  var sel = function (id, lab, opts, val) { return '<label class="f" for="' + id + '">' + lab + '<select id="' + id + '">' + opts.map(function (o) { return '<option value="' + o[0] + '"' + (String(val || '') === o[0] ? ' selected' : '') + '>' + o[1] + '</option>'; }).join('') + '</select></label>'; };
  var txt = function (id, lab, ph) { return '<label class="f" for="' + id + '">' + lab + '<input type="text" id="' + id + '" value="' + esc(f.busca || '') + '" placeholder="' + ph + '" autocomplete="off"></label>'; };
  var dt = function (id, lab, val) { return '<label class="f" for="' + id + '">' + lab + '<input type="date" id="' + id + '" value="' + esc(val || '') + '"></label>'; };
  var lojas = [['', 'Todas as lojas']].concat(data.lojas.map(function (l) { return [l.id, l.nome]; }));
  if (k === 'crm') return txt('rBusca', 'Nome ou WhatsApp', 'Ex.: Maria') +
    sel('rSeg', 'Perfil', [['', 'Todos'], ['compra', 'Fizeram alguma compra'], ['so_visita', 'Só visitaram'], ['com_cupom', 'Com cupom no sorteio'], ['premiado', 'Premiados']], f.seg) +
    sel('rMin', 'Carimbos', [['', 'Qualquer'], ['1', '1 ou mais'], ['3', '3 ou mais'], ['5', '5 ou mais']], f.min) +
    sel('rLoja', 'Visitaram a loja', lojas, f.loja);
  if (k === 'carimbos') return txt('rBusca', 'Cliente', 'Nome') + sel('rLoja', 'Loja', lojas, f.loja) +
    sel('rTipo', 'Tipo', [['', 'Visitas e compras'], ['visita', 'Só visitas'], ['compra', 'Só compras']], f.tipo) + dt('rDe', 'Desde', f.de) + dt('rAte', 'Até', f.ate);
  if (k === 'lojas') return txt('rBusca', 'Loja, CNPJ ou responsável', 'Ex.: Calçados') +
    sel('rSit', 'Situação', [['', 'Todas'], ['ativa', 'Ativas'], ['pendente', 'Aguardando aprovação'], ['desativada', 'Desativadas']], f.sit) +
    sel('rMapa', 'No mapa', [['', 'Todas'], ['sim', 'No mapa'], ['nao', 'Fora do mapa']], f.mapa);
  if (k === 'cupons') return txt('rBusca', 'Nome, WhatsApp ou cupom', 'Ex.: 0012') +
    sel('rSit', 'Situação', [['', 'Todos'], ['concorrendo', 'Concorrendo'], ['premiado', 'Premiados']], f.sit);
  return txt('rBusca', 'Loja ou item', 'Ex.: Calçados') +
    sel('rSit', 'Situação', [['', 'Todos'], ['pendente', 'Aguardando aceite'], ['livre', 'Aceitos fora de prêmio'], ['em_premio', 'Em prêmio'], ['entregue', 'Entregues']], f.sit);
}

/* Relatórios que não vêm do servidor são filtrados aqui, sobre os dados já carregados do painel. */
function relLinhasLocais(k, f) {
  var b = String(f.busca || '').toLowerCase(), has = function (s) { return String(s || '').toLowerCase().indexOf(b) >= 0; };
  if (k === 'lojas') return data.lojas.filter(function (l) {
    return (!f.sit || l.situacao === f.sit) && (!f.mapa || (f.mapa === 'sim') === !!l.no_mapa) && (!b || has(l.nome + ' ' + (l.cnpj || '') + ' ' + (l.responsavel || '') + ' ' + l.codigo)); });
  if (k === 'cupons') return data.cupons.map(function (c) {
    var s = data.sorteios.filter(function (x) { return x.ganhador && x.ganhador.numero === c.numero; })[0];
    return { numero: c.numero, nome: c.nome, whatsapp: c.whatsapp, em: c.em, ordem: s ? s.ordem : null, compras: s && s.ganhador.compras ? s.ganhador.compras : [] }; })
    .filter(function (c) { return (!f.sit || (f.sit === 'premiado' ? c.ordem != null : c.ordem == null)) && (!b || has(c.nome + ' ' + pad(c.numero) + ' ' + c.whatsapp)); });
  if (k === 'itens') return data.premios.filter(function (p) {
    var st = f.sit, ok = !st || (st === 'pendente' ? p.situacao === 'pendente' : st === 'livre' ? p.situacao !== 'pendente' && p.sorteio_ordem == null : st === 'em_premio' ? p.sorteio_ordem != null : st === 'entregue' ? !!p.entregue_em : true);
    return ok && (!b || has((p.oferecido_por || '') + ' ' + (p.nome || ''))); });
  return [];
}

function relTabela(R) {
  var cols = REL_COLUNAS[R.k];
  /* o CSV precisa sair da mesma fonte da tela: relatórios locais não usam R.rows */
  var linhas = REL_SERVIDOR[R.k] ? (R.rows || []) : relLinhasLocais(R.k, R.f || {});
  return [cols.map(function (c) { return c[0]; })].concat(linhas.map(function (r) { return cols.map(function (c) { return c[1](r); }); }));
}

function rRelatorios() {
  var R = ui.rep, e = data.edicao, f = R.f;
  var servidor = !!REL_SERVIDOR[R.k], linhas = servidor ? (R.rows || []) : relLinhasLocais(R.k, f);
  var cols = REL_COLUNAS[R.k];
  var tabela = '';
  if (servidor && R.rows == null) tabela = '<p class="muted" style="margin:0">Carregando…</p>';
  else if (!linhas.length) tabela = '<p class="muted" style="margin:0">Nenhum resultado com estes filtros.</p>';
  else tabela = '<div class="tw"><table><thead><tr>' + cols.map(function (c) { return '<th' + (c[2] ? ' class="n"' : '') + '>' + esc(c[0]) + '</th>'; }).join('') + '</tr></thead><tbody>' +
    linhas.slice(0, REL_MAX_TELA).map(function (r) { return '<tr>' + cols.map(function (c) { return '<td' + (c[2] ? ' class="n"' : '') + '>' + esc(c[1](r)) + '</td>'; }).join('') + '</tr>'; }).join('') + '</tbody></table></div>';
  var info = servidor && R.rows == null ? '' : linhas.length + (linhas.length === 1 ? ' resultado' : ' resultados') +
    (linhas.length > REL_MAX_TELA ? '. Mostrando os ' + REL_MAX_TELA + ' primeiros; o CSV traz todos.' : '') + (servidor && linhas.length >= 5000 ? ' Limite de 5.000 atingido: refine os filtros.' : '');
  view.innerHTML = '<div class="stack"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('relatorios') +
    '<div class="card stack"><div class="headrow"><h2 style="margin-bottom:0">Relatórios</h2><span class="pill">' + esc(e.nome) + '</span></div>' +
    '<div class="seg" role="group" aria-label="Escolha o relatório">' + Object.keys(REL_TITULO).map(function (k) { return '<button type="button" data-rel="' + k + '" aria-pressed="' + (R.k === k) + '">' + REL_TITULO[k] + '</button>'; }).join('') + '</div>' +
    '<div class="frow" id="relF">' + relFiltros(R.k, f) + '</div>' +
    '<div class="headrow"><p class="muted" style="margin:0">' + info + '</p><button class="btn sm" type="button" id="relCsv">Baixar CSV</button></div>' +
    tabela + '</div></div>';
  $('out').onclick = sair;
  ligaAdmAbas();
  Array.prototype.forEach.call(view.querySelectorAll('[data-rel]'), function (b) { b.onclick = function () { ui.rep = { k: b.dataset.rel, f: {}, rows: null }; render(); }; });
  Array.prototype.forEach.call(view.querySelectorAll('#relF input, #relF select'), function (el) {
    el.addEventListener('change', function () {
      Object.keys(REL_IDS).forEach(function (id) { var x = $(id); if (x) f[REL_IDS[id]] = x.value; });
      if (servidor) { R.rows = null; rRelatorios(); carregarRelatorio(R); } else rRelatorios();
    }); });
  $('relCsv').onclick = function () { if (servidor && R.rows == null) return; csv('relatorio-' + R.k + '-' + e.nome, relTabela(R)); };
  if (servidor && R.rows == null && !R.carregando) carregarRelatorio(R);
}

function carregarRelatorio(R) {
  var f = R.f, chave = JSON.stringify([R.k, f]), p;
  R.chave = chave; R.carregando = true;
  if (R.k === 'crm') p = rpc('adm_crm', { p_busca: f.busca || null, p_segmento: f.seg || null, p_loja: f.loja || null, p_min: f.min ? +f.min : null });
  else p = rpc('adm_carimbos', { p_loja: f.loja || null, p_tipo: f.tipo || null, p_de: f.de || null, p_ate: f.ate || null, p_busca: f.busca || null });
  p.then(function (rows) { R.carregando = false; if (ui.rep !== R || R.chave !== chave) return; R.rows = rows || []; if (ui.admAba === 'relatorios') rRelatorios(); })
   .catch(function (x) { R.carregando = false; if (ui.rep !== R || R.chave !== chave) return; R.rows = []; toast(x.message, 'bad'); if (ui.admAba === 'relatorios') rRelatorios(); });
}


/* ---------- administração: alertas de fraude ---------- */
/* ====================== Resultados da edição (análises) ====================== */
var RES_COR = { visitas: '#2f6fb5', compras: '#f0532d' };   /* par conferido para daltonismo; o texto nunca usa estas cores */
function resPct(a, b) { return b ? Math.round(a / b * 100) + '%' : '0%'; }
function resDia(d) { var x = new Date(d + 'T12:00:00'); return ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'][x.getDay()] + ' ' + d.slice(8, 10) + '/' + d.slice(5, 7); }
function resLegenda() { return '<div class="rleg"><span><i style="background:' + RES_COR.visitas + '"></i>Visitas</span><span><i style="background:' + RES_COR.compras + '"></i>Compras</span></div>'; }
/* barras deitadas, uma série: [rótulo, valor, texto ao lado] */
function resBarras(linhas, cor) {
  var max = Math.max.apply(null, linhas.map(function (l) { return l[1]; }).concat([1]));
  return '<div class="rbar">' + linhas.map(function (l) { return '<div class="rbl"><span>' + esc(l[0]) + '</span><div class="rbt" data-tip="' + esc(l[0] + ': ' + l[1]) + '"><i style="width:' + Math.max(l[1] ? 1.5 : 0, l[1] / max * 100) + '%;background:' + (cor || RES_COR.visitas) + '"></i></div><b>' + l[2] + '</b></div>'; }).join('') + '</div>';
}
/* colunas por hora, duas séries lado a lado; os dias usam a mesma escala para poder comparar */
function resHoras(horas, dia, max) {
  var hs = horas.filter(function (h) { return h.dia === dia; }), de = 24, ate = 0, m = {};
  horas.forEach(function (h) { de = Math.min(de, h.hora); ate = Math.max(ate, h.hora); });
  hs.forEach(function (h) { m[h.hora] = h; });
  var pico = hs.slice().sort(function (a, b) { return b.visitas - a.visitas; })[0], cols = '';
  for (var h = de; h <= ate; h++) { var x = m[h] || { visitas: 0, compras: 0 };
    cols += '<div class="rcol" data-tip="' + h + 'h: ' + x.visitas + ' visitas, ' + x.compras + ' compras"><div class="rcb">' + (pico && pico.hora === h && x.visitas ? '<em>' + x.visitas + '</em>' : '') +
      '<i style="height:' + x.visitas / max * 100 + '%;background:' + RES_COR.visitas + '"></i><i style="height:' + x.compras / max * 100 + '%;background:' + RES_COR.compras + '"></i></div><span>' + h + 'h</span></div>'; }
  return '<div class="rcols">' + cols + '</div>';
}
function rResultados() {
  if (ui.res === undefined || ui.res === null) {
    if (!ui.resCarregando) { ui.resCarregando = true;
      rpc('adm_resultados').then(function (r) { ui.resCarregando = false; ui.res = r; if (ui.admAba === 'resultados') rResultados(); })
        .catch(function (x) { ui.resCarregando = false; ui.res = { erro: x.message }; if (ui.admAba === 'resultados') rResultados(); }); }
  }
  var R = ui.res, topo = '<div class="stack"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('resultados');
  if (!R || R.erro) {
    view.innerHTML = topo + '<div class="card"><p class="' + (R ? 'err' : 'muted') + '" style="margin:0">' + (R ? esc(R.erro) : 'Calculando…') + '</p>' + (R ? '<button class="btn sm ghost" type="button" id="resRef" style="margin-top:10px">Tentar de novo</button>' : '') + '</div></div>';
    $('out').onclick = sair; ligaAdmAbas(); if ($('resRef')) $('resRef').onclick = function () { ui.res = null; render(); }; return;
  }
  var F = R.funil, T = R.totais, L = R.lojas, tem = T.visitas + T.compras > 0;
  var maxH = Math.max.apply(null, R.horas.map(function (h) { return Math.max(h.visitas, h.compras); }).concat([1]));
  /* As médias e as comparações consideram só as lojas que operaram (pelo menos um cliente com carimbo).
     Loja inscrita que não gerou carimbo fica à parte: não mede o Circuito, e sim se a loja ofereceu o passaporte. */
  var Lop = L.filter(function (l) { return l.clientes > 0; }), Lz = L.filter(function (l) { return !(l.clientes > 0); });
  var medCli = Lop.length ? Lop.reduce(function (a, l) { return a + l.clientes; }, 0) / Lop.length : 0;
  var media = function (ls, k) { return ls.length ? Math.round(ls.reduce(function (a, l) { return a + l[k]; }, 0) / ls.length * 10) / 10 : 0; };
  var efeito = function (campo, com, sem) { var a = Lop.filter(function (l) { return l[campo]; }), b = Lop.filter(function (l) { return !l[campo]; });
    return '<tr><td>' + com + '</td><td class="n">' + a.length + '</td><td class="n">' + String(media(a, 'clientes')).replace('.', ',') + '</td><td class="n">' + String(media(a, 'compras')).replace('.', ',') + '</td></tr>' +
      '<tr><td>' + sem + '</td><td class="n">' + b.length + '</td><td class="n">' + String(media(b, 'clientes')).replace('.', ',') + '</td><td class="n">' + String(media(b, 'compras')).replace('.', ',') + '</td></tr>'; };
  var maxCad = Math.max.apply(null, R.cadastros.map(function (c) { return c.n; }).concat([1])), picoCad = R.cadastros.slice().sort(function (a, b) { return b.n - a.n; })[0];
  view.innerHTML = topo + '<div class="stack" id="resRaiz">' +
    '<div class="headrow"><p class="muted" style="margin:0;flex:1">' + esc(R.edicao.nome) + ' · ' + dia(R.edicao.d1 + 'T12:00:00') + ' a ' + dia(R.edicao.d2 + 'T12:00:00') + '. Cadastros e lojas de teste não entram na conta.</p>' +
      '<button class="btn sm ghost" type="button" id="resRef">Atualizar</button><button class="btn sm" type="button" id="resPrint">Imprimir resumo</button></div>' +
    '<div class="tiles"><div class="tile"><b>' + F.cadastrados + '</b><span>clientes cadastrados</span></div><div class="tile"><b>' + F.carimbaram + '</b><span>participaram (pelo menos 1 carimbo)</span></div>' +
      '<div class="tile"><b>' + T.visitas + '</b><span>visitas carimbadas</span></div><div class="tile"><b>' + T.compras + '</b><span>compras carimbadas</span></div>' +
      '<div class="tile"><b>' + T.lojas_com_carimbo + ' de ' + T.lojas_ativas + '</b><span>lojas operaram, das inscritas</span></div><div class="tile"><b>' + String(T.media_lojas == null ? 0 : T.media_lojas).replace('.', ',') + '</b><span>lojas visitadas por cliente, em média</span></div></div>' +
    (tem ? '' : '<div class="wait"><div><b>Ainda não há carimbos nesta edição.</b><br><span class="muted">Os gráficos de movimento aparecem quando os carimbos começarem. Os cadastros já estão abaixo.</span></div></div>') +
    '<div class="grid2"><div class="card"><h2>Do cadastro ao cupom</h2><p class="muted">Quantos clientes chegaram a cada etapa.</p>' +
      resBarras([['Cadastraram-se', F.cadastrados, F.cadastrados + ''], ['Carimbaram', F.carimbaram, F.carimbaram + ' · ' + resPct(F.carimbaram, F.cadastrados)], ['Compraram', F.compraram, F.compraram + ' · ' + resPct(F.compraram, F.cadastrados)], ['Ganharam cupom', F.com_cupom, F.com_cupom + ' · ' + resPct(F.com_cupom, F.cadastrados)]]) +
      '<p class="muted" style="margin:10px 0 0">' + F.cupons + ' cupons no sorteio. ' + T.publicidade + ' clientes (' + resPct(T.publicidade, F.cadastrados) + ') autorizaram receber novidades no WhatsApp.</p></div>' +
    '<div class="card"><h2>Quantas lojas cada cliente visitou</h2><p class="muted">Mostra se o Circuito fez as pessoas circularem.</p>' +
      (R.lojas_por_cliente.length ? resBarras(R.lojas_por_cliente.map(function (x) { return [x.faixa + (x.faixa === '1' ? ' loja' : ' lojas'), x.clientes, x.clientes + ' · ' + resPct(x.clientes, F.carimbaram)]; })) : '<p class="muted" style="margin:0">Sem carimbos ainda.</p>') + '</div></div>' +
    (tem ? '<div class="card"><div class="headrow" style="margin-bottom:4px"><h2 style="margin:0">Movimento por hora</h2>' + resLegenda() + '</div><p class="muted">Horário de Brasília. Os dias usam a mesma escala; o número marca a hora de pico de visitas.</p>' +
      '<div class="rdias">' + R.dias.map(function (d) { return '<div><h3>' + resDia(d.dia) + '</h3>' + resHoras(R.horas, d.dia, maxH) + '</div>'; }).join('') + '</div></div>' +
    '<div class="grid2"><div class="card"><h2>Dia a dia</h2><div class="tw"><table><thead><tr><th>Dia</th><th class="n">Clientes</th><th class="n">Lojas</th><th class="n">Visitas</th><th class="n">Compras</th></tr></thead><tbody>' +
      R.dias.map(function (d) { return '<tr><td>' + resDia(d.dia) + '</td><td class="n">' + d.clientes + '</td><td class="n">' + d.lojas + '</td><td class="n">' + d.visitas + '</td><td class="n">' + d.compras + '</td></tr>'; }).join('') + '</tbody></table></div>' +
      '<p class="muted" style="margin:10px 0 0">' + T.voltaram + ' clientes (' + resPct(T.voltaram, F.carimbaram) + ' de quem participou) carimbaram em mais de um dia.</p></div>' +
    '<div class="card"><h2>De onde é o público</h2><div class="tw"><table><thead><tr><th>País</th><th class="n">Cadastros</th><th class="n">Participaram</th><th class="n">Visitas</th><th class="n">Compras</th></tr></thead><tbody>' +
      R.origem.map(function (o) { return '<tr><td>' + (o.pais === 'AR' ? 'Argentina' : 'Brasil') + '</td><td class="n">' + o.cadastrados + '</td><td class="n">' + o.participaram + '</td><td class="n">' + o.visitas + '</td><td class="n">' + o.compras + '</td></tr>'; }).join('') + '</tbody></table></div>' +
      (function () { var ar = R.origem.filter(function (o) { return o.pais === 'AR'; })[0]; return ar ? '<p class="muted" style="margin:10px 0 0">' + resPct(ar.cadastrados, F.cadastrados) + ' dos cadastrados e ' + resPct(ar.compras, T.compras) + ' das compras são de clientes da Argentina.</p>' : ''; })() + '</div></div>' : '') +
    '<div class="card"><h2>Cadastros por dia</h2><p class="muted">Mostra quando a divulgação trouxe gente.' + (picoCad ? ' O dia mais forte foi ' + resDia(picoCad.dia) + ', com ' + picoCad.n + '.' : '') + '</p>' +
      (R.cadastros.length ? '<div class="rcols um">' + R.cadastros.map(function (c, i) { return '<div class="rcol" data-tip="' + resDia(c.dia) + ': ' + c.n + ' cadastros"><div class="rcb">' + (c === picoCad ? '<em>' + c.n + '</em>' : '') + '<i style="height:' + c.n / maxCad * 100 + '%;background:' + RES_COR.visitas + '"></i></div><span>' + (i === 0 || i === R.cadastros.length - 1 || c === picoCad ? c.dia.slice(8, 10) + '/' + c.dia.slice(5, 7) : '') + '</span></div>'; }).join('') + '</div>' : '<p class="muted" style="margin:0">Nenhum cadastro ainda.</p>') + '</div>' +
    '<div class="card"><h2>Lojas que operaram' + (Lop.length ? ' <span class="pill">' + Lop.length + '</span>' : '') + '</h2><p class="muted">Clientes diferentes que carimbaram em cada loja, e quantas visitas viraram compra. A média é de ' + String(Math.round(medCli * 10) / 10).replace('.', ',') + ' clientes por loja, contando só as lojas com carimbo.</p>' +
      '<div class="tw rol"><table><thead><tr><th>Loja</th><th class="n">Clientes</th><th class="n">Visitas</th><th class="n">Compras</th><th class="n">Viraram compra</th><th class="n">Contra a média</th><th></th></tr></thead><tbody>' +
      L.map(function (l, i) { if (!(l.clientes > 0)) return ''; var dif = medCli ? Math.round((l.clientes / medCli - 1) * 100) : 0;
        return '<tr><td>' + esc(l.nome) + '</td><td class="n">' + l.clientes + '</td><td class="n">' + l.visitas + '</td><td class="n">' + l.compras + '</td><td class="n">' + resPct(l.compras, l.visitas) + '</td><td class="n">' + (medCli ? (dif > 0 ? '+' : '') + dif + '%' : '') + '</td><td><button class="link noprint" type="button" data-bol="' + i + '">Boletim</button></td></tr>'; }).join('') +
      '</tbody></table></div><p class="rolinfo muted" style="margin:8px 0 0"></p>' +
      (Lz.length ? '<details class="recant" id="resZeradas"><summary>Lojas inscritas sem carimbos (' + Lz.length + ')</summary><p class="muted" style="margin:8px 0 6px">Não entram nas médias. Vale conferir com cada uma se o cartaz estava no balcão e se a equipe ofereceu o passaporte.</p><p style="margin:0;line-height:1.7">' +
        Lz.map(function (l) { return esc(l.nome) + (l.tem_item ? ' <span class="tag p">ofereceu prêmio</span>' : ''); }).join(' · ') + '</p></details>' : '') + '</div>' +
    (tem ? '<div class="grid2"><div class="card"><h2>Brinde e experiência fazem diferença?</h2><p class="muted">Média por loja, só entre as que operaram. Com poucas lojas em um dos grupos, leia como indicação, não como prova.</p>' +
      '<div class="tw"><table><thead><tr><th>Grupo</th><th class="n">Lojas</th><th class="n">Clientes</th><th class="n">Compras</th></tr></thead><tbody>' +
      efeito('tem_item', 'Com brinde ou vale', 'Sem brinde nem vale') + efeito('tem_exp', 'Com experiência', 'Sem experiência') + '</tbody></table></div></div>' +
    '<div class="card"><h2>Lojas visitadas pelo mesmo cliente</h2><p class="muted">Pares com mais clientes em comum: boas candidatas a ações em conjunto.</p>' +
      (R.pares.length ? resBarras(R.pares.map(function (x) { return [x.a + ' + ' + x.b, x.clientes, x.clientes + '']; })) : '<p class="muted" style="margin:0">Ainda não há clientes em comum.</p>') + '</div></div>' : '') +
    '</div></div>';
  $('out').onclick = sair; ligaAdmAbas(); limitarLinhas(12); resSegPinta();
  $('resRef').onclick = function () { ui.res = null; render(); };
  $('resPrint').onclick = function () { printEl($('resRaiz')); };
  Array.prototype.forEach.call(view.querySelectorAll('[data-bol]'), function (b) { b.onclick = function () { abrirBoletim(L[+b.dataset.bol], R, medCli); }; });
}
/* Boletim de uma loja: só os números dela e a média geral, para entregar ao lojista. */
function abrirBoletim(l, R, medCli) {
  var L = R.lojas, pos = L.filter(function (x) { return x.clientes > l.clientes; }).length + 1;
  var medConv = (function () { var v = 0, c = 0; L.forEach(function (x) { v += x.visitas; c += x.compras; }); return resPct(c, v); })();
  var d = function (r) { return '<div class="dado"><dt>' + r[0] + '</dt><dd>' + r[1] + '</dd></div>'; };
  $('sheet').innerHTML = '<button class="close noprint" type="button" id="shX">Fechar</button><div id="bolet" class="stack" style="gap:10px"><div><p class="eyebrow" style="margin:0">Circuito do Comércio · ' + esc(R.edicao.nome) + '</p><h2 style="margin:0">' + esc(l.nome) + '</h2></div>' +
    '<dl class="dados">' + [['Clientes diferentes na loja', l.clientes + ' <span class="muted">· média das lojas que operaram: ' + String(Math.round(medCli * 10) / 10).replace('.', ',') + '</span>'], ['Posição em clientes', pos + 'º de ' + L.length + ' lojas'],
      ['Visitas carimbadas', l.visitas], ['Compras carimbadas', l.compras], ['Visitas que viraram compra', resPct(l.compras, l.visitas) + ' <span class="muted">· no Circuito todo: ' + medConv + '</span>'],
      ['Participou com', (l.tem_item ? 'brinde ou vale' : '') + (l.tem_item && l.tem_exp ? ' e ' : '') + (l.tem_exp ? 'experiência' : '') || 'sem brinde nem experiência']].map(d).join('') + '</dl>' +
    '<p class="muted" style="margin:0">Números desta loja e médias gerais. Dados de outras lojas e de clientes não são divulgados.</p></div>' +
    '<button class="btn ghost noprint" type="button" id="bolPrint">Imprimir boletim</button>';
  $('shX').onclick = closeSheet; $('bolPrint').onclick = function () { printEl($('bolet')); }; $('sheetBg').classList.add('on');
}

/* Freios automáticos (script 79 do banco): quantas vezes a espera atuou em cada loja nos últimos 30 dias. Só a plataforma consulta. */
function frPinta() {
  var box = $('frBox'); if (!box) return;
  if (ui.freios === undefined) { ui.freios = null; rpc('adm_freios').then(function (l) { ui.freios = l || []; frPinta(); }).catch(function () { ui.freios = []; }); return; }   /* banco sem o script 79: fica sem o quadro */
  var L = ui.freios; if (!L) return;
  var NOME = { rajada: 'Carimbos em rajada', compras_hora: 'Muitas compras em uma hora' };
  box.hidden = false;
  box.innerHTML = '<h2 style="margin-bottom:0">Freios automáticos</h2><p class="muted" style="margin:0">Quando uma loja confirma carimbos rápido demais, o sistema pede alguns segundos de espera, sem bloquear nada. Aqui fica quantas vezes isso aconteceu nos últimos 30 dias.</p>' +
    (L.length ? '<div class="tw"><table><thead><tr><th>Loja</th><th>Freio</th><th class="n">Vezes</th><th>Última vez</th></tr></thead><tbody>' + L.map(function (x) {
      return '<tr><td>' + esc(x.loja) + '</td><td>' + esc(NOME[x.tipo] || x.tipo) + '</td><td class="n">' + x.vezes + '</td><td>' + dia(x.ultimo) + '</td></tr>'; }).join('') + '</tbody></table></div>'
      : '<p class="muted" style="margin:0">Nenhum freio atuou nos últimos 30 dias.</p>');
}
var NIVEL_ALERTA = { alto: ['d', 'Urgente'], medio: ['p', 'Conferir'], baixo: ['', 'Informativo'] };
/* Alertas arquivados pelo adm depois de conferir. Guardado só neste navegador; a chave é o texto do alerta,
   então ele volta sozinho para a lista se a situação mudar (mais tentativas, outro horário). */
function alChave(a) { return String(a.titulo) + '|' + String(a.detalhe); }
function alArq() { try { return JSON.parse(localStorage.getItem('cc-alertas-arq') || '{}') || {}; } catch (e) { return {}; } }
function alArqGrava(m) { try { localStorage.setItem('cc-alertas-arq', JSON.stringify(m)); } catch (e) {} }
function alNovos(l) { var m = alArq(); return (l || []).filter(function (x) { return !m[alChave(x)]; }); }
function rAlertas() {
  if (ui.alertas === undefined || ui.alertas === null) {
    if (!ui.alertasCarregando) {
      ui.alertasCarregando = true;
      rpc('adm_alertas').then(function (lista) { ui.alertasCarregando = false; ui.alertas = lista || []; if (ui.admAba === 'alertas') rAlertas(); })
        .catch(function (x) { ui.alertasCarregando = false; ui.alertas = []; toast(x.message, 'bad'); if (ui.admAba === 'alertas') rAlertas(); });
    }
  }
  var lista = ui.alertas || [], ativos = alNovos(lista), arqs = lista.filter(function (x) { return ativos.indexOf(x) < 0; });
  var each = function (sel, fn) { Array.prototype.forEach.call(view.querySelectorAll(sel), fn); };
  var conta = function () { ui.alN = alNovos(ui.alertas).filter(function (x) { return x.nivel !== 'baixo'; }).length; };
  view.innerHTML = '<div class="stack"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('alertas') +
    '<div class="card stack"><div class="headrow"><h2 style="margin-bottom:0">Alertas de possível fraude</h2><button class="btn sm ghost" type="button" id="alRef">Atualizar</button></div>' +
    '<p class="muted" style="margin:0">Padrões que merecem conferência. Não bloqueiam nada: você decide o que fazer.</p>' +
    (ui.alertas === null ? '<p class="muted" style="margin:0">Carregando…</p>' :
      (ativos.length ? '<div>' + ativos.map(function (a) { return '<div class="prize"><div><b>' + esc(a.titulo) + '</b><br><span class="muted">' + esc(a.detalhe) + '</span></div><span class="tag ' + NIVEL_ALERTA[a.nivel][0] + '">' + NIVEL_ALERTA[a.nivel][1] + '</span><button class="link" type="button" data-alarq="' + esc(alChave(a)) + '">Arquivar</button></div>'; }).join('') + '</div>'
        : '<p class="muted" style="margin:0">' + (arqs.length ? 'Nenhum alerta novo.' : 'Nenhum alerta por enquanto.') + '</p>') +
      (arqs.length ? '<details class="recant"><summary>Arquivados (' + arqs.length + ')</summary>' + arqs.map(function (a) { return '<div class="prize"><div><b>' + esc(a.titulo) + '</b><br><span class="muted">' + esc(a.detalhe) + '</span></div><button class="link" type="button" data-aldes="' + esc(alChave(a)) + '">Desarquivar</button></div>'; }).join('') +
        '<p class="muted" style="margin:8px 0 0">O alerta arquivado volta para a lista se a situação mudar (por exemplo, mais tentativas). O arquivo fica guardado só neste navegador.</p></details>' : '')) + '</div>' +
    '<div class="card stack" id="frBox" hidden></div></div>';
  frPinta();
  each('[data-alarq]', function (b) { b.onclick = function () { var m = alArq(); m[b.dataset.alarq] = Date.now(); alArqGrava(m); conta(); rAlertas(); admNav(); }; });
  each('[data-aldes]', function (b) { b.onclick = function () { var m = alArq(); delete m[b.dataset.aldes]; alArqGrava(m); conta(); rAlertas(); admNav(); }; });
  $('out').onclick = sair;
  ligaAdmAbas();
  $('alRef').onclick = function () { ui.alertas = null; ui.freios = undefined; render(); };
}

/* Histórico de ações da administração (script 60): quem alterou o quê e quando. Só leitura. */
var ADMH_TAB = { edicoes: 'Edição', lojas: 'Loja', premios: 'Item de prêmio', sorteios: 'Prêmio do sorteio', sorteio_atas: 'Ata do sorteio', equipe: 'Acesso', cidades: 'Cidade', recados: 'Recado', loja_alteracoes: 'Pedido de alteração de dados', carimbos: 'Carimbos', cupons: 'Cupons', clientes: 'Participantes' };
var ADMH_CAMPO = { situacao: 'situação', d1: 'primeiro dia', d2: 'último dia', hora_abre: 'abre às', hora_fecha: 'fecha às', carimbos_por_cupom: 'carimbos por cupom', visita_vale: 'visita vale carimbo', limite_por_dia: 'limite por dia',
  atual: 'edição atual', encerrada_em: 'encerrada em', sorteado_em: 'sorteado em', entregue_em: 'entregue em', experiencia: 'experiência', experiencia_es: 'experiência em espanhol', experiencia_ok: 'experiência aceita', arquivado_em: 'arquivado em',
  novo_nome: 'novo nome', novo_valor: 'novo valor', alteracao_em: 'pedido de alteração', oferecido_por: 'oferecido por', importante: 'importante', titulo: 'título', texto: 'texto', responsavel: 'responsável', endereco: 'endereço', horario: 'horário', contato: 'contato', ativa: 'ativa', entidades: 'entidades' };
var ADMH_OP = { criou: 'Criou', alterou: 'Alterou', apagou: 'Apagou' };
function admhVal(v) {
  if (v === null || v === undefined || v === '') return '—';
  if (v === true) return 'sim'; if (v === false) return 'não';
  if (typeof v === 'object') v = JSON.stringify(v);
  v = String(v); if (/^\d{4}-\d{2}-\d{2}T/.test(v)) { try { v = quando(v); } catch (e) {} }
  else if (/^\d{4}-\d{2}-\d{2}$/.test(v)) v = v.slice(8, 10) + '/' + v.slice(5, 7) + '/' + v.slice(0, 4);
  return v.length > 90 ? v.slice(0, 88) + '…' : v;
}
function admhCampo(k) { return ADMH_CAMPO[k] || String(k).replace(/_/g, ' '); }
function admhLinha(h) {
  var d = h.dados || {}, tab = ADMH_TAB[h.tabela] || h.tabela, op = ADMH_OP[h.operacao] || h.operacao, det = '';
  if (d.quantidade != null && Object.keys(d).length === 1) {
    det = '<b>' + op + ' ' + Number(d.quantidade).toLocaleString('pt-BR') + ' ' + esc(tab.toLowerCase()) + '</b>';
  } else {
    det = '<b>' + op + ' · ' + esc(tab) + '</b>' + (h.registro ? ' ' + esc(admhVal(h.registro)) : '');
    var ks = Object.keys(d).filter(function (k) { return ['id', 'criado_em', 'cidade', 'demo', 'teste'].indexOf(k) < 0; });
    if (h.operacao === 'alterou') det += '<br><span class="muted">' + ks.map(function (k) { var x = d[k] || []; return esc(admhCampo(k)) + ': ' + esc(admhVal(x[0])) + ' → ' + esc(admhVal(x[1])); }).join(' · ') + '</span>';
    else if (ks.length) det += '<details class="hdet"><summary>ver dados</summary><span class="muted">' + ks.map(function (k) { return esc(admhCampo(k)) + ': ' + esc(admhVal(d[k])); }).join(' · ') + '</span></details>';
  }
  return '<div class="hist"><div class="hq"><b>' + esc(quando(h.em)) + '</b><br><span class="muted">' + esc(h.email || 'sistema') + (h.papel && h.papel !== 'adm' ? ' · ' + esc(h.papel) : '') + '</span></div><div class="hd">' + det + '</div></div>';
}
function rHistorico() {
  if (!ui.hist) {
    ui.hist = { itens: [], fim: false, erro: '', carregando: true };
    rpc('adm_historico', { p_antes: null, p_limite: 100 }).then(function (r) { ui.hist.itens = (r && r.itens) || []; ui.hist.fim = ui.hist.itens.length < 100; ui.hist.carregando = false; if (ui.admAba === 'historico') rHistorico(); })
      .catch(function (x) { ui.hist.carregando = false; ui.hist.erro = /adm_historico|function|schema cache/i.test(x.message) ? 'O histórico ainda não está ativo no banco. Rode o script 60-historico-do-adm.sql.' : x.message; if (ui.admAba === 'historico') rHistorico(); });
  }
  var H = ui.hist;
  view.innerHTML = '<div class="stack"><div class="headrow"><h2>Administração do Circuito</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('historico') +
    '<div class="card stack"><div class="headrow"><h2 style="margin-bottom:0">Histórico de ações</h2><button class="btn sm ghost" type="button" id="hRef">Atualizar</button></div>' +
    '<p class="muted" style="margin:0">Tudo o que a administração alterou nesta cidade: quem, quando e o que mudou. Não pode ser alterado nem apagado. Senhas e imagens não aparecem aqui.</p>' +
    (H.erro ? '<div class="wait"><div>' + esc(H.erro) + '</div></div>' :
      H.carregando && !H.itens.length ? '<p class="muted" style="margin:0">Carregando…</p>' :
      H.itens.length ? '<div>' + H.itens.map(admhLinha).join('') + '</div>' + (H.fim ? '' : '<button class="btn sm ghost" type="button" id="hMais" style="align-self:flex-start">Carregar mais</button>')
        : '<p class="muted" style="margin:0">Nenhuma ação registrada ainda. O registro começa a partir da instalação do histórico.</p>') + '</div></div>';
  $('out').onclick = sair;
  ligaAdmAbas();
  $('hRef').onclick = function () { ui.hist = null; rHistorico(); };
  if ($('hMais')) $('hMais').onclick = function () {
    var b = $('hMais'); b.disabled = true; b.textContent = 'Carregando…';
    rpc('adm_historico', { p_antes: H.itens[H.itens.length - 1].id, p_limite: 100 }).then(function (r) { var l = (r && r.itens) || []; H.itens = H.itens.concat(l); H.fim = l.length < 100; rHistorico(); })
      .catch(function (x) { toast(x.message, 'bad'); rHistorico(); });
  };
}

/* ====================== LIQUIDA SÃO BORJA: vitrine de ofertas ====================== */
var LIQ_SEG = ['Moda e calçados', 'Moda íntima e praia', 'Bolsas e acessórios', 'Joias, relógios e óculos', 'Bebês e infantil', 'Brinquedos', 'Papelaria', 'Livros', 'Casa e decoração', 'Cama, mesa e banho', 'Utilidades domésticas', 'Presentes', 'Móveis e colchões', 'Eletrodomésticos', 'Eletrônicos e celulares', 'Informática e games', 'Perfumaria e cosméticos', 'Beleza e serviços', 'Saúde e bem-estar', 'Esporte e fitness', 'Bicicletas, camping e pesca', 'Pet', 'Jardim e flores', 'Ferramentas e construção', 'Automotivo', 'Alimentos e bebidas', 'Doces e chocolates', 'Gastronomia', 'Festas', 'Artesanato e regionais', 'Instrumentos musicais', 'Outros'];
var fotoOk = function (s) { return typeof s === 'string' && /^data:image\/jpeg;base64,[A-Za-z0-9+\/=]+$/.test(s); };
function precoNum(t) { t = String(t || '').replace(/[^0-9.,]/g, ''); if (t.indexOf(',') >= 0) t = t.replace(/\./g, '').replace(',', '.'); else if (/^\d{1,3}(\.\d{3})+$/.test(t)) t = t.replace(/\./g, ''); var v = parseFloat(t); return v > 0 ? Math.round(v * 100) / 100 : null; }
function precoTxt(v) { return v == null ? '' : Number(v).toFixed(2).replace('.', ','); }
/* Reduz a foto no próprio celular antes de enviar (até 900 px, JPEG). */
function lerFoto(file, cb) {
  if (!file || !/^image\//.test(file.type)) return cb(null);
  var fr = new FileReader(); fr.onerror = function () { cb(null); };
  fr.onload = function () {
    var im = new Image(); im.onerror = function () { cb(null); };
    im.onload = function () {
      try {
        var tenta = function (max, q) {
          var k = Math.min(1, max / Math.max(im.width, im.height)), c = document.createElement('canvas');
          c.width = Math.round(im.width * k); c.height = Math.round(im.height * k);
          var x = c.getContext('2d'); x.fillStyle = '#fff'; x.fillRect(0, 0, c.width, c.height); x.drawImage(im, 0, 0, c.width, c.height);
          return c.toDataURL('image/jpeg', q);
        };
        var d = tenta(900, .72); if (d.length > 380000) d = tenta(720, .6); if (d.length > 380000) d = tenta(560, .55);
        cb(d.length <= 380000 ? d : null);
      } catch (e) { cb(null); }
    };
    im.src = fr.result;
  };
  fr.readAsDataURL(file);
}
/* ícone do segmento no lugar da foto que ainda não veio */
/* Ícone do segmento da loja (script 71), na tabela de Lojas. Sem segmento, ou em banco sem o script, fica o ícone de "Outros" apagado. */
var LOJA_SEG_ICONE = {
  'Moda e calçados': '<path d="M8 4l4 2 4-2 4 3-2 4-2-1v10H8V10l-2 1-2-4z"/>',
  'Infantil e brinquedos': '<rect x="4" y="12" width="7" height="7" rx="1"/><rect x="13" y="12" width="7" height="7" rx="1"/><rect x="8.5" y="4" width="7" height="7" rx="1"/>',
  'Casa e decoração': '<path d="M4 11l8-7 8 7"/><path d="M6 10v10h12V10"/><path d="M10 20v-6h4v6"/>',
  'Móveis e eletrodomésticos': '<path d="M5 11V7a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2v4"/><path d="M3 12a2 2 0 0 1 4 0v3h10v-3a2 2 0 0 1 4 0v5H3z"/><path d="M6 17v2M18 17v2"/>',
  'Supermercado e alimentos': '<path d="M3 4h2l2.5 11h10L20 7H6.5"/><circle cx="9" cy="19" r="1.5"/><circle cx="16" cy="19" r="1.5"/>',
  'Bares, restaurantes e cafés': '<path d="M7 3v8a2 2 0 0 0 2 2v8"/><path d="M5 3v6M9 3v6"/><path d="M17 3c-2 2-2 6 0 8v10"/>',
  'Farmácia e saúde': '<rect x="4" y="4" width="16" height="16" rx="3"/><path d="M12 8v8M8 12h8"/>',
  'Beleza e estética': '<circle cx="7" cy="17" r="3"/><circle cx="17" cy="17" r="3"/><path d="M9 15L18 4M15 15L6 4"/>',
  'Papelaria e livraria': '<path d="M4 20l1-4L16 5l3 3L8 19z"/><path d="M14 7l3 3"/>',
  'Ótica, joias e relógios': '<circle cx="7" cy="14" r="3.5"/><circle cx="17" cy="14" r="3.5"/><path d="M10.5 14h3M3.5 13L6 6M20.5 13L18 6"/>',
  'Informática e celulares': '<rect x="7" y="3" width="10" height="18" rx="2"/><path d="M11 18h2"/>',
  'Materiais de construção': '<path d="M12 8l4-4 4 4-4 4z"/><path d="M13 9L4 18l2 2 9-9"/>',
  'Veículos e autopeças': '<path d="M5 13l1.5-5h11L19 13"/><rect x="3" y="13" width="18" height="5" rx="1.5"/><circle cx="7.5" cy="18" r="1.5"/><circle cx="16.5" cy="18" r="1.5"/>',
  'Esporte e lazer': '<circle cx="12" cy="12" r="8"/><path d="M12 4v16M4 12h16M6.5 6.5c3 3 3 8 0 11M17.5 6.5c-3 3-3 8 0 11"/>',
  'Pet e agropecuária': '<circle cx="7" cy="9" r="1.6"/><circle cx="12" cy="6.5" r="1.6"/><circle cx="17" cy="9" r="1.6"/><path d="M12 12c-3 0-5 3-4.5 5.2.4 1.8 2.6 1.3 4.5 1.3s4.1.5 4.5-1.3C17 15 15 12 12 12z"/>',
  'Serviços': '<circle cx="12" cy="12" r="3"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M5.6 18.4l2.1-2.1M16.3 7.7l2.1-2.1"/>',
  'Moda íntima e praia': '<path d="M12 8V7a2 2 0 1 0-2-2"/><path d="M12 8l8 6H4z"/>',
  'Bolsas, malas e acessórios': '<path d="M6 8h12l1 12H5z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/>',
  'Tecidos, aviamentos e armarinho': '<rect x="7" y="6" width="10" height="12" rx="1"/><path d="M5 6h14M5 18h14M9 10h6M9 14h6"/>',
  'Perfumaria e cosméticos': '<rect x="7" y="10" width="10" height="10" rx="2"/><path d="M10 10V7h4v3M10 5h4"/>',
  'Produtos naturais e suplementos': '<path d="M5 19c0-9 5-14 14-14 0 9-5 14-14 14z"/><path d="M5 19l9-9"/>',
  'Padaria e confeitaria': '<path d="M5 10a4 4 0 0 1 4-4h6a4 4 0 0 1 4 4c0 1-1 2-2 2v6H7v-6c-1 0-2-1-2-2z"/>',
  'Açougue, hortifrúti e mercearia': '<path d="M12 8c-2-2-6-1-6 4 0 4 3 8 6 7 3 1 6-3 6-7 0-5-4-6-6-4z"/><path d="M12 8c0-2 1-3 3-4"/>',
  'Bebidas e conveniência': '<path d="M10 3h4v4l2 3v10a1 1 0 0 1-1 1H9a1 1 0 0 1-1-1V10l2-3z"/><path d="M8 14h8"/>',
  'Doces, chocolates e sorvetes': '<circle cx="12" cy="12" r="4"/><path d="M8 12L4 9v6zM16 12l4-3v6z"/>',
  'Cama, mesa e banho': '<path d="M3 18V7M3 14h18v4M21 14v-2a3 3 0 0 0-3-3h-7v5"/><circle cx="7" cy="11" r="1.5"/>',
  'Utilidades domésticas e presentes': '<rect x="4" y="10" width="16" height="10" rx="1"/><path d="M3 10h18M12 10v10M12 10c-3 0-5-1-5-3s4-2 5 3c1-5 5-5 5-3s-2 3-5 3"/>',
  'Games, eletrônicos e som': '<rect x="3" y="8" width="18" height="9" rx="4"/><path d="M7 12.5h3M8.5 11v3"/><circle cx="16" cy="12.5" r="1"/>',
  'Instrumentos musicais': '<circle cx="8" cy="17" r="2.5"/><circle cx="17" cy="15" r="2.5"/><path d="M10.5 17V6l9-2v11"/>',
  'Festas e embalagens': '<path d="M12 3a5 5 0 0 1 5 5c0 3-3 6-5 6s-5-3-5-6a5 5 0 0 1 5-5z"/><path d="M12 14v2c0 2-2 2-2 5"/>',
  'Artesanato e artigos regionais': '<path d="M12 4a8 8 0 1 0 0 16c1.5 0 2-1 2-2s-.5-2 1-2h2a3 3 0 0 0 3-3c0-4-4-7-8-7z"/><circle cx="8" cy="11" r="1"/><circle cx="12" cy="8" r="1"/><circle cx="16" cy="11" r="1"/>',
  'Floricultura e jardinagem': '<circle cx="12" cy="8" r="3"/><path d="M12 11v10M12 17c-3 0-5-1-5-4M12 19c3 0 5-1 5-4"/>',
  'Ferragens e ferramentas': '<path d="M15 4a4 4 0 0 0-3.5 6L4 17.5 6.5 20l7.5-7.5A4 4 0 0 0 20 9l-3 1-2-2z"/>',
  'Tintas e acabamentos': '<rect x="4" y="4" width="13" height="5" rx="1"/><path d="M17 6.5h3V12h-8v3M11 15h2v6h-2z"/>',
  'Elétrica e iluminação': '<path d="M9 17h6M10 20h4"/><path d="M12 3a6 6 0 0 0-3.5 10.9c.5.4.5 1.1.5 1.1h6s0-.7.5-1.1A6 6 0 0 0 12 3z"/>',
  'Bicicletas e motos': '<circle cx="6" cy="16" r="3.5"/><circle cx="18" cy="16" r="3.5"/><path d="M6 16l4-8h5l3 8M10 8l4 8M9 6h3"/>',
  'Postos de combustível': '<rect x="5" y="4" width="9" height="16" rx="1"/><path d="M7 8h5M14 11h2a2 2 0 0 1 2 2v3a1.5 1.5 0 0 0 3 0V8l-3-3"/>',
  'Caça, pesca e camping': '<path d="M3 12c3-5 9-5 13 0-4 5-10 5-13 0z"/><path d="M16 12l5-4v8z"/>',
  'Uniformes e EPIs': '<path d="M4 16a8 8 0 0 1 16 0z"/><path d="M3 16h18M12 8v4"/>',
  'Bazar e variedades': '<path d="M4 9l1-5h14l1 5M4 9v11h16V9M4 9h16M9 20v-6h6v6"/>',
  'Outros': '<path d="M3 12V4h8l10 10-8 8z"/><circle cx="7.5" cy="8.5" r="1.5"/>'
};
function lojaSegIcone(seg) {
  return '<span class="ljico' + (seg ? '' : ' vazio') + '" title="' + esc(seg || 'Sem segmento') + '"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" width="24" height="24" aria-hidden="true">' + (LOJA_SEG_ICONE[seg] || LOJA_SEG_ICONE.Outros) + '</svg></span>';
}
function admLojaSegPinta() {
  var g = ui.lcl; if (!g || !g.lojas) return;
  var m = {}; g.lojas.forEach(function (l) { m[l.id] = l.segmento || ''; });
  Array.prototype.forEach.call(view.querySelectorAll('[data-lseg]'), function (td) { td.innerHTML = lojaSegIcone(m[td.dataset.lseg] || ''); });
}
var SEG_ICONE = {
  'Moda e calçados': '<path d="M8 4l4 2 4-2 4 3-2 4-2-1v10H8V10l-2 1-2-4z"/>',
  'Casa e decoração': '<path d="M4 11l8-7 8 7"/><path d="M6 10v10h12V10"/><path d="M10 20v-6h4v6"/>',
  'Papelaria': '<path d="M4 20l1-4L16 5l3 3L8 19z"/><path d="M14 7l3 3"/>',
  'Brinquedos': '<rect x="4" y="12" width="7" height="7" rx="1"/><rect x="13" y="12" width="7" height="7" rx="1"/><rect x="8.5" y="4" width="7" height="7" rx="1"/>',
  'Gastronomia': '<path d="M7 3v8a2 2 0 0 0 2 2v8"/><path d="M5 3v6M9 3v6"/><path d="M17 3c-2 2-2 6 0 8v10"/>',
  'Beleza e serviços': '<circle cx="7" cy="17" r="3"/><circle cx="17" cy="17" r="3"/><path d="M9 15L18 4M15 15L6 4"/>',
  'Moda íntima e praia': '<path d="M12 8V7a2 2 0 1 0-2-2"/><path d="M12 8l8 6H4z"/>',
  'Bolsas e acessórios': '<path d="M6 8h12l1 12H5z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/>',
  'Joias, relógios e óculos': '<circle cx="12" cy="12" r="5"/><path d="M12 9.5V12l1.5 1.5M9 7.5L10 3h4l1 4.5M9 16.5L10 21h4l1-4.5"/>',
  'Bebês e infantil': '<path d="M9 4h6l4 3-2 3-1-1v4a4 4 0 0 1-8 0V9L7 10 5 7z"/>',
  'Livros': '<path d="M4 5c3-1 6-1 8 1 2-2 5-2 8-1v13c-3-1-6-1-8 1-2-2-5-2-8-1z"/><path d="M12 6v13"/>',
  'Cama, mesa e banho': '<path d="M3 18V7M3 14h18v4M21 14v-2a3 3 0 0 0-3-3h-7v5"/><circle cx="7" cy="11" r="1.5"/>',
  'Utilidades domésticas': '<path d="M5 10h14v6a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3z"/><path d="M3 12h2M19 12h2M9 7h6"/>',
  'Presentes': '<rect x="4" y="10" width="16" height="10" rx="1"/><path d="M3 10h18M12 10v10M12 10c-3 0-5-1-5-3s4-2 5 3c1-5 5-5 5-3s-2 3-5 3"/>',
  'Móveis e colchões': '<path d="M5 11V7a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2v4"/><path d="M3 12a2 2 0 0 1 4 0v3h10v-3a2 2 0 0 1 4 0v5H3z"/><path d="M6 17v2M18 17v2"/>',
  'Eletrodomésticos': '<rect x="6" y="3" width="12" height="18" rx="1.5"/><path d="M6 10h12M9 6v2M9 13v3"/>',
  'Eletrônicos e celulares': '<rect x="7" y="3" width="10" height="18" rx="2"/><path d="M11 18h2"/>',
  'Informática e games': '<rect x="5" y="5" width="14" height="10" rx="1"/><path d="M3 19h18l-2-4H5z"/>',
  'Perfumaria e cosméticos': '<rect x="7" y="10" width="10" height="10" rx="2"/><path d="M10 10V7h4v3M10 5h4"/>',
  'Saúde e bem-estar': '<path d="M12 20s-7-4.5-7-10a4 4 0 0 1 7-2 4 4 0 0 1 7 2c0 5.5-7 10-7 10z"/>',
  'Esporte e fitness': '<path d="M6 8v8M3 10v4M18 8v8M21 10v4M6 12h12"/>',
  'Bicicletas, camping e pesca': '<circle cx="6" cy="16" r="3.5"/><circle cx="18" cy="16" r="3.5"/><path d="M6 16l4-8h5l3 8M10 8l4 8M9 6h3"/>',
  'Pet': '<circle cx="7" cy="9" r="1.6"/><circle cx="12" cy="6.5" r="1.6"/><circle cx="17" cy="9" r="1.6"/><path d="M12 12c-3 0-5 3-4.5 5.2.4 1.8 2.6 1.3 4.5 1.3s4.1.5 4.5-1.3C17 15 15 12 12 12z"/>',
  'Jardim e flores': '<circle cx="12" cy="8" r="3"/><path d="M12 11v10M12 17c-3 0-5-1-5-4M12 19c3 0 5-1 5-4"/>',
  'Ferramentas e construção': '<path d="M15 4a4 4 0 0 0-3.5 6L4 17.5 6.5 20l7.5-7.5A4 4 0 0 0 20 9l-3 1-2-2z"/>',
  'Automotivo': '<path d="M5 13l1.5-5h11L19 13"/><rect x="3" y="13" width="18" height="5" rx="1.5"/><circle cx="7.5" cy="18" r="1.5"/><circle cx="16.5" cy="18" r="1.5"/>',
  'Alimentos e bebidas': '<path d="M12 8c-2-2-6-1-6 4 0 4 3 8 6 7 3 1 6-3 6-7 0-5-4-6-6-4z"/><path d="M12 8c0-2 1-3 3-4"/>',
  'Doces e chocolates': '<circle cx="12" cy="12" r="4"/><path d="M8 12L4 9v6zM16 12l4-3v6z"/>',
  'Festas': '<path d="M12 3a5 5 0 0 1 5 5c0 3-3 6-5 6s-5-3-5-6a5 5 0 0 1 5-5z"/><path d="M12 14v2c0 2-2 2-2 5"/>',
  'Artesanato e regionais': '<path d="M12 4a8 8 0 1 0 0 16c1.5 0 2-1 2-2s-.5-2 1-2h2a3 3 0 0 0 3-3c0-4-4-7-8-7z"/><circle cx="8" cy="11" r="1"/><circle cx="12" cy="8" r="1"/><circle cx="16" cy="11" r="1"/>',
  'Instrumentos musicais': '<circle cx="8" cy="17" r="2.5"/><circle cx="17" cy="15" r="2.5"/><path d="M10.5 17V6l9-2v11"/>',
  'Outros': '<path d="M3 12V4h8l10 10-8 8z"/><circle cx="7.5" cy="8.5" r="1.5"/>'
};
function segIcone(seg) {
  return '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" width="40" height="40">' + (SEG_ICONE[seg] || SEG_ICONE.Outros) + '</svg>';
}
function ofFoto(o, cls) {
  if (fotoOk(o.miniatura)) return '<img class="' + (cls || 'offoto') + '" src="' + o.miniatura + '" alt="" loading="lazy">';
  return '<div class="' + (cls || 'offoto') + ' vazia" aria-hidden="true">' + segIcone(o.segmento) + (cls === 'ofmini' ? '' : '<span>' + esc(o.segmento || '') + '</span>') + '</div>';
}
function waLink(contato, texto) {
  var d = digits(contato); if (d.length > 11 && d.indexOf('55') === 0) d = d.slice(2);
  if (d.length === 11 && d.charAt(2) === '9') return 'https://wa.me/55' + d + '?text=' + encodeURIComponent(texto);
  if (d.length >= 10) return 'tel:+55' + d;
  return '';
}
function dataBr(s) { return s ? s.slice(8, 10) + '/' + s.slice(5, 7) + '/' + s.slice(0, 4) : ''; }

/* ---------- vitrine pública ---------- */
/* ---------- horário de funcionamento: "Aberta agora" ----------
   Lê o texto que a loja escreveu (ex.: "seg a sex 8h30 às 18h30, sáb 8h às 12h").
   Se não entender o texto, não mostra nada. */
var HDIA = { dom: 0, seg: 1, ter: 2, qua: 3, qui: 4, sex: 5, sab: 6 };
function lerHorario(txt) {
  if (!txt) return null;
  var t = String(txt).toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '');
  var tk = t.match(/dom(?:ingo)?|seg(?:unda)?|ter(?:ca)?|qua(?:rta)?|qui(?:nta)?|sex(?:ta)?|sab(?:ado)?|\d{1,2}(?:[:h]\d{2})?h?|\ba\b|\bate\b|-|–|fechad[oa]/g);
  if (!tk) return null;
  var faixas = [], dias = [], horas = [], usou = false, todos = /todos os dias|diariamente|todo dia/.test(t);
  var dia = function (s) { var k = s.slice(0, 3); return HDIA.hasOwnProperty(k) ? HDIA[k] : null; };
  var min = function (s) { var m = /^(\d{1,2})(?:[:h](\d{2}))?h?$/.exec(s); if (!m) return null; var h = +m[1], mm = +(m[2] || 0); return h > 24 || mm > 59 ? null : h * 60 + mm; };
  for (var i = 0; i < tk.length; i++) {
    var d = dia(tk[i]);
    if (d != null) {
      if (usou) { dias = []; usou = false; }
      var sep = tk[i + 1], d2 = tk[i + 2] != null ? dia(tk[i + 2]) : null;
      if ((sep === 'a' || sep === 'ate' || sep === '-' || sep === '–') && d2 != null) { for (var k = d; ; k = (k + 1) % 7) { dias.push(k); if (k === d2) break; } i += 2; }
      else dias.push(d);
      horas = []; continue;
    }
    if (/^fechad/.test(tk[i])) { usou = true; horas = []; continue; }
    var m = min(tk[i]);
    if (m != null) {
      horas.push(m);
      if (horas.length === 2) { (dias.length ? dias : todos ? [0, 1, 2, 3, 4, 5, 6] : [1, 2, 3, 4, 5, 6]).forEach(function (x) { faixas.push([x, horas[0], horas[1]]); }); horas = []; usou = true; }
    }
  }
  return faixas.length ? faixas : null;
}
function agoraSP() {                               /* dia da semana e minuto do dia em São Borja */
  var p = {}; try { new Intl.DateTimeFormat('en-US', { timeZone: 'America/Sao_Paulo', weekday: 'short', hour: 'numeric', minute: 'numeric', hourCycle: 'h23' }).formatToParts(new Date()).forEach(function (x) { p[x.type] = x.value; }); } catch (e) { return null; }
  return { dia: { Sun: 0, Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6 }[p.weekday], min: (+p.hour % 24) * 60 + +p.minute };
}
/* Loja fechada: quando abre de novo, pelo horário cadastrado. Ex.: "Abre hoje 13h30", "Abre seg 8h30". */
var DIA_CURTO = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];
function proximaAbertura(txt, ag) {
  var f = lerHorario(txt), a = ag || agoraSP(); if (!f || !a) return '';
  for (var d = 0; d <= 7; d++) {
    var dia = (a.dia + d) % 7, ini = null;
    f.forEach(function (x) { if (x[0] === dia && (d > 0 || x[1] > a.min) && (ini == null || x[1] < ini)) ini = x[1]; });
    if (ini != null) return 'Abre ' + (d === 0 ? 'hoje' : DIA_CURTO[dia]) + ' ' + Math.floor(ini / 60) + 'h' + (ini % 60 ? ('0' + ini % 60).slice(-2) : '');
  }
  return '';
}
function abertaAgora(txt) {
  var f = lerHorario(txt); if (!f) return null;
  var a0 = agoraSP(); if (!a0) return null;
  var dia = a0.dia, agora = a0.min, ontem = (dia + 6) % 7;
  return f.some(function (x) {
    if (x[2] > x[1]) return x[0] === dia && agora >= x[1] && agora < x[2];
    return (x[0] === dia && agora >= x[1]) || (x[0] === ontem && agora < x[2]);
  });
}
function seloAberta(s) { var a = abertaAgora(s.horario); return a == null ? '' : a ? '<span class="sel ok">Aberta agora</span>' : '<span class="sel off">' + (proximaAbertura(s.horario) || 'Fechada agora') + '</span>'; }

/* grades prontas de tamanho e cores mais comuns: um toque preenche */
var GRADES = [['Roupas PP ao GG', ['PP', 'P', 'M', 'G', 'GG']], ['Plus G1 ao G4', ['G1', 'G2', 'G3', 'G4']], ['Bebê RN ao G', ['RN', 'P', 'M', 'G']], ['Infantil 1 ao 16', ['1', '2', '3', '4', '6', '8', '10', '12', '14', '16']],
  ['Calças 36 ao 48', ['36', '38', '40', '42', '44', '46', '48']], ['Calçados 33 ao 44', ['33', '34', '35', '36', '37', '38', '39', '40', '41', '42', '43', '44']], ['Calçado infantil 18 ao 32', ['18', '19', '20', '21', '22', '23', '24', '25', '26', '27', '28', '29', '30', '31', '32']], ['Tamanho único', ['Único']]];
var CORES_COMUNS = ['Preto', 'Branco', 'Cinza', 'Azul', 'Azul-marinho', 'Vermelho', 'Rosa', 'Verde', 'Amarelo', 'Bege', 'Marrom', 'Roxo', 'Laranja', 'Estampado'];
function gradeHtml(g) {
  if (!g || (!(g.tamanhos || []).length && !(g.cores || []).length)) return '';
  var l = function (t, vs) { return vs && vs.length ? '<div class="ofgr"><span>' + t + '</span><div>' + vs.map(function (v) { return '<i>' + esc(v) + '</i>'; }).join('') + '</div></div>' : ''; };
  return l('Tamanhos', g.tamanhos) + l('Cores', g.cores);
}
/* ---------- reservas: a vitrine não reserva mais; o cliente fala com a loja pelo WhatsApp.
   O que segue só acompanha as reservas feitas antes: o cliente vê e cancela as dele, e a loja encerra as que recebeu. ---------- */
function resChaves() { try { var v = JSON.parse(localStorage.getItem('cc-reservas') || '[]'); return Array.isArray(v) ? v.filter(function (x) { return /^[0-9a-f-]{36}$/i.test(x); }).slice(0, 30) : []; } catch (e) { return []; } }
function resEu() { try { var v = JSON.parse(localStorage.getItem('cc-res-eu') || '{}'); return v && typeof v === 'object' ? v : {}; } catch (e) {} return {}; }      /* nome que o cliente deu na reserva, para a mensagem à loja */
var RES_SIT = { pedida: ['p', 'Aguardando a loja'], confirmada: ['a', 'Confirmada'], recusada: ['d', 'A loja não tem'], retirada: ['a', 'Retirada'], nao_veio: ['d', 'Não retirada'], cancelada: ['d', 'Cancelada'], vencida: ['d', 'Vencida'] };
function resPrazo(r) { return r.situacao === 'pedida' ? 'A loja responde até ' + dia(r.expira_em) + ' às ' + hhmm(r.expira_em) + '.' : r.situacao === 'confirmada' ? 'Retire até ' + dia(r.expira_em) + ' às ' + hhmm(r.expira_em) + '.' : ''; }
function resMsgLoja(r, nome) { return 'Olá! Reservei pelo Circuito do Comércio: ' + (r.quantidade > 1 ? r.quantidade + ' x ' : '') + '"' + r.produto + '"' + (r.preco != null ? ' por ' + brl(r.preco) : '') + '. Reserva nº ' + r.codigo + (nome ? ', em nome de ' + nome : '') + '.' + (r.obs ? ' Obs.: ' + r.obs + '.' : '') + (r.vantagem ? ' Vantagem da reserva: ' + vantTxt(r.vantagem) + '.' : ''); }
function abrirMinhasReservas() {
  var topo = '<button class="close" type="button" id="shX">Fechar</button><h2>Minhas reservas</h2>';
  $('sheet').innerHTML = topo + '<p class="spin">Carregando…</p>'; $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  rpc('liquida_reservas', { p_chaves: resChaves() }).then(function (rs) {
    var eu = resEu();
    $('sheet').innerHTML = topo + (rs.length ? rs.map(function (r, i) {
      var st = RES_SIT[r.situacao] || ['p', r.situacao], viva = r.situacao === 'pedida' || r.situacao === 'confirmada', wa = r.loja.contato ? waLink(r.loja.contato, resMsgLoja(r, eu.nome)) : '';
      return '<div class="resi"><div class="headrow" style="margin:0"><b>' + (r.quantidade > 1 ? r.quantidade + ' x ' : '') + esc(r.produto) + '</b><span class="tag ' + st[0] + '">' + st[1] + '</span></div>' +
        '<span class="muted">' + (r.preco != null ? brl(r.preco) + ' · ' : '') + esc(r.loja.nome) + ' · reserva nº <b>' + esc(r.codigo) + '</b></span>' +
        (viva ? vantLinha('Sua vantagem:', r.vantagem) : '') +
        (resPrazo(r) ? '<span>' + resPrazo(r) + (r.situacao === 'confirmada' ? ' Diga o número da reserva no balcão. O pagamento é na loja.' : '') + '</span>' : '') +
        (r.situacao === 'recusada' && r.motivo ? '<span class="muted">Recado da loja: ' + esc(r.motivo) + '</span>' : '') +
        (r.situacao === 'vencida' ? '<span class="muted">O prazo passou. Se ainda quiser o produto, fale com a loja.</span>' : '') +
        (viva ? '<div class="btns" style="gap:14px">' + (wa ? '<a class="btn sm" style="background:var(--pine);text-decoration:none" href="' + esc(wa) + '" target="_blank" rel="noopener">' + (/^tel:/.test(wa) ? 'Ligar' : 'WhatsApp da loja') + '</a>' : '') +
          (r.loja.endereco || r.loja.lat != null ? '<a class="btn sm ghost" style="text-decoration:none" href="' + esc(rota(r.loja)) + '" target="_blank" rel="noopener">Como chegar</a>' : '') +
          '<button class="link" type="button" data-rescan="' + i + '">Cancelar reserva</button></div>' : '') + '</div>'; }).join('')
      : '<p class="muted">Você não tem reservas neste aparelho.</p>');
    $('shX').onclick = closeSheet;
    Array.prototype.forEach.call($('sheet').querySelectorAll('[data-rescan]'), function (b) { b.onclick = function () {
      if (b.dataset.certo !== '1') { b.dataset.certo = '1'; b.textContent = 'Cancelar mesmo? Toque de novo'; return; }
      b.disabled = true; rpc('liquida_reserva_cancelar', { p_chave: rs[+b.dataset.rescan].chave }).then(function () { toast('Reserva cancelada.', 'ok'); abrirMinhasReservas(); }).catch(function (x) { toast(x.message, 'bad'); abrirMinhasReservas(); });
    }; });
  }).catch(function (x) { toast(x.message, 'bad'); closeSheet(); });
}

/* ---------- favoritas (só no celular do cliente) ---------- */
function favs() { try { var v = JSON.parse(localStorage.getItem('cc-favs') || '[]'); return Array.isArray(v) ? v.filter(function (x) { return typeof x === 'number'; }) : []; } catch (e) { return []; } }
function ehFav(id) { return favs().indexOf(id) >= 0; }
function trocaFav(id) { var f = favs(), i = f.indexOf(id); if (i >= 0) f.splice(i, 1); else f.unshift(id); try { localStorage.setItem('cc-favs', JSON.stringify(f.slice(0, 60))); } catch (e) {} return i < 0; }
var CORACAO = '<svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true"><path d="M12 20.5s-7.5-4.6-9.4-9.3C1.4 8 3.4 4.5 6.9 4.5c2 0 3.6 1.1 4.6 2.6 1-1.5 2.6-2.6 4.6-2.6 3.5 0 5.5 3.5 4.3 6.7C18.5 15.9 12 20.5 12 20.5z" fill="currentColor"/></svg>';

/* ---------- preço da oferta ou do serviço ---------- */
function precoOf(o, grande) {
  if (o.tipo === 'servico') return '<span class="ofpor' + (grande ? ' big' : '') + '">' + (o.preco ? '<small>a partir de</small> ' + brl(o.preco) : 'Sob orçamento') + '</span>';
  return '<span class="ofpor' + (grande ? ' big' : '') + '">' + brl(o.preco) + '</span>';
}
/* "até hoje às 21h37", "até amanhã às 9h", "até 06/12 às 18h" */
function ateQuando(iso) {
  var d = new Date(iso), ag = new Date();
  var mesmo = function (a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate(); };
  var am = new Date(ag.getTime() + 86400000);
  var q = mesmo(d, ag) ? 'hoje' : mesmo(d, am) ? 'amanhã' : dm(iso);
  return 'até ' + q + ' às ' + hhmm(iso);
}
function precoTexto(o) { return o.tipo === 'servico' ? (o.preco ? 'a partir de ' + brl(o.preco) : 'sob orçamento') : brl(o.preco_antes) + ' → ' + brl(o.preco) + ' (-' + o.desconto + '%)'; }
/* Vantagem da vitrine (script 85 do banco): o que a loja dá a quem a procura por causa da vitrine. Uma por loja, escolhida de uma lista pronta.
   Em banco sem o script, o.loja.vantagem não vem e nada disto aparece. As reservas antigas guardam a vantagem prometida na época (r.vantagem). */
var VANT_ICO = '<svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="9" width="18" height="12" rx="2"/><path d="M3 13h18M12 9v12M12 9c-1.5-4-6-4-6-1.5S9 9 12 9zm0 0c1.5-4 6-4 6-1.5S15 9 12 9z"/></svg>';
function vantTxt(v) { return v ? v.charAt(0).toLowerCase() + v.slice(1) : ''; }      /* "Brinde na retirada" vira "brinde na retirada", para vir depois dos dois-pontos */
/* Como o cliente fala com a loja pela vitrine: 'zap' (WhatsApp), 'tel' (ligação) ou '' (sem telefone que o site consiga abrir). A chamada da vantagem acompanha. */
function contatoTipo(c) { var l = c ? waLink(c, '') : ''; return !l ? '' : /^tel:/.test(l) ? 'tel' : 'zap'; }
var VANT_ROT = { zap: 'Chame e ganhe', tel: 'Ligue e ganhe', '': 'Vantagem' };
/* A entrega grátis vale só dentro da cidade. O aviso aparece para o cliente, na oferta, e para a loja, ao escolher a vantagem. */
var VANT_ENTREGA = 'Entrega grátis na cidade', VANT_ENTREGA_SO = 'Só dentro da cidade: não vale para o interior nem para a Argentina.';
function vantRot(loja) { return VANT_ROT[contatoTipo(loja && loja.contato)]; }
function vantSelo(o) { var v = o.loja && o.loja.vantagem; return v ? '<span class="ofvant">' + VANT_ICO + '<span>' + vantRot(o.loja) + ': ' + esc(vantTxt(v)) + '</span></span>' : ''; }
function vantLinha(rot, v) { return v ? '<span class="resvant">' + VANT_ICO + '<span>' + rot + ' <b>' + esc(vantTxt(v)) + '</b></span></span>' : ''; }
function selos(o) {
  return (o.pix_desconto ? '<span class="sel pix">-' + o.pix_desconto + '% no Pix</span>' : '') + (o.loja && o.loja.entrega ? '<span class="sel">Faz entrega</span>' : '') + (o.loja ? seloAberta(o.loja) : '');
}

/* ---------- vitrine pública ---------- */
function tokCliente() { try { return localStorage.getItem('cc-token') || null; } catch (e) { return null; } }
/* Endereço da vitrine: guarda busca (q), categoria (c), ordenação (ord), faz entrega (ent), abertas agora (ab) e loja,
   para o cliente compartilhar o link de uma busca e usar o botão voltar. A oferta aberta continua em ?o=. */
var V_SEG_URL = { '__lojas': 'lojas', '__fav': 'favoritas', '__servicos': 'servicos' };
function vDaUrl() {
  var q = new URLSearchParams(location.search), c = q.get('c') || '', seg = c;
  Object.keys(V_SEG_URL).forEach(function (k) { if (V_SEG_URL[k] === c) seg = k; });
  var ord = q.get('ord') || ''; if (['preco', 'recentes', 'termina', 'desconto'].indexOf(ord) < 0) ord = '';
  return { seg: seg, busca: (q.get('q') || '').slice(0, 80), ordem: ord, entrega: q.get('ent') === '1', abertas: q.get('ab') === '1', loja: /^[0-9a-f-]{36}$/i.test(q.get('loja') || '') ? q.get('loja') : null };
}
function vUrl(V, oferta) {
  var q = new URLSearchParams();
  if (V.busca) q.set('q', V.busca);
  if (V.seg) q.set('c', V_SEG_URL[V.seg] || V.seg);
  if (V.ordem) q.set('ord', V.ordem);
  if (V.entrega) q.set('ent', '1');
  if (V.abertas) q.set('ab', '1');
  if (V.loja) q.set('loja', V.loja);
  if (oferta) q.set('o', oferta);
  var t = q.toString(); return location.pathname + (t ? '?' + t : '');
}
function vChave(x) { return [x.seg || '', x.busca || '', x.ordem || '', x.entrega ? 1 : 0, x.abertas ? 1 : 0, x.loja || ''].join('|'); }
function vGuardaUrl() {                    /* a cada mudança de busca ou filtro: cria um passo no "voltar" */
  var V = ui.v; if (!V || MODE !== 'liquida') return;
  try { if (vChave(vDaUrl()) !== vChave(V)) history.pushState({ v: 1 }, '', vUrl(V)); } catch (e) {}
}
/* Rodízio entre lojas: a ordem das lojas é sorteada uma vez por visita (por aba). A mesma semente vale até a aba fechar,
   para o "Ver mais" e o botão voltar continuarem na mesma ordem. */
function vSemente() {
  if (!ui.vSem) {
    try { ui.vSem = sessionStorage.getItem('cc-vit-sorte'); } catch (e) {}
    if (!/^[0-9]{1,12}$/.test(ui.vSem || '')) { ui.vSem = String(Math.floor(Math.random() * 1e9) + 1); try { sessionStorage.setItem('cc-vit-sorte', ui.vSem); } catch (e) {} }
  }
  return ui.vSem;
}
function carregarVitrine(mais) {
  var V = ui.v;
  if (!V) { V = ui.v = vDaUrl(); V.pag = 1; V.lista = []; }
  if (!mais) { V.pag = 1; V.aviso = V.avisoProx || ''; V.avisoProx = ''; vGuardaUrl(); }
  V.carregando = true;
  var p = V.seg === '__fav'
    ? Promise.all([rpc('liquida_vitrine', { p_segmento: '__nada', p_busca: null, p_ordem: null, p_pagina: 1, p_token: tokCliente() }), rpc('liquida_favoritas', { p_ids: favs(), p_token: tokCliente() })])
      .then(function (r) { if (!r[0].fechada) { r[0].ofertas = r[1]; } return r[0]; })
    : V.seg === '__lojas'
      ? Promise.all([rpc('liquida_vitrine', { p_segmento: '__nada', p_busca: null, p_ordem: null, p_pagina: 1, p_token: tokCliente() }), rpc('liquida_lojas', { p_token: tokCliente() })])
        .then(function (r) { if (!r[0].fechada) { r[0].ofertas = []; r[0].lojas = (r[1] && r[1].lojas) || []; } return r[0]; })
      : rpc('liquida_vitrine', { p_segmento: V.seg || null, p_busca: V.busca || null, p_ordem: V.ordem || (V.busca ? null : 'rodizio:' + vSemente()), p_pagina: V.pag, p_token: tokCliente(), p_loja: V.loja || null, p_entrega: !!V.entrega });
  return p.then(function (r) {
      V.carregando = false; V.dados = r;
      if (!r.fechada && !V.busca && !V.ordem && V.seg !== '__fav' && V.seg !== '__lojas') V.temRod = r.ordem === 'rodizio';   /* banco sem o script 48 responde "desconto" */
      if (!r.fechada) { var novas = (V.seg === '__fav' || V.seg === '__lojas') ? r.ofertas : r.ofertas.slice(0, 24); V.lista = mais ? V.lista.concat(novas) : novas; V.mais = V.seg !== '__fav' && V.seg !== '__lojas' && r.ofertas.length > 24;
        /* total do filtro atual: vem do banco (script 83); sem ele, só dá para saber quando não há filtro nenhum */
        V.total = typeof r.total === 'number' ? r.total : (!V.seg && !V.busca && !V.loja && !V.entrega ? Number(r.total_ofertas) || 0 : 0); }
      render();
    }).catch(function (e) { V.carregando = false; V.erro = e.message; render(); });
}
/* No alto da vitrine cabem até 4 ofertas-relâmpago: primeiro uma de cada loja (a que termina antes), depois as demais. O resto abre no botão. */
var REL_TOPO = 4;
function relTopo(lista, todas) {
  if (todas || lista.length <= REL_TOPO) return lista;
  var visto = {}, a = [], b = [];
  lista.forEach(function (o) { var k = o.loja && (o.loja.id || o.loja.nome); if (k != null && visto[k]) b.push(o); else { visto[k] = 1; a.push(o); } });
  return a.concat(b).slice(0, REL_TOPO);
}
function rLiquida() {
  var V = ui.v;
  if (!V || (!V.dados && !V.erro)) return carregando();
  if (!V.dados) { view.innerHTML = card('Não foi possível carregar as ofertas', V.erro); return; }
  var r = V.dados, camp = r.campanha_ativa;
  faixaTeste(AMBIENTE === 'teste' || (!r.fechada && !!r.previa), !r.fechada && r.previa && !r.teste ? 'Vitrine em testes — só a administração vê esta prévia' : null);
  semIndice(!!(r.fechada || r.previa));
  if (r.fechada) {      /* o público, enquanto a vitrine não abre: página neutra, sem nome nem datas de campanha */
    view.innerHTML = '<div class="liq-hero"><p class="eyebrow">Circuito do Comércio · ' + esc(CIDX.nome) + '</p><h1>Ofertas do comércio de ' + esc(CIDX.nome) + '.</h1><p>A vitrine de ofertas das lojas da cidade está em preparação. Em breve, ofertas reais com o preço anterior informado, a loja no mapa e o WhatsApp a um toque.</p>' +
      '<p><a class="btn sm" href="' + BASE + '/" style="text-decoration:none">Ir para o Circuito do Comércio</a></p><p style="margin:10px 0 0;font-size:14px"><a href="/sobre/" style="color:inherit">Conheça o Circuito do Comércio</a></p></div>';
    return;
  }
  var lista = V.abertas ? V.lista.filter(function (o) { return abertaAgora(o.loja.horario) === true; }) : V.lista;
  var ljs = (r.lojas || []).filter(function (l) { return !V.abertas || abertaAgora(l.horario) === true; });
  var segs = [['', 'Todas'], ['__lojas', 'Por loja'], ['__fav', 'Favoritas'], ['__servicos', 'Serviços']].concat((r.segmentos || LIQ_SEG).map(function (s) { return [s, s]; }));
  var titulo = V.seg === '__lojas' ? 'Lojas com ofertas' : V.loja ? 'Ofertas de ' + esc(r.loja_nome || '') : V.seg === '__fav' ? 'Suas favoritas' : V.seg === '__servicos' ? 'Serviços' : V.busca ? 'Resultado para "' + esc(V.busca) + '"' : V.seg ? esc(V.seg) : 'Todas as ofertas';
  view.innerHTML = '<div class="stack liq">' +
    (r.previa ? '<div class="wait"><div><b>' + (r.teste ? 'Ambiente de testes.' : 'Prévia da administração.') + '</b><br><span class="muted">' + (r.teste ? 'Você está logado como cliente de teste e vê só as ofertas das lojas de teste. O público não vê esta página.' : 'O público ainda vê "em preparação". Abra a vitrine no painel da administração, aba Liquida.') + '</span></div></div>' : '') +
    (camp
      ? '<section class="liq-hero"><p class="eyebrow">' + esc(r.nome) + ' · ' + dm(r.d1) + ' a ' + dm(r.d2) + '</p><h1>Uma cidade inteira em liquidação.</h1><p class="liq-desc">Preços baixos de verdade, com o preço anterior informado. Encontre a oferta, veja a loja e chame no WhatsApp.</p>'
      : '<section class="liq-hero calmo"><p class="eyebrow">Circuito do Comércio · ' + esc(CIDX.nome) + '</p><h1>Ofertas do comércio de ' + esc(CIDX.nome) + '.</h1><p class="liq-desc">Ofertas reais das lojas da cidade, com o preço anterior informado. Veja se a loja está aberta, chame no WhatsApp ou trace a rota.</p>' +
        (r.campanha_futura ? '<p class="liq-prox">Vem aí: <b>' + esc(r.nome) + '</b>, de ' + dm(r.d1) + ' a ' + dm(r.d2) + '.</p>' : '')) +
    '<form class="liq-busca" id="lbf" role="search"><label class="sr" for="lb">Buscar oferta</label><input type="search" id="lb" placeholder="' + esc((r.exemplos || []).length ? 'Buscar: ' + r.exemplos.join(', ') + '…' : 'Buscar produto ou loja') + '" value="' + esc(V.busca) + '"><button class="btn" type="submit">Buscar</button></form>' +
    '<div class="liq-num"><span><b>' + r.total_ofertas + '</b> ofertas</span><span><b>' + r.total_lojas + '</b> lojas</span>' + (r.relampago.length ? '<span><b>' + r.relampago.length + '</b> relâmpago agora</span>' : '') + '</div></section>' +
    '<div class="chips chips-full" role="group" aria-label="Filtros">' + segs.map(function (s) { return '<button type="button" data-seg="' + esc(s[0]) + '" aria-pressed="' + (V.seg === s[0] && !V.loja) + '">' + esc(s[1]) + (s[0] === '__fav' && favs().length ? ' (' + favs().length + ')' : '') + (s[0] === '__lojas' ? ' (' + r.total_lojas + ')' : '') + '</button>'; }).join('') +
    '<button type="button" id="labertas" class="chip-ab" aria-pressed="' + !!V.abertas + '">Abertas agora</button><button type="button" id="lentrega" class="chip-ab" aria-pressed="' + !!V.entrega + '">Faz entrega</button></div>' +
    '<button class="liq-res" type="button" id="lres"' + (resChaves().length ? '' : ' hidden') + '>Minhas reservas<span>Ver</span></button>' +
    '<div class="chips chips-min" role="group" aria-label="Filtros">' +
      '<button type="button" data-seg="__lojas" aria-pressed="' + (V.seg === '__lojas') + '">Por loja (' + r.total_lojas + ')</button>' +
      '<button type="button" id="lfiltros" aria-pressed="' + !!filtroAtivo(V) + '">Filtros' + (filtroAtivo(V) ? ' · ' + esc(filtroNome(V)) : '') + '</button></div>' +
    (r.relampago.length && !V.seg && !V.busca && !V.loja ? '<section class="stack" style="gap:12px"><div class="headrow"><h2>Ofertas-relâmpago</h2><span class="muted">Valem por poucas horas ou até acabar o estoque.</span></div><div class="ofgrid">' + relTopo(r.relampago, V.relTodas).map(ofCard).join('') + '</div>' +
      (!V.relTodas && r.relampago.length > REL_TOPO ? '<button class="btn ghost" type="button" id="lrelTodas" style="align-self:center;width:auto">Ver todas as ' + r.relampago.length + ' ofertas-relâmpago</button>' : '') + '</section>' : '') +
    '<section class="stack" style="gap:12px"><div class="headrow"><h2>' + titulo + '</h2>' +
    (V.seg === '__fav' || V.seg === '__lojas' ? '' : '<label class="liq-ord">Ordenar <select id="lo">' + ordOpcoes(V) + '</select></label>') + '</div>' +
    (V.aviso ? '<p class="liq-nota">' + esc(V.aviso) + '</p>' : '') +
    (V.busca && r.busca_parcial && lista.length ? '<p class="liq-nota">Não achamos ofertas com todas as palavras de "' + esc(V.busca) + '". Estas têm parte delas.</p>' : '') +
    (V.loja ? '<button class="link" type="button" id="lvolta" style="align-self:flex-start;padding-left:0">Voltar para as lojas</button>' : '') +
    (V.seg === '__lojas'
      ? (ljs.length ? (ljs.some(function (l) { return l.lat != null; }) ? '<div class="mapbox big" id="lqmap"><p class="mapmsg">Carregando o mapa…</p></div>' : '') + '<div class="ljgrid">' + ljs.map(ljCard).join('') + '</div>' : '<p class="muted">' + (V.abertas ? 'Nenhuma loja aberta agora.' : 'Nenhuma loja com oferta no ar ainda.') + '</p>')
      : lista.length ? '<div class="ofgrid">' + lista.map(ofCard).join('') + '</div>'
      : '<div class="stack" style="gap:12px"><p style="margin:0"' + (V.busca ? '' : ' class="muted"') + '>' + (V.seg === '__fav' ? 'Toque no coração de uma oferta para guardar aqui. Fica salvo só neste celular.' : V.busca ? '<b>Não encontramos nada para "' + esc(V.busca) + '"' + (V.seg || V.entrega || V.abertas ? ' com os filtros escolhidos' : '') + '.</b>' : V.abertas ? 'Nenhuma loja destas ofertas está aberta agora.' : V.entrega ? 'Nenhuma oferta de loja que faz entrega' + (V.seg ? ' nesta categoria.' : '.') : 'Nenhuma oferta encontrada' + (V.seg ? ' nesta categoria.' : ' ainda.')) + '</p>' +
        (V.busca ? '<p class="muted" style="margin:0">Confira a escrita, tente uma palavra só ou escolha uma categoria:</p><div class="chips">' + (r.segmentos || LIQ_SEG).map(function (c) { return '<button type="button" data-cat="' + esc(c) + '">' + esc(c) + '</button>'; }).join('') + '</div>' : '') +
        (V.busca || V.seg || V.abertas || V.entrega || V.loja ? '<button class="btn" type="button" id="lzerar" style="align-self:flex-start;width:auto">' + (V.busca ? 'Limpar busca e ver todas as ofertas' : 'Limpar filtros e ver ofertas') + '</button>' : '') +
        (V.busca && (r.sugestoes || []).length ? '<h3 style="margin:8px 0 0">Ofertas com maior desconto</h3><div class="ofgrid">' + r.sugestoes.map(ofCard).join('') + '</div>' : '') + '</div>') +
    (V.mais ? '<button class="btn ghost" type="button" id="lmais" style="align-self:center;width:auto">Ver mais ofertas' + (!V.abertas && V.total > V.lista.length ? ' (' + V.lista.length + ' de ' + V.total + ')' : '') + '</button>' : '') + '</section>' +
    '<section class="liq-regra"><div><h3>Oferta de verdade</h3><p>Toda oferta mostra o preço anterior praticado pela loja.</p></div>' +
    (V.temRod !== false ? '<div><h3>Ordem das ofertas</h3><p>Uma oferta de cada loja por vez. A ordem das lojas é sorteada a cada visita, e nenhuma loja paga para aparecer na frente.</p></div>' : '') + '<div><h3>Achou algo errado?</h3><p>Abra a oferta e toque em "Avisar sobre esta oferta". A organização confere e, se for o caso, retira a oferta.</p></div><div><h3>Onde ficam as lojas</h3><p><button class="link" type="button" id="lqMapa" style="padding:0">Ver no mapa as lojas com oferta</button></p></div></section><p class="muted" style="text-align:center;margin:4px 0 0;font-size:14px"><a href="/sobre/" style="color:inherit">Conheça o Circuito do Comércio</a></p></div>';
  var each = function (sel, fn) { Array.prototype.forEach.call(view.querySelectorAll(sel), fn); };
  each('[data-seg]', function (b) { b.onclick = function () { V.seg = b.dataset.seg; V.loja = null; if (!V.seg || V.seg === '__fav' || V.seg === '__lojas') V.busca = ''; if (!V.busca && V.ordem === 'desconto' && V.temRod === false) V.ordem = ''; carregarVitrine(); }; });
  each('[data-cat]', function (b) { b.onclick = function () { V.seg = b.dataset.cat; V.busca = ''; V.loja = null; V.ordem = ''; carregarVitrine().then(function () { window.scrollTo(0, 0); }); }; });
  each('[data-lj]', function (b) { b.onclick = function () { V.loja = b.dataset.lj; V.seg = ''; V.busca = ''; V.pag = 1; carregarVitrine().then(function () { window.scrollTo(0, 0); }); }; });
  if ($('lvolta')) $('lvolta').onclick = function () { V.loja = null; V.seg = '__lojas'; carregarVitrine().then(function () { window.scrollTo(0, 0); }); };
  if ($('lqMapa')) $('lqMapa').onclick = function () {
    if (V.seg === '__lojas') { var m = $('lqmap') || view.querySelector('.ljgrid'); if (m) m.scrollIntoView({ behavior: 'smooth', block: 'start' }); return; }
    V.seg = '__lojas'; V.loja = null; V.busca = '';
    carregarVitrine().then(function () { var m = $('lqmap') || view.querySelector('.ljgrid'); if (m) m.scrollIntoView({ block: 'start' }); });
  };
  if ($('lqmap')) {
    var alvoMapa = $('lqmap');
    carregarLeaflet().then(function (ok) {
      if (alvoMapa !== $('lqmap')) return;          /* a tela mudou enquanto o mapa baixava */
      if (ok) { desenharMapaVitrine(ljs); return; }
      alvoMapa.innerHTML = '<p class="mapmsg"><span>O mapa não carregou. Confira a internet e <button class="link" type="button" id="lqmapTenta">tente de novo</button>.</span></p>';
      $('lqmapTenta').onclick = function () { alvoMapa.innerHTML = '<p class="mapmsg">Carregando o mapa…</p>'; carregarVitrine(); };
    });
  }
  ofEscalona(view); ofRelogiosLiga();
  each('[data-of]', function (b) { b.onclick = function () { abrirOferta(+b.dataset.of); }; });
  each('[data-fav]', function (b) { b.onclick = function () { var on = trocaFav(+b.dataset.fav); toast(on ? 'Guardada nas favoritas.' : 'Tirada das favoritas.', 'ok'); if (V.seg === '__fav') carregarVitrine(); else render(); }; });
  if ($('labertas')) $('labertas').onclick = function () { V.abertas = !V.abertas; vGuardaUrl(); render(); };
  if ($('lres')) $('lres').onclick = abrirMinhasReservas;
  if ($('lentrega')) $('lentrega').onclick = function () { V.entrega = !V.entrega; carregarVitrine(); };
  if ($('lfiltros')) $('lfiltros').onclick = function () { abrirFiltros(segs, r); };
  if ($('lzerar')) $('lzerar').onclick = function () { V.busca = ''; V.seg = ''; V.abertas = false; V.entrega = false; V.ordem = ''; V.loja = null; V.pag = 1; carregarVitrine().then(function () { window.scrollTo(0, 0); }); };
  $('lbf').addEventListener('submit', function (e) {
    e.preventDefault(); var q = $('lb').value.trim(), cat = V.seg && V.seg.indexOf('__') !== 0 ? V.seg : V.seg === '__servicos' ? 'Serviços' : '';
    V.busca = q; V.loja = null; V.ordem = '';                     /* busca nova: ordena por relevância */
    if (q) { if (cat) V.avisoProx = 'Buscamos em todas as categorias. O filtro "' + cat + '" foi desligado.'; V.seg = ''; }   /* quem digita quer o produto, não o filtro esquecido */
    else if (V.seg === '__fav' || V.seg === '__lojas') V.seg = '';
    $('lb').blur(); carregarVitrine();
  });
  if ($('lo')) $('lo').onchange = function () { V.ordem = $('lo').value; carregarVitrine(); };
  if ($('lrelTodas')) $('lrelTodas').onclick = function () { V.relTodas = true; render(); };
  if ($('lmais')) $('lmais').onclick = function () { $('lmais').disabled = true; V.pag++; carregarVitrine(true); };
}
/* deixa a tabela com N linhas visíveis e o resto na rolagem */
function limitarLinhas(n) {
  Array.prototype.forEach.call(document.querySelectorAll('.tw.rol'), function (tw) {
    var tr = tw.querySelectorAll('tbody tr');
    var info = tw.parentNode.querySelector('.rolinfo');
    if (tr.length <= n) { tw.style.maxHeight = 'none'; if (info) info.textContent = ''; return; }
    var topo = tw.getBoundingClientRect().top;
    var corte = tr[n].getBoundingClientRect().top;
    if (corte > topo) tw.style.maxHeight = Math.round(corte - topo) + 'px';
    if (info) info.textContent = tr.length + ' linhas. Role a tabela para ver as demais.';
  });
}
/* rótulo do botão Filtros no celular */
function filtroAtivo(V) { return (V.seg && V.seg !== '__lojas') || V.abertas || V.entrega || V.ordem; }
var ORD_NOME = { preco: 'Menor preço', recentes: 'Mais recentes', termina: 'Termina primeiro', desconto: 'Maior desconto' };
function ordOpcoes(V) {
  var rod = V.temRod !== false;      /* padrão sem busca: uma oferta de cada loja por vez. Se o banco ainda não tem o rodízio, o padrão segue sendo o maior desconto */
  var o = V.busca ? [['', 'Mais relevantes'], ['desconto', 'Maior desconto']] : rod ? [['', 'Uma de cada loja'], ['desconto', 'Maior desconto']] : [['', 'Maior desconto']];
  o.push(['preco', 'Menor preço'], ['recentes', 'Mais recentes'], ['termina', 'Termina primeiro']);
  var at = !rod && !V.busca && V.ordem === 'desconto' ? '' : V.ordem || '';
  return o.map(function (x) { return '<option value="' + x[0] + '"' + (x[0] === at ? ' selected' : '') + '>' + x[1] + '</option>'; }).join('');
}
function filtroNome(V) {
  if (V.seg === '__fav') return 'Favoritas';
  if (V.seg === '__servicos') return 'Serviços';
  if (V.seg === '__lojas') return 'Por loja';
  if (V.seg) return V.seg;
  if (V.abertas) return 'Abertas agora';
  if (V.entrega) return 'Faz entrega';
  return ORD_NOME[V.ordem] || 'Menor preço';
}
/* folha de filtros: categorias, abertas agora e ordenação, para caber no celular */
function abrirFiltros(segs, r) {
  var V = ui.v;
  var opc = segs.filter(function (x) { return x[0] !== '__lojas'; });
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Filtros</h2>' +
    '<div class="chips" style="margin-bottom:4px">' + opc.map(function (x) {
      return '<button type="button" data-fseg="' + esc(x[0]) + '" aria-pressed="' + (V.seg === x[0] && !V.loja) + '">' + esc(x[1]) + (x[0] === '__fav' && favs().length ? ' (' + favs().length + ')' : '') + '</button>';
    }).join('') + '</div>' +
    '<label class="chk" for="fab"><input type="checkbox" id="fab"' + (V.abertas ? ' checked' : '') + '><span>Mostrar só lojas abertas agora</span></label>' +
    '<label class="chk" for="fen"><input type="checkbox" id="fen"' + (V.entrega ? ' checked' : '') + '><span>Mostrar só lojas que fazem entrega</span></label>' +
    '<label class="f" for="ford">Ordenar<select id="ford">' + ordOpcoes(V) + '</select></label>' +
    '<div class="frow"><button class="btn ghost" type="button" id="flimpa">Limpar filtros</button><button class="btn" type="button" id="fok">Ver ofertas</button></div>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  Array.prototype.forEach.call($('sheet').querySelectorAll('[data-fseg]'), function (b) {
    b.onclick = function () {
      V.seg = b.dataset.fseg; V.loja = null; if (V.seg === '__fav') V.busca = '';
      Array.prototype.forEach.call($('sheet').querySelectorAll('[data-fseg]'), function (o) { o.setAttribute('aria-pressed', String(o === b)); });
    };
  });
  $('flimpa').onclick = function () { V.seg = ''; V.abertas = false; V.entrega = false; V.ordem = ''; V.busca = ''; V.loja = null; closeSheet(); carregarVitrine(); };
  $('fok').onclick = function () { V.abertas = $('fab').checked; V.entrega = $('fen').checked; V.ordem = $('ford').value; closeSheet(); carregarVitrine().then(function () { window.scrollTo(0, 0); }); };
}
/* mapa das lojas que têm oferta no ar: clicar no pino abre as ofertas daquela loja */
function desenharMapaVitrine(lojas) {
  if (!$('lqmap') || !temMapa()) return;
  var com = (lojas || []).filter(function (l) { return l.lat != null; });
  if (!com.length) return;
  if (ui.mapa) { try { ui.mapa.remove(); } catch (e) {} ui.mapa = null; }
  $('lqmap').innerHTML = '';
  ui.mapa = criarMapa($('lqmap'), CENTRO, 14);
  com.forEach(function (l) {
    var n = l.ofertas + (l.ofertas === 1 ? ' oferta' : ' ofertas');
    L.marker([l.lat, l.lng], { icon: pinIcon(l) }).addTo(ui.mapa)
      .bindPopup('<b>' + esc(l.nome) + '</b><br>' + n + (l.menor_preco != null ? ', a partir de ' + brl(l.menor_preco) : '') +
        '<br><a href="#" data-pino="' + esc(l.id) + '">Ver as ofertas</a>');
  });
  try { ui.mapa.fitBounds(L.latLngBounds(com.map(function (l) { return [l.lat, l.lng]; })), { padding: [40, 40], maxZoom: 16 }); } catch (e) {}
  ui.mapa.on('popupopen', function (ev) {
    var a = ev.popup.getElement() && ev.popup.getElement().querySelector('[data-pino]');
    if (a) a.onclick = function (x) { x.preventDefault(); var V2 = ui.v; V2.loja = a.dataset.pino; V2.seg = ''; V2.busca = ''; V2.pag = 1; carregarVitrine().then(function () { window.scrollTo(0, 0); }); };
  });
}
function ljCard(l) {
  var segs = (l.segmentos || []).join(' · ');
  return '<div class="ljc"><button type="button" class="ljmain" data-lj="' + esc(l.id) + '">' +
    '<span class="ljtop">' + (logoOk(l.logo) ? '<span class="ljlogo"><img src="' + l.logo + '" alt=""></span>' : '<span class="ljlogo" style="background:' + corLogo(l.nome) + ';color:#fff">' + esc(iniciais(l.nome)) + '</span>') +
    '<span class="ljid"><b>' + esc(l.nome) + '</b>' + (segs ? '<span class="muted">' + esc(segs) + '</span>' : '') + '</span></span>' +
    '<span class="ljnum"><b>' + l.ofertas + '</b> ' + (l.ofertas === 1 ? 'oferta' : 'ofertas') +
      (l.servicos ? ' · ' + l.servicos + (l.servicos === 1 ? ' serviço' : ' serviços') : '') +
      (l.menor_preco != null ? ' · a partir de ' + brl(l.menor_preco) : '') + '</span>' +
    '<span class="sels">' + (l.desconto_max ? '<span class="sel pix">até -' + l.desconto_max + '%</span>' : '') +
      (l.entrega ? '<span class="sel">Faz entrega</span>' : '') + seloAberta(l) + '</span>' +
    (l.endereco ? '<span class="ljend">' + esc(l.endereco) + '</span>' : '') + '</button></div>';
}
/* Logo da loja no card da oferta: o logotipo cadastrado (imagem de 112 px) ou, sem logo, as iniciais do nome. */
var LOGO_CORES = ['var(--navy)', 'var(--orange)', 'var(--pine)'];
function logoOk(src) { return typeof src === 'string' && /^data:image\/[a-z+]+;base64,[A-Za-z0-9+\/=]+$/.test(src); }
function iniciais(nome) {
  var p = String(nome || '').split(/\s+/).filter(function (w) { return w && !/^(de|da|do|das|dos|e|&|a|o)$/i.test(w); });
  return (p.length > 1 ? p[0].charAt(0) + p[1].charAt(0) : (p[0] || '?').slice(0, 2)).toUpperCase();
}
function corLogo(nome) { var n = String(nome || ''), h = 0; for (var i = 0; i < n.length; i++) h = (h * 31 + n.charCodeAt(i)) >>> 0; return LOGO_CORES[h % LOGO_CORES.length]; }
function ofLogo(l) {
  l = l || {};
  if (logoOk(l.logo)) return '<span class="oflogo"><img src="' + l.logo + '" alt="" loading="lazy"></span>';
  return '<span class="oflogo ini" style="background:' + corLogo(l.nome) + '" aria-hidden="true">' + esc(iniciais(l.nome)) + '</span>';
}
/* Vitrine no celular: duas colunas de ofertas. Com OF_ESCALONADA, cada oferta vai para a coluna mais curta (uma fica "na diagonal"
   da outra, como nos aplicativos de compras) e a ordem da lista continua valendo: quem vem antes fica mais acima.
   Sem ela, as duas colunas ficam alinhadas em linhas, só com o CSS. */
var OF_ESCALONADA = true;
var OF_MQ = window.matchMedia ? window.matchMedia('(max-width:520px)') : null;
function ofEscalona(raiz) {
  if (!OF_ESCALONADA || !OF_MQ || !OF_MQ.matches) return;
  Array.prototype.forEach.call((raiz || view).querySelectorAll('.ofgrid:not(.esc)'), function (g) {
    var cs = Array.prototype.slice.call(g.children); if (cs.length < 2) return;
    var a = document.createElement('div'), b = document.createElement('div'), mede = g.offsetParent !== null;   /* grade escondida não tem altura: alterna */
    a.className = b.className = 'ofcol'; g.classList.add('esc'); g.textContent = ''; g.appendChild(a); g.appendChild(b);
    cs.forEach(function (c, i) { ((mede ? b.offsetHeight < a.offsetHeight : i % 2) ? b : a).appendChild(c); });
  });
}
if (OF_MQ) (function (f) { if (OF_MQ.addEventListener) OF_MQ.addEventListener('change', f); else if (OF_MQ.addListener) OF_MQ.addListener(f); })(function () {
  if (MODE === 'liquida' && ui.v && ui.v.dados && !ui.lock) render();      /* girou o celular ou mudou a largura: redesenha a grade */
});
/* Galeria da oferta aberta. Com mais de uma foto aparecem as setas, o contador ("1/3") e as miniaturas embaixo:
   sem isso a pessoa via a primeira foto e não tinha como saber que havia outras ao lado. Arrastar com o dedo continua valendo. */
var SETA = function (d) { return '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.600" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="' + (d < 0 ? 'M15 5l-7 7 7 7' : 'M9 5l7 7-7 7') + '"/></svg>'; };
function ofGaleriaHtml(fotos, nome) {
  var n = fotos.length;
  return '<div class="ofgalw"><div class="ofgal" id="ofGal"' + (n > 1 ? ' tabindex="0" aria-label="Fotos da oferta: ' + n + '"' : '') + '>' +
    fotos.map(function (f, i) { return '<img src="' + f + '" alt="Foto ' + (i + 1) + (n > 1 ? ' de ' + n : '') + ': ' + esc(nome) + '">'; }).join('') + '</div>' +
    (n > 1 ? '<button type="button" class="ofgnav prev" id="ofGp" aria-label="Foto anterior" disabled>' + SETA(-1) + '</button><button type="button" class="ofgnav next" id="ofGn" aria-label="Próxima foto">' + SETA(1) + '</button>' +
      '<span class="ofgcnt" id="ofGc" aria-hidden="true">1/' + n + '</span>' : '') + '</div>' +
    (n > 1 ? '<div class="ofthumbs" id="ofGt">' + fotos.map(function (f, i) { return '<button type="button" data-gi="' + i + '" aria-label="Ver foto ' + (i + 1) + ' de ' + n + '"' + (i === 0 ? ' aria-current="true"' : '') + '><img src="' + f + '" alt=""></button>'; }).join('') + '</div>' : '');
}
function ofGaleriaLiga() {
  var g = $('ofGal'); if (!g || g.children.length < 2) return;
  var n = g.children.length, t = null, suave = !(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
  var pos = function (i) { return g.children[i].offsetLeft - g.children[0].offsetLeft; };
  var onde = function () { var m = 0, d = 1e9; for (var i = 0; i < n; i++) { var x = Math.abs(pos(i) - g.scrollLeft); if (x < d) { d = x; m = i; } } return m; };
  var marca = function () {
    var a = onde(); $('ofGc').textContent = (a + 1) + '/' + n; $('ofGp').disabled = a === 0; $('ofGn').disabled = a === n - 1;
    Array.prototype.forEach.call($('ofGt').children, function (b, i) { if (i === a) b.setAttribute('aria-current', 'true'); else b.removeAttribute('aria-current'); });
  };
  var ir = function (i) { i = Math.max(0, Math.min(n - 1, i)); if (g.scrollTo) g.scrollTo({ left: pos(i), behavior: suave ? 'smooth' : 'auto' }); else g.scrollLeft = pos(i); };
  g.addEventListener('scroll', function () { if (t) return; t = setTimeout(function () { t = null; if ($('ofGal') === g) marca(); }, 80); });
  $('ofGp').onclick = function () { ir(onde() - 1); }; $('ofGn').onclick = function () { ir(onde() + 1); };
  Array.prototype.forEach.call($('ofGt').children, function (b) { b.onclick = function () { ir(+b.getAttribute('data-gi')); }; });
  g.addEventListener('keydown', function (e) { if (e.key === 'ArrowRight') { ir(onde() + 1); e.preventDefault(); } else if (e.key === 'ArrowLeft') { ir(onde() - 1); e.preventDefault(); } });
}
/* Relógio da oferta-relâmpago: contagem regressiva sobre a foto do card e na oferta aberta.
   Um só intervalo de 1 segundo atualiza todos os relógios que estiverem na tela e se desliga sozinho quando não há nenhum.
   A conta usa a hora do aparelho; quem decide se a oferta ainda vale é sempre o servidor, na próxima carga. */
var RAIO = '<svg viewBox="0 0 24 24" width="14" height="14" fill="currentColor" aria-hidden="true"><path d="M13.500 2 4 13.500h6.500L9.500 22 20 9.500h-6.500z"/></svg>';
function ofRelogio(o, solto) {
  if (!o.relampago_agora || !o.relampago_fim) return '';
  return '<span class="ofclock' + (solto ? ' solto' : '') + '" data-fim="' + esc(o.relampago_fim) + '" aria-hidden="true"><span class="ocl">' + RAIO + '<span class="oct">Termina em</span></span><span class="ocd"></span></span>';
}
function ofRelogios() {
  var ls = document.querySelectorAll('.ofclock[data-fim]'), agora = Date.now(), d2 = function (n) { return (n < 10 ? '0' : '') + n; };
  var aberta = !!($('sheetBg') && $('sheetBg').classList.contains('on'));
  if (!ls.length) { if (ui.relT) { clearInterval(ui.relT); ui.relT = null; } return; }
  Array.prototype.forEach.call(ls, function (el) {
    if (!aberta && el.className.indexOf('solto') >= 0) { el.removeAttribute('data-fim'); return; }   /* a oferta foi fechada: esse relógio não precisa mais andar */
    var r = Math.floor((Date.parse(el.getAttribute('data-fim')) - agora) / 1000), cx = el.querySelector('.ocd'), txt;
    if (isNaN(r)) { el.style.display = 'none'; el.removeAttribute('data-fim'); return; }
    if (r <= 0) {                                             /* acabou com a tela aberta: avisa no próprio card, sem recarregar a lista */
      el.removeAttribute('data-fim'); el.className = el.className.replace(' fim1h', '') + ' acabou'; cx.textContent = 'Encerrou';
      var c = el.closest ? el.closest('.ofc') : null; if (c) c.classList.add('venceu');
      return;
    }
    var h = Math.floor(r / 3600), m = Math.floor(r % 3600 / 60), sg = r % 60;
    txt = h > 99 ? '<i>' + Math.floor(h / 24) + 'd</i><i>' + d2(h % 24) + 'h</i>' : '<i>' + d2(h) + '</i><em>:</em><i>' + d2(m) + '</i><em>:</em><i>' + d2(sg) + '</i>';
    if (el._t !== txt) { cx.innerHTML = txt; el._t = txt; }
    if ((r < 3600) !== (el.className.indexOf(' fim1h') >= 0)) el.className = r < 3600 ? el.className + ' fim1h' : el.className.replace(' fim1h', '');
  });
}
function ofRelogiosLiga() { ofRelogios(); if (!ui.relT && document.querySelector('.ofclock[data-fim]')) ui.relT = setInterval(ofRelogios, 1000); }
/* Últimas unidades: quando a loja informou a quantidade da oferta e ela é de 3 ou menos, o card e a oferta aberta avisam.
   O número é o que a loja cadastrou: nada é inventado e, sem quantidade informada, não aparece aviso nenhum. */
var OF_ULTIMAS = 3;
function ofUltimas(o) {
  var q = o.tipo !== 'servico' ? +o.quantidade : 0;
  return q >= 1 && q <= OF_ULTIMAS ? '<span class="ofult">' + (q === 1 ? 'Última unidade' : 'Últimas ' + q + ' unidades') + '</span>' : '';
}
function ofCard(o) {
  var fav = ehFav(o.id);
  return '<div class="ofc"><button type="button" class="ofmain" data-of="' + o.id + '"><span class="ofimg' + (o.relampago_agora && o.relampago_fim ? ' rel' : '') + '">' + ofFoto(o) + (o.desconto ? '<span class="ofpct">-' + o.desconto + '%</span>' : o.tipo === 'servico' ? '<span class="ofpct serv">Serviço</span>' : '') + (o.destaque ? '<span class="ofdest">Destaque da loja</span>' : '') + ofRelogio(o) + '</span>' +
    '<span class="ofbody"><span class="ofseg">' + esc(o.segmento) + '</span><b>' + esc(o.produto) + '</b>' +
    '<span class="ofmeio"><span class="ofprecos">' + (o.tipo !== 'servico' ? '<span class="muted">De <s>' + brl(o.preco_antes) + '</s></span>' : '') + precoOf(o) +
    (o.relampago_agora ? '<span class="ofrel">Este preço ' + ateQuando(o.relampago_fim) + (o.quantidade && !ofUltimas(o) ? ' · ' + o.quantidade + ' unid.' : '') + '</span>' : o.pagamento ? '<span class="muted">' + esc(o.pagamento) + '</span>' : '') +
    ofUltimas(o) + '<span class="sels">' + selos(o) + '</span>' + vantSelo(o) + '</span>' + ofLogo(o.loja) + '</span>' +
    '<span class="ofloja">' + esc(o.loja.nome) + (o.valida_ate && !o.relampago_agora ? ' · até ' + dm(o.valida_ate) : '') + '</span></span></button>' +
    '<button type="button" class="offav" data-fav="' + o.id + '" aria-pressed="' + fav + '" aria-label="' + (fav ? 'Tirar ' : 'Guardar ') + esc(o.produto) + (fav ? ' das favoritas' : ' nas favoritas') + '">' + CORACAO + '</button></div>';
}
var ZAP_ICO = '<svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 11.5a8.5 8.5 0 0 1-12.6 7.4L3 20l1.2-5.1A8.5 8.5 0 1 1 21 11.5z"/></svg>';
function linkOferta(id) { return location.origin + location.pathname + '?o=' + id; }
function cnpjTxt(c) { c = String(c || '').replace(/[^0-9A-Za-z]/g, ''); return c.length === 14 ? c.slice(0, 2) + '.' + c.slice(2, 5) + '.' + c.slice(5, 8) + '/' + c.slice(8, 12) + '-' + c.slice(12) : ''; }
function abrirOferta(id, semHistorico) {
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><p class="spin">Carregando…</p>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  if (MODE === 'liquida') {
    ui.ofAberta = id;
    ui.ofPorClique = !semHistorico;
    try { var uo = ui.v ? vUrl(ui.v, id) : '?o=' + id; if (semHistorico) history.replaceState({ o: id }, '', uo); else history.pushState({ o: id }, '', uo); } catch (e) {}
  }
  rpc('liquida_oferta', { p_id: id, p_token: tokCliente() }).then(function (o) {
    rpc('liquida_evento', { p_id: id, p_tipo: 'ver' }).catch(function () {});
    var s = o.loja, fotos = (o.fotos || []).filter(fotoOk), V = (ui.v && ui.v.dados) || {}, fav = ehFav(id);
    /* Um caminho só até a loja. A mensagem pronta já diz a oferta e a vantagem que a loja prometeu, para a loja saber o que cumprir. */
    var vant = s.vantagem ? vantTxt(s.vantagem) : '', tipoC = contatoTipo(s.contato), temRota = s.endereco || s.lat != null;
    var vantSo = s.vantagem === VANT_ENTREGA ? '<i class="vantso">' + VANT_ENTREGA_SO + '</i>' : '';      /* entrega grátis: deixa claro até onde vale */
    var wa = s.contato ? waLink(s.contato, 'Olá! Vi no Circuito do Comércio ' + (o.tipo === 'servico' ? 'o serviço "' + o.produto + '"' : 'a oferta "' + o.produto + '" por ' + brl(o.preco)) + (vant ? ', com ' + vant : '') + '. Ainda tem?') : '';
    var validade = o.relampago_agora
      ? (o.valida_ate ? 'Depois do relâmpago, o preço normal da oferta vale até ' + dataBr(o.valida_ate) + '.' : '')
      : o.valida_ate ? 'Até ' + dataBr(o.valida_ate) + ' ou enquanto durar' : V.campanha_ativa ? 'De ' + dm(V.d1) + ' a ' + dm(V.d2) + ' ou até acabar' : 'Enquanto durar';
    /* Quadro de detalhes: entra só a linha que informa algo. "Enquanto durar" e a entrega (que já é selo) ficam de fora. */
    var dl = (o.pagamento ? '<div><dt>Pagamento</dt><dd>' + esc(o.pagamento) + '</dd></div>' : '') +
      (o.pix_desconto ? '<div><dt>No Pix</dt><dd>' + o.pix_desconto + '% de desconto a mais' + (o.preco ? ' (' + brl(o.preco * (1 - o.pix_desconto / 100)) + ')' : '') + '</dd></div>' : '') +
      (o.tipo !== 'servico' && o.quantidade ? '<div><dt>Disponível</dt><dd>' + o.quantidade + (o.quantidade === 1 ? ' unidade' : ' unidades') + '</dd></div>' : '') +
      (validade && validade !== 'Enquanto durar' ? '<div><dt>Válida</dt><dd>' + validade + '</dd></div>' : '');
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button>' +
      (fotos.length ? ofGaleriaHtml(fotos, o.produto) : '') +
      '<div><span class="ofseg">' + esc(o.segmento) + '</span><h2 style="margin-top:4px">' + esc(o.produto) + '</h2>' +
      '<div class="ofprec">' + precoOf(o, true) + (o.tipo !== 'servico' ? '<span class="muted">antes <s>' + brl(o.preco_antes) + '</s></span><span class="pill o">-' + o.desconto + '%</span>' : '') + '</div>' +
      /* Quanto o cliente deixa de pagar, em reais: preço anterior informado pela loja menos o preço que vale agora. */
      (o.tipo !== 'servico' && Number(o.preco_antes) > Number(o.preco) ? '<p class="ofeco" id="ofEco">Você economiza <b>' + brl(o.preco_antes - o.preco) + '</b></p>' : '') +
      (o.relampago_agora ? ofRelogio(o, true) + '<p class="ofate">' + brl(o.preco) + ' ' + ateQuando(o.relampago_fim) + '</p>' : '') +
      (ofUltimas(o) ? '<p style="margin:8px 0 0">' + ofUltimas(o) + '</p>' : '') +
      '<div class="sels" style="margin-top:8px">' + selos(o) + '</div></div>' +
      (!vant ? '' : wa
        ? '<a class="ofvantbox" id="ofVant" href="' + esc(wa) + '" target="_blank" rel="noopener">' + VANT_ICO + '<span><b>' + VANT_ROT[tipoC] + ': ' + esc(vant) + '</b><span>' + vantSo + (tipoC === 'tel' ? 'Vale para quem ligar para a loja por aqui. Toque para ligar.' : 'Vale para quem chamar a loja por aqui. Toque para chamar no WhatsApp.') + '</span></span></a>'
        : '<div class="ofvantbox fixo" id="ofVant">' + VANT_ICO + '<span><b>' + VANT_ROT[tipoC] + ': ' + esc(vant) + '</b><span>' + vantSo + 'Diga na loja que você viu esta oferta no Circuito do Comércio.</span></span></div>') +
      '<div id="ofGrade"></div>' +
      (dl ? '<dl class="ofdl">' + dl + '</dl>' : '') +
      '<div class="ofloja-box">' + sigEl(s) + '<div><b>' + esc(s.nome) + '</b>' + (s.endereco ? '<br><span class="muted">' + esc(s.endereco) + '</span>' : '') + (s.horario ? '<br><span class="muted">' + esc(s.horario) + '</span>' : '') + (cnpjTxt(s.cnpj) ? '<br><span class="muted">CNPJ ' + cnpjTxt(s.cnpj) + '</span>' : '') +
      '<span class="oflinks">' + (s.endereco || s.lat != null ? '<a class="link" href="' + esc(rota(s)) + '" target="_blank" rel="noopener" id="ofRota">Como chegar</a>' : '') +
      (o.outras ? '<button class="link" type="button" id="ofOutras">Ver mais ' + o.outras + (o.outras === 1 ? ' oferta' : ' ofertas') + ' desta loja</button>' : '') + '</span></div></div>' +
      '<div class="oflinks meio"><button class="link" type="button" id="ofFav" aria-pressed="' + fav + '">' + (fav ? 'Tirar das favoritas' : 'Guardar nas favoritas') + '</button>' +
      '<button class="link" type="button" id="ofShare">Compartilhar</button></div>' +
      '<div class="ofseguro"><span><b>Compre com segurança.</b> Pague só na loja. O Circuito do Comércio não recebe pagamentos nem pede Pix adiantado.</span></div>' +
      '<button class="link" type="button" id="ofAv" style="align-self:center">Preço diferente na loja? Avise aqui</button><div id="ofAvBox"></div>' +
      /* Barra de ação: um botão só, sempre à vista no pé da folha. Com celular, chama a loja no WhatsApp; com telefone fixo, liga;
         sem telefone que o site consiga abrir, leva ao caminho até a loja. */
      (wa ? '<div class="ofacao"><a class="btn zap" href="' + esc(wa) + '" target="_blank" rel="noopener" id="ofWa">' + (tipoC === 'tel' ? 'Ligar para a loja' : ZAP_ICO + 'Chamar no WhatsApp') + '</a></div>'
        : temRota ? '<div class="ofacao"><a class="btn" href="' + esc(rota(s)) + '" target="_blank" rel="noopener" id="ofIr">Como chegar à loja</a></div>' : '');
    $('shX').onclick = closeSheet; ofRelogiosLiga(); ofGaleriaLiga();
    rpc('ofertas_grade', { p_ids: [o.id] }).then(function (m) { o.grade = (m && m[o.id]) || null; if ($('ofGrade') && o.grade) $('ofGrade').innerHTML = gradeHtml(o.grade); }).catch(function () {});
    $('ofShare').onclick = function () {
      var url = linkOferta(id);
      var txt = (o.tipo === 'servico' ? o.produto : o.produto + ' por ' + brl(o.preco)) + ' na ' + s.nome + ' — Circuito do Comércio';
      rpc('liquida_evento', { p_id: id, p_tipo: 'ver' }).catch(function () {});
      if (navigator.share) { navigator.share({ title: o.produto, text: txt, url: url }).catch(function () {}); return; }
      var ok = function () { toast('Link copiado. É só colar no WhatsApp.', 'ok'); };
      if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(url).then(ok).catch(function () { prompt('Copie o link da oferta:', url); });
      else prompt('Copie o link da oferta:', url);
    };
    $('ofFav').onclick = function () { var on = trocaFav(id); $('ofFav').textContent = on ? 'Tirar das favoritas' : 'Guardar nas favoritas'; $('ofFav').setAttribute('aria-pressed', String(on)); if (ui.v && ui.v.seg === '__fav') carregarVitrine(); else render(); };
    /* Cada toque que leva à loja entra na conta da oferta: WhatsApp ou ligação (botão e caixa da vantagem) e caminho até a loja. */
    var contaToque = function (el, tipo) { if ($(el)) $(el).addEventListener('click', function () { rpc('liquida_evento', { p_id: id, p_tipo: tipo }).catch(function () {}); }); };
    contaToque('ofWa', 'whatsapp'); if (wa) contaToque('ofVant', 'whatsapp'); contaToque('ofRota', 'rota'); contaToque('ofIr', 'rota');
    if ($('ofOutras')) $('ofOutras').onclick = function () { closeSheet(); ui.v.busca = ''; ui.v.seg = ''; ui.v.loja = s.id; ui.v.pag = 1; carregarVitrine().then(function () { window.scrollTo(0, 0); }); };
    $('ofAv').onclick = function () {
      $('ofAv').hidden = true;
      $('ofAvBox').innerHTML = '<form class="stack" id="avf" style="gap:10px" novalidate><label class="f" for="avt">O que está errado?<textarea id="avt" rows="3" maxlength="300" placeholder="Ex.: o preço anterior não confere, a oferta já acabou…"></textarea></label><div class="err" id="avErr" role="alert"></div><button class="btn sm" type="submit">Enviar aviso</button></form>';
      $('avf').addEventListener('submit', function (e) { e.preventDefault(); var t = $('avt').value.trim();
        rpc('liquida_avisar', { p_id: id, p_texto: t }).then(function () { $('ofAvBox').innerHTML = '<p class="muted" style="margin:0;text-align:center">Obrigado. A organização vai conferir.</p>'; }).catch(function (x) { $('avErr').textContent = x.message; }); });
    };
  }).catch(function (e) { $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><p class="err">' + esc(e.message) + '</p>'; $('shX').onclick = closeSheet; });
}

/* ---------- Instagram: a administração da plataforma publica uma oferta no perfil do Circuito (script 69 do banco) ----------
   A arte é montada aqui, no navegador; a imagem vai para a pasta pública "instagram" do Storage e o banco fala com a Meta.
   A chave do Instagram nunca chega ao site. Em banco sem o script 69, nada disto aparece. */
function igCarrega(forcar) {
  var pinta = function () {
    Array.prototype.forEach.call(document.querySelectorAll('[data-lig]'), function (b) { b.hidden = !ui.ig || !!ui.ig.pedidos; });   /* com a fila de pedidos (script 70), publica-se só a partir dos pedidos */
    if (admOnde() === 'liquida') { admSubPinta(); admNav(); }      /* os pedidos de post entram na conta da aba Gestão e do menu */
    var box = $('igBox'); if (!box || !ui.ig) return;
    var g = ui.ig, ate = g.token_ate ? dataBr(String(g.token_ate).slice(0, 10)) : '';
    var igGd = function (id) { var x = ui.liqA && ui.liqA._g; return x && x.ofertas[id] ? x.ofertas[id] : null; };      /* oferta guardada para a campanha (script 87): o pedido de post avisa */
    box.innerHTML = '<div class="card"><div class="headrow" style="margin-bottom:8px"><h2 style="margin-bottom:0">Instagram</h2><span class="tag ' + (g.conectado ? 'a">Conectado' + (g.usuario ? ' como @' + esc(g.usuario) : '') : 'p">Ainda não conectado') + '</span></div>' +
      '<p class="muted">' + (g.conectado ? (g.pedidos ? 'Quando uma loja pede o post de uma oferta, o pedido aparece aqui. Você confere a arte e publica, ou recusa com um motivo.' : 'Use o botão "Instagram" em uma oferta da lista "Na vitrine". Cada post é publicado na hora, no perfil do Circuito.') + (ate ? ' A chave de reserva vale até ' + ate + '.' : '') : 'Falta conectar o Instagram a este banco. É feito uma vez, pelo SQL Editor.') + '</p>' +
      (g.pedidos ? '<h3 style="font-size:16px;margin:4px 0 8px">Pedidos das lojas' + (g.pedidos.length ? ' <span class="pill o">' + g.pedidos.length + '</span>' : '') + '</h3>' +
        (g.pedidos.length ? g.pedidos.map(function (q) {
          return '<div class="pend liq-item">' + (q.miniatura && fotoOk(q.miniatura) ? '<img class="ofmini" src="' + q.miniatura + '" alt="">' : '<span class="ofmini vazia"></span>') +
            '<div class="who"><b>' + esc(q.produto) + '</b><span class="muted">' + esc(q.loja) + (q.instagram ? ' · @' + esc(q.instagram) : '') + ' · ' + (q.preco_antes && q.preco ? brl(q.preco_antes) + ' → ' + brl(q.preco) + ' · ' : '') + 'pedido em ' + dia(q.em) + ' ' + hhmm(q.em) + '</span>' +
            (!q.na_vitrine ? '<span class="muted">Esta oferta saiu da vitrine.</span>' : igGd(q.oferta) ? '<span class="muted" data-iggd>Guardada para ' + dm(igGd(q.oferta)) + ': ainda não aparece na vitrine.</span>' : '') + '</div>' +
            (g.conectado && q.na_vitrine ? '<button class="btn sm" type="button" data-igpub="' + q.oferta + '">Publicar</button>' : '') +
            '<button class="btn sm ghost" type="button" data-igrec="' + q.id + '" data-nome="' + esc(q.produto) + '">Recusar</button></div>'; }).join('')
          : '<p class="muted" style="margin:0 0 12px">Nenhum pedido aguardando.</p>') + '<h3 style="font-size:16px;margin:14px 0 8px">Últimas publicações</h3>' : '') +
      (g.posts.length ? g.posts.map(function (p) {
        return '<div class="pend"><div class="who"><b>' + esc(p.produto) + '</b><span class="muted">' + esc(p.loja || '') + (p.colaborador ? ' · convite para @' + esc(p.colaborador) : '') + ' · ' + dia(p.em) + ' ' + hhmm(p.em) + '</span>' +
          (p.situacao === 'erro' ? '<span class="err" style="margin:0">' + esc(p.erro || 'Não foi publicado.') + '</span>' : '') + '</div>' +
          '<span class="tag ' + (p.situacao === 'publicado' ? 'a">Publicado' : p.situacao === 'erro' ? 'd">Não publicado' : 'p">Em andamento') + '</span>' +
          (p.permalink ? '<a class="link" href="' + esc(p.permalink) + '" target="_blank" rel="noopener">Ver post</a>' : '') + '</div>'; }).join('') : '<p class="muted" style="margin:0">Nenhuma publicação ainda.</p>') + '</div>';
    Array.prototype.forEach.call(box.querySelectorAll('[data-igpub]'), function (b) { b.onclick = function () { abrirInstagram(+b.dataset.igpub); }; });
    Array.prototype.forEach.call(box.querySelectorAll('[data-igrec]'), function (b) { b.onclick = function () { igRecusar(+b.dataset.igrec, b.dataset.nome); }; });
  };
  if (ui.ig && !forcar) return pinta();
  if (ui.igEm && !forcar && Date.now() - ui.igEm < 60000) return;
  ui.igEm = Date.now();
  rpc('adm_instagram').then(function (g) { ui.ig = g; pinta(); }).catch(function () {});   /* banco sem o script 69: fica tudo escondido */
}
function igRecusar(id, nome) {
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Recusar o pedido</h2><p class="muted" style="margin:0">' + esc(nome || '') + '</p>' +
    '<form class="stack" id="igRf" style="gap:12px" novalidate><label class="f" for="igRm">Motivo (a loja vai ler)<textarea id="igRm" rows="3" maxlength="300" placeholder="Ex.: a foto está escura. Troque a foto e peça de novo."></textarea></label>' +
    '<div class="err" id="igRe" role="alert"></div><button class="btn" type="submit">Recusar o pedido</button></form>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  $('igRf').addEventListener('submit', function (e) { e.preventDefault();
    rpc('adm_instagram_recusar', { p_pedido: id, p_motivo: $('igRm').value.trim() }).then(function () { closeSheet(); toast('Pedido recusado. A loja vê o motivo no painel dela.', 'ok'); igCarrega(true); })
      .catch(function (x) { $('igRe').textContent = x.message; }); });
}
/* Painel da loja: pedir que uma oferta seja publicada no Instagram do Circuito (script 70). Em banco sem o script, nada aparece. */
function liqIgCarrega(forcar) {
  if (ui.liqIg !== undefined && !forcar) return;
  if (ui.liqIgEm && !forcar && Date.now() - ui.liqIgEm < 60000) return;
  ui.liqIgEm = Date.now();
  crpc('loja_instagram').then(function (g) { ui.liqIg = g; liqLojaDesenha(); }).catch(function () { ui.liqIg = null; });
}
var CAM_ICO = '<svg viewBox="0 0 24 24" width="16" height="16" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 8h3l1.6-2.4h6.8L17 8h3a1 1 0 0 1 1 1v9a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V9a1 1 0 0 1 1-1z"/><circle cx="12" cy="13.2" r="3.4"/></svg>';
function liqIgLinha(o, i, ativa) {          /* devolve [situação na linha da oferta, botão] */
  var g = ui.liqIg; if (!g || !g.disponivel) return ['', ''];
  var p = g.pedidos[o.id], semFoto = g.sem_foto.indexOf(o.id) >= 0;
  if (p && p.situacao === 'publicado') return ['<br><span class="tag a">No Instagram</span>' + (p.permalink ? ' <a class="link" href="' + esc(p.permalink) + '" target="_blank" rel="noopener">Ver o post</a>' : ''), ''];
  if (p && p.situacao === 'pedido') return ['<br><span class="tag p">Post no Instagram pedido</span> <span class="muted">A organização vai conferir.</span>', ''];
  if (!ativa) return ['', ''];
  var rec = p && p.situacao === 'recusado' ? '<br><span class="muted">Post no Instagram não publicado' + (p.motivo ? ': ' + esc(p.motivo) : '.') + '</span>' : '';
  if (semFoto) return [rec, ''];
  return [rec, '<button class="btn sm ghost btnig" type="button" data-liig="' + i + '">' + CAM_ICO + (rec ? 'Pedir de novo no Instagram' : 'Post no Instagram') + '</button>'];
}
function abrirPedidoIg(o) {
  var g = ui.liqIg || {};
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Pedir post no Instagram</h2>' +
    '<p style="margin:0"><b>' + esc(o.produto) + '</b></p>' +
    '<p class="muted" style="margin:0">A organização confere e publica a oferta no perfil ' + (g.perfil ? '@' + esc(g.perfil) : 'do Circuito') + '. A sua loja é convidada como colaboradora: aceite o convite no seu Instagram e o post aparece também no seu perfil.</p>' +
    '<form class="stack" id="igPf" style="gap:12px" novalidate><label class="f" for="igPa">@ da sua loja no Instagram<input type="text" id="igPa" autocapitalize="none" autocomplete="off" placeholder="lojaexemplo" value="' + esc(g.instagram || '') + '"></label>' +
    '<p class="hint" style="margin:0">O perfil da loja precisa ser público para receber o convite.</p>' +
    '<div class="err" id="igPe" role="alert"></div><button class="btn hot" type="submit">Pedir o post</button></form>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  $('igPf').addEventListener('submit', function (e) { e.preventDefault();
    var a = $('igPa').value.trim(); if (!a) { $('igPe').textContent = 'Informe o @ da sua loja no Instagram.'; return; }
    crpc('loja_instagram_pedir', { p_oferta: o.id, p_instagram: a }).then(function () { closeSheet(); toast('Pedido enviado. A organização vai conferir e publicar.', 'ok'); liqIgCarrega(true); })
      .catch(function (x) { $('igPe').textContent = x.message; }); });
}
function igLinhas(ctx, txt, larg, max) {
  var pal = String(txt || '').split(/\s+/), out = [], cur = '';
  for (var i = 0; i < pal.length; i++) {
    var t = cur ? cur + ' ' + pal[i] : pal[i];
    if (ctx.measureText(t).width <= larg || !cur) cur = t; else { out.push(cur); cur = pal[i]; }
  }
  if (cur) out.push(cur);
  if (out.length > max) { out = out.slice(0, max); var u = out[max - 1]; while (u.length > 1 && ctx.measureText(u + '…').width > larg) u = u.slice(0, -1); out[max - 1] = u.replace(/[\s,.;:-]+$/, '') + '…'; }
  return out;
}
/* Arte 1080 x 1350 (4:5): foto em cima, faixa azul com produto, preço e loja embaixo. */
function igArte(d) {
  var W = 1080, H = 1350, FOTO = 1040, c = document.createElement('canvas'); c.width = W; c.height = H;
  var x = c.getContext('2d'), T = '"Montserrat","Arial Black",system-ui,sans-serif', B = '"Figtree",system-ui,sans-serif';
  var fontes = document.fonts && document.fonts.load ? Promise.all([document.fonts.load('800 60px Montserrat'), document.fonts.load('600 34px Figtree')]).catch(function () {}) : Promise.resolve();
  var foto = new Promise(function (ok) { if (!d.foto) return ok(null); var im = new Image(); im.onload = function () { ok(im); }; im.onerror = function () { ok(null); }; im.src = d.foto; });
  return Promise.all([foto, fontes]).then(function (r) {
    var im = r[0], servico = d.tipo === 'servico', temAntes = !servico && d.preco_antes && d.preco && +d.preco_antes > +d.preco;
    var pct = temAntes ? Math.round((1 - d.preco / d.preco_antes) * 100) : 0;
    x.fillStyle = '#f8f2e6'; x.fillRect(0, 0, W, H);
    if (im) {                                    /* foto cobrindo o quadro, cortada pelo centro */
      var e = Math.max(W / im.width, FOTO / im.height), w = im.width * e, h = im.height * e;
      x.save(); x.beginPath(); x.rect(0, 0, W, FOTO); x.clip(); x.drawImage(im, (W - w) / 2, (FOTO - h) / 2, w, h); x.restore();
    } else {
      x.fillStyle = '#1d2a44'; x.font = '800 84px ' + T; x.textAlign = 'center'; x.textBaseline = 'middle';
      var ls = igLinhas(x, d.produto, W - 160, 4); ls.forEach(function (l, i) { x.fillText(l, W / 2, FOTO / 2 + (i - (ls.length - 1) / 2) * 100); });
    }
    if (pct > 0) {                               /* selo de desconto */
      x.fillStyle = '#f0532d'; x.beginPath(); x.arc(150, 150, 104, 0, Math.PI * 2); x.fill();
      x.fillStyle = '#fff'; x.textAlign = 'center'; x.textBaseline = 'middle'; x.font = '900 68px ' + T; x.fillText('-' + pct + '%', 150, 154);
    }
    x.fillStyle = '#1d2a44'; x.fillRect(0, FOTO, W, H - FOTO);
    x.textAlign = 'left'; x.textBaseline = 'alphabetic'; x.fillStyle = '#fff'; x.font = '800 44px ' + T;
    var nome = igLinhas(x, d.produto, W - 112, 2); nome.forEach(function (l, i) { x.fillText(l, 56, FOTO + 64 + i * 52); });
    var preco = d.preco ? brl(d.preco) : (servico ? 'Consulte' : '');
    if (temAntes) {                              /* "de R$ X" riscado, logo acima do preço */
      var de = 'de ' + brl(d.preco_antes); x.fillStyle = '#c9d0de'; x.font = '600 32px ' + B; x.fillText(de, 56, H - 144);
      var ld = x.measureText(de).width, lde = x.measureText('de ').width;
      x.strokeStyle = '#c9d0de'; x.lineWidth = 3; x.beginPath(); x.moveTo(56 + lde, H - 155); x.lineTo(56 + ld, H - 155); x.stroke();
    }
    x.fillStyle = '#f7a823'; x.font = '900 82px ' + T; x.fillText(preco, 56, H - 52);
    var lp = x.measureText(preco).width;
    x.textAlign = 'right'; x.fillStyle = '#fff'; x.font = '700 32px ' + B;
    var loja = igLinhas(x, d.loja.nome, Math.max(160, W - 56 - (56 + lp + 48)), 1)[0] || ''; x.fillText(loja, W - 56, H - 92);
    x.fillStyle = '#c9d0de'; x.font = '600 26px ' + B; x.fillText('Circuito do Comércio', W - 56, H - 52);
    return c;
  });
}
function igLegenda(d) {
  var servico = d.tipo === 'servico', temAntes = !servico && d.preco_antes && d.preco && +d.preco_antes > +d.preco;
  var cid = String(d.loja.cidade || '').replace(/[^a-z0-9]/g, '');
  return d.produto + '\n' + (temAntes ? 'De ' + brl(d.preco_antes) + ' por ' + brl(d.preco) + ' (-' + Math.round((1 - d.preco / d.preco_antes) * 100) + '%)' : d.preco ? brl(d.preco) : 'Consulte a loja') +
    '\nNa ' + d.loja.nome + '.\n\nFale com a loja pelo link na bio.\n\n#circuitodocomercio' + (cid ? ' #' + cid : '') + ' #ofertas';
}
function abrirInstagram(id) {
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Publicar no Instagram</h2><p class="spin">Montando a arte…</p>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  var falhou = function (e) { $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Publicar no Instagram</h2><p class="err">' + esc(e.message) + '</p>'; $('shX').onclick = closeSheet; };
  rpc('adm_instagram_oferta', { p_oferta: id }).then(function (d) {
    if (!d.conectado) throw new Error('O Instagram ainda não está conectado a este banco. A conexão é feita uma vez, pelo SQL Editor.');
    return igArte(d).then(function (cv) {
      var previa = cv.toDataURL('image/jpeg', 0.9), ocupado = false, armado = false;
      $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Publicar no Instagram</h2>' +
        '<p class="muted" style="margin:0">O post sai agora no perfil ' + (d.usuario ? '@' + esc(d.usuario) : 'do Circuito') + ', com esta imagem e esta legenda.</p>' +
        (d.ja ? '<p class="ofseguro" style="margin:0"><span><b>Esta oferta já foi publicada</b> em ' + dia(d.ja.em) + '.' + (d.ja.permalink ? ' <a href="' + esc(d.ja.permalink) + '" target="_blank" rel="noopener">Ver o post</a>' : '') + '</span></p>' : '') +
        '<img class="igprev" id="igImg" src="' + previa + '" alt="Arte do post: ' + esc(d.produto) + '">' +
        (d.foto ? '' : '<p class="muted" style="margin:0">Esta oferta não tem foto: a arte sai só com o nome do produto. Com foto, o post rende mais.</p>') +
        '<label class="f" for="igLeg">Legenda<textarea id="igLeg" rows="7" maxlength="2200">' + esc(igLegenda(d)) + '</textarea></label>' +
        '<label class="f" for="igCol">@ da loja no Instagram<input type="text" id="igCol" autocapitalize="none" autocomplete="off" placeholder="lojaexemplo" value="' + esc(d.loja.instagram || '') + '"></label>' +
        '<label class="chk" for="igConv"><input type="checkbox" id="igConv" checked><span><b>Convidar a loja como colaboradora</b> · se ela aceitar, o post aparece também no perfil dela</span></label>' +
        '<div class="err" id="igErr" role="alert"></div><p class="muted" id="igSt" role="status" style="margin:0"></p>' +
        '<button class="btn hot" type="button" id="igOk">Publicar no Instagram</button>';
      $('shX').onclick = function () { if (!ocupado) closeSheet(); };
      var st = function (t) { if ($('igSt')) $('igSt').textContent = t; };
      var espera = function (ms) { return new Promise(function (r) { setTimeout(r, ms); }); };
      var acompanha = function (post, n, comLink) {          /* o Instagram leva alguns segundos para processar a imagem */
        return rpc('adm_instagram_publicar', { p_post: post }).then(function (r) {
          if (r.situacao === 'erro') throw new Error(r.erro || 'O Instagram não publicou o post.');
          if (r.situacao === 'publicado' && (r.permalink || comLink >= 3)) return r;
          if (n >= 20) { if (r.situacao === 'publicado') return r; throw new Error('O Instagram está demorando para processar. Confira daqui a pouco na lista de publicações.'); }
          if (r.situacao === 'publicado') st('Publicado. Buscando o link do post…'); else st('O Instagram está processando a imagem…');
          return espera(r.situacao === 'publicado' ? 1200 : 2500).then(function () { return acompanha(post, n + 1, comLink + (r.situacao === 'publicado' ? 1 : 0)); });
        });
      };
      $('igOk').onclick = function () {
        if (ocupado) return;
        var leg = $('igLeg').value.trim(), col = $('igCol').value.trim(), conv = $('igConv').checked && !!col;
        $('igErr').textContent = '';
        if (leg.length < 3) { $('igErr').textContent = 'Escreva a legenda do post.'; return; }
        if ($('igConv').checked && !col) { $('igErr').textContent = 'Informe o @ da loja ou desmarque o convite.'; return; }
        if (!armado) { armado = true; $('igOk').textContent = 'Confirmar: publicar agora'; st('O post é público e sai na hora. Toque de novo para confirmar.'); return; }
        ocupado = true; $('igOk').disabled = true; st('Guardando a imagem…');
        new Promise(function (ok, no) { cv.toBlob(function (b) { if (b) ok(b); else no(new Error('Não consegui gerar a imagem.')); }, 'image/jpeg', 0.9); }).then(function (blob) {
          if (!sb.storage) throw new Error('Este site não consegue guardar a imagem.');
          var agora = new Date(), caminho = agora.getFullYear() + '/' + ('0' + (agora.getMonth() + 1)).slice(-2) + '/oferta-' + id + '-' + agora.getTime() + '.jpg';
          return sb.storage.from('instagram').upload(caminho, blob, { contentType: 'image/jpeg', cacheControl: '31536000' }).then(function (r) {
            if (r.error) throw new Error('Não consegui guardar a imagem: ' + (r.error.message || 'erro desconhecido') + '.');
            var u = sb.storage.from('instagram').getPublicUrl(caminho);
            return u && u.data && u.data.publicUrl;
          });
        }).then(function (url) {
          if (!url) throw new Error('Não consegui o endereço da imagem.');
          st('Enviando ao Instagram…');
          return rpc('adm_instagram_preparar', { p_oferta: id, p_imagem_url: url, p_legenda: leg, p_colaborador: col || null, p_convidar: conv });
        }).then(function (r) { return acompanha(r.post, 0, 0); }).then(function (r) {
          ocupado = false; ui.ig = null; ui.igEm = 0;
          $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Publicado no Instagram</h2>' +
            '<p style="margin:0">O post de <b>' + esc(d.produto) + '</b> está no ar.' + (conv ? ' A loja @' + esc(col.replace(/^@/, '')) + ' recebeu o convite de colaboração e precisa aceitar no Instagram dela.' : '') + '</p>' +
            (r.permalink ? '<a class="btn" style="text-align:center;text-decoration:none" href="' + esc(r.permalink) + '" target="_blank" rel="noopener" id="igVer">Ver o post</a>' : '<p class="muted" style="margin:0">O link do post aparece na lista de publicações em instantes.</p>');
          $('shX').onclick = function () { closeSheet(); igCarrega(true); };
          igCarrega(true);
        }).catch(function (e) {
          ocupado = false; armado = false; ui.ig = null; ui.igEm = 0; igCarrega(true);
          if ($('igOk')) { $('igOk').disabled = false; $('igOk').textContent = 'Publicar no Instagram'; }
          st(''); if ($('igErr')) $('igErr').textContent = e.message;
        });
      };
    });
  }).catch(falhou);
}

/* ---------- painel do lojista: ofertas ---------- */
var LIQ_SIT = { pendente: ['p', 'Em conferência'], aprovada: ['a', 'Na vitrine'], recusada: ['d', 'Recusada'], retirada: ['d', 'Retirada pela organização'] };
function liqLoja(forcar) {
  if (!$('liqBox')) return;
  if (forcar) { ui.liqIg = undefined; ui.liqIgEm = 0; }      /* a situação dos pedidos de post acompanha a lista de ofertas */
  if (ui.liqL && !forcar) return liqLojaDesenha();
  /* O painel pergunta ao banco se esta loja tem a vitrine liberada: uma chamada leve por visita (e, se falhar, no máximo uma por minuto).
     A maioria das lojas não tem; para elas o painel segue igual e nada mais é chamado. */
  if (!forcar && ui.liqEm && Date.now() - ui.liqEm < 60000) return;
  ui.liqEm = Date.now();
  return crpc('loja_liquida').then(function (L) {
    ui.liqL = L || { liberada: false };
    if (!ui.liqL.liberada) { liqLojaDesenha(); return ui.liqL; }
    lojaQuem();
    return Promise.all([crpc('loja_reservas').catch(function () { return null; }), vendasCarrega(), guardaCarrega()]).then(function (rs) { if (rs[0]) ui.liqR = rs[0]; resVigia(); liqLojaDesenha(); return ui.liqL; });
  }).catch(function () {});
}
/* Vendas informadas pela loja (botão "Vendi"). Só existe depois do script 49 no banco:
   se a função não existir ou falhar, o botão não aparece e o resto do painel segue igual. */
function vendasCarrega() { return crpc('loja_vendas').then(function (v) { ui.liqV = v && v.liberada ? v : null; }).catch(function () { ui.liqV = null; }); }
/* Ofertas guardadas para a campanha (script 87): a loja cadastra agora e a oferta só aparece na vitrine no primeiro dia da campanha.
   O banco responde o dia (vazio se não há campanha por começar) e quais ofertas da loja estão guardadas.
   Sem o script, a função não existe: a opção não aparece e o painel segue igual. */
function guardaCarrega() { return crpc('loja_guardadas').then(function (g) { ui.liqG = g && typeof g === 'object' ? g : null; }).catch(function () { ui.liqG = null; }); }
function guardadaAte(o, G) { var d = G && G.ofertas && o && o.id != null ? G.ofertas[o.id] : null; return d && o.situacao !== 'recusada' && o.situacao !== 'retirada' ? d : null; }
/* A loja informa quantas unidades vendeu de uma oferta. O valor é unidades × preço da oferta naquele momento.
   Se a oferta tem quantidade informada, ela baixa sozinha; ao zerar, a oferta fica "Esgotada" e sai da vitrine.
   Sem oferta (o == null), a folha mostra só os registros dos últimos 7 dias, para desfazer um engano. */
function abrirVendi(o) {
  var V = ui.liqV || { recentes: [] }, max = o && o.quantidade ? Math.min(999, o.quantidade) : 999;
  var regs = (V.recentes || []).filter(function (r) { return !o || r.oferta === o.id; });
  var lista = regs.length ? '<h3 style="margin:18px 0 0;font-size:16px">' + (o ? 'Registros desta oferta' : 'Registros dos últimos 7 dias') + '</h3>' + regs.map(function (r) {
    return '<div class="pend"><div class="who"><b style="font-size:15px">' + r.quantidade + ' un. · ' + brl(r.valor) + '</b><span class="muted">' + (o ? '' : esc(r.produto) + ' · ') + dia(r.em) + ' ' + hhmm(r.em) + (r.por ? ' · ' + esc(r.por) : '') + '</span></div><button class="link" type="button" data-vdes="' + r.id + '">Desfazer</button></div>';
  }).join('') : (o ? '' : '<p class="muted">Nenhum registro nos últimos 7 dias.</p>');
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>' + (o ? 'Registrar venda' : 'Vendas registradas') + '</h2>' +
    (o ? '<form class="stack" id="vdf" style="gap:12px" novalidate><p style="margin:0"><b>' + esc(o.produto) + '</b><br><span class="muted">' + brl(o.preco) + ' cada' + (o.quantidade ? ' · ' + o.quantidade + (o.quantidade === 1 ? ' unidade' : ' unidades') + ' na oferta' : '') + '</span></p>' +
      '<div class="vdq"><span>Unidades vendidas</span><div class="vdst"><button type="button" class="btn sm ghost" id="vdMenos" aria-label="Uma a menos">−</button><input type="text" id="vdq" inputmode="numeric" maxlength="3" value="1" aria-label="Unidades vendidas"><button type="button" class="btn sm ghost" id="vdMais" aria-label="Uma a mais">+</button></div></div>' +
      '<p class="vdtot">Total: <b id="vdTot">' + brl(o.preco) + '</b></p>' +
      (function () {      /* o lembrete da reserva só aparece para a loja que ainda tem reserva antiga em aberto */
        var dica = (o.quantidade ? 'A quantidade da oferta baixa sozinha. Ao zerar, a oferta sai da vitrine até você informar a nova quantidade. ' : '') +
          (resVivas().length ? 'Reserva marcada como retirada já entra na soma: não registre de novo aqui.' : '');
        return dica ? '<p class="hint" style="margin:0">' + dica.trim() + '</p>' : ''; })() +
      '<div class="err" id="vdErr" role="alert"></div><button class="btn" type="submit">Registrar venda</button></form>' : '') + lista;
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  Array.prototype.forEach.call($('sheet').querySelectorAll('[data-vdes]'), function (b) { var armado = false; b.onclick = function () {
    if (!armado) { armado = true; b.textContent = 'Confirmar: desfazer'; return; }
    b.disabled = true; crpc('loja_venda_desfazer', { p_id: +b.dataset.vdes }).then(function (r) { closeSheet(); toast('Registro desfeito.' + (r && r.quantidade != null ? ' A quantidade da oferta voltou para ' + r.quantidade + '.' : ''), 'ok'); liqLoja(true); }).catch(function (x) { b.disabled = false; toast(x.message, 'bad'); }); }; });
  if (!o) return;
  var num = function () { var n = parseInt($('vdq').value, 10); return isNaN(n) ? 0 : n; };
  var pinta = function () { var n = num(); $('vdTot').textContent = brl((n > 0 ? n : 0) * o.preco); $('vdErr').textContent = ''; };
  $('vdMenos').onclick = function () { $('vdq').value = Math.max(1, num() - 1); pinta(); };
  $('vdMais').onclick = function () { $('vdq').value = Math.min(max, num() + 1); pinta(); };
  $('vdq').oninput = pinta;
  $('vdf').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var n = num(), err = !/^\d+$/.test($('vdq').value.trim()) || n < 1 ? 'Informe quantas unidades vendeu.' :
      n > max ? (o.quantidade ? 'A oferta tem só ' + o.quantidade + ' na quantidade informada. Corrija a quantidade da oferta se chegou mais.' : 'No máximo 999 unidades por registro.') : '';
    if (err) { $('vdErr').textContent = err; return; }
    var form = ev.target; lock(form, true);
    crpc('loja_vendi', { p_oferta: o.id, p_quantidade: n }).then(function (r) {
      closeSheet(); toast('Venda registrada: ' + r.quantidade + ' un. · ' + brl(r.valor) + '.' + (r.esgotou ? ' A oferta esgotou e saiu da vitrine.' : ''), 'ok'); liqLoja(true);
    }).catch(function (x) { lock(form, false); $('vdErr').textContent = x.message; });
  });
}
function resLojaCarrega() { return crpc('loja_reservas').then(function (r) { ui.liqR = r; resVigia(); resLojaDesenha(); lojaNav(); }).catch(function () {}); }
/* A vitrine não faz mais reserva. O painel só confere de minuto em minuto enquanto a loja tiver reserva antiga em aberto
   (o cliente ainda pode cancelar e o prazo ainda pode vencer); sem reserva em aberto, não chama o banco à toa. */
function resVivas() { return ((ui.liqR && ui.liqR.reservas) || []).filter(function (r) { return r.situacao === 'pedida' || r.situacao === 'confirmada'; }); }
function resVigia() {
  var viva = resVivas().length > 0;
  if (viva && !ui.resTimer) ui.resTimer = setInterval(function () { if (MODE === 'loja' && $('liqBox') && lojaTemVitrine() && !document.hidden) resLojaCarrega(); }, 60000);
  if (!viva && ui.resTimer) { clearInterval(ui.resTimer); ui.resTimer = null; }
}
function resLojaDesenha() {
  var box = $('resBox'), R = ui.liqR, L = ui.liqL; if (!box || !R) return;
  var vivas = resVivas(), velhas = R.reservas.filter(function (r) { return vivas.indexOf(r) < 0; });
  var item = function (r) {
    var st = RES_SIT[r.situacao] || ['p', r.situacao], nomeLoja = (data && data.loja && data.loja.nome) || 'loja';
    var msg = (r.situacao === 'pedida' ? 'Olá, ' + r.nome + '! Recebemos a sua reserva nº ' + r.codigo + ' ("' + r.produto + '") na ' + nomeLoja + '.'
      : 'Olá, ' + r.nome + '! Sua reserva nº ' + r.codigo + ' ("' + r.produto + '") está separada na ' + nomeLoja + '. Pode retirar até ' + dia(r.expira_em) + ' às ' + hhmm(r.expira_em) + '. O pagamento é na loja.') +
      (r.vantagem ? ' Sua vantagem por reservar: ' + vantTxt(r.vantagem) + '.' : '');
    return '<div class="resi"><div class="headrow" style="margin:0"><b>' + (r.quantidade > 1 ? r.quantidade + ' x ' : '') + esc(r.produto) + (r.preco != null ? ' · ' + brl(r.preco) : '') + '</b><span class="tag ' + st[0] + '">' + (r.situacao === 'pedida' ? 'Nova' : st[1]) + '</span></div>' +
      '<span>' + esc(r.nome) + ' · <a href="' + esc(waLink(r.whatsapp, msg)) + '" target="_blank" rel="noopener">' + esc(fone(r.whatsapp)) + '</a> · reserva nº <b>' + esc(r.codigo) + '</b></span>' +
      (r.obs ? '<span class="muted">Obs.: ' + esc(r.obs) + '</span>' : '') +
      vantLinha('Você prometeu:', r.vantagem) +
      '<span class="muted">Pedida em ' + dia(r.em) + ' às ' + hhmm(r.em) + (r.situacao === 'pedida' ? ' · responda até ' + dia(r.expira_em) + ' às ' + hhmm(r.expira_em) : r.situacao === 'confirmada' ? ' · o cliente retira até ' + dia(r.expira_em) + ' às ' + hhmm(r.expira_em) : '') + '</span>' +
      (r.situacao === 'pedida' ? '<div class="btns" style="gap:14px"><button class="btn sm hot" type="button" data-res="confirmar" data-id="' + r.id + '">Tenho: separei o produto</button><button class="link" type="button" data-res="recusar" data-id="' + r.id + '">Não tenho</button></div>'
        : r.situacao === 'confirmada' ? '<div class="btns" style="gap:14px"><button class="btn sm" type="button" data-res="retirada" data-id="' + r.id + '">O cliente retirou</button><button class="link" type="button" data-res="nao_veio" data-id="' + r.id + '">Não veio</button></div>'
        : r.situacao === 'vencida' ? '<div class="btns"><button class="link" type="button" data-res="retirada" data-id="' + r.id + '">O cliente apareceu e retirou</button></div>' : '') + '</div>'; };
  /* Arquivo das encerradas, em dois grupos: as compradas (o cliente retirou) e as que não viraram venda (canceladas, não retiradas, vencidas ou sem o produto). */
  var comp = velhas.filter(function (r) { return r.situacao === 'retirada'; }), perd = velhas.filter(function (r) { return r.situacao !== 'retirada'; });
  var compV = comp.reduce(function (t, r) { return t + (r.preco != null ? r.preco * r.quantidade : 0); }, 0);
  /* A vitrine não reserva mais. A caixa do alto só existe enquanto houver reserva antiga em aberto, para a loja terminar de atender;
     as encerradas ficam recolhidas abaixo da lista de ofertas, até saírem sozinhas do arquivo (60 dias). */
  box.innerHTML = !vivas.length ? '' : '<div class="resloja"><h3 style="margin:0">Reservas de clientes' + (R.abertas ? ' <span class="pill o">' + R.abertas + (R.abertas === 1 ? ' nova' : ' novas') + '</span>' : '') + '</h3>' +
    vivas.map(item).join('') +
    '<p class="muted" style="margin:0">A vitrine não faz mais reservas: estas chegaram antes. Responda em até 24 horas; depois de confirmar, o cliente tem 48 horas para retirar. Toque no telefone para avisar pelo WhatsApp.</p></div>';
  var arq = $('resArq');
  if (arq) arq.innerHTML = (comp.length ? '<details class="recant resarq" data-arq="compradas"><summary>Reservas antigas compradas (' + comp.length + ')' + (compV ? ' · ' + brl(compV) : '') + '</summary>' + comp.map(item).join('') + '</details>' : '') +
    (perd.length ? '<details class="recant resarq" data-arq="perdidas"><summary>Reservas antigas canceladas ou não retiradas (' + perd.length + ')</summary>' + perd.map(item).join('') + '</details>' : '');
  Array.prototype.forEach.call(Array.prototype.slice.call(box.querySelectorAll('[data-res]')).concat(arq ? Array.prototype.slice.call(arq.querySelectorAll('[data-res]')) : []), function (b) { b.onclick = function () {
    var ac = b.dataset.res;
    if ((ac === 'recusar' || ac === 'nao_veio') && b.dataset.certo !== '1') { b.dataset.certo = '1'; b.textContent = (ac === 'recusar' ? 'Não tenho' : 'Não veio') + ': confirmar'; return; }
    b.disabled = true;
    crpc('loja_reserva_situacao', { p_id: +b.dataset.id, p_acao: ac }).then(function () { toast({ confirmar: 'Reserva confirmada. Avise o cliente pelo WhatsApp.', recusar: 'Reserva recusada.', retirada: 'Retirada registrada.', nao_veio: 'Marcada como não retirada.' }[ac], 'ok'); return resLojaCarrega(); })
      .catch(function (x) { b.disabled = false; toast(x.message, 'bad'); resLojaCarrega(); });
  }; });
}
/* Compromisso da vitrine: a loja aceita uma vez, antes da primeira oferta. Fica gravado com data e versão. */
var COMPROMISSO_V = '1.0';
var COMPROMISSO = [
  'O preço e as condições anunciados valem na loja enquanto a oferta estiver no ar, para qualquer cliente, até acabar a quantidade informada.',
  'O "preço anterior" é o preço que a loja realmente praticava antes da oferta.',
  'A venda e o pagamento acontecem na loja. A loja não usa o anúncio para pedir pagamento adiantado.',
  'A loja é a única responsável pelo que anuncia e por cumprir a oferta, conforme o Código de Defesa do Consumidor. O Circuito do Comércio apenas divulga.',
  'A organização pode conferir, retirar ofertas e suspender a loja da vitrine. Toda criação e alteração de oferta fica registrada.'
];
function comCompromisso(depois) {
  var L = ui.liqL; if (!L || L.compromisso) { depois(); return; }
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Compromisso da vitrine</h2>' +
    '<p class="muted" style="margin:0">Antes da primeira oferta, a loja assume este compromisso com o cliente. É uma vez só.</p>' +
    '<ol class="compr">' + COMPROMISSO.map(function (t) { return '<li>' + esc(t) + '</li>'; }).join('') + '</ol>' +
    '<label class="chk" for="cpOk"><input type="checkbox" id="cpOk"><span><b>Li e aceito o compromisso</b> em nome da loja</span></label>' +
    '<p class="err" id="cpErr" role="alert"></p><button class="btn hot" type="button" id="cpVai">Aceitar e continuar</button>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  $('cpVai').onclick = function () {
    if (!$('cpOk').checked) { $('cpErr').textContent = 'Marque a caixa para aceitar.'; return; }
    var b = this; b.disabled = true;
    crpc('loja_liquida_compromisso', { p_versao: COMPROMISSO_V }).then(function () { L.compromisso = true; L.compromisso_em = new Date().toISOString(); depois(); })
      .catch(function (e) { b.disabled = false; $('cpErr').textContent = e.message || 'Não deu para salvar. Tente de novo.'; });
  };
}
function liqLojaDesenha() {
  var box = $('liqBox'), L = ui.liqL; if (!box || !L) return;
  if (!L.liberada) { if (box.innerHTML) box.innerHTML = ''; return; }
  lojaNav(); edLiqAvisoPinta();      /* a resposta "vitrine liberada" chega depois da primeira pintura: o aviso do início ganha o convite e o botão */
  var V = ui.liqV;                                                        /* vendas informadas; nulo enquanto o script 49 não estiver no banco */
  var G = ui.liqG, gd = function (o) { return o.situacao === 'aprovada' && !o.vencida ? guardadaAte(o, G) : null; };      /* dia em que a oferta guardada aparece; nulo = não está guardada */
  var esgotada = function (o) { return o.situacao === 'aprovada' && o.tipo !== 'servico' && o.quantidade === 0; };
  var os = L.ofertas, ap = os.filter(function (o) { return o.situacao === 'aprovada' && !o.vencida && !esgotada(o); }).length, min = L.min_ofertas || 0, ab = abertaAgora(L.horario), ng = os.filter(function (o) { return !!gd(o); }).length;
  var tc = os.length && os[0].loja ? contatoTipo(os[0].loja.contato) : 'zap';      /* como o cliente chama esta loja: o texto da vantagem fala a mesma língua do selo */
  var venc = os.filter(function (o) { return o.vencida && o.situacao === 'aprovada'; });
  box.innerHTML = '<div class="card liq-box"><div class="headrow" style="margin-bottom:8px"><h2 style="font-size:20px;margin-bottom:0">Vitrine de ofertas' + (os.length ? ' <span class="pill o">' + os.length + '</span>' : '') + ' <span class="pill tst">em testes</span></h2><button class="btn sm hot" type="button" id="liqNova">Nova oferta</button><button class="btn sm ghost" type="button" id="liqPlan">Planilha</button></div>' + '<div id="resBox"></div>' +
    '<p class="muted" style="margin:0 0 10px">' + (L.publica ? 'A vitrine está aberta ao público o ano todo.' : 'A vitrine ainda não está aberta ao público: cadastre e ajuste suas ofertas com calma.') + ' Campanha: <b>' + esc(L.nome) + '</b>, de ' + dm(L.d1) + ' a ' + dm(L.d2) + '.' + (G && G.inicio ? ' <span id="liqGdDica">Para deixar uma oferta pronta para a campanha, marque "Guardar para o dia ' + dm(G.inicio) + '" ao cadastrar.</span>' : '') + '</p>' +
    '<label class="chk" for="liqEnt"><input type="checkbox" id="liqEnt"' + (L.entrega ? ' checked' : '') + '><span><b>Minha loja faz entrega</b> · aparece o selo "Faz entrega" nas suas ofertas</span></label>' +
    (L.vantagens ? '<div class="vantbox" id="liqVant"><b>' + VANT_ICO + 'Quem chama a loja pela vitrine ganha:</b><div class="vantops">' +
      (L.vantagem && !ui.vantAb ? '<span class="vantsel">' + esc(L.vantagem) + '</span><button class="link" type="button" id="liqVantTroca">Trocar</button>'      /* já escolhida: uma linha só */
        : [''].concat(L.vantagens).map(function (v) { return '<button type="button" data-vant="' + esc(v) + '" aria-pressed="' + ((L.vantagem || '') === v) + '">' + (v ? esc(v) : 'Nada') + '</button>'; }).join('')) + '</div>' +
      '<span class="muted">' + (L.vantagem ? 'Suas ofertas mostram o selo "' + VANT_ROT[tc] + ': ' + esc(vantTxt(L.vantagem)) + '". ' + (tc === 'zap' ? 'A mensagem do cliente no WhatsApp já chega dizendo o que você prometeu.' : 'Vale para o cliente que disser que viu a oferta na vitrine.')
        : 'Um toque e todas as suas ofertas ganham o selo "' + VANT_ROT[tc] + '". É um motivo a mais para o cliente procurar a sua loja.') + '</span>' +
      (L.vantagem === VANT_ENTREGA ? '<span class="muted" id="liqVantSo"><b>Entrega grátis:</b> o cliente é avisado de que vale só dentro da cidade, sem interior e sem Argentina.</span>' : '') + '</div>' : '') +
    '<p class="muted" style="margin:8px 0 10px">' + (ab == null ? 'O selo "Aberta agora" usa o horário da sua loja. Escreva o horário assim: <b>seg a sex 8h30 às 18h30, sáb 8h às 12h</b>.' : 'Selo "Aberta agora" ativo, pelo horário: ' + esc(L.horario) + '.') + '</p>' +
    (min ? '<div class="meter" aria-label="' + ap + (ng ? ' ofertas, mínimo ' : ' ofertas na vitrine, mínimo ') + min + '"><span style="width:' + Math.min(100, Math.round(ap / min * 100)) + '%"></span></div><p class="muted" style="margin:6px 0 4px">' + (ng ? (ap >= min ? '<b>' + ap + ' ofertas, contando ' + ng + (ng === 1 ? ' guardada' : ' guardadas') + '.</b> O mínimo de ' + min + ' já está cumprido.' : '<b>' + ap + ' de ' + min + '</b> ofertas mínimas, contando ' + ng + (ng === 1 ? ' guardada.' : ' guardadas.'))
        : ap >= min ? '<b>' + ap + ' ofertas na vitrine.</b> O mínimo de ' + min + ' já está cumprido.' : '<b>' + ap + ' de ' + min + '</b> ofertas mínimas na vitrine.') + ' Inclua uma oferta de destaque com preço excepcional.</p>' : '') +
    (V && V.total.registros ? '<p style="margin:6px 0 10px"><span class="liq-vend">Vendas registradas: ' + V.total.unidades + (V.total.unidades === 1 ? ' unidade' : ' unidades') + ' · ' + brl(V.total.valor) + '</span> <button class="link" type="button" id="liqVendVer">Ver registros</button></p>' : '') +
    (venc.length ? '<div class="wait" style="margin-bottom:10px"><div><b>' + venc.length + (venc.length === 1 ? ' oferta vencida' : ' ofertas vencidas') + '</b><br><span class="muted">Renove todas de uma vez com uma nova validade.</span></div><div class="frow" style="align-items:flex-end"><label class="f" for="liqRenAte" style="margin:0">Nova validade<input type="date" id="liqRenAte" value="' + esc(L.d2 && L.d2 >= hojeISO() ? L.d2 : maisDias(30)) + '"></label><button class="btn sm" type="button" id="liqRen">Renovar todas</button></div></div>' : '') +
    (os.length ? os.map(function (o, i) { var esg = esgotada(o), g = gd(o), st = o.vencida ? ['d', 'Vencida'] : esg ? ['d', 'Esgotada'] : g ? ['gd', 'Guardada para ' + dm(g)] : LIQ_SIT[o.situacao], vo = V && V.ofertas ? V.ofertas[o.id] : null, ig = liqIgLinha(o, i, o.situacao === 'aprovada' && !o.vencida && !esg && !g);
      return '<div class="pend liq-item">' + ofFoto(o, 'ofmini') + '<div class="who"><b>' + esc(o.produto) + (o.destaque ? ' <span class="tag p">Destaque</span>' : '') + (o.tipo === 'servico' ? ' <span class="tag">Serviço</span>' : '') + '</b><span class="muted">' + precoTexto(o) + (o.pix_desconto ? ' · -' + o.pix_desconto + '% no Pix' : '') + (o.valida_ate ? ' · até ' + dataBr(o.valida_ate) : '') + (o.tipo !== 'servico' && o.quantidade ? ' · ' + o.quantidade + ' unid.' : '') + (o.relampago_inicio ? ' · relâmpago ' + dia(o.relampago_inicio) + ' ' + hhmm(o.relampago_inicio) + '–' + hhmm(o.relampago_fim) : '') + '</span>' +
        '<span><span class="tag ' + st[0] + '">' + st[1] + '</span>' + (o.situacao === 'aprovada' && L.publica && !g ? ' <span class="muted">' + o.ver + (o.ver === 1 ? ' visualização · ' : ' visualizações · ') + o.whatsapp + ' WhatsApp</span>' : '') +
        (vo ? ' <span class="liq-vend">' + vo.unidades + (vo.unidades === 1 ? ' vendida' : ' vendidas') + ' · ' + brl(vo.valor) + '</span>' : '') +
        (esg && !o.vencida ? '<br><span class="muted">Informe a nova quantidade para a oferta voltar à vitrine.</span>' : '') + (o.motivo ? '<br><span class="muted">Motivo: ' + esc(o.motivo) + '</span>' : '') + ig[0] + '</span></div>' +
        (V && o.situacao === 'aprovada' && o.preco != null && !esg && !g ? '<button class="btn sm" type="button" data-livend="' + i + '">Vendi</button>' : '') + ig[1] +
        (o.situacao !== 'retirada' ? '<button class="btn sm ghost" type="button" data-lied="' + i + '">' + (o.vencida ? 'Renovar' : esg ? 'Repor' : 'Editar') + '</button>' : '<button class="link" type="button" data-lidel="' + o.id + '">Remover</button>') + '</div>'; }).join('')
      : '<p class="muted" style="margin:0">Nenhuma oferta ainda. Cadastre pelo menos ' + (min || 1) + ', com fotos e o preço anterior real.</p>') +
    '<div id="resArq"></div>' +
    '<p class="muted" style="margin:10px 0 0">A oferta entra na vitrine assim que você publica. Desconto acima de 80% passa antes pela organização, para evitar erro de digitação. Texto com telefone, link ou pedido de pagamento adiantado também passa pela organização. Se clientes avisarem que algo está errado, a oferta sai do ar até a organização conferir. Ofertas vencidas saem sozinhas. Toda alteração fica registrada.' + (L.compromisso_em ? ' Compromisso da vitrine aceito em ' + dataBr(String(L.compromisso_em).slice(0, 10)) + '.' : '') + '</p></div>';
  resLojaDesenha();
  $('liqNova').onclick = function () { comCompromisso(function () { abrirOfertaForm(null); }); };
  $('liqPlan').onclick = function () { comCompromisso(function () { abrirPlanilha(); }); };
  Array.prototype.forEach.call(box.querySelectorAll('[data-lidup]'), function (b) { b.onclick = function () { comCompromisso(function () { abrirOfertaForm(L.ofertas[+b.dataset.lidup], { dup: true }); }); }; });
  Array.prototype.forEach.call(box.querySelectorAll('[data-livend]'), function (b) { b.onclick = function () { abrirVendi(L.ofertas[+b.dataset.livend]); }; });
  Array.prototype.forEach.call(box.querySelectorAll('[data-liig]'), function (b) { b.onclick = function () { abrirPedidoIg(L.ofertas[+b.dataset.liig]); }; });
  liqIgCarrega();
  if ($('liqVendVer')) $('liqVendVer').onclick = function () { abrirVendi(null); };
  if ($('liqRen')) $('liqRen').onclick = function () {
    var ate = $('liqRenAte').value; if (!ate) { toast('Escolha a nova validade.', 'bad'); return; }
    $('liqRen').disabled = true;
    crpc('loja_renovar_vencidas', { p_ate: ate }).then(function (n) { toast(n + (n === 1 ? ' oferta renovada.' : ' ofertas renovadas.'), 'ok'); liqLoja(true); })
      .catch(function (x) { $('liqRen').disabled = false; toast(x.message, 'bad'); });
  };
  if ($('liqVantTroca')) $('liqVantTroca').onclick = function () { ui.vantAb = true; liqLojaDesenha(); };
  Array.prototype.forEach.call(box.querySelectorAll('[data-vant]'), function (b) { b.onclick = function () {
    var v = b.dataset.vant; if ((L.vantagem || '') === v) { ui.vantAb = false; liqLojaDesenha(); return; }
    Array.prototype.forEach.call(box.querySelectorAll('[data-vant]'), function (x) { x.disabled = true; });
    crpc('loja_vantagem', { p_vantagem: v || null }).then(function () {
      L.vantagem = v || null; ui.vantAb = false; L.ofertas.forEach(function (o) { if (o.loja) o.loja.vantagem = L.vantagem; });
      toast(v ? 'Pronto: suas ofertas mostram "' + VANT_ROT[tc] + ': ' + vantTxt(v) + '".' : 'Vantagem retirada das suas ofertas.', 'ok'); liqLojaDesenha();
    }).catch(function (x) { toast(x.message, 'bad'); liqLojaDesenha(); });
  }; });
  $('liqEnt').onchange = function () { var on = $('liqEnt').checked; crpc('loja_entrega', { p_entrega: on }).then(function () { L.entrega = on; toast(on ? 'Selo "Faz entrega" ativado.' : 'Selo "Faz entrega" desativado.', 'ok'); }).catch(function (x) { $('liqEnt').checked = !on; toast(x.message, 'bad'); }); };
  Array.prototype.forEach.call(box.querySelectorAll('[data-lied]'), function (b) { b.onclick = function () { comCompromisso(function () { abrirOfertaForm(L.ofertas[+b.dataset.lied]); }); }; });
  Array.prototype.forEach.call(box.querySelectorAll('[data-lidel]'), function (b) { var armado = false; b.onclick = function () {
    if (!armado) { armado = true; b.textContent = 'Confirmar remoção'; return; }
    b.disabled = true; crpc('loja_oferta_del', { p_id: +b.dataset.lidel }).then(function () { toast('Oferta removida.', 'ok'); liqLoja(true); }).catch(function (x) { toast(x.message, 'bad'); }); }; });
}
function dtLocal(t) { if (!t) return ''; var d = new Date(t), p = function (n) { return String(n).padStart(2, '0'); }; return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate()) + 'T' + p(d.getHours()) + ':' + p(d.getMinutes()); }
/* Formulário de oferta.
   Rápido: quatro campos à vista (foto, nome, preço anterior, preço da oferta); o resto fica em "Mais opções"
   e vem preenchido com o que a loja usou na última oferta. Serve à loja e ao cadastro assistido do adm. */
/* Cadastro por planilha: a loja cola as linhas copiadas do Excel (ou sobe um CSV) e publica tudo de uma vez.
   Colunas: produto, preço anterior, preço da oferta e, opcional, segmento. O resto vem da última oferta da loja. */
function lerLinhasPlanilha(txt, segs) {
  var linhas = String(txt || '').replace(/\r/g, '').split('\n').filter(function (l) { return l.trim(); });
  if (!linhas.length) return [];
  var sep = linhas[0].indexOf('\t') >= 0 ? '\t' : linhas[0].indexOf(';') >= 0 ? ';' : ',';
  var limpa = function (c) { return String(c || '').trim(); };
  var corta = function (l) {      /* respeita campos entre aspas: "89,90" ou "Mesa; 4 lugares" */
    var out = [], cur = '', q = false;
    for (var k = 0; k < l.length; k++) {
      var ch = l.charAt(k);
      if (q) { if (ch === '"') { if (l.charAt(k + 1) === '"') { cur += '"'; k++; } else q = false; } else cur += ch; }
      else if (ch === '"' && !cur.trim()) { q = true; cur = ''; }
      else if (ch === sep) { out.push(cur); cur = ''; }
      else cur += ch;
    }
    out.push(cur); return out;
  };
  var acha = function (x) { x = String(x || '').toLowerCase(); return segs.filter(function (s) { return s.toLowerCase() === x || s.toLowerCase().indexOf(x) === 0 && x.length >= 4; })[0] || ''; };
  var out = [];
  linhas.forEach(function (l, i) {
    var c = corta(l).map(limpa);
    if (i === 0 && /produto/i.test(c[0] || '')) return;     /* cabeçalho */
    var r = { produto: c[0] || '', antes: precoNum(c[1]), oferta: precoNum(c[2]), segTxt: c[3] || '' };
    r.segmento = r.segTxt ? acha(r.segTxt) : '';
    out.push(r);
  });
  return out;
}
function abrirPlanilha() {
  var L = ui.liqL, segs = L.segmentos || LIQ_SEG, pad = ultimaOferta(L.ofertas) || {};
  var estado = { linhas: [] };
  var G = ui.liqG || null, gIni = G && G.inicio ? G.inicio : null, gOn = !!(gIni && pad.id != null && guardadaAte(pad, G));      /* guardar para a campanha: vem como a última oferta salva */
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Cadastrar por planilha</h2>' +
    '<p class="muted" style="margin:0">Três colunas: <b>produto</b>, <b>preço anterior</b> e <b>preço da oferta</b>. Uma quarta, opcional, com o <b>segmento</b>. Selecione as linhas no Excel ou no Google Planilhas, copie e cole aqui.</p>' +
    '<div class="frow" style="margin-top:10px"><button class="btn sm ghost" type="button" id="plModelo">Baixar modelo</button><label class="btn sm ghost" for="plArq" style="text-align:center">Abrir arquivo CSV<input type="file" id="plArq" accept=".csv,.txt,text/csv,text/plain" class="sr"></label></div>' +
    '<label class="f" for="plTxt" style="margin-top:10px">Linhas da planilha<textarea id="plTxt" rows="6" placeholder="Tênis de corrida&#9;299,90&#9;199,90&#10;Mochila escolar&#9;159,90&#9;119,90"></textarea></label>' +
    '<label class="f" for="plSeg">Segmento para as linhas sem segmento<select id="plSeg"><option value="">Escolha</option>' + segs.map(function (s) { return '<option' + (pad.segmento === s ? ' selected' : '') + '>' + esc(s) + '</option>'; }).join('') + '</select></label>' +
    '<p class="hint" style="margin:0">Pagamento, desconto no Pix e validade vêm da sua última oferta' + (pad.pagamento || pad.pix_desconto || pad.valida_ate ? ': ' + esc([pad.pagamento, pad.pix_desconto ? pad.pix_desconto + '% no Pix' : '', pad.valida_ate && !pad.vencida ? 'até ' + dm(pad.valida_ate) : ''].filter(Boolean).join(' · ')) : '') + '. Fotos você coloca depois, em cada oferta.</p>' +
    '<div id="plPrev"></div>' +
    (gIni ? '<label class="chk" for="plGd" style="margin-top:10px"><input type="checkbox" id="plGd"' + (gOn ? ' checked' : '') + '><span><b>Guardar para o dia ' + dm(gIni) + '</b> · as ofertas só aparecem na vitrine quando começar a campanha' + (G.campanha ? ' ' + esc(G.campanha) : '') + '</span></label>' : '') +
    '<div class="err" id="plErr" role="alert"></div>' +
    '<button class="btn hot" type="button" id="plOk" disabled>Publicar</button>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  var validar = function () {
    var segPad = $('plSeg').value;
    estado.linhas.forEach(function (r) {
      r.seg = r.segmento || segPad;
      r.erro = r.produto.length < 3 ? 'Nome do produto muito curto.' : !r.antes || !r.oferta ? 'Falta um dos preços.' : r.oferta >= r.antes ? 'O preço da oferta precisa ser menor que o anterior.' : !r.seg ? (r.segTxt ? 'Segmento "' + r.segTxt + '" não existe. Escolha um segmento acima ou corrija a linha.' : 'Escolha o segmento acima.') : '';
    });
    var ok = estado.linhas.filter(function (r) { return !r.erro; });
    $('plPrev').innerHTML = estado.linhas.length ? '<div class="tw rol" style="max-height:260px;margin-top:6px"><table><thead><tr><th>Produto</th><th class="n">Antes</th><th class="n">Oferta</th><th class="n">Desc.</th><th></th></tr></thead><tbody>' +
      estado.linhas.map(function (r) { return '<tr><td>' + (esc(r.produto) || '<span class="muted">(sem nome)</span>') + (r.erro ? '<div class="plerro">' + esc(r.erro) + '</div>' : '') + '</td><td class="n">' + (r.antes ? brl(r.antes) : '') + '</td><td class="n">' + (r.oferta ? brl(r.oferta) : '') + '</td><td class="n">' + (r.antes && r.oferta && r.oferta < r.antes ? Math.round((1 - r.oferta / r.antes) * 100) + '%' : '') + '</td><td>' + (r.erro ? '<span class="tag d">aviso</span>' : '<span class="tag a">ok</span>') + '</td></tr>'; }).join('') +
      '</tbody></table></div><p class="muted" style="margin:6px 0 0">' + ok.length + ' de ' + estado.linhas.length + ' linhas prontas para publicar.' + (ok.length < estado.linhas.length ? ' As linhas com aviso ficam de fora.' : '') + '</p>' : '';
    var gd = !!($('plGd') && $('plGd').checked);
    $('plOk').disabled = !ok.length; $('plOk').textContent = ok.length ? (gd ? 'Guardar ' : 'Publicar ') + ok.length + (ok.length === 1 ? ' oferta' : ' ofertas') + (gd ? ' para ' + dm(gIni) : '') : gd ? 'Guardar' : 'Publicar';
  };
  var ler = function () { estado.linhas = lerLinhasPlanilha($('plTxt').value, segs).slice(0, 50); $('plErr').textContent = ''; validar(); };
  $('plTxt').oninput = ler; $('plSeg').onchange = validar; if ($('plGd')) $('plGd').onchange = validar;
  $('plModelo').onclick = function () { csv('modelo-ofertas', [['Produto', 'Preço anterior', 'Preço da oferta', 'Segmento (opcional)'], ['Tênis de corrida', '299,90', '199,90', pad.segmento || ''], ['Mochila escolar', '159,90', '119,90', '']]); };
  $('plArq').onchange = function (e) {
    var a = e.target.files && e.target.files[0]; if (!a) return;
    var rd = new FileReader(); rd.onload = function () { $('plTxt').value = String(rd.result || ''); ler(); }; rd.readAsText(a, 'utf-8'); e.target.value = '';
  };
  $('plOk').onclick = function () {
    var fila = estado.linhas.filter(function (r) { return !r.erro; }), feitas = 0, pend = 0, falhas = [];
    if (!fila.length) return;
    var gd = !!($('plGd') && $('plGd').checked), vate = pad.valida_ate && !pad.vencida && !(gd && pad.valida_ate < gIni) ? pad.valida_ate : null;      /* validade da última oferta, se ainda couber na campanha */
    $('plOk').disabled = true; $('plTxt').disabled = true; if ($('plGd')) $('plGd').disabled = true;
    var prox = function () {
      var r = fila.shift();
      if (!r) {
        liqLoja(true);
        $('plOk').textContent = 'Concluído';
        $('plPrev').innerHTML = '<div class="wait"><div><b>' + feitas + (gd ? (feitas === 1 ? ' oferta guardada para ' : ' ofertas guardadas para ') + dm(gIni) : feitas === 1 ? ' oferta publicada' : ' ofertas publicadas') + '</b>' + (pend ? '<br><span class="muted">' + pend + ' com desconto acima de 80% foram para conferência.</span>' : '') +
          (falhas.length ? '<br><span class="muted">Não entraram: ' + falhas.map(function (x) { return esc(x[0]) + ' (' + esc(x[1]) + ')'; }).join('; ') + '</span>' : '') + '</div></div>';
        return;
      }
      $('plOk').textContent = (gd ? 'Guardando ' : 'Publicando ') + (feitas + pend + falhas.length + 1) + '…';
      crpc(gd ? 'loja_oferta_salvar_campanha' : 'loja_oferta_salvar', Object.assign({ p_id: null, p_produto: r.produto, p_segmento: r.seg, p_preco_antes: r.antes, p_preco: r.oferta, p_pagamento: pad.pagamento || null,
        p_quantidade: null, p_destaque: false, p_relampago_inicio: null, p_relampago_fim: null, p_fotos: [], p_tipo: 'oferta',
        p_valida_ate: vate, p_pix_desconto: pad.pix_desconto || null }, gd ? { p_guardar: true } : {}))
        .then(function () { if (r.oferta <= r.antes * 0.2) pend++; else feitas++; })
        .catch(function (x) { falhas.push([r.produto, x.message]); })
        .then(prox);
    };
    prox();
  };
}
/* cadastro assistido: a organização cadastra em nome da loja */
/* Histórico de uma oferta ou de uma loja (adm): quem fez o quê e quando. */
var HIST_CAMPO = { produto: 'Nome', tipo: 'Tipo', segmento: 'Segmento', preco_antes: 'Preço anterior', preco: 'Preço da oferta', pagamento: 'Pagamento', pix_desconto: 'Desconto no Pix',
  quantidade: 'Quantidade', valida_ate: 'Validade', destaque: 'Destaque', relampago_inicio: 'Relâmpago (início)', relampago_fim: 'Relâmpago (fim)', fotos: 'Fotos', situacao: 'Situação', motivo: 'Motivo', inicio: 'Guardada para' };      /* inicio: oferta guardada para a campanha (script 87) */
function histValor(k, v) {
  if (v == null || v === '') return '—';
  if (k === 'preco' || k === 'preco_antes') return brl(v);
  if (k === 'valida_ate' || k === 'inicio') return dataBr(String(v));
  if (k === 'relampago_inicio' || k === 'relampago_fim') return dia(v) + ' ' + hhmm(v);
  if (k === 'situacao') return (LIQ_SIT[v] || ['', v])[1];
  if (k === 'pix_desconto') return v + '%';
  if (v === true) return 'sim'; if (v === false) return 'não';
  return String(v);
}
function abrirHistorico(args, nome) {
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Histórico</h2><p class="muted" style="margin:0">' + esc(nome || '') + '</p><p class="spin">Carregando…</p>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  rpc('adm_oferta_historico', args).then(function (hs) {
    var ACAO = { criou: 'Criou', alterou: 'Alterou', removeu: 'Removeu' };
    var linhas = function (h) {
      if (h.acao === 'criou') { var d = h.depois || {}; return esc(d.produto || '') + ' · ' + (d.preco_antes != null ? brl(d.preco_antes) + ' → ' : '') + (d.preco != null ? brl(d.preco) : 'sob orçamento') + ' · ' + esc(histValor('situacao', d.situacao)) + (d.motivo ? ' (' + esc(d.motivo) + ')' : ''); }
      if (h.acao === 'removeu') { var a = h.antes || {}; return esc(a.produto || '') + ' · ' + (a.preco != null ? brl(a.preco) : 'sob orçamento'); }
      return Object.keys(h.antes || {}).map(function (k) { return '<b>' + (HIST_CAMPO[k] || esc(k)) + ':</b> ' + esc(histValor(k, h.antes[k])) + ' → ' + esc(histValor(k, (h.depois || {})[k])); }).join('<br>');
    };
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>Histórico</h2><p class="muted" style="margin:0">' + esc(nome || '') + (hs.length >= 300 ? ' · últimos 300 registros' : '') + '</p>' +
      (hs.length ? '<div class="hist">' + hs.map(function (h) {
        return '<div class="histi"><span class="muted">' + dia(h.em) + ' ' + hhmm(h.em) + ' · ' + esc(h.quem) + (args.p_loja ? ' · oferta nº ' + h.oferta : '') + '</span><span><span class="tag ' + (h.acao === 'removeu' ? 'd' : h.acao === 'criou' ? 'a' : 'p') + '">' + ACAO[h.acao] + '</span> ' + (args.p_loja && h.acao === 'alterou' ? '<b>' + esc(h.produto || '') + '</b><br>' : '') + linhas(h) + '</span></div>'; }).join('') + '</div>'
        : '<p class="muted">Nenhum registro ainda.</p>');
    $('shX').onclick = closeSheet;
  }).catch(function (e) { toast(e.message || 'Não deu para abrir o histórico.', 'bad'); closeSheet(); });
}
function cadastroAssistido(lojaId, nome) {
  var camp = ui.liqA && ui.liqA.ajustes ? ui.liqA.ajustes.nome : '';
  /* junto com as ofertas da loja vem o que está guardado para a campanha (script 87); sem o script, a opção de guardar não aparece */
  var carregar = function () { return Promise.all([rpc('adm_loja_ofertas', { p_loja: lojaId }), rpc('adm_liquida_guardadas').catch(function () { return null; })]).then(function (v) {
    v[0].guarda = v[1] ? { inicio: v[1].inicio, ofertas: v[1].ofertas || {}, campanha: camp } : null; return v[0]; }); };
  carregar().then(function (r) {
    var adm = { id: lojaId, nome: nome, segmentos: r.segmentos, ofertas: r.ofertas, guarda: r.guarda,
      depois: function () { return carregar().then(function (x) { adm.ofertas = x.ofertas; adm.guarda = x.guarda; ui.liqA = null; if (ui.admAba === 'liquida') rLiqAdm(); return x; }); } };
    abrirOfertaForm(null, { adm: adm });
  }).catch(function (e) { toast(e.message, 'bad'); });
}
function hojeISO() { var d = new Date(), p = function (n) { return String(n).padStart(2, '0'); }; return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate()); }
function maisDias(n) { var d = new Date(Date.now() + n * 86400000), p = function (x) { return String(x).padStart(2, '0'); }; return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate()); }
function ultimaOferta(lista) {
  var os = (lista || []).slice().filter(function (x) { return x.situacao !== 'retirada'; });
  return os.length ? os[os.length - 1] : null;
}
function abrirOfertaForm(o, opts) {
  opts = opts || {};
  var adm = opts.adm || null;                       /* { id, nome, segmentos, ofertas, depois } no cadastro assistido */
  var L = adm ? { segmentos: adm.segmentos, ofertas: adm.ofertas } : ui.liqL;
  var novo = !(o && o.id) || opts.dup;
  var base = o ? JSON.parse(JSON.stringify(o)) : {};
  if (opts.dup) { base._de = base.id; delete base.id; base.destaque = false; base.relampago_inicio = null; base.relampago_fim = null; }
  var pad = novo && !opts.dup ? (ultimaOferta(L.ofertas) || {}) : {};
  /* padrões aprendidos da última oferta da loja */
  if (novo && !opts.dup) {
    base.tipo = base.tipo || pad.tipo;
    base.segmento = base.segmento || pad.segmento;
    base.pagamento = base.pagamento || pad.pagamento;
    base.pix_desconto = base.pix_desconto || pad.pix_desconto;
    base.valida_ate = base.valida_ate || (pad.valida_ate && !pad.vencida ? pad.valida_ate : null);
  }
  o = base;
  var f = { fotos: ((o.fotos) || []).filter(fotoOk) };
  var serv = o.tipo === 'servico', venc = o.vencida && !novo;
  var resumo = [o.segmento, o.pagamento, o.pix_desconto ? o.pix_desconto + '% no Pix' : '', o.valida_ate ? 'até ' + dm(o.valida_ate) : ''].filter(Boolean).join(' · ');
  var esg = !novo && !opts.dup && !serv && o.situacao === 'aprovada' && o.quantidade === 0;   /* esgotou pelo botão "Vendi": fora da vitrine até informar a quantidade */
  var usaExtras = !novo && (o.quantidade || o.destaque || o.relampago_inicio || esg);
  var titulo = adm ? 'Oferta para ' + esc(adm.nome) : opts.dup ? 'Duplicar oferta' : !novo ? (venc ? 'Renovar oferta' : 'Editar oferta') : 'Nova oferta';
  /* guardar para a campanha (script 87): a opção só existe enquanto houver campanha por começar. Oferta nova vem como a última que a loja salvou. */
  var GD = adm ? (adm.guarda || null) : (ui.liqG || null), gIni = GD && GD.inicio ? GD.inicio : null;
  var gEra = !novo && !!guardadaAte(o, GD);      /* editando uma oferta que já está guardada */
  var gOn = !!gIni && (opts.dup ? !!(GD.ofertas && GD.ofertas[base._de]) : novo ? !!(pad.id != null && guardadaAte(pad, GD)) : gEra);
  $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>' + titulo + '</h2>' +
    '<form class="stack" id="lof" style="gap:12px" novalidate>' +
    '<div class="seg" role="group" aria-label="Tipo"><button type="button" data-ltipo="oferta" aria-pressed="' + !serv + '">Produto com desconto</button><button type="button" data-ltipo="servico" aria-pressed="' + serv + '">Serviço</button></div>' +
    '<div><div class="liq-fotos" id="lff"></div><label class="btn sm ghost" for="lfi" style="display:inline-block;margin-top:8px">Tirar ou escolher foto<input type="file" id="lfi" accept="image/*" multiple class="sr"></label> <span class="muted" style="font-size:13px">até 3 · pode cadastrar sem foto e pôr depois</span></div>' +
    '<label class="f" for="lfp"><span id="lfpL">Produto</span><input type="text" id="lfp" maxlength="80" value="' + esc(o.produto || '') + '" placeholder="Ex.: Tênis de corrida" autocomplete="off"></label>' +
    '<div id="lfOf"><div class="frow"><label class="f" for="lfa">Preço anterior (R$)<input type="text" id="lfa" inputmode="decimal" value="' + precoTxt(o.preco_antes) + '" placeholder="199,90"></label><label class="f" for="lfn">Preço da oferta (R$)<input type="text" id="lfn" inputmode="decimal" value="' + (serv ? '' : precoTxt(o.preco)) + '" placeholder="119,90"></label></div>' +
    '<p class="hint" id="lfd" style="margin:6px 0 0">O preço anterior precisa ser o que a loja praticava antes da oferta.</p></div>' +
    '<label class="f" for="lfsv" id="lfSv">Preço a partir de (R$, opcional)<input type="text" id="lfsv" inputmode="decimal" value="' + (serv ? precoTxt(o.preco) : '') + '" placeholder="Deixe em branco para &quot;sob orçamento&quot;"></label>' +
    '<details id="lfGr"><summary><b>Tamanhos e cores</b> <span class="muted" id="lfGrRes">para roupas e calçados</span></summary><div class="stack" style="gap:12px;margin-top:12px">' +
      '<div class="f" style="font-weight:600;font-size:14px">Tamanhos disponíveis<div class="gchips" id="gT"></div>' +
        '<div class="gpre">' + GRADES.map(function (g, i) { return '<button type="button" class="chip" data-gpre="' + i + '">' + g[0] + '</button>'; }).join('') + '</div></div>' +
      '<div class="f" style="font-weight:600;font-size:14px">Cores disponíveis<div class="gchips" id="gC"></div>' +
        '<div class="gpre">' + CORES_COMUNS.map(function (c) { return '<button type="button" class="chip" data-gcor="' + c + '">' + c + '</button>'; }).join('') + '</div></div>' +
      '<p class="hint" style="margin:0">Toque nos botões ou digite e aperte Enter. Tire da lista o que acabar: o cliente vê na oferta os tamanhos e as cores que você tem.</p></div></details>' +
    '<details id="lfMais"' + (usaExtras || !o.segmento ? ' open' : '') + '><summary><b>Mais opções</b>' + (resumo ? ' <span class="muted" id="lfRes">' + esc(resumo) + '</span>' : '') + '</summary><div class="stack" style="gap:12px;margin-top:12px">' +
    '<label class="f" for="lfs">Segmento<select id="lfs"><option value="">Escolha</option>' + (L.segmentos || LIQ_SEG).map(function (s) { return '<option' + (o.segmento === s ? ' selected' : '') + '>' + esc(s) + '</option>'; }).join('') + '</select></label>' +
    '<div class="frow"><label class="f" for="lfg">Pagamento<input type="text" id="lfg" maxlength="80" value="' + esc(o.pagamento || '') + '" placeholder="Pix ou 3x sem juros"></label><label class="f" for="lfpx">Desconto extra no Pix (%)<input type="text" id="lfpx" inputmode="numeric" maxlength="2" value="' + (o.pix_desconto || '') + '" placeholder="Opcional"></label></div>' +
    '<div class="frow"><label class="f" for="lfv">Válida até (opcional)<input type="date" id="lfv" value="' + (o.valida_ate && !venc ? esc(o.valida_ate) : '') + '"></label><label class="f" for="lfq" id="lfQ">' + (esg ? 'Quantidade disponível' : 'Quantidade (opcional)') + '<input type="text" id="lfq" inputmode="numeric" value="' + (o.quantidade || '') + '" placeholder="' + (esg ? 'Quantas há agora' : 'Enquanto durar') + '"></label></div>' +
    '<div class="hint" id="lfQh">' + (esg ? '<b>Oferta esgotada.</b> Informe quantas unidades há agora para ela voltar à vitrine.' : 'Com <b>3 unidades ou menos</b>, a oferta ganha o aviso "Últimas unidades" na vitrine. A quantidade baixa sozinha quando você registra a venda no botão "Vendi".') + '</div>' +
    '<div id="lfExtras"><label class="chk" for="lfx"><input type="checkbox" id="lfx"' + (o.destaque ? ' checked' : '') + '><span><b>Oferta de destaque</b> · preço excepcional, uma por loja</span></label>' +
    '<label class="chk" for="lfr" style="margin-top:12px"><input type="checkbox" id="lfr"' + (o.relampago_inicio ? ' checked' : '') + '><span><b>Oferta-relâmpago</b> · vale por algumas horas (até 24 h). Até 2 por loja ao mesmo tempo.</span></label>' +
    '<div class="frow" id="lfrb" style="margin-top:12px"' + (o.relampago_inicio ? '' : ' hidden') + '><label class="f" for="lfr1">Começa<input type="datetime-local" id="lfr1" value="' + dtLocal(o.relampago_inicio) + '"></label><label class="f" for="lfr2">Termina<input type="datetime-local" id="lfr2" value="' + dtLocal(o.relampago_fim) + '"></label></div></div>' +
    '</div></details>' +
    (gIni ? '<label class="chk" for="lfgd" id="lfGd"><input type="checkbox" id="lfgd"' + (gOn ? ' checked' : '') + '><span><b>Guardar para o dia ' + dm(gIni) + '</b> · só aparece na vitrine quando começar a campanha' + (GD.campanha ? ' ' + esc(GD.campanha) : '') + '</span></label>' : '') +
    '<div class="err" id="lfErr" role="alert"></div>' +
    (novo ? '<div class="frow"><button class="btn hot" type="submit" data-depois="fechar">Publicar</button><button class="btn" type="submit" data-depois="outra">Publicar e cadastrar outra</button></div>'
          : '<button class="btn hot" type="submit" data-depois="fechar">Salvar</button>') +
    (!novo && !adm ? '<div class="oflinks meio" style="margin-top:4px"><button class="link" type="button" id="lfDup">Duplicar esta oferta</button><button class="link" type="button" id="lfDel">Remover oferta</button></div>' : '') +
    '</form>';
  $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
  /* grade: duas listas de etiquetas (tamanhos e cores) */
  var gr = { T: [], C: [], mexeu: false };
  var grDesenha = function (k) {
    var box = $(k === 'T' ? 'gT' : 'gC'); if (!box) return;
    var velho = box.querySelector('input'); if (velho) velho.onblur = null;      /* ao redesenhar, o campo antigo perde o foco: não deixar isso disparar outro redesenho */
    box.innerHTML = gr[k].map(function (v, i) { return '<span class="gchip">' + esc(v) + '<button type="button" data-gx="' + i + '" aria-label="Tirar ' + esc(v) + '">×</button></span>'; }).join('') +
      '<input type="text" maxlength="20" autocomplete="off" aria-label="' + (k === 'T' ? 'Acrescentar tamanho' : 'Acrescentar cor') + '" placeholder="' + (gr[k].length ? 'outro' : k === 'T' ? 'Ex.: 38' : 'Ex.: Preto') + '">';
    Array.prototype.forEach.call(box.querySelectorAll('[data-gx]'), function (b) { b.onclick = function () { gr[k].splice(+b.dataset.gx, 1); gr.mexeu = true; grDesenha(k); }; });
    var inp = box.querySelector('input'), poe = function (foco) { var n0 = gr[k].length; grPoe(k, inp.value.split(/[,;]/)); if (gr[k].length !== n0 || inp.value) { grDesenha(k); if (foco) $(k === 'T' ? 'gT' : 'gC').querySelector('input').focus(); } };
    inp.onkeydown = function (e) { if (e.key === 'Enter' || e.key === ',') { e.preventDefault(); poe(true); } else if (e.key === 'Backspace' && !inp.value && gr[k].length) { gr[k].pop(); gr.mexeu = true; grDesenha(k); $(k === 'T' ? 'gT' : 'gC').querySelector('input').focus(); } };
    inp.onblur = function () { if (inp.value.trim()) poe(false); };
    var n = gr.T.length + gr.C.length; if ($('lfGrRes')) $('lfGrRes').textContent = n ? [gr.T.length ? gr.T.length + (gr.T.length === 1 ? ' tamanho' : ' tamanhos') : '', gr.C.length ? gr.C.length + (gr.C.length === 1 ? ' cor' : ' cores') : ''].filter(Boolean).join(' · ') : 'para roupas e calçados';
  };
  var grPoe = function (k, vs) { vs.forEach(function (v) { v = String(v).replace(/\s+/g, ' ').trim().slice(0, 20); if (v && gr[k].length < 30 && !gr[k].some(function (x) { return x.toLowerCase() === v.toLowerCase(); })) { gr[k].push(v); gr.mexeu = true; } }); };
  grDesenha('T'); grDesenha('C');
  Array.prototype.forEach.call($('lof').querySelectorAll('[data-gpre]'), function (b) { b.onclick = function () { grPoe('T', GRADES[+b.dataset.gpre][1]); grDesenha('T'); }; });
  Array.prototype.forEach.call($('lof').querySelectorAll('[data-gcor]'), function (b) { b.onclick = function () { grPoe('C', [b.dataset.gcor]); grDesenha('C'); }; });
  if (o.id || (opts.dup && base._de)) rpc('ofertas_grade', { p_ids: [o.id || base._de] }).then(function (m) { var g = m && m[o.id || base._de]; if (g && !gr.mexeu && $('gT')) { gr.T = g.tamanhos || []; gr.C = g.cores || []; grDesenha('T'); grDesenha('C'); $('lfGr').open = true; if (opts.dup) gr.mexeu = true; } }).catch(function () {});
  /* guardada e relâmpago não combinam (o relâmpago já tem hora para começar): com o relâmpago marcado, a opção some */
  var gdLigada = function () { return !!($('lfgd') && $('lfgd').checked && !$('lfGd').hidden); };
  var gdPinta = function () {
    if (!$('lfgd')) return;
    $('lfGd').hidden = !serv && $('lfr').checked;
    if (!novo) return;
    var bs = $('lof').querySelectorAll('[data-depois]'), on = gdLigada();
    bs[0].textContent = on ? 'Guardar para ' + dm(gIni) : 'Publicar'; if (bs[1]) bs[1].textContent = on ? 'Guardar e cadastrar outra' : 'Publicar e cadastrar outra';
  };
  var tipo = function (t) {
    serv = t === 'servico'; if ($('lfGr')) $('lfGr').hidden = serv;
    Array.prototype.forEach.call($('lof').querySelectorAll('[data-ltipo]'), function (b) { b.setAttribute('aria-pressed', String(b.dataset.ltipo === t)); });
    $('lfOf').hidden = serv; $('lfSv').hidden = !serv; $('lfExtras').hidden = serv; $('lfQ').hidden = serv; $('lfQh').hidden = serv;
    $('lfpL').textContent = serv ? 'Serviço' : 'Produto'; $('lfp').placeholder = serv ? 'Ex.: Instalação de ar-condicionado' : 'Ex.: Tênis de corrida';
    gdPinta();
  };
  Array.prototype.forEach.call($('lof').querySelectorAll('[data-ltipo]'), function (b) { b.onclick = function () { tipo(b.dataset.ltipo); }; });
  tipo(serv ? 'servico' : 'oferta');
  var fotos = function () {
    $('lff').innerHTML = f.fotos.map(function (d, i) { return '<span class="liq-foto"><img src="' + d + '" alt=""><button type="button" class="link" data-ffx="' + i + '" aria-label="Tirar foto ' + (i + 1) + '">Tirar</button></span>'; }).join('');
    Array.prototype.forEach.call($('lff').querySelectorAll('[data-ffx]'), function (b) { b.onclick = function () { f.fotos.splice(+b.dataset.ffx, 1); fotos(); }; });
  };
  fotos();
  $('lfi').onchange = function (e) {
    var arq = Array.prototype.slice.call(e.target.files || [], 0, 3 - f.fotos.length);
    if (!arq.length) { $('lfErr').textContent = 'No máximo 3 fotos.'; return; }
    var prox = function () { var a = arq.shift(); if (!a) { fotos(); e.target.value = ''; return; } lerFoto(a, function (d) { if (d) f.fotos.push(d); else $('lfErr').textContent = 'Não foi possível ler uma das fotos. Use JPG ou PNG.'; prox(); }); };
    $('lfErr').textContent = ''; prox();
  };
  var calc = function () { var a = precoNum($('lfa').value), n = precoNum($('lfn').value);
    $('lfd').textContent = a && n ? (n < a ? 'Desconto de ' + Math.round((1 - n / a) * 100) + '%.' + (n <= a * 0.2 ? ' Acima de 80%: a organização confere antes de publicar.' : '') : 'O preço da oferta precisa ser menor que o preço anterior.') : 'O preço anterior precisa ser o que a loja praticava antes da oferta.'; };
  $('lfa').oninput = calc; $('lfn').oninput = calc; calc();
  $('lfr').onchange = function () { $('lfrb').hidden = !$('lfr').checked; gdPinta(); };
  if ($('lfgd')) $('lfgd').onchange = gdPinta;
  var depois = 'fechar';
  Array.prototype.forEach.call($('lof').querySelectorAll('[data-depois]'), function (b) { b.onclick = function () { depois = b.dataset.depois; }; });
  if ($('lfDup')) $('lfDup').onclick = function () { abrirOfertaForm(o, { dup: true }); };
  if ($('lfDel')) { var delArmado = false; $('lfDel').onclick = function () {
    if (!delArmado) { delArmado = true; $('lfDel').textContent = 'Confirmar: remover esta oferta'; return; }
    $('lfDel').disabled = true;
    crpc('loja_oferta_del', { p_id: o.id }).then(function () { closeSheet(); toast('Oferta removida.', 'ok'); liqLoja(true); }).catch(function (x) { $('lfDel').disabled = false; $('lfErr').textContent = x.message; }); }; }
  if (novo) { try { $('lfp').focus({ preventScroll: true }); } catch (e) {} }   /* na hora: com atraso, o foco voltava para o nome enquanto a pessoa já digitava o preço */
  $('lof').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var a = precoNum($('lfa').value), n = precoNum($('lfn').value), sv = $('lfsv').value.trim(), svn = precoNum(sv), q = $('lfq').value.trim(), px = $('lfpx').value.trim(),
      rel = !serv && $('lfr').checked, r1 = $('lfr1').value, r2 = $('lfr2').value, v = $('lfv').value;
    var err = $('lfp').value.trim().length < 3 ? 'Informe o produto ou serviço.' : !$('lfs').value ? 'Escolha o segmento, em Mais opções.' :
      !serv && (!a || !n) ? 'Informe os dois preços.' : !serv && n >= a ? 'O preço da oferta precisa ser menor que o preço anterior.' : serv && sv && !svn ? 'Confira o preço do serviço.' :
      px && (!/^\d+$/.test(px) || +px < 1 || +px > 30) ? 'O desconto no Pix vai de 1% a 30%.' :
      !serv && q && !/^\d+$/.test(q) ? 'A quantidade deve ser um número.' : !serv && q && +q < 1 ? 'A quantidade começa em 1.' :
      esg && !serv && !q ? 'Esta oferta está esgotada: informe a quantidade disponível para ela voltar à vitrine.' : rel && (!r1 || !r2) ? 'Informe quando a oferta-relâmpago começa e termina.' :
      gdLigada() && v && v < gIni ? 'A validade termina antes do dia ' + dm(gIni) + ': corrija a validade, em Mais opções.' : '';
    if (err) { $('lfErr').textContent = err; if (!$('lfs').value || (esg && !q)) $('lfMais').open = true; return; }
    var form = ev.target; lock(form, true);
    var args = { p_id: novo ? null : o.id, p_produto: $('lfp').value.trim(), p_segmento: $('lfs').value, p_preco_antes: serv ? null : a, p_preco: serv ? (svn || null) : n, p_pagamento: $('lfg').value.trim() || null,
      p_quantidade: !serv && q ? parseInt(q, 10) : null, p_destaque: !serv && $('lfx').checked, p_relampago_inicio: rel ? new Date(r1).toISOString() : null, p_relampago_fim: rel ? new Date(r2).toISOString() : null, p_fotos: f.fotos,
      p_tipo: serv ? 'servico' : 'oferta', p_valida_ate: v || null, p_pix_desconto: px ? parseInt(px, 10) : null };
    var guardar = gdLigada();
    if (gIni) args.p_guardar = guardar;      /* com a opção na tela, a oferta é salva pela função que também marca ou desmarca o dia */
    var salvar = adm ? rpc(gIni ? 'adm_oferta_salvar_campanha' : 'adm_oferta_salvar', Object.assign({ p_loja: adm.id }, args)) : crpc(gIni ? 'loja_oferta_salvar_campanha' : 'loja_oferta_salvar', args);
    salvar.then(function (id) {
      if (novo && !adm && souFunc()) crpc('loja_oferta_autor', { p_oferta: id }).catch(function () {});      /* anota quem publicou */
      /* a grade vai num segundo passo; se falhar, a oferta já está salva e o aviso diz o que faltou */
      if (!gr.mexeu) return id;
      var g = { p_oferta: id, p_tamanhos: serv ? [] : gr.T, p_cores: serv ? [] : gr.C };
      return (adm ? rpc('adm_oferta_grade', g) : crpc('loja_oferta_grade', g)).then(function () { return id; }, function (x) { toast('Oferta salva, mas os tamanhos e cores não: ' + x.message, 'bad'); return id; });
    }).then(function (id) {
      var recarregar = adm ? adm.depois() : liqLoja(true);
      return Promise.resolve(recarregar).then(function (lista) {
        var os = adm ? (lista && lista.ofertas) || [] : ((ui.liqL && ui.liqL.ofertas) || []);
        var nova = os.filter(function (x) { return x.id === id; })[0];
        var pend = nova && nova.situacao === 'pendente';
        toast(pend ? (nova.motivo || 'A organização confere antes de publicar.') : guardar ? (novo ? 'Guardada. Aparece na vitrine em ' + dm(gIni) + '.' : gEra ? 'Oferta salva. Continua guardada até ' + dm(gIni) + '.' : 'Oferta guardada. Volta à vitrine em ' + dm(gIni) + '.') : novo ? 'Publicada na vitrine.' : gEra ? 'Oferta salva. Já aparece na vitrine.' : 'Oferta salva.', pend ? '' : 'ok');
        if (depois === 'outra') { if (adm) { adm.ofertas = os; abrirOfertaForm(null, { adm: adm }); } else abrirOfertaForm(null); }
        else closeSheet();
      });
    }).catch(function (x) { lock(form, false); $('lfErr').textContent = x.message; });
  });
}

/* Tradução automática português → espanhol (serviço gratuito MyMemory). Só para textos públicos da loja. */
function traduzirES(txt) {
  txt = String(txt || '').trim(); if (!txt) return Promise.resolve('');
  return fetch('https://api.mymemory.translated.net/get?langpair=pt-BR|es-AR&q=' + encodeURIComponent(txt.slice(0, 450)))
    .then(function (r) { return r.json(); })
    .then(function (j) {
      var t = j && j.responseData && j.responseData.translatedText;
      if (!t || j.responseStatus != 200 || /MYMEMORY WARNING|QUERY LENGTH LIMIT|INVALID/i.test(t)) throw new Error('Tradução indisponível agora.');
      var d = document.createElement('textarea'); d.innerHTML = t; return d.value.trim().slice(0, 300);
    });
}
function abrirExperiencias(doCache) {
  var alvo = $('expBox'); if (!alvo) return;
  var topo = '';
  if (!(doCache && ui.expL)) alvo.innerHTML = '<p class="spin">Carregando…</p>';
  (doCache && ui.expL ? Promise.resolve(ui.expL) : rpc('adm_experiencias')).then(function (lista) {
    alvo = $('expBox'); if (!alvo) return; ui.expL = lista;
    var pend = lista.filter(function (l) { return !l.ok; }).length, faltam = lista.filter(function (l) { return !l.experiencia_es; }).length;
    if (pend !== (ui.expPend || 0)) { ui.expPend = pend; admNav(); }
    ui.expPendEm = Date.now();
    alvo.innerHTML = topo +
      '<p class="muted" style="margin:0">A experiência só aparece no mapa e no passaporte depois de aceita. Você pode corrigir o texto antes de aceitar. Se a loja mudar o texto, ele volta para cá.' + (pend ? ' <b>' + pend + ' aguardando.</b>' : '') + '</p>' +
      (faltam ? '<button class="btn sm ghost" type="button" id="exAuto" style="align-self:flex-start">Traduzir para o espanhol as ' + faltam + ' que faltam</button>' : '') +
      '<div class="err" id="exErr" role="alert"></div>' +
      (lista.length ? lista.map(function (l, i) { return '<div class="stack" style="gap:6px;border-top:1px solid var(--line);padding-top:12px"><div class="headrow" style="margin:0"><b>' + esc(l.nome) + '</b><span class="tag ' + (l.ok ? 'a' : 'p') + '" id="exTag' + i + '">' + (l.ok ? 'Aceita' : 'Aguardando') + '</span></div>' +
        '<label class="f" for="exP' + i + '">Texto da experiência<textarea id="exP' + i + '" rows="3" maxlength="300">' + esc(l.experiencia || '') + '</textarea></label>' +
        '<label class="f" for="exT' + i + '">Em espanhol<textarea id="exT' + i + '" rows="2" maxlength="300" placeholder="Texto en español">' + esc(l.experiencia_es || '') + '</textarea></label>' +
        '<div class="btns" style="gap:14px"><button class="btn sm' + (l.ok ? ' ghost' : ' hot') + '" type="button" data-exok="' + i + '">' + (l.ok ? 'Salvar' : 'Aceitar e publicar') + '</button><button class="link" type="button" data-exdel="' + i + '">Remover</button></div></div>'; }).join('') : '<p class="muted">Nenhuma loja cadastrou experiência ainda.</p>');
    var salvarEs = function (i) { return rpc('adm_experiencia_es_salvar', { p_loja: lista[i].id, p_texto: $('exT' + i).value.trim() }).then(function () { lista[i].experiencia_es = $('exT' + i).value.trim(); }); };
    Array.prototype.forEach.call(alvo.querySelectorAll('[data-exok]'), function (b) { b.onclick = function () {
      var i = +b.dataset.exok, era = lista[i].ok; b.disabled = true;
      rpc('adm_experiencia_salvar', { p_loja: lista[i].id, p_texto: $('exP' + i).value.trim(), p_texto_es: $('exT' + i).value.trim() || null }).then(function () {
        lista[i].ok = true; lista[i].experiencia = $('exP' + i).value.trim(); lista[i].experiencia_es = $('exT' + i).value.trim();
        $('exTag' + i).className = 'tag a'; $('exTag' + i).textContent = 'Aceita'; b.className = 'btn sm ghost'; b.textContent = 'Salvar';
        toast(era ? 'Experiência salva.' : 'Experiência aceita e publicada.', 'ok');
        if (!era) { ui.expPend = Math.max(0, (ui.expPend || 1) - 1); admNav(); }
      }).catch(function (x) { toast(x.message, 'bad'); }).then(function () { b.disabled = false; });
    }; });
    Array.prototype.forEach.call(alvo.querySelectorAll('[data-exdel]'), function (b) { b.onclick = function () {
      var i = +b.dataset.exdel;
      if (b.dataset.certo !== '1') { b.dataset.certo = '1'; b.textContent = 'Remover mesmo? Toque de novo'; return; }
      b.disabled = true;
      rpc('adm_experiencia_remover', { p_loja: lista[i].id }).then(function () { toast('Experiência removida. A loja pode escrever outra.', 'ok'); abrirExperiencias(); }).catch(function (x) { b.disabled = false; toast(x.message, 'bad'); });
    }; });
    if ($('exAuto')) $('exAuto').onclick = function () {
      var b = $('exAuto'), fila = lista.map(function (l, i) { return i; }).filter(function (i) { return !lista[i].experiencia_es; }), ok = 0, falha = 0;
      b.disabled = true;
      var prox = function () {
        var i = fila.shift();
        if (i == null) { b.textContent = ok + ' traduzidas e salvas' + (falha ? ', ' + falha + ' sem tradução' : ''); if (falha) $('exErr').textContent = 'O serviço de tradução não respondeu para algumas lojas. Tente de novo mais tarde ou escreva o texto.'; return; }
        b.textContent = 'Traduzindo ' + lista[i].nome + '…';
        traduzirES(lista[i].experiencia).then(function (t) { $('exT' + i).value = t; return salvarEs(i); }).then(function () { ok++; }, function () { falha++; }).then(function () { setTimeout(prox, 400); });
      };
      prox();
    };
  }).catch(function (x) { if ($('expBox')) $('expBox').innerHTML = '<p class="err">' + esc(x.message) + '</p>'; });
}
/* ---------- administração: ambiente de testes ---------- */
function rTestes() {
  if (!ui.testes && !ui.testesCarregando) {
    ui.testesCarregando = true;
    rpc('adm_teste_lista').then(function (r) { ui.testesCarregando = false; ui.testes = r; if (ui.admAba === 'testes') rTestes(); })
      .catch(function (x) { ui.testesCarregando = false; toast(x.message, 'bad'); });
  }
  var T = ui.testes, head = '<div class="stack"><div class="headrow"><h2>Administração da Liquida</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('testes');
  if (!T) { view.innerHTML = head + '<p class="spin">Carregando…</p></div>'; $('out').onclick = sair; ligaAdmAbas(); return; }
  var site = location.origin;
  view.innerHTML = head +
    '<div class="card stack"><h2 style="margin-bottom:0">Ambiente de testes</h2>' +
    '<p class="muted" style="margin:0">Lojas e clientes fictícios para testar a Liquida sem mexer nos dados reais. Eles não aparecem em nenhuma parte do Natal: não carimbam, não oferecem brindes e não entram no sorteio. Clientes de teste veem só as ofertas das lojas de teste.</p>' +
    '<form class="frow" id="tsf" novalidate style="align-items:flex-end"><label class="f" for="tsl">Lojas novas<input type="text" id="tsl" inputmode="numeric" value="3"></label><label class="f" for="tsc">Clientes novos<input type="text" id="tsc" inputmode="numeric" value="5"></label><button class="btn sm hot" type="submit" style="height:50px">Criar</button></form>' +
    '<p class="muted" style="margin:0">Até 10 lojas e 20 clientes por vez.</p></div>' +
    '<div class="card"><div class="headrow" style="margin-bottom:8px"><h2 style="margin-bottom:0">Lojas de teste</h2><a class="btn sm ghost" href="/loja/" target="_blank" rel="noopener" style="text-decoration:none">Abrir painel da loja</a></div>' +
    '<p class="muted">Entre com o CNPJ abaixo e a senha <b>demo2026</b>. A loja de teste já pode cadastrar ofertas na vitrine.</p>' +
    (T.lojas.length ? '<div class="tw"><table><thead><tr><th>Loja</th><th>CNPJ para entrar</th><th>Código do QR</th><th class="n">Ofertas</th></tr></thead><tbody>' +
      T.lojas.map(function (l) { return '<tr><td>' + esc(l.nome) + '</td><td>' + esc(String(l.cnpj || '').replace(/^(\d{2})(\d{3})(\d{3})(\d{4})(\d{2})$/, '$1.$2.$3/$4-$5')) + '</td><td><a href="' + site + '/?l=' + esc(l.codigo) + '" target="_blank" rel="noopener">' + esc(l.codigo) + '</a></td><td class="n">' + l.ofertas + '</td></tr>'; }).join('') + '</tbody></table></div>'
      : '<p class="muted" style="margin:0">Nenhuma loja de teste ainda.</p>') + '</div>' +
    '<div class="card"><div class="headrow" style="margin-bottom:8px"><h2 style="margin-bottom:0">Clientes de teste</h2><a class="btn sm ghost" href="/" target="_blank" rel="noopener" style="text-decoration:none">Abrir passaporte</a></div>' +
    '<p class="muted">Em "Já tenho", entre com o WhatsApp abaixo e a senha <b>123456</b>. O passaporte do cliente de teste mostra o link da vitrine. Use outro navegador ou uma janela anônima para não misturar com o seu login de administrador.</p>' +
    (T.clientes.length ? '<div class="tw"><table><thead><tr><th>Cliente</th><th>WhatsApp para entrar</th></tr></thead><tbody>' +
      T.clientes.map(function (c) { return '<tr><td>' + esc(c.nome) + '</td><td>' + esc(fone(c.whatsapp)) + '</td></tr>'; }).join('') + '</tbody></table></div>'
      : '<p class="muted" style="margin:0">Nenhum cliente de teste ainda.</p>') + '</div>' +
    '<div class="card stack"><h2 style="margin-bottom:0">Apagar o ambiente de testes</h2><p class="muted" style="margin:0">Apaga todas as lojas e clientes fictícios (' + T.outros.lojas + ' lojas e ' + T.outros.clientes + ' clientes, incluindo os da apresentação), com os carimbos, cupons e ofertas deles. Os dados reais não mudam.</p>' +
    '<button class="btn sm ghost" type="button" id="tsZ" style="align-self:flex-start">Apagar dados fictícios</button></div></div>';
  $('out').onclick = sair; ligaAdmAbas();
  $('tsf').addEventListener('submit', function (e) { e.preventDefault(); var l = parseInt($('tsl').value, 10) || 0, c = parseInt($('tsc').value, 10) || 0;
    rpc('adm_teste_criar', { p_lojas: l, p_clientes: c }).then(function (r) { toast('Criados: ' + r.lojas + ' lojas e ' + r.clientes + ' clientes de teste.', 'ok'); ui.testes = null; rTestes(); }).catch(function (x) { toast(x.message, 'bad'); }); });
  var arm = false;
  $('tsZ').onclick = function () { if (!arm) { arm = true; $('tsZ').textContent = 'Confirmar: apagar dados fictícios'; return; } $('tsZ').disabled = true;
    rpc('adm_apagar_demo', { p_tudo: true }).then(function () { toast('Dados fictícios apagados.', 'ok'); ui.testes = null; rTestes(); }).catch(function (x) { toast(x.message, 'bad'); }); };
}

/* ---------- administração: aba Liquida ---------- */
/* ---------- Liquida no painel da organização ----------
   A tela tem duas partes. "Resultados": só números, o que a vitrine registrou. "Gestão": o que pede ação (conferência, avisos, lojas, ajustes).
   Os números são os que o banco já guarda: nada aqui depende de digitação da entidade. */
/* Qual parte abrir. Vale a última que a pessoa escolheu nesta visita. Sem escolha: antes de a campanha começar, o trabalho é na Gestão; depois, o que interessa é o resultado.
   Enquanto os ajustes não chegaram do banco, ainda não dá para saber (devolve vazio). */
function liqParte() {
  if (ui.liqParte) return ui.liqParte === 'ges' ? 'ges' : 'res';
  var A = ui.liqA || (ui.liqK && ui.liqK.A); if (!A) return '';
  var k = liqFase(A.ajustes).k; return k === 'antes' || k === 'sem' ? 'ges' : 'res';
}
function liqPendN() {      /* o que espera uma ação: ofertas em conferência e avisos do público; para a plataforma, também os pedidos de post das lojas */
  return (ui.liqN || 0) + (ehPlataforma() && ui.ig && ui.ig.pedidos ? ui.ig.pedidos.length : 0);
}
function liqSubHtml() {
  var p = liqParte(), n = liqPendN();
  return '<button type="button" data-ir="liquida-res"' + (p === 'res' ? ' aria-current="page"' : '') + '>Resultados</button>' +
    '<button type="button" data-ir="liquida-ges"' + (p === 'ges' ? ' aria-current="page"' : '') + '>Gestão' + (n ? ' <i class="amn">' + n + '</i>' : '') + '</button>';
}
function hojeBr() {
  try { var p = {}; new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Sao_Paulo', year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts(new Date()).forEach(function (x) { p[x.type] = x.value; }); return p.year + '-' + p.month + '-' + p.day; }
  catch (e) { return hojeISO(); }
}
function diasEntre(a, b) { var u = function (s) { s = String(s); return Date.UTC(+s.slice(0, 4), +s.slice(5, 7) - 1, +s.slice(8, 10)); }; return Math.round((u(b) - u(a)) / 864e5); }
/* Momento da campanha, pelas datas dos ajustes (horário de Brasília). Cidade que ainda não salvou os ajustes vem sem datas. */
function liqFase(c) {
  if (!c || !c.id || !c.d1 || !c.d2) return { k: 'sem', txt: 'Sem datas definidas', cor: 'o' };
  var h = hojeBr(), n;
  if (h < c.d1) { n = diasEntre(h, c.d1); return { k: 'antes', txt: n === 1 ? 'Começa amanhã' : 'Começa em ' + n + ' dias', cor: 'y' }; }
  if (h <= c.d2) return { k: 'durante', txt: 'Em andamento · dia ' + (diasEntre(c.d1, h) + 1) + ' de ' + (diasEntre(c.d1, c.d2) + 1), cor: 'pine' };
  return { k: 'depois', txt: 'Encerrada em ' + dataBr(c.d2).slice(0, 5), cor: '', ha: diasEntre(c.d2, h) };
}
function liqQuando(c, f) { return (f.k === 'sem' ? '' : 'De ' + dataBr(c.d1) + ' a ' + dataBr(c.d2) + ' · ') + (c.publica ? 'Vitrine aberta ao público' : 'Vitrine fechada, só a prévia'); }
function liqNum(v) { return (+v || 0).toLocaleString('pt-BR'); }
function liqReais(v) { return brl(Math.round(Number(v) || 0)).replace(/,00$/, '').replace(/\u00a0/g, ' '); }   /* nos quadros de resumo: sem centavos, para caber */
/* O que as lojas declararam: vendas informadas no botão "Vendi" + reservas retiradas. */
function liqMovimento(R, M) { return M ? Number(M.valor) + Number(M.reservas) : R ? Number(R.valor_retirado) : 0; }
/* Ofertas guardadas para a campanha (script 87). Para o banco elas já estão aprovadas, e adm_liquida conta todas como "na vitrine".
   Aqui a conta é acertada uma vez: o que está guardado sai de "na vitrine" e vai para "guardadas". Sem o script, a resposta volta como veio. */
function liqComGuardadas(A, G) {
  if (!A || A._g) return A;
  A._g = { inicio: (G && G.inicio) || null, ofertas: (G && G.ofertas) || {}, total: 0 };
  if (!G || !G.total) return A;
  var por = G.por_loja || {}, soGuardadas = 0;
  (A.lojas || []).forEach(function (l) { var g = Math.min(+por[l.id] || 0, l.aprovadas); l.guardadas = g; l.aprovadas -= g; if (g && !l.aprovadas) soGuardadas++; });
  A._g.total = Math.min(+G.total || 0, A.totais.aprovadas);
  A.totais.aprovadas -= A._g.total; A.totais.guardadas = A._g.total; A.totais.guardadas_dia = A._g.inicio; A.totais.lojas = Math.max(0, A.totais.lojas - soGuardadas);
  (A.aprovadas || []).forEach(function (o) { if (A._g.ofertas[o.id]) o.inicio = A._g.ofertas[o.id]; });
  return A;
}
function admLiquida() { return Promise.all([rpc('adm_liquida'), rpc('adm_liquida_guardadas').catch(function () { return null; })]).then(function (v) { return liqComGuardadas(v[0], v[1]); }); }
function liqGdTxt(t) { return (t.guardadas === 1 ? 'guardada' : 'guardadas') + (t.guardadas_dia ? ' para ' + dm(t.guardadas_dia) : ' para a campanha'); }
function liqGdTile(t) { return t.guardadas ? '<div class="tile gdt"><b>' + liqNum(t.guardadas) + '</b><span>' + liqGdTxt(t) + '</span></div>' : ''; }
/* Cartão da Liquida no Início do painel: aparece na cidade com o módulo, da preparação até uma semana depois do fim da campanha. */
function liqCardPinta() {
  var box = $('liqCard'); if (!box) return;
  var some = function () { box.hidden = true; box.innerHTML = ''; };
  var vale = !!MODS && (MODS.modulos || []).some(function (m) { return m.id === 'liquida' && m.valendo; });      /* só na cidade que tem o módulo: a plataforma enxerga todos, mas o cartão é da cidade */
  if (ADM_EXTRAS || ED_VISTA || !vale) return some();
  var pinta = function (K) {
    var c = K.A.ajustes, t = K.A.totais, f = liqFase(c), pend = K.A.pendentes.length + K.A.avisos.length, prep = f.k === 'antes' || f.k === 'sem';      /* prep: campanha ainda em preparação */
    if (f.k === 'depois' && f.ha > 7) return some();
    box.innerHTML = '<p class="eyebrow" style="margin:0">Liquida · vitrine de ofertas</p>' +
      '<div class="headrow"><h2 style="font-size:20px;margin-bottom:0">' + esc(c.nome) + '</h2><span class="pill ' + f.cor + '">' + f.txt + '</span></div>' +
      '<p class="muted" style="margin:0">' + liqQuando(c, f) + '</p>' +
      '<div class="tiles"><div class="tile"><b>' + liqNum(t.lojas) + '</b><span>' + (t.lojas === 1 ? 'loja com ofertas' : 'lojas com ofertas') + '</span></div><div class="tile"><b>' + liqNum(t.aprovadas) + '</b><span>' + (t.aprovadas === 1 ? 'oferta na vitrine' : 'ofertas na vitrine') + '</span></div>' + liqGdTile(t) +
      '<div class="tile"><b>' + liqNum(t.ver) + '</b><span>visualizações</span></div>' + (K.R && K.R.total ? '<div class="tile"><b>' + liqNum(K.R.total) + '</b><span>' + (K.R.total === 1 ? 'reserva' : 'reservas') + '</span></div>' : '') +
      (K.R || K.M ? '<div class="tile din"><b>' + liqReais(liqMovimento(K.R, K.M)) + '</b><span>movimentado</span></div>' : '') + '</div>' +
      '<div class="btns"><button class="btn sm' + (prep ? ' ghost' : '') + '" type="button" data-ir="liquida-res">Ver resultados</button><button class="btn sm' + (prep ? '' : ' ghost') + '" type="button" data-ir="liquida-ges">' + (pend ? pend + (pend === 1 ? ' item para conferir' : ' itens para conferir') : 'Gestão da Liquida') + '</button></div>';
    box.hidden = false;
    Array.prototype.forEach.call(box.querySelectorAll('[data-ir]'), function (b) { b.onclick = function () { admIr(b.dataset.ir); }; });
  };
  if (ui.liqK && Date.now() - ui.liqK.em < 60000) return pinta(ui.liqK);
  if (ui.liqKPed) return; ui.liqKPed = true;
  var nada = function () { return null; };
  Promise.all([admLiquida(), rpc('adm_reservas').catch(nada), rpc('adm_vendas').catch(nada)]).then(function (v) {
    ui.liqKPed = false; ui.liqK = { em: Date.now(), A: v[0], R: v[1], M: v[2] };
    var n = v[0].pendentes.length + v[0].avisos.length; if (n !== (ui.liqN || 0)) { ui.liqN = n; admNav(); }
    if ($('liqCard')) liqCardPinta();
  }, function () { ui.liqKPed = false; some(); });
}
/* Reservas e vendas vêm do banco só com o nome da loja: a tabela junta as três consultas pelo nome. */
function liqPorLoja(A, R, M) {
  var m = {}, ord = [];
  var de = function (nome) { var k = String(nome || '').trim(); if (!m[k]) { m[k] = { nome: k, ofertas: 0, ver: 0, whatsapp: 0, rota: 0, reservas: 0, retiradas: 0, sem_resposta: 0, recusadas: 0, nao_veio: 0, registros: 0, unidades: 0, vendas: 0, retirado: 0, total: 0 }; ord.push(m[k]); } return m[k]; };
  (A.lojas || []).forEach(function (l) { if (!(l.aprovadas || l.ver || l.whatsapp || l.rota)) return; var x = de(l.nome); x.ofertas += l.aprovadas; x.ver += l.ver; x.whatsapp += l.whatsapp; x.rota += l.rota; });
  ((R && R.lojas) || []).forEach(function (l) { var x = de(l.nome); x.reservas += l.total; x.retiradas += l.retiradas; x.sem_resposta += l.sem_resposta; x.recusadas += l.recusadas; x.nao_veio += l.nao_veio; if (!M) { x.retirado += Number(l.valor); x.total += Number(l.valor); } });
  ((M && M.lojas) || []).forEach(function (l) { var x = de(l.nome); x.registros += l.registros; x.unidades += l.unidades; x.vendas += Number(l.valor); x.retirado += Number(l.reservas); x.total += Number(l.total); });
  return ord.sort(function (a, b) { return b.total - a.total || b.reservas - a.reservas || b.ver - a.ver || a.nome.localeCompare(b.nome, 'pt-BR'); });
}
function liqResHtml(A, R, M, O, Q, W, P) {      /* W: resumo das vantagens (script 85); P: números por período (script 87). Sem eles, a parte de cada um não aparece */
  var c = A.ajustes, t = A.totais, f = liqFase(c), mov = liqMovimento(R, M);
  var vendas = (M ? M.registros : 0) + (R ? R.retiradas : 0), contatos = t.whatsapp + t.rota, abertas = R ? R.aguardando + R.confirmadas : 0;
  var vazio = !t.aprovadas && !t.guardadas && !t.ver && !(R && R.total) && !vendas;
  /* A vitrine não reserva mais: os quadros de reserva só aparecem enquanto houver reserva antiga para mostrar. */
  var temRes = !!(R && R.total), movRes = temRes || !!(M && Number(M.reservas));
  var h = '<div class="card stack"><div class="headrow"><h2 style="margin-bottom:0">' + esc(c.nome) + '</h2><span class="pill ' + f.cor + '">' + f.txt + '</span></div>' +
    '<p class="muted" style="margin:0">' + liqQuando(c, f) + '. Os números são acumulados desde o início da vitrine.' + (P && P.d1 && f.k === 'antes' ? ' <span id="lqPerNota">A partir de ' + dm(P.d1) + ', os da campanha aparecem separados.</span>' : '') + ' A Liquida não mexe no passaporte: carimbos, cupons e prêmios ficam à parte.</p>' +
    '<div class="btns"><a class="btn sm ghost" href="' + BASE + '/liquida/" target="_blank" rel="noopener" style="text-decoration:none">Abrir a vitrine</a></div></div>';
  if (vazio) return h + '<div class="card stack" id="lqVazio"><h2 style="margin-bottom:0">Ainda não há números</h2><p class="muted" style="margin:0">A vitrine ainda não tem ofertas. Os resultados aparecem aqui quando as lojas cadastrarem ofertas e a vitrine receber visitas. O cadastro das lojas e das ofertas fica em Gestão.</p>' +
    '<button class="btn sm" type="button" data-ir="liquida-ges" style="align-self:flex-start">Ir para Gestão</button></div>' + liqOriHtml(O);
  h += '<div class="tiles" id="lqResumo"><div class="tile"><b>' + liqNum(t.lojas) + '</b><span>' + (t.lojas === 1 ? 'loja com ofertas' : 'lojas com ofertas') + '</span></div><div class="tile"><b>' + liqNum(t.aprovadas) + '</b><span>' + (t.aprovadas === 1 ? 'oferta na vitrine' : 'ofertas na vitrine') + '</span></div>' + liqGdTile(t) +
    '<div class="tile"><b>' + liqNum(t.ver) + '</b><span>visualizações</span></div><div class="tile"><b>' + liqNum(contatos) + '</b><span>contatos com as lojas</span></div>' +
    (temRes ? '<div class="tile"><b>' + liqNum(R.total) + '</b><span>' + (R.total === 1 ? 'reserva' : 'reservas') + '</span></div>' : '') + (R || M ? '<div class="tile din"><b>' + liqReais(mov) + '</b><span>movimentado</span></div>' : '') + '</div>';
  /* do interesse à venda: uma barra por etapa, na mesma escala */
  var topo = Math.max(t.ver, contatos, R ? R.total : 0, vendas, 1);
  var etapa = function (rot, n, nota) { return '<div class="lf"><span>' + rot + '</span><b>' + liqNum(n) + '</b><div class="slbar"><i style="width:' + (n ? Math.max(1, Math.round(n / topo * 1000) / 10) : 0) + '%"></i></div><small>' + nota + '</small></div>'; };
  h += '<div class="card" id="lqFunil"><h2>Do interesse à venda</h2><div class="liqfun">' +
    etapa('Visualizações de ofertas', t.ver, 'Vezes em que uma oferta foi aberta na vitrine.') +
    etapa('Contatos com as lojas', contatos, liqNum(t.whatsapp) + (t.whatsapp === 1 ? ' clique' : ' cliques') + ' no WhatsApp e ' + liqNum(t.rota) + ' em Como chegar' + (t.ver ? ' · ' + indNum(contatos / t.ver * 100, 1) + ' a cada 100 visualizações' : '') + '.' +
      (W && W.lojas ? ' <span id="lqVant" class="lfv">' + liqNum(W.lojas) + (W.lojas === 1 ? ' loja oferece' : ' lojas oferecem') + ' vantagem a quem chama pela vitrine.</span>' : '')) +
    (temRes ? etapa('Reservas', R.total, liqNum(R.retiradas) + (R.retiradas === 1 ? ' retirada' : ' retiradas') + ' e ' + liqNum(abertas) + ' em aberto.' +
      (W && W.reservas ? ' <span id="lqVantRes" class="lfv">' + liqNum(W.reservas) + (W.reservas === 1 ? ' reserva veio' : ' reservas vieram') + ' com vantagem (' + liqNum(W.retiradas) + (W.retiradas === 1 ? ' retirada' : ' retiradas') + ').</span>' : '')) : '') +
    (M || temRes ? etapa('Vendas registradas', vendas, [M ? liqNum(M.registros) + (M.registros === 1 ? ' informada' : ' informadas') + ' pelas lojas no botão "Vendi"' : '', temRes ? liqNum(R.retiradas) + (R.retiradas === 1 ? ' reserva retirada' : ' reservas retiradas') : ''].filter(Boolean).join(' e ') + ' · ' + reais(mov) + '.') : '') +
    '</div><p class="muted" style="margin:14px 0 0">São ações contadas pelo sistema, não pessoas: a mesma pessoa pode abrir várias ofertas. Visualizações e cliques só contam com a vitrine aberta ao público; a prévia da organização não entra. Venda feita no balcão só aparece quando a loja informa.</p></div>';
  h += liqPerHtml(P, f);
  /* por loja */
  var L = liqPorLoja(A, R, M), semL = (A.lojas || []).filter(function (l) { return !(l.aprovadas > 0); }), sem = semL.length, semG = semL.filter(function (l) { return l.guardadas > 0; }).length;      /* semG: sem oferta no ar, mas com oferta guardada para a campanha */
  h += '<div class="card" id="lqLojas"><div class="headrow" style="margin-bottom:8px"><h2 style="margin-bottom:0">Resultado por loja</h2>' + (L.length ? '<button class="btn sm ghost" type="button" id="lqCsv">Baixar CSV</button>' : '') + '</div>' +
    (L.length ? '<div class="tw rol"><table><thead><tr><th>Loja</th><th class="n">Ofertas</th><th class="n">Visualizações</th><th class="n">WhatsApp</th><th class="n">Como chegar</th>' + (temRes ? '<th class="n">Reservas</th><th class="n">Retiradas</th>' : '') + '<th class="n">Movimentado</th></tr></thead><tbody>' +
      L.map(function (l) { return '<tr><td>' + esc(l.nome) + '</td><td class="n">' + l.ofertas + '</td><td class="n">' + liqNum(l.ver) + '</td><td class="n">' + liqNum(l.whatsapp) + '</td><td class="n">' + liqNum(l.rota) + '</td>' + (temRes ? '<td class="n">' + l.reservas + '</td><td class="n">' + l.retiradas + '</td>' : '') + '<td class="n"><b>' + reais(l.total) + '</b></td></tr>'; }).join('') +
      '</tbody></table></div><p class="muted rolinfo" style="margin:8px 0 0"></p>' : '<p class="muted" style="margin:0">Nenhuma loja com ofertas ainda.</p>') +
    '<p class="muted" style="margin:8px 0 0">Movimentado: vendas informadas pela loja' + (movRes ? ' mais reservas retiradas' : ' no botão "Vendi"') + '. São valores declarados pelas lojas, sem conferência com o caixa.' + (sem > 0 ? ' ' + sem + (sem === 1 ? ' loja ativa ainda está sem oferta na vitrine' : ' lojas ativas ainda estão sem oferta na vitrine') + (semG ? (sem === 1 ? ' (já tem oferta guardada)' : semG === 1 ? ' (1 delas já tem oferta guardada)' : ' (' + semG + ' delas já têm oferta guardada)') : '') + '.' : '') + '</p></div>';
  /* vendas informadas (e, enquanto houver, reservas retiradas) */
  if (M) h += '<div class="card" id="admVen"><h2>Movimento da vitrine</h2><p class="muted">' + (movRes ? 'Soma das vendas que as lojas informaram no botão "Vendi" com as reservas retiradas.' : 'Vendas que as lojas informaram no botão "Vendi".') + '</p>' +
    '<div class="tiles din"><div class="tile"><b>' + reais(mov) + '</b><span>movimentado no total</span></div>' + (movRes ? '<div class="tile"><b>' + reais(M.valor) + '</b><span>em vendas informadas</span></div><div class="tile"><b>' + reais(M.reservas) + '</b><span>em reservas retiradas</span></div>' : '') +
    '<div class="tile"><b>' + liqNum(M.unidades) + '</b><span>' + (M.unidades === 1 ? 'unidade' : 'unidades') + ' em ' + M.registros + (M.registros === 1 ? ' registro' : ' registros') + '</span></div><div class="tile"><b>' + reais(M.hoje) + '</b><span>informado hoje</span></div><div class="tile"><b>' + reais(M.semana) + '</b><span>informado em 7 dias</span></div></div>' +
    (M.recentes.length ? '<details class="recant" style="margin-top:12px"><summary>Ver os últimos registros (' + M.recentes.length + ')</summary>' + M.recentes.map(function (r) { return '<div class="pend"><div class="who"><b style="font-size:15px">' + esc(r.produto) + ' · ' + r.quantidade + ' un. · ' + brl(r.valor) + '</b><span class="muted">' + esc(r.loja) + ' · ' + dia(r.em) + ' ' + hhmm(r.em) + '</span></div></div>'; }).join('') + '</details>' : '') + '</div>';
  /* reservas antigas: em aberto e o desfecho das encerradas. O arquivo não traz nome nem WhatsApp do cliente. */
  if (temRes) {
    var d = function (k) { return (Q && Q.desfechos && Q.desfechos[k]) || { n: 0, unidades: 0, valor: 0 }; }, rs = (Q && Q.reservas) || [];
    var DES = { comprada: ['a', 'Comprada'], cancelada: ['d', 'Cancelada pelo cliente'], nao_retirada: ['d', 'Não retirada'], recusada: ['d', 'A loja não tinha'], sem_resposta: ['d', 'Sem resposta da loja'] };
    var fim = function (k, um, varios) { var x = d(k); return '<div class="tile"><b>' + x.n + '</b><span>' + (x.n === 1 ? um : varios) + ' · ' + reais(x.valor) + '</span></div>'; };
    h += '<div class="card" id="admRes"><div class="headrow" style="margin-bottom:8px"><h2 style="margin-bottom:0">Reservas</h2>' + (rs.length ? '<button class="btn sm ghost" type="button" id="arqCsv">Baixar CSV</button>' : '') + '</div>' +
      '<p class="muted">O cliente reserva pela vitrine e paga na loja. "Compradas" são as reservas que a loja confirmou como retiradas. A lista não traz nome nem WhatsApp do cliente.</p>' +
      '<div class="tiles"><div class="tile"><b>' + R.total + '</b><span>' + (R.total === 1 ? 'reserva feita' : 'reservas feitas') + '</span></div><div class="tile"><b>' + R.aguardando + '</b><span>aguardando a loja</span></div><div class="tile"><b>' + R.confirmadas + '</b><span>' + (R.confirmadas === 1 ? 'separada, a retirar' : 'separadas, a retirar') + '</span></div>' +
      (Q ? fim('comprada', 'comprada', 'compradas') + fim('cancelada', 'cancelada pelo cliente', 'canceladas pelo cliente') + fim('nao_retirada', 'não retirada', 'não retiradas') + fim('recusada', 'a loja não tinha', 'a loja não tinha') + fim('sem_resposta', 'sem resposta da loja', 'sem resposta da loja')
        : '<div class="tile"><b>' + R.retiradas + '</b><span>' + (R.retiradas === 1 ? 'retirada' : 'retiradas') + ' · ' + reais(R.valor_retirado) + '</span></div><div class="tile"><b>' + R.sem_resposta + '</b><span>sem resposta da loja</span></div>') + '</div>' +
      (rs.length ? '<details class="recant" style="margin-top:12px"><summary>Ver as reservas encerradas (' + rs.length + ')</summary>' + rs.slice(0, 100).map(function (r) { var g = DES[r.desfecho] || ['p', r.desfecho];
        return '<div class="pend"><div class="who"><b style="font-size:15px">' + (r.quantidade > 1 ? r.quantidade + ' x ' : '') + esc(r.produto) + (r.preco != null ? ' · ' + brl(r.valor) : '') + '</b><span class="muted">' + esc(r.loja) + ' · pedida em ' + dia(r.em) + ' ' + hhmm(r.em) + (r.fim ? ' · encerrada em ' + dia(r.fim) + ' ' + hhmm(r.fim) : '') + ' · nº ' + esc(r.codigo) + '</span></div><span class="tag ' + g[0] + '">' + g[1] + '</span></div>'; }).join('') +
        (rs.length > 100 ? '<p class="muted" style="margin:8px 0 0">Mostrando as 100 mais recentes. O CSV traz todas.</p>' : '') + '</details>' : '') + '</div>';
  }
  h += liqOriHtml(O);
  /* ofertas mais vistas */
  var top = (A.aprovadas || []).filter(function (o) { return o.ver > 0; }).sort(function (a, b) { return b.ver - a.ver || b.whatsapp - a.whatsapp; }).slice(0, 10);
  if (top.length) h += '<div class="card" id="lqTop"><h2>Ofertas mais vistas</h2>' + top.map(function (o) {
    return '<div class="pend liq-item">' + ofFoto(o, 'ofmini') + '<div class="who"><b>' + esc(o.produto) + '</b><span class="muted">' + esc(o.loja.nome) + ' · ' + precoTexto(o) + '</span></div><span class="liq-vend">' + liqNum(o.ver) + (o.ver === 1 ? ' visualização' : ' visualizações') + ' · ' + liqNum(o.whatsapp) + ' WhatsApp</span></div>'; }).join('') + '</div>';
  return h;
}
/* Antes, durante e depois da campanha (script 87): visualizações e contatos são contados no dia em que acontecem, e as vendas, pela data do registro.
   O quadro aparece com a campanha começada; antes disso, o alto da tela avisa que a separação vai acontecer. Só totais, sem nenhum dado de cliente. */
function liqPerHtml(P, f) {
  if (!P || !P.d1 || (f.k !== 'durante' && f.k !== 'depois')) return '';
  var SEM = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];
  var utc = function (s) { return Date.UTC(+s.slice(0, 4), +s.slice(5, 7) - 1, +s.slice(8, 10)); };
  var mais = function (s, n) { return new Date(utc(s) + n * 864e5).toISOString().slice(0, 10); };
  var cel = function (x, forte) { var ct = (+x.whatsapp || 0) + (+x.rota || 0), b = function (v) { return forte ? '<b>' + v + '</b>' : v; };
    return '<td class="n" data-r="Visualizações">' + b(liqNum(x.ver)) + '</td><td class="n" data-r="Contatos">' + b(liqNum(ct)) + '</td><td class="n" data-r="Vendas">' + b(liqNum(x.registros)) + '</td><td class="n" data-r="Valor">' + b(reais(x.valor)) + '</td>'; };      /* data-r: o nome do número quando, no celular, a linha vira um bloco */
  var lin = function (rot, sub, x, forte) { return '<tr><td>' + (forte ? '<b>' + rot + '</b>' : rot) + '<br><span class="muted">' + sub + '</span></td>' + cel(x, forte) + '</tr>'; };
  var cab = '<th class="n">Visualizações</th><th class="n">Contatos com as lojas</th><th class="n">Vendas informadas</th><th class="n">Valor informado</th>';
  var dias = (P.dias || []).filter(function (d) { return d.dia <= P.hoje; }), depois = f.k === 'depois';
  return '<div class="card" id="lqPer"><h2>' + (depois ? 'Antes, durante e depois da campanha' : 'Antes e durante a campanha') + '</h2>' +
    '<div class="tw"><table class="per"><thead><tr><th>Período</th>' + cab + '</tr></thead><tbody>' +
    lin('Antes da campanha', 'até ' + dm(mais(P.d1, -1)), P.antes) + lin('Na campanha', dm(P.d1) + ' a ' + dm(P.d2), P.campanha, true) + (depois ? lin('Depois', 'desde ' + dm(mais(P.d2, 1)), P.depois) : '') +
    '</tbody></table></div>' +
    (dias.length ? '<h3 style="margin:18px 0 8px;font-size:16px">Dia a dia da campanha</h3><div class="tw"><table class="per" id="lqDias"><thead><tr><th>Dia</th>' + cab + '</tr></thead><tbody>' +
      dias.map(function (d) { return '<tr><td>' + SEM[new Date(utc(d.dia)).getUTCDay()] + ' ' + dm(d.dia) + '</td>' + cel(d) + '</tr>'; }).join('') + '</tbody></table></div>' : '') +
    '<p class="muted" style="margin:12px 0 0">Visualizações e contatos entram no dia em que acontecem. Vendas são as que as lojas informaram no botão "Vendi", pela data do registro.' +
    (P.desde && P.desde > P.d1 ? ' <span id="lqPerDesde">A contagem por dia começou em ' + dm(P.desde) + ': o que foi contado antes desse dia está somado em "Antes da campanha".</span>' : '') + '</p></div>';
}
/* De onde vêm as visitas: um link marcado por canal de divulgação e o total de chegadas por cada um. Só aparece com o script 77 no banco. */
function liqOriHtml(O) {
  if (!O) return '';
  var por = {}; (O.canais || []).forEach(function (x) { por[x.origem] = x; });
  return '<div class="card" id="admOri"><h2>De onde vêm as visitas</h2><p class="muted">Use em cada canal o link dele: Instagram, WhatsApp do Circuito, divulgação das lojas, QR Code e cartazes, telão e Facebook. Quem chega pelo link é contado uma vez por dia, por aparelho. O sistema guarda só o total por canal, sem nenhum dado de quem chegou. Quem entra sem link marcado não aparece aqui.</p>' +
    '<div class="tw" style="margin-top:12px"><table class="orit"><thead><tr><th>Canal</th><th>Link</th><th class="n">Hoje</th><th class="n">7 dias</th><th class="n">Total</th></tr></thead><tbody>' +
    VIAS.map(function (v) { var x = por[v[0]] || {}; return '<tr><td>' + v[1] + '</td><td><button class="link" type="button" data-via="' + v[0] + '" style="padding:0">Copiar</button></td><td class="n">' + (x.hoje || 0) + '</td><td class="n">' + (x.semana || 0) + '</td><td class="n"><b>' + (x.total || 0) + '</b></td></tr>'; }).join('') +
    '</tbody></table></div><p class="muted" style="margin:12px 0 0">' + (O.total ? O.total + (O.total === 1 ? ' chegada contada' : ' chegadas contadas') + ' desde ' + dataBr(O.desde) + '.' : 'Nenhuma chegada contada ainda.') + ' A mesma marca funciona no endereço do passaporte: é só terminar o link com <b>?via=</b> e o código do canal.</p></div>';
}
function liqGesHtml(A) {
  var c = A.ajustes, temG = !!A.totais.guardadas;      /* ofertas guardadas para a campanha (script 87): aprovadas, mas ainda fora da vitrine */
  var noAr = (A.aprovadas || []).filter(function (o) { return !o.inicio; }), gds = (A.aprovadas || []).filter(function (o) { return !!o.inicio; });
  return (ehPlataforma() ? '<div id="igBox"></div>' : '') +       /* pedidos de post das lojas: no alto, para não passarem despercebidos */
    '<div class="card" id="lqConf"><h2>Em conferência</h2><p class="muted">Só as exceções: desconto acima de 80%, texto com telefone, link ou pedido de pagamento adiantado, loja com recusa recente, oferta recusada editada e oferta suspensa por 3 avisos de clientes. O resto entra direto na vitrine.</p>' + (A.pendentes.length ? A.pendentes.map(function (o) {
      return '<div class="pend liq-item">' + ofFoto(o, 'ofmini') + '<div class="who"><b>' + esc(o.produto) + (o.destaque ? ' <span class="tag p">Destaque</span>' : '') + (o.tipo === 'servico' ? ' <span class="tag">Serviço</span>' : '') + '</b><span class="muted">' + esc(o.loja.nome) + ' · ' + esc(o.segmento) + '</span><span class="muted">' + precoTexto(o) + (o.pix_desconto ? ' · -' + o.pix_desconto + '% no Pix' : '') + (o.valida_ate ? ' · até ' + dataBr(o.valida_ate) : '') + (o.pagamento ? ' · ' + esc(o.pagamento) : '') + (o.quantidade ? ' · ' + o.quantidade + ' unid.' : '') + (o.relampago_inicio ? ' · relâmpago ' + dia(o.relampago_inicio) + ' ' + hhmm(o.relampago_inicio) + '–' + hhmm(o.relampago_fim) : '') + (A._g && A._g.ofertas[o.id] ? ' · guardada para ' + dm(A._g.ofertas[o.id]) : '') + '</span>' + (o.motivo ? '<span class="muted"><b>Por quê:</b> ' + esc(o.motivo) + '</span>' : '') + '</div>' +
        '<button class="link" type="button" data-lhist="' + o.id + '" data-nome="' + esc(o.produto) + '">Histórico</button><button class="btn sm" type="button" data-lap="' + o.id + '">Aprovar</button><button class="btn sm ghost" type="button" data-lrec="' + o.id + '">Recusar</button></div>'; }).join('') : '<p class="muted" style="margin:0">Nada aguardando.</p>') + '</div>' +
    '<div class="card" id="lqAvisos"><h2>Avisos do público</h2>' + (A.avisos.length ? A.avisos.map(function (a) {
      return '<div class="pend"><div class="who"><b>' + esc(a.produto) + ' · ' + esc(a.loja) + '</b><span class="muted">' + (a.preco_antes != null ? brl(a.preco_antes) + ' → ' : '') + (a.preco != null ? brl(a.preco) : 'sob orçamento') + ' · ' + dia(a.em) + ' ' + hhmm(a.em) + '</span><span>"' + esc(a.texto) + '"</span></div>' +
        '<button class="link" type="button" data-lhist="' + a.oferta + '" data-nome="' + esc(a.produto) + '">Histórico</button>' + (a.situacao === 'aprovada' ? '<button class="btn sm ghost" type="button" data-lret="' + a.oferta + '">Retirar oferta</button>' : '') + '<button class="link" type="button" data-lavr="' + a.id + '">Ignorar</button></div>'; }).join('') : '<p class="muted" style="margin:0">Nenhum aviso.</p>') + '</div>' +
    '<div class="card stack" id="lqAjustes"><div class="headrow"><h2 style="margin-bottom:0">Ajustes da campanha</h2><span class="tag ' + (c.publica ? 'a">Vitrine aberta ao público' : 'p">Vitrine fechada (só prévia)') + '</span><a class="btn sm ghost" href="' + BASE + '/liquida/" target="_blank" rel="noopener" style="text-decoration:none">Abrir a vitrine</a></div>' +
    '<form class="stack" id="lqf" style="gap:12px" novalidate><label class="f" for="lqn">Nome da campanha<input type="text" id="lqn" value="' + esc(c.nome) + '"></label>' +
    '<div class="frow"><label class="f" for="lq1">Primeiro dia<input type="date" id="lq1" value="' + esc(c.d1) + '"></label><label class="f" for="lq2">Último dia<input type="date" id="lq2" value="' + esc(c.d2) + '"></label></div>' +
    '<label class="f" for="lqm">Mínimo de ofertas por loja<input type="text" id="lqm" inputmode="numeric" value="' + c.min_ofertas + '"></label>' +
    '<label class="chk" for="lqp"><input type="checkbox" id="lqp"' + (c.publica ? ' checked' : '') + '><span><b>Vitrine aberta ao público</b> · desligado, só você vê a prévia</span></label>' +
    '<label class="chk" for="lqt"><input type="checkbox" id="lqt"' + (c.todas_lojas ? ' checked' : '') + '><span><b>Todas as lojas ativas podem cadastrar ofertas</b> · desligado, só as liberadas para teste</span></label>' +
    '<div class="err" id="lqErr" role="alert"></div><button class="btn sm" type="submit" style="align-self:flex-start">Salvar ajustes</button></form></div>' +
    '<div class="card" id="lqGesLojas"><h2>Lojas</h2><p class="muted">Libere para teste as lojas que vão cadastrar antes da abertura geral.</p><div class="tw"><table><thead><tr><th>Loja</th><th class="n">Na vitrine</th>' + (temG ? '<th class="n">Guardadas</th>' : '') + '<th class="n">Em conferência</th><th></th></tr></thead><tbody>' +
    A.lojas.map(function (l) { return '<tr><td>' + esc(l.nome) + (l.compromisso ? '' : ' <span class="tag d" title="A loja ainda não aceitou o compromisso da vitrine">sem compromisso</span>') + '</td><td class="n">' + l.aprovadas + '</td>' + (temG ? '<td class="n">' + (l.guardadas || 0) + '</td>' : '') + '<td class="n">' + l.pendentes + '</td><td><button class="btn sm ' + (l.teste ? 'ghost' : '') + '" type="button" data-lteste="' + l.id + '" data-on="' + (l.teste ? 0 : 1) + '">' + (l.teste ? 'Tirar liberação' : 'Liberar teste') + '</button> <button class="btn sm ghost" type="button" data-lqcad="' + l.id + '" data-nome="' + esc(l.nome) + '" data-ok="' + (l.compromisso ? 1 : 0) + '">Cadastrar oferta</button> <button class="link" type="button" data-lhistl="' + l.id + '" data-nome="' + esc(l.nome) + '">Histórico</button></td></tr>'; }).join('') + '</tbody></table></div><p class="muted" style="margin:8px 0 0">Cadastrar oferta: para a loja que mandou fotos e preços pelo WhatsApp. A oferta entra no nome da loja, e só depois que a loja aceitar o compromisso da vitrine no painel dela. Histórico: tudo o que a loja criou, alterou e removeu, com data e hora.</p></div>' +
    '<div class="card" id="lqNaVitrine"><h2>Na vitrine</h2>' + (noAr.length ? noAr.map(function (o) {
      return '<div class="pend liq-item">' + ofFoto(o, 'ofmini') + '<div class="who"><b>' + esc(o.produto) + '</b><span class="muted">' + esc(o.loja.nome) + ' · ' + precoTexto(o) + (o.vencida ? ' · vencida' : '') + ' · ' + o.ver + (o.ver === 1 ? ' visualização · ' : ' visualizações · ') + o.whatsapp + ' WhatsApp</span></div>' + (ehPlataforma() ? '<button class="btn sm" type="button" data-lig="' + o.id + '"' + (ui.ig ? '' : ' hidden') + '>Instagram</button>' : '') + '<button class="btn sm ghost" type="button" data-lret="' + o.id + '">Retirar</button></div>'; }).join('') : '<p class="muted" style="margin:0">Nenhuma oferta aprovada ainda.</p>') + '</div>' +
    (gds.length ? '<div class="card" id="lqGuardadas"><h2>Guardadas para ' + (A._g.inicio ? dm(A._g.inicio) : 'a campanha') + '</h2><p class="muted">Ofertas que as lojas já cadastraram e deixaram para a campanha. Aparecem na vitrine sozinhas no dia marcado.</p>' +
      '<details class="recant"><summary>' + (gds.length === 1 ? 'Ver a oferta guardada' : 'Ver as ' + gds.length + ' ofertas guardadas') + '</summary>' + gds.map(function (o) {
        return '<div class="pend liq-item">' + ofFoto(o, 'ofmini') + '<div class="who"><b>' + esc(o.produto) + '</b><span class="muted">' + esc(o.loja.nome) + ' · ' + precoTexto(o) + ' · aparece em ' + dm(o.inicio) + '</span></div><button class="btn sm ghost" type="button" data-lret="' + o.id + '">Retirar</button></div>'; }).join('') + '</details></div>' : '') +
    (AMB_TESTES && ehPlataforma() ? '<div class="card stack" id="lqLimpeza"><h2 style="margin-bottom:0">Limpeza (só no ambiente de testes)</h2><p class="muted" style="margin:0">Para recomeçar um teste do zero. Não mexe no Circuito. Não pode ser desfeito.</p>' +
      '<div class="btns"><button class="btn sm ghost" type="button" id="lqZ">Apagar todas as ofertas</button><button class="btn sm ghost" type="button" id="admVenZ">Apagar os registros de venda</button></div></div>' : '');
}
function rLiqAdm() {
  if (!ui.liqA) {
    ui.liqX = null;
    if (!ui.liqACarregando) {
      ui.liqACarregando = true;
      admLiquida().then(function (r) { ui.liqACarregando = false; ui.liqA = r; ui.liqK = null; ui.liqN = r.pendentes.length + r.avisos.length; if (ui.admAba === 'liquida') rLiqAdm(); })
        .catch(function (x) { ui.liqACarregando = false; toast(x.message, 'bad'); });
    }
  }
  var A = ui.liqA, parte = liqParte(), head = '<div class="stack"><div class="headrow"><h2>Administração da Liquida</h2><span class="pill">Organizador</span><button class="link" type="button" id="out">Sair</button></div>' + admAbas('liquida');
  if (!A) { view.innerHTML = head + '<p class="spin">Carregando…</p></div>'; $('out').onclick = sair; ligaAdmAbas(); return; }
  ui.liqParte = parte;      /* a parte aberta fica valendo até a pessoa trocar: salvar os ajustes não muda de tela */
  var each = function (sel, fn) { Array.prototype.forEach.call(view.querySelectorAll(sel), fn); };
  var recarrega = function (msg) { return function () { if (msg) toast(msg, 'ok'); ui.liqA = null; rLiqAdm(); }; };
  var falha = function (x) { toast(x.message, 'bad'); };
  if (parte === 'res') {
    /* Resultados: as quatro consultas são pedidas uma vez por visita e a tela é montada de uma vez, quando todas respondem. A que o banco não tem volta vazia. */
    var X = ui.liqX || (ui.liqX = {}), nada = function () { return null; };
    if (!X.p) X.p = Promise.all([rpc('adm_reservas').catch(nada), rpc('adm_vendas').catch(nada), rpc('adm_origens').catch(nada), rpc('adm_reservas_arquivo').catch(nada), rpc('adm_vantagens').catch(nada), rpc('adm_liquida_periodos').catch(nada)]);
    view.innerHTML = head + '<div class="stack" id="lqRes">' + (X.v ? '' : '<p class="spin">Carregando…</p>') + '</div></div>';
    $('out').onclick = sair; ligaAdmAbas();
    if (ehPlataforma()) igCarrega();      /* aqui só para a conta da aba Gestão: os pedidos de post das lojas */
    var pinta = function (v) {
      var el = $('lqRes'); if (!el || ui.liqX !== X || ui.liqA !== A || liqParte() !== 'res') return;
      var R = v[0], M = v[1], O = v[2], Q = v[3], W = v[4], P = v[5];
      el.innerHTML = liqResHtml(A, R, M, O, Q, W, P);
      Array.prototype.forEach.call(el.querySelectorAll('[data-ir]'), function (b) { b.onclick = function () { admIr(b.dataset.ir); }; });
      if ($('lqCsv')) $('lqCsv').onclick = function () { var dec = function (n) { return Number(n).toFixed(2).replace('.', ','); };
        var cR = !!(R && R.total) || !!(M && Number(M.reservas));      /* colunas de reserva: só enquanto houver reserva antiga */
        csv('liquida-resultado-por-loja', [['Loja', 'Ofertas na vitrine', 'Visualizações', 'WhatsApp', 'Como chegar'].concat(cR ? ['Reservas', 'Retiradas', 'Sem resposta da loja', 'Recusadas pela loja', 'Cliente não veio'] : [], ['Vendas informadas', 'Unidades', 'Vendas informadas (R$)'], cR ? ['Reservas retiradas (R$)'] : [], ['Movimentado (R$)'])].concat(liqPorLoja(A, R, M).map(function (l) {
          return [l.nome, l.ofertas, l.ver, l.whatsapp, l.rota].concat(cR ? [l.reservas, l.retiradas, l.sem_resposta, l.recusadas, l.nao_veio] : [], [l.registros, l.unidades, dec(l.vendas)], cR ? [dec(l.retirado)] : [], [dec(l.total)]); }))); };
      if ($('arqCsv')) $('arqCsv').onclick = function () { var DES = { comprada: 'Comprada', cancelada: 'Cancelada pelo cliente', nao_retirada: 'Não retirada', recusada: 'A loja não tinha', sem_resposta: 'Sem resposta da loja' };
        csv('arquivo-de-reservas', [['Reserva', 'Loja', 'Produto', 'Quantidade', 'Preço unitário', 'Valor', 'Pedida em', 'Encerrada em', 'Desfecho']].concat(Q.reservas.map(function (r) {
          return [r.codigo, r.loja, r.produto, r.quantidade, r.preco != null ? Number(r.preco).toFixed(2).replace('.', ',') : '', r.preco != null ? Number(r.valor).toFixed(2).replace('.', ',') : '', dia(r.em) + ' ' + hhmm(r.em), r.fim ? dia(r.fim) + ' ' + hhmm(r.fim) : '', DES[r.desfecho] || r.desfecho]; }))); };
      var base = (cfg.site || location.origin) + BASE + '/liquida/?via=';
      Array.prototype.forEach.call(el.querySelectorAll('[data-via]'), function (b) { b.onclick = function () {
        var url = base + b.dataset.via, ok = function () { toast('Link copiado.', 'ok'); };
        if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(url).then(ok).catch(function () { prompt('Copie o link:', url); });
        else prompt('Copie o link:', url);
      }; });
      limitarLinhas(12);
    };
    if (X.v) pinta(X.v); else X.p.then(function (v) { X.v = v; pinta(v); });
    return;
  }
  /* Gestão */
  view.innerHTML = head + liqGesHtml(A) + '</div>';
  $('out').onclick = sair; ligaAdmAbas();
  if (ehPlataforma()) igCarrega();
  $('lqf').addEventListener('submit', function (e) { e.preventDefault(); var m = parseInt($('lqm').value, 10);
    rpc('adm_liquida_salvar', { p_nome: $('lqn').value.trim(), p_d1: $('lq1').value || null, p_d2: $('lq2').value || null, p_publica: $('lqp').checked, p_todas: $('lqt').checked, p_min: isNaN(m) ? null : m })
      .then(recarrega('Ajustes salvos.')).catch(function (x) { $('lqErr').textContent = x.message; }); });
  each('[data-lap]', function (b) { b.onclick = function () { b.disabled = true; rpc('adm_oferta_situacao', { p_id: +b.dataset.lap, p_situacao: 'aprovada', p_motivo: null }).then(recarrega('Oferta aprovada.')).catch(falha); }; });
  var motivo = function (id, sit, titulo) {
    $('sheet').innerHTML = '<button class="close" type="button" id="shX">Fechar</button><h2>' + titulo + '</h2><form class="stack" id="mtf" style="gap:12px" novalidate><label class="f" for="mtt">Motivo (a loja vê)<textarea id="mtt" rows="3" maxlength="200" placeholder="Ex.: o preço anterior não confere com dezembro"></textarea></label><div class="err" id="mtErr" role="alert"></div><button class="btn" type="submit">' + titulo + '</button></form>';
    $('shX').onclick = closeSheet; $('sheetBg').classList.add('on');
    $('mtf').addEventListener('submit', function (e) { e.preventDefault(); rpc('adm_oferta_situacao', { p_id: id, p_situacao: sit, p_motivo: $('mtt').value.trim() }).then(function () { closeSheet(); recarrega(sit === 'recusada' ? 'Oferta recusada.' : 'Oferta retirada da vitrine.')(); }).catch(function (x) { $('mtErr').textContent = x.message; }); });
  };
  each('[data-lrec]', function (b) { b.onclick = function () { motivo(+b.dataset.lrec, 'recusada', 'Recusar oferta'); }; });
  each('[data-lret]', function (b) { b.onclick = function () { motivo(+b.dataset.lret, 'retirada', 'Retirar da vitrine'); }; });
  each('[data-lig]', function (b) { b.onclick = function () { abrirInstagram(+b.dataset.lig); }; });
  each('[data-lavr]', function (b) { b.onclick = function () { b.disabled = true; rpc('adm_aviso_resolver', { p_id: +b.dataset.lavr }).then(recarrega('Aviso arquivado.')).catch(falha); }; });
  each('[data-lqcad]', function (b) { b.onclick = function () { if (b.dataset.ok !== '1') { toast('Esta loja ainda não aceitou o compromisso da vitrine. Peça para ela entrar no painel da loja e clicar em Nova oferta.', 'bad'); return; } cadastroAssistido(b.dataset.lqcad, b.dataset.nome); }; });
  each('[data-lhist]', function (b) { b.onclick = function () { abrirHistorico({ p_oferta: +b.dataset.lhist }, b.dataset.nome); }; });
  each('[data-lhistl]', function (b) { b.onclick = function () { abrirHistorico({ p_loja: b.dataset.lhistl }, b.dataset.nome); }; });
  each('[data-lteste]', function (b) { b.onclick = function () { b.disabled = true; rpc('adm_loja_liquida', { p_loja: b.dataset.lteste, p_on: b.dataset.on === '1' }).then(recarrega(b.dataset.on === '1' ? 'Loja liberada para cadastrar ofertas.' : 'Liberação retirada.')).catch(falha); }; });
  var zArm = false, vzArm = false;
  if ($('lqZ')) $('lqZ').onclick = function () { if (!zArm) { zArm = true; $('lqZ').textContent = 'Confirmar: apagar todas as ofertas'; return; } $('lqZ').disabled = true; rpc('adm_liquida_zerar').then(recarrega('Ofertas apagadas.')).catch(falha); };
  if ($('admVenZ')) $('admVenZ').onclick = function () { if (!vzArm) { vzArm = true; $('admVenZ').textContent = 'Confirmar: apagar todos os registros de venda'; return; } $('admVenZ').disabled = true; rpc('adm_vendas_zerar').then(recarrega('Registros de venda apagados.')).catch(falha); };
}

/* ---------- partida ---------- */
function render() { if (ui.lock) return; ({ cliente: rCliente, loja: rLoja, entidade: rEnt, adm: rAdm, liquida: rLiquida })[MODE](); }
if (MODE === 'cliente') {
  if (location.hash === '#lojas') ui.aba = 'lojas';
  guardarCodigoDaUrl();
  Array.prototype.forEach.call(document.querySelectorAll('#abas [data-aba]'), function (b) { b.onclick = function () { abaCliente(b.dataset.aba); }; });
}
if (TOK) { var t0 = null; try { t0 = localStorage.getItem(TKEY); } catch (e) {} setToken(t0); render(); refresh(true); }
else sb.auth.getSession().then(function (r) { session = r.data.session; render(); return refresh(true); });
if (!TOK) sb.auth.onAuthStateChange(function (ev, s) {
  var antes = session && session.user.id, agora = s && s.user.id; session = s;
  if (antes !== agora && !ui.lock) setTimeout(function () { data = null; lastJson = ''; refresh(true); }, 0);
});
setInterval(function () {
  if (document.hidden || !session || ui.lock) return;
  if (MODE === 'loja' ? data && data.loja : MODE === 'cliente' && data && data.leituras && data.leituras.length) refresh();
}, 3000);
setInterval(function () { if (!document.hidden && session && !ui.lock && (MODE === 'entidade' || (MODE === 'cliente' && data && data.cliente))) refresh(); }, 20000);
document.addEventListener('visibilitychange', function () { if (!document.hidden && session && !ui.lock && MODE !== 'adm') refresh(); });
})();
