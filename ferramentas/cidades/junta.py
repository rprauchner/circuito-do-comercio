import subprocess, re
def h(db,n):
    return subprocess.run(['runuser','-u','postgres','--','psql','-h','/tmp/pgt','-p','54329','-At','-d',db,'-c',"select md5(replace(prosrc,E'\\r','')) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where nspname='public' and proname='%s'"%n],capture_output=True,text=True).stdout.strip()
g=open('55g.sql',encoding='utf-8').read()
extra=''.join("    ('%s','%s','%s','%s',false),\n"%(n,a,h('tprod',n),h('tc2',n)) for n,a in (('_loj','p_token text'),('_so_adm',''),('_papel','')))
g=g.replace("  for r in select * from (values\n","  for r in select * from (values\n"+extra,1)
cab='''-- =====================================================================
-- 54 - VÁRIAS CIDADES NO MESMO BANCO (base + funções)
-- O que faz: cria o cadastro de cidades (São Borja ativa, Itaqui preparada e
--   desligada), liga lojas, edições, equipe e recados a uma cidade e faz as
--   funções respeitarem a cidade. Para São Borja nada muda.
-- Seguro: confere antes se as funções instaladas são as esperadas. Se alguma
--   estiver diferente, para com um aviso e NÃO altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

'''
fim='''
update public.cidades set entidades = 'ACII' where id = 'itaqui' and coalesce(entidades, '') = '';

commit;

select 'Pronto: ' || (select count(*) from public.cidades) || ' cidades, '
    || (select count(*) from public.lojas where cidade = 'sao-borja') || ' lojas e '
    || (select count(*) from public.cliente_cidades where cidade = 'sao-borja') || ' participantes em São Borja.' as resultado;
'''
partes=[g]+[open(f,encoding='utf-8').read() for f in ('54-cidades-base.sql','55a.sql','55b.sql')]
for p in partes[1:]: assert not re.search(r'^\s*(begin|commit)\s*;',p,flags=re.M|re.I)
open('../banco/54-cidades.sql','w',encoding='utf-8',newline='\n').write(cab+'\n\n'.join(partes)+fim)
