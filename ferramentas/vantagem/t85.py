# Testes do script 85 (vantagem da vitrine) no banco de teste.
import sys, subprocess, os, json, copy
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'liquida'))
import h, seed
ok = 0; bad = 0
def c(n, cond, x=''):
    global ok, bad
    if cond: ok += 1
    else: bad += 1; print('FALHOU', n, str(x)[:500])
def roda(D, crlf=False):
    sql = open(os.path.join(h.RAIZ, 'banco', '85-vantagem-da-vitrine.sql'), encoding='utf-8').read()
    if crlf: sql = sql.replace('\n', '\r\n')
    r = subprocess.run(['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-qAt', D], input=sql, capture_output=True, text=True)
    return r.stdout.strip() + ' || ' + r.stderr.strip()
def vit(D, **k):
    a = {'p_segmento': None, 'p_busca': None, 'p_ordem': 'recentes', 'p_pagina': 1, 'p_token': None, 'p_loja': None, 'p_entrega': False}; a.update(k)
    return h.rpc(D, 'liquida_vitrine', a, None, 'sao-borja')['data']
def sem_vant(x):      # tira a chave nova para comparar com a resposta de antes
    x = copy.deepcopy(x)
    def anda(v):
        if isinstance(v, dict):
            if 'loja' in v and isinstance(v['loja'], dict): v['loja'].pop('vantagem', None)
            for w in v.values(): anda(w)
        elif isinstance(v, list):
            for w in v: anda(w)
    anda(x); return x
def reservar(D, oferta, fone, nome='Cliente Teste'):
    return h.rpc(D, 'liquida_reservar', {'p_oferta': oferta, 'p_nome': nome, 'p_whatsapp': fone, 'p_quantidade': 1, 'p_obs': None, 'p_token': None}, None, 'sao-borja')

BASE = os.environ.get('BASE', 'tbase')      # BASE=tprod testa sobre um banco já com os scripts 79 a 84
D = 't85'; h.clone(D, BASE); seed.usuarios(D); seed.liquida(D, itaqui=True)
L = h.um(D, "select o.loja from ofertas o join lojas l on l.id=o.loja where l.cidade='sao-borja' and l.situacao='ativa' and _liq_vigente(o) group by o.loja having count(*)>=2 order by 1 limit 1")
L2 = h.um(D, "select o.loja from ofertas o join lojas l on l.id=o.loja where l.cidade='sao-borja' and l.situacao='ativa' and _liq_vigente(o) and o.loja<>'%s' group by o.loja order by 1 limit 1" % L)
h.sq(D, "insert into sessoes_loja(token_hash,loja) values (_hash('tokloja'),'%s')" % L)
ofs = h.um(D, "select string_agg(id::text, ',' order by id) from ofertas o where o.loja='%s' and _liq_vigente(o)" % L).split(',')
of2 = h.um(D, "select id from ofertas o where o.loja='%s' and _liq_vigente(o) order by id limit 1" % L2)
antes_v = vit(D); antes_l = h.rpc(D, 'loja_liquida', {'p_token': 'tokloja'}, None, 'sao-borja')['data']; antes_o = h.rpc(D, 'liquida_oferta', {'p_id': int(ofs[0]), 'p_token': None}, None, 'sao-borja')['data']

r = roda(D); c('aplica', r.startswith('Pronto') and 'ERROR' not in r, r)
r = roda(D, True); c('roda de novo (CRLF)', r.startswith('Pronto') and 'ERROR' not in r, r)
r = roda(D); c('roda de novo (LF)', r.startswith('Pronto') and 'ERROR' not in r, r)

# nada muda enquanto ninguém escolhe
dep_v = vit(D); c('vitrine igual, fora a chave nova', sem_vant(dep_v) == antes_v and all(o['loja'].get('vantagem', 0) is None for o in dep_v['ofertas']), '')
dep_l = h.rpc(D, 'loja_liquida', {'p_token': 'tokloja'}, None, 'sao-borja')['data']
c('painel da loja igual, com a lista de opções', sem_vant({k: v for k, v in dep_l.items() if k not in ('vantagem', 'vantagens')}) == antes_l and dep_l['vantagem'] is None and len(dep_l['vantagens']) == 6, (dep_l.get('vantagem'), dep_l.get('vantagens')))
dep_o = h.rpc(D, 'liquida_oferta', {'p_id': int(ofs[0]), 'p_token': None}, None, 'sao-borja')['data']; c('tela da oferta igual, fora a chave nova', sem_vant(dep_o) == antes_o, '')
r = reservar(D, int(of2), '55999990001'); c('reserva sem vantagem: fica vazia', not r['error'] and r['data'].get('vantagem', 0) is None, r)

# a loja escolhe
r = h.rpc(D, 'loja_vantagem', {'p_token': 'tokloja', 'p_vantagem': 'Brinde na retirada'}, None, 'sao-borja'); c('loja escolhe uma opção da lista', not r['error'], r)
r = h.rpc(D, 'loja_vantagem', {'p_token': 'tokloja', 'p_vantagem': 'Viagem para Paris'}, None, 'sao-borja'); c('fora da lista é recusado', r['error'] and 'lista' in str(r['error']), r)
r = h.rpc(D, 'loja_vantagem', {'p_token': 'token-errado', 'p_vantagem': 'Brinde na retirada'}, None, 'sao-borja'); c('sem a sessão da loja não muda', r['error'], r)
c('ficou gravada', h.um(D, "select vantagem from lojas where id='%s'" % L) == 'Brinde na retirada')
v = vit(D); minhas = [o for o in v['ofertas'] if o['loja']['id'] == L]; outras = [o for o in v['ofertas'] if o['loja']['id'] != L]
c('todas as ofertas da loja levam a vantagem', minhas and all(o['loja']['vantagem'] == 'Brinde na retirada' for o in minhas), [o['loja'] for o in minhas][:1])
c('as outras lojas seguem sem', outras and all(o['loja']['vantagem'] is None for o in outras), '')
o1 = h.rpc(D, 'liquida_oferta', {'p_id': int(ofs[0]), 'p_token': None}, None, 'sao-borja')['data']; c('tela da oferta leva a vantagem', o1['loja']['vantagem'] == 'Brinde na retirada', o1['loja'])
c('painel da loja mostra a escolhida', h.rpc(D, 'loja_liquida', {'p_token': 'tokloja'}, None, 'sao-borja')['data']['vantagem'] == 'Brinde na retirada')

# a reserva guarda a vantagem do momento
r1 = reservar(D, int(ofs[0]), '55999990002'); c('reserva leva a vantagem', not r1['error'] and r1['data']['vantagem'] == 'Brinde na retirada', r1)
h.rpc(D, 'loja_vantagem', {'p_token': 'tokloja', 'p_vantagem': 'Embrulho para presente'}, None, 'sao-borja')
r2 = reservar(D, int(ofs[1]), '55999990002'); c('reserva nova leva a vantagem nova', not r2['error'] and r2['data']['vantagem'] == 'Embrulho para presente', r2)
lr = h.rpc(D, 'loja_reservas', {'p_token': 'tokloja'}, None, 'sao-borja')['data']['reservas']; pv = {x['codigo']: x.get('vantagem') for x in lr}
c('a loja vê em cada reserva o que prometeu', pv.get(r1['data']['codigo']) == 'Brinde na retirada' and pv.get(r2['data']['codigo']) == 'Embrulho para presente', pv)
mr = h.rpc(D, 'liquida_reservas', {'p_chaves': [r1['data']['chave'], r2['data']['chave']]}, None, 'sao-borja')['data']
c('o cliente vê em Minhas reservas', sorted(x['vantagem'] for x in mr) == ['Brinde na retirada', 'Embrulho para presente'], mr)
r = h.rpc(D, 'loja_vantagem', {'p_token': 'tokloja', 'p_vantagem': ''}, None, 'sao-borja'); c('tirar a vantagem', not r['error'] and h.um(D, "select coalesce(vantagem,'(nada)') from lojas where id='%s'" % L) == '(nada)', r)
c('reserva antiga não muda quando a loja tira', h.um(D, "select vantagem from reservas where codigo='%s' and loja='%s'" % (r1['data']['codigo'], L)) == 'Brinde na retirada')
h.rpc(D, 'loja_vantagem', {'p_token': 'tokloja', 'p_vantagem': 'Troca facilitada'}, None, 'sao-borja')

# resumo do organizador
idr = h.um(D, "select id from reservas where codigo='%s' and loja='%s'" % (r1['data']['codigo'], L))
h.rpc(D, 'loja_reserva_situacao', {'p_token': 'tokloja', 'p_id': int(idr), 'p_acao': 'confirmar', 'p_motivo': None}, None, 'sao-borja')
r = h.rpc(D, 'loja_reserva_situacao', {'p_token': 'tokloja', 'p_id': int(idr), 'p_acao': 'retirada', 'p_motivo': None}, None, 'sao-borja'); c('loja marca a retirada', not r['error'], r)
a = h.rpc(D, 'adm_vantagens', {}, seed.ENT, 'sao-borja'); c('resumo: 1 loja, 2 reservas, 1 retirada', not a['error'] and a['data'] == {'lojas': 1, 'reservas': 2, 'retiradas': 1}, a)
# outra cidade não entra na conta
h.sq(D, "insert into lojas (codigo, nome, sigla, situacao, cidade, demo, vantagem) values ('ITA001','Bazar Itaqui','BIT','ativa','itaqui',true,'Brinde na retirada')")
ita = h.um(D, "select id from lojas where codigo='ITA001'")
o, e = h.sq(D, "insert into reservas (codigo, loja, nome, whatsapp, produto, preco, expira_em) values ('9999','%s','Fulano','55999990009','Produto de Itaqui',10, now()+interval '1 day')" % ita); c('reserva direta em outra cidade', 'ERROR' not in e, e)
c('a reserva direta também pegou a vantagem da loja', h.um(D, "select vantagem from reservas where codigo='9999'") == 'Brinde na retirada')
a2 = h.rpc(D, 'adm_vantagens', {}, seed.ENT, 'sao-borja'); c('resumo não conta outra cidade', a2['data'] == {'lojas': 1, 'reservas': 2, 'retiradas': 1}, a2)
a3 = h.rpc(D, 'adm_vantagens', {}, None, 'sao-borja'); c('resumo exige login', a3['error'], a3)
a4 = h.rpc(D, 'adm_vantagens', {}, seed.ADM, 'sao-borja'); c('plataforma também vê', not a4['error'] and a4['data']['reservas'] == 2, a4)

# função diferente do esperado: não altera nada
D2 = 't85x'; h.clone(D2, 'tbase')
h.sq(D2, "create or replace function public._reserva_json(r public.reservas, l public.lojas, p_loja boolean) returns jsonb language sql stable as $f$ select jsonb_build_object('id', r.id) $f$")
r = roda(D2); c('função diferente: para sem alterar', 'NADA FOI ALTERADO' in r and h.um(D2, "select count(*) from information_schema.columns where table_name in ('lojas','reservas') and column_name='vantagem'") == '0', r)
print(ok, 'ok,', bad, 'com problema')
