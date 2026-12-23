import sys, subprocess, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'liquida'))
import h, seed
ok=0; bad=0
def c(n, cond, x=''):
    global ok, bad
    if cond: ok+=1
    else: bad+=1; print('FALHOU', n, str(x)[:400])
def roda(D, arq, crlf=False):
    sql=open(os.path.join(h.RAIZ,'banco',arq),encoding='utf-8').read()
    if crlf: sql=sql.replace('\n','\r\n')
    r=subprocess.run(['psql','-h','/tmp/pgt','-p','54329','-U','postgres','-v','ON_ERROR_STOP=1','-qAt',D],input=sql,capture_output=True,text=True)
    return r.stdout.strip()+' || '+r.stderr.strip()
def vit(D, **k):
    a={'p_segmento':None,'p_busca':None,'p_ordem':'recentes','p_pagina':1,'p_token':None,'p_loja':None,'p_entrega':False}; a.update(k)
    return h.rpc(D,'liquida_vitrine',a,None,'sao-borja')['data']
D='t83'; h.clone(D,'tbase'); seed.usuarios(D); seed.liquida(D, itaqui=False)
r=roda(D,'83-vitrine-total.sql'); c('sem o 82: para sem alterar', 'NADA FOI ALTERADO' in r, r)
roda(D,'82-mais-categorias.sql')
# multiplica as ofertas para ter mais de uma página
cols=h.um(D,"select string_agg(quote_ident(column_name), ',') from information_schema.columns where table_name='ofertas' and column_name<>'id' and is_generated='NEVER' and identity_generation is null")
o,e=h.sq(D,"insert into ofertas (%s) select %s from ofertas, generate_series(1,12)"%(cols,cols)); c('cria ofertas de teste', not e.strip() or 'ERROR' not in e, e)
antes={k:vit(D,**k2) for k,k2 in (('tudo',{}),('p2',{'p_pagina':2}),('seg',{'p_segmento':'Brinquedos'}),('busca',{'p_busca':'tenis'}),('rod',{'p_ordem':'rodizio:abc'}))}
r=roda(D,'83-vitrine-total.sql'); c('aplica', r.startswith('Pronto') and 'ERROR' not in r, r)
r=roda(D,'83-vitrine-total.sql',True); c('roda de novo (CRLF)', r.startswith('Pronto') and 'ERROR' not in r, r)
dep={k:vit(D,**k2) for k,k2 in (('tudo',{}),('p2',{'p_pagina':2}),('seg',{'p_segmento':'Brinquedos'}),('busca',{'p_busca':'tenis'}),('rod',{'p_ordem':'rodizio:abc'}))}
for k in antes: c('resposta igual, fora o total: '+k, all(antes[k][x]==dep[k][x] for x in antes[k]) and set(dep[k])-set(antes[k])=={'total'}, [x for x in antes[k] if antes[k][x]!=dep[k].get(x)])
tot=int(h.um(D,"select count(*) from ofertas o join lojas l on l.id=o.loja where _liq_vigente(o) and l.situacao='ativa' and l.cidade='sao-borja' and not l.demo is distinct from not l.demo"))
c('total geral confere', dep['tudo']['total']==dep['tudo']['total_ofertas'] and dep['tudo']['total']>24, (dep['tudo']['total'],dep['tudo']['total_ofertas']))
c('página 2 informa o mesmo total', dep['p2']['total']==dep['tudo']['total'])
nb=int(h.um(D,"select count(*) from ofertas o join lojas l on l.id=o.loja where _liq_vigente(o) and l.situacao='ativa' and l.cidade='sao-borja' and o.segmento='Brinquedos'"))
c('total da categoria confere', dep['seg']['total']==nb and 0<nb<dep['tudo']['total'], (dep['seg']['total'],nb))
c('categoria sem oferta: total zero', vit(D,p_segmento='Livros')['total']==0)
c('página além do fim: sem erro', vit(D,p_pagina=99)['ofertas']==[])
print(ok,'ok,',bad,'com problema')
