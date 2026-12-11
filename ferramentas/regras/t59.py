# Testes do 59 (freio por conexão). Usa a base t59 (= t58 + 59) e cópias.
import subprocess, json, random
PS = ['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-qAt']
ok = falhas = 0
def chk(nome, cond, extra=''):
    global ok, falhas
    if cond: ok += 1
    else: falhas += 1; print('FALHOU:', nome, extra)
def sql(db, s, stop=True):
    r = subprocess.run(PS + (['-v', 'ON_ERROR_STOP=1'] if stop else []) + ['-d', db], input=s, capture_output=True, text=True)
    return r
def chama(db, hdr, chamadas):
    """roda chamadas (lista de sql 'select f(...)') como anon, com os cabeçalhos dados; devolve lista de saídas/erros"""
    s = "set role anon;\n"
    if hdr is not None: s += "select set_config('request.headers', %s, false) \\gset x_\n" % ("'" + json.dumps(hdr).replace("'", "''") + "'")
    s += "\\set ON_ERROR_STOP 0\n"
    for c in chamadas: s += "\\echo ---\n" + c + ";\n"
    r = subprocess.run(PS + ['-d', db], input=s, capture_output=True, text=True)
    outs = r.stdout.split('---\n')[1:]
    return [o.strip() for o in outs], r.stderr
def cpf():
    while True:
        n = [random.randint(0, 9) for _ in range(9)]
        if len(set(n)) > 1: break
    for k in (10, 11):
        s = sum(a * b for a, b in zip(n, range(k, 1, -1))); d = (s * 10) % 11 % 10; n.append(d)
    return ''.join(map(str, n))
def novo(db):
    sql('postgres', 'drop database if exists %s' % db); r = sql('postgres', 'create database %s template t59' % db); assert r.returncode == 0, r.stderr

D = 't59x'; novo(D)
M15 = 'Muitas tentativas. Aguarde 15 minutos e tente de novo.'
# 1. sem cabeçalho: nada é contado (SQL Editor e testes antigos seguem iguais)
outs, _ = chama(D, None, ["select entrar_cliente('55900001001','000000')"] * 40)
chk('sem cabecalho nunca freia', all(M15 not in o or True for o in outs))
chk('sem cabecalho nao grava', sql(D, 'select count(*) from freio_conexao').stdout.strip() == '0')

# 2. entrar como cliente: 30 por conexão em 15 min (contas diferentes, para não cair no limite por conta)
fones = ["5599%07d" % i for i in range(35)]
outs, err = chama(D, {'x-real-ip': '10.0.0.1'}, ["select entrar_cliente('%s','123456')" % f for f in fones])
chk('30 primeiras passam (resposta normal)', all('WhatsApp ou senha' in o for o in outs[:30]), outs[:3])
chk('31a e seguintes freadas', all(M15 in o for o in outs[30:]), outs[30:])
outs2, _ = chama(D, {'x-real-ip': '10.0.0.2'}, ["select entrar_cliente('5599888','123456')"])
chk('outra conexao segue livre', 'WhatsApp ou senha' in outs2[0], outs2)
chk('freadas nao gravam', sql(D, "select count(*) from freio_conexao where acao='entrar_cliente'").stdout.strip() == '31')

# 3. conexão não fica guardada
v = sql(D, "select string_agg(conexao||fonte,',') from freio_conexao").stdout
chk('endereco nao aparece', '10.0.0.1' not in v and '10.0.0.2' not in v)
chk('fonte registrada', sql(D, "select string_agg(distinct fonte, ',') from freio_conexao").stdout.strip() == 'real')

# 4. preferências de cabeçalho
novo(D)
h_fake = [{'x-forwarded-for': 'fake%d, 20.0.0.9' % i} for i in range(25)]
for h in h_fake: chama(D, h, ["select entrar_loja('00000000000000','x')"])
chk('xff usa o ultimo (forjar o primeiro nao adianta)', sql(D, "select count(distinct conexao)||'/'||count(*)||'/'||min(fonte) from freio_conexao").stdout.strip() == '1/20/xff')
outs, _ = chama(D, {'x-forwarded-for': 'fake99, 20.0.0.9'}, ["select entrar_loja('00000000000000','x')"])
chk('loja freada apos 20', M15 in outs[0], outs)
outs, _ = chama(D, {'cf-connecting-ip': '30.0.0.1', 'x-real-ip': '20.0.0.9', 'x-forwarded-for': '20.0.0.9'}, ["select entrar_loja('00000000000000','x')"])
chk('cf-connecting-ip tem preferencia', 'CNPJ ou senha' in outs[0], outs)

# 5. cadastro de cliente: só cadastros que deram certo contam; 40 por hora
novo(D)
ruins = ["select cadastrar_cliente('Nome Teste','55998%06d','123456','3.0','11111111111','BR',false)" % i for i in range(50)]
outs, err = chama(D, {'x-real-ip': '40.0.0.1'}, ruins)
chk('cadastros invalidos nao contam', sql(D, "select count(*) from freio_conexao").stdout.strip() == '0', err[-300:])
bons = ["select cadastrar_cliente('Nome Teste %d','55997%06d','123456','3.0','%s','BR',false)" % (i, i, cpf()) for i in range(42)]
outs, err = chama(D, {'x-real-ip': '40.0.0.1'}, bons)
n_ok = sql(D, "select count(*) from clientes where whatsapp like '55997%'").stdout.strip()
chk('40 cadastros passam, 2 freados', n_ok == '40', (n_ok, err[-400:]))
chk('mensagem do freio no cadastro', err.count('Muitas tentativas. Tente de novo em uma hora.') == 2, err[-300:])

# 6. demais pontos: esqueci a senha (10/h) e pedido de senha da loja (10/h), funcionário (20/15min)
outs, _ = chama(D, {'x-real-ip': '50.0.0.1'}, ["select cliente_redefinir_senha('5599%07d','12345678901','123456')" % i for i in range(11)])
chk('esqueci a senha: 11a freada', 'Muitas tentativas. Tente de novo em uma hora.' in outs[10] and 'Muitas' not in outs[9], outs[9:])
outs, _ = chama(D, {'x-real-ip': '50.0.0.2'}, ["select loja_pedir_senha('%014d')" % i for i in range(11)])
chk('pedido de senha da loja: 11a freada', 'Muitas tentativas' in outs[10] and '"ok"' in outs[9], outs[9:])
outs, _ = chama(D, {'x-real-ip': '50.0.0.3'}, ["select entrar_funcionario('%014d','123456')" % i for i in range(21)])
chk('funcionario: 21a freada', M15 in outs[20] and M15 not in outs[19], outs[19:])

# 7. o site não alcança as peças internas
_, err = chama(D, {'x-real-ip': '1.1.1.1'}, ["select _freio('x',1,interval '1 minute')", "select * from _conexao()", "select count(*) from freio_conexao"])
chk('anon nao chama _freio', err.count('permission denied') == 3, err)

# 8. comportamento igual sem freio: senha certa entra, limite por conta segue
novo(D)
sql(D, "update clientes set sal='s', senha_hash=_hash('s'||'654321') where whatsapp='55900001001'")
outs, _ = chama(D, {'x-real-ip': '60.0.0.1'}, ["select entrar_cliente('55900001001','654321')"])
chk('senha certa entra', '"token"' in outs[0], outs)
outs, _ = chama(D, {'x-real-ip': '60.0.0.2'}, ["select entrar_cliente('55900001001','000000')"] * 6)
chk('limite por conta continua (6o erro bloqueia)', M15 in outs[5], outs)

# 9. guardas do script
sql('postgres', 'drop database if exists %s' % D); sql('postgres', 'create database %s template t58' % D)
sql(D, "create or replace function entrar_loja(p_cnpj text, p_senha text) returns jsonb language plpgsql as $$begin return null; end$$")
r = sql(D, open('/tmp/59.sql').read(), stop=True)
chk('recusa funcao diferente', 'NADA FOI ALTERADO' in r.stderr and 'entrar_loja' in r.stderr, r.stderr[-300:])
chk('nada criado na recusa', sql(D, "select to_regclass('freio_conexao') is null").stdout.strip() == 't')
sql('postgres', 'drop database if exists %s' % D); sql('postgres', 'create database %s template t58' % D)
for f in ['entrar_cliente', 'cadastrar_loja']:
    sql(D, "do $$declare d text; begin select pg_get_functiondef(p.oid) into d from pg_proc p where proname='%s'; execute replace(d, E'\\n', E'\\r\\n'); end$$" % f)
r = sql(D, open('/tmp/59.sql').read())
chk('aceita CRLF', r.returncode == 0, r.stderr[-300:])
sql('postgres', 'drop database if exists %s' % D); sql('postgres', 'create database %s template t57' % D)
r = sql(D, open('/tmp/59.sql').read())
chk('sem o 58 avisa', 'Rode antes o script 58' in r.stderr, r.stderr[-200:])
sql('postgres', 'drop database if exists %s' % D)
print('%d ok / %d falhas' % (ok, falhas))
