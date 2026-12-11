-- =====================================================================
-- 63 - ZERAR A EDIÇÃO SÓ NO AMBIENTE DE TESTES
-- Rode DEPOIS do 62.
-- O que faz: a ação "zerar carimbos, cupons e sorteios da edição" passa a
--   ser recusada pelo banco, a não ser que o banco esteja marcado como
--   ambiente de testes. No banco real ela deixa de existir: nem o painel
--   nem alguém com a senha do administrador consegue zerar uma edição.
-- O banco real NÃO deve ser marcado. A marca é feita só na homologação,
--   pelo arquivo homologacao/marcar-ambiente-de-testes.sql.
-- Seguro: confere a função antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  if to_regprocedure('public.adm_plataforma()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 62-visao-geral-da-plataforma.sql.';
  end if;
  select md5(replace(prosrc, E'\r', '')) into v from pg_proc where proname = 'adm_zerar_edicao';
  if v is null or v not in ('189a9114006e35b851b2b6579c62b786', 'e2b62e91ec9c87d1f42dc4437423b3f5') then
    raise exception 'NADA FOI ALTERADO. A função adm_zerar_edicao está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

create or replace function _so_testes() returns void language plpgsql security definer set search_path = public as $f$
begin
  if not exists (select 1 from segredos where chave = 'ambiente' and valor = 'testes') then
    raise exception 'Esta ação só existe no ambiente de testes. No Circuito real, uma edição não pode ser zerada.';
  end if;
end $f$;
revoke all on function _so_testes() from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.adm_zerar_edicao()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v bigint;
begin
  perform _so_plataforma();
  perform _so_testes();          -- no banco real, zerar a edição não existe
  select id into v from edicoes where atual and cidade = _cidade();
  update sorteios set cupom = null, sorteado_em = null where edicao = v;
  update premios set cupom = null, sorteado_em = null, entregue_em = null where edicao = v;
  delete from cupons where edicao = v;
  delete from carimbos where edicao = v;
  delete from leituras where edicao = v;
end $function$;

commit;

select 'Pronto: zerar a edição agora só funciona em banco marcado como ambiente de testes. Este banco está marcado como: '
       || coalesce((select valor from segredos where chave = 'ambiente'), 'REAL (não marcado)') as resultado;
