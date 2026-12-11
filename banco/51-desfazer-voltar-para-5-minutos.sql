-- =====================================================================
-- CIRCUITO DO COMÉRCIO · DESFAZER: pedido de carimbo volta a esperar 5 minutos
--
-- O pedido de carimbo que a loja ainda não confirmou passa a esperar
-- 5 minutos (antes: 10) antes de sumir do painel da loja e do
-- passaporte do cliente.
--
-- Troca só esse prazo, dentro das funções passaporte e painel_loja.
-- Antes de mexer, o script confere se as duas funções do banco são
-- exatamente as esperadas. Se alguma estiver diferente, ele para com um
-- aviso e NADA é alterado. Pode rodar mais de uma vez.
-- (Aceita as funções com quebra de linha do Windows ou do Linux: o
-- conteúdo é o mesmo.)
-- Só rode este se quiser desfazer o script 51.
-- =====================================================================

do $$
declare h1 text := md5((select prosrc from pg_proc where oid = to_regprocedure('public.passaporte(text)')));
        h2 text := md5((select prosrc from pg_proc where oid = to_regprocedure('public.painel_loja(text)')));
begin
  if h1 is null or h2 is null
     or h1 not in ('8d91cbdb7a33517763faf24bf745f336', '2cc982148d21152d9e60d01f5046a051', 'fdbcddcf223b8d4a4f9b83083f8db928', '1600f5f86b237eb55e24f5bb15472b30')
     or h2 not in ('e0ee20930a09d07717b7557605cf4136', '6ea4e17905ebb70999b7596f6719dc01', '3ebed5fcf4c0c808bb9fbfdc8889c964', 'eb4e11c4e95cde14301a83ba2dfbdd4f') then
    raise exception 'As funções do banco estão diferentes do esperado (passaporte: %, painel_loja: %). Nada foi alterado: envie esta mensagem antes de continuar.', h1, h2;
  end if;
end $$;

CREATE OR REPLACE FUNCTION public.passaporte(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where cliente = c.id and criado_em < now() - interval '5 minutes';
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
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
                   'sorteado', s.cupom is not null) order by s.ordem)
                 from sorteios s where s.edicao = e.id), '[]'::jsonb),
    'ganhos', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem, 'numero', q.numero, 'sorteado_em', s.sorteado_em,
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id)) order by s.ordem)
                 from sorteios s join cupons q on q.id = s.cupom where s.edicao = e.id and q.cliente = c.id), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.painel_loja(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '5 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao,
                               'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'experiencia_ok', l.experiencia_ok, 'lat', l.lat, 'lng', l.lng),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb),
    'entregas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'valor', p.valor, 'premio', p.nome, 'ordem', s.ordem, 'numero', q.numero, 'nome', c.nome, 'entregue_em', p.entregue_em)
                   order by (p.entregue_em is not null), s.ordem, p.id)
                 from premios p join sorteios s on s.id = p.sorteio join cupons q on q.id = s.cupom join clientes c on c.id = q.cliente
                 where p.loja = l.id and s.edicao = e.id), '[]'::jsonb),
    'ofertas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'valor', p.valor, 'situacao', p.situacao,
                   'novo_nome', p.novo_nome, 'novo_valor', p.novo_valor, 'alteracao_em', p.alteracao_em, 'sorteado', exists (select 1 from sorteios s where s.id = p.sorteio and s.cupom is not null),
                   'ordem', (select s.ordem from sorteios s where s.id = p.sorteio)) order by p.id)
                 from premios p where p.edicao = e.id and p.loja = l.id), '[]'::jsonb));
end $function$;

