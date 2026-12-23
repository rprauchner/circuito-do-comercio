import sys, subprocess, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'liquida'))
import h, seed
ok=0; bad=0
def c(n, cond, x=''):
    global ok, bad
    if cond: ok+=1
    else: bad+=1; print('FALHOU', n, x)
def roda(D, crlf=False):
    sql=open(os.path.join(h.RAIZ,'banco','81-tipo-da-edicao.sql'),encoding='utf-8').read()
    if crlf: sql=sql.replace('\n','\r\n')
    r=subprocess.run(['psql','-h','/tmp/pgt','-p','54329','-U','postgres','-v','ON_ERROR_STOP=1','-qAt',D],input=sql,capture_output=True,text=True)
    return r.stdout.strip()+' || '+r.stderr.strip()
D='t81'; h.clone(D,'tbase'); seed.usuarios(D); seed.liquida(D, itaqui=False)
antes=h.rpc(D,'painel_adm',{},seed.ENT,'sao-borja')['data']['edicao']
r=roda(D); c('aplica', r.startswith('Pronto') and 'ERROR' not in r, r)
r=roda(D,True); c('roda de novo (CRLF)', r.startswith('Pronto') and 'ERROR' not in r, r)
e=h.rpc(D,'painel_adm',{},seed.ENT,'sao-borja')['data']['edicao']
c('edição existente fica Circuito e igual', e['tipo']=='circuito' and all(e[k]==antes[k] for k in antes), (e,antes))
c('carimbos seguem abertos como antes', e['aberta']==antes['aberta'])
n0=h.um(D,"select count(*) from carimbos")
# corrigir o tipo com carimbos: não pode
r=h.rpc(D,'adm_edicao_tipo',{'p_tipo':'liquida'},seed.ENT,'sao-borja'); c('edição com carimbos não muda de tipo', r['error'] and 'carimbos' in str(r['error']), r)
# nova edição Liquida
h.sq(D,"update liquida set d1='2027-01-25', d2='2027-01-30' where cidade='sao-borja'")
r=h.rpc(D,'adm_nova_edicao',{'p_nome':'Liquida','p_d1':'2027-01-24','p_d2':'2027-01-31'},seed.ENT,'sao-borja'); c('chamada antiga (sem tipo) ainda cria Circuito', not r['error'], r)
e=h.rpc(D,'painel_adm',{},seed.ENT,'sao-borja')['data']['edicao']; c('criada como circuito', e['tipo']=='circuito' and e['nome']=='Liquida', e)
c('carimbos antigos preservados', h.um(D,"select count(*) from carimbos")==n0)
# o caso dele: corrigir a edição criada por engano
r=h.rpc(D,'adm_edicao_tipo',{'p_tipo':'liquida'},seed.ENT,'sao-borja'); c('corrige para Liquida', not r['error'], r)
e=h.rpc(D,'painel_adm',{},seed.ENT,'sao-borja')['data']['edicao']
c('virou Liquida com as datas da vitrine', e['tipo']=='liquida' and e['d1']=='2027-01-25' and e['d2']=='2027-01-30' and e['modo']=='fechado' and e['aberta'] is False, e)
r=h.rpc(D,'adm_modo',{'p_modo':'aberto'},seed.ENT,'sao-borja'); e=h.rpc(D,'painel_adm',{},seed.ENT,'sao-borja')['data']['edicao']
c('Liquida não abre carimbos nem forçando', e['aberta'] is False and e['modo']=='fechado', (r,e))
r=h.rpc(D,'adm_datas',{'p_d1':'2027-01-26','p_d2':'2027-01-31','p_abre':'09:00','p_fecha':'18:00'},seed.ENT,'sao-borja')
c('data da edição leva a data da vitrine', h.um(D,"select d1||' '||d2 from liquida where cidade='sao-borja'")=='2027-01-26 2027-01-31' and h.um(D,"select coalesce(hora_abre::text,'nulo') from edicoes where atual and cidade='sao-borja'")=='nulo', r)
h.sq(D,"update liquida set d1='2027-01-25', d2='2027-01-30' where cidade='sao-borja'")
c('data da vitrine leva a data da edição', h.um(D,"select d1||' '||d2 from edicoes where atual and cidade='sao-borja'")=='2027-01-25 2027-01-30')
r=h.rpc(D,'adm_edicao_tipo',{'p_tipo':'circuito'},seed.ENT,'sao-borja'); e=h.rpc(D,'painel_adm',{},seed.ENT,'sao-borja')['data']['edicao']; c('volta para Circuito', e['tipo']=='circuito', e)
r=h.rpc(D,'adm_nova_edicao',{'p_nome':'Liquida 2','p_d1':'2027-02-01','p_d2':'2027-02-05','p_tipo':'liquida'},seed.ENT,'sao-borja'); e=h.rpc(D,'painel_adm',{},seed.ENT,'sao-borja')['data']['edicao']
c('nova edição já nasce Liquida e ajusta a vitrine', not r['error'] and e['tipo']=='liquida' and h.um(D,"select d1||' '||d2 from liquida where cidade='sao-borja'")=='2027-02-01 2027-02-05', (r,e))
r=h.rpc(D,'adm_nova_edicao',{'p_nome':'Outra','p_d1':'2027-03-01','p_d2':'2027-03-02','p_tipo':'xis'},seed.ENT,'sao-borja'); c('tipo inválido recusado', r['error'], r)
r=h.rpc(D,'adm_edicao_tipo',{'p_tipo':'circuito'},None,'sao-borja'); c('sem login não muda', r['error'], r)
# cidade sem o módulo
h.sq(D,"update modulos_cidade set ativo=false where cidade='sao-borja'")
r=h.rpc(D,'adm_nova_edicao',{'p_nome':'Liquida 3','p_d1':'2027-03-01','p_d2':'2027-03-02','p_tipo':'liquida'},seed.ENT,'sao-borja'); c('sem o módulo não cria edição Liquida', r['error'] and 'vitrine' in str(r['error']), r)
# função diferente do esperado: não altera nada
D2='t81x'; h.clone(D2,'tbase'); h.sq(D2,"create or replace function public._ed_json(e public.edicoes) returns jsonb language sql stable set search_path = public as $f$ select jsonb_build_object('id', e.id) $f$")
r=roda(D2); c('função diferente: para sem alterar', 'NADA FOI ALTERADO' in r and h.um(D2,"select count(*) from information_schema.columns where table_name='edicoes' and column_name='tipo'")=='0', r)
print(ok,'ok,',bad,'com problema')
