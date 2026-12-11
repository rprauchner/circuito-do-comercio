# Testes do 60 (histórico de ações da administração). Base t60 = t59 + 60.
import subprocess, json
PS = ['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-qAt']
ok = falhas = 0
def chk(nome, cond, extra=''):
    global ok, falhas
    if cond: ok += 1
    else: falhas += 1; print('FALHOU:', nome, extra)
def sql(db, s):
    return subprocess.run(PS + ['-d', db], input=s, capture_output=True, text=True)
def um(db, s): return sql(db, s).stdout.strip()
ADM = '00000000-0000-0000-0000-0000000000a1'; ORG = '00000000-0000-0000-0000-0000000000e1'
def rpc(db, uid, chamada, hdr=None):
    s = "set role %s; select set_config('t.uid', '%s', false) \\gset x_\n" % ('authenticated' if uid else 'anon', uid or '')
    if hdr: s += "select set_config('request.headers', '%s', false) \\gset y_\n" % json.dumps(hdr)
    s += "select %s;" % chamada
    r = sql(db, s); return r.stdout.strip(), r.stderr
def novo(db, base='t60'):
    sql('postgres', 'drop database if exists %s' % db); r = sql('postgres', 'create database %s template %s' % (db, base)); assert r.returncode == 0, r.stderr

D = 't60x'; novo(D)
sql(D, "select tornar_adm('dono@teste.com'); insert into cidades (id, nome, uf, ativa) values ('itaqui', 'Itaqui', 'RS', true) on conflict do nothing;"
       "insert into equipe (usuario, papel, cidade) values ('%s', 'organizador', 'itaqui');"
       "insert into edicoes (nome, d1, d2, modo, atual, cidade) values ('Itaqui 2027', current_date + 1, current_date + 2, 'fechado', true, 'itaqui');" % ORG)

chk('instalar nao gera historico', um(D, 'select count(*) from historico') == '0')

# 1. adm altera a situação de uma loja
loja = um(D, "update lojas set cnpj = '11222333000181' where id = (select id from lojas where situacao = 'ativa' and cidade = 'sao-borja' order by codigo limit 1) returning id")
o, e = rpc(D, ADM, "adm_loja_situacao('%s', 'desativada')" % loja, {'x-cidade': 'sao-borja'})
h = json.loads(um(D, "select row_to_json(h) from historico h order by id desc limit 1") or 'null')
chk('alteracao registrada', h and h['tabela'] == 'lojas' and h['operacao'] == 'alterou', (h, e))
chk('antes e depois', h and h['dados'] == {'situacao': ['ativa', 'desativada']}, h and h['dados'])
chk('quem e onde', h and h['email'] == 'dono@teste.com' and h['papel'] == 'adm' and h['cidade'] == 'sao-borja', h)
chk('registro com codigo e nome', h and ' · ' in (h['registro'] or ''), h and h['registro'])

# 2. senha trocada pelo adm: registra a troca, nunca a senha
o, e = rpc(D, ADM, "adm_loja_senha('%s', 'novasenha1')" % loja)
h = json.loads(um(D, "select row_to_json(h) from historico h order by id desc limit 1"))
chk('troca de senha registrada sem conteudo', h['dados'] == {'senha': ['(anterior)', '(trocada)']}, (h['dados'], e))
chk('nada de hash no historico', um(D, "select count(*) from historico where dados::text ~ '[0-9a-f]{64}'") == '0')

# 4. ações de loja e cliente (sem administração) não entram
antes = um(D, 'select count(*) from historico')
cnpj = '11222333000181'
rpc(D, None, "entrar_loja('%s', 'errada')" % cnpj); rpc(D, None, "entrar_cliente('55900001001', '000000')")
chk('login de loja/cliente nao registra', um(D, 'select count(*) from historico') == antes)

# 5. zerar a edição: só quantidades, sem dados pessoais
sql(D, "insert into carimbos (edicao, cliente, loja, tipo) select e.id, c.id, l.id, 'visita' from edicoes e, (select id from clientes limit 3) c, (select id from lojas where cidade='sao-borja' limit 2) l where e.atual and e.cidade='sao-borja' on conflict do nothing")
n_car = um(D, "select count(*) from carimbos k join edicoes e on e.id = k.edicao where e.atual and e.cidade = 'sao-borja'")
o, e = rpc(D, ADM, "adm_zerar_edicao()")
lote = um(D, "select dados->>'quantidade' from historico where tabela = 'carimbos' and operacao = 'apagou' order by id desc limit 1")
chk('zerar registra a quantidade de carimbos', lote == n_car and int(n_car) > 0, (lote, n_car, e[-200:]))
chk('lote sem nomes nem telefones', um(D, "select count(*) from historico where tabela in ('carimbos','cupons','clientes') and (dados::text ~ '559' or registro ~ '559')") == '0')

# 3. regras e datas da edição
o, e = rpc(D, ADM, "adm_regras(4, false, true)")
h = json.loads(um(D, "select row_to_json(h) from historico h order by id desc limit 1"))
chk('regras registradas', h['tabela'] == 'edicoes' and h['dados'].get('carimbos_por_cupom') == [5, 4] and h['dados'].get('visita_vale') == [True, False], (h, e))

# 6. o histórico não muda
for c in ["update historico set email = 'x'", "delete from historico", "truncate historico"]:
    r = sql(D, c); chk('bloqueia: ' + c, 'não pode ser alterado' in r.stderr, r.stderr[-150:])

# 7. leitura: só a administração, e só a cidade do painel
o, e = rpc(D, None, "adm_historico()"); chk('anon nao le', 'permission denied' in e or 'restrito' in e, e[-150:])
o, e = rpc(D, None, "count(*) from historico"); chk('anon nao ve a tabela', 'permission denied' in e, e[-150:])
o, e = rpc(D, '00000000-0000-0000-0000-0000000000c1', "adm_historico()"); chk('usuario comum nao le', 'restrito' in e, e[-150:])
o, e = rpc(D, ADM, "adm_historico()", {'x-cidade': 'sao-borja'}); L = json.loads(o)['itens']
chk('adm le, mais recente primeiro', len(L) >= 4 and L[0]['id'] > L[-1]['id'], (len(L), e))
o, e = rpc(D, ADM, "adm_historico(%d, 2)" % L[0]['id'], {'x-cidade': 'sao-borja'}); L2 = json.loads(o)['itens']
chk('paginacao', len(L2) == 2 and L2[0]['id'] == L[1]['id'], L2)
o, e = rpc(D, ORG, "adm_historico()"); L3 = json.loads(o)['itens'] if o else None
chk('organizador de Itaqui nao ve Sao Borja', L3 == [], (o, e[-200:]))
rpc(D, ORG, "adm_datas(current_date + 3, current_date + 4, null, null)")
o, e = rpc(D, ORG, "adm_historico()"); L3 = json.loads(o)['itens']
chk('organizador ve a propria cidade', len(L3) >= 1 and all(x['tabela'] for x in L3) and L3[0]['email'] == 'acisb@teste.com', (L3, e[-200:]))

# 8. guardas
novo(D, 't59'); sql(D, "create or replace function _papel() returns text language plpgsql security definer as $$begin return null; end$$")
r = sql(D, open('/tmp/60.sql').read()); chk('recusa _papel diferente', 'NADA FOI ALTERADO' in r.stderr, r.stderr[-200:])
chk('nada criado na recusa', um(D, "select to_regclass('historico') is null") == 't')
novo(D, 't58'); r = sql(D, open('/tmp/60.sql').read()); chk('sem o 59 avisa', 'Rode antes o script 59' in r.stderr, r.stderr[-200:])
novo(D, 't59'); sql(D, "do $$declare d text; begin select pg_get_functiondef(p.oid) into d from pg_proc p where proname='_papel'; execute replace(d, E'\\n', E'\\r\\n'); end$$")
r = sql(D, open('/tmp/60.sql').read()); chk('aceita CRLF', 'Pronto' in r.stdout, r.stderr[-200:])
r = sql(D, open('/tmp/60.sql').read()); chk('roda de novo', 'Pronto' in r.stdout, r.stderr[-200:])
sql('postgres', 'drop database if exists %s' % D)
print('%d ok / %d falhas' % (ok, falhas))
