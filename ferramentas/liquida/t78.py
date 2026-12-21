# Script 78: os totais do painel da Liquida são só da cidade. Testa no banco local.
import h, seed, json, sys
S78 = h.ler('banco/78-liquida-totais-por-cidade.sql')
FNS = ('adm_liquida', 'adm_reservas', 'adm_vendas', 'adm_reservas_arquivo')
ok = 0; ruim = []
def c(nome, cond, det=''):
    global ok
    if cond: ok += 1
    else: ruim.append(nome + (' :: ' + str(det)[:300] if det != '' else ''))
def tudo(D, uid, cid): return {f: h.rpc(D, f, {}, uid, cid) for f in FNS}
def md5s(D): return h.um(D, "select string_agg(p.proname || '=' || md5(replace(p.prosrc, E'\\r', '')), ' ' order by p.proname) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in ('adm_liquida','adm_reservas','adm_vendas','adm_reservas_arquivo')")
ITAQUI = """
insert into lojas (codigo, nome, sigla, situacao, cidade, demo, liquida_termo_em) values ('ITA001', 'Bazar Itaqui', 'BIT', 'ativa', 'itaqui', true, now()), ('ITA002', 'Moda Itaqui', 'MIT', 'ativa', 'itaqui', true, now());
insert into ofertas (loja, produto, segmento, preco_antes, preco, quantidade, situacao, tipo) select id, 'Produto ' || nome, 'Moda', 100, 70, 5, 'aprovada', 'oferta' from lojas where cidade = 'itaqui';
insert into ofertas (loja, produto, segmento, preco_antes, preco, quantidade, situacao, tipo) select id, 'Pendente ' || nome, 'Moda', 100, 10, 5, 'pendente', 'oferta' from lojas where codigo = 'ITA001';
insert into oferta_contagem (oferta, tipo, n) select o.id, t.tipo, case t.tipo when 'ver' then 1000 when 'whatsapp' then 100 else 10 end from ofertas o join lojas l on l.id = o.loja and l.cidade = 'itaqui' cross join (values ('ver'), ('whatsapp'), ('rota')) t(tipo) where o.situacao = 'aprovada';
insert into oferta_vendas (oferta, loja, produto, preco, quantidade, baixou) select o.id, o.loja, o.produto, 70, 10, 10 from ofertas o join lojas l on l.id = o.loja and l.cidade = 'itaqui' where o.situacao = 'aprovada';
insert into reservas (codigo, oferta, loja, nome, whatsapp, produto, preco, quantidade, situacao, encerrado_em, expira_em) select 'I' || o.id, o.id, o.loja, 'Fulano', '55999990000', o.produto, 70, 1, 'retirada', now(), now() + interval '1 day' from ofertas o join lojas l on l.id = o.loja and l.cidade = 'itaqui' where o.situacao = 'aprovada';
insert into reservas (codigo, oferta, loja, nome, whatsapp, produto, preco, quantidade, situacao, expira_em) select 'P' || o.id, o.id, o.loja, 'Beltrano', '55999990001', o.produto, 70, 2, 'pedida', now() + interval '1 day' from ofertas o join lojas l on l.id = o.loja and l.codigo = 'ITA002' where o.situacao = 'aprovada';
"""
# 1) só São Borja com dados: o script não muda nenhum número
D = 't78b'; h.clone(D, 'tbase'); seed.usuarios(D); seed.liquida(D)
antes_sb = tudo(D, seed.ENT, 'sao-borja'); antes_adm = tudo(D, seed.ADM, 'sao-borja')
c('antes: sem erro', all(not v['error'] for v in antes_sb.values()), antes_sb)
o, e = h.sq(D, S78); c('78 roda sem erro', 'ERROR' not in e, e); c('78 diz Pronto', 'Pronto: o painel da Liquida soma só a cidade do painel' in o, o)
c('md5 depois confere com o guarda', md5s(D) == 'adm_liquida=f2e783abac5187c7ded0bef2d061f9f8 adm_reservas=45561a8f07952aaef9c6c3bef09048fb adm_reservas_arquivo=d3236cc538d6faf8242d9076fea5394c adm_vendas=171653d2ae67f12d949e1bd9dda4a1b8', md5s(D))
dep_sb = tudo(D, seed.ENT, 'sao-borja'); dep_adm = tudo(D, seed.ADM, 'sao-borja')
for f in FNS:
    c('SB igual antes e depois: ' + f, json.dumps(antes_sb[f], sort_keys=True) == json.dumps(dep_sb[f], sort_keys=True), (antes_sb[f], dep_sb[f]))
    c('ADM em SB igual antes e depois: ' + f, json.dumps(antes_adm[f], sort_keys=True) == json.dumps(dep_adm[f], sort_keys=True))
# 2) roda de novo: sem erro, nada muda
o, e = h.sq(D, S78); c('78 roda duas vezes', 'ERROR' not in e and 'Pronto' in o, e)
c('segunda rodada: iguais', json.dumps(tudo(D, seed.ENT, 'sao-borja'), sort_keys=True) == json.dumps(dep_sb, sort_keys=True))
# 3) entra Itaqui com dados: cada cidade vê só o seu
o, e = h.sq(D, ITAQUI); c('dados de Itaqui', 'ERROR' not in e, e)
sb = tudo(D, seed.ENT, 'sao-borja'); ita = tudo(D, seed.ITA, 'itaqui'); adm_ita = tudo(D, seed.ADM, 'itaqui'); adm_sb = tudo(D, seed.ADM, 'sao-borja')
for f in FNS:
    c('SB não muda com Itaqui no banco: ' + f, json.dumps(sb[f], sort_keys=True) == json.dumps(dep_sb[f], sort_keys=True), (sb[f], dep_sb[f]))
    c('ADM em SB = entidade de SB: ' + f, json.dumps(adm_sb[f], sort_keys=True) == json.dumps(sb[f], sort_keys=True))
    c('ADM em Itaqui = entidade de Itaqui: ' + f, json.dumps(adm_ita[f], sort_keys=True) == json.dumps(ita[f], sort_keys=True))
a = ita['adm_liquida']['data']; r = ita['adm_reservas']['data']; m = ita['adm_vendas']['data']; q = ita['adm_reservas_arquivo']['data']
c('Itaqui totais', a['totais'] == {'aprovadas': 2, 'pendentes': 1, 'lojas': 2, 'ver': 2000, 'whatsapp': 200, 'rota': 20}, a['totais'])
c('Itaqui totais = soma das lojas', a['totais']['ver'] == sum(l['ver'] for l in a['lojas']) and a['totais']['aprovadas'] == sum(l['aprovadas'] for l in a['lojas']) and a['totais']['pendentes'] == sum(l['pendentes'] for l in a['lojas']))
c('Itaqui reservas', (r['total'], r['retiradas'], float(r['valor_retirado']), r['aguardando'], r['confirmadas'], r['sem_resposta']) == (3, 2, 140.0, 1, 0, 0), r)
c('Itaqui reservas por loja', sorted((l['nome'], l['total']) for l in r['lojas']) == [('Bazar Itaqui', 1), ('Moda Itaqui', 2)], r['lojas'])
c('Itaqui vendas', (m['registros'], m['unidades'], float(m['valor']), float(m['reservas'])) == (2, 20, 1400.0, 140.0), m)
c('Itaqui vendas por loja só de Itaqui', sorted(l['nome'] for l in m['lojas']) == ['Bazar Itaqui', 'Moda Itaqui'], m['lojas'])
c('Itaqui últimos registros só de Itaqui', len(m['recentes']) == 2 and all('Itaqui' in x['loja'] for x in m['recentes']), m['recentes'])
c('Itaqui arquivo: desfechos', {k: v['n'] for k, v in q['desfechos'].items()} == {'comprada': 2, 'aberta': 1}, q['desfechos'])
c('Itaqui arquivo: lista só de Itaqui', len(q['reservas']) == 2 and all('Itaqui' in x['loja'] for x in q['reservas']), q['reservas'])
s = sb['adm_liquida']['data']
c('SB totais = soma das lojas', s['totais']['ver'] == sum(l['ver'] for l in s['lojas']) == 1044 and s['totais']['whatsapp'] == 66 and s['totais']['rota'] == 22, s['totais'])
c('SB vendas por loja sem Itaqui', not any('Itaqui' in l['nome'] for l in sb['adm_vendas']['data']['lojas']))
c('SB reservas total', sb['adm_reservas']['data']['total'] == 10 and float(sb['adm_vendas']['data']['valor']) == 1731.3, sb['adm_reservas']['data'])
# total do banco = soma das cidades
tot = int(h.um(D, "select sum(n) from oferta_contagem where tipo = 'ver'")); c('soma das cidades = total do banco', tot == s['totais']['ver'] + a['totais']['ver'], tot)
# últimos registros: com mais de 15 vendas na outra cidade, a cidade continua vendo os seus
h.sq(D, "insert into oferta_vendas (oferta, loja, produto, preco, quantidade, baixou, criado_em) select o.id, o.loja, o.produto, 1, 1, 1, now() + (g || ' seconds')::interval from ofertas o join lojas l on l.id = o.loja and l.cidade = 'sao-borja', generate_series(1, 20) g where o.produto = 'Boneca de pano'")
m2 = h.rpc(D, 'adm_vendas', {}, seed.ITA, 'itaqui')['data']; c('últimos registros de Itaqui não somem com 20 vendas novas em SB', len(m2['recentes']) == 2, m2['recentes'])
# 4) sem a correção, o problema existia (prova de que o teste enxerga a diferença)
D0 = 't78c'; h.clone(D0, 'tbase'); seed.usuarios(D0); seed.liquida(D0); h.sq(D0, ITAQUI)
v0 = h.rpc(D0, 'adm_vendas', {}, seed.ITA, 'itaqui')['data']; a0 = h.rpc(D0, 'adm_liquida', {}, seed.ITA, 'itaqui')['data']
c('antes da correção: Itaqui via lojas de SB no movimento', any(l['nome'] == 'Calçados' for l in v0['lojas']), v0['lojas'])
c('antes da correção: totais somavam as duas cidades', a0['totais']['ver'] == 3044, a0['totais'])
# 5) quem pode chamar
for f in FNS:
    r0 = h.rpc(D, f, {}, None, 'sao-borja'); c('anônimo não chama ' + f, r0['error'] is not None, r0)
h.sq(D, "insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000c9', 'ninguem@teste.com')")
r1 = h.rpc(D, 'adm_vendas', {}, '00000000-0000-0000-0000-0000000000c9', 'sao-borja'); c('usuário comum não chama', r1['error'] is not None, r1)
r2 = h.rpc(D, 'adm_vendas', {}, seed.ITA, 'sao-borja'); c('entidade de Itaqui pedindo São Borja não recebe São Borja', r2['error'] is not None or not any(l['nome'] == 'Calçados' for l in (r2['data'] or {}).get('lojas', [])), r2)
h.sq(D, "update modulos_cidade set ativo = false where cidade = 'itaqui'")
r3 = h.rpc(D, 'adm_liquida', {}, seed.ITA, 'itaqui'); c('cidade sem o módulo: entidade barrada', r3['error'] is not None and 'não está contratada' in r3['error']['message'], r3)
c('direitos: anon sem execute', h.um(D, "select bool_or(has_function_privilege('anon', p.oid, 'execute')) from pg_proc p where p.proname in ('adm_liquida','adm_reservas','adm_vendas','adm_reservas_arquivo')") == 'f')
c('direitos: authenticated com execute', h.um(D, "select bool_and(has_function_privilege('authenticated', p.oid, 'execute')) from pg_proc p where p.proname in ('adm_liquida','adm_reservas','adm_vendas','adm_reservas_arquivo')") == 't')
# 6) guarda: função diferente do esperado -> não altera nada
D2 = 't78d'; h.clone(D2, 'tbase')
h.sq(D2, "create or replace function public.adm_vendas() returns jsonb language plpgsql security definer set search_path to 'public' as $f$ begin return '{}'::jsonb; end $f$;")
m_antes = md5s(D2); o, e = h.sq(D2, S78)
c('guarda barra função alterada', 'NADA FOI ALTERADO' in e and 'adm_vendas' in e, e); c('guarda: nada mudou', md5s(D2) == m_antes, md5s(D2))
# 7) CRLF: o script colado com fim de linha do Windows funciona e pode rodar de novo; funções antigas gravadas com CRLF também passam
D3 = 't78e'; h.clone(D3, 'tbase'); S_crlf = S78.replace('\n', '\r\n')
o, e = h.sq(D3, S_crlf); c('78 em CRLF roda', 'ERROR' not in e and 'Pronto' in o, e)
o, e = h.sq(D3, S78); c('78 em LF depois do CRLF', 'ERROR' not in e and 'Pronto' in o, e)
o, e = h.sq(D3, S_crlf); c('78 em CRLF de novo', 'ERROR' not in e and 'Pronto' in o, e)
D4 = 't78f'; h.clone(D4, 'tbase'); velhas = '\n'.join(h.um('tbase', "select pg_get_functiondef('public.%s()'::regprocedure) || ';'" % f) for f in FNS).replace('\n', '\r\n')      # as funções como estavam antes do 78 (a base local fica no 77)
o, e = h.sq(D4, velhas); c('funções antigas regravadas em CRLF', 'ERROR' not in e, e)
c('prosrc antigo tem CR', h.um(D4, "select count(*) from pg_proc where proname = 'adm_vendas' and prosrc like E'%\\r%'") == '1')
o, e = h.sq(D4, S78); c('78 sobre funções antigas em CRLF', 'ERROR' not in e and 'Pronto' in o, e)
# 8) banco sem o 77: avisa e não altera
D5 = 't78g'; h.clone(D5, 'tbase'); h.sq(D5, 'drop function public.adm_origens()'); m5 = md5s(D5); o, e = h.sq(D5, S78)
c('sem o 77: avisa', 'Rode antes o script 77' in e, e); c('sem o 77: nada mudou', md5s(D5) == m5)
print('script 78: %d ok, %d com problema' % (ok, len(ruim)))
for x in ruim: print('  FALHOU', x)
