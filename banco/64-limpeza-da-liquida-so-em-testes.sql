-- =====================================================================
-- 64 - LIMPEZA DA LIQUIDA SÓ NO AMBIENTE DE TESTES
-- Rode DEPOIS do 63.
-- O que faz: "apagar todas as ofertas" e "apagar os registros de venda"
--   da Liquida passam a ser recusados pelo banco, a não ser que o banco
--   esteja marcado como ambiente de testes, e só para a administração da
--   plataforma. Antes, qualquer pessoa com painel de uma cidade conseguia
--   apagar as ofertas de todas as cidades.
-- Não muda mais nada da Liquida: ofertas, vitrine, vendas e relatórios
--   seguem iguais.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public._so_testes()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 63-zerar-so-em-testes.sql.';
  end if;
  for r in select * from (values
    ('adm_liquida_zerar','f54171e7dd9cacf61b855ba02a79bc35','d08702b96b4e1ed8ceda5fd1287030b7'),
    ('adm_vendas_zerar','23e8b420034f148df9e9c3da9c0ce864','6a9719373969875b361c5bc2659dc627')
  ) t(nome, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p where p.proname = r.nome;
    if v is null or v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

-- mensagem geral (serve para o Circuito e para a Liquida)
create or replace function _so_testes() returns void language plpgsql security definer set search_path = public as $f$
begin
  if not exists (select 1 from segredos where chave = 'ambiente' and valor = 'testes') then
    raise exception 'Esta limpeza só existe no ambiente de testes. No Circuito real, os dados não podem ser apagados em massa.';
  end if;
end $f$;
revoke all on function _so_testes() from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.adm_liquida_zerar()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_plataforma();      -- só a administração da plataforma
  perform _so_testes();          -- e só no ambiente de testes
  delete from ofertas;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_vendas_zerar()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_n int;
begin
  perform _so_plataforma();      -- só a administração da plataforma
  perform _so_testes();          -- e só no ambiente de testes
  with d as (delete from oferta_vendas returning 1) select count(*) into v_n from d;
  return v_n;
end $function$;

commit;

select 'Pronto: as limpezas da Liquida agora só funcionam em banco marcado como ambiente de testes.' as resultado;
