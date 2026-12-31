# A tela nova em bancos sem os scripts mais recentes: sem o 78 (totais como antes) e sem as consultas de vendas, arquivo e origens.
import asyncio, re, sys, h, seed
from playwright.async_api import async_playwright
SITE = h.SITE; PORTA = 8796; BASE = 'http://127.0.0.1:%d' % PORTA
ok = 0; ruim = []
def c(nome, cond, det=''):
    global ok
    if cond: ok += 1
    else: ruim.append(nome + (' :: ' + str(det)[:400] if det != '' else ''))
def limpa(t): return re.sub(r'\s+', ' ', (t or '').replace('\u00a0', ' ')).strip()
async def abre(br, D, porta):
    srv = h.servidor(SITE, porta, D); base = 'http://127.0.0.1:%d' % porta
    pg, er = await h.abre(br, base, '/entidade/', seed.ENT, 1280, 900, 1800, 'acisb@teste.com')
    return srv, pg, er
async def tiles(pg, sel):
    return await pg.evaluate("""s => Array.from(document.querySelectorAll(s + ' .tile')).map(t => [t.querySelector('b').innerText.replace(/\\u00a0/g,' ').trim(), t.querySelector('span').innerText.replace(/\\s+/g,' ').trim()])""", sel)
async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--no-sandbox'])
        # 1) banco sem o script 78
        D = 'tliq5'; h.clone(D, 'tbase'); seed.usuarios(D); seed.liquida(D)
        srv, pg, er = await abre(br, D, PORTA)
        c('sem o 78: cartão', limpa(await pg.inner_text('#liqCard')).find('1.044 visualizações') > 0, limpa(await pg.inner_text('#liqCard')))
        await pg.click('#liqCard [data-ir="liquida-res"]'); await pg.wait_for_timeout(1400)
        tl = await tiles(pg, '#lqResumo'); c('sem o 78: resumo igual', tl == [['5', 'lojas com ofertas'], ['9', 'ofertas na vitrine'], ['1.044', 'visualizações'], ['88', 'contatos com as lojas'], ['10', 'reservas'], ['R$ 2.279', 'movimentado']], tl)
        c('sem o 78: sem erro', er == [], er); await pg.context.close(); srv.shutdown()
        # 2) sem vendas informadas (script 49), sem arquivo (50) e sem origens (77)
        D = 'tliq6'; h.clone(D, 'tbase'); seed.usuarios(D); seed.liquida(D)
        h.sq(D, 'drop function public.adm_vendas(); drop function public.adm_reservas_arquivo(); drop function public.adm_origens();')
        srv, pg, er = await abre(br, D, PORTA + 1)
        tl = await tiles(pg, '#liqCard'); c('sem vendas: cartão usa as reservas retiradas', tl[-1] == ['R$ 548', 'movimentado'] and tl[-2] == ['10', 'reservas'], tl)
        await pg.click('#liqCard [data-ir="liquida-res"]'); await pg.wait_for_timeout(1400)
        ids = await pg.evaluate("Array.from(document.querySelectorAll('#lqRes > [id]')).map(x => x.id).join(',')")
        c('sem vendas, arquivo e origens: quadros que sobram', ids.replace('lqPer,', '') == 'lqResumo,lqFunil,lqLojas,admRes,lqTop', ids)      # lqPer: quadro por período, só em banco com o script 87
        fu = await pg.evaluate("Array.from(document.querySelectorAll('#lqFunil .lf')).map(x => [x.querySelector('span').innerText, x.querySelector('b').innerText, x.querySelector('small').innerText.replace(/\\u00a0/g,' ')])")
        c('sem vendas: funil conta só as reservas retiradas', fu[3][:2] == ['Vendas registradas', '4'] and fu[3][2] == '4 reservas retiradas · R$ 547,60.', fu)
        tl = await tiles(pg, '#admRes'); c('sem arquivo: reservas com os números básicos', tl == [['10', 'reservas feitas'], ['1', 'aguardando a loja'], ['1', 'separada, a retirar'], ['4', 'retiradas · R$ 547,60'], ['1', 'sem resposta da loja']] and await pg.query_selector('#arqCsv') is None, tl)
        tela = await pg.evaluate("Array.from(document.querySelectorAll('#lqLojas tbody tr')).map(tr => [tr.children[0].innerText, tr.children[7].innerText.replace(/\\u00a0/g,' ')])")
        c('sem vendas: por loja usa o valor das retiradas', dict(tela).get('Brinquedos') == 'R$ 239,70' and len(tela) == 5, tela)
        c('sem vendas, arquivo e origens: sem erro', er == [], er); await pg.context.close(); srv.shutdown()
        # 3) sem reservas também
        h.sq(D, 'drop function public.adm_reservas();')
        srv, pg, er = await abre(br, D, PORTA + 2)
        tl = await tiles(pg, '#liqCard'); c('sem reservas: cartão só com a vitrine', [x[1] for x in tl] == ['lojas com ofertas', 'ofertas na vitrine', 'visualizações'], tl)
        await pg.click('#liqCard [data-ir="liquida-res"]'); await pg.wait_for_timeout(1400)
        ids = await pg.evaluate("Array.from(document.querySelectorAll('#lqRes > [id]')).map(x => x.id).join(',')")
        c('sem reservas: quadros que sobram', ids.replace('lqPer,', '') == 'lqResumo,lqFunil,lqLojas,lqTop', ids)
        c('sem reservas: funil com duas etapas', await pg.evaluate("document.querySelectorAll('#lqFunil .lf').length") == 2)
        c('sem reservas: sem erro', er == [], er); await pg.context.close(); srv.shutdown()
        await br.close()
    print('bancos antigos: %d ok, %d com problema' % (ok, len(ruim)))
    for x in ruim: print('  FALHOU', x)
asyncio.run(main())
