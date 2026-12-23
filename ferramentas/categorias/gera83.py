# Monta banco/83-vitrine-total.sql: a vitrine passa a informar quantas ofertas o filtro atual tem.
# Parte da função liquida_vitrine como ficou depois do script 82 (banco de teste t82).
import os, subprocess, hashlib
R=os.path.dirname(os.path.abspath(__file__))
def psql(db,q): return subprocess.run(['psql','-h','/tmp/pgt','-p','54329','-U','postgres','-qAt',db,'-c',q],capture_output=True,text=True,check=True).stdout
def md5(s): return hashlib.md5(s.replace('\r','').encode()).hexdigest()
v=psql('t82',"select prosrc from pg_proc where proname='liquida_vitrine'").rstrip('\n'); antes=md5(v); assert antes=='2176155bc67ecb9bc62c6341936fb0e5', antes
def um(a,b):
    global v
    assert v.count(a)==1,(a,v.count(a)); v=v.replace(a,b)
um("        v_sem text;","        v_total int := 0;                                              -- quantas ofertas o filtro atual tem ao todo\n        v_sem text;")
um("(a.o).id) rn\n    from vez a","(a.o).id) rn, count(*) over () total\n    from vez a")
um("coalesce(bool_or(v_busca is not null and f.mx < v_nq), false)\n    into v_ofertas, v_parcial","coalesce(bool_or(v_busca is not null and f.mx < v_nq), false), coalesce(max(f.total), 0)\n    into v_ofertas, v_parcial, v_total")
um("'pagina', v_pag,","'pagina', v_pag, 'total', v_total,")
cab=psql('t82',"select pg_get_functiondef(oid) from pg_proc where proname='liquida_vitrine'"); cab=cab[:cab.index('AS $function$')]
s='''-- =====================================================================
-- 83 - VITRINE: TOTAL DE OFERTAS DO FILTRO
-- Rode depois do 82.
-- O que faz: a vitrine passa a informar quantas ofertas existem no
-- filtro que o cliente escolheu (categoria, busca, loja), para o botão
-- "Ver mais ofertas" mostrar quanto falta, como "24 de 130".
-- Não muda quais ofertas aparecem nem a ordem delas.
-- Seguro: confere a função antes; se estiver diferente do esperado,
-- não altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'liquida_vitrine'
     and pg_get_function_identity_arguments(p.oid) = 'p_segmento text, p_busca text, p_ordem text, p_pagina integer, p_token text, p_loja uuid, p_entrega boolean';
  if v is null or v not in ('%s', '%s') then
    raise exception 'NADA FOI ALTERADO. A função liquida_vitrine está diferente do esperado (o script 82 já foi rodado?). Avise antes de seguir.';
  end if;
end $conf$;

%sAS $function$%s$function$;

commit;
select 'Pronto: a vitrine informa o total de ofertas do filtro.' as resultado;
'''%(antes,md5(v),cab,v)
open(os.path.join(R,'..','..','banco','83-vitrine-total.sql'),'w',encoding='utf-8',newline='\n').write(s); print('ok')
