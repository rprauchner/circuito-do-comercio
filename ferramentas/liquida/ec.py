# "Você economiza R$ X" na oferta aberta e o aviso de que a entrega grátis vale só dentro da cidade (em português e em espanhol).
import sys, asyncio, subprocess, os, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import h, seed
from playwright.async_api import async_playwright
BASE = os.environ.get('BASE', 'tprod'); P = 8897; ok = 0; bad = 0
def c(n, cond, x=''):
    global ok, bad
    if cond: ok += 1
    else: bad += 1; print('FALHOU', n, str(x)[:500])
def brl(v): return ('R$\xa0' + ('%.2f' % v).replace('.', ',')) if v < 1000 else None
async def vit(br, B, lang):
    ctx = await br.new_context(viewport={'width': 390, 'height': 800}, locale='pt-BR'); await h.rotas(ctx, B)
    await ctx.add_init_script("try{localStorage.setItem('cc-lang','%s')}catch(e){}" % lang)
    pg = await ctx.new_page(); err = []; pg.on('pageerror', lambda e: err.append(str(e)))
    await pg.goto(B + '/liquida/'); await pg.wait_for_timeout(3000); return pg, err
async def abre(pg, oid):
    await pg.goto(pg.url.split('/liquida/')[0] + '/liquida/?o=%s' % oid); await pg.wait_for_timeout(3200)
    r = await pg.evaluate("(function(){var q=function(i){return document.getElementById(i)},e=q('ofEco'),v=q('ofVant'),s=v&&v.querySelector('.vantso');return {eco:e?e.innerText.replace(/\\s+/g,' ').trim():null,vant:v?v.innerText.replace(/\\s+/g,' ').trim():null,so:s?s.innerText.trim():null,soVis:!!s&&s.getBoundingClientRect().height>0,href:q('ofWa')?decodeURIComponent(q('ofWa').href):''}})()")
    return r
async def fecha(pg): pass
async def main():
    D = 'tec'; h.clone(D, BASE); seed.usuarios(D); seed.liquida(D, itaqui=False)
    r = subprocess.run(['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-qAt', D, '-f', h.RAIZ + '/banco/85-vantagem-da-vitrine.sql'], capture_output=True, text=True); assert 'Pronto' in r.stdout, r.stderr
    Ls = [x.split('|') for x in h.um(D, "select l.id||'|'||l.nome from lojas l where l.cidade='sao-borja' and l.situacao='ativa' and exists (select 1 from ofertas o where o.loja=l.id and _liq_vigente(o) and o.tipo<>'servico') order by l.nome").split('\n')]
    (LA, nA), (LB, nB), (LC, nC) = Ls[:3]
    o, e = h.sq(D, """update lojas set contato='55999718207', vantagem='Entrega grátis na cidade' where id='%s'; insert into sessoes_loja(token_hash,loja) values (_hash('tokec'),'%s');
      update lojas set contato=null, endereco='Rua A, 1', vantagem='Entrega grátis na cidade' where id='%s'; update lojas set contato='55999990123', vantagem='Brinde na retirada' where id='%s';""" % (LA, LA, LB, LC)); assert 'ERROR' not in e, e
    def of(loja): return h.um(D, "select id||'|'||preco||'|'||preco_antes from ofertas o where loja='%s' and _liq_vigente(o) and tipo<>'servico' and relampago_inicio is null order by id limit 1" % loja).split('|')
    oA, oB, oC = of(LA), of(LB), of(LC)
    sv = h.um(D, "select id from ofertas o where _liq_vigente(o) and loja='%s' order by id desc limit 1" % LC)
    o, e = h.sq(D, "update ofertas set tipo='servico', preco_antes=null where id=%s and id<>%s" % (sv, oC[0])); assert 'ERROR' not in e, e
    B = 'http://127.0.0.1:%d' % P; s = h.servidor(h.SITE, P, D); SO = 'Só dentro da cidade: não vale para o interior nem para a Argentina.'
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--no-sandbox'])
        pg, err = await vit(br, B, 'pt')
        r = await abre(pg, oA[0]); eco = float(oA[2]) - float(oA[1])
        c('pt: "Você economiza" com a diferença certa', r['eco'] == 'Você economiza ' + brl(eco).replace('\xa0', ' ') or r['eco'] == 'Você economiza ' + brl(eco), (r['eco'], eco))
        c('pt: entrega grátis avisa que é só dentro da cidade', r['so'] == SO and r['soVis'] and r['vant'].startswith('Chame e ganhe: entrega grátis na cidade ' + SO), r)
        c('pt: mensagem do WhatsApp como antes', r['href'].endswith(', com entrega grátis na cidade. Ainda tem?'), r['href'])
        await pg.screenshot(path=h.FOTOS + '/ec-oferta.png'); await fecha(pg)
        r = await abre(pg, oB[0])
        c('pt: loja sem telefone também avisa', r['so'] == SO and r['vant'] == 'Vantagem: entrega grátis na cidade ' + SO + ' Diga na loja que você viu esta oferta no Circuito do Comércio.', r); await fecha(pg)
        r = await abre(pg, oC[0])
        c('pt: outra vantagem não leva o aviso', r['so'] is None and r['eco'] and r['eco'].startswith('Você economiza R$'), r); await fecha(pg)
        r = await abre(pg, sv); c('pt: serviço sem preço anterior não mostra economia', r['eco'] is None and await pg.evaluate("!!document.querySelector('#sheet h2')"), r)
        c('pt: sem erros na tela', not err, err); await pg.context.close()
        pg, err = await vit(br, B, 'es')
        r = await abre(pg, oA[0])
        c('es: "Ahorrás" e o aviso em espanhol', r['eco'].startswith('Ahorrás R$') and r['so'] == 'Solo dentro de la ciudad: no vale para el interior ni para Argentina.', r)
        await pg.screenshot(path=h.FOTOS + '/ec-oferta-es.png')
        c('es: sem erros na tela', not err, err); await pg.context.close()
        # painel da loja: avisa o lojista do que o cliente vai ler
        ctx = await br.new_context(viewport={'width': 400, 'height': 850}); await h.rotas(ctx, B); await ctx.add_init_script("try{localStorage.setItem('cc-token-loja','tokec');localStorage.setItem('cc-app-nao','1')}catch(e){}")
        pg = await ctx.new_page(); err = []; pg.on('pageerror', lambda e: err.append(str(e))); await pg.goto(B + '/loja/'); await pg.wait_for_timeout(3500)
        await pg.evaluate("document.querySelector('#admNav [data-ir=\"vitrine\"]').click()"); await pg.wait_for_timeout(1800)
        t = await pg.evaluate("(document.getElementById('liqVantSo')||{}).innerText||''")
        c('loja: com entrega grátis, o painel explica o limite', t == 'Entrega grátis: o cliente é avisado de que vale só dentro da cidade, sem interior e sem Argentina.', t)
        await (await pg.query_selector('#liqVant')).screenshot(path=h.FOTOS + '/ec-loja.png')
        await pg.evaluate("Array.prototype.filter.call(document.querySelectorAll('#liqVant button'),function(b){return b.innerText.trim()==='Trocar'})[0].click()"); await pg.wait_for_timeout(500)
        await pg.evaluate("document.querySelector('#liqVant [data-vant=\"Brinde na retirada\"]').click()"); await pg.wait_for_timeout(1500)
        c('loja: trocando de vantagem, o aviso some', await pg.evaluate("!document.getElementById('liqVantSo')") and not err, err); await ctx.close(); await br.close()
    s.shutdown(); print('economia e entrega grátis:', ok, 'ok,', bad, 'com problema')
asyncio.run(main())
