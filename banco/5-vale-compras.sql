-- =====================================================================
-- CIRCUITO DO COMÉRCIO · prêmios como vale-compras de cada loja
-- Rode no SQL Editor DEPOIS do 4-login-loja-cnpj.sql (uma única vez).
-- Cada vale-compras cadastrado em uma loja vira um prêmio, e portanto
-- um sorteio. O adm cadastra os vales dentro de cada loja.
-- =====================================================================

alter table public.premios
  add column if not exists loja uuid references public.lojas(id) on delete cascade,
  add column if not exists valor numeric(10,2);

drop function if exists public.adm_premio_add(text, text);

-- Adiciona um ou mais vale-compras de mesmo valor a uma loja, na edição atual.
create or replace function public.adm_vale_add(p_loja uuid, p_valor numeric, p_qtd int) returns void
language plpgsql security definer set search_path = public as $$
declare v_ed bigint; v_nome text;
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja) then raise exception 'Loja não encontrada.'; end if;
  if p_valor is null or p_valor <= 0 or p_valor > 99999 then raise exception 'Informe o valor do vale-compras.'; end if;
  if p_qtd is null or p_qtd < 1 or p_qtd > 50 then raise exception 'A quantidade deve ficar entre 1 e 50.'; end if;
  select id into v_ed from edicoes where atual;
  v_nome := 'Vale-compras de R$ ' || replace(to_char(round(p_valor, 2), 'FM999999990.00'), '.', ',');
  insert into premios (edicao, nome, loja, valor) select v_ed, v_nome, p_loja, round(p_valor, 2) from generate_series(1, p_qtd);
end $$;

create or replace function public.painel_adm() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'clientes', (select count(*) from clientes),
      'lojas_ativas', (select count(*) from lojas where situacao = 'ativa'),
      'lojas_pendentes', (select count(*) from lojas where situacao = 'pendente'),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'compras', (select count(*) from carimbos where edicao = e.id and tipo = 'compra'),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'leituras', (select count(*) from leituras where edicao = e.id),
      'demo', (select count(*) from clientes where demo) + (select count(*) from lojas where demo)),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
                 'situacao', l.situacao, 'demo', l.demo,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.id = p.loja), p.oferecido_por),
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = p.cupom),
                 'numero', (select q.numero from cupons q where q.id = p.cupom)) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null), 'lojas', (select count(*) from lojas where termo_em is not null)));
end $$;

create or replace function public.painel_entidade() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'entidade', (select coalesce(entidade, 'Administração') from equipe where usuario = auth.uid()),
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'participantes', (select count(distinct cliente) from carimbos where edicao = e.id),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'lojas', (select count(*) from lojas where situacao = 'ativa')),
    'por_loja', coalesce((select jsonb_agg(jsonb_build_object('nome', t.nome, 'visitas', t.v, 'compras', t.c) order by t.v + t.c desc, t.nome)
                 from (select l.nome, count(k.id) filter (where k.tipo = 'visita') v, count(k.id) filter (where k.tipo = 'compra') c
                       from lojas l left join carimbos k on k.loja = l.id and k.edicao = e.id where l.situacao = 'ativa' group by l.id, l.nome) t), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero desc)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'valor', p.valor,
                   'oferecido_por', coalesce((select l.nome from lojas l where l.id = p.loja), p.oferecido_por),
                   'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp) end) order by p.id)
                 from premios p left join cupons q on q.id = p.cupom left join clientes c on c.id = q.cliente where p.edicao = e.id), '[]'::jsonb));
end $$;

revoke execute on function public.adm_vale_add(uuid, numeric, int) from public, anon, authenticated;
grant execute on function public.adm_vale_add(uuid, numeric, int) to authenticated;
