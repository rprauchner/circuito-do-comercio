import subprocess, json, re, sys
DB=sys.argv[1]
PS=['runuser','-u','postgres','--','psql','-h','/tmp/pgt','-p','54329','-At','-d',DB,'-v','ON_ERROR_STOP=1']
def sq(q):
    r=subprocess.run(PS+['-c',q],capture_output=True,text=True)
    if r.returncode: raise SystemExit('PREPARO: '+r.stderr)
    return r.stdout.strip()
sq("update lojas set demo=false, situacao='ativa'; update clientes set demo=false, publicidade=true, publicidade_em=now(), termo_em=coalesce(termo_em,now()); insert into equipe (usuario,papel) values ('00000000-0000-0000-0000-0000000000a1','adm') on conflict do nothing; insert into equipe (usuario,papel,entidade,cidade) values ('00000000-0000-0000-0000-0000000000e1','entidade','ACISB','sao-borja') on conflict do nothing; insert into cliente_cidades (cliente,cidade) select id,'sao-borja' from clientes on conflict do nothing;")
ADM=sq("select usuario from equipe where papel='adm' limit 1")
ORG='00000000-0000-0000-0000-0000000000f7'
ENT=sq("select usuario from equipe where papel='entidade' limit 1")
def rpc(fn,args='',uid=None,cid=None):
    cab="set role %s; select set_config('t.uid','%s',false) \\gset x_\n"%('authenticated' if uid else 'anon',uid or '')
    if cid: cab+="select set_config('request.headers','{\"x-cidade\":\"%s\"}',false) \\gset y_\n"%cid
    r=subprocess.run(PS,input=cab+"select %s(%s);"%(fn,args),capture_output=True,text=True)
    if r.returncode:
        m=re.search(r'ERROR:\s+(.*)',r.stderr); return {'erro':m.group(1) if m else r.stderr}
    t=r.stdout.strip().split('\n')[-1]
    try: return json.loads(t)
    except Exception: return t
sq("""update cidades set ativa=true, entidades='ACII' where id='itaqui';
update edicoes set modo='aberto' where atual;
insert into auth.users (id,email) values ('%s','acii@teste.com') on conflict do nothing;
insert into equipe (usuario,papel,entidade,cidade) values ('%s','organizador','ACII','itaqui') on conflict (usuario) do update set papel='organizador', entidade='ACII', cidade='itaqui';
insert into lojas (nome,sigla,cnpj,codigo,situacao,cidade,responsavel,email,endereco) select 'Loja Itaqui '||g,'LI'||g,(array['90000001000129','90000002000173'])[g],'ITQ'||g,'ativa','itaqui','Resp','i'||g||'@t.com','Rua X, 1' from generate_series(1,2) g;
insert into edicoes (nome,d1,d2,modo,atual,cidade) values ('Itaqui 1',current_date,current_date,'aberto',true,'itaqui');
insert into sessoes_loja (token_hash,loja) select _hash('tk-itq1'),id from lojas where codigo='ITQ1';
insert into sessoes_cliente (token_hash,cliente) select _hash('ck-sb'),id from clientes where not teste and not demo order by criado_em limit 1;"""%(ORG,ORG))
SBL=sq("select id||'|'||codigo from lojas where cidade='sao-borja' and situacao='ativa' and not teste and not demo order by nome limit 1").split('|')
sq("insert into sessoes_loja (token_hash,loja) values (_hash('tk-sb'),'%s')"%SBL[0])
CLI=sq("select cliente from sessoes_cliente where token_hash=_hash('ck-sb')")
NSB=int(sq("select count(*) from clientes where not teste"))
ok=0; bad=0
def chk(nome,cond,det=''):
    global ok,bad
    if cond: ok+=1
    else: bad+=1; print('FALHOU',nome,'|',str(det)[:300])
S=lambda o: json.dumps(o,ensure_ascii=False)
# --- antes de qualquer movimento em Itaqui
pa=rpc('painel_adm',uid=ADM); chk('adm sem cabeçalho vê São Borja',S(pa).count('Natal 2026')>0 and 'Loja Itaqui' not in S(pa),S(pa)[:200])
pi=rpc('painel_adm',uid=ADM,cid='itaqui'); chk('adm escolhe Itaqui',"Itaqui 1" in S(pi) and 'Loja Itaqui 1' in S(pi) and 'Natal 2026' not in S(pi),S(pi)[:300])
po=rpc('painel_adm',uid=ORG); chk('organizador cai em Itaqui',"Itaqui 1" in S(po) and 'Natal 2026' not in S(po),S(po)[:300])
po2=rpc('painel_adm',uid=ORG,cid='sao-borja'); chk('organizador não troca de cidade pelo cabeçalho',S(po2)==S(po),S(po2)[:300])
chk('entidade de SB não entra no adm','erro' in rpc('painel_adm',uid=ENT))
pe=rpc('painel_entidade',uid=ENT,cid='itaqui'); chk('entidade SB presa a SB','Natal 2026' in S(pe),S(pe)[:200])
pe=rpc('painel_entidade',uid=ORG); chk('organizador vê painel da entidade de Itaqui','Itaqui 1' in S(pe),S(pe)[:200])
lp=rpc('lojas_publicas'); chk('lojas públicas SB',"Loja Itaqui" not in S(lp) and len(S(lp))>50)
lp=rpc('lojas_publicas',cid='itaqui'); chk('lojas públicas Itaqui',S(lp).count('Loja Itaqui')==2 and SBL[1] not in S(lp),S(lp)[:300])
lp=rpc('lojas_publicas',cid='nao-existe'); chk('cidade inválida cai em SB','Loja Itaqui' not in S(lp))
c=rpc('adm_crm',"null,null,null,null",uid=ORG); chk('CRM de Itaqui vazio no início',CLI not in S(c) and S(c).count('whatsapp')==0,S(c)[:300])
c=rpc('adm_contatos_autorizados',uid=ORG); chk('contatos de Itaqui vazios',S(c) in('[]','null') or len(c)==0,S(c)[:200])
c=rpc('adm_contatos_autorizados',uid=ADM); nca=len(c) if isinstance(c,list) else -1; chk('contatos SB continuam',nca>0,S(c)[:100])
# --- cliente de SB carimba em Itaqui lendo o QR (sem cabeçalho: vale a cidade da loja)
r=rpc('pedir_carimbo',"'ck-sb','ITQ1'"); chk('pedido em loja de Itaqui',not(isinstance(r,dict) and 'erro' in r),r)
ed_it=sq("select id from edicoes where cidade='itaqui' and atual")
chk('pedido ficou na edição de Itaqui',sq("select count(*) from leituras where edicao=%s and cliente='%s'"%(ed_it,CLI))=='1')
pl=rpc('painel_loja',"'tk-itq1'"); chk('loja de Itaqui vê o pedido e a edição dela','Itaqui 1' in S(pl),S(pl)[:300])
lid=sq("select id from leituras where edicao=%s limit 1"%ed_it)
r=rpc('confirmar_leitura',"'tk-sb',%s,'visita'"%lid); chk('loja de SB não confirma pedido de Itaqui',isinstance(r,dict) and 'erro' in r,r)
r=rpc('confirmar_leitura',"'tk-itq1',%s,'compra'"%lid); chk('loja de Itaqui confirma',not(isinstance(r,dict) and 'erro' in r),r)
chk('carimbo na edição de Itaqui',sq("select count(*) from carimbos where edicao=%s"%ed_it) in ('1','2'))
p=rpc('passaporte',"'ck-sb'",cid='itaqui'); chk('passaporte em /itaqui mostra edição e carimbo de Itaqui','Itaqui 1' in S(p) and 'Loja Itaqui 1' in S(p),S(p)[:300])
p=rpc('passaporte',"'ck-sb'"); chk('passaporte em SB não mostra carimbo de Itaqui','Natal 2026' in S(p) and 'Loja Itaqui' not in S(p),S(p)[:300])
chk('cliente consta nas duas cidades',sq("select count(*) from cliente_cidades where cliente='%s'"%CLI)=='2')
c=rpc('adm_crm',"null,null,null,null",uid=ORG); chk('CRM de Itaqui tem só esse cliente',S(c).count('"whatsapp"')==1,S(c)[:400])
pi=rpc('painel_adm',uid=ORG); pa2=rpc('painel_adm',uid=ADM)
chk('painel de SB igual a antes (menos relógios)',re.sub(r'"(agora|em|gerado_em)": "[^"]*"','',S(pa2))==re.sub(r'"(agora|em|gerado_em)": "[^"]*"','',S(pa)), 'mudou')
# --- regra dos 2 por loja vale por cidade; SB segue independente
r=rpc('pedir_carimbo',"'ck-sb','%s'"%SBL[1]); chk('mesmo cliente pede em SB',not(isinstance(r,dict) and 'erro' in r) or 'já tem' in S(r),r)
# --- plataforma x organizador
chk('organizador não cria edição','erro' in rpc('adm_nova_edicao',"'X 2','2027-01-01','2027-01-02'",uid=ORG))
chk('organizador não zera edição','erro' in rpc('adm_zerar_edicao',uid=ORG))
r=rpc('adm_modo',"'fechado'",uid=ORG); chk('organizador fecha a edição de Itaqui',sq("select modo from edicoes where cidade='itaqui' and atual")=='fechado' and sq("select modo from edicoes where cidade='sao-borja' and atual")=='aberto',r)
r=rpc('adm_nova_edicao',"'Itaqui 2','2027-03-01','2027-03-02'",uid=ADM,cid='itaqui')
chk('nova edição em Itaqui não mexe em SB',sq("select string_agg(nome,',' order by nome) from edicoes where atual")=='Itaqui 2,Natal 2026',sq("select string_agg(nome||':'||cidade||':'||atual,',') from edicoes"))
r=rpc('adm_recado_enviar',"'Aviso Itaqui','Texto do recado',null,false",uid=ORG)
chk('recado de Itaqui não chega em SB','Aviso Itaqui' not in S(rpc('loja_recados',"'tk-sb'")) and 'Aviso Itaqui' in S(rpc('loja_recados',"'tk-itq1'")),r)
r=rpc('adm_resultados',uid=ORG); chk('resultados de Itaqui sem lojas de SB',SBL[1] not in S(r) and not ('erro' in r if isinstance(r,dict) else False),S(r)[:200])
b=rpc('loja_boletim',"'tk-itq1'"); chk('boletim da loja de Itaqui',not(isinstance(b,dict) and 'erro' in b),b)
print('%d ok, %d falhas'%(ok,bad))
