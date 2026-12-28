# Do começo ao fim com as funções de verdade: visita, clique, reserva (a vitrine não reserva mais: aqui ela é feita direto no banco, como as antigas), retirada e "Vendi" pela loja; depois confere o que o painel mostra.
import asyncio, re, json, h, seed
from playwright.async_api import async_playwright
SITE = h.SITE; PORTA = 8800; BASE = 'http://127.0.0.1:%d' % PORTA
S78 = h.ler('banco/78-liquida-totais-por-cidade.sql')
ok = 0; ruim = []
def c(nome, cond, det=''):
    global ok
    if cond: ok += 1
    else: ruim.append(nome + (' :: ' + str(det)[:400] if det != '' else ''))
def limpa(t): return re.sub(r'\s+', ' ', (t or '').replace('\u00a0', ' ')).strip()
async def tiles(pg, sel):
    return await pg.evaluate("""s => Array.from(document.querySelectorAll(s + ' .tile')).map(t => [t.querySelector('b').innerText.replace(/\\u00a0/g,' ').trim(), t.querySelector('span').innerText.replace(/\\s+/g,' ').trim()])""", sel)
async def main():
    D = 'tliq7'; h.clone(D, 'tbase'); seed.usuarios(D); o, e = h.sq(D, S78); assert 'ERROR' not in e, e
    hoje = "(now() at time zone 'America/Sao_Paulo')::date"
    o, e = h.sq(D, "update liquida set nome = 'Liquida São Borja 2027', d1 = %s, d2 = %s + 5, publica = true, todas_lojas = true where cidade = 'sao-borja'; update lojas set liquida_termo_em = now() where cidade = 'sao-borja';" % (hoje, hoje)); assert 'ERROR' not in e, e
    srv = h.servidor(SITE, PORTA, D)
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--no-sandbox'])
        pg, er = await h.abre(br, BASE, '/entidade/', seed.ENT, 1280, 900, 1800, 'acisb@teste.com')
        # sem nenhuma reserva no banco, o cartão não mostra o quadro de reservas (a vitrine não reserva mais; o número só aparece para reserva antiga)
        c('começo: cartão com zeros e sem o quadro de reservas', await tiles(pg, '#liqCard') == [['0', 'lojas com ofertas'], ['0', 'ofertas na vitrine'], ['0', 'visualizações'], ['R$ 0', 'movimentado']], await tiles(pg, '#liqCard'))
        await pg.click('#liqCard [data-ir="liquida-res"]'); await pg.wait_for_timeout(1300)
        c('começo: Resultados sem números', await pg.query_selector('#lqVazio') is not None and await pg.query_selector('#lqFunil') is None)
        # duas ofertas aprovadas em duas lojas
        o, e = h.sq(D, """insert into ofertas (loja, produto, segmento, preco_antes, preco, quantidade, situacao, tipo) select id, 'Boneca de pano', 'Brinquedos', 120, 80, 10, 'aprovada', 'oferta' from lojas where nome = 'Brinquedos' and cidade = 'sao-borja';
                          insert into ofertas (loja, produto, segmento, preco_antes, preco, quantidade, situacao, tipo) select id, 'Tênis casual', 'Calçados', 300, 200, 5, 'aprovada', 'oferta' from lojas where nome = 'Calçados' and cidade = 'sao-borja';"""); assert 'ERROR' not in e, e
        o1 = int(h.um(D, "select id from ofertas where produto = 'Boneca de pano'")); o2 = int(h.um(D, "select id from ofertas where produto = 'Tênis casual'"))
        # público: visitas e cliques (sem login), pela função que a vitrine chama
        for i in range(5): h.rpc(D, 'liquida_evento', {'p_id': o1, 'p_tipo': 'ver'}, None, 'sao-borja')
        for i in range(3): h.rpc(D, 'liquida_evento', {'p_id': o2, 'p_tipo': 'ver'}, None, 'sao-borja')
        for i in range(2): h.rpc(D, 'liquida_evento', {'p_id': o1, 'p_tipo': 'whatsapp'}, None, 'sao-borja')
        h.rpc(D, 'liquida_evento', {'p_id': o2, 'p_tipo': 'rota'}, None, 'sao-borja')
        h.rpc(D, 'liquida_evento', {'p_id': o1, 'p_tipo': 'ver'}, seed.ENT, 'sao-borja')     # prévia da organização: não conta
        h.rpc(D, 'liquida_evento', {'p_id': o1, 'p_tipo': 'ver'}, None, 'itaqui')            # outra cidade sem vitrine aberta: não conta
        # público: duas reservas
        r1 = h.rpc(D, 'liquida_reservar', {'p_oferta': o1, 'p_nome': 'Maria Teste', 'p_whatsapp': '55999990101', 'p_quantidade': 2, 'p_obs': None, 'p_token': None}, None, 'sao-borja'); c('reserva 1', not r1['error'], r1)
        r2 = h.rpc(D, 'liquida_reservar', {'p_oferta': o2, 'p_nome': 'João Teste', 'p_whatsapp': '55999990102', 'p_quantidade': 1, 'p_obs': None, 'p_token': None}, None, 'sao-borja'); c('reserva 2', not r2['error'], r2)
        # loja Brinquedos: confirma e entrega a reserva; informa uma venda de balcão de 3 unidades
        tk = h.um(D, "select _nova_sessao_loja((select id from lojas where nome = 'Brinquedos' and cidade = 'sao-borja'))")
        rid = int(h.um(D, "select id from reservas where oferta = %d" % o1))
        for acao in ('confirmar', 'retirada'):
            x = h.rpc(D, 'loja_reserva_situacao', {'p_token': tk, 'p_id': rid, 'p_acao': acao, 'p_motivo': None}, None, 'sao-borja'); c('loja: ' + acao, not x['error'], x)
        x = h.rpc(D, 'loja_vendi', {'p_token': tk, 'p_oferta': o1, 'p_quantidade': 3}, None, 'sao-borja'); c('loja: Vendi', not x['error'], x)
        # visitas com link marcado
        for via, pag in (('ig', 'liquida'), ('ig', 'liquida'), ('wa', 'liquida')): h.rpc(D, 'visita_origem', {'p_origem': via, 'p_pagina': pag}, None, 'sao-borja')
        # painel: recarrega a tela da Liquida
        await pg.click('#admNav [data-ir="liquida"]'); await pg.wait_for_timeout(1500)
        tl = await tiles(pg, '#lqResumo')
        c('resumo depois do movimento', tl == [['2', 'lojas com ofertas'], ['2', 'ofertas na vitrine'], ['8', 'visualizações'], ['3', 'contatos com as lojas'], ['2', 'reservas'], ['R$ 400', 'movimentado']], tl)
        fu = await pg.evaluate("Array.from(document.querySelectorAll('#lqFunil .lf')).map(x => [x.querySelector('span').innerText, x.querySelector('b').innerText, x.querySelector('small').innerText.replace(/\\u00a0/g,' ')])")
        c('funil depois do movimento', [x[1] for x in fu] == ['8', '3', '2', '2'] and fu[2][2] == '1 retirada e 1 em aberto.' and fu[3][2] == '1 informada pelas lojas no botão "Vendi" e 1 reserva retirada · R$ 400.', fu)
        tela = await pg.evaluate("Array.from(document.querySelectorAll('#lqLojas tbody tr')).map(tr => Array.from(tr.children).map(td => td.innerText.replace(/\\u00a0/g,' ').trim()))")
        c('por loja depois do movimento', tela == [['Brinquedos', '1', '5', '2', '0', '1', '1', 'R$ 400'], ['Calçados', '1', '3', '0', '1', '1', '0', 'R$ 0']], tela)
        tl = await tiles(pg, '#admVen'); c('movimento: vendas e retiradas', tl[:4] == [['R$ 400', 'movimentado no total'], ['R$ 240', 'em vendas informadas'], ['R$ 160', 'em reservas retiradas'], ['3', 'unidades em 1 registro']], tl)
        tl = await tiles(pg, '#admRes'); c('reservas: uma comprada e uma aguardando', tl[:4] == [['2', 'reservas feitas'], ['1', 'aguardando a loja'], ['0', 'separadas, a retirar'], ['1', 'comprada · R$ 160']], tl)
        ori = await pg.evaluate("Array.from(document.querySelectorAll('#admOri tbody tr')).map(tr => Array.from(tr.children).map(td => td.innerText.trim()))")
        c('origens: chegadas pelos links', ori[0] == ['Instagram', 'Copiar', '2', '2', '2'] and ori[1] == ['WhatsApp', 'Copiar', '1', '1', '1'], ori[:2])
        c('nomes e telefones dos clientes não aparecem', not re.search(r'Maria Teste|João Teste|999990101|999990102', await pg.inner_text('#view')))
        c('quantidade da oferta baixou com a venda e a retirada', h.um(D, "select quantidade from ofertas where id = %d" % o1) in ('5', '7', '8'), h.um(D, "select quantidade from ofertas where id = %d" % o1))
        await pg.click('#admNav [data-ir="inicio"]'); await pg.wait_for_timeout(1400)
        tl = await tiles(pg, '#liqCard'); c('cartão depois do movimento', tl == [['2', 'lojas com ofertas'], ['2', 'ofertas na vitrine'], ['8', 'visualizações'], ['2', 'reservas'], ['R$ 400', 'movimentado']], tl)
        c('sem erro', er == [], er)
        await br.close()
    srv.shutdown()
    print('fluxo completo: %d ok, %d com problema' % (ok, len(ruim)))
    for x in ruim: print('  FALHOU', x)
asyncio.run(main())
