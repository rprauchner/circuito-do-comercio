import subprocess, json, re
BASE = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
DB='t57t'
def psql(db,*a,inp=None): return subprocess.run(BASE+['-d',db]+list(a),input=inp,capture_output=True,text=True)
r=psql('postgres','-c','drop database if exists '+DB,'-c','create database %s template t57'%DB); assert r.returncode==0,r.stderr
def sq(q):
    r=psql(DB,'-c',q)
    if r.returncode: raise SystemExit('PREPARO: '+r.stderr)
    return r.stdout.strip()
def rpc(fn,args='',uid=None,cid=None):
    cab="set role %s; select set_config('t.uid','%s',false) \\gset x_\n"%('authenticated' if uid else 'anon',uid or '')
    if cid: cab+="select set_config('request.headers','{\"x-cidade\":\"%s\"}',false) \\gset y_\n"%cid
    r=psql(DB,inp=cab+"select %s(%s);"%(fn,args))
    if r.returncode:
        m=re.search(r'ERROR:\s+(.*)',r.stderr); return {'erro':m.group(1) if m else r.stderr}
    t=r.stdout.strip().split('\n')[-1]
    try: return json.loads(t)
    except Exception: return t
ok=0; bad=0
def chk(n,c,d=''):
    global ok,bad
    if c: ok+=1
    else: bad+=1; print('FALHOU',n,'|',str(d)[:300])
S=lambda o: json.dumps(o,ensure_ascii=False); erro=lambda r: isinstance(r,dict) and 'erro' in r
ADM='00000000-0000-0000-0000-0000000000a1'; ORG='00000000-0000-0000-0000-0000000000f7'
sq("""update lojas set demo=false, situacao='ativa'; update clientes set demo=false;
insert into equipe (usuario,papel) values ('%s','adm') on conflict do nothing;
insert into auth.users (id,email) values ('%s','acii@teste.com') on conflict do nothing;
insert into equipe (usuario,papel,entidade,cidade) values ('%s','organizador','ACII','itaqui') on conflict (usuario) do update set papel='organizador', entidade='ACII', cidade='itaqui';
insert into lojas (nome,sigla,cnpj,codigo,situacao,cidade,responsavel,email,endereco) values ('Loja Itaqui 1','LI1','90000001000129','ITQ1','ativa','itaqui','Resp','i1@t.com','Rua X, 1');
insert into edicoes (nome,d1,d2,modo,atual,cidade) values ('Itaqui 1',current_date,current_date,'aberto',true,'itaqui');"""%(ADM,ORG,ORG))
LS=sq("select id from lojas where cidade='sao-borja' and not teste order by nome limit 1"); NS=sq("select nome from lojas where id='%s'"%LS); LI=sq("select id from lojas where codigo='ITQ1'")
sq("insert into loja_mensagens (loja,de,texto) values ('%s','loja','Mensagem reservada de São Borja'),('%s','loja','Mensagem de Itaqui')"%(LS,LI))
edS=sq("select id from edicoes where atual and cidade='sao-borja'")
sq("insert into premios (edicao,nome,loja,valor,situacao) values (%s,'Vale teste','%s',50,'aceito')"%(edS,LS)); PR=sq("select max(id) from premios")
sq("update premios set novo_nome='Outro', novo_valor=50, alteracao_em=now() where id=%s"%PR)
sq("insert into recados (titulo,texto,cidade) values ('Recado SB','Texto do recado','sao-borja')"); RC=sq("select max(id) from recados")
SO=sq("select coalesce((select id from sorteios where edicao=%s and cupom is null order by id limit 1)::text,'')"%edS)
if not SO:
    sq("insert into sorteios (edicao,ordem,qtd) values (%s,(select coalesce(max(ordem),0)+1 from sorteios where edicao=%s),1)"%(edS,edS)); SO=sq("select max(id) from sorteios")
SA=sq("select coalesce((select sorteio from sorteio_atas order by id limit 1)::text,'')")
sq("insert into loja_senha_pedidos (loja) values ('%s') on conflict do nothing"%LS)
# organizador de Itaqui contra dados de São Borja
chk('conversa de loja de outra cidade', erro(rpc('adm_conversa',"'%s'"%LS,uid=ORG)))
chk('mensagem de SB continua não lida', sq("select count(*) from loja_mensagens where loja='%s' and lida_em is null"%LS)=='1')
for fn,args in (('adm_experiencia_salvar',"'%s','x experiência',null"%LS),('adm_experiencia_es_salvar',"'%s','x'"%LS),('adm_experiencia_remover',"'%s'"%LS),('adm_loja_situacao',"'%s','desativada'"%LS),
                ('adm_dados_pedido',"'%s',false"%LS),('adm_senha_pedido_ignorar',"'%s'"%LS),('adm_premio_del',PR),('adm_premio_alteracao',"%s,true"%PR),('adm_recado_arquivar',RC)):
    chk('organizador barrado: '+fn, erro(rpc(fn,args,uid=ORG)), rpc(fn,args,uid=ORG))
chk('loja de SB segue ativa', sq("select situacao from lojas where id='%s'"%LS)=='ativa')
chk('item de SB segue lá, com o pedido de alteração', sq("select nome||'|'||(alteracao_em is not null) from premios where id=%s"%PR)=='Vale teste|true')
chk('recado de SB não arquivado', sq("select arquivado_em is null from recados where id=%s"%RC)=='t')
chk('pedido de senha de SB segue lá', sq("select count(*) from loja_senha_pedidos where loja='%s'"%LS)=='1')
rpc('adm_sorteio_del',SO,uid=ORG); chk('prêmio de SB não foi removido', sq("select count(*) from sorteios where id=%s"%SO)=='1')
if SA: chk('ata de SB não aparece para Itaqui', rpc('adm_sorteio_ata',SA,uid=ORG) in ('',None,'null'), rpc('adm_sorteio_ata',SA,uid=ORG))
r=rpc('adm_resultados',uid=ORG); chk('resultados de Itaqui: só loja de Itaqui', NS not in S(r) and 'Loja Itaqui 1' in S(r) and r['totais']['lojas_ativas']==1, S(r)[:300])
r=rpc('adm_resultados',uid=ADM); chk('resultados de SB: sem loja de Itaqui', 'Loja Itaqui' not in S(r) and r['totais']['lojas_ativas']==int(sq("select count(*) from lojas where cidade='sao-borja' and situacao='ativa' and not teste")), r['totais'])
r=rpc('adm_recados',uid=ORG); chk('recados de Itaqui: só a conversa de Itaqui', 'reservada' not in S(r) and 'Mensagem de Itaqui' in S(r) and r['novas']==1, S(r)[:400])
chk('contador de mensagens de Itaqui', str(rpc('adm_recados_novas',uid=ORG))=='1')
r=rpc('adm_recados',uid=ADM); chk('recados de SB: só as de SB', 'Mensagem de Itaqui' not in S(r) and 'reservada' in S(r) and r['novas']==1, S(r)[:300])
# plataforma continua fazendo tudo na cidade do painel
chk('adm lê conversa de SB', not erro(rpc('adm_conversa',"'%s'"%LS,uid=ADM)))
chk('adm não lê conversa de Itaqui pelo painel de SB', erro(rpc('adm_conversa',"'%s'"%LI,uid=ADM)))
chk('adm lê conversa de Itaqui pelo painel de Itaqui', not erro(rpc('adm_conversa',"'%s'"%LI,uid=ADM,cid='itaqui')))
chk('adm salva experiência em SB', not erro(rpc('adm_experiencia_salvar',"'%s','Café da casa',null"%LS,uid=ADM)))
chk('adm desativa e reativa loja de SB', not erro(rpc('adm_loja_situacao',"'%s','desativada'"%LS,uid=ADM)) and not erro(rpc('adm_loja_situacao',"'%s','ativa'"%LS,uid=ADM)))
_r=rpc('adm_premio_alteracao',"%s,true"%PR,uid=ADM); chk('adm aceita alteração do item', not erro(_r) and sq("select nome from premios where id=%s"%PR)=='Outro', [_r, sq("select nome from premios where id=%s"%PR)])
chk('adm remove item', not erro(rpc('adm_premio_del',PR,uid=ADM)) and sq("select count(*) from premios where id=%s"%PR)=='0')
chk('adm arquiva recado', not erro(rpc('adm_recado_arquivar',RC,uid=ADM)) and sq("select arquivado_em is not null from recados where id=%s"%RC)=='t')
chk('adm ignora pedido de senha', not erro(rpc('adm_senha_pedido_ignorar',"'%s'"%LS,uid=ADM)) and sq("select count(*) from loja_senha_pedidos where loja='%s'"%LS)=='0')
_r=rpc('adm_sorteio_del',SO,uid=ADM); chk('adm remove prêmio não sorteado', not erro(_r) and sq("select count(*) from sorteios where id=%s"%SO)=='0', [_r, sq("select id||'|'||edicao||'|'||coalesce(cupom::text,'-') from sorteios where id=%s"%SO)])
chk('organizador cuida da própria loja', not erro(rpc('adm_experiencia_salvar',"'%s','Chimarrão',null"%LI,uid=ORG)) and not erro(rpc('adm_conversa',"'%s'"%LI,uid=ORG)))
print('%d ok, %d falhas'%(ok,bad))
