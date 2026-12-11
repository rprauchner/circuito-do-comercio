# Testes do 61 (entidade organizadora). Base t61 = t60 + 61.
import subprocess, json
PS = ['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-qAt']
ok = falhas = 0
def chk(nome, cond, extra=''):
    global ok, falhas
    if cond: ok += 1
    else: falhas += 1; print('FALHOU:', nome, extra)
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
def novo(db, base='t61'):
    sql('postgres', 'drop database if exists %s' % db); r = sql('postgres', 'create database %s template %s' % (db, base)); assert r.returncode == 0, r.stderr
def cad(**k):
    d = dict(razao_social='Sindicato do Comércio Varejista de São Borja', nome_fantasia='Sindilojas São Borja', cnpj='11.222.333/0001-81',
             endereco='Rua Exemplo, 100, Centro', telefone='(55) 3000-0000', email='contato@entidade.org.br', rep_nome='Maria Exemplo da Silva',
             rep_cargo='Presidente', rep_whatsapp='(55) 99000-0000', rep_email='presidencia@entidade.org.br', mandato_fim='2028-06-30',
             licenca_versao='1.0', licenca_aceite_em='2026-12-11', licenca_ate='2027-12-31', logo='data:image/png;base64,AAAA')
    d.update(k); return "adm_entidade_salvar('%s'::jsonb)" % json.dumps(d).replace("'", "''")

D = 't61x'; novo(D)
sql(D, "select tornar_adm('dono@teste.com'); update cidades set ativa = true where id = 'itaqui';"
       "insert into edicoes (nome, d1, d2, modo, atual, cidade) select 'Itaqui 2027', current_date + 1, current_date + 2, 'fechado', true, 'itaqui' where not exists (select 1 from edicoes where cidade = 'itaqui' and atual);")
o, e = rpc(D, ADM, "adm_organizador_add('acisb@teste.com', 'sao-borja', 'Entidade Teste')", 'sao-borja'); chk('adm cria acesso da entidade', e == '', e)
o, e = rpc(D, ADM, "adm_organizador_add('loja@teste.com', 'itaqui', 'Entidade Itaqui')", 'itaqui'); chk('acesso em Itaqui', e == '', e)

# 1. cadastro
o, e = rpc(D, ADM, "adm_entidade()", 'sao-borja'); j = J(o); chk('sem cadastro ainda', j and j['entidade'] is None and j['pode_editar'] is True, (o, e))
o, e = rpc(D, ADM, cad(cnpj='11.222.333/0001-99'), 'sao-borja'); chk('cnpj invalido recusado', 'CNPJ inválido' in e, e[-150:])
o, e = rpc(D, ADM, cad(rep_nome='Maria'), 'sao-borja'); chk('representante sem sobrenome recusado', 'representante' in e, e[-150:])
o, e = rpc(D, ADM, cad(licenca_ate='2026-01-01'), 'sao-borja'); chk('licenca com datas invertidas recusada', 'licença termina' in e, e[-150:])
o, e = rpc(D, ENT, cad()); chk('entidade nao se cadastra sozinha', 'plataforma' in e, e[-150:])
o, e = rpc(D, ADM, cad(), 'sao-borja'); chk('adm cadastra', e == '', e)
o, e = rpc(D, ENT, "adm_entidade()"); j = J(o)
chk('entidade le o proprio cadastro, sem editar', j and j['entidade']['nome_fantasia'] == 'Sindilojas São Borja' and j['pode_editar'] is False and j['acessos'] == 1, (o, e))
chk('nome vai para a cidade e para o acesso', um(D, "select entidades from cidades where id='sao-borja'") == 'Sindilojas São Borja' and um(D, "select entidade from equipe where usuario='%s'" % ENT) == 'Sindilojas São Borja')
h = J(um(D, "select dados from historico where tabela='entidades' order by id desc limit 1"))
chk('cadastro no historico, logo sem conteudo', h and h.get('logo') == '(imagem)' and h.get('cnpj') == '11222333000181', h)
o, e = rpc(D, ADM, cad(nome_fantasia='Sindilojas Itaqui'), 'itaqui'); chk('mesmo CNPJ em outra cidade: registro proprio', e == '' and um(D, 'select count(*) from entidades') == '2', e)
o, e = rpc(D, ITA, "adm_entidade()"); j = J(o); chk('Itaqui ve so o seu', j and j['entidade']['nome_fantasia'] == 'Sindilojas Itaqui' and j['cidade'] == 'itaqui', (o, e))
o, e = rpc(D, None, "adm_entidade()"); chk('anon nao le', 'permission denied' in e, e[-120:])
o, e = rpc(D, '00000000-0000-0000-0000-0000000000c1', "adm_entidade()"); chk('usuario comum nao le', 'restrito' in e, e[-120:])

# 2. o que a entidade pode e o que não pode
sql(D, "delete from carimbos; delete from cupons;")
o, e = rpc(D, ENT, "adm_regras(4, true, false)"); chk('entidade define regras', e == '' and um(D, "select carimbos_por_cupom from edicoes where atual and cidade='sao-borja'") == '4', e)
chk('regras de Itaqui intactas', um(D, "select carimbos_por_cupom from edicoes where atual and cidade='itaqui'") == '5')
o, e = rpc(D, ENT, "adm_nova_edicao('Dia das Mães 2027', '2027-05-07', '2027-05-08')")
chk('entidade cria edicao na sua cidade', e == '' and um(D, "select cidade||'/'||carimbos_por_cupom from edicoes where atual and nome='Dia das Mães 2027'") == 'sao-borja/4', e)
chk('edicao de Itaqui segue atual', um(D, "select count(*) from edicoes where atual and cidade='itaqui' and nome='Itaqui 2027'") == '1')
for f in ["adm_zerar_edicao()", "adm_apagar_demo()", "adm_equipe_del('%s')" % ADM, "adm_organizador_add('acisb@teste.com','itaqui','X')", "adm_cidade_ativa('itaqui', false)",
          "adm_entidade_situacao('ativa')", "adm_cidades()", "adm_entidade_senha('%s','12345678')" % ADM]:
    o, e = rpc(D, ENT, f); chk('entidade nao pode: ' + f.split('(')[0], 'plataforma' in e, e[-130:])

# 3. dados dos participantes: termo antigo fica reservado
ids = um(D, "select string_agg(id::text, ',') from (select c.id from clientes c join cliente_cidades k on k.cliente = c.id and k.cidade = 'sao-borja' where not c.teste order by c.nome limit 4) x").split(',')
sql(D, "update clientes set termo_versao = '3.0', publicidade = true where id in (select cliente from cliente_cidades where cidade = 'sao-borja');"
       "update clientes set termo_versao = '4.0' where id in ('%s', '%s');" % (ids[0], ids[1]))
novo_nome = um(D, "select nome from clientes where id = '%s'" % ids[0]); velho_nome = um(D, "select nome from clientes where id = '%s'" % ids[2]); velho_fone = um(D, "select whatsapp from clientes where id = '%s'" % ids[2])
e_id = um(D, "select id from edicoes where atual and cidade='sao-borja'"); l_id = um(D, "select id from lojas where cidade='sao-borja' and not teste limit 1")
sql(D, "insert into carimbos (edicao, cliente, loja, tipo) values (%s, '%s', '%s', 'visita'), (%s, '%s', '%s', 'visita');" % (e_id, ids[0], l_id, e_id, ids[2], l_id))
sql(D, "insert into cupons (edicao, numero, cliente) values (%s, 1, '%s');" % (e_id, ids[2]))
sql(D, "insert into sorteios (edicao, ordem, qtd, cupom, sorteado_em) select %s, 1, 1, id, now() from cupons where edicao = %s and numero = 1;" % (e_id, e_id))
o, e = rpc(D, ENT, "painel_adm()"); p = J(o); cs = (p or {}).get('clientes', [])
vis = [c for c in cs if c['whatsapp']]; res = [c for c in cs if not c['whatsapp']]
chk('entidade: termo novo aparece', len(vis) == 2 and any(c['nome'] == novo_nome for c in vis), (len(vis), e[-200:]))
chk('entidade: termo antigo reservado', len(res) >= 2 and all(c['nome'] == 'Participante (termo anterior)' for c in res), res[:1])
chk('entidade: nada do antigo vaza no painel', velho_fone not in o and velho_nome not in o.replace(json.dumps((p or {}).get('sorteios')), '').replace(json.dumps((p or {}).get('premios')), ''), '')
s1 = (p or {}).get('sorteios', [{}])[0].get('ganhador') or {}
chk('contemplado: nome visivel, contato reservado', s1.get('nome') == velho_nome and s1.get('whatsapp') is None, s1)
chk('cupons: titular do termo antigo reservado', (p or {}).get('cupons', [{}])[0].get('nome') == 'Participante (termo anterior)' and p['cupons'][0].get('whatsapp') is None, (p or {}).get('cupons'))
o, e = rpc(D, ADM, "painel_adm()", 'sao-borja'); pa = J(o)
chk('plataforma ve todos', pa and all(c['whatsapp'] for c in pa['clientes']) and velho_nome in o and pa['sorteios'][0]['ganhador']['whatsapp'] == velho_fone, e[-200:])
o, e = rpc(D, ENT, "adm_crm(null, null, null, null)"); L = J(o) or []
chk('crm da entidade', sum(1 for x in L if x['whatsapp']) == 2 and velho_fone not in o and velho_nome not in o, e[-200:])
busca = velho_nome.split()[0].replace("'", "''")
o, e = rpc(D, ENT, "adm_crm('%s', null, null, null)" % busca); chk('busca por nome nao revela o termo antigo', velho_nome not in o and all(x['nome'] != 'Participante (termo anterior)' for x in (J(o) or [])), o[:200])
o, e = rpc(D, ENT, "adm_crm('%s', null, null, null)" % velho_fone[-6:]); chk('busca por telefone nao revela', J(o) == [] or all(x['whatsapp'] for x in J(o)), o[:200])
o, e = rpc(D, ADM, "adm_crm('%s', null, null, null)" % busca, 'sao-borja'); chk('plataforma busca normalmente', velho_nome in o, o[:200])
o, e = rpc(D, ENT, "adm_carimbos(null, null, null, null, null)"); L = J(o) or []
chk('carimbos da entidade', len(L) == 2 and sorted(x['cliente'] for x in L) == sorted([novo_nome, 'Participante (termo anterior)']) and velho_fone not in o, o[:300])
o, e = rpc(D, ENT, "adm_contatos_autorizados()"); L = J(o) or []
chk('lembretes: so quem aceitou o termo novo', len(L) == 2 and velho_fone not in L, L)
o, e = rpc(D, ADM, "adm_contatos_autorizados()", 'sao-borja'); chk('lembretes da plataforma: todos', len(J(o) or []) > 2, o[:100])
o, e = rpc(D, ENT, "adm_alertas()"); chk('alertas sem vazar contato antigo', e == '' and velho_fone not in o, e[-200:])
o, e = rpc(D, ENT, "painel_entidade()"); pe = J(o); chk('entidade abre o painel do sorteio', pe and pe['entidade'] == 'Sindilojas São Borja' and pe['sorteios'][0]['ganhador']['nome'] == velho_nome, (o[:200], e))

# 4. suspensão
o, e = rpc(D, ADM, "adm_entidade_situacao('suspensa')", 'sao-borja'); chk('adm suspende', e == '', e)
for f in ["painel_adm()", "painel_entidade()", "adm_entidade()", "adm_historico()", "sortear(1)", "adm_regras(5, true, false)"]:
    o, e = rpc(D, ENT, f); chk('suspensa bloqueia: ' + f.split('(')[0], 'suspenso' in e, e[-130:])
o, e = rpc(D, ITA, "painel_adm()"); chk('Itaqui nao e afetada', e == '' and J(o), e[-150:])
o, e = rpc(D, ADM, "painel_adm()", 'sao-borja'); chk('plataforma segue normal', e == '' and J(o), e[-150:])
o, e = rpc(D, ADM, "adm_entidade()", 'sao-borja'); j = J(o); chk('cadastro mostra suspensa', j and j['entidade']['situacao'] == 'suspensa' and j['entidade']['suspensa_em'], o[:200])
h = J(um(D, "select dados from historico where tabela='entidades' order by id desc limit 1")); chk('suspensao no historico', h and h.get('situacao') == ['ativa', 'suspensa'], h)
o, e = rpc(D, ADM, "adm_entidade_situacao('ativa')", 'sao-borja'); o, e = rpc(D, ENT, "painel_adm()"); chk('reativada volta a entrar', e == '' and J(o), e[-150:])
o, e = rpc(D, None, "lojas_publicas()"); chk('site publico nao e afetado', e == '', e[-150:])

# 5. guardas
novo(D, 't60'); sql(D, "create or replace function adm_regras(p_por_cupom integer, p_visita_vale boolean, p_limite_dia boolean) returns void language plpgsql as $$begin null; end$$")
r = sql(D, open('/tmp/61.sql').read()); chk('recusa funcao diferente', 'NADA FOI ALTERADO' in r.stderr and 'adm_regras' in r.stderr, r.stderr[-200:])
chk('nada criado na recusa', um(D, "select to_regclass('entidades') is null") == 't')
novo(D, 't59'); r = sql(D, open('/tmp/61.sql').read()); chk('sem o 60 avisa', 'Rode antes o script 60' in r.stderr, r.stderr[-200:])
novo(D, 't60')
for f in ['painel_adm', 'adm_crm', '_papel']:
    sql(D, "do $$declare d text; begin select pg_get_functiondef(p.oid) into d from pg_proc p where proname='%s'; execute replace(d, E'\\n', E'\\r\\n'); end$$" % f)
r = sql(D, open('/tmp/61.sql').read()); chk('aceita CRLF', 'Pronto' in r.stdout, r.stderr[-200:])
r = sql(D, open('/tmp/61.sql').read()); chk('roda de novo', 'Pronto' in r.stdout, r.stderr[-200:])
sql('postgres', 'drop database if exists %s' % D)
print('%d ok / %d falhas' % (ok, falhas))
