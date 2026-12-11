-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Boletim de participação no painel da loja
--
-- Cria uma consulta nova para o painel da loja: depois que a edição
-- termina, cada loja vê o seu boletim de participação (clientes,
-- visitas, compras, posição) ao lado das médias gerais.
--
-- A loja só recebe os números DELA e médias do Circuito. Não recebe
-- nome nem número de nenhuma outra loja, nem dado de cliente.
--
-- Não altera nenhuma tabela nem função existente. Pode rodar mais de
-- uma vez. Sem este script o painel continua funcionando e mostra só
-- as visitas e as compras da loja.
-- =====================================================================

create or replace function public.loja_boletim(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_ed bigint; r jsonb;
begin
  select id into v_ed from edicoes where atual;

  with base as (            -- carimbos da edição, sem cadastros nem lojas de teste (a mesma conta da aba Resultados)
    select k.cliente, k.loja, k.tipo
    from carimbos k join clientes c on c.id = k.cliente join lojas j on j.id = k.loja
    where k.edicao = v_ed and not c.teste and not j.teste),
  por_loja as (
    select j.id,
      count(*) filter (where b.tipo = 'visita') as visitas, count(*) filter (where b.tipo = 'compra') as compras, count(distinct b.cliente) as clientes
    from lojas j left join base b on b.loja = j.id
    where j.situacao = 'ativa' and not j.teste group by j.id),
  op as (select * from por_loja where clientes > 0),
  eu as (select coalesce((select clientes from por_loja where id = l.id), 0) as clientes,
                coalesce((select visitas from por_loja where id = l.id), 0) as visitas,
                coalesce((select compras from por_loja where id = l.id), 0) as compras)
  select jsonb_build_object(
    'edicao', (select nome from edicoes where id = v_ed),
    'clientes', eu.clientes, 'visitas', eu.visitas, 'compras', eu.compras,
    'posicao', (select count(*) + 1 from op where op.clientes > eu.clientes),
    'operaram', (select count(*) from op),
    'media_clientes', (select round(avg(clientes), 1) from op),
    'visitas_geral', (select coalesce(sum(visitas), 0) from op),
    'compras_geral', (select coalesce(sum(compras), 0) from op),
    'tem_item', exists (select 1 from premios p where p.loja = l.id and p.edicao = v_ed),
    'tem_exp', (l.experiencia is not null and l.experiencia_ok))
  into r from eu;
  return r;
end $$;

revoke execute on function public.loja_boletim(text) from public, anon, authenticated;
grant execute on function public.loja_boletim(text) to anon, authenticated;

select 'Boletim da loja instalado.' as resultado;
