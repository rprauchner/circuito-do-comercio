# Vitrine sem reserva: o cliente fala com a loja só pelo WhatsApp (ou telefone, ou caminho até a loja).
# Confere a tela da oferta, a vantagem "Chame e ganhe", o painel da loja, a equipe e os Resultados da entidade,
# em três bancos: sem nenhuma reserva (como o real), com reservas antigas (homologação) e sem o script 85.
import sys, asyncio, subprocess, os, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import h, seed
from playwright.async_api import async_playwright
BASE = os.environ.get('BASE', 'tprod')      # tprod: banco com os scripts 79 a 84, como o real
P = 8861; ok = 0; bad = 0
def c(n, cond, x=''):
    global ok, bad
    if cond: ok += 1
    else: bad += 1; print('FALHOU', n, str(x)[:600])
def sql85(D):
    r = subprocess.run(['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-qAt', D, '-f', h.RAIZ + '/banco/85-vantagem-da-vitrine.sql'], capture_output=True, text=True); assert 'Pronto' in r.stdout, r.stderr
def lojas_com_oferta(D):
    return [x.split('|') for x in h.um(D, "select l.id||'|'||l.nome from lojas l where l.cidade='sao-borja' and l.situacao='ativa' and exists (select 1 from ofertas o where o.loja=l.id and _liq_vigente(o)) order by l.nome").split('\n')]
def conta(D, loja, tipo): return int(h.um(D, "select coalesce(sum(n),0) from oferta_contagem c join ofertas o on o.id=c.oferta where o.loja='%s' and c.tipo='%s'" % (loja, tipo)))
async def loja(br, base, tok='tokteste', w=400, hh=850, relogio=False):
    ctx = await br.new_context(viewport={'width': w, 'height': hh}); await h.rotas(ctx, base)
    await ctx.add_init_script("try{localStorage.setItem('cc-token-loja','%s');localStorage.setItem('cc-app-nao','1')}catch(e){}" % tok)
    pg = await ctx.new_page(); err = []; pg.on('pageerror', lambda e: err.append(str(e)))
    if relogio: await pg.clock.install()
    await pg.goto(base + '/loja/'); await pg.wait_for_timeout(3500)
    return pg, err
async def ir(pg, k, espera=1500):
    if k == 'equipe':      # a Equipe é uma aba dentro de "Minha loja"
        await pg.evaluate("document.querySelector('#admNav [data-ir=\"loja\"]').click()"); await pg.wait_for_timeout(500)
        await pg.evaluate("document.querySelector('#admSub [data-ir=\"equipe\"]').click()"); await pg.wait_for_timeout(espera); return
    await pg.evaluate("document.querySelector('#admNav [data-ir=\"%s\"]').click()" % k); await pg.wait_for_timeout(espera)
async def abre_oferta(pg, nome):
    achou = await pg.evaluate("""(function(n){var cs=Array.prototype.slice.call(document.querySelectorAll('.ofc'));var x=cs.filter(function(e){return e.querySelector('.ofloja').innerText.split(' · ')[0].trim()===n})[0];if(!x)return false;x.querySelector('.ofmain').click();return true})(%r)""" % nome)
    await pg.wait_for_timeout(2200)
    return achou and await pg.evaluate("""(function(){var q=function(i){return document.getElementById(i)},a=q('ofWa'),v=q('ofVant'),g=q('ofIr'),s=q('sheet');
      return {zap:a?a.innerText.trim():null,href:a?decodeURIComponent(a.href):null,vtag:v?v.tagName:null,vtxt:v?v.innerText.replace(/\\s+/g,' ').trim():null,vhref:v&&v.href?decodeURIComponent(v.href):null,
              ir:g?g.innerText.trim():null,irhref:g?g.href:null,res:!!q('ofRes'),barras:s.querySelectorAll('.ofacao').length,botoes:s.querySelectorAll('.ofacao > *').length,
              cabe:!a||a.scrollWidth<=a.clientWidth+1,largo:a?Math.round(a.getBoundingClientRect().width):0,folha:Math.round(s.getBoundingClientRect().width),fala:/reserv/i.test(s.innerText)}})()""")
async def fecha(pg):
    await pg.evaluate("document.getElementById('shX').click()"); await pg.wait_for_timeout(400)
async def sem_sair(pg):      # o toque conta, mas a página de fora (WhatsApp, mapa) não abre no teste
    await pg.evaluate("document.addEventListener('click',function(e){var a=e.target.closest&&e.target.closest('a[target=_blank]');if(a)e.preventDefault()},true)")
async def resultados(br, base):
    pg, err = await h.abre(br, base, '/entidade/', seed.ENT, 1300, 900, email='acisb@teste.com'); await pg.wait_for_timeout(1500)
    cartao = await pg.evaluate("Array.from(document.querySelectorAll('#liqCard .tile span')).map(function(x){return x.innerText.trim()})")
    await ir(pg, 'liquida', 3500)
    r = await pg.evaluate("""(function(){var q=function(s){return Array.from(document.querySelectorAll(s)).map(function(x){return x.innerText.replace(/\\s+/g,' ').trim()})},g=function(i){var e=document.getElementById(i);return e?e.innerText.replace(/\\s+/g,' ').trim():null};
      return {resumo:q('#lqResumo .tile span'),etapas:q('#lqFunil .lf > span'),notas:q('#lqFunil .lf small'),vant:g('lqVant'),vantRes:g('lqVantRes'),th:Array.from(document.querySelectorAll('#lqLojas th')).map(function(x){return x.textContent.trim()}),linha:q('#lqLojas tbody tr:first-child td').length,
              rodape:q('#lqLojas > p.muted').join(' '),res:!!document.getElementById('admRes'),ven:g('admVen'),venT:q('#admVen .tile span'),tudo:document.getElementById('lqRes').innerText}})()""")
    r['cartao'] = cartao
    return pg, err, r

async def main():
    # ---------- A: banco com o script 85 e sem nenhuma reserva (como o real) ----------
    D = 'tsra'; h.clone(D, BASE); seed.usuarios(D); seed.liquida(D, itaqui=False); sql85(D)
    h.sq(D, "delete from reservas")
    Ls = lojas_com_oferta(D); assert len(Ls) >= 5, Ls
    (L1, n1), (L2, n2), (L3, n3), (L4, n4), (L5, n5) = Ls[:5]
    o, e = h.sq(D, """update lojas set contato='55999718207' where id='%s'; insert into sessoes_loja(token_hash,loja) values (_hash('tokteste'),'%s');
      update lojas set contato='5534301234', vantagem='Parcelamento sem juros' where id='%s';
      update lojas set contato=null, endereco='Rua das Flores, 20 - Centro', vantagem='Embrulho para presente' where id='%s';
      update lojas set contato=null, endereco=null, lat=null, lng=null where id='%s';
      update lojas set contato='55999990123', vantagem=null where id='%s';""" % (L1, L1, L2, L3, L4, L5)); assert 'ERROR' not in e, e
    r = h.rpc(D, 'loja_func_salvar', {'p_token': 'tokteste', 'p_id': None, 'p_nome': 'Ana Teste', 'p_apelido': 'Ana'}, None, 'sao-borja'); assert not r['error'], r
    F = h.um(D, "select id from funcionarios where loja='%s' order by id desc limit 1" % L1)
    o, e = h.sq(D, "insert into sessoes_loja(token_hash,loja) values (_hash('tokfunc'),'%s'); insert into sessao_func(token_hash,funcionario) values (_hash('tokfunc'),%s)" % (L1, F)); assert 'ERROR' not in e, e
    B = 'http://127.0.0.1:%d' % P; s = h.servidor(h.SITE, P, D)
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--no-sandbox'])
        # 1. painel da loja: a vantagem fala em chamar, não em reservar
        pg, err = await loja(br, B, relogio=True); await ir(pg, 'vitrine')
        t = await pg.evaluate("document.getElementById('liqVant').innerText.replace(/\\s+/g,' ')")
        c('loja: título e convite da vantagem', t.startswith('Quem chama a loja pela vitrine ganha:') and 'ganham o selo "Chame e ganhe". É um motivo a mais para o cliente procurar a sua loja.' in t, t)
        await pg.evaluate("document.querySelector('#liqVant [data-vant=\"Brinde na retirada\"]').click()"); await pg.wait_for_timeout(1500)
        toast = await pg.evaluate("document.getElementById('toast').innerText")
        t = await pg.evaluate("document.getElementById('liqVant').innerText.replace(/\\s+/g,' ')")
        c('loja: escolhida, explica o selo novo', 'Suas ofertas mostram o selo "Chame e ganhe: brinde na retirada". A mensagem do cliente no WhatsApp já chega dizendo o que você prometeu.' in t, t)
        c('loja: aviso de gravado', toast == 'Pronto: suas ofertas mostram "Chame e ganhe: brinde na retirada".', toast)
        c('banco: vantagem gravada', h.um(D, "select vantagem from lojas where id='%s'" % L1) == 'Brinde na retirada')
        c('loja: sem caixa de reservas', await pg.evaluate("document.getElementById('resBox').innerHTML==='' && document.getElementById('resArq').innerHTML===''"))
        c('loja: painel inteiro sem a palavra reserva', not re.search('reserv', await pg.evaluate("document.getElementById('liqBox').innerText"), re.I), await pg.evaluate("document.getElementById('liqBox').innerText"))
        antes = await pg.evaluate("window.__rpcs.filter(function(x){return x==='loja_reservas'}).length")
        await pg.clock.run_for(190000); await pg.wait_for_timeout(600)
        depois = await pg.evaluate("window.__rpcs.filter(function(x){return x==='loja_reservas'}).length")
        c('loja: sem reserva em aberto, não fica consultando o banco', antes >= 1 and depois == antes, (antes, depois))
        await pg.evaluate("document.querySelector('#liqBox [data-livend]').click()"); await pg.wait_for_timeout(600)
        t = await pg.evaluate("document.getElementById('sheet').innerText")
        c('loja: "Vendi" sem lembrete de reserva', 'Registrar venda' in t and 'A quantidade da oferta baixa sozinha' in t and not re.search('reserv', t, re.I), t)
        await fecha(pg)
        await pg.evaluate("document.getElementById('liqNova').click()"); await pg.wait_for_timeout(900)
        t = await pg.evaluate("document.getElementById('sheet').innerHTML")
        c('loja: dica de tamanhos e cores sem reserva', 'o cliente vê na oferta os tamanhos e as cores que você tem' in t and 'ao reservar' not in t, re.findall(r'Tire da lista[^<]*', t))
        await fecha(pg)
        # equipe: só a coluna de ofertas
        await ir(pg, 'equipe', 1800)
        r = await pg.evaluate("({th:Array.from(document.querySelectorAll('#lEquipe th')).map(function(x){return x.textContent.trim()}),tds:document.querySelectorAll('#lEquipe tbody tr:first-child td').length,txt:document.getElementById('lEquipe').innerText.replace(/\\s+/g,' ')})")
        c('equipe: tabela só com Quem e Ofertas', r['th'] == ['Quem', 'Ofertas', ''] and r['tds'] == 3, r['th'])
        c('equipe: textos sem reserva', 'A equipe confirma carimbos, publica ofertas e registra vendas.' in r['txt'] and not re.search('reserv', r['txt'], re.I), r['txt'][-400:])
        c('loja: sem erros na tela', not err, err); await pg.context.close()
        # pessoa da equipe: números da semana
        pg, err = await loja(br, B, tok='tokfunc'); await pg.wait_for_timeout(800)
        t = await pg.evaluate("Array.from(document.querySelectorAll('#lMeus .tile span')).map(function(x){return x.innerText.trim()})")
        c('equipe: números da pessoa sem reserva', t == ['ofertas publicadas', 'com foto'], t)
        c('equipe: sem erros na tela', not err, err); await pg.context.close()
        # 2. vitrine: selo conforme o telefone da loja
        pg, err = await h.abre(br, B, '/liquida/', None, 390, 800); await pg.wait_for_timeout(2500); await sem_sair(pg)
        r = await pg.evaluate("(function(){var m={};Array.prototype.forEach.call(document.querySelectorAll('.ofc'),function(x){var n=x.querySelector('.ofloja').innerText.split(' · ')[0].trim(),v=x.querySelector('.ofvant');m[n]=v?v.innerText.replace(/\\s+/g,' ').trim():''});return m})()")
        c('vitrine: selo "Chame e ganhe" na loja com WhatsApp', r.get(n1) == 'Chame e ganhe: brinde na retirada', r)
        c('vitrine: selo "Ligue e ganhe" na loja com telefone fixo', r.get(n2) == 'Ligue e ganhe: parcelamento sem juros', r)
        c('vitrine: selo "Vantagem" na loja sem telefone', r.get(n3) == 'Vantagem: embrulho para presente', r)
        c('vitrine: loja sem vantagem fica sem selo', r.get(n5) == '' and r.get(n4) == '', r)
        c('vitrine: sem "Minhas reservas"', await pg.evaluate("document.getElementById('lres').hidden===true"))
        c('vitrine: página sem a palavra reserva', not re.search('reserv', await pg.evaluate("document.getElementById('app').innerText"), re.I))
        # 3. oferta de loja com WhatsApp e vantagem: um botão só, mensagem cita a vantagem
        w0 = conta(D, L1, 'whatsapp')
        o1 = await abre_oferta(pg, n1)
        c('oferta: um botão só, de ponta a ponta, sem Reservar', o1 and o1['zap'] == 'Chamar no WhatsApp' and not o1['res'] and o1['barras'] == 1 and o1['botoes'] == 1 and o1['cabe'] and o1['largo'] >= o1['folha'] - 60 and not o1['fala'], o1)
        c('oferta: mensagem com oferta, preço e vantagem', o1 and o1['href'].startswith('https://wa.me/5555999718207?text=Olá! Vi no Circuito do Comércio a oferta "') and o1['href'].endswith(', com brinde na retirada. Ainda tem?') and ' por R$' in o1['href'], o1 and o1['href'])
        c('oferta: caixa "Chame e ganhe" leva ao mesmo WhatsApp', o1 and o1['vtag'] == 'A' and o1['vhref'] == o1['href'] and o1['vtxt'] == 'Chame e ganhe: brinde na retirada Vale para quem chamar a loja por aqui. Toque para chamar no WhatsApp.', o1)
        await pg.screenshot(path=h.FOTOS + '/sr-oferta-whatsapp.png')
        await pg.click('#ofWa'); await pg.wait_for_timeout(500); await pg.evaluate("document.getElementById('ofVant').click()"); await pg.wait_for_timeout(900)
        c('oferta: botão e caixa contam como contato pelo WhatsApp', conta(D, L1, 'whatsapp') == w0 + 2, (w0, conta(D, L1, 'whatsapp')))
        await fecha(pg)
        # 4. loja com telefone fixo
        o2 = await abre_oferta(pg, n2)
        c('telefone fixo: botão liga e a caixa diz "Ligue e ganhe"', o2 and o2['zap'] == 'Ligar para a loja' and o2['href'] == 'tel:+555534301234' and o2['vtag'] == 'A' and o2['vhref'] == o2['href'] and o2['vtxt'] == 'Ligue e ganhe: parcelamento sem juros Vale para quem ligar para a loja por aqui. Toque para ligar.' and o2['botoes'] == 1 and not o2['res'] and not o2['fala'], o2)
        await fecha(pg)
        # 5. loja sem telefone: o botão leva ao caminho até a loja
        g0 = conta(D, L3, 'rota')
        o3 = await abre_oferta(pg, n3)
        c('sem telefone: botão "Como chegar à loja" e vantagem sem link', o3 and o3['zap'] is None and o3['ir'] == 'Como chegar à loja' and 'google.com/maps/dir' in o3['irhref'] and o3['vtag'] == 'DIV' and o3['vtxt'] == 'Vantagem: embrulho para presente Diga na loja que você viu esta oferta no Circuito do Comércio.' and o3['botoes'] == 1 and not o3['res'] and not o3['fala'], o3)
        await pg.screenshot(path=h.FOTOS + '/sr-oferta-sem-telefone.png')
        await pg.click('#ofIr'); await pg.wait_for_timeout(800)
        c('sem telefone: o toque conta como "Como chegar"', conta(D, L3, 'rota') == g0 + 1, (g0, conta(D, L3, 'rota')))
        await fecha(pg)
        # 6. loja sem telefone e sem endereço: sem barra, sem erro
        o4 = await abre_oferta(pg, n4)
        c('sem telefone e sem endereço: folha sem barra de ação', o4 and o4['zap'] is None and o4['ir'] is None and o4['barras'] == 0 and o4['vtag'] is None and not o4['res'], o4)
        await fecha(pg)
        # 7. loja com WhatsApp e sem vantagem: mensagem sem a vantagem
        o5 = await abre_oferta(pg, n5)
        c('sem vantagem: mensagem como antes e sem caixa', o5 and o5['zap'] == 'Chamar no WhatsApp' and o5['href'].endswith('. Ainda tem?') and ', com ' not in o5['href'] and o5['vtag'] is None and o5['botoes'] == 1, o5)
        c('vitrine: sem erros na tela', not err, err); await pg.context.close()
        # 8. entidade: Resultados e Início sem os quadros de reserva
        pg, err, r = await resultados(br, B)
        c('entidade: cartão do Início sem reservas', r['cartao'] and not any('reserva' in x for x in r['cartao']) and 'movimentado' in r['cartao'], r['cartao'])
        c('entidade: resumo sem reservas', r['resumo'] == ['lojas com ofertas', 'ofertas na vitrine', 'visualizações', 'contatos com as lojas', 'movimentado'], r['resumo'])
        c('entidade: três etapas, sem Reservas', r['etapas'] == ['Visualizações de ofertas', 'Contatos com as lojas', 'Vendas registradas'], r['etapas'])
        c('entidade: vantagens contadas nos contatos', r['vant'] == '3 lojas oferecem vantagem a quem chama pela vitrine.' and r['vantRes'] is None and r['vant'] in r['notas'][1], (r['vant'], r['notas']))
        c('entidade: vendas só do botão "Vendi"', re.fullmatch(r'\d+ informadas pelas lojas no botão "Vendi" · R\$ [\d.,]+\.', r['notas'][2].replace('\xa0', ' ')) is not None, r['notas'][2])
        c('entidade: tabela por loja sem Reservas e Retiradas', r['th'] == ['Loja', 'Ofertas', 'Visualizações', 'WhatsApp', 'Como chegar', 'Movimentado'] and r['linha'] == 6, r['th'])
        c('entidade: rodapé da tabela', 'Movimentado: vendas informadas pela loja no botão "Vendi". São valores declarados pelas lojas' in r['rodape'], r['rodape'])
        c('entidade: sem o quadro Reservas', not r['res'])
        c('entidade: movimento só de vendas informadas', r['ven'] and 'Vendas que as lojas informaram no botão "Vendi".' in r['ven'] and not any('reserva' in x for x in r['venT']) and r['venT'][0] == 'movimentado no total' and len(r['venT']) == 4, (r['ven'], r['venT']))
        c('entidade: tela inteira sem a palavra reserva', not re.search('reserv', r['tudo'], re.I), re.findall(r'.{40}reserv.{40}', r['tudo'], re.I))
        async with pg.expect_download() as dl: await pg.click('#lqCsv')
        d = await dl.value; cab = open(await d.path(), encoding='utf-8-sig', newline='').read().split('\r\n')
        c('entidade: CSV por loja sem colunas de reserva', cab[0] == '"Loja";"Ofertas na vitrine";"Visualizações";"WhatsApp";"Como chegar";"Vendas informadas";"Unidades";"Vendas informadas (R$)";"Movimentado (R$)"' and all(x.count(';') == 8 for x in cab if x), cab[:2])
        c('entidade: sem erros na tela', not err, err); await pg.context.close()
        s.shutdown()

        # ---------- B: banco com reservas antigas (como a homologação) ----------
        D = 'tsrb'; h.clone(D, BASE); seed.usuarios(D); seed.liquida(D, itaqui=False); sql85(D)
        L = h.um(D, "select loja from reservas where situacao='pedida' and expira_em > now() limit 1"); nL = h.um(D, "select nome from lojas where id='%s'" % L)
        o, e = h.sq(D, "update lojas set contato='55999718207', vantagem='Brinde na retirada' where id='%s'; insert into sessoes_loja(token_hash,loja) values (_hash('tokteste'),'%s')" % (L, L)); assert 'ERROR' not in e, e
        r = h.rpc(D, 'loja_func_salvar', {'p_token': 'tokteste', 'p_id': None, 'p_nome': 'Ana Teste', 'p_apelido': 'Ana'}, None, 'sao-borja'); assert not r['error'], r
        chave = h.um(D, "select chave from reservas where loja='%s' and situacao='pedida' and expira_em > now() limit 1" % L); rid = h.um(D, "select id from reservas where chave='%s'" % chave)
        B = 'http://127.0.0.1:%d' % (P + 1); s = h.servidor(h.SITE, P + 1, D)
        pg, err = await loja(br, B, relogio=True); await ir(pg, 'vitrine')
        r = await pg.evaluate("({caixa:document.getElementById('resBox').innerText.replace(/\\s+/g,' '),arq:Array.from(document.querySelectorAll('#resArq summary')).map(function(x){return x.innerText.trim()}),dentro:document.querySelectorAll('#resBox details').length})")
        c('reserva antiga: a caixa aparece e avisa que a vitrine não reserva mais', r['caixa'].startswith('Reservas de clientes') and 'A vitrine não faz mais reservas: estas chegaram antes.' in r['caixa'] and r['dentro'] == 0, r)
        c('reserva antiga: encerradas ficam abaixo das ofertas', any(x.startswith('Reservas antigas canceladas ou não retiradas (') for x in r['arq']), r['arq'])
        antes = await pg.evaluate("window.__rpcs.filter(function(x){return x==='loja_reservas'}).length")
        await pg.clock.run_for(190000); await pg.wait_for_timeout(900)
        depois = await pg.evaluate("window.__rpcs.filter(function(x){return x==='loja_reservas'}).length")
        c('reserva antiga em aberto: o painel continua conferindo', depois >= antes + 2, (antes, depois))
        await pg.evaluate("document.querySelector('#liqBox [data-livend]').click()"); await pg.wait_for_timeout(600)
        c('reserva antiga em aberto: "Vendi" lembra de não registrar de novo', 'Reserva marcada como retirada já entra na soma' in await pg.evaluate("document.getElementById('sheet').innerText"))
        await fecha(pg)
        await pg.evaluate("document.querySelector('#resBox [data-res=\"confirmar\"][data-id=\"%s\"]').click()" % rid); await pg.wait_for_timeout(1800)
        await pg.evaluate("document.querySelector('#resBox [data-res=\"retirada\"][data-id=\"%s\"]').click()" % rid); await pg.wait_for_timeout(1800)
        c('reserva antiga: a loja ainda confirma e registra a retirada', h.um(D, "select situacao from reservas where id=%s" % rid) == 'retirada')
        r = await pg.evaluate("({caixa:document.getElementById('resBox').innerHTML,arq:Array.from(document.querySelectorAll('#resArq summary')).map(function(x){return x.innerText.trim()})})")
        c('reserva antiga: encerrada a última, a caixa some e a comprada vai para o arquivo', r['caixa'] == '' and any(x.startswith('Reservas antigas compradas (') for x in r['arq']), r)
        antes = await pg.evaluate("window.__rpcs.filter(function(x){return x==='loja_reservas'}).length")
        await pg.clock.run_for(190000); await pg.wait_for_timeout(600)
        depois = await pg.evaluate("window.__rpcs.filter(function(x){return x==='loja_reservas'}).length")
        c('reserva antiga: sem nenhuma em aberto, para de conferir', depois == antes, (antes, depois))
        await ir(pg, 'equipe', 1800)
        th = await pg.evaluate("Array.from(document.querySelectorAll('#lEquipe th')).map(function(x){return x.textContent.trim()})")
        c('equipe: com reserva antiga, as colunas continuam', th == ['Quem', 'Ofertas', 'Reservas atendidas', 'Resposta', 'Retiradas', 'Valor', 'Conversão', ''], th)
        c('loja com reserva antiga: sem erros na tela', not err, err); await pg.context.close()
        # cliente que tinha reserva guardada no celular ainda vê e cancela
        ch2 = h.um(D, "select chave from reservas where situacao='confirmada' and expira_em > now() limit 1")
        ctx = await br.new_context(viewport={'width': 390, 'height': 800}); await h.rotas(ctx, B)
        await ctx.add_init_script("try{localStorage.setItem('cc-reservas',JSON.stringify(['%s']))}catch(e){}" % ch2)
        pg = await ctx.new_page(); err = []; pg.on('pageerror', lambda e: err.append(str(e)))
        await pg.goto(B + '/liquida/'); await pg.wait_for_timeout(3000)
        c('cliente com reserva antiga: botão "Minhas reservas" aparece', await pg.evaluate("document.getElementById('lres').hidden===false"))
        await pg.click('#lres'); await pg.wait_for_timeout(1500)
        t = await pg.evaluate("document.getElementById('sheet').innerText.replace(/\\s+/g,' ')")
        c('cliente com reserva antiga: vê a reserva e pode cancelar', 'Minhas reservas' in t and 'Confirmada' in t and 'Cancelar reserva' in t, t[:300])
        await pg.evaluate("document.querySelector('#sheet [data-rescan]').click()"); await pg.wait_for_timeout(300); await pg.evaluate("document.querySelector('#sheet [data-rescan]').click()"); await pg.wait_for_timeout(1800)
        c('cliente com reserva antiga: cancelamento gravado', h.um(D, "select situacao from reservas where chave='%s'" % ch2) == 'cancelada')
        await fecha(pg)
        o1 = await abre_oferta(pg, nL)
        c('cliente com reserva antiga: a oferta também não reserva', o1 and o1['zap'] == 'Chamar no WhatsApp' and not o1['res'] and o1['botoes'] == 1, o1)
        c('cliente com reserva antiga: sem erros na tela', not err, err); await ctx.close()
        pg, err, r = await resultados(br, B)
        c('entidade com reservas antigas: resumo e etapas completos', 'reservas' in r['resumo'] and r['etapas'] == ['Visualizações de ofertas', 'Contatos com as lojas', 'Reservas', 'Vendas registradas'] and 'reservas' in r['cartao'], (r['resumo'], r['etapas'], r['cartao']))
        c('entidade com reservas antigas: tabela, quadro e movimento', r['th'] == ['Loja', 'Ofertas', 'Visualizações', 'WhatsApp', 'Como chegar', 'Reservas', 'Retiradas', 'Movimentado'] and r['res'] and 'com as reservas retiradas' in r['ven'] and 'em reservas retiradas' in r['venT'] and 'mais reservas retiradas' in r['rodape'], r)
        c('entidade com reservas antigas: frases das vantagens', r['vant'] == '1 loja oferece vantagem a quem chama pela vitrine.' and r['vant'] in r['notas'][1] and 'reservas retiradas' in r['notas'][3], (r['vant'], r['vantRes'], r['notas']))
        c('entidade com reservas antigas: sem erros na tela', not err, err); await pg.context.close()
        s.shutdown()

        # ---------- C: banco sem o script 85 e sem reservas: nada de vantagem, mesma tela ----------
        D = 'tsrc'; h.clone(D, BASE); seed.usuarios(D); seed.liquida(D, itaqui=False); h.sq(D, "delete from reservas")
        L, nL = lojas_com_oferta(D)[0]
        o, e = h.sq(D, "update lojas set contato='55999718207' where id='%s'; insert into sessoes_loja(token_hash,loja) values (_hash('tokteste'),'%s')" % (L, L)); assert 'ERROR' not in e, e
        B = 'http://127.0.0.1:%d' % (P + 2); s = h.servidor(h.SITE, P + 2, D)
        pg, err = await loja(br, B); await ir(pg, 'vitrine')
        c('sem o script 85: painel da loja sem a linha da vantagem e sem erro', await pg.evaluate("!document.getElementById('liqVant') && !!document.getElementById('liqEnt') && document.getElementById('resBox').innerHTML===''") and not err, err); await pg.context.close()
        pg, err = await h.abre(br, B, '/liquida/', None, 390, 800); await pg.wait_for_timeout(2500)
        c('sem o script 85: vitrine sem selo', await pg.evaluate("document.querySelectorAll('.ofc').length>0 && !document.querySelector('.ofvant')"))
        o1 = await abre_oferta(pg, nL)
        c('sem o script 85: oferta com um botão e mensagem simples', o1 and o1['zap'] == 'Chamar no WhatsApp' and o1['botoes'] == 1 and not o1['res'] and o1['vtag'] is None and o1['href'].endswith('. Ainda tem?') and ', com ' not in o1['href'], o1)
        c('sem o script 85: vitrine sem erros', not err, err); await pg.context.close()
        pg, err, r = await resultados(br, B)
        c('sem o script 85: Resultados sem a frase da vantagem e sem reservas', r['vant'] is None and r['etapas'] == ['Visualizações de ofertas', 'Contatos com as lojas', 'Vendas registradas'] and not r['res'] and not err, (r['vant'], r['etapas'], err))
        await pg.context.close(); s.shutdown(); await br.close()

    # ---------- arquivos do site ----------
    js = h.ler('site/app.js'); sobre = h.ler('site/sobre/index.html'); css = h.ler('site/style.css')
    for termo in ('ofRes', 'abrirReserva', 'liquida_reservar', 'Reserve e ganhe', 'Reserve ou fale', 'ao reservar', 'Toque para reservar', '>Reservar<', "'Reservar'"):
        c('código: sem "%s"' % termo, termo not in js, termo)
    c('código: legenda do Instagram só com o contato', 'Fale com a loja pelo link na bio.' in js)
    c('página Sobre: fala só do WhatsApp', 'fala com a loja pelo WhatsApp e compra direto na loja.' in sobre and 'reserva' not in sobre.lower())
    c('estilo: barra de ação de um botão', '.ofacao.so' not in css and 'grid-template-columns:1fr;gap:10px' in css and '.rescod' not in css)
    print('vitrine sem reserva:', ok, 'ok,', bad, 'com problema')
asyncio.run(main())
