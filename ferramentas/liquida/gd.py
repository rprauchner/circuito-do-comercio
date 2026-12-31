# Guardar oferta para a campanha e contagem por dia (script 87).
#   banco: a oferta guardada fica fora da vitrine até o dia, acompanha a mudança de data, erros claros, quem pode chamar,
#          contagem por dia somando igual ao total, resumo por período, cada cidade só com o seu;
#   site:  painel da loja (formulário, planilha, lista), painel da organização (Início, Resultados, Gestão, cadastro assistido),
#          vitrine pública, e o site novo em banco SEM o script 87 funcionando como antes.
# Uso: python3 gd.py            (banco parecido com o real, com os scripts 85 e 86)
#      SEM8586=1 python3 gd.py  (sem o 85 e o 86: o 87 não depende deles)
import sys, asyncio, subprocess, os, re, json, datetime
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import h, seed
from playwright.async_api import async_playwright
S85 = '85-vantagem-da-vitrine.sql'; S86 = '86-trocar-logo-da-loja.sql'
BASE = os.environ.get('BASE', 'tprod'); SEM = bool(os.environ.get('SEM8586')); P = 8893; ok = 0; bad = 0
def c(n, cond, x=''):
    global ok, bad
    if cond: ok += 1
    else: bad += 1; print('FALHOU', n, str(x)[:700])
def roda(D, arq, crlf=False):
    s = h.ler('banco/' + arq)
    if crlf: s = s.replace('\r\n', '\n').replace('\n', '\r\n')
    r = subprocess.run(['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-qAt', D], input=s, capture_output=True, text=True)
    assert 'Pronto' in r.stdout, (arq, r.stderr[-600:])
def limpa(t): return re.sub(r'\s+', ' ', (t or '').replace('\u00a0', ' ')).strip()
def dm(iso): return iso[8:10] + '/' + iso[5:7]
def brl(v):      # como o painel escreve valores: sem os centavos quando são zero
    s = ('%.2f' % float(v)).replace('.', ','); i, d = s.split(','); i = re.sub(r'(?<=\d)(?=(\d{3})+$)', '.', i); return 'R$ ' + i + ('' if d == '00' else ',' + d)
def mil(n): return re.sub(r'(?<=\d)(?=(\d{3})+$)', '.', str(int(n)))
VAZ = {'p_segmento': None, 'p_busca': None, 'p_ordem': None, 'p_pagina': 1, 'p_token': None, 'p_loja': None, 'p_entrega': None}
def vitrine(D, cid='sao-borja'):
    r = h.rpc(D, 'liquida_vitrine', VAZ, None, cid); assert not r['error'], r; return r['data']
def na_vitrine(D, oid): return any(o['id'] == oid for o in vitrine(D)['ofertas'])
def oferta(tok, produto, antes=100, preco=70, oid=None, guardar=None, valida=None, rel=None, extra=None):
    a = {'p_token': tok, 'p_id': oid, 'p_produto': produto, 'p_segmento': 'Brinquedos', 'p_preco_antes': antes, 'p_preco': preco, 'p_pagamento': None, 'p_quantidade': None,
         'p_destaque': False, 'p_relampago_inicio': rel[0] if rel else None, 'p_relampago_fim': rel[1] if rel else None, 'p_fotos': [], 'p_tipo': 'oferta', 'p_valida_ate': valida, 'p_pix_desconto': None}
    if guardar is not None: a['p_guardar'] = guardar
    if extra: a.update(extra)
    return a
def monta(D, d1="_hoje_br() + 10", d2="_hoje_br() + 15", com87=True, itaqui=True):
    h.clone(D, BASE); seed.usuarios(D); seed.liquida(D, itaqui=itaqui, d1=d1, d2=d2)
    if not SEM: roda(D, S85); roda(D, S86)
    if com87: roda(D, '87-guardar-para-a-campanha.sql')
    ls = h.um(D, "select string_agg(id::text, ',' order by nome) from lojas where cidade='sao-borja' and situacao='ativa'").split(',')
    h.sq(D, "insert into sessoes_loja(token_hash,loja) values (_hash('tok1'),'%s'),(_hash('tok2'),'%s')" % (ls[0], ls[1]))
    return ls

def banco():
    D = 'tgd'; ls = monta(D); L1, L2 = ls[0], ls[1]; ADM, ENT, ITA = seed.ADM, seed.ENT, seed.ITA
    hoje = h.um(D, "select _hoje_br()"); d1 = h.um(D, "select _hoje_br() + 10"); d2 = h.um(D, "select _hoje_br() + 15")
    tot0 = {t: int(h.um(D, "select coalesce(sum(n),0) from oferta_contagem where tipo='%s'" % t)) for t in ('ver', 'whatsapp', 'rota')}
    v0 = vitrine(D); n0 = v0['total']
    c('antes de guardar: nada tem data marcada', h.um(D, "select count(*) from ofertas where inicio is not null") == '0')
    c('contagem antiga fica sem dia', h.um(D, "select count(*) from oferta_contagem_dia") == '0' and tot0['ver'] == 1044, tot0)
    # ---------- o que o painel da loja pergunta ----------
    g = h.rpc(D, 'loja_guardadas', {'p_token': 'tok1'}, None, 'sao-borja')
    c('loja: dia da campanha e nada guardado', not g['error'] and g['data'] == {'inicio': d1, 'campanha': 'Liquida São Borja 2027', 'ofertas': {}}, g)
    c('loja: sem acesso, não responde', bool(h.rpc(D, 'loja_guardadas', {'p_token': 'inventado'}, None, 'sao-borja')['error']))
    # ---------- guardar ----------
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok1', 'Patinete guardado', guardar=True), None, 'sao-borja'); A = r['data']
    c('guardar: salva e devolve o número', not r['error'] and isinstance(A, int), r)
    c('guardar: aprovada, com o primeiro dia da campanha', h.um(D, "select situacao||'|'||inicio from ofertas where id=%s" % A) == 'aprovada|' + d1)
    def hist(oid): return h.um(D, "select coalesce(string_agg(quem || ':' || acao || ':' || coalesce(antes::text, '-') || '>' || coalesce(depois ->> 'inicio', '-'), ' ; ' order by id), '') from oferta_historico where oferta = %s and (acao = 'criou' or antes ? 'inicio')" % oid)
    hA = hist(A); c('histórico: criou e, em seguida, guardou (pela loja)', hA.startswith('loja:criou:->-') and hA.endswith(' ; loja:alterou:{"inicio": null}>' + d1), hA)
    c('guardada: fora da vitrine', not na_vitrine(D, A) and vitrine(D)['total'] == n0)
    r = h.rpc(D, 'liquida_oferta', {'p_id': A, 'p_token': None}, None, 'sao-borja'); c('guardada: o link direto não abre', r['error'] and 'Oferta não encontrada' in r['error']['message'], r)
    r = h.rpc(D, 'liquida_favoritas', {'p_ids': [A], 'p_token': None}, None, 'sao-borja'); c('guardada: não entra nas favoritas', not r['error'] and not any(x.get('id') == A for x in (r['data'] if isinstance(r['data'], list) else (r['data'] or {}).get('ofertas', []))), r)
    lj = [x for x in h.rpc(D, 'liquida_lojas', {'p_token': None}, None, 'sao-borja')['data']['lojas'] if x['id'] == L1]
    c('guardada: não conta nas ofertas da loja no mapa', lj and lj[0]['ofertas'] == 2, lj)
    r = h.rpc(D, 'liquida_reservar', {'p_oferta': A, 'p_nome': 'Fulano de Tal', 'p_whatsapp': '55999990000', 'p_quantidade': 1, 'p_obs': None, 'p_token': None}, None, 'sao-borja'); c('guardada: não dá para reservar por fora', bool(r['error']), r)
    mine = h.rpc(D, 'loja_liquida', {'p_token': 'tok1'}, None, 'sao-borja')['data']['ofertas']
    c('guardada: a loja vê a oferta no painel dela', any(o['id'] == A and o['situacao'] == 'aprovada' for o in mine))
    g = h.rpc(D, 'loja_guardadas', {'p_token': 'tok1'}, None, 'sao-borja')['data']; c('loja: a guardada aparece com o dia', g['ofertas'] == {str(A): d1}, g)
    c('loja: a outra loja não vê a guardada da primeira', h.rpc(D, 'loja_guardadas', {'p_token': 'tok2'}, None, 'sao-borja')['data']['ofertas'] == {})
    # ---------- organização ----------
    for quem, uid in (('plataforma', ADM), ('entidade', ENT)):
        r = h.rpc(D, 'adm_liquida_guardadas', {}, uid, 'sao-borja')
        c('organização (%s): 1 guardada, da loja certa' % quem, not r['error'] and r['data'] == {'inicio': d1, 'total': 1, 'ofertas': {str(A): d1}, 'por_loja': {L1: 1}}, r)
    c('organização: visitante não consulta', bool(h.rpc(D, 'adm_liquida_guardadas', {}, None, 'sao-borja')['error']) and bool(h.rpc(D, 'adm_liquida_periodos', {}, None, 'sao-borja')['error']))
    r = h.rpc(D, 'adm_liquida_guardadas', {}, ITA, 'itaqui'); c('organização de outra cidade: nada de São Borja', not r['error'] and r['data']['total'] == 0 and r['data']['ofertas'] == {} and r['data']['por_loja'] == {}, r)
    r = h.rpc(D, 'adm_liquida_guardadas', {}, ITA, 'sao-borja'); c('organização de outra cidade não consulta São Borja', bool(r['error']) or r['data']['total'] == 0, r)
    t = h.rpc(D, 'adm_liquida', {}, ENT, 'sao-borja')['data']['totais']; c('adm_liquida não mudou: conta a guardada como aprovada (o site desconta)', t['aprovadas'] == 10, t)
    # ---------- erros ----------
    n = h.um(D, "select count(*) from ofertas")
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok1', 'Vence antes', guardar=True, valida=h.um(D, "select _hoje_br() + 3")), None, 'sao-borja')
    c('erro: validade antes do começo', r['error'] and 'A validade termina antes do início da campanha (%s)' % dm(d1) in r['error']['message'], r)
    r1 = h.um(D, "select to_char(now() + interval '1 day', 'YYYY-MM-DD\"T\"HH24:MI:SSOF')"); r2 = h.um(D, "select to_char(now() + interval '1 day 3 hours', 'YYYY-MM-DD\"T\"HH24:MI:SSOF')")
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok1', 'Relampago guardado', guardar=True, rel=(r1, r2)), None, 'sao-borja')
    c('erro: oferta-relâmpago não é guardada', r['error'] and 'Oferta-relâmpago já tem hora para começar' in r['error']['message'], r)
    c('erro: nada ficou salvo pela metade', h.um(D, "select count(*) from ofertas") == n)
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('inventado', 'Sem acesso', guardar=True), None, 'sao-borja'); c('erro: sem acesso não salva', bool(r['error']) and h.um(D, "select count(*) from ofertas") == n, r)
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok1', 'Relampago normal', guardar=False, rel=(r1, r2)), None, 'sao-borja')
    c('relâmpago sem guardar continua valendo', not r['error'] and h.um(D, "select inicio is null from ofertas where id=%s" % r['data']) == 't', r)
    h.sq(D, "delete from ofertas where id=%s" % r['data'])
    # ---------- soltar, guardar de novo, site antigo ----------
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok1', 'Patinete guardado', oid=A, guardar=False), None, 'sao-borja')
    c('soltar: a oferta entra na vitrine', not r['error'] and h.um(D, "select inicio is null from ofertas where id=%s" % A) == 't' and na_vitrine(D, A), r)
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok1', 'Patinete guardado', oid=A, guardar=True), None, 'sao-borja')
    c('guardar de novo: sai da vitrine', not r['error'] and h.um(D, "select inicio from ofertas where id=%s" % A) == d1 and not na_vitrine(D, A), r)
    hA = hist(A).split(' ; '); c('histórico: soltou e guardou de novo', hA[-2:] == ['loja:alterou:{"inicio": "%s"}>-' % d1, 'loja:alterou:{"inicio": null}>' + d1] and len(hA) == 4, hA)
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok1', 'Patinete guardado', oid=A, guardar=True), None, 'sao-borja'); c('histórico: salvar sem mudar a opção não cria registro', not r['error'] and len(hist(A).split(' ; ')) == 4, hist(A))
    r = h.rpc(D, 'loja_oferta_salvar', oferta('tok1', 'Patinete guardado azul', oid=A), None, 'sao-borja')
    c('site antigo (função de sempre): edita e a oferta continua guardada', not r['error'] and h.um(D, "select produto||'|'||inicio from ofertas where id=%s" % A) == 'Patinete guardado azul|' + d1, r)
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok1', 'Sem dizer', antes=50, preco=40), None, 'sao-borja'); S = r['data']
    c('sem dizer se guarda: publica normalmente', not r['error'] and h.um(D, "select inicio is null from ofertas where id=%s" % S) == 't' and na_vitrine(D, S), r)
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok2', 'De outra loja', oid=A, guardar=False), None, 'sao-borja')
    c('uma loja não solta a oferta de outra', bool(r['error']) and h.um(D, "select inicio from ofertas where id=%s" % A) == d1, r)
    # ---------- oferta que passa pela conferência (desconto acima de 80%) ----------
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok2', 'Desconto enorme', antes=500, preco=50, guardar=True), None, 'sao-borja'); Pn = r['data']
    c('guardada e em conferência: pendente com o dia', not r['error'] and h.um(D, "select situacao||'|'||inicio from ofertas where id=%s" % Pn) == 'pendente|' + d1, r)
    c('organização: pendente não conta como guardada', h.rpc(D, 'adm_liquida_guardadas', {}, ENT, 'sao-borja')['data']['total'] == 1)
    r = h.rpc(D, 'adm_oferta_situacao', {'p_id': Pn, 'p_situacao': 'aprovada', 'p_motivo': None}, ENT, 'sao-borja')
    gg = h.rpc(D, 'adm_liquida_guardadas', {}, ENT, 'sao-borja')['data']
    c('aprovada pela organização: continua guardada e fora da vitrine', not r['error'] and gg['total'] == 2 and gg['por_loja'] == {L1: 1, L2: 1} and not na_vitrine(D, Pn), (r, gg))
    # ---------- cadastro assistido ----------
    r = h.rpc(D, 'adm_oferta_salvar_campanha', oferta(None, 'Cadastro assistido', antes=80, preco=60, guardar=True, extra={'p_loja': L2}), None, 'sao-borja')
    c('cadastro assistido: visitante não usa', bool(r['error']), r)
    a = oferta(None, 'Cadastro assistido', antes=80, preco=60, guardar=True, extra={'p_loja': L2}); a.pop('p_token')
    r = h.rpc(D, 'adm_oferta_salvar_campanha', a, ENT, 'sao-borja'); As = r['data']
    c('cadastro assistido: a organização guarda em nome da loja', not r['error'] and h.um(D, "select loja||'|'||inicio from ofertas where id=%s" % As) == L2 + '|' + d1 and not na_vitrine(D, As), r)
    c('histórico: no cadastro assistido, fica o nome de quem guardou', hist(As).endswith(' ; organização (acisb@teste.com):alterou:{"inicio": null}>' + d1), hist(As))
    r = h.rpc(D, 'adm_oferta_salvar_campanha', a, ITA, 'itaqui'); c('cadastro assistido: organização de outra cidade não usa', bool(r['error']), r)
    # ---------- a data da campanha muda ----------
    novo = h.um(D, "select _hoje_br() + 5"); fim = h.um(D, "select _hoje_br() + 9")
    r = h.rpc(D, 'adm_liquida_salvar', {'p_nome': 'Liquida São Borja 2027', 'p_d1': novo, 'p_d2': fim, 'p_publica': True, 'p_todas': True, 'p_min': 5}, ENT, 'sao-borja')
    c('data muda: as guardadas acompanham', not r['error'] and h.um(D, "select string_agg(distinct inicio::text, ',') from ofertas where inicio is not null") == novo, r)
    c('histórico: a mudança de data fica registrada em cada guardada, pelo sistema', all(hist(x).endswith(' ; sistema:alterou:{"inicio": "%s"}>%s' % (d1, novo)) for x in (A, Pn, As)) and h.um(D, "select count(*) from oferta_historico where quem = 'sistema' and antes ? 'inicio'") == '3', hist(A))
    c('data muda: a loja vê o dia novo', h.rpc(D, 'loja_guardadas', {'p_token': 'tok1'}, None, 'sao-borja')['data'] == {'inicio': novo, 'campanha': 'Liquida São Borja 2027', 'ofertas': {str(A): novo}})
    r = h.rpc(D, 'adm_liquida_salvar', {'p_nome': 'Liquida São Borja 2027', 'p_d1': novo, 'p_d2': fim, 'p_publica': False, 'p_todas': True, 'p_min': 4}, ENT, 'sao-borja')
    c('outros ajustes (sem mexer na data) não mexem nas guardadas', not r['error'] and h.um(D, "select count(*) from ofertas where inicio = '%s'" % novo) == '3' and h.um(D, "select count(*) from oferta_historico where quem = 'sistema' and antes ? 'inicio'") == '3', r)
    h.rpc(D, 'adm_liquida_salvar', {'p_nome': 'Liquida São Borja 2027', 'p_d1': novo, 'p_d2': fim, 'p_publica': True, 'p_todas': True, 'p_min': 5}, ENT, 'sao-borja')
    # ---------- o dia chega (sem ninguém mexer) ----------
    h.sq(D, "alter table liquida disable trigger user; update liquida set d1 = _hoje_br(), d2 = _hoje_br() + 5 where cidade='sao-borja'; alter table liquida enable trigger user; update ofertas set inicio = _hoje_br() where inicio is not null;")
    c('o dia chega: as três entram na vitrine sozinhas', na_vitrine(D, A) and na_vitrine(D, Pn) and na_vitrine(D, As) and vitrine(D)['total'] == n0 + 4, vitrine(D)['total'])
    g = h.rpc(D, 'loja_guardadas', {'p_token': 'tok1'}, None, 'sao-borja')['data']; c('o dia chega: para a loja, nada mais guardado e sem opção de guardar', g['inicio'] is None and g['ofertas'] == {}, g)
    gg = h.rpc(D, 'adm_liquida_guardadas', {}, ENT, 'sao-borja')['data']; c('o dia chega: organização sem guardadas', gg == {'inicio': None, 'total': 0, 'ofertas': {}, 'por_loja': {}}, gg)
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok1', 'Tarde demais', guardar=True), None, 'sao-borja')
    c('campanha começada: não dá mais para guardar', r['error'] and 'Não há campanha por começar' in r['error']['message'], r)
    r = h.rpc(D, 'liquida_oferta', {'p_id': A, 'p_token': None}, None, 'sao-borja'); c('o dia chega: o link direto abre', not r['error'] and r['data']['produto'] == 'Patinete guardado azul', r)
    nh = h.um(D, "select count(*) from oferta_historico where oferta = %s" % A)
    h.sq(D, "update liquida set d1 = _hoje_br() + 30, d2 = _hoje_br() + 35 where cidade='sao-borja'")      # uma próxima campanha: a oferta que já apareceu não volta a ficar guardada sozinha
    r = h.rpc(D, 'loja_oferta_salvar_campanha', oferta('tok1', 'Patinete guardado azul', oid=A, guardar=False), None, 'sao-borja')
    c('oferta cujo dia já chegou: salvar sem guardar não mexe nem cria registro', not r['error'] and h.um(D, "select inicio from ofertas where id=%s" % A) == hoje and h.um(D, "select count(*) from oferta_historico where oferta = %s" % A) == nh and na_vitrine(D, A), r)
    h.sq(D, "alter table liquida disable trigger user; update liquida set d1 = _hoje_br(), d2 = _hoje_br() + 5 where cidade='sao-borja'; alter table liquida enable trigger user;")
    # ---------- contagem por dia ----------
    for tipo, vezes in (('ver', 3), ('whatsapp', 2), ('rota', 1)):
        for _ in range(vezes): h.rpc(D, 'liquida_evento', {'p_id': A, 'p_tipo': tipo}, None, 'sao-borja')
    h.rpc(D, 'liquida_evento', {'p_id': 1, 'p_tipo': 'ver'}, None, 'sao-borja'); h.rpc(D, 'liquida_evento', {'p_id': 1, 'p_tipo': 'ver'}, ENT, 'sao-borja')      # a prévia da organização não conta
    dd = h.um(D, "select string_agg(oferta||':'||tipo||':'||dia||':'||n, ',' order by oferta, tipo) from oferta_contagem_dia")
    c('por dia: cada toque entra no dia de hoje', dd == '1:ver:%s:1,%d:rota:%s:1,%d:ver:%s:3,%d:whatsapp:%s:2' % (hoje, A, hoje, A, hoje, A, hoje), dd)
    tot = {t: int(h.um(D, "select coalesce(sum(n),0) from oferta_contagem where tipo='%s'" % t)) for t in ('ver', 'whatsapp', 'rota')}
    c('por dia: o total de sempre continua somando', tot == {'ver': tot0['ver'] + 4, 'whatsapp': tot0['whatsapp'] + 2, 'rota': tot0['rota'] + 1}, tot)
    # ---------- resumo por período ----------
    V = [(x.split('|')[0], float(x.split('|')[1]), int(x.split('|')[2])) for x in h.um(D, "select string_agg((v.criado_em at time zone 'America/Sao_Paulo')::date||'|'||(v.preco*v.quantidade)||'|'||v.quantidade, ';') from oferta_vendas v join lojas l on l.id=v.loja and l.cidade='sao-borja'").split(';')]
    def vend(de, ate): xs = [v for v in V if (de is None or v[0] >= de) and (ate is None or v[0] <= ate)]; return len(xs), round(sum(v[1] for v in xs), 2), sum(v[2] for v in xs)
    def confere(nome, P, antes, camp, depois):
        for k, esp in (('antes', antes), ('campanha', camp), ('depois', depois)):
            x = P[k]; got = (x['ver'], x['whatsapp'], x['rota'], x['registros'], round(float(x['valor']), 2), x['unidades'])
            c('%s: %s' % (nome, k), got == esp, (got, esp))
        for t in ('ver', 'whatsapp', 'rota'): c('%s: %s soma igual ao total' % (nome, t), P['antes'][t] + P['campanha'][t] + P['depois'][t] == tot[t], (t, P['antes'][t], P['campanha'][t], P['depois'][t], tot[t]))
        c('%s: vendas somam igual ao total' % nome, P['antes']['registros'] + P['campanha']['registros'] + P['depois']['registros'] == len(V) and abs(float(P['antes']['valor']) + float(P['campanha']['valor']) + float(P['depois']['valor']) - sum(v[1] for v in V)) < 0.005)
    def dia(n): return h.um(D, "select _hoje_br() + (%d)" % n)
    def datas(a, b): h.sq(D, "update liquida set d1 = _hoje_br() + (%d), d2 = _hoje_br() + (%d) where cidade='sao-borja'" % (a, b))
    # campanha começou hoje: o que foi contado antes do script fica em "antes"
    P = h.rpc(D, 'adm_liquida_periodos', {}, ENT, 'sao-borja'); c('períodos: responde para a entidade', not P['error'], P); P = P['data']
    c('períodos: datas, hoje e desde quando há dia', (P['d1'], P['d2'], P['hoje'], P['desde']) == (hoje, dia(5), hoje, hoje), P)
    a = vend(None, dia(-1)); k = vend(hoje, dia(5)); z = vend(dia(6), None)
    confere('começou hoje', P, (tot0['ver'], tot0['whatsapp'], tot0['rota'], a[0], a[1], a[2]), (4, 2, 1, k[0], k[1], k[2]), (0, 0, 0, z[0], z[1], z[2]))
    c('períodos: um dia por dia da campanha', [x['dia'] for x in P['dias']] == [dia(i) for i in range(6)] and (P['dias'][0]['ver'], P['dias'][0]['whatsapp'], P['dias'][0]['rota']) == (4, 2, 1) and all(x['ver'] == 0 for x in P['dias'][1:]), P['dias'])
    c('períodos: venda de hoje no dia de hoje', (P['dias'][0]['registros'], round(float(P['dias'][0]['valor']), 2)) == vend(hoje, hoje)[:2], P['dias'][0])
    c('períodos: só totais, sem dado de cliente nem de loja', set(P.keys()) == {'d1', 'd2', 'hoje', 'desde', 'antes', 'campanha', 'depois', 'dias'} and set(P['antes'].keys()) == {'ver', 'whatsapp', 'rota', 'registros', 'unidades', 'valor'} and set(P['dias'][0].keys()) == {'dia', 'ver', 'whatsapp', 'rota', 'registros', 'valor'})
    # espalha a contagem em três dias e muda as datas: antes, durante e depois
    h.sq(D, "insert into oferta_contagem_dia (oferta, tipo, dia, n) values (%d, 'ver', _hoje_br() - 3, 1), (%d, 'ver', _hoje_br() - 1, 1); update oferta_contagem_dia set n = 1 where oferta = %d and tipo = 'ver' and dia = _hoje_br();" % (A, A, A))      # das 3 visualizações da oferta: uma há 3 dias, uma ontem, uma hoje
    c('preparo: os dias continuam somando 4', h.um(D, "select sum(n) from oferta_contagem_dia where tipo='ver'") == '4')
    datas(-2, 3); P = h.rpc(D, 'adm_liquida_periodos', {}, ENT, 'sao-borja')['data']      # em andamento, dia 3 de 6: a visualização de 3 dias atrás fica em "antes"
    a = vend(None, dia(-3)); k = vend(dia(-2), dia(3)); z = vend(dia(4), None)
    confere('em andamento', P, (tot0['ver'] + 1, tot0['whatsapp'], tot0['rota'], a[0], a[1], a[2]), (3, 2, 1, k[0], k[1], k[2]), (0, 0, 0, z[0], z[1], z[2]))
    c('desde: é o dia em que o script rodou, não o primeiro dia com visita', P['desde'] == hoje, P['desde'])
    roda(D, '87-guardar-para-a-campanha.sql'); c('desde: rodar o script de novo não muda o dia', h.um(D, "update oferta_contagem_desde set dia = _hoje_br() - 4; select 1") == '1' and (roda(D, '87-guardar-para-a-campanha.sql') or h.um(D, "select dia from oferta_contagem_desde") == dia(-4)))
    h.sq(D, "update oferta_contagem_desde set dia = _hoje_br()")
    datas(-6, -1); P = h.rpc(D, 'adm_liquida_periodos', {}, ENT, 'sao-borja')['data']     # encerrada ontem
    a = vend(None, dia(-7)); k = vend(dia(-6), dia(-1)); z = vend(hoje, None)
    confere('encerrada', P, (tot0['ver'], tot0['whatsapp'], tot0['rota'], a[0], a[1], a[2]), (2, 0, 0, k[0], k[1], k[2]), (2, 2, 1, z[0], z[1], z[2]))
    datas(10, 15); P = h.rpc(D, 'adm_liquida_periodos', {}, ENT, 'sao-borja')['data']     # ainda por começar: tudo em "antes"
    confere('por começar', P, (tot['ver'], tot['whatsapp'], tot['rota'], len(V), round(sum(v[1] for v in V), 2), sum(v[2] for v in V)), (0, 0, 0, 0, 0, 0), (0, 0, 0, 0, 0, 0))
    datas(0, 100); P = h.rpc(D, 'adm_liquida_periodos', {}, ENT, 'sao-borja')['data']; c('campanha muito longa: o dia a dia para em 45 dias', len(P['dias']) == 45, len(P['dias']))
    # outra cidade: só o dela
    P = h.rpc(D, 'adm_liquida_periodos', {}, ITA, 'itaqui'); x = P['data']
    c('períodos de outra cidade: zerados, com as datas dela', not P['error'] and x['d1'] == dia(-1) and all(x[k][t] == 0 for k in ('antes', 'campanha', 'depois') for t in ('ver', 'whatsapp', 'rota', 'registros')), P)
    # oferta apagada leva junto os dias dela (igual ao total)
    h.sq(D, "delete from ofertas where id = %d" % A); c('oferta apagada: os dias dela saem junto', h.um(D, "select count(*) from oferta_contagem_dia where oferta = %d" % A) == '0' and h.um(D, "select count(*) from oferta_contagem_dia") == '1')
    # ---------- quem pode chamar o quê ----------
    acl = dict(x.split('|') for x in h.um(D, """select string_agg(p.proname || '|' || (has_function_privilege('anon', p.oid, 'execute')::int)::text || (has_function_privilege('authenticated', p.oid, 'execute')::int)::text, ';')
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname in ('_oferta_guardar','_liquida_muda_inicio','_oferta_contagem_dia','loja_oferta_salvar_campanha','adm_oferta_salvar_campanha','loja_guardadas','adm_liquida_guardadas','adm_liquida_periodos')""").split(';'))
    c('permissões das funções novas', acl == {'_oferta_guardar': '00', '_liquida_muda_inicio': '00', '_oferta_contagem_dia': '00', 'loja_oferta_salvar_campanha': '11', 'adm_oferta_salvar_campanha': '01', 'loja_guardadas': '11', 'adm_liquida_guardadas': '01', 'adm_liquida_periodos': '01'}, acl)
    c('tabela por dia: fechada para quem não é função do sistema', h.um(D, "select has_table_privilege('anon','public.oferta_contagem_dia','select')::int::text || has_table_privilege('authenticated','public.oferta_contagem_dia','select')::int::text || (select relrowsecurity::int::text from pg_class where oid='public.oferta_contagem_dia'::regclass) || has_table_privilege('anon','public.oferta_contagem_desde','select')::int::text || has_table_privilege('authenticated','public.oferta_contagem_desde','select')::int::text || (select relrowsecurity::int::text from pg_class where oid='public.oferta_contagem_desde'::regclass)") == '001001')
    # ---------- banco sem campanha cadastrada ----------
    D2 = 'tgd2'; monta(D2, itaqui=False); h.sq(D2, "delete from liquida where cidade='sao-borja'")
    g = h.rpc(D2, 'loja_guardadas', {'p_token': 'tok1'}, None, 'sao-borja'); c('sem campanha: a loja não tem dia para guardar', not g['error'] and g['data']['inicio'] is None and g['data']['ofertas'] == {}, g)
    r = h.rpc(D2, 'loja_oferta_salvar_campanha', oferta('tok1', 'Sem campanha', guardar=True), None, 'sao-borja'); c('sem campanha: guardar avisa', r['error'] and ('Não há campanha por começar' in r['error']['message'] or 'liberado' in r['error']['message']), r)
    r = h.rpc(D2, 'adm_liquida_periodos', {}, ADM, 'sao-borja'); c('sem campanha: períodos vazio, sem erro', not r['error'] and r['data'] == {'d1': None}, r)


# ======================================================================
# No navegador
# ======================================================================
async def loja(br, base, tok='tok1', w=400, hh=850):
    ctx = await br.new_context(viewport={'width': w, 'height': hh}); await h.rotas(ctx, base)
    await ctx.add_init_script("try{localStorage.setItem('cc-token-loja','%s');localStorage.setItem('cc-app-nao','1')}catch(e){}" % tok)
    pg = await ctx.new_page(); err = []; pg.on('pageerror', lambda e: err.append(str(e)[:300]))
    pg.on('console', lambda m: err.append('console: ' + m.text[:300]) if m.type == 'error' and 'ERR_FAILED' not in m.text and 'Failed to load resource' not in m.text else None)
    await pg.goto(base + '/loja/'); await pg.wait_for_timeout(3500)
    await pg.evaluate("document.querySelector('#admNav [data-ir=vitrine]').click()"); await pg.wait_for_timeout(900); return pg, err      # a aba "Vitrine de ofertas" do painel da loja (no celular o menu rola de lado)
async def T(pg, sel):
    el = await pg.query_selector(sel); return limpa(await el.inner_text()) if el else None
async def vis(pg, sel):
    el = await pg.query_selector(sel); return bool(el) and await el.is_visible()
async def toast(pg): return limpa(await pg.evaluate("document.getElementById('toast').innerText"))
async def linhas(pg): return await pg.evaluate("Array.from(document.querySelectorAll('#liqBox .pend.liq-item')).map(r => r.innerText.replace(/\\u00a0/g,' ').replace(/\\s+/g,' ').trim())")
async def botoes(pg): return await pg.evaluate("Array.from(document.querySelectorAll('#lof [data-depois]')).map(b => b.textContent)")
async def editar(pg, produto):
    await pg.evaluate("p => { const r = Array.from(document.querySelectorAll('#liqBox .pend.liq-item')).find(x => x.querySelector('.who b').innerText.indexOf(p) === 0); r.querySelector('[data-lied]').click(); }", produto); await pg.wait_for_timeout(700)
async def tiles(pg, sel):
    return await pg.evaluate("s => Array.from(document.querySelectorAll(s + ' .tile')).map(t => [t.querySelector('b').innerText.replace(/\\u00a0/g,' ').trim(), t.querySelector('span').innerText.replace(/\\s+/g,' ').trim()])", sel)
async def tabela(pg, sel):
    return await pg.evaluate("s => Array.from(document.querySelectorAll(s + ' tr')).map(r => Array.from(r.children).map(c => { const k = c.cloneNode(true); k.querySelectorAll('br').forEach(b => b.replaceWith(' ')); return k.textContent.replace(/\\u00a0/g,' ').replace(/\\s+/g,' ').trim(); }))", sel)
async def sem_rolagem(pg): return await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1")

async def site():
    D = 'tgs'; ls = monta(D, itaqui=False); L1, L2, L4 = ls[0], ls[1], ls[3]; ADM, ENT = seed.ADM, seed.ENT
    hoje = h.um(D, "select _hoje_br()"); d1 = h.um(D, "select _hoje_br() + 10"); DM = dm(d1)
    B = 'http://127.0.0.1:%d' % P; s = h.servidor(h.SITE, P, D)
    def ini(prod): return h.um(D, "select coalesce(inicio::text, '-') || '|' || situacao from ofertas where produto = '%s' order by id desc limit 1" % prod)
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--no-sandbox'])
        # ---------------- painel da loja, campanha por começar ----------------
        pg, err = await loja(br, B)
        c('loja: a dica aparece no quadro da vitrine', await T(pg, '#liqGdDica') == 'Para deixar uma oferta pronta para a campanha, marque "Guardar para o dia %s" ao cadastrar.' % DM, await T(pg, '#liqGdDica'))
        await pg.click('#liqNova'); await pg.wait_for_timeout(700)
        c('formulário: a opção existe e vem desmarcada', await T(pg, '#lfGd') == 'Guardar para o dia %s · só aparece na vitrine quando começar a campanha Liquida São Borja 2027' % DM and not await pg.is_checked('#lfgd'), await T(pg, '#lfGd'))
        c('formulário: botões de sempre enquanto não marca', await botoes(pg) == ['Publicar', 'Publicar e cadastrar outra'], await botoes(pg))
        await pg.fill('#lfp', 'Triciclo vermelho'); await pg.fill('#lfa', '200'); await pg.fill('#lfn', '150')
        await pg.check('#lfgd'); c('marcou: os botões dizem o dia', await botoes(pg) == ['Guardar para ' + DM, 'Guardar e cadastrar outra'], await botoes(pg))
        await pg.screenshot(path=h.FOTOS + '/gd-form.png', full_page=False)
        await pg.evaluate("document.getElementById('lfMais').open = true"); await pg.check('#lfr'); await pg.wait_for_timeout(150)
        c('relâmpago marcado: a opção some e os botões voltam', not await vis(pg, '#lfGd') and await botoes(pg) == ['Publicar', 'Publicar e cadastrar outra'], await botoes(pg))
        await pg.uncheck('#lfr'); await pg.wait_for_timeout(150)
        c('relâmpago desmarcado: a opção volta marcada', await vis(pg, '#lfGd') and await pg.is_checked('#lfgd') and (await botoes(pg))[0] == 'Guardar para ' + DM)
        n = h.um(D, "select count(*) from ofertas")
        await pg.fill('#lfv', h.um(D, "select _hoje_br() + 3")); await pg.click('#lof [data-depois="fechar"]'); await pg.wait_for_timeout(600)
        c('validade antes do dia: avisa e não salva', await T(pg, '#lfErr') == 'A validade termina antes do dia %s: corrija a validade, em Mais opções.' % DM and h.um(D, "select count(*) from ofertas") == n, await T(pg, '#lfErr'))
        await pg.fill('#lfv', ''); await pg.evaluate("window.__rpcs = []"); await pg.click('#lof [data-depois="fechar"]'); await pg.wait_for_timeout(2200)
        c('guardar: aviso com o dia', await toast(pg) == 'Guardada. Aparece na vitrine em %s.' % DM, await toast(pg))
        c('guardar: no banco, com o primeiro dia da campanha', ini('Triciclo vermelho') == d1 + '|aprovada', ini('Triciclo vermelho'))
        c('guardar: usou a função nova', 'loja_oferta_salvar_campanha' in await pg.evaluate("window.__rpcs") and 'loja_oferta_salvar' not in await pg.evaluate("window.__rpcs"), await pg.evaluate("window.__rpcs"))
        ls_ = await linhas(pg); tri = [x for x in ls_ if x.startswith('Triciclo vermelho')][0]; bon = [x for x in ls_ if x.startswith('Boneca de pano')][0]
        c('lista: etiqueta "Guardada para", sem números e sem "Vendi"', 'Guardada para ' + DM in tri and 'visualizaç' not in tri and 'Vendi' not in tri and 'Na vitrine' not in tri and tri.endswith('Editar'), tri)
        c('lista: oferta no ar continua igual', 'Na vitrine' in bon and 'visualizações' in bon and 'Vendi' in bon and 'Guardada' not in bon, bon)
        mt = await pg.evaluate("document.querySelector('#liqBox .meter').getAttribute('aria-label') + ' | ' + document.querySelector('#liqBox .meter').nextElementSibling.innerText.replace(/\\s+/g,' ')")
        c('mínimo de ofertas: conta a guardada e diz', mt.startswith('3 ofertas, mínimo 5 | 3 de 5 ofertas mínimas, contando 1 guardada.'), mt)
        c('guardada: fora da vitrine pública', not any(o['produto'] == 'Triciclo vermelho' for o in vitrine(D)['ofertas']))
        # a próxima oferta nova já vem marcada (igual à última), e "cadastrar outra" continua guardando
        await pg.click('#liqNova'); await pg.wait_for_timeout(700)
        c('próxima oferta: a opção vem marcada, como a última', await pg.is_checked('#lfgd') and await botoes(pg) == ['Guardar para ' + DM, 'Guardar e cadastrar outra'], await botoes(pg))
        await pg.fill('#lfp', 'Bola de futebol'); await pg.fill('#lfa', '60'); await pg.fill('#lfn', '45'); await pg.click('#lof [data-depois="outra"]'); await pg.wait_for_timeout(2400)
        c('guardar e cadastrar outra: salva, avisa e abre outra já marcada', ini('Bola de futebol') == d1 + '|aprovada' and await toast(pg) == 'Guardada. Aparece na vitrine em %s.' % DM and await T(pg, '#sheet h2') == 'Nova oferta' and await pg.is_checked('#lfgd') and await pg.input_value('#lfp') == '', (ini('Bola de futebol'), await toast(pg), await T(pg, '#sheet h2')))
        await pg.click('#shX'); await pg.wait_for_timeout(300)
        # editar: soltar, guardar de novo, salvar sem mexer
        await editar(pg, 'Triciclo vermelho')
        c('editar guardada: opção marcada e botão Salvar', await T(pg, '#sheet h2') == 'Editar oferta' and await pg.is_checked('#lfgd') and await botoes(pg) == ['Salvar'], (await T(pg, '#sheet h2'), await botoes(pg)))
        await pg.uncheck('#lfgd'); c('editar: o botão continua Salvar', await botoes(pg) == ['Salvar']); await pg.click('#lof [data-depois="fechar"]'); await pg.wait_for_timeout(2200)
        c('soltar: aviso e a oferta entra na vitrine', await toast(pg) == 'Oferta salva. Já aparece na vitrine.' and ini('Triciclo vermelho') == '-|aprovada' and any(o['produto'] == 'Triciclo vermelho' for o in vitrine(D)['ofertas']), (await toast(pg), ini('Triciclo vermelho')))
        tri = [x for x in await linhas(pg) if x.startswith('Triciclo vermelho')][0]; c('soltar: a lista mostra "Na vitrine" com números', 'Na vitrine' in tri and 'visualizações' in tri and 'Guardada' not in tri, tri)
        await editar(pg, 'Triciclo vermelho'); c('editar oferta no ar: opção desmarcada', not await pg.is_checked('#lfgd'))
        await pg.check('#lfgd'); await pg.click('#lof [data-depois="fechar"]'); await pg.wait_for_timeout(2200)
        c('guardar uma oferta que estava no ar: aviso próprio', await toast(pg) == 'Oferta guardada. Volta à vitrine em %s.' % DM and ini('Triciclo vermelho') == d1 + '|aprovada', await toast(pg))
        await editar(pg, 'Triciclo vermelho'); await pg.fill('#lfn', '140'); await pg.click('#lof [data-depois="fechar"]'); await pg.wait_for_timeout(2200)
        c('editar sem mexer na opção: continua guardada', await toast(pg) == 'Oferta salva. Continua guardada até %s.' % DM and h.um(D, "select preco || '|' || inicio from ofertas where produto='Triciclo vermelho'") == '140.00|' + d1, await toast(pg))
        await editar(pg, 'Triciclo vermelho'); await pg.click('#lfDup'); await pg.wait_for_timeout(600)
        c('duplicar uma guardada: a cópia vem marcada', await T(pg, '#sheet h2') == 'Duplicar oferta' and await pg.is_checked('#lfgd') and (await botoes(pg))[0] == 'Guardar para ' + DM, await botoes(pg))
        await pg.click('#shX'); await pg.wait_for_timeout(300)
        await pg.screenshot(path=h.FOTOS + '/gd-lista.png', full_page=True)
        # planilha
        await pg.click('#liqPlan'); await pg.wait_for_timeout(600)
        c('planilha: a opção existe e vem marcada (última oferta guardada)', await T(pg, 'label[for="plGd"]') == 'Guardar para o dia %s · as ofertas só aparecem na vitrine quando começar a campanha Liquida São Borja 2027' % DM and await pg.is_checked('#plGd'), await T(pg, 'label[for="plGd"]'))
        await pg.fill('#plTxt', 'Carrinho de madeira\t80,00\t55,00\nUrso de pelúcia\t120\t20'); await pg.wait_for_timeout(300)
        c('planilha: o botão diz quantas e o dia', await T(pg, '#plOk') == 'Guardar 2 ofertas para ' + DM, await T(pg, '#plOk'))
        await pg.uncheck('#plGd'); c('planilha: desmarcada, botão de sempre', await T(pg, '#plOk') == 'Publicar 2 ofertas', await T(pg, '#plOk')); await pg.check('#plGd')
        await pg.screenshot(path=h.FOTOS + '/gd-planilha.png', full_page=False)
        await pg.click('#plOk'); await pg.wait_for_timeout(3200)
        pv = await T(pg, '#plPrev'); c('planilha: resumo fala em guardadas', pv.startswith('1 oferta guardada para ' + DM) and '1 com desconto acima de 80% foram para conferência.' in pv, pv)
        c('planilha: as duas ficaram com o dia (uma em conferência)', ini('Carrinho de madeira') == d1 + '|aprovada' and ini('Urso de pelúcia') == d1 + '|pendente', (ini('Carrinho de madeira'), ini('Urso de pelúcia')))
        await pg.click('#shX'); await pg.wait_for_timeout(300); await pg.click('#liqPlan'); await pg.wait_for_timeout(600)
        await pg.uncheck('#plGd'); await pg.fill('#plTxt', 'Pião de madeira\t30\t22'); await pg.wait_for_timeout(300); await pg.click('#plOk'); await pg.wait_for_timeout(2400)
        c('planilha sem guardar: publica na hora', ini('Pião de madeira') == '-|aprovada' and (await T(pg, '#plPrev')).startswith('1 oferta publicada'), (ini('Pião de madeira'), await T(pg, '#plPrev')))
        await pg.click('#shX'); await pg.wait_for_timeout(300)
        urso = [x for x in await linhas(pg) if x.startswith('Urso de pelúcia')][0]; c('lista: guardada em conferência mostra "Em conferência"', 'Em conferência' in urso and 'Guardada' not in urso, urso)
        c('painel da loja: sem erros na tela', not err, err); await pg.context.close()
        # ---------------- vitrine pública ----------------
        pg, er = await h.abre(br, B, '/liquida/', None, 400, 850, 2500)
        tx = limpa(await pg.evaluate("document.body.innerText"))
        c('vitrine: mostra as que estão no ar e não as guardadas', 'Boneca de pano' in tx and 'Pião de madeira' in tx and 'Triciclo vermelho' not in tx and 'Bola de futebol' not in tx and 'Carrinho de madeira' not in tx, tx[:300])
        idg = h.um(D, "select id from ofertas where produto='Triciclo vermelho'")
        await pg.goto(B + '/liquida/?o=' + idg); await pg.wait_for_timeout(2200); tx = limpa(await pg.evaluate("document.body.innerText"))
        c('vitrine: link direto de uma guardada não mostra a oferta', 'Triciclo vermelho' not in tx and h.um(D, "select count(*) from oferta_contagem where oferta=%s" % idg) == '0', tx[:200])
        c('vitrine: sem erros na tela', not er, er); await pg.context.close()
        # ---------------- organização, campanha por começar ----------------
        h.sq(D, "update ofertas set inicio = '%s' where produto = 'Liquidificador 900 W'" % d1)      # a quarta loja fica só com oferta guardada
        no_ar = int(h.um(D, "select count(*) from ofertas o join lojas l on l.id=o.loja and l.cidade='sao-borja' where o.situacao='aprovada' and o.inicio is null")); gds = int(h.um(D, "select count(*) from ofertas where situacao='aprovada' and inicio > _hoje_br()"))
        lj = int(h.um(D, "select count(distinct loja) from ofertas where situacao='aprovada' and inicio is null"))
        c('preparo: 4 guardadas aprovadas, 9 no ar, 4 lojas com oferta no ar', (gds, no_ar, lj) == (4, 9, 4), (gds, no_ar, lj))
        pg, er = await h.abre(br, B, '/entidade/', ENT, 1280, 900, 2500, 'acisb@teste.com')
        tl = await tiles(pg, '#liqCard')
        c('Início: cartão separa "na vitrine" de "guardadas"', tl[:4] == [['4', 'lojas com ofertas'], ['9', 'ofertas na vitrine'], ['4', 'guardadas para ' + DM], ['1.044', 'visualizações']], tl)
        c('Início: os quadros cabem', await pg.evaluate("Array.from(document.querySelectorAll('#liqCard .tile')).every(t => t.querySelector('b').scrollWidth <= t.clientWidth)"))
        await pg.screenshot(path=h.FOTOS + '/gd-inicio.png', full_page=False)
        await pg.click('#liqCard [data-ir="liquida-res"]'); await pg.wait_for_timeout(1800)
        tl = await tiles(pg, '#lqResumo'); c('Resultados: mesmos números no resumo', tl[:4] == [['4', 'lojas com ofertas'], ['9', 'ofertas na vitrine'], ['4', 'guardadas para ' + DM], ['1.044', 'visualizações']], tl)
        c('Resultados: antes da campanha, só a frase no alto', await T(pg, '#lqPerNota') == 'A partir de %s, os da campanha aparecem separados.' % DM and await pg.query_selector('#lqPer') is None, await T(pg, '#lqPerNota'))
        await pg.screenshot(path=h.FOTOS + '/gd-resultados-antes.png', full_page=False)
        nota = await T(pg, '#lqLojas'); c('Resultados: loja só com guardada é citada na nota', '8 lojas ativas ainda estão sem oferta na vitrine (1 delas já tem oferta guardada).' in nota, nota[-260:])
        await pg.click('#admSub [data-ir="liquida-ges"]'); await pg.wait_for_timeout(1200)
        tb = await tabela(pg, '#lqGesLojas'); cab = tb[0]; por = {r[0].split(' sem compromisso')[0]: r for r in tb[1:]}
        nomes = dict(x.split('|') for x in h.um(D, "select string_agg(nome || '|' || id, ';') from lojas where cidade='sao-borja' and situacao='ativa'").split(';')); inv = {v: k for k, v in nomes.items()}
        c('Gestão: coluna "Guardadas" na tabela de lojas', cab[:4] == ['Loja', 'Na vitrine', 'Guardadas', 'Em conferência'], cab)
        c('Gestão: números por loja', por[inv[L1]][1:4] == ['3', '3', '2'] and por[inv[L4]][1:4] == ['0', '1', '0'] and por[inv[L2]][1:4] == ['2', '0', '0'], (por[inv[L1]], por[inv[L4]], por[inv[L2]]))
        nv = await T(pg, '#lqNaVitrine'); gd_ = await T(pg, '#lqGuardadas')
        c('Gestão: "Na vitrine" não lista as guardadas', 'Boneca de pano' in nv and 'Triciclo vermelho' not in nv and 'Liquidificador 900 W' not in nv, nv[:200])
        c('Gestão: quadro das guardadas', gd_.startswith('Guardadas para %s Ofertas que as lojas já cadastraram e deixaram para a campanha. Aparecem na vitrine sozinhas no dia marcado. Ver as 4 ofertas guardadas' % DM), gd_[:260])
        await pg.click('#lqGuardadas summary'); await pg.wait_for_timeout(200); gd_ = await T(pg, '#lqGuardadas')
        c('Gestão: cada guardada com loja, preço e dia', 'Triciclo vermelho' in gd_ and 'aparece em ' + DM in gd_ and 'Liquidificador 900 W' in gd_ and 'Urso de pelúcia' not in gd_, gd_[:400])
        cf = await pg.evaluate("Array.from(document.querySelectorAll('#lqConf .pend')).map(r => r.innerText.replace(/\\u00a0/g,' ').replace(/\\s+/g,' ').trim())")
        c('Gestão: em conferência, a guardada avisa o dia; as outras não', any(x.startswith('Urso de pelúcia') and '· guardada para ' + DM in x for x in cf) and any(x.startswith('Carrinho de controle') and 'guardada' not in x for x in cf), cf)
        await pg.screenshot(path=h.FOTOS + '/gd-gestao.png', full_page=True)
        # retirar uma guardada
        await pg.evaluate("p => { const r = Array.from(document.querySelectorAll('#lqGuardadas .pend')).find(x => x.innerText.indexOf(p) >= 0); r.querySelector('[data-lret]').click(); }", 'Liquidificador 900 W'); await pg.wait_for_timeout(400)
        await pg.fill('#mtt', 'Pedido da loja.'); await pg.click('#mtf button[type=submit]'); await pg.wait_for_timeout(1800)
        c('Gestão: retirar uma guardada funciona', ini('Liquidificador 900 W').endswith('|retirada') and await toast(pg) == 'Oferta retirada da vitrine.' and 'Ver as 3 ofertas guardadas' in (await T(pg, '#lqGuardadas')), (ini('Liquidificador 900 W'), await T(pg, '#lqGuardadas')))
        # cadastro assistido
        await pg.evaluate("id => document.querySelector('[data-lqcad=\"' + id + '\"]').click()", L2); await pg.wait_for_timeout(1200)
        c('cadastro assistido: a opção aparece', (await T(pg, '#sheet h2') or '').startswith('Oferta para ') and await T(pg, '#lfGd') == 'Guardar para o dia %s · só aparece na vitrine quando começar a campanha Liquida São Borja 2027' % DM and not await pg.is_checked('#lfgd'), (await T(pg, '#sheet h2'), await T(pg, '#lfGd')))
        await pg.fill('#lfp', 'Cesta de café'); await pg.fill('#lfa', '90'); await pg.fill('#lfn', '70'); await pg.evaluate("document.getElementById('lfMais').open = true"); await pg.select_option('#lfs', index=1); await pg.check('#lfgd'); await pg.evaluate("window.__rpcs = []"); await pg.click('#lof [data-depois="fechar"]'); await pg.wait_for_timeout(2600)
        c('cadastro assistido: guarda em nome da loja', h.um(D, "select loja || '|' || inicio || '|' || situacao from ofertas where produto='Cesta de café'") == L2 + '|' + d1 + '|aprovada' and 'adm_oferta_salvar_campanha' in await pg.evaluate("window.__rpcs") and await toast(pg) == 'Guardada. Aparece na vitrine em %s.' % DM, (await toast(pg), await pg.evaluate("window.__rpcs")))
        c('cadastro assistido: a Gestão atualiza', 'Ver as 4 ofertas guardadas' in (await T(pg, '#lqGuardadas') or ''), await T(pg, '#lqGuardadas'))
        await pg.evaluate("id => document.querySelector('[data-lhistl=\"' + id + '\"]').click()", L1); await pg.wait_for_timeout(1200); hs = await T(pg, '#sheet')
        c('histórico da loja: guardar e soltar aparecem com nome claro', 'Guardada para: — → %s/%s' % (DM, d1[:4]) in hs and 'Guardada para: %s/%s → —' % (DM, d1[:4]) in hs and 'inicio' not in hs, hs[:500])
        await pg.click('#shX'); await pg.wait_for_timeout(300)
        c('organização (por começar): sem erros na tela', not er, er); await pg.context.close()
        # celular
        pg, er = await h.abre(br, B, '/entidade/', ENT, 390, 800, 2500, 'acisb@teste.com')
        c('celular: Início sem rolagem lateral', await sem_rolagem(pg)); await pg.screenshot(path=h.FOTOS + '/gd-inicio-cel.png', full_page=False); await pg.context.close()
        # ---------------- plataforma: pedido de post de uma oferta guardada ----------------
        h.sq(D, "insert into instagram_pedidos (oferta, loja) select id, loja from ofertas where produto in ('Triciclo vermelho', 'Boneca de pano')")
        pg, er = await h.abre(br, B, '/adm/', ADM, 1280, 900, 2500)
        await pg.click('#admNav [data-ir="liquida"]'); await pg.wait_for_timeout(1500); await pg.click('#admSub [data-ir="liquida-ges"]'); await pg.wait_for_timeout(1200)
        ig = await pg.evaluate("Array.from(document.querySelectorAll('#igBox .pend.liq-item')).map(r => r.innerText.replace(/\\s+/g,' ').trim())")
        c('plataforma: o pedido de post da guardada avisa', len(ig) == 2 and any('Triciclo vermelho' in x and 'Guardada para %s: ainda não aparece na vitrine.' % DM in x for x in ig) and any('Boneca de pano' in x and 'Guardada' not in x for x in ig), ig)
        c('plataforma: sem erros na tela', not er, er); await pg.context.close()
        s.shutdown()

        # ---------------- campanha em andamento ----------------
        D2 = 'tgs2'; h.clone(D2, D)
        h.sq(D2, "update liquida set d1 = _hoje_br() - 2, d2 = _hoje_br() + 3 where cidade='sao-borja'")      # a data muda: as guardadas acompanham e entram na vitrine
        c('campanha começou: nada mais guardado', h.um(D2, "select count(*) from ofertas where inicio > _hoje_br()") == '0' and any(o['produto'] == 'Triciclo vermelho' for o in vitrine(D2)['ofertas']))
        idt = int(h.um(D2, "select id from ofertas where produto='Triciclo vermelho'"))
        for tipo, vezes in (('ver', 5), ('whatsapp', 2), ('rota', 1)):
            for _ in range(vezes): h.rpc(D2, 'liquida_evento', {'p_id': idt, 'p_tipo': tipo}, None, 'sao-borja')
        h.sq(D2, "insert into oferta_contagem_dia (oferta, tipo, dia, n) values (%d, 'ver', _hoje_br() - 1, 2); update oferta_contagem_dia set n = 3 where oferta = %d and tipo = 'ver' and dia = _hoje_br(); update oferta_contagem_desde set dia = _hoje_br() - 9;" % (idt, idt))
        Pd = h.rpc(D2, 'adm_liquida_periodos', {}, ENT, 'sao-borja')['data']
        s = h.servidor(h.SITE, P + 1, D2); B2 = 'http://127.0.0.1:%d' % (P + 1)
        pg, err = await loja(br, B2)
        c('loja (campanha começou): sem dica e sem opção', await pg.query_selector('#liqGdDica') is None and await vis(pg, '#liqBox'))
        tri = [x for x in await linhas(pg) if x.startswith('Triciclo vermelho')][0]; c('loja (campanha começou): a que estava guardada aparece "Na vitrine" com números e "Vendi"', 'Na vitrine' in tri and '5 visualizações' in tri and 'Vendi' in tri and 'Guardada' not in tri, tri)
        await pg.click('#liqNova'); await pg.wait_for_timeout(700); c('loja (campanha começou): formulário sem a opção', await pg.query_selector('#lfgd') is None and await botoes(pg) == ['Publicar', 'Publicar e cadastrar outra'])
        await pg.fill('#lfp', 'Ioiô luminoso'); await pg.fill('#lfa', '20'); await pg.fill('#lfn', '15'); await pg.evaluate("window.__rpcs = []"); await pg.click('#lof [data-depois="fechar"]'); await pg.wait_for_timeout(2200)
        c('loja (campanha começou): publica pela função de sempre', h.um(D2, "select coalesce(inicio::text,'-') from ofertas where produto='Ioiô luminoso'") == '-' and 'loja_oferta_salvar' in await pg.evaluate("window.__rpcs") and 'loja_oferta_salvar_campanha' not in await pg.evaluate("window.__rpcs") and await toast(pg) == 'Publicada na vitrine.', (await toast(pg), await pg.evaluate("window.__rpcs")))
        await pg.click('#liqPlan'); await pg.wait_for_timeout(500); c('loja (campanha começou): planilha sem a opção', await pg.query_selector('#plGd') is None and await T(pg, '#plOk') == 'Publicar')
        c('loja (campanha começou): sem erros na tela', not err, err); await pg.context.close()
        pg, er = await h.abre(br, B2, '/entidade/', ENT, 1280, 900, 2500, 'acisb@teste.com')
        tl = await tiles(pg, '#liqCard'); c('Início (em andamento): sem quadro de guardadas', not any('guardada' in x[1] for x in tl) and tl[1][1] == 'ofertas na vitrine', tl)
        await pg.click('#liqCard [data-ir="liquida-res"]'); await pg.wait_for_timeout(1800)
        c('Resultados (em andamento): quadro por período no lugar da linha de aviso', await pg.query_selector('#lqPerNota') is None and (await T(pg, '#lqPer h2')) == 'Antes e durante a campanha', await T(pg, '#lqPer h2'))
        tb = await tabela(pg, '#lqPer > div.tw:first-of-type table'); x = Pd
        def lin(rot, k): v = x[k]; return [rot, mil(v['ver']), mil(v['whatsapp'] + v['rota']), mil(v['registros']), brl(v['valor'])]
        def d(n): return h.um(D2, "select _hoje_br() + (%d)" % n)
        c('por período: cabeçalho', tb[0] == ['Período', 'Visualizações', 'Contatos com as lojas', 'Vendas informadas', 'Valor informado'], tb[0])
        c('por período: antes e na campanha, iguais ao banco', tb[1:] == [lin('Antes da campanha até ' + dm(d(-3)), 'antes'), lin('Na campanha %s a %s' % (dm(d(-2)), dm(d(3))), 'campanha')], tb[1:])
        c('por período: os números fazem sentido', (x['campanha']['ver'], x['campanha']['whatsapp'], x['campanha']['rota']) == (5, 2, 1) and x['antes']['ver'] == 1044, x)
        td = await tabela(pg, '#lqDias'); SEMANA = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom']
        def rot(iso): return SEMANA[datetime.date.fromisoformat(iso).weekday()] + ' ' + dm(iso)
        esp = [[rot(q['dia']), mil(q['ver']), mil(q['whatsapp'] + q['rota']), mil(q['registros']), brl(q['valor'])] for q in x['dias'] if q['dia'] <= hoje]
        c('dia a dia: só até hoje, com dia da semana, igual ao banco', td[1:] == esp and len(esp) == 3 and esp[-1][1] == '3' and esp[-2][1] == '2', (td, esp))
        c('por período: sem aviso de contagem tardia (o script rodou antes)', await pg.query_selector('#lqPerDesde') is None and 'Visualizações e contatos entram no dia em que acontecem.' in await T(pg, '#lqPer'))
        await pg.screenshot(path=h.FOTOS + '/gd-periodos.png', full_page=True)
        c('organização (em andamento): sem erros na tela', not er, er); await pg.context.close()
        pg, er = await h.abre(br, B2, '/entidade/', ENT, 390, 800, 2500, 'acisb@teste.com')
        await pg.click('#liqCard [data-ir="liquida-res"]'); await pg.wait_for_timeout(1800)
        c('celular: Resultados com o quadro por período sem rolagem lateral', await vis(pg, '#lqPer') and await sem_rolagem(pg))
        c('celular: o quadro por período cabe inteiro, cada linha com o nome dos quatro números', await pg.evaluate("Array.from(document.querySelectorAll('#lqPer .tw')).every(t => t.scrollWidth <= t.clientWidth + 1)") and
          await pg.evaluate("(() => { const r = document.querySelector('#lqPer table.per tbody tr'); return getComputedStyle(r).display === 'grid' && getComputedStyle(document.querySelector('#lqPer table.per thead')).display === 'none' && Array.from(r.querySelectorAll('td.n')).map(c => getComputedStyle(c, '::before').content.replace(/\"/g, '')).join('|') === 'Visualizações|Contatos|Vendas|Valor'; })()"))
        await pg.evaluate("document.getElementById('lqPer').scrollIntoView()"); await pg.screenshot(path=h.FOTOS + '/gd-periodos-cel.png', full_page=False); await pg.context.close()
        # ---------------- campanha encerrada, com o script rodado no meio dela ----------------
        h.sq(D2, "update liquida set d1 = _hoje_br() - 6, d2 = _hoje_br() - 1 where cidade='sao-borja'; update oferta_contagem_desde set dia = _hoje_br() - 3;")
        Pd = h.rpc(D2, 'adm_liquida_periodos', {}, ENT, 'sao-borja')['data']; x = Pd
        pg, er = await h.abre(br, B2, '/entidade/', ENT, 1280, 900, 2500, 'acisb@teste.com')
        await pg.click('#liqCard [data-ir="liquida-res"]'); await pg.wait_for_timeout(1800)
        tb = await tabela(pg, '#lqPer > div.tw:first-of-type table')
        c('encerrada: três períodos, iguais ao banco', await T(pg, '#lqPer h2') == 'Antes, durante e depois da campanha' and tb[1:] == [lin('Antes da campanha até ' + dm(d(-7)), 'antes'), lin('Na campanha %s a %s' % (dm(d(-6)), dm(d(-1))), 'campanha'), lin('Depois desde ' + dm(hoje), 'depois')], tb)
        c('encerrada: dia a dia com os 6 dias', len(await tabela(pg, '#lqDias')) == 7)
        c('encerrada: avisa desde quando há contagem por dia', await T(pg, '#lqPerDesde') == 'A contagem por dia começou em %s: o que foi contado antes desse dia está somado em "Antes da campanha".' % dm(d(-3)), await T(pg, '#lqPerDesde'))
        c('organização (encerrada): sem erros na tela', not er, er); await pg.context.close(); s.shutdown()

        # ---------------- site novo em banco SEM o script 87 ----------------
        D0 = 'tgs0'; l0 = monta(D0, com87=False, itaqui=False)
        s = h.servidor(h.SITE, P + 2, D0); B0 = 'http://127.0.0.1:%d' % (P + 2)
        pg, err = await loja(br, B0)
        c('sem o 87 (loja): painel abre, sem dica', await vis(pg, '#liqBox') and await pg.query_selector('#liqGdDica') is None)
        await pg.click('#liqNova'); await pg.wait_for_timeout(700); c('sem o 87 (loja): formulário sem a opção', await pg.query_selector('#lfgd') is None and await botoes(pg) == ['Publicar', 'Publicar e cadastrar outra'])
        await pg.fill('#lfp', 'Dominó de madeira'); await pg.fill('#lfa', '40'); await pg.fill('#lfn', '30'); await pg.evaluate("window.__rpcs = []"); await pg.click('#lof [data-depois="fechar"]'); await pg.wait_for_timeout(2200)
        c('sem o 87 (loja): publica como sempre', h.um(D0, "select situacao from ofertas where produto='Dominó de madeira'") == 'aprovada' and await toast(pg) == 'Publicada na vitrine.' and 'loja_oferta_salvar_campanha' not in await pg.evaluate("window.__rpcs"), (await toast(pg), await pg.evaluate("window.__rpcs")))
        bon = [x for x in await linhas(pg) if x.startswith('Boneca de pano')][0]; c('sem o 87 (loja): lista igual', 'Na vitrine' in bon and 'Vendi' in bon and 'Guardada' not in bon, bon)
        mt = await pg.evaluate("document.querySelector('#liqBox .meter').getAttribute('aria-label') + ' | ' + document.querySelector('#liqBox .meter').nextElementSibling.innerText.replace(/\\s+/g,' ')")
        c('sem o 87 (loja): mínimo de ofertas com o texto de sempre', mt.startswith('3 ofertas na vitrine, mínimo 5 | 3 de 5 ofertas mínimas na vitrine.'), mt)
        await pg.click('#liqPlan'); await pg.wait_for_timeout(500); await pg.fill('#plTxt', 'Peteca\t25\t18'); await pg.wait_for_timeout(300)
        c('sem o 87 (loja): planilha sem a opção', await pg.query_selector('#plGd') is None and await T(pg, '#plOk') == 'Publicar 1 oferta'); await pg.click('#plOk'); await pg.wait_for_timeout(2200)
        c('sem o 87 (loja): planilha publica', h.um(D0, "select situacao from ofertas where produto='Peteca'") == 'aprovada' and (await T(pg, '#plPrev')).startswith('1 oferta publicada'))
        c('sem o 87 (loja): sem erros na tela', not err, err); await pg.context.close()
        pg, er = await h.abre(br, B0, '/entidade/', ENT, 1280, 900, 2500, 'acisb@teste.com')
        tl = await tiles(pg, '#liqCard'); c('sem o 87 (organização): cartão igual, sem guardadas', [x[1] for x in tl[:3]] == ['lojas com ofertas', 'ofertas na vitrine', 'visualizações'] and tl[1][0] == '11', tl)
        await pg.click('#liqCard [data-ir="liquida-res"]'); await pg.wait_for_timeout(1800)
        c('sem o 87 (organização): Resultados sem quadro por período e sem linha de aviso', await vis(pg, '#lqFunil') and await pg.query_selector('#lqPer') is None and await pg.query_selector('#lqPerNota') is None)
        await pg.click('#admSub [data-ir="liquida-ges"]'); await pg.wait_for_timeout(1200)
        tb = await tabela(pg, '#lqGesLojas'); c('sem o 87 (organização): Gestão sem a coluna e sem o quadro', tb[0][:3] == ['Loja', 'Na vitrine', 'Em conferência'] and await pg.query_selector('#lqGuardadas') is None and 'Boneca de pano' in await T(pg, '#lqNaVitrine'), tb[0])
        await pg.evaluate("id => document.querySelector('[data-lqcad=\"' + id + '\"]').click()", l0[1]); await pg.wait_for_timeout(1200)
        c('sem o 87 (organização): cadastro assistido sem a opção', (await T(pg, '#sheet h2') or '').startswith('Oferta para ') and await pg.query_selector('#lfgd') is None, await T(pg, '#sheet h2'))
        await pg.fill('#lfp', 'Geleia artesanal'); await pg.fill('#lfa', '30'); await pg.fill('#lfn', '24'); await pg.evaluate("document.getElementById('lfMais').open = true"); await pg.select_option('#lfs', index=1); await pg.evaluate("window.__rpcs = []"); await pg.click('#lof [data-depois="fechar"]'); await pg.wait_for_timeout(2400)
        c('sem o 87 (organização): cadastro assistido publica como sempre', h.um(D0, "select situacao from ofertas where produto='Geleia artesanal'") == 'aprovada' and 'adm_oferta_salvar' in await pg.evaluate("window.__rpcs") and 'adm_oferta_salvar_campanha' not in await pg.evaluate("window.__rpcs"), await pg.evaluate("window.__rpcs"))
        c('sem o 87 (organização): sem erros na tela', not er, er); await pg.context.close(); s.shutdown()
        await br.close()

if __name__ == '__main__':
    banco()
    asyncio.run(site())
    print('guardar para a campanha%s:' % (' (sem 85 e 86)' if SEM else ''), ok, 'ok,', bad, 'com problema')
