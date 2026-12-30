# Espanhol na vitrine de ofertas: o botão da bandeira troca o idioma, os textos do site saem em espanhol,
# o que a loja escreveu e a mensagem do WhatsApp continuam em português, e em português nada muda.
import sys, asyncio, subprocess, os, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import h, seed
from playwright.async_api import async_playwright
BASE = os.environ.get('BASE', 'tprod'); P = 8895; ok = 0; bad = 0
def c(n, cond, x=''):
    global ok, bad
    if cond: ok += 1
    else: bad += 1; print('FALHOU', n, str(x)[:500])
async def abre(br, B, lang=None, url='/liquida/'):
    ctx = await br.new_context(viewport={'width': 390, 'height': 800}, locale='pt-BR'); await h.rotas(ctx, B)
    if lang: await ctx.add_init_script("try{if(!sessionStorage.getItem('x')){localStorage.setItem('cc-lang','%s');sessionStorage.setItem('x','1')}}catch(e){}" % lang)
    pg = await ctx.new_page(); err = []; pg.on('pageerror', lambda e: err.append(str(e)))
    await pg.goto(B + url); await pg.wait_for_timeout(3000); return pg, err
T = "document.getElementById('app').innerText"
async def main():
    D = 'tesv'; h.clone(D, BASE); seed.usuarios(D); seed.liquida(D, itaqui=False)
    r = subprocess.run(['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-qAt', D, '-f', h.RAIZ + '/banco/85-vantagem-da-vitrine.sql'], capture_output=True, text=True); assert 'Pronto' in r.stdout, r.stderr
    L, nL = h.um(D, "select l.id||'|'||l.nome from lojas l where l.cidade='sao-borja' and l.situacao='ativa' and exists (select 1 from ofertas o where o.loja=l.id and _liq_vigente(o)) order by l.nome limit 1").split('|')
    h.sq(D, "update lojas set contato='55999718207', vantagem='Brinde na retirada' where id='%s'" % L)
    B = 'http://127.0.0.1:%d' % P; s = h.servidor(h.SITE, P, D)
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--no-sandbox'])
        # português: como sempre, agora com o botão do espanhol
        pg, err = await abre(br, B)
        t = await pg.evaluate(T)
        c('pt: vitrine em português e botão Español', 'Todas as ofertas' in t and 'Ordenar' in t and await pg.evaluate("document.getElementById('lang').innerText.trim()") == 'Español' and await pg.evaluate("document.documentElement.lang") != 'es', t[:200])
        nomes = h.um(D, "select string_agg(produto, '|') from ofertas o where _liq_vigente(o)").split('|'); prod = [x for x in nomes if x in t]
        await pg.click('#lang'); await pg.wait_for_timeout(3000)
        t = await pg.evaluate(T)
        c('toque na bandeira: vitrine em espanhol', 'Todas las ofertas' in t and 'Vidriera de ofertas' in t and 'Por comercio (' in t and await pg.evaluate("document.getElementById('lang').innerText.trim()") == 'Português' and await pg.evaluate("document.documentElement.lang") == 'es', t[:300])
        c('es: nenhum texto do site ficou em português', not re.search(r'Todas as ofertas|Por loja|Abertas agora|Faz entrega|Chame e ganhe|Ligue e ganhe|Aberta agora|Fechada agora|Oferta de verdade|Onde ficam|Serviços|Maior desconto', t), re.findall(r'Todas as ofertas|Por loja|Abertas agora|Faz entrega|Chame e ganhe|Aberta agora|Serviços', t))
        c('es: os produtos continuam como a loja escreveu', len(prod) >= 3 and all(x in t for x in prod), prod[:3])
        lj = h.um(D, "select string_agg(distinct l.nome, '|') from lojas l join ofertas o on o.loja=l.id where l.situacao='ativa' and l.cidade='sao-borja' and _liq_vigente(o)").split('|')
        vis = await pg.evaluate("Array.prototype.map.call(document.querySelectorAll('.ofc .ofloja'),function(e){return e.innerText.split(' · ')[0].trim()})")
        c('es: nome de loja igual a um segmento ("Brinquedos") não é traduzido', len(vis) >= 3 and all(x in lj for x in vis) and 'Brinquedos' in lj, (vis, lj))
        c('es: o segmento, sim, é traduzido no filtro', await pg.evaluate("Array.prototype.some.call(document.querySelectorAll('[data-seg]'),function(e){return /Juguetes|Calzado|Libros|Dulces|Perfumería|Electrodomésticos|Moda y/.test(e.innerText)})"))
        c('es: selo da vantagem traduzido', 'Escribí y ganá: regalo al retirar' in t, re.findall(r'.{0,30}ganá.{0,40}', t)[:2])
        await pg.reload(); await pg.wait_for_timeout(2500)
        c('es: a escolha fica guardada ao voltar', 'Todas las ofertas' in await pg.evaluate(T))
        achou = await pg.evaluate("(function(n){var x=Array.prototype.filter.call(document.querySelectorAll('.ofc'),function(e){return e.querySelector('.ofloja').innerText.split(' · ')[0].trim()===n})[0];if(!x)return Array.prototype.map.call(document.querySelectorAll('.ofc .ofloja'),function(e){return e.innerText});x.querySelector('.ofmain').click();return true})(%r)" % nL); await pg.wait_for_timeout(2200)
        assert achou is True, (nL, achou)
        r = await pg.evaluate("({txt:document.getElementById('sheet').innerText,zap:document.getElementById('ofWa').innerText.trim(),href:decodeURIComponent(document.getElementById('ofWa').href),vant:document.getElementById('ofVant').innerText.replace(/\\s+/g,' ').trim()})")
        c('es: oferta aberta em espanhol', r['zap'] == 'Escribir por WhatsApp' and 'Comprá con seguridad.' in r['txt'] and 'Guardar en favoritas' in r['txt'] and 'Compartir' in r['txt'] and 'Cerrar' in r['txt'], r['txt'][:300])
        c('es: caixa da vantagem em espanhol', r['vant'] == 'Escribí y ganá: regalo al retirar Vale para quien le escriba al comercio desde acá. Tocá para escribir por WhatsApp.', r['vant'])
        c('es: a mensagem do WhatsApp continua em português, para o lojista', 'Olá! Vi no Circuito do Comércio a oferta "' in r['href'] and r['href'].endswith(', com brinde na retirada. Ainda tem?'), r['href'])
        await pg.screenshot(path=h.FOTOS + '/es-oferta.png')
        await pg.evaluate("document.getElementById('shX').click()"); await pg.wait_for_timeout(400); await pg.evaluate("window.scrollTo(0,0)"); await pg.screenshot(path=h.FOTOS + '/es-vitrine.png')
        await pg.fill('#lb', 'zzzqqq'); await pg.evaluate("document.getElementById('lbf').requestSubmit()"); await pg.wait_for_timeout(1800)
        c('es: busca sem resultado', 'No encontramos nada para "zzzqqq".' in await pg.evaluate(T))
        await pg.click('#lang'); await pg.wait_for_timeout(3000)
        c('volta ao português pelo mesmo botão', 'Vitrine de ofertas' in await pg.evaluate(T) and 'Vidriera' not in await pg.evaluate(T))
        c('vitrine: sem erros na tela', not err, err); await pg.context.close()
        # link direto em espanhol e vitrine fechada
        pg, err = await abre(br, B, url='/liquida/?lang=es')
        c('link com ?lang=es já abre em espanhol', 'Todas las ofertas' in await pg.evaluate(T) and not err, err); await pg.context.close()
        h.sq(D, "update liquida set publica=false where cidade='sao-borja'")
        pg, err = await abre(br, B, 'es')
        c('es: aviso de vitrine em preparação', 'está en preparación' in await pg.evaluate(T) and not err, (await pg.evaluate(T))[:200]); await pg.context.close()
        # o painel da loja não muda de idioma
        h.sq(D, "insert into sessoes_loja(token_hash,loja) values (_hash('tokes'),'%s')" % L)
        ctx = await br.new_context(viewport={'width': 400, 'height': 850}); await h.rotas(ctx, B); await ctx.add_init_script("try{localStorage.setItem('cc-lang','es');localStorage.setItem('cc-token-loja','tokes');localStorage.setItem('cc-app-nao','1')}catch(e){}")
        pg = await ctx.new_page(); await pg.goto(B + '/loja/'); await pg.wait_for_timeout(3000)
        c('painel da loja segue em português e sem bandeira', await pg.evaluate("!document.getElementById('lang') && /Painel da loja/.test(document.body.innerText)")); await ctx.close(); await br.close()
    s.shutdown(); print('vitrine em espanhol:', ok, 'ok,', bad, 'com problema')
asyncio.run(main())
