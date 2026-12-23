import sys, subprocess, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'liquida'))
import h, seed
ok=0; bad=0
def c(n, cond, x=''):
    global ok, bad
    if cond: ok+=1
    else: bad+=1; print('FALHOU', n, str(x)[:400])
def roda(D, crlf=False):
    sql=open(os.path.join(h.RAIZ,'banco','82-mais-categorias.sql'),encoding='utf-8').read()
    if crlf: sql=sql.replace('\n','\r\n')
    r=subprocess.run(['psql','-h','/tmp/pgt','-p','54329','-U','postgres','-v','ON_ERROR_STOP=1','-qAt',D],input=sql,capture_output=True,text=True)
    return r.stdout.strip()+' || '+r.stderr.strip()
for crlf in (False, True):
    D='t82'+('c' if crlf else ''); h.clone(D,'tbase'); seed.usuarios(D); seed.liquida(D, itaqui=False)
    v0=h.rpc(D,'liquida_vitrine',{'p_segmento':None,'p_busca':None,'p_ordem':'recentes','p_pagina':1,'p_token':None,'p_loja':None,'p_entrega':False},None,'sao-borja')['data']
    usados=set(h.um(D,"select string_agg(distinct o.segmento,'|') from ofertas o join lojas l on l.id=o.loja where _liq_vigente(o) and l.situacao='ativa' and l.cidade='sao-borja'").split('|'))
    r=roda(D,crlf); c('aplica', r.startswith('Pronto: 41 ramos de loja e 32 categorias') and 'ERROR' not in r, r)
    r=roda(D,not crlf); c('roda de novo', r.startswith('Pronto') and 'ERROR' not in r, r)
    v1=h.rpc(D,'liquida_vitrine',{'p_segmento':None,'p_busca':None,'p_ordem':'recentes','p_pagina':1,'p_token':None,'p_loja':None,'p_entrega':False},None,'sao-borja')['data']
    c('vitrine igual, fora os filtros', all(v0[k]==v1[k] for k in v0 if k!='segmentos') and set(v0)==set(v1), [k for k in v0 if v0[k]!=v1.get(k)])
    c('filtros só de categorias com oferta', set(v1['segmentos'])==(usados & set(h.um(D,"select array_to_string(_liq_segmentos(),'|')").split('|'))) and 0 < len(v1['segmentos']) < 32, (v1['segmentos'],usados))
    g=h.rpc(D,'adm_lojas_classe',{},seed.ENT,'sao-borja')['data']; c('painel recebe 41 ramos', len(g['segmentos'])==41 and g['segmentos'][-1]=='Outros', g['segmentos'])
    lid=g['lojas'][0]['id']
    r=h.rpc(D,'adm_loja_classificar',{'p_loja':lid,'p_segmento':'Padaria e confeitaria','p_associada':False},seed.ENT,'sao-borja'); c('aceita ramo novo', not r['error'], r)
    r=h.rpc(D,'adm_loja_classificar',{'p_loja':lid,'p_segmento':'Beleza e estética','p_associada':False},seed.ENT,'sao-borja'); c('aceita ramo antigo', not r['error'], r)
    r=h.rpc(D,'adm_loja_classificar',{'p_loja':lid,'p_segmento':'Ramo inventado','p_associada':False},seed.ENT,'sao-borja'); c('recusa ramo fora da lista', r['error'], r)
    a=h.rpc(D,'adm_liquida',{},seed.ENT,'sao-borja'); c('painel da Liquida abre', not a['error'], a['error'])
    oid=h.um(D,"select o.id from ofertas o join lojas l on l.id=o.loja where _liq_vigente(o) and l.situacao='ativa' and l.cidade='sao-borja' order by o.id limit 1")
    h.sq(D,"update ofertas set segmento='Cama, mesa e banho' where id=%s"%oid)
    v2=h.rpc(D,'liquida_vitrine',{'p_segmento':'Cama, mesa e banho','p_busca':None,'p_ordem':'recentes','p_pagina':1,'p_token':None,'p_loja':None,'p_entrega':False},None,'sao-borja')['data']
    c('categoria nova aparece no filtro e filtra', 'Cama, mesa e banho' in v2['segmentos'] and len(v2['ofertas'])==1, (v2['segmentos'],len(v2['ofertas'])))
D='t82x'; h.clone(D,'tbase'); h.sq(D,"create or replace function public._liq_segmentos() returns text[] language sql immutable as $f$ select array['A','Outros'] $f$")
r=roda(D); c('função diferente: para sem alterar', 'NADA FOI ALTERADO' in r and h.um(D,"select cardinality(_loja_segmentos())")=='17', r)
print(ok,'ok,',bad,'com problema')
