-- =====================================================================
-- CIRCUITO DO COMÉRCIO · lojas na lista de prêmios e compras do ganhador
-- Rode no SQL Editor DEPOIS do 8-mapa-lojas.sql (uma única vez).
--  * A lista de prêmios do cliente passa a trazer as lojas que oferecem
--    os vale-compras de cada prêmio.
--  * O comprovante do ganhador, no adm, passa a trazer as lojas onde ele
--    teve compra carimbada. A entidade não recebe essa informação.
-- =====================================================================

create or replace function public.passaporte(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where cliente = c.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'cliente', jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp),
    'edicao', _ed_json(e),
    'carimbos', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'loja_id', l.id, 'sigla', l.sigla, 'logo', l.logo, 'tipo', k.tipo, 'em', k.criado_em) order by k.criado_em, k.id)
                 from carimbos k join lojas l on l.id = k.loja where k.edicao = e.id and k.cliente = c.id), '[]'::jsonb),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'loja', l.nome) order by r.criado_em)
                 from leituras r join lojas l on l.id = r.loja where r.edicao = e.id and r.cliente = c.id), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'em', q.criado_em) order by q.numero)
                 from cupons q where q.edicao = e.id and q.cliente = c.id), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem,
                   'qtd', (select count(*) from premios p where p.sorteio = s.id),
                   'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
                   'lojas', (select coalesce(jsonb_agg(distinct coalesce(l.nome, p.oferecido_por)), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id and coalesce(l.nome, p.oferecido_por) is not null),
                   'sorteado', s.cupom is not null) order by s.ordem)
                 from sorteios s where s.edicao = e.id), '[]'::jsonb),
    'ganhos', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem, 'numero', q.numero, 'sorteado_em', s.sorteado_em,
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id)) order by s.ordem)
                 from sorteios s join cupons q on q.id = s.cupom where s.edicao = e.id and q.cliente = c.id), '[]'::jsonb));
end $$;

create or replace function public._sorteios_json(p_ed bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'sorteado_em', s.sorteado_em,
           'qtd', (select count(*) from premios p where p.sorteio = s.id),
           'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
           'vales', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                     from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
           'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp,
             'compras', (select coalesce(jsonb_agg(distinct l.nome), '[]'::jsonb) from carimbos k join lojas l on l.id = k.loja
                         where k.edicao = p_ed and k.cliente = q.cliente and k.tipo = 'compra')) end) order by s.ordem), '[]'::jsonb)
  from sorteios s left join cupons q on q.id = s.cupom left join clientes c on c.id = q.cliente where s.edicao = p_ed
$$;
