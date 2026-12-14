-- =====================================================================
-- 73 - LOJAS NÃO ASSOCIADAS NO PAINEL PRINCIPAL
-- Rode DEPOIS do 72.
-- O que faz: a tela inicial do painel da organização passa a mostrar as
--   lojas que ainda não são associadas à entidade, com quantos clientes
--   cada uma recebeu no Circuito e o contato, para a entidade convidar.
-- Não muda nenhuma função que já existe: só cria uma nova.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
begin
  if to_regprocedure('public._assoc_clientes(uuid)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 72-convite-de-associacao.sql.';
  end if;
end $conf$;

create or replace function public.adm_nao_associadas() returns jsonb
language plpgsql security definer set search_path = public as $f$
declare v_cid text;
begin
  perform _so_adm();
  v_cid := _cidade();
  return (
    with ativas as (select l.* from lojas l where l.cidade = v_cid and l.situacao = 'ativa' and not l.teste),
    nao as (select a.id, a.nome, a.segmento, a.contato, a.responsavel, _assoc_clientes(a.id) as r,
                   (select p.situacao from associacao_pedidos p where p.loja = a.id order by p.id desc limit 1) as pedido
              from ativas a where not a.associada)
    select jsonb_build_object(
      'ativas', (select count(*) from ativas),
      'associadas', (select count(*) from ativas where associada),
      'entidade', _assoc_entidade(v_cid),
      'convite_ativo', coalesce((select convite_ativo from associacao_config where cidade = v_cid), false),
      'pedidos', (select count(*) from associacao_pedidos where cidade = v_cid and situacao = 'pedido'),
      'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'segmento', segmento, 'contato', contato, 'responsavel', responsavel,
                           'clientes', coalesce((r->>'clientes')::int, 0), 'edicao', r->>'edicao', 'pedido', pedido)
                         order by coalesce((r->>'clientes')::int, 0) desc, nome) from nao), '[]'::jsonb)));
end $f$;

revoke all on function public.adm_nao_associadas() from public, anon;
grant execute on function public.adm_nao_associadas() to authenticated;

commit;

select 'Pronto: lojas não associadas no painel principal.' as resultado;
