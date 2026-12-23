# Monta banco/81-tipo-da-edicao.sql: cabeçalho + conferência das funções (md5 antes/depois) + corpo81.sql.
import os
R=os.path.dirname(os.path.abspath(__file__)); corpo=open(os.path.join(R,'corpo81.sql'),encoding='utf-8').read()
F=[('_aberta','e edicoes','1a3e437e1f546d46c0e014683d92e544','174cca1263e60bf19d0019921e3898c4'),
   ('_ed_json','e edicoes','c4a21dac92b1d53d2a6da5afdf8b5e58','f97b9d5ecfbbd022e87b20f038cd16eb')]
cab='''-- =====================================================================
-- 81 - TIPO DA EDIÇÃO: CIRCUITO (CARIMBOS) OU LIQUIDA (VITRINE)
-- Rode DEPOIS do 79 (o 80 é só o de Itaqui; tanto faz a ordem).
-- O que faz:
--   Cada edição passa a ter um tipo.
--   * Circuito: como sempre, com carimbos, cupons e sorteio.
--   * Liquida: a edição acontece na vitrine de ofertas. Os carimbos
--     ficam sempre bloqueados e a data da edição é a data da vitrine
--     (mudou num lugar, muda no outro).
--   Ao criar uma edição nova, o painel pergunta o tipo. A edição atual
--   pode ter o tipo corrigido em Configuração enquanto não tiver carimbos.
--   Todas as edições que já existem ficam como Circuito; nada muda nelas.
-- Seguro: confere as funções antes; se alguma estiver diferente do
-- esperado, não altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text; n text;
begin
'''
for nome,args,antes,depois in F:
    cab+='''  select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '%s' and pg_get_function_identity_arguments(p.oid) = '%s';
  if v is null or v not in ('%s', '%s') then
    raise exception 'NADA FOI ALTERADO. A função %s está diferente do esperado. Avise antes de seguir.';
  end if;
'''%(nome,args,antes,depois,nome)
cab+='''  select md5(replace(p.prosrc, E'\\r', '')), pg_get_function_identity_arguments(p.oid) into v, n from pg_proc p join pg_namespace s on s.oid = p.pronamespace
   where s.nspname = 'public' and p.proname = 'adm_nova_edicao';
  if v is null or not ((n = 'p_nome text, p_d1 date, p_d2 date' and v = '230be1c55a06891bdbd4637a152743a7')
                    or (n = 'p_nome text, p_d1 date, p_d2 date, p_tipo text' and v = '53f363c44464c6599e43b8153da1344a')) then
    raise exception 'NADA FOI ALTERADO. A função adm_nova_edicao está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

'''
fim='''
commit;
select 'Pronto: as edições agora têm tipo (Circuito ou Liquida).' as resultado,
       (select string_agg(nome || ' = ' || tipo, ', ' order by id) from public.edicoes where atual) as edicoes_atuais;
'''
open(os.path.join(R,'..','..','banco','81-tipo-da-edicao.sql'),'w',encoding='utf-8',newline='\n').write(cab+corpo+fim)
