# Testa os freios do script 79 no banco t79 (cópia da base com o script aplicado).
import subprocess, json
PG=['psql','-h','/tmp/pgt','-p','54329','-U','postgres','-qAt','t79']
def q(sql):
    r=subprocess.run(PG+['-c',sql],capture_output=True,text=True)
    return (r.stdout.strip(), r.stderr.strip())
ok=0; ruim=0
def confere(nome,cond,extra=''):
    global ok,ruim
    if cond: ok+=1
    else: ruim+=1; print('FALHOU:',nome,extra)
loja=q("select id from lojas where cidade=(select cidade from edicoes where atual limit 1) and situacao='ativa' and not teste order by codigo limit 1")[0]
cid=q(f"select cidade from lojas where id='{loja}'")[0]
ed=q(f"select id from edicoes where atual and cidade='{cid}'")[0]
q(f"update edicoes set modo='aberto' where id={ed}")
tok=q(f"select _nova_sessao_loja('{loja}')")[0]
q(f"delete from carimbos where loja='{loja}'; delete from leituras where loja='{loja}'")
cl=q("select string_agg(id::text,',') from (select id from clientes where not teste order by id limit 12) x")[0].split(',')
confere('há clientes',len(cl)>=10,str(len(cl)))
def leitura(c):
    return q(f"insert into leituras (edicao,cliente,loja) values ({ed},'{c}','{loja}') on conflict (edicao,cliente,loja) do update set criado_em=now() returning id")[0].split('\n')[0]
def conf(i,tipo):
    o,e=q(f"set circuito.cidade='{cid}'; select confirmar_leitura('{tok}',{i},'{tipo}')")
    try: return json.loads(o.split('\n')[-1])
    except Exception: return {'erro':e or o}
# 1. seis clientes seguidos passam
for c in cl[:6]:
    r=conf(leitura(c),'visita'); confere('carimbo normal','carimbos' in r,str(r))
# 2. o sétimo espera
i7=leitura(cl[6]); r=conf(i7,'visita')
confere('rajada espera','espera' in r and 1<=r.get('segundos',0)<=60,str(r))
confere('texto da espera',r.get('espera','').startswith('Muitos carimbos seguidos. O próximo libera em '),str(r))
confere('pedido continua na tela',q(f"select count(*) from leituras where id={i7}")[0]=='1')
confere('nenhum carimbo do sétimo',q(f"select count(*) from carimbos where loja='{loja}' and cliente='{cl[6]}'")[0]=='0')
confere('registro do freio',q(f"select count(*) from freio_log where loja='{loja}' and tipo='rajada'")[0]=='1')
# 3. passado um minuto, libera
q(f"update carimbos set criado_em=criado_em - interval '2 minutes' where loja='{loja}'")
r=conf(i7,'visita'); confere('libera depois da espera','carimbos' in r,str(r))
# 4. cliente que já está sendo atendido (visita e depois compra) não conta contra ele mesmo
q(f"update carimbos set criado_em=criado_em - interval '2 minutes' where loja='{loja}'")
r=conf(leitura(cl[0]),'compra'); confere('compra do mesmo cliente',r.get('carimbos')==1,str(r))
# 5. muitas compras em uma hora: com 20 compras, a seguinte espera 30 s da anterior
q(f"delete from carimbos where loja='{loja}'; delete from freio_log")
q(f"insert into carimbos (edicao,cliente,loja,tipo,periodo,criado_em) select {ed}, '{cl[5]}', '{loja}', 'compra', 'p' || g, now() - interval '10 minutes' from generate_series(1,20) g")
n=q(f"select count(*) from carimbos where loja='{loja}' and tipo='compra'")[0]
confere('20 compras preparadas',n=='20',n)
r=conf(leitura(cl[0]),'compra'); confere('21a compra passa (anterior há 10 min)',r.get('carimbos')==2,str(r))
r=conf(leitura(cl[1]),'compra'); confere('22a compra espera 30 s','espera' in r and r.get('segundos',99)<=30,str(r))
confere('registro compras_hora',q("select count(*) from freio_log where tipo='compras_hora'")[0]=='1')
r=conf(leitura(cl[1]),'visita'); confere('visita não entra no freio de compras','carimbos' in r,str(r))
# 6. erros antigos continuam iguais
r=conf(999999,'visita'); confere('leitura inexistente','Leitura não encontrada' in r.get('erro',''),str(r))
r=conf(leitura(cl[1]),'visita'); confere('visita repetida','já tem o carimbo de visita' in r.get('erro',''),str(r))
# 7. consulta só para a plataforma
o,e=q("select adm_freios()"); confere('adm_freios exige acesso',o=='' and e!='',o[:80])
print('t79:',ok,'ok,',ruim,'com problema')
