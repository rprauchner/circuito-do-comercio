import subprocess, json, re
BASE = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def psql(db,*a,inp=None): return subprocess.run(BASE+['-d',db]+list(a),input=inp,capture_output=True,text=True)
def mk(db):
    def sq(q):
        r=psql(db,'-c',q)
        if r.returncode: raise SystemExit('PREPARO: '+r.stderr)
        return r.stdout.strip()
    def rpc(fn,args='',uid=None,cid=None):
        cab="set role %s; select set_config('t.uid','%s',false) \\gset x_\n"%('authenticated' if uid else 'anon',uid or '')
        if cid: cab+="select set_config('request.headers','{\"x-cidade\":\"%s\"}',false) \\gset y_\n"%cid
        r=psql(db,inp=cab+"select %s(%s);"%(fn,args))
        if r.returncode:
            m=re.search(r'ERROR:\s+(.*)',r.stderr); return {'erro':m.group(1) if m else r.stderr}
        t=r.stdout.strip().split('\n')[-1]
        try: return json.loads(t)
        except Exception: return t
    return sq,rpc
ok=0; bad=0
def chk(n,c,d=''):
    global ok,bad
    if c: ok+=1
    else: bad+=1; print('FALHOU',n,'|',str(d)[:400])
S=lambda o: json.dumps(o,ensure_ascii=False,sort_keys=True); erro=lambda r: isinstance(r,dict) and 'erro' in r
ADM='00000000-0000-0000-0000-0000000000a1'; ORG='00000000-0000-0000-0000-0000000000f7'; ENT='00000000-0000-0000-0000-0000000000e3'
PREP="""update lojas set demo=false, situacao='ativa'; update clientes set demo=false;
insert into equipe (usuario,papel) values ('%s','adm') on conflict do nothing;
insert into auth.users (id,email) values ('%s','acii@teste.com'),('%s','ent@teste.com') on conflict do nothing;
insert into equipe (usuario,papel,entidade,cidade) values ('%s','organizador','ACII','itaqui') on conflict (usuario) do update set papel='organizador', entidade='ACII', cidade='itaqui';
insert into equipe (usuario,papel,entidade,cidade) values ('%s','entidade','ACISB','sao-borja') on conflict (usuario) do update set papel='entidade', entidade='ACISB', cidade='sao-borja';
insert into edicoes (nome,d1,d2,modo,atual,cidade) values ('Itaqui 1',current_date,current_date,'aberto',true,'itaqui');"""%(ADM,ORG,ENT,ORG,ENT)
for db,mod in (('t58a','t57'),('t58b','t58')):
    r=psql('postgres','-c','drop database if exists '+db,'-c','create database %s template %s'%(db,mod)); assert r.returncode==0,r.stderr
    mk(db)[0](PREP)
sqa,rpca=mk('t58a'); sq,rpc=mk('t58b')
chk('há carimbos e cupons para comparar', int(sq("select count(*) from carimbos"))>20 and int(sq("select count(*) from cupons"))>0, sq("select count(*) from carimbos"))
LEIT=[('painel_adm',''),('adm_resultados',''),('adm_crm','null,null,null,null'),('adm_carimbos','null,null,null,null,null')]
def sem(o):
    if isinstance(o,dict): return {k:sem(v) for k,v in o.items() if k not in ('consulta','anteriores')}
    if isinstance(o,list): return [sem(x) for x in o]
    return o
antes={}
for fn,a in LEIT:
    x=rpca(fn,a,uid=ADM); y=rpc(fn,a,uid=ADM); antes[fn]=y
    chk('edição atual igual a antes do 58: '+fn, not erro(y) and S(sem(x))==S(sem(y)), S(y)[:200])
chk('painel avisa que não é consulta', antes['painel_adm'].get('consulta') is False)
NAT=sq("select id from edicoes where atual and cidade='sao-borja'")
r=rpc('adm_nova_edicao',"'Liquida 2027','2027-02-01','2027-02-02'",uid=ADM); chk('nova edição criada', not erro(r), r)
p=rpc('painel_adm',uid=ADM); chk('painel atual: edição nova, zerada', p['edicao']['nome']=='Liquida 2027' and p['totais']['carimbos']==0 and p['consulta'] is False, p['totais'])
chk('lista de anteriores traz o código da edição', [str(a.get('id')) for a in p['anteriores']]==[NAT], p['anteriores'])
MAPA={'painel_adm':('painel','{}'),'adm_resultados':('resultados','{}'),'adm_crm':('crm','{"p_busca":null,"p_segmento":null,"p_loja":null,"p_min":null}'),'adm_carimbos':('carimbos','{}')}
def tira(o):
    if isinstance(o,dict): return {k:tira(v) for k,v in o.items() if k not in ('consulta','anteriores','aberta','atual','modo')}
    if isinstance(o,list): return [tira(x) for x in o]
    return o
for fn,(oq,ar) in MAPA.items():
    y=rpc('adm_edicao',"%s,'%s','%s'::jsonb"%(NAT,oq,ar),uid=ADM)
    chk('consulta da edição encerrada = o que se via antes: '+fn, not erro(y) and S(tira(y))==S(tira(antes[fn])), 'consulta=%s | antes=%s'%(S(tira(y))[:160],S(tira(antes[fn]))[:160]))
y=rpc('adm_edicao',"%s,'painel'"%NAT,uid=ADM); chk('consulta marcada como consulta', y['consulta'] is True and y['edicao']['nome']!='Liquida 2027', y['edicao'])
lj=sq("select loja from carimbos where edicao=%s limit 1"%NAT)
y=rpc('adm_edicao',"%s,'carimbos','{\"p_loja\":\"%s\",\"p_tipo\":\"compra\"}'::jsonb"%(NAT,lj),uid=ADM); z=rpca('adm_carimbos',"'%s','compra',null,null,null"%lj,uid=ADM)
chk('filtros do relatório valem na consulta', not erro(y) and S(y)==S(z) and len(S(y))>20, S(y)[:200])
p2=rpc('painel_adm',uid=ADM); chk('depois da consulta, o painel normal segue na edição atual', p2['edicao']['nome']=='Liquida 2027' and p2['totais']['carimbos']==0)
chk('organizador de Itaqui não consulta edição de São Borja', erro(rpc('adm_edicao',"%s,'painel'"%NAT,uid=ORG)) and 'não encontrada' in S(rpc('adm_edicao',"%s,'painel'"%NAT,uid=ORG)))
chk('plataforma pelo painel de Itaqui não abre edição de São Borja', erro(rpc('adm_edicao',"%s,'resultados'"%NAT,uid=ADM,cid='itaqui')))
chk('entidade não consulta', erro(rpc('adm_edicao',"%s,'painel'"%NAT,uid=ENT)))
chk('sem login não consulta', erro(rpc('adm_edicao',"%s,'painel'"%NAT)))
chk('_ed_vista não é chamável de fora', erro(rpc('_ed_vista',uid=ADM)))
chk('edição inexistente', erro(rpc('adm_edicao',"999999,'painel'",uid=ADM)))
chk('pedido desconhecido é recusado', erro(rpc('adm_edicao',"%s,'outra'"%NAT,uid=ADM)))
e=rpc('painel_entidade',uid=ENT); chk('entidade segue vendo a edição atual', not erro(e) and S(e).count('Liquida 2027')>=1, S(e)[:200])
chk('consulta não altera nada', sq("select count(*)||'|'||(select count(*) from cupons)||'|'||(select count(*) from edicoes) from carimbos")==sqa("select count(*)||'|'||(select count(*) from cupons)||'|'||((select count(*) from edicoes)+1) from carimbos"))
print('%d ok, %d falhas'%(ok,bad))
