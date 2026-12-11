-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Vitrine: arquivo de reservas no painel do adm
-- Rode no SQL Editor DEPOIS do 40-reservas.sql (antes ou depois do 49).
--
-- Toda reserva já fica guardada no banco, com o desfecho: nada é
-- apagado. Este script só cria a consulta que o painel do adm usa para
-- mostrar o arquivo das reservas encerradas:
--   - compradas (a loja marcou "o cliente retirou");
--   - canceladas pelo cliente;
--   - não retiradas (a loja marcou "não veio" ou o prazo venceu);
--   - a loja não tinha o produto;
--   - sem resposta da loja no prazo.
-- O arquivo NÃO traz nome nem WhatsApp do cliente: só loja, produto,
-- quantidade, valor, datas e desfecho.
--
-- Mexe SÓ na vitrine: uma função nova (adm_reservas_arquivo). Nenhuma
-- tabela e nenhuma função existente é alterada. Nada do Natal é tocado.
-- Pode rodar mais de uma vez.
-- =====================================================================

do $$ begin
  if to_regclass('public.reservas') is null or to_regprocedure('public._so_adm()') is null then
    raise exception 'Rode antes o script 40-reservas.sql. Nada foi alterado.';
  end if;
end $$;

create or replace function public.adm_reservas_arquivo() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return (
    with r as (
      select x.id, x.codigo, x.loja, x.produto, x.quantidade, x.preco, coalesce(x.preco, 0) * x.quantidade as valor, x.criado_em,
             -- quando encerrou: a data registrada ou, se venceu sem ninguém encerrar, o fim do prazo
             coalesce(x.encerrado_em, case when x.situacao in ('pedida', 'confirmada') and x.expira_em < now() then x.expira_em end) as fim,
             case when x.situacao = 'retirada' then 'comprada'
                  when x.situacao = 'cancelada' then 'cancelada'
                  when x.situacao = 'nao_veio' or (x.situacao = 'confirmada' and x.expira_em < now()) then 'nao_retirada'
                  when x.situacao = 'recusada' then 'recusada'
                  when x.situacao = 'pedida' and x.expira_em < now() then 'sem_resposta'
                  else 'aberta' end as desfecho
      from reservas x)
    select jsonb_build_object(
      'desfechos', (select coalesce(jsonb_object_agg(d.desfecho, jsonb_build_object('n', d.n, 'unidades', d.u, 'valor', d.v)), '{}'::jsonb)
                    from (select desfecho, count(*) n, sum(quantidade) u, sum(valor) v from r group by desfecho) d),
      'reservas', coalesce((select jsonb_agg(jsonb_build_object('codigo', t.codigo, 'loja', l.nome, 'produto', t.produto, 'quantidade', t.quantidade,
                     'preco', t.preco, 'valor', t.valor, 'em', t.criado_em, 'fim', t.fim, 'desfecho', t.desfecho) order by coalesce(t.fim, t.criado_em) desc, t.id desc)
                   from (select * from r where desfecho <> 'aberta' order by coalesce(fim, criado_em) desc, id desc limit 3000) t
                   join lojas l on l.id = t.loja), '[]'::jsonb)));
end $$;

revoke execute on function public.adm_reservas_arquivo() from public, anon, authenticated;
grant execute on function public.adm_reservas_arquivo() to authenticated;
