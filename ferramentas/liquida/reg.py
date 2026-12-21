# Regressão das outras telas: cada item e aba do painel, a plataforma e as páginas públicas abrem sem erro.
import asyncio, re, h, seed
from playwright.async_api import async_playwright
SITE = h.SITE; PORTA = 8805; BASE = 'http://127.0.0.1:%d' % PORTA
S78 = h.ler('banco/78-liquida-totais-por-cidade.sql')
ok = 0; ruim = []
def c(nome, cond, det=''):
    global ok
    if cond: ok += 1
    else: ruim.append(nome + (' :: ' + str(det)[:400] if det != '' else ''))
def limpa(t): return re.sub(r'\s+', ' ', (t or '').replace('\u00a0', ' ')).strip()
async def main():
    D = 'tliq8'; h.clone(D, 'tbase'); seed.usuarios(D); seed.liquida(D); o, e = h.sq(D, S78); assert 'ERROR' not in e, e
    srv = h.servidor(SITE, PORTA, D)
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--no-sandbox'])
        async def painel(caminho, uid, email, grupos):
            pg, er = await h.abre(br, BASE, caminho, uid, 1280, 900, 1800, email)
            for g, tit, subs in grupos:
                b = await pg.query_selector('#admNav [data-ir="%s"]' % g)
                if not b: c('%s: item %s no menu' % (caminho, g), False); continue
                await b.click(); await pg.wait_for_timeout(700)
                c('%s: %s abre' % (caminho, g), limpa(await pg.inner_text('#admTit')) == tit and (await pg.evaluate("document.querySelector('#admNav [aria-current=page]') && document.querySelector('#admNav [aria-current=page]').dataset.ir")) == g, limpa(await pg.inner_text('#admTit')))
                for s in subs:
                    b = await pg.query_selector('#admSub [data-ir="%s"]' % s)
                    if not b: c('%s: aba %s em %s' % (caminho, s, g), False, limpa(await pg.inner_text('#admSub'))); continue
                    await b.click(); await pg.wait_for_timeout(800)
                    atual = await pg.evaluate("document.querySelector('#admSub [aria-current=page]') && document.querySelector('#admSub [aria-current=page]').dataset.ir")
                    c('%s: aba %s' % (caminho, s), atual == s and len(limpa(await pg.inner_text('#view'))) > 60, atual)
            c('%s: nenhuma tela com erro' % caminho, er == [], er)
            return pg, er
        ent = [('inicio', 'Início', ['alertas', 'inicio']), ('lojas', 'Lojas', ['recados', 'experiencias', 'lojas']), ('participantes', 'Participantes', []),
               ('premios', 'Prêmios e sorteio', ['sorteio', 'sorteiolojas', 'premios']), ('indicadores', 'Resultados', ['comparativo', 'resultados', 'relatorios', 'indicadores']),
               ('liquida', 'Liquida', ['liquida-ges', 'liquida-res']), ('datas', 'Configuração', [])]
        pg, er = await painel('/entidade/', seed.ENT, 'acisb@teste.com', ent)
        # Configuração: os blocos
        await pg.click('#admNav [data-ir="datas"]'); await pg.wait_for_timeout(600)
        blocos = await pg.evaluate("Array.from(document.querySelectorAll('#admSub [data-ir]')).map(b => b.innerText.trim())"); c('Configuração: blocos', blocos[:1] == ['Edição'] and 'Histórico' in blocos, blocos)
        for i in range(len(blocos)):
            await pg.evaluate("i => document.querySelectorAll('#admSub [data-ir]')[i].click()", i); await pg.wait_for_timeout(700)
        c('Configuração: blocos sem erro', er == [], er)
        # o Início continua com as abas do grupo e os quadros dele
        await pg.click('#admNav [data-ir="inicio"]'); await pg.wait_for_timeout(900)
        c('Início: atenção, edição e números', await pg.evaluate("!!document.getElementById('admAt') && document.querySelectorAll('.tiles[data-sec=inicio]:not(.sec-off) .tile').length === 6"))
        c('Início: quadros de outras seções escondidos', await pg.evaluate("Array.from(document.querySelectorAll('[data-sec=lojas]')).every(x => x.classList.contains('sec-off'))"))
        await pg.click('#admNav [data-ir="lojas"]'); await pg.wait_for_timeout(700)
        c('Lojas: cartão da Liquida some com o Início', await pg.evaluate("(() => { const x = document.getElementById('liqCard'); return !!x && (x.classList.contains('sec-off') || x.hidden) && x.getBoundingClientRect().height === 0; })()"))
        await pg.context.close()
        adm = [('plataforma', 'Visão geral', ['comparageral', 'plataforma']), ('inicio', 'Início', ['alertas', 'inicio']), ('lojas', 'Lojas', ['recados', 'experiencias', 'lojas']), ('participantes', 'Participantes', []),
               ('premios', 'Prêmios e sorteio', ['sorteio', 'sorteiolojas', 'premios']), ('indicadores', 'Resultados', ['comparativo', 'resultados', 'relatorios', 'indicadores']),
               ('liquida', 'Liquida', ['liquida-ges', 'liquida-res']), ('datas', 'Configuração', [])]
        pg, er = await painel('/adm/', seed.ADM, 'dono@teste.com', adm); await pg.context.close()
        pg, er = await painel('/itaqui/entidade/', seed.ITA, 'acii@teste.com', [('inicio', 'Início', ['alertas', 'inicio']), ('lojas', 'Lojas', []), ('liquida', 'Liquida', ['liquida-ges', 'liquida-res']), ('datas', 'Configuração', [])]); await pg.context.close()
        # páginas públicas
        for caminho, marca in (('/', 'Passaporte'), ('/loja/', 'Entrar'), ('/sobre/', 'Circuito do Comércio'), ('/itaqui/', 'Itaqui'), ('/entidade/', 'Painel da entidade'), ('/adm/', 'Administração')):
            pg, er = await h.abre(br, BASE, caminho, None, 390, 844, 1200)
            txt = limpa(await pg.inner_text('body')); c('pública %s abre' % caminho, marca.lower() in txt.lower() and er == [], (txt[:160], er)); await pg.context.close()
        # vitrine pública: ofertas, abrir uma oferta conta visualização; link para /sobre/
        antes = int(h.um(D, "select coalesce(sum(n), 0) from oferta_contagem where tipo = 'ver'"))
        pg, er = await h.abre(br, BASE, '/liquida/', None, 390, 844, 1800)
        txt = limpa(await pg.inner_text('body'))
        c('vitrine: ofertas aparecem', 'tênis casual' in txt.lower() and 'liquida são borja 2027' in txt.lower() and '9 ofertas' in txt, txt[:300])
        c('vitrine: link Conheça o Circuito', await pg.query_selector('a[href="/sobre/"]') is not None)
        alvo = await pg.query_selector('[data-of], [data-oferta], .ofcard')
        if alvo: await alvo.click(); await pg.wait_for_timeout(1200)
        depois = int(h.um(D, "select coalesce(sum(n), 0) from oferta_contagem where tipo = 'ver'"))
        c('vitrine: abrir a oferta conta uma visualização', alvo is not None and depois == antes + 1, (antes, depois))
        c('vitrine: sem erro', er == [], er); await pg.context.close()
        pg, er = await h.abre(br, BASE, '/liquida/?via=ig', None, 390, 844, 1500)
        c('vitrine com ?via: conta a chegada e limpa o endereço', h.um(D, "select n from origens_visitas where cidade = 'sao-borja' and origem = 'ig' and dia = (now() at time zone 'America/Sao_Paulo')::date and pagina = 'liquida'") == '15' and 'via=' not in pg.url and er == [], (pg.url, er)); await pg.context.close()
        await br.close()
    srv.shutdown()
    print('regressão das outras telas: %d ok, %d com problema' % (ok, len(ruim)))
    for x in ruim: print('  FALHOU', x)
asyncio.run(main())
