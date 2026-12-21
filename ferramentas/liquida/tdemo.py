# Demonstração da Liquida para a homologação: só roda em banco marcado como testes; confere os números na tela.
import asyncio, re, h, seed
from playwright.async_api import async_playwright
SITE = h.SITE; PORTA = 8810; BASE = 'http://127.0.0.1:%d' % PORTA
S78 = h.ler('banco/78-liquida-totais-por-cidade.sql'); DEMO = h.ler('homologacao/demonstracao-liquida.sql'); MARCA = h.ler('homologacao/marcar-ambiente-de-testes.sql')
ok = 0; ruim = []
def c(nome, cond, det=''):
    global ok
    if cond: ok += 1
    else: ruim.append(nome + (' :: ' + str(det)[:400] if det != '' else ''))
def limpa(t): return re.sub(r'\s+', ' ', (t or '').replace('\u00a0', ' ')).strip()
async def tiles(pg, sel):
    return await pg.evaluate("""s => Array.from(document.querySelectorAll(s + ' .tile')).map(t => [t.querySelector('b').innerText.replace(/\\u00a0/g,' ').trim(), t.querySelector('span').innerText.replace(/\\s+/g,' ').trim()])""", sel)
def conta(D): return h.um(D, "select (select count(*) from ofertas) || '/' || (select count(*) from reservas) || '/' || (select count(*) from oferta_vendas) || '/' || (select count(*) from oferta_contagem) || '/' || (select coalesce(sum(n), 0) from origens_visitas)")
async def main():
    # banco sem a marca de testes (como o real): para e não cria nada
    D0 = 'tdemo0'; h.clone(D0, 'tbase'); h.sq(D0, S78); o, e = h.sq(D0, DEMO)
    c('sem a marca de testes: para', 'PAREI: este banco não está marcado como ambiente de testes' in e and conta(D0) == '0/0/0/0/0', (e, conta(D0)))
    # banco de testes
    D = 'tdemo1'; h.clone(D, 'tbase'); seed.usuarios(D); h.sq(D, S78); h.sq(D, MARCA)
    o, e = h.sq(D, DEMO); c('demonstração roda', 'ERROR' not in e and 'Pronto: demonstração da Liquida em São Borja. Ofertas: 14, reservas: 10, vendas informadas: 9.' in o, (o, e))
    c('contagens', conta(D) == '14/10/9/36/198', conta(D))
    c('situações das ofertas', h.um(D, "select string_agg(situacao || '=' || n, ',' order by situacao) from (select situacao, count(*) n from ofertas group by 1) x") == 'aprovada=11,pendente=2,retirada=1')
    c('campanha em andamento e aberta', h.um(D, "select (d1 = _hoje_br() - 2) and (d2 = _hoje_br() + 3) and publica and todas_lojas from liquida where cidade = 'sao-borja'") == 't')
    antes = conta(D); o, e = h.sq(D, DEMO)
    c('segunda rodada: para e não mexe', 'NADA FOI ALTERADO: São Borja já tem ofertas' in e and conta(D) == antes, (e, conta(D)))
    # com participantes de verdade: para
    D2 = 'tdemo2'; h.clone(D2, 'tbase'); h.sq(D2, S78); h.sq(D2, MARCA)
    o, e = h.sq(D2, "insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, demo, teste) select 'Pessoa ' || g, '5599888' || lpad(g::text, 4, '0'), 's', 'h', 'v', now(), false, false from generate_series(1, 51) g"); assert 'ERROR' not in e, e
    o, e = h.sq(D2, DEMO); c('banco com participantes de verdade: para', 'PAREI: este parece ser o banco REAL' in e and conta(D2) == '0/0/0/0/0', e)
    # depois da limpeza pelo painel, recria do zero (sem acumular reservas e vendas)
    r = h.rpc(D, 'adm_liquida_zerar', {}, seed.ADM, 'sao-borja'); c('limpeza pelo painel', not r['error'], r)
    o, e = h.sq(D, DEMO); c('recria depois da limpeza, sem acumular', 'ERROR' not in e and conta(D) == '14/10/9/36/198', (e, conta(D)))
    srv = h.servidor(SITE, PORTA, D)
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--no-sandbox'])
        pg, er = await h.abre(br, BASE, '/entidade/', seed.ENT, 1280, 900, 1900, 'acisb@teste.com')
        tl = await tiles(pg, '#liqCard'); c('cartão com a demonstração', tl == [['7', 'lojas com ofertas'], ['11', 'ofertas na vitrine'], ['1.641', 'visualizações'], ['10', 'reservas'], ['R$ 2.378', 'movimentado']], tl)
        c('cartão: em andamento e 3 para conferir', 'Em andamento · dia 3 de 6' in limpa(await pg.inner_text('#liqCard')) and '3 itens para conferir' in limpa(await pg.inner_text('#liqCard')))
        await pg.screenshot(path=h.FOTOS + '/d1-inicio.png', full_page=False)
        await pg.click('#liqCard [data-ir="liquida-res"]'); await pg.wait_for_timeout(1500)
        tl = await tiles(pg, '#lqResumo'); c('resumo com a demonstração', tl == [['7', 'lojas com ofertas'], ['11', 'ofertas na vitrine'], ['1.641', 'visualizações'], ['160', 'contatos com as lojas'], ['10', 'reservas'], ['R$ 2.378', 'movimentado']], tl)
        tela = await pg.evaluate("Array.from(document.querySelectorAll('#lqLojas tbody tr')).map(tr => [tr.children[0].innerText, tr.children[7].innerText.replace(/\\u00a0/g,' ')])")
        c('por loja: 7 lojas, soma igual ao total', len(tela) == 7 and abs(sum(float(x[1].replace('R$ ', '').replace('.', '').replace(',', '.')) for x in tela) - 2378.0) < 0.01, tela)
        await pg.screenshot(path=h.FOTOS + '/d2-resultados.png', full_page=True)
        await pg.click('#admSub [data-ir="liquida-ges"]'); await pg.wait_for_timeout(800)
        c('gestão com a demonstração', await pg.evaluate("document.querySelectorAll('#lqConf [data-lap]').length") == 2 and await pg.evaluate("document.querySelectorAll('#lqAvisos [data-lavr]').length") == 1 and await pg.evaluate("document.querySelectorAll('#lqNaVitrine [data-lret]').length") == 11)
        await pg.screenshot(path=h.FOTOS + '/d3-gestao.png', full_page=False)
        c('sem erro', er == [], er); await pg.context.close()
        pg, er = await h.abre(br, BASE, '/liquida/', None, 390, 844, 1800)
        c('vitrine pública mostra as ofertas da demonstração', '11 ofertas' in limpa(await pg.inner_text('body')) and er == [], limpa(await pg.inner_text('body'))[:200]); await pg.context.close()
        await br.close()
    srv.shutdown()
    print('demonstração da Liquida: %d ok, %d com problema' % (ok, len(ruim)))
    for x in ruim: print('  FALHOU', x)
asyncio.run(main())
