-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Nomes das entidades no comprovante do sorteio
-- Rode no SQL Editor, uma vez, DEPOIS do 43-protecao-dos-carimbos.sql.
--
-- O comprovante que a entidade imprime ganha uma linha de assinatura para
-- cada entidade com acesso ao painel (ACISB, Sindilojas...), já com o nome
-- impresso. Para isso o painel precisa saber só os NOMES das entidades.
-- Função nova, só de leitura; não mostra e-mail nem qualquer outro dado.
-- =====================================================================

create or replace function public.entidades_do_sorteio() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  return coalesce((select jsonb_agg(n order by lower(n)) from (
    select distinct trim(entidade) as n from equipe where papel <> 'adm' and coalesce(trim(entidade), '') <> '') x), '[]'::jsonb);
end $$;

revoke execute on function public.entidades_do_sorteio() from public, anon, authenticated;
grant execute on function public.entidades_do_sorteio() to authenticated;
