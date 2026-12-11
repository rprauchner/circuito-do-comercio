-- =====================================================================
-- CIRCUITO DO COMÉRCIO · painel da entidade só com o necessário
-- Rode no SQL Editor DEPOIS do 6-premios-e-entrega.sql (uma única vez).
-- A entidade passa a receber apenas o que precisa para sortear:
--   * os prêmios (lojas e valores dos vale-compras);
--   * quantos cupons estão concorrendo (só o número);
--   * de cada prêmio sorteado, o número do cupom e o nome do ganhador.
-- Deixa de receber: lista de participantes, WhatsApp de qualquer pessoa,
-- movimento por loja, totais de carimbos e situação das entregas.
-- O corte é feito aqui no banco: esses dados não saem mais para ela.
-- =====================================================================
create or replace function public.painel_entidade() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'entidade', (select coalesce(entidade, 'Administração') from equipe where usuario = auth.uid()),
    'edicao', jsonb_build_object('nome', e.nome),
    'cupons_total', (select count(*) from cupons where edicao = e.id),
    'sorteios', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'sorteado_em', s.sorteado_em,
                   'qtd', (select count(*) from premios p where p.sorteio = s.id),
                   'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
                   'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome) end) order by s.ordem)
                 from sorteios s left join cupons q on q.id = s.cupom left join clientes c on c.id = q.cliente where s.edicao = e.id), '[]'::jsonb));
end $$;
