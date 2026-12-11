# Teste do script 56 no banco: estrutura, guarda, regra padrão igual a antes, variações de regra, trava.
# Uso: python3 t56.py   (monta os bancos de teste sozinho, a partir de t55g = produção depois do 55)
import subprocess, json, re, sys, os

SQL56 = '/tmp/56-regras-da-edicao.sql'
BASE = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def psql(db, *a, inp=None):
    return subprocess.run(BASE + ['-d', db] + list(a), input=inp, capture_output=True, text=True)
def cria(db, modelo):
    r = psql('postgres', '-c', 'drop database if exists %s' % db, '-c', 'create database %s template %s' % (db, modelo))
    if r.returncode: raise SystemExit(r.stderr)
def mk(db):
    def sq(q):
        r = psql(db, '-c', q)
        if r.returncode: raise SystemExit('PREPARO (%s): %s' % (db, r.stderr))
        return r.stdout.strip()
    def rpc(fn, args='', uid=None, cid=None):
        cab = "set role %s; select set_config('t.uid','%s',false) \\gset x_\n" % ('authenticated' if uid else 'anon', uid or '')
        if cid: cab += "select set_config('request.headers','{\"x-cidade\":\"%s\"}',false) \\gset y_\n" % cid
        r = psql(db, inp=cab + "select %s(%s);" % (fn, args))
        if r.returncode:
            m = re.search(r'ERROR:\s+(.*)', r.stderr); return {'erro': m.group(1) if m else r.stderr}
        t = r.stdout.strip().split('\n')[-1]
        try: return json.loads(t)
        except Exception: return t
    return sq, rpc

ok = 0; bad = 0
def chk(nome, cond, det=''):
    global ok, bad
    if cond: ok += 1
    else: bad += 1; print('FALHOU', nome, '|', str(det)[:400])
S = lambda o: json.dumps(o, ensure_ascii=False, sort_keys=True)
erro = lambda r: isinstance(r, dict) and 'erro' in r
def cnpj(base12):
    d = [int(c) for c in base12]
    for pesos in ([5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2], [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]):
        s = sum(a * b for a, b in zip(d, pesos)) % 11; d.append(0 if s < 2 else 11 - s)
    return ''.join(map(str, d))
ADM = '00000000-0000-0000-0000-0000000000a1'; ORG = '00000000-0000-0000-0000-0000000000f7'

def prepara(db):
    """Deixa o banco pronto para carimbar: lojas ativas, edição aberta, Itaqui com 4 lojas e edição própria, sessões."""
    sq, rpc = mk(db)
    sq("""update lojas set demo=false, situacao='ativa'; update clientes set demo=false, termo_em=coalesce(termo_em,now());
insert into equipe (usuario,papel) values ('%s','adm') on conflict do nothing;
insert into auth.users (id,email) values ('%s','acii@teste.com') on conflict do nothing;
insert into equipe (usuario,papel,entidade,cidade) values ('%s','organizador','ACII','itaqui') on conflict (usuario) do update set papel='organizador', entidade='ACII', cidade='itaqui';
update cidades set ativa=true, entidades='ACII' where id='itaqui';
delete from cupons; delete from carimbos; delete from leituras; delete from leitura_log;
update sorteios set cupom=null, sorteado_em=null; update premios set cupom=null, sorteado_em=null, entregue_em=null;
update edicoes set modo='aberto' where atual;
insert into edicoes (nome,d1,d2,modo,atual,cidade) values ('Itaqui 1',current_date,current_date,'aberto',true,'itaqui');""" % (ADM, ORG, ORG))
    for g in range(1, 5):
        sq("insert into lojas (nome,sigla,cnpj,codigo,situacao,cidade,responsavel,email,endereco) values ('Loja Itaqui %d','LI%d','%s','ITQ%d','ativa','itaqui','Resp','i%d@t.com','Rua X, 1')" % (g, g, cnpj('9000000%d0001' % g), g, g))
        sq("insert into sessoes_loja (token_hash,loja) select _hash('tk-itq%d'),id from lojas where codigo='ITQ%d'" % (g, g))
    sb = sq("select string_agg(id||'|'||codigo, ',' order by nome) from (select * from lojas where cidade='sao-borja' and situacao='ativa' and not teste order by nome limit 4) x").split(',')
    lojas_sb = []
    for i, x in enumerate(sb, 1):
        lid, cod = x.split('|'); lojas_sb.append(cod)
        sq("insert into sessoes_loja (token_hash,loja) values (_hash('tk-sb%d'),'%s')" % (i, lid))
    cli = sq("select string_agg(id::text, ',' order by criado_em, id) from (select * from clientes where not teste order by criado_em, id limit 3) x").split(',')
    for i, c in enumerate(cli, 1):
        sq("insert into sessoes_cliente (token_hash,cliente) values (_hash('ck%d'),'%s')" % (i, c))
    return sq, rpc, lojas_sb, cli

def carimba(sq, rpc, ck, cod, tk, tipo):
    """Cliente pede na loja e a loja confirma. Devolve (resposta do pedido, resposta da confirmação)."""
    sq("update leitura_log set criado_em = criado_em - interval '10 minutes'")      # tira o freio de 60 s entre lojas
    p = rpc('pedir_carimbo', "'%s','%s'" % (ck, cod))
    if erro(p): return p, None
    lid = sq("select r.id from leituras r join lojas l on l.id=r.loja join sessoes_cliente s on s.cliente=r.cliente where l.codigo='%s' and s.token_hash=_hash('%s')" % (cod, ck))
    return p, rpc('confirmar_leitura', "'%s',%s,'%s'" % (tk, lid, tipo))

# =========================== A. estrutura, reexecução e guarda ===========================
cria('t56a', 't56'); sq, rpc = mk('t56a')
chk('colunas da regra com o padrão de hoje', sq("select carimbos_por_cupom||'|'||visita_vale||'|'||limite_por_dia from edicoes where atual and cidade='sao-borja'") == '5|true|false')
chk('trava nova no banco', sq("select count(*) from pg_indexes where tablename='carimbos' and indexname='carimbos_um_por_periodo'") == '1')
chk('trava antiga saiu', sq("select count(*) from pg_constraint where conrelid='public.carimbos'::regclass and contype='u'") == '0')
chk('carimbos antigos com período vazio', sq("select count(*) from carimbos where periodo <> ''") == '0')
antes = sq("select count(*)||'|'||(select count(*) from cupons) from carimbos")
r = psql('t56a', '-f', SQL56); chk('rodar o 56 de novo não dá erro', r.returncode == 0 and 'Pronto' in r.stdout, r.stderr[-300:])
chk('rodar de novo não mexe nos dados', sq("select count(*)||'|'||(select count(*) from cupons) from carimbos") == antes)
chk('anon não chama adm_regras', erro(rpc('adm_regras', '4,true,false')))
chk('_periodo não é chamável de fora', erro(rpc('_periodo', "(select e from edicoes e limit 1)", uid=ADM)))

cria('t56x', 't55g'); sqx, _ = mk('t56x')
sqx("create or replace function public._cupom(p_edicao bigint, p_cliente uuid) returns void language plpgsql security definer set search_path = public as $$ begin null; end $$")
r = psql('t56x', '-f', SQL56)
chk('guarda recusa função diferente', r.returncode != 0 and 'NADA FOI ALTERADO' in r.stderr and '_cupom' in r.stderr, r.stderr[-300:])
chk('recusa não deixa nada pela metade', sqx("select count(*) from information_schema.columns where table_name='edicoes' and column_name='carimbos_por_cupom'") == '0')

cria('t56y', 'tprod'); psql('t56y', '-f', '/tmp/54-cidades.sql')
r = psql('t56y', '-f', SQL56)
chk('sem o 55, pede para rodar o 55', r.returncode != 0 and '55-cidades-papeis.sql' in r.stderr, r.stderr[-300:])

# colado com quebras de linha do Windows (CRLF): instala, e depois o arquivo normal ainda passa na guarda
cria('t56w', 't55g'); sqw, _ = mk('t56w')
open('/tmp/56-crlf.sql', 'w', encoding='utf-8', newline='').write(open(SQL56, encoding='utf-8').read().replace('\n', '\r\n')); os.chmod('/tmp/56-crlf.sql', 0o644)
r = psql('t56w', '-f', '/tmp/56-crlf.sql'); chk('56 em CRLF instala', r.returncode == 0 and 'Pronto' in r.stdout, r.stderr[-300:])
chk('funções ficaram com CR no texto', int(sqw("select count(*) from pg_proc where proname in ('_cupom','pedir_carimbo') and prosrc like '%'||chr(13)||'%'")) == 2)
r = psql('t56w', '-f', SQL56); chk('depois do CRLF, o arquivo normal roda de novo', r.returncode == 0 and 'Pronto' in r.stdout, r.stderr[-300:])
# produção com funções antigas em CRLF (54/55 colados do Windows): a guarda aceita
cria('t56v', 't55g'); sqv, _ = mk('t56v')
sqv("update pg_proc set prosrc = replace(prosrc, chr(10), chr(13)||chr(10)) where proname in ('_cupom','_ed_json','pedir_carimbo','confirmar_leitura','painel_loja','painel_adm','adm_nova_edicao') and pronamespace = 'public'::regnamespace")
r = psql('t56v', '-f', SQL56); chk('funções antigas em CRLF passam na guarda', r.returncode == 0 and 'Pronto' in r.stdout, r.stderr[-300:])

# =========================== B. regra padrão: tudo igual a antes do 56 ===========================
def roteiro(db):
    sq, rpc, L, C = prepara(db); out = []
    def passo(nome, v): out.append((nome, v))
    seq = [('ck1', 0, 'visita'), ('ck1', 0, 'compra'), ('ck1', 0, 'compra'), ('ck1', 1, 'compra'), ('ck1', 2, 'compra'), ('ck1', 3, 'visita'),
           ('ck2', 0, 'compra'), ('ck2', 0, 'visita'), ('ck2', 1, 'visita'), ('ck2', 2, 'visita'), ('ck2', 3, 'compra'), ('ck2', 1, 'compra'),
           ('ck3', 2, 'visita')]
    for ck, i, tipo in seq:
        p, c = carimba(sq, rpc, ck, L[i], 'tk-sb%d' % (i + 1), tipo); passo('%s %s %s' % (ck, i, tipo), [p, c])
    passo('carimbos', sq("select string_agg(s.token_hash||':'||l.codigo||':'||k.tipo, ',' order by k.id) from carimbos k join lojas l on l.id=k.loja join sessoes_cliente s on s.cliente=k.cliente"))
    passo('cupons', sq("select string_agg(s.token_hash||':'||q.numero, ',' order by q.numero) from cupons q join sessoes_cliente s on s.cliente=q.cliente"))
    def limpa(o):   # tira as 3 chaves novas da edição e os relógios; o resto tem de ser idêntico
        if isinstance(o, dict):
            return {k: ('t' if k in ('em', 'criado_em', 'agora', 'gerado_em', 'sorteado_em', 'ultimo', 'termo_em') and v else 'u' if k == 'id' and isinstance(v, str) else limpa(v))
                    for k, v in o.items() if k not in ('por_cupom', 'visita_vale', 'limite_dia', 'horas')}
        if isinstance(o, list): return [limpa(x) for x in o]
        return o
    for k in (1, 2, 3): passo('passaporte ck%d' % k, limpa(rpc('passaporte', "'ck%d'" % k)))
    passo('painel loja 1', limpa(rpc('painel_loja', "'tk-sb1'")))
    passo('painel adm', limpa(rpc('painel_adm', uid=ADM)))
    passo('crm', limpa(rpc('adm_crm', 'null,null,null,null', uid=ADM)))
    passo('resultados', limpa(rpc('adm_resultados', uid=ADM)))
    passo('boletim', limpa(rpc('loja_boletim', "'tk-sb1'")))
    r = rpc('adm_nova_edicao', "'Liquida 2027','2027-02-01','2027-02-02'", uid=ADM); passo('nova edição', r)
    passo('edições', sq("select string_agg(nome||':'||atual||':'||cidade, ',' order by id) from edicoes"))
    return out
cria('t56b0', 't55g'); cria('t56b1', 't56')
a = roteiro('t56b0'); b = roteiro('t56b1')
chk('roteiro com o mesmo número de passos', len(a) == len(b))
for (na, va), (nb, vb) in zip(a, b):
    chk('regra padrão igual a antes: ' + na, S(va) == S(vb), 'antes=%s | depois=%s' % (S(va)[:180], S(vb)[:180]))
chk('roteiro gerou cupons (teste não é vazio)', dict(b)['cupons'].count(':') >= 2, dict(b)['cupons'])
terc = [v for n_, v in b if n_ == 'ck1 0 compra'][1]
chk('terceiro pedido na mesma loja recusado com a frase de sempre', erro(terc[0]) and terc[0]['erro'].strip() == 'Você já tem os dois carimbos desta loja.', terc)
sqb, rpcb = mk('t56b1')
chk('nova edição de São Borja herda 5 / visita vale / por edição', sqb("select carimbos_por_cupom||'|'||visita_vale||'|'||limite_por_dia from edicoes where atual and cidade='sao-borja'") == '5|true|false')

# =========================== C. variações de regra (em Itaqui, edição sem carimbos) ===========================
cria('t56c', 't56'); sq, rpc, L, C = prepara('t56c')
ed = rpc('passaporte', "'ck1'", cid='itaqui')['edicao']
chk('edição de Itaqui nasce com a regra padrão', (ed['por_cupom'], ed['visita_vale'], ed['limite_dia']) == (5, True, False), ed)
chk('organizador não altera regras', erro(rpc('adm_regras', '3,false,false', uid=ORG)) and 'plataforma' in S(rpc('adm_regras', '3,false,false', uid=ORG)))
for args in ('2,true,false', '11,true,false', 'null,true,false', '5,null,false', '5,true,null'):
    chk('regra inválida recusada: ' + args, erro(rpc('adm_regras', args, uid=ADM, cid='itaqui')))
r = rpc('adm_regras', '3,false,false', uid=ADM, cid='itaqui'); chk('plataforma define 3 carimbos e visita sem valer', not erro(r), r)
ed = rpc('painel_loja', "'tk-itq1'")['edicao']; chk('loja de Itaqui recebe a regra nova', (ed['por_cupom'], ed['visita_vale'], ed['limite_dia']) == (3, False, False), ed)
ed = rpc('painel_adm', uid=ORG)['edicao']; chk('organizador vê a regra nova', (ed['por_cupom'], ed['visita_vale']) == (3, False), ed)
chk('São Borja continua com a regra dela', rpc('passaporte', "'ck1'")['edicao']['por_cupom'] == 5)
edI = sq("select id from edicoes where cidade='itaqui' and atual")
n = lambda q: int(sq(q))
p, c = carimba(sq, rpc, 'ck1', 'ITQ1', 'tk-itq1', 'visita')
chk('visita sem valer: loja confirma e devolve 0 carimbos', c is not None and not erro(c) and c['carimbos'] == 0, [p, c])
chk('visita fica registrada', n("select count(*) from carimbos where edicao=%s and tipo='visita'" % edI) == 1)
pl = rpc('painel_loja', "'tk-itq1'"); chk('boletim da loja conta a visita', pl['visitas'] == 1 and pl['compras'] == 0, [pl['visitas'], pl['compras']])
p, c = carimba(sq, rpc, 'ck1', 'ITQ1', 'tk-itq1', 'compra')
chk('depois da visita, a compra na mesma loja vale 1', c is not None and not erro(c) and c['carimbos'] == 1, [p, c])
p, c = carimba(sq, rpc, 'ck1', 'ITQ1', 'tk-itq1', 'compra')
chk('terceiro pedido: já tem o carimbo desta loja', erro(p) and 'Você já tem o carimbo desta loja.' in p['erro'], p)
p, c = carimba(sq, rpc, 'ck1', 'ITQ2', 'tk-itq2', 'compra')
chk('compra direta vale 1 (visita registrada junto)', c is not None and not erro(c) and c['carimbos'] == 1 and n("select count(*) from carimbos where edicao=%s" % edI) == 4, c)
chk('2 compras ainda não dão cupom', n("select count(*) from cupons where edicao=%s" % edI) == 0)
p, c = carimba(sq, rpc, 'ck1', 'ITQ3', 'tk-itq3', 'compra')
chk('3ª compra gera o cupom (3 por cupom)', n("select count(*) from cupons where edicao=%s" % edI) == 1, c)
p, c = carimba(sq, rpc, 'ck1', 'ITQ4', 'tk-itq4', 'visita')
chk('visita depois do cupom não gera cupom a mais', n("select count(*) from cupons where edicao=%s" % edI) == 1 and n("select count(*) from carimbos where edicao=%s" % edI) == 7)
pa = rpc('painel_adm', uid=ORG); cli = [x for x in pa['clientes'] if x['carimbos'] or x['cupons']]
chk('adm de Itaqui: participante com 3 carimbos que valem e 1 cupom', len(cli) == 1 and cli[0]['carimbos'] == 3 and cli[0]['cupons'] == 1, cli)
chk('totais do adm: 7 registros, 3 compras', pa['totais']['carimbos'] == 7 and pa['totais']['compras'] == 3, pa['totais'])
pp = rpc('passaporte', "'ck1'", cid='itaqui'); chk('passaporte traz visitas e compras e 1 cupom', len(pp['carimbos']) == 7 and len(pp['cupons']) == 1 and sum(1 for x in pp['carimbos'] if x['tipo'] == 'compra') == 3)
r = rpc('adm_regras', '5,true,false', uid=ADM, cid='itaqui'); chk('regras travadas depois do primeiro carimbo', erro(r) and 'já tem carimbos' in r['erro'], r)
chk('trava não mudou nada', sq("select carimbos_por_cupom||'|'||visita_vale from edicoes where id=%s" % edI) == '3|false')

# limite por dia, 4 carimbos por cupom, visita vale
r = rpc('adm_zerar_edicao', uid=ADM, cid='itaqui'); chk('plataforma zera a edição de Itaqui', not erro(r) and n("select count(*) from carimbos where edicao=%s" % edI) == 0, r)
r = rpc('adm_regras', '4,true,true', uid=ADM, cid='itaqui'); chk('depois de zerar, a regra volta a ser ajustável', not erro(r), r)
hoje = sq("select to_char(now() at time zone 'America/Sao_Paulo','YYYY-MM-DD')")
p, c = carimba(sq, rpc, 'ck2', 'ITQ1', 'tk-itq1', 'compra'); chk('por dia: visita + compra = 2 carimbos', c is not None and not erro(c) and c['carimbos'] == 2, [p, c])
chk('carimbos gravados com o dia', sq("select string_agg(distinct periodo, ',') from carimbos where edicao=%s" % edI) == hoje)
p, c = carimba(sq, rpc, 'ck2', 'ITQ1', 'tk-itq1', 'compra'); chk('por dia: terceiro pedido no mesmo dia recusado', erro(p) and 'Você já tem os dois carimbos desta loja hoje.' in p['erro'], p)
r = psql('t56c', '-c', "insert into carimbos (edicao,cliente,loja,tipo,periodo) select edicao,cliente,loja,tipo,periodo from carimbos where edicao=%s limit 1" % edI)
chk('banco recusa carimbo repetido no mesmo dia', r.returncode != 0 and 'carimbos_um_por_periodo' in r.stderr, r.stderr[-200:])
sq("update carimbos set periodo = to_char((now() at time zone 'America/Sao_Paulo') - interval '1 day','YYYY-MM-DD'), criado_em = criado_em - interval '1 day' where edicao=%s" % edI)
sq("update leitura_log set criado_em = criado_em - interval '1 day'")
p = rpc('pedir_carimbo', "'ck2','ITQ1'"); chk('no dia seguinte, a mesma loja aceita novo pedido', not erro(p), p)
pl = rpc('painel_loja', "'tk-itq1'"); chk('loja vê o pedido sem "já tem a visita" (é outro dia)', len(pl['leituras']) == 1 and pl['leituras'][0]['tem_visita'] is False, pl['leituras'])
lid = pl['leituras'][0]['id']; c = rpc('confirmar_leitura', "'tk-itq1',%s,'compra'" % lid)
chk('segundo dia: mais 2 carimbos', not erro(c) and c['carimbos'] == 2, c)
chk('4 carimbos = 1 cupom', n("select count(*) from cupons where edicao=%s" % edI) == 1 and n("select count(*) from carimbos where edicao=%s" % edI) == 4)
r = rpc('adm_nova_edicao', "'Itaqui 2','2027-03-01','2027-03-02'", uid=ADM, cid='itaqui')
chk('nova edição de Itaqui herda 4 / visita vale / por dia', sq("select nome||'|'||carimbos_por_cupom||'|'||visita_vale||'|'||limite_por_dia from edicoes where atual and cidade='itaqui'") == 'Itaqui 2|4|true|true', r)
chk('São Borja segue 5 / visita vale / por edição', sq("select carimbos_por_cupom||'|'||visita_vale||'|'||limite_por_dia from edicoes where atual and cidade='sao-borja'") == '5|true|false')
r = rpc('adm_regras', '6,false,true', uid=ADM, cid='itaqui'); chk('edição nova (sem carimbos) aceita regra', not erro(r), r)
sq("update edicoes set modo='aberto' where atual and cidade='itaqui'")
p, c = carimba(sq, rpc, 'ck3', 'ITQ2', 'tk-itq2', 'compra'); chk('visita sem valer + por dia: compra vale 1', c is not None and not erro(c) and c['carimbos'] == 1, [p, c])
p, c = carimba(sq, rpc, 'ck3', 'ITQ2', 'tk-itq2', 'compra'); chk('frase: já tem o carimbo desta loja hoje', erro(p) and 'Você já tem o carimbo desta loja hoje.' in p['erro'], p)
# São Borja, na mesma base, continua com a regra de sempre
p, c = carimba(sq, rpc, 'ck3', L[0], 'tk-sb1', 'compra'); chk('São Borja: visita + compra = 2', c is not None and not erro(c) and c['carimbos'] == 2, [p, c])
p, c = carimba(sq, rpc, 'ck3', L[0], 'tk-sb1', 'compra'); chk('São Borja: frase de sempre no terceiro pedido', erro(p) and p['erro'].strip() == 'Você já tem os dois carimbos desta loja.', p)
chk('carimbos de São Borja sem período (edição inteira)', sq("select coalesce(string_agg(distinct periodo, ','),'') from carimbos k join edicoes e on e.id=k.edicao where e.cidade='sao-borja'") == '')
# cidade sem edição
sq("delete from edicoes where cidade='itaqui'")
r = rpc('adm_regras', '5,true,false', uid=ADM, cid='itaqui'); chk('cidade sem edição: mensagem clara', erro(r) and 'ainda não tem edição' in r['erro'], r)
ed = rpc('painel_adm', uid=ORG)['edicao']; chk('sem edição, o painel devolve a regra vazia (o site usa o padrão)', ed.get('por_cupom') is None, ed)
print('%d ok, %d falhas' % (ok, bad))
