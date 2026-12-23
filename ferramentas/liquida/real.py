# O pacote do site real, já tirado do zip: config sem a marca de testes e campanha de 25 a 30/01/2027 (ainda por começar).
# Uso: python3 real.py <pasta onde o zip foi aberto>      (sem a pasta, confere a pasta site/ do repositório)
import asyncio, re, sys
import h, seed
from playwright.async_api import async_playwright
PASTA = sys.argv[1] if len(sys.argv) > 1 else h.SITE; PORTA = 8830; BASE = 'http://127.0.0.1:%d' % PORTA
ok = 0; ruim = []
def c(nome, cond, det=''):
    global ok
    if cond: ok += 1
    else: ruim.append(nome + (' :: ' + str(det)[:400] if det != '' else ''))
def limpa(t): return re.sub(r'\s+', ' ', (t or '').replace('\u00a0', ' ')).strip()
async def main():
    D = 'treal'; h.clone(D, 'tbase'); seed.usuarios(D); seed.liquida(D, itaqui=False)
    o, e = h.sq(D, h.ler('banco/78-liquida-totais-por-cidade.sql')); assert 'ERROR' not in e, e
    h.sq(D, "update liquida set d1 = date '2027-01-25', d2 = date '2027-01-30', todas_lojas = false where cidade = 'sao-borja'")
    dias = int(h.um(D, "select date '2027-01-25' - (now() at time zone 'America/Sao_Paulo')::date"))
    srv = h.servidor(PASTA, PORTA, D, ambiente=None)      # config como o do real: sem a marca de testes
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--no-sandbox'])
        pg, er = await h.abre(br, BASE, '/entidade/', seed.ENT, 1280, 900, 1900, 'acisb@teste.com')
        card = limpa(await pg.inner_text('#liqCard'))
        c('real: cartão no Início com a campanha por começar', await pg.is_visible('#liqCard') and ('Começa em %d dias' % dias) in card and 'De 25/01/2027 a 30/01/2027' in card, card)
        c('real: sem faixa de ambiente de testes', await pg.query_selector('#ambTeste') is None and 'AMBIENTE DE TESTES' not in (await pg.inner_text('body')).upper())
        c('real: botão cheio do cartão é o da Gestão (campanha em preparação)', await pg.evaluate("document.querySelector('#liqCard .btn:not(.ghost)').dataset.ir") == 'liquida-ges')
        await pg.click('#admNav [data-ir="liquida"]'); await pg.wait_for_timeout(1300)
        c('real: antes da campanha a tela abre na Gestão', await pg.evaluate("document.querySelector('#admSub [aria-current=page]').dataset.ir") == 'liquida-ges' and await pg.is_visible('#lqAjustes'))
        c('real: sem limpeza nem apagar vendas', await pg.query_selector('#lqLimpeza') is None and await pg.query_selector('#lqZ') is None and await pg.query_selector('#admVenZ') is None)
        c('real: ajustes com as datas da campanha', await pg.input_value('#lq1') == '2027-01-25' and await pg.input_value('#lq2') == '2027-01-30')
        await pg.click('#admSub [data-ir="liquida-res"]'); await pg.wait_for_timeout(1400)
        cab = limpa(await pg.inner_text('#lqRes .card'))
        c('real: Resultados com o momento da campanha e os quadros', ('Começa em %d dias' % dias) in cab and await pg.is_visible('#lqResumo') and await pg.is_visible('#lqFunil') and await pg.is_visible('#lqLojas') and await pg.is_visible('#admOri'), cab)
        await pg.evaluate("Object.defineProperty(navigator, 'clipboard', { value: { writeText: t => { window.__copiado = t; return Promise.resolve(); } }, configurable: true })")
        await pg.click('#admOri [data-via="wa"]'); await pg.wait_for_timeout(300)
        c('real: link de divulgação sai com o endereço do próprio site', await pg.evaluate("window.__copiado") == BASE + '/liquida/?via=wa' and limpa(await pg.inner_text('#toast')) == 'Link copiado.', await pg.evaluate("window.__copiado"))
        c('real: entidade sem erro', er == [], er); await pg.context.close()
        pg, er = await h.abre(br, BASE, '/adm/', seed.ADM, 1280, 900, 1900, 'dono@teste.com')
        c('real /adm/: Liquida no menu', 'Liquida' in limpa(await pg.inner_text('#admNav')))
        await pg.click('#admNav [data-ir="liquida"]'); await pg.wait_for_timeout(1400)
        c('real /adm/: Gestão com a caixa do Instagram e sem limpeza', await pg.query_selector('#igBox') is not None and await pg.query_selector('#lqLimpeza') is None and await pg.is_visible('#lqConf'))
        c('real /adm/: sem erro', er == [], er); await pg.context.close()
        pg, er = await h.abre(br, BASE, '/adm/?liquida', seed.ADM, 1280, 900, 1900, 'dono@teste.com')
        c('real /adm/?liquida: abre com as duas partes', limpa(await pg.inner_text('#admSub')).startswith('Resultados Gestão') and er == [], (limpa(await pg.inner_text('#admSub')), er)); await pg.context.close()
        pg, er = await h.abre(br, BASE, '/entidade/', seed.ENT, 390, 844, 1900, 'acisb@teste.com')
        c('real no celular: Início sem rolagem lateral', await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1") and await pg.is_visible('#liqCard') and er == [], er); await pg.context.close()
        for caminho in ('/', '/loja/', '/liquida/', '/sobre/'):
            pg, er = await h.abre(br, BASE, caminho, None, 390, 844, 1000)
            c('real: %s abre' % caminho, er == [] and len(limpa(await pg.inner_text('body'))) > 40, er); await pg.context.close()
        ctx = await br.new_context(); pg = await ctx.new_page()
        r = await pg.goto(BASE + '/exemplo/'); c('real: não existe /exemplo/', r.status == 404, r.status)
        r = await pg.goto(BASE + '/itaqui/'); c('real: não existe /itaqui/', r.status == 404, r.status)
        t = open(PASTA + '/app.js', encoding='utf-8').read().lower(); c('real: app.js sem Itaqui', 'itaqui' not in t)
        r = await pg.goto(BASE + '/robots.txt'); t = await r.text(); c('real: robots do site real', r.status == 200 and 'Sitemap: https://circuitodocomercio.com.br/sitemap.xml' in t and 'Disallow: /\n' not in t, t)
        r = await pg.goto(BASE + '/sitemap.xml'); c('real: sitemap presente', r.status == 200)
        await ctx.close(); await br.close()
    srv.shutdown()
    print('zip do real: %d ok, %d com problema' % (ok, len(ruim)))
    for x in ruim: print('  FALHOU', x)
asyncio.run(main())
