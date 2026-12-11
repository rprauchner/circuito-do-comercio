-- =====================================================================
-- CIRCUITO DO COMÉRCIO · vale-compras oferecidos no painel do lojista
-- Rode no SQL Editor DEPOIS do 10-experiencia.sql (uma única vez).
-- O lojista passa a ver, no painel, os vale-compras que a loja oferece.
-- =====================================================================

create or replace function public.painel_loja(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao,
                               'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'lat', l.lat, 'lng', l.lng),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb),
    'entregas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'valor', p.valor, 'ordem', s.ordem, 'numero', q.numero, 'nome', c.nome, 'entregue_em', p.entregue_em)
                   order by (p.entregue_em is not null), s.ordem, p.id)
                 from premios p join sorteios s on s.id = p.sorteio join cupons q on q.id = s.cupom join clientes c on c.id = q.cliente
                 where p.loja = l.id and s.edicao = e.id), '[]'::jsonb),
    'vales', coalesce((select jsonb_agg(jsonb_build_object('valor', x.valor, 'qtd', x.qtd) order by x.valor desc)
                 from (select p.valor, count(*) qtd from premios p where p.edicao = e.id and p.loja = l.id group by p.valor) x), '[]'::jsonb));
end $$;
