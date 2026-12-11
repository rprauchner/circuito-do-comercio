-- =====================================================================
-- LIQUIDA · publicação imediata das ofertas
-- Rode no SQL Editor, uma vez, DEPOIS do 28-termo-3.0-publicidade.sql.
--
--  * a oferta entra no ar assim que a loja salva, sem fila de aprovação
--  * vão para conferência só as exceções:
--      - desconto acima de 80% (quase sempre erro de digitação)
--      - loja que teve oferta recusada ou retirada nos últimos 60 dias
--      - oferta recusada que a loja editou
--  * 3 avisos de clientes suspendem a oferta até a organização conferir
--  * a organização pode cadastrar oferta em nome da loja (cadastro assistido)
--  * a loja renova de uma vez todas as ofertas vencidas
--  * limite passa a ser de 50 ofertas no ar por loja (vencidas não contam)
-- =====================================================================

-- ---------- 1) núcleo comum de salvar oferta ----------
create or replace function public._oferta_salvar(
  l lojas, p_checa boolean,
  p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric,
  p_pagamento text, p_quantidade int, p_destaque boolean, p_relampago_inicio timestamptz, p_relampago_fim timestamptz,
  p_fotos text[], p_tipo text, p_valida_ate date, p_pix_desconto int) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_id bigint; v_f text; v_fotos text[] := coalesce(p_fotos, '{}');
        v_tipo text := coalesce(nullif(p_tipo, ''), 'oferta'); v_antes numeric := p_preco_antes;
        v_atual text; v_motivo_atual text; v_sit text := 'aprovada'; v_motivo text;
begin
  if p_checa and not _liq_pode_loja(l) then raise exception 'O cadastro de ofertas ainda não está liberado para a sua loja.'; end if;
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

  -- regra de publicação: no ar na hora, salvo as exceções
  if v_tipo = 'oferta' and p_preco <= p_preco_antes * 0.20 then
    v_sit := 'pendente'; v_motivo := 'Desconto acima de 80%: a organização confere antes de publicar.';
  elsif exists (select 1 from ofertas where loja = l.id and id is distinct from p_id and situacao in ('recusada', 'retirada')
                  and coalesce(atualizado_em, criado_em) > now() - interval '60 days') then
    v_sit := 'pendente'; v_motivo := 'A organização confere antes de publicar.';
  end if;

  if p_id is null then
    -- conta só as ofertas vivas: vencida, recusada ou retirada não ocupa vaga
    if (select count(*) from ofertas where loja = l.id and situacao in ('aprovada', 'pendente')
          and (valida_ate is null or valida_ate >= _hoje_br())) >= 50 then
      raise exception 'Limite de 50 ofertas no ar por loja. Encerre alguma antes de cadastrar outra.';
    end if;
    insert into ofertas (loja, tipo, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque, relampago_inicio, relampago_fim,
                         fotos, miniatura, valida_ate, pix_desconto, situacao, motivo)
    values (l.id, v_tipo, trim(p_produto), p_segmento, v_antes, p_preco, nullif(trim(coalesce(p_pagamento, '')), ''), p_quantidade,
            coalesce(p_destaque, false), p_relampago_inicio, p_relampago_fim, v_fotos, v_fotos[1], p_valida_ate, p_pix_desconto,
            v_sit, v_motivo)
    returning id into v_id;
  else
    select situacao, motivo into v_atual, v_motivo_atual from ofertas where id = p_id and loja = l.id;
    if v_atual is null or v_atual = 'retirada' then raise exception 'Oferta não encontrada ou retirada pela administração.'; end if;
    if v_atual = 'recusada' then
      v_sit := 'pendente'; v_motivo := 'Oferta recusada antes: a organização confere de novo.';
    elsif v_atual = 'pendente' and v_motivo_atual like 'Suspensa%' then
      v_sit := 'pendente'; v_motivo := v_motivo_atual;
    end if;
    update ofertas set tipo = v_tipo, produto = trim(p_produto), segmento = p_segmento, preco_antes = v_antes, preco = p_preco,
      pagamento = nullif(trim(coalesce(p_pagamento, '')), ''), quantidade = p_quantidade, destaque = coalesce(p_destaque, false),
      relampago_inicio = p_relampago_inicio, relampago_fim = p_relampago_fim, fotos = v_fotos, miniatura = v_fotos[1],
      valida_ate = p_valida_ate, pix_desconto = p_pix_desconto,
      situacao = v_sit, motivo = v_motivo, atualizado_em = now()
    where id = p_id and loja = l.id
    returning id into v_id;
  end if;
  return v_id;
end $$;

-- ---------- 2) a loja salva (mesma assinatura de antes) ----------
create or replace function public.loja_oferta_salvar(
  p_token text, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric,
  p_pagamento text, p_quantidade int, p_destaque boolean, p_relampago_inicio timestamptz, p_relampago_fim timestamptz,
  p_fotos text[], p_tipo text default 'oferta', p_valida_ate date default null, p_pix_desconto int default null) returns bigint
language plpgsql security definer set search_path = public as $$
begin
  return _oferta_salvar(_loj(p_token), true, p_id, p_produto, p_segmento, p_preco_antes, p_preco, p_pagamento, p_quantidade,
                        p_destaque, p_relampago_inicio, p_relampago_fim, p_fotos, p_tipo, p_valida_ate, p_pix_desconto);
end $$;

-- ---------- 3) cadastro assistido: a organização cadastra pela loja ----------
create or replace function public.adm_oferta_salvar(
  p_loja uuid, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric,
  p_pagamento text, p_quantidade int, p_destaque boolean, p_relampago_inicio timestamptz, p_relampago_fim timestamptz,
  p_fotos text[], p_tipo text default 'oferta', p_valida_ate date default null, p_pix_desconto int default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype;
begin
  perform _so_adm();
  select * into l from lojas where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
  return _oferta_salvar(l, false, p_id, p_produto, p_segmento, p_preco_antes, p_preco, p_pagamento, p_quantidade,
                        p_destaque, p_relampago_inicio, p_relampago_fim, p_fotos, p_tipo, p_valida_ate, p_pix_desconto);
end $$;

-- ofertas de uma loja, para a organização editar no cadastro assistido
create or replace function public.adm_loja_ofertas(p_loja uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare l lojas%rowtype;
begin
  perform _so_adm();
  select * into l from lojas where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
  return jsonb_build_object('loja', jsonb_build_object('id', l.id, 'nome', l.nome),
    'segmentos', to_jsonb(_liq_segmentos()),
    'ofertas', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo) order by o.criado_em)
                         from ofertas o where o.loja = l.id), '[]'::jsonb));
end $$;

-- ---------- 4) renovar de uma vez as ofertas vencidas ----------
create or replace function public.loja_renovar_vencidas(p_token text, p_ate date) returns int
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_n int;
begin
  if not _liq_pode_loja(l) then raise exception 'O cadastro de ofertas ainda não está liberado para a sua loja.'; end if;
  if p_ate is null or p_ate < _hoje_br() or p_ate > _hoje_br() + 180 then
    raise exception 'A nova validade precisa ser entre hoje e os próximos 6 meses.';
  end if;
  update ofertas set valida_ate = p_ate, atualizado_em = now()
   where loja = l.id and situacao = 'aprovada' and valida_ate is not null and valida_ate < _hoje_br();
  get diagnostics v_n = row_count;
  return v_n;
end $$;

-- ---------- 5) três avisos de clientes suspendem a oferta ----------
create or replace function public.liquida_avisar(p_id bigint, p_texto text) returns void
language plpgsql security definer set search_path = public as $$
declare v text := trim(coalesce(p_texto, '')); v_n int;
begin
  if length(v) < 5 then raise exception 'Conte em poucas palavras o que está errado.'; end if;
  if length(v) > 300 then raise exception 'Use até 300 letras.'; end if;
  if not exists (select 1 from ofertas where id = p_id and situacao = 'aprovada') then raise exception 'Oferta não encontrada.'; end if;
  if (select count(*) from oferta_avisos where oferta = p_id and resolvido_em is null) >= 30 then return; end if;
  insert into oferta_avisos (oferta, texto) values (p_id, v);
  select count(*) into v_n from oferta_avisos where oferta = p_id and resolvido_em is null;
  if v_n >= 3 then
    update ofertas set situacao = 'pendente', atualizado_em = now(),
           motivo = 'Suspensa automaticamente após ' || v_n || ' avisos de clientes. A organização vai conferir.'
     where id = p_id and situacao = 'aprovada';
  end if;
end $$;

-- ---------- 6) as ofertas que já estão na fila entram no ar ----------
-- Pendentes comuns passam a valer a regra nova. Recusadas e retiradas ficam como estão.
update public.ofertas o set situacao = 'aprovada', motivo = null, atualizado_em = now()
 where o.situacao = 'pendente'
   and coalesce(o.motivo, '') not like 'Suspensa%'
   and not (o.tipo = 'oferta' and o.preco <= o.preco_antes * 0.20);

-- ---------- 7) permissões ----------
revoke execute on function
  public._oferta_salvar(lojas, boolean, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[], text, date, int),
  public.loja_oferta_salvar(text, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[], text, date, int),
  public.adm_oferta_salvar(uuid, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[], text, date, int),
  public.adm_loja_ofertas(uuid),
  public.loja_renovar_vencidas(text, date),
  public.liquida_avisar(bigint, text)
from public, anon, authenticated;
grant execute on function
  public.loja_oferta_salvar(text, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[], text, date, int),
  public.loja_renovar_vencidas(text, date),
  public.liquida_avisar(bigint, text)
to anon, authenticated;
grant execute on function
  public.adm_oferta_salvar(uuid, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[], text, date, int),
  public.adm_loja_ofertas(uuid)
to authenticated;

-- ---------- 8) conferência ----------
select situacao, count(*) from public.ofertas group by situacao order by situacao;
