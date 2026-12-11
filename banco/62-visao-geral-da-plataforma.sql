-- =====================================================================
-- 62 - VISÃO GERAL DA PLATAFORMA
-- Rode DEPOIS do 61.
-- O que faz: cria a consulta da tela "Visão geral" do painel /adm/, que
--   mostra, numa linha por cidade, a entidade cadastrada (situação,
--   licença e mandato) e a edição em andamento com os seus números.
-- Só a administração da plataforma consegue ler. Não altera nenhum dado
--   nem nenhuma função existente. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
begin
  if to_regclass('public.entidades') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 61-entidade-organizadora.sql.';
  end if;
end $conf$;

create or replace function adm_plataforma() returns jsonb language plpgsql security definer set search_path = public as $f$
begin
  perform _so_plataforma();
  return jsonb_build_object('cidades', coalesce((select jsonb_agg(jsonb_build_object(
      'id', c.id, 'nome', c.nome, 'uf', c.uf, 'ativa', c.ativa,
      'entidade', (select jsonb_build_object('nome', z.nome_fantasia, 'razao_social', z.razao_social, 'cnpj', z.cnpj,
                     'rep_nome', z.rep_nome, 'rep_cargo', z.rep_cargo, 'rep_whatsapp', z.rep_whatsapp,
                     'mandato_fim', z.mandato_fim, 'licenca_versao', z.licenca_versao, 'licenca_aceite_em', z.licenca_aceite_em,
                     'licenca_ate', z.licenca_ate, 'situacao', z.situacao, 'suspensa_em', z.suspensa_em)
                   from entidades z where z.cidade = c.id),
      'acessos', (select count(*) from equipe q where q.cidade = c.id and q.papel = 'organizador'),
      'lojas', (select count(*) from lojas l where l.cidade = c.id and l.situacao = 'ativa' and not l.teste),
      'lojas_pendentes', (select count(*) from lojas l where l.cidade = c.id and l.situacao = 'pendente' and not l.teste),
      'participantes', (select count(*) from cliente_cidades k join clientes x on x.id = k.cliente where k.cidade = c.id and not x.teste),
      'encerradas', (select count(*) from edicoes e where e.cidade = c.id and not e.atual),
      'edicao', (select jsonb_build_object('nome', e.nome, 'd1', e.d1, 'd2', e.d2, 'modo', e.modo, 'aberta', _aberta(e),
                     'circularam', (select count(distinct k.cliente) from carimbos k join clientes x on x.id = k.cliente where k.edicao = e.id and not x.teste),
                     'carimbos', (select count(*) from carimbos k join clientes x on x.id = k.cliente where k.edicao = e.id and not x.teste),
                     'compras', (select count(*) from carimbos k join clientes x on x.id = k.cliente where k.edicao = e.id and k.tipo = 'compra' and not x.teste),
                     'cupons', (select count(*) from cupons q join clientes x on x.id = q.cliente where q.edicao = e.id and not x.teste),
                     'premios', (select count(*) from sorteios s where s.edicao = e.id),
                     'sorteados', (select count(*) from sorteios s where s.edicao = e.id and s.cupom is not null))
                   from edicoes e where e.cidade = c.id and e.atual))
      order by (c.id <> 'sao-borja'), c.nome) from cidades c), '[]'::jsonb));
end $f$;
revoke all on function adm_plataforma() from public, anon;
grant execute on function adm_plataforma() to authenticated;

commit;

select 'Pronto: visão geral da plataforma disponível no painel.' as resultado;
