import sys, subprocess, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'liquida'))
import h, seed
ok=0; bad=0
def c(n, cond, x=''):
    global ok, bad
    if cond: ok+=1
    else: bad+=1; print('FALHOU', n, str(x)[:400])
def roda(D, crlf=False):
    sql=open(os.path.join(h.RAIZ,'banco','84-limite-relampago.sql'),encoding='utf-8').read()
    if crlf: sql=sql.replace('\n','\r\n')
    r=subprocess.run(['psql','-h','/tmp/pgt','-p','54329','-U','postgres','-v','ON_ERROR_STOP=1','-qAt',D],input=sql,capture_output=True,text=True)
    return r.stdout.strip()+' || '+r.stderr.strip()
D='t84'; h.clone(D,'tbase'); seed.usuarios(D); seed.liquida(D, itaqui=False)
r=roda(D); c('aplica', r.startswith('Pronto') and 'ERROR' not in r, r); r=roda(D,True); c('roda de novo (CRLF)', r.startswith('Pronto') and 'ERROR' not in r, r)
L=h.um(D,"select o.loja from ofertas o join lojas l on l.id=o.loja where l.cidade='sao-borja' and l.situacao='ativa' group by o.loja having count(*)>=3 order by 1 limit 1")
L2=h.um(D,"select o.loja from ofertas o join lojas l on l.id=o.loja where l.cidade='sao-borja' and l.situacao='ativa' and o.loja<>'%s' limit 1"%L)
h.sq(D,"update ofertas set relampago_inicio=null, relampago_fim=null; update ofertas set situacao='aprovada' where loja='%s'; insert into sessoes_loja(token_hash,loja) values (_hash('tokteste'),'%s')"%(L,L))
ids=h.um(D,"select string_agg(id::text,',' order by id) from ofertas where loja='%s'"%L).split(',')
def marca(i, ini, fim, extra=''):
    o,e=h.sq(D,"update ofertas set relampago_inicio=now()+interval '%s', relampago_fim=now()+interval '%s'%s where id=%s"%(ini,fim,extra,i)); return e
c('1ª relâmpago entra', 'ERROR' not in marca(ids[0],'-1 hour','5 hours'))
c('2ª relâmpago entra', 'ERROR' not in marca(ids[1],'0 hours','6 hours'))
e=marca(ids[2],'1 hour','4 hours'); c('3ª no mesmo horário é recusada', 'até 2 ofertas-relâmpago' in e, e)
c('3ª em horário que não cruza entra', 'ERROR' not in marca(ids[2],'7 hours','10 hours'))
h.sq(D,"update ofertas set relampago_inicio=null, relampago_fim=null where id=%s"%ids[2])
o,e=h.sq(D,"update ofertas set produto=produto||' x', relampago_inicio=relampago_inicio, relampago_fim=relampago_fim where id=%s"%ids[0]); c('editar outra coisa numa relâmpago existente passa', 'ERROR' not in e, e)
o,e=h.sq(D,"update ofertas set relampago_inicio=now()+interval '1 hour', relampago_fim=now()+interval '2 hours' where id=(select id from ofertas where loja='%s' limit 1)"%L2); c('outra loja não é afetada', 'ERROR' not in e, e)
# pela tela da loja (RPC)
def salvar(ini, fim):
    return h.rpc(D,'loja_oferta_salvar',{'p_token':'tokteste','p_id':None,'p_produto':'Produto relampago teste','p_segmento':'Brinquedos','p_preco_antes':100,'p_preco':80,'p_pagamento':None,'p_quantidade':None,'p_destaque':False,'p_relampago_inicio':ini,'p_relampago_fim':fim,'p_fotos':[],'p_tipo':'oferta','p_valida_ate':None,'p_pix_desconto':None},None,'sao-borja')
agora=h.um(D,"select to_char(now()+interval '10 minutes','YYYY-MM-DD\"T\"HH24:MI:SSOF')"); fim=h.um(D,"select to_char(now()+interval '3 hours','YYYY-MM-DD\"T\"HH24:MI:SSOF')")
r=salvar(agora,fim); c('pela loja: terceira é recusada com aviso claro', r['error'] and 'até 2 ofertas-relâmpago' in str(r['error']), r)
r=salvar(None,None); c('pela loja: oferta normal salva', not r['error'], r)
h.sq(D,"update ofertas set situacao='retirada' where id=%s"%ids[1])
r=salvar(agora,fim); c('retirada não conta: agora cabe mais uma', not r['error'], r)
h.sq(D,"alter table ofertas disable trigger oferta_relampago_limite; update ofertas set relampago_inicio=now()-interval '5 hours', relampago_fim=now()-interval '1 hour' where id=%s; alter table ofertas enable trigger oferta_relampago_limite"%ids[0])
e=marca(ids[2],'0 hours','2 hours'); c('relâmpago já terminada não conta', 'ERROR' not in e, e)
print(ok,'ok,',bad,'com problema')
