-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Resumo dos prêmios (para a tela de entrada do cliente)
-- Rode no SQL Editor, uma vez, DEPOIS do 34-meus-dados.sql.
--
-- Devolve só números: total em vale-compras, quantidade de brindes e de
-- lojas que oferecem prêmios na edição atual. Conta apenas os itens já
-- colocados em um prêmio do sorteio pelo adm. Não expõe nome de ninguém.
-- =====================================================================
create or replace function public.premios_resumo() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'total', coalesce(sum(p.valor), 0),
    'vales', count(*) filter (where p.valor is not null),
    'brindes', count(*) filter (where p.valor is null),
    'lojas', count(distinct coalesce(p.loja::text, p.oferecido_por)),
    'premios', count(distinct p.sorteio))
  from premios p join sorteios s on s.id = p.sorteio
  where p.edicao = (select id from edicoes where atual)
$$;
revoke execute on function public.premios_resumo() from public;
grant execute on function public.premios_resumo() to anon, authenticated;
