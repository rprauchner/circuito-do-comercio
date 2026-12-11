# Testes do 66 (Liquida por cidade). Parte de t65: monta dados de São Borja, compara antes/depois, e depois testa outra cidade e o módulo.
import subprocess, json
PS = ['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-qAt']
ok = falhas = 0
def chk(nome, cond, extra=''):
    global ok, falhas
    if cond: ok += 1
    else: falhas += 1; print('FALHOU:', nome, str(extra)[:400])
def sql(db, s): return subprocess.run(PS + ['-d', db], input=s, capture_output=True, text=True)
def um(db, s): return sql(db, s).stdout.strip()
ADM = '00000000-0000-0000-0000-0000000000a1'; ENT = '00000000-0000-0000-0000-0000000000e1'; ITA = '00000000-0000-0000-0000-0000000000b1'
def rpc(db, uid, chamada, cidade=None):
    s = "set role %s; select set_config('t.uid', '%s', false) \\gset x_\n" % ('authenticated' if uid else 'anon', uid or '')
    if cidade: s += "select set_config('request.headers', '%s', false) \\gset y_\n" % json.dumps({'x-cidade': cidade})
    s += "select %s;" % chamada
    r = sql(db, s); return r.stdout.strip(), r.stderr
def J(o):
    try: return json.loads(o)
    except Exception: return None
def novo(db, base):
    sql('postgres', 'drop database if exists %s' % db); r = sql('postgres', 'create database %s template %s' % (db, base)); assert r.returncode == 0, r.stderr

D = 't66x'; novo(D, 't65')
sql(D, "select tornar_adm('dono@teste.com');")
lojas = um(D, "select string_agg(id::text, ',' order by codigo) from (select id, codigo from lojas where cidade = 'sao-borja' and situacao = 'ativa' order by codigo limit 3) x").split(',')
r = sql(D, """
update liquida set publica = true, todas_lojas = true where id = 1;
insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, situacao) values
 ('%s', 'Tecido de algodão estampado', 'Casa e decoração', 49.90, 29.90, 'Pix ou cartão', 10, 'aprovada'),
 ('%s', 'Tênis de corrida', 'Moda e calçados', 299.00, 199.00, '3x sem juros', 5, 'aprovada'),
 ('%s', 'Sandália de couro', 'Moda e calçados', 159.00, 99.00, 'Pix', 3, 'aprovada'),
 ('%s', 'Armação infantil', 'Outros', 400.00, 250.00, 'Pix', 2, 'pendente');
""" % (lojas[0], lojas[1], lojas[1], lojas[2]))
assert r.returncode == 0 and 'ERROR' not in r.stderr, r.stderr
of = um(D, "select string_agg(id::text, ',' order by id) from ofertas").split(',')
sql(D, "insert into oferta_avisos (oferta, texto) values (%s, 'Preço diferente na loja');" % of[0])

CONSULTAS = [  # (quem, chamada): tudo o que a Liquida mostra, em ordem fixa
  (None, "liquida_vitrine(null, null, 'preco', 1, null, null, null)"), (None, "liquida_vitrine('Moda e calçados', null, 'recentes', 1, null, null, null)"),
  (None, "liquida_vitrine(null, 'tenis', null, 1, null, null, null)"), (None, "liquida_vitrine(null, null, 'desconto', 1, null, '%s', null)" % lojas[1]),
  (None, "liquida_lojas(null)"), (None, "liquida_oferta(%s, null)" % of[1]), (None, "liquida_favoritas(array[%s]::bigint[], null)" % ','.join(of)),
  (ADM, "adm_liquida()"), (ADM, "adm_reservas()"), (ADM, "adm_vendas()"), (ADM, "adm_loja_ofertas('%s')" % lojas[1]), (ADM, "adm_oferta_historico(%s, null)" % of[0]),
]
def foto():
    out = []
    for quem, c in CONSULTAS:
        o, e = rpc(D, quem, c); out.append((c, J(o), e.strip()))
    return out
antes = foto()
chk('preparo: vitrine tem 3 ofertas', (antes[0][1] or {}).get('total_ofertas') == 3 and not antes[0][2], antes[0])
chk('preparo: painel responde', antes[7][1] is not None and not antes[7][2], antes[7][2])
tk = um(D, "select _token_loja('%s')" % lojas[2]) if um(D, "select to_regprocedure('public._token_loja(uuid)') is not null") == 't' else ''

r = sql(D, open('/tmp/66.sql').read()); chk('script roda', 'Pronto: Liquida por cidade' in r.stdout and 'ERROR' not in r.stderr, r.stderr[-300:])
r = sql(D, open('/tmp/66.sql').read()); chk('roda de novo', 'Pronto' in r.stdout and 'ERROR' not in r.stderr, r.stderr[-300:])
chk('configuracao atual ficou com Sao Borja', um(D, "select cidade||'/'||nome from liquida") == 'sao-borja/Liquida São Borja 2027')
depois = foto()
aj = (depois[7][1] or {}).get('ajustes', {})
chk('painel: a configuracao agora diz a cidade', aj.get('cidade') == 'sao-borja', aj)
if depois[7][1]: depois[7][1]['ajustes'].pop('cidade', None)
for a, d in zip(antes, depois):
    chk('Sao Borja igual antes e depois: ' + a[0][:44], a[1] == d[1] and a[2] == d[2], (a[2], d[2]))

# ---------- outra cidade ----------
sql(D, "update cidades set ativa = true where id = 'itaqui';"
       "insert into lojas (id, nome, sigla, cidade, situacao, codigo, demo, cnpj) select gen_random_uuid(), 'Loja de Itaqui', 'LI', 'itaqui', 'ativa', 'ITQ1', true, '' from lojas limit 1;")
li = um(D, "select id from lojas where cidade = 'itaqui' limit 1")
if not li:
    r = sql(D, "insert into lojas select (jsonb_populate_record(l, jsonb_build_object('id', gen_random_uuid(), 'cidade', 'itaqui', 'nome', 'Loja de Itaqui', 'codigo', 'ITQ1', 'cnpj', ''))).* from lojas l where cidade = 'sao-borja' limit 1;")
    li = um(D, "select id from lojas where cidade = 'itaqui' limit 1")
assert li, 'nao criou a loja de Itaqui: ' + r.stderr
sql(D, "insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, situacao) values ('%s', 'Erva-mate de Itaqui', 'Gastronomia', 30, 19.90, 'Pix', 20, 'aprovada');" % li)
oi = um(D, "select max(id) from ofertas")
r = sql(D, "insert into equipe (usuario, papel, entidade, cidade) values ('%s', 'organizador', 'Ent SB', 'sao-borja'), ('%s', 'organizador', 'Ent Itaqui', 'itaqui') on conflict (usuario) do update set papel = excluded.papel, entidade = excluded.entidade, cidade = excluded.cidade;" % (ENT, ITA))
assert 'ERROR' not in r.stderr, r.stderr

o, e = rpc(D, None, "liquida_vitrine(null, null, 'preco', 1, null, null, null)"); chk('Sao Borja nao ve a oferta de Itaqui', J(o) == antes[0][1], e)
o, e = rpc(D, None, "liquida_favoritas(array[%s]::bigint[], null)" % oi); chk('favorita de outra cidade nao aparece', J(o) == [], o[:120])
o, e = rpc(D, None, "liquida_oferta(%s, null)" % oi); chk('oferta de outra cidade nao abre', 'não encontrada' in e, e[-120:])
o, e = rpc(D, None, "liquida_reservar(%s, 'Fulano de Tal', '55999001122', 1, null, null)" % oi); chk('nao reserva oferta de outra cidade', 'ERROR' in e and um(D, 'select count(*) from reservas') == '0', e[-160:])
o, e = rpc(D, None, "liquida_vitrine(null, null, 'preco', 1, null, null, null)", 'itaqui'); j = J(o)
chk('Itaqui sem modulo: vitrine fechada', j and j.get('fechada') is True and 'Itaqui' in j.get('nome', ''), o[:200])
o, e = rpc(D, ITA, "adm_liquida()"); chk('entidade sem modulo nao abre o painel da Liquida', 'não está contratada' in e, e[-160:])
o, e = rpc(D, ITA, "adm_liquida_salvar('Liquida Itaqui', '2027-02-01', '2027-02-06', true, true, 3)"); chk('entidade sem modulo nao configura', 'não está contratada' in e, e[-160:])
o, e = rpc(D, ADM, "adm_liquida()", 'itaqui'); j = J(o); chk('plataforma abre o painel de Itaqui mesmo sem modulo', j is not None and not e, e[-200:])
chk('loja de Itaqui sem modulo nao participa', um(D, "select _liq_pode_loja(l) from lojas l where id = '%s'" % li) == 'f')
chk('loja de Sao Borja segue participando', um(D, "select _liq_pode_loja(l) from lojas l where id = '%s'" % lojas[0]) == 't')

# contrata o módulo em Itaqui
o, e = rpc(D, ADM, "adm_modulo_salvar('liquida', true)", 'itaqui'); chk('plataforma contrata o modulo', e == '', e)
o, e = rpc(D, None, "liquida_vitrine(null, null, 'preco', 1, null, null, null)", 'itaqui'); chk('com modulo, ainda fechada ate a entidade abrir', (J(o) or {}).get('fechada') is True, o[:120])
o, e = rpc(D, ITA, "adm_liquida_salvar('Liquida Itaqui', '2027-02-01', '2027-02-06', true, true, 3)"); chk('entidade configura a sua Liquida', e == '', e[-200:])
chk('duas configuracoes, uma por cidade', um(D, "select string_agg(cidade||':'||nome, ' | ' order by cidade) from liquida") == 'itaqui:Liquida Itaqui | sao-borja:Liquida São Borja 2027')
o, e = rpc(D, None, "liquida_vitrine(null, null, 'preco', 1, null, null, null)", 'itaqui'); j = J(o)
chk('vitrine de Itaqui: so a oferta de Itaqui', j and j.get('total_ofertas') == 1 and j.get('nome') == 'Liquida Itaqui' and 'Erva-mate' in o and 'Tênis' not in o, o[:200])
o, e = rpc(D, None, "liquida_lojas(null)", 'itaqui'); chk('lojas de Itaqui: so a de Itaqui', [x['nome'] for x in (J(o) or {}).get('lojas', [])] == ['Loja de Itaqui'], o[:200])
o, e = rpc(D, None, "liquida_vitrine(null, null, 'preco', 1, null, null, null)"); chk('Sao Borja continua igual', J(o) == antes[0][1], e)
o, e = rpc(D, None, "liquida_oferta(%s, null)" % oi, 'itaqui'); chk('oferta de Itaqui abre em Itaqui', (J(o) or {}).get('produto') == 'Erva-mate de Itaqui', (o[:100], e))
o, e = rpc(D, None, "liquida_reservar(%s, 'Fulano de Tal', '55999001122', 1, null, null)" % oi, 'itaqui'); chk('reserva em Itaqui funciona', e == '' and um(D, 'select count(*) from reservas') == '1', e[-200:])

# painel: cada entidade só mexe no que é da sua cidade
o, e = rpc(D, ITA, "adm_oferta_situacao(%s, 'retirada', 'teste de outra cidade')" % of[1]); chk('entidade nao retira oferta de outra cidade', 'não encontrada' in e and um(D, "select situacao from ofertas where id = %s" % of[1]) == 'aprovada', e[-120:])
o, e = rpc(D, ITA, "adm_oferta_grade(%s, array['P','M'], null)" % of[1]); chk('entidade nao muda grade de outra cidade', 'não encontrada' in e, e[-120:])
av = um(D, "select id from oferta_avisos limit 1"); rpc(D, ITA, "adm_aviso_resolver(%s)" % av); chk('entidade nao resolve aviso de outra cidade', um(D, "select resolvido_em is null from oferta_avisos where id = %s" % av) == 't')
rpc(D, ITA, "adm_loja_liquida('%s', true)" % lojas[2]); chk('entidade nao libera loja de outra cidade', um(D, "select liquida_teste from lojas where id = '%s'" % lojas[2]) == 'f')
o, e = rpc(D, ITA, "adm_oferta_historico(%s, null)" % of[0]); chk('entidade nao le historico de oferta de outra cidade', J(o) == [], o[:120])
o, e = rpc(D, ITA, "adm_oferta_situacao(%s, 'retirada', 'fim do estoque')" % oi); chk('entidade retira oferta da sua cidade', e == '' and um(D, "select situacao from ofertas where id = %s" % oi) == 'retirada', e[-120:])
o, e = rpc(D, ENT, "adm_oferta_situacao(%s, 'aprovada', null)" % of[3]); chk('entidade de Sao Borja aprova a sua', e == '' and um(D, "select situacao from ofertas where id = %s" % of[3]) == 'aprovada', e[-120:])
o, e = rpc(D, ITA, "adm_liquida()"); j = J(o); chk('painel de Itaqui nao traz ofertas de Sao Borja', j is not None and 'Tênis' not in o and 'Tecido' not in o, e[-150:])

# módulo vencido fecha tudo; São Borja não é afetada
rpc(D, ADM, "adm_modulo_salvar('liquida', true, '2026-01-01', '2026-06-30')", 'itaqui')
o, e = rpc(D, None, "liquida_vitrine(null, null, 'preco', 1, null, null, null)", 'itaqui'); chk('modulo vencido: vitrine fecha', (J(o) or {}).get('fechada') is True, o[:120])
o, e = rpc(D, ITA, "adm_liquida()"); chk('modulo vencido: painel da entidade fecha', 'não está contratada' in e, e[-120:])
o, e = rpc(D, None, "liquida_vitrine(null, null, 'preco', 1, null, null, null)"); chk('Sao Borja segue aberta', (J(o) or {}).get('total_ofertas') == 4, o[:120])
rpc(D, ADM, "adm_modulo_salvar('liquida', false)", 'sao-borja')
o, e = rpc(D, None, "liquida_vitrine(null, null, 'preco', 1, null, null, null)"); chk('desligar o modulo em Sao Borja fecha a vitrine', (J(o) or {}).get('fechada') is True, o[:120])
o, e = rpc(D, None, "liquida_evento(%s, 'ver')" % of[0]); chk('sem modulo nao conta visualizacao', um(D, "select count(*) from oferta_contagem") == '0')
rpc(D, ADM, "adm_modulo_salvar('liquida', true)", 'sao-borja')
o, e = rpc(D, None, "liquida_vitrine(null, null, 'preco', 1, null, null, null)"); chk('religar reabre, com os dados intactos', (J(o) or {}).get('total_ofertas') == 4, o[:120])

# ---------- guardas ----------
novo(D, 't65'); sql(D, "create or replace function adm_reservas() returns jsonb language plpgsql as $$begin return null; end$$")
r = sql(D, open('/tmp/66.sql').read()); chk('recusa funcao diferente', 'NADA FOI ALTERADO' in r.stderr and 'adm_reservas' in r.stderr, r.stderr[-200:])
chk('nada alterado na recusa', um(D, "select count(*) from information_schema.columns where table_name='liquida' and column_name='cidade'") == '0')
novo(D, 't64'); r = sql(D, open('/tmp/66.sql').read()); chk('sem o 65 avisa', 'Rode antes o script 65' in r.stderr, r.stderr[-200:])
novo(D, 't65')
for f in ['liquida_vitrine', 'adm_liquida', '_liq_quem']:
    sql(D, "do $$declare d text; begin select pg_get_functiondef(p.oid) into d from pg_proc p where proname='%s'; execute replace(d, E'\\n', E'\\r\\n'); end$$" % f)
r = sql(D, open('/tmp/66.sql').read()); chk('aceita CRLF', 'Pronto' in r.stdout, r.stderr[-200:])
sql('postgres', 'drop database if exists %s' % D)
print('%d ok / %d falhas' % (ok, falhas))
