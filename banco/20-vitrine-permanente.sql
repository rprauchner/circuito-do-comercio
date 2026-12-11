-- =====================================================================
-- CIRCUITO DO COMÉRCIO · vitrine de ofertas permanente
-- Rode no SQL Editor DEPOIS do 19-clientes-argentinos.sql (uma única vez).
--  * A vitrine passa a funcionar o ano todo. A Liquida (ou outra campanha)
--    aparece em destaque só entre as datas configuradas.
--  * Oferta com validade ("válida até"), desconto extra no Pix e
--    serviço com preço "a partir de" ou "sob orçamento".
--  * A loja informa se faz entrega.
--  * Favoritas: o cliente marca no próprio celular, sem conta.
-- =====================================================================

alter table public.ofertas add column if not exists tipo text not null default 'oferta';
alter table public.ofertas drop constraint if exists ofertas_tipo_chk;
alter table public.ofertas add constraint ofertas_tipo_chk check (tipo in ('oferta', 'servico'));
alter table public.ofertas add column if not exists valida_ate date;
alter table public.ofertas add column if not exists pix_desconto int;
alter table public.ofertas drop constraint if exists ofertas_pix_chk;
alter table public.ofertas add constraint ofertas_pix_chk check (pix_desconto is null or pix_desconto between 1 and 30);
alter table public.ofertas alter column preco_antes drop not null;
alter table public.ofertas alter column preco drop not null;

alter table public.lojas add column if not exists faz_entrega boolean not null default false;

-- hoje no horário de Brasília
create or replace function public._hoje_br() returns date
language sql stable as $$ select (now() at time zone 'America/Sao_Paulo')::date $$;

-- oferta vigente: aprovada, loja ativa e dentro da validade
create or replace function public._liq_vigente(o public.ofertas) returns boolean
language sql stable as $$ select o.situacao = 'aprovada' and (o.valida_ate is null or o.valida_ate >= _hoje_br()) $$;

create or replace function public._liq_json(o public.ofertas, l public.lojas, p_fotos boolean) returns jsonb
language sql stable as $$
  select jsonb_build_object(
    'id', o.id, 'tipo', o.tipo, 'produto', o.produto, 'segmento', o.segmento,
    'preco_antes', o.preco_antes, 'preco', o.preco,
    'desconto', case when o.preco_antes is not null and o.preco is not null then round((1 - o.preco / nullif(o.preco_antes, 0)) * 100) end,
    'pix_desconto', o.pix_desconto, 'valida_ate', o.valida_ate,
    'vencida', o.valida_ate is not null and o.valida_ate < _hoje_br(),
    'pagamento', o.pagamento, 'quantidade', o.quantidade, 'destaque', o.destaque,
    'relampago_inicio', o.relampago_inicio, 'relampago_fim', o.relampago_fim,
    'relampago_agora', o.relampago_inicio is not null and now() between o.relampago_inicio and o.relampago_fim,
    'miniatura', o.miniatura,
    'fotos', case when p_fotos then to_jsonb(o.fotos) else null end,
    'loja', jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo, 'endereco', l.endereco,
                               'horario', l.horario, 'contato', l.contato, 'lat', l.lat, 'lng', l.lng, 'entrega', l.faz_entrega))
$$;

-- ---------- lojista ----------
create or replace function public.loja_liquida(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); c liquida%rowtype;
begin
  select * into c from liquida where id = 1;
  if not _liq_pode_loja(l) then return jsonb_build_object('liberada', false); end if;
  return jsonb_build_object(
    'liberada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'publica', c.publica, 'min_ofertas', c.min_ofertas,
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'entrega', l.faz_entrega, 'horario', l.horario,
    'segmentos', to_jsonb(_liq_segmentos()),
    'ofertas', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo,
                   'ver', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'ver'), 0),
                   'whatsapp', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'whatsapp'), 0))
                 order by o.criado_em) from ofertas o where o.loja = l.id), '[]'::jsonb));
end $$;

create or replace function public.loja_entrega(p_token text, p_entrega boolean) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if not _liq_pode_loja(l) then raise exception 'O cadastro de ofertas ainda não está liberado para a sua loja.'; end if;
  update lojas set faz_entrega = coalesce(p_entrega, false) where id = l.id;
end $$;

drop function if exists public.loja_oferta_salvar(text, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[]);

create or replace function public.loja_oferta_salvar(
  p_token text, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric,
  p_pagamento text, p_quantidade int, p_destaque boolean, p_relampago_inicio timestamptz, p_relampago_fim timestamptz,
  p_fotos text[], p_tipo text default 'oferta', p_valida_ate date default null, p_pix_desconto int default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_id bigint; v_f text; v_fotos text[] := coalesce(p_fotos, '{}');
        v_tipo text := coalesce(nullif(p_tipo, ''), 'oferta'); v_antes numeric := p_preco_antes;
begin
  if not _liq_pode_loja(l) then raise exception 'O cadastro de ofertas ainda não está liberado para a sua loja.'; end if;
  if v_tipo not in ('oferta', 'servico') then raise exception 'Tipo inválido.'; end if;
  if length(trim(coalesce(p_produto, ''))) < 3 then raise exception 'Informe o produto ou serviço.'; end if;
  if length(p_produto) > 80 then raise exception 'Nome do produto muito longo (até 80 letras).'; end if;
  if not (p_segmento = any(_liq_segmentos())) then raise exception 'Escolha o segmento.'; end if;
  if v_tipo = 'oferta' then
    if p_preco_antes is null or p_preco is null or p_preco <= 0 then raise exception 'Informe o preço anterior e o preço da oferta.'; end if;
    if p_preco >= p_preco_antes then raise exception 'O preço da oferta precisa ser menor que o preço anterior.'; end if;
    if p_preco_antes > 50000 then raise exception 'Valor acima do permitido. Fale com a administração.'; end if;
  else
    v_antes := null;
    if p_preco is not null and (p_preco <= 0 or p_preco > 50000) then raise exception 'Confira o preço do serviço.'; end if;
    if coalesce(p_destaque, false) or p_relampago_inicio is not null then raise exception 'Destaque e relâmpago são só para ofertas com desconto.'; end if;
  end if;
  if p_pix_desconto is not null and (p_pix_desconto < 1 or p_pix_desconto > 30) then raise exception 'O desconto no Pix vai de 1%% a 30%%.'; end if;
  if p_valida_ate is not null and (p_valida_ate < _hoje_br() or p_valida_ate > _hoje_br() + 180) then
    raise exception 'A validade precisa ser entre hoje e os próximos 6 meses.';
  end if;
  if p_quantidade is not null and (p_quantidade < 1 or p_quantidade > 100000) then raise exception 'Quantidade inválida.'; end if;
  if length(coalesce(p_pagamento, '')) > 80 then raise exception 'Condições de pagamento muito longas (até 80 letras).'; end if;
  if (p_relampago_inicio is null) <> (p_relampago_fim is null) then raise exception 'Informe início e fim da oferta-relâmpago.'; end if;
  if p_relampago_inicio is not null and (p_relampago_fim <= p_relampago_inicio or p_relampago_fim - p_relampago_inicio > interval '24 hours') then
    raise exception 'A oferta-relâmpago dura no máximo 24 horas, com fim depois do início.';
  end if;
  if array_length(v_fotos, 1) > 3 then raise exception 'No máximo 3 fotos.'; end if;
  foreach v_f in array v_fotos loop
    if v_f !~ '^data:image/jpeg;base64,[A-Za-z0-9+/=]+$' or length(v_f) > 400000 then raise exception 'Foto inválida ou grande demais.'; end if;
  end loop;
  if coalesce(p_destaque, false) and exists (select 1 from ofertas where loja = l.id and destaque and id is distinct from p_id and situacao <> 'recusada') then
    raise exception 'Sua loja já tem uma oferta de destaque. Tire o destaque da outra antes.';
  end if;

  if p_id is null then
    if (select count(*) from ofertas where loja = l.id) >= 30 then raise exception 'Limite de 30 ofertas por loja.'; end if;
    insert into ofertas (loja, tipo, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque, relampago_inicio, relampago_fim,
                         fotos, miniatura, valida_ate, pix_desconto)
    values (l.id, v_tipo, trim(p_produto), p_segmento, v_antes, p_preco, nullif(trim(coalesce(p_pagamento, '')), ''), p_quantidade,
            coalesce(p_destaque, false), p_relampago_inicio, p_relampago_fim, v_fotos, v_fotos[1], p_valida_ate, p_pix_desconto)
    returning id into v_id;
  else
    update ofertas set tipo = v_tipo, produto = trim(p_produto), segmento = p_segmento, preco_antes = v_antes, preco = p_preco,
      pagamento = nullif(trim(coalesce(p_pagamento, '')), ''), quantidade = p_quantidade, destaque = coalesce(p_destaque, false),
      relampago_inicio = p_relampago_inicio, relampago_fim = p_relampago_fim, fotos = v_fotos, miniatura = v_fotos[1],
      valida_ate = p_valida_ate, pix_desconto = p_pix_desconto,
      situacao = 'pendente', motivo = null, atualizado_em = now()
    where id = p_id and loja = l.id and situacao <> 'retirada'
    returning id into v_id;
    if v_id is null then raise exception 'Oferta não encontrada ou retirada pela administração.'; end if;
  end if;
  return v_id;
end $$;

-- ---------- vitrine pública ----------
-- p_segmento: um segmento, '__servicos' (só serviços) ou vazio (todos)
create or replace function public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina int) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; v_previa boolean := coalesce(_papel() = 'adm', false); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), '');
begin
  select * into c from liquida where id = 1;
  if not c.publica and not v_previa then
    return jsonb_build_object('fechada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'campanha_ativa', _hoje_br() between c.d1 and c.d2);
  end if;
  return jsonb_build_object(
    'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'previa', not c.publica, 'segmentos', to_jsonb(_liq_segmentos()),
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'campanha_futura', _hoje_br() < c.d1,
    'total_ofertas', (select count(*) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa'),
    'total_lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa'),
    'relampago', coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.relampago_fim)
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and now() between o.relampago_inicio and o.relampago_fim), '[]'::jsonb),
    'pagina', v_pag,
    'ofertas', coalesce((select jsonb_agg(x.j order by x.k1, x.k2, x.id) from (
        select _liq_json(o, l, false) j, o.id,
          case p_ordem when 'preco' then o.preco else -(1 - o.preco / nullif(o.preco_antes, 0)) end k1,
          case when o.destaque then 0 else 1 end k2
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa'
          and (p_segmento is null or p_segmento = '' or (p_segmento = '__servicos' and o.tipo = 'servico') or o.segmento = p_segmento)
          and (v_busca is null or _sem_acento(o.produto || ' ' || l.nome || ' ' || o.segmento) like '%' || _sem_acento(v_busca) || '%')
        order by k1 nulls last, k2, o.id
        offset (v_pag - 1) * v_tam limit v_tam + 1) x), '[]'::jsonb));
end $$;

create or replace function public.liquida_favoritas(p_ids bigint[]) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype;
begin
  select * into c from liquida where id = 1;
  if not c.publica and _papel() is distinct from 'adm' then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.id desc)
    from ofertas o join lojas l on l.id = o.loja
    where o.id = any((coalesce(p_ids, '{}'::bigint[]))[1:60]) and _liq_vigente(o) and l.situacao = 'ativa'), '[]'::jsonb);
end $$;

create or replace function public.liquida_oferta(p_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; o ofertas%rowtype; l lojas%rowtype;
begin
  select * into c from liquida where id = 1;
  if not c.publica and _papel() is distinct from 'adm' then raise exception 'A vitrine ainda não está aberta.'; end if;
  select * into o from ofertas where id = p_id;
  if not found or not _liq_vigente(o) then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  select * into l from lojas where id = o.loja and situacao = 'ativa';
  if not found then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  return _liq_json(o, l, true) || jsonb_build_object('outras',
    (select count(*) from ofertas x where x.loja = l.id and _liq_vigente(x) and x.id <> o.id));
end $$;

-- ---------- permissões ----------
revoke execute on function
  public._hoje_br(), public._liq_vigente(public.ofertas),
  public.loja_entrega(text, boolean),
  public.loja_oferta_salvar(text, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[], text, date, int),
  public.liquida_favoritas(bigint[])
from public, anon, authenticated;
grant execute on function
  public.loja_entrega(text, boolean),
  public.loja_oferta_salvar(text, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[], text, date, int),
  public.liquida_favoritas(bigint[])
to anon, authenticated;
