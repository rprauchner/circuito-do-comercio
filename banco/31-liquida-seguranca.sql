-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Liquida: segurança das ofertas
-- Rode no SQL Editor, uma vez, DEPOIS do 30-natal-pronto-para-uso.sql.
--
-- 1) Compromisso da vitrine: a loja aceita uma vez, antes da primeira
--    oferta (fica registrado com data e versão). Sem o aceite não publica,
--    nem pelo cadastro assistido do adm. Lojas de teste ficam de fora.
-- 2) Filtro de texto: oferta com telefone, link, e-mail ou pedido de
--    pagamento adiantado no nome ou nas condições vai para conferência.
-- 3) Histórico: toda criação, mudança de nome, preço, validade ou situação
--    e toda remoção de oferta fica gravada, com quem fez e quando.
--    Trocar o produto de uma oferta não é permitido: é outra oferta.
-- 4) A oferta passa a levar o CNPJ da loja, para o cliente conferir.
-- Não mexe em nada do Natal.
-- =====================================================================

-- ---------- 1) compromisso da vitrine ----------
alter table lojas add column if not exists liquida_termo_em timestamptz;
alter table lojas add column if not exists liquida_termo_versao text;

create or replace function public.loja_liquida_compromisso(p_token text, p_versao text) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if not _liq_pode_loja(l) then raise exception 'O cadastro de ofertas ainda não está liberado para a sua loja.'; end if;
  if coalesce(p_versao, '') !~ '^[0-9]+\.[0-9]+$' then raise exception 'Versão do compromisso inválida.'; end if;
  update lojas set liquida_termo_em = now(), liquida_termo_versao = p_versao where id = l.id;
end $$;

-- ---------- 2) filtro de texto ----------
create or replace function public._liq_texto_suspeito(p_produto text, p_pagamento text) returns boolean
language sql immutable as $$
  select
    -- link, e-mail ou arroba, em qualquer um dos dois campos
    (coalesce(p_produto, '') || ' ' || coalesce(p_pagamento, '')) ~* '(https?://|www\.|wa\.me|\.com\M|\.net\M|\.br\M|bit\.ly|@)'
    -- telefone: 8 ou mais algarismos seguidos (com espaço, ponto, traço ou parênteses no meio)
    or (coalesce(p_produto, '') || ' | ' || coalesce(p_pagamento, '')) ~ '(\d[ .()\-]*){8,}'
    -- pedido de pagamento adiantado
    or (coalesce(p_produto, '') || ' ' || coalesce(p_pagamento, '')) ~* '\m(adiantad[oa]s?|antecipad[oa]s?|sinal|dep[oó]sito|transfer[eê]ncia|chave pix|reserva(r)? (por|pelo|no|via) pix)\M'
    -- no nome do produto não cabe forma de pagamento nem contato
    or coalesce(p_produto, '') ~* '\m(pix|whats|whatsapp|zap|telegram|instagram|insta)\M'
$$;

-- mesmo produto? (corrigir o nome pode; trocar por outro produto não)
create or replace function public._liq_mesmo_produto(p_a text, p_b text) returns boolean
language plpgsql immutable as $$
declare a text; b text; n int := 0;
begin
  a := translate(lower(trim(coalesce(p_a, ''))), 'áàâãäéèêëíìîïóòôõöúùûüç', 'aaaaaeeeeiiiiooooouuuuc');
  b := translate(lower(trim(coalesce(p_b, ''))), 'áàâãäéèêëíìîïóòôõöúùûüç', 'aaaaaeeeeiiiiooooouuuuc');
  if a = b or a = '' then return true; end if;
  -- alguma palavra de 3 letras ou mais em comum
  if exists (select 1 from regexp_split_to_table(a, '[^a-z0-9]+') x join regexp_split_to_table(b, '[^a-z0-9]+') y on x = y where length(x) >= 3) then return true; end if;
  -- ou o mesmo começo (erro de digitação numa palavra só)
  while n < least(length(a), length(b)) and substr(a, n + 1, 1) = substr(b, n + 1, 1) loop n := n + 1; end loop;
  return n >= 4;
end $$;

-- salvar oferta: compromisso, filtro de texto e proibição de trocar o produto
create or replace function public._oferta_salvar(
  l lojas, p_checa boolean,
  p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric,
  p_pagamento text, p_quantidade int, p_destaque boolean, p_relampago_inicio timestamptz, p_relampago_fim timestamptz,
  p_fotos text[], p_tipo text, p_valida_ate date, p_pix_desconto int) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_id bigint; v_f text; v_fotos text[] := coalesce(p_fotos, '{}');
        v_tipo text := coalesce(nullif(p_tipo, ''), 'oferta'); v_antes numeric := p_preco_antes;
        v_atual text; v_motivo_atual text; v_produto_atual text; v_sit text := 'aprovada'; v_motivo text;
begin
  if p_checa and not _liq_pode_loja(l) then raise exception 'O cadastro de ofertas ainda não está liberado para a sua loja.'; end if;
  if not l.teste and l.liquida_termo_em is null then
    if p_checa then raise exception 'Antes de publicar, aceite o compromisso da vitrine.';
    else raise exception 'Esta loja ainda não aceitou o compromisso da vitrine. Peça para ela entrar no painel da loja e aceitar.'; end if;
  end if;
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
  elsif p_checa and _liq_texto_suspeito(p_produto, p_pagamento) then
    v_sit := 'pendente'; v_motivo := 'O texto tem telefone, link ou pedido de pagamento adiantado: a organização confere antes de publicar.';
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
    select situacao, motivo, produto into v_atual, v_motivo_atual, v_produto_atual from ofertas where id = p_id and loja = l.id;
    if v_atual is null or v_atual = 'retirada' then raise exception 'Oferta não encontrada ou retirada pela administração.'; end if;
    if not _liq_mesmo_produto(v_produto_atual, p_produto) then
      raise exception 'Para anunciar outro produto, cadastre uma nova oferta e remova esta. Aqui só dá para corrigir o nome.';
    end if;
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

-- ---------- 3) histórico das ofertas ----------
create table if not exists oferta_historico (
  id bigint generated always as identity primary key,
  oferta bigint not null,                     -- sem vínculo: o registro fica mesmo se a oferta for removida
  loja uuid not null references lojas(id) on delete cascade,
  em timestamptz not null default now(),
  quem text not null,                         -- 'loja', 'organização (e-mail)' ou 'sistema'
  acao text not null,                         -- 'criou', 'alterou', 'removeu'
  antes jsonb, depois jsonb);
create index if not exists oferta_historico_oferta on oferta_historico (oferta, id);
create index if not exists oferta_historico_loja on oferta_historico (loja, id);
alter table oferta_historico enable row level security;
revoke all on oferta_historico from anon, authenticated;

create or replace function public._oferta_foto(o ofertas) returns jsonb language sql immutable as $$
  select jsonb_build_object('produto', o.produto, 'tipo', o.tipo, 'segmento', o.segmento, 'preco_antes', o.preco_antes, 'preco', o.preco,
    'pagamento', o.pagamento, 'pix_desconto', o.pix_desconto, 'quantidade', o.quantidade, 'valida_ate', o.valida_ate, 'destaque', o.destaque,
    'relampago_inicio', o.relampago_inicio, 'relampago_fim', o.relampago_fim, 'fotos', coalesce(array_length(o.fotos, 1), 0),
    'situacao', o.situacao, 'motivo', o.motivo)
$$;

create or replace function public._oferta_historico_trg() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_quem text; a jsonb; d jsonb;
begin
  v_quem := case when auth.uid() is not null
                 then 'organização (' || coalesce((select email from auth.users where id = auth.uid()), 'adm') || ')'
                 else 'loja' end;
  if tg_op = 'INSERT' then
    insert into oferta_historico (oferta, loja, quem, acao, depois) values (new.id, new.loja, v_quem, 'criou', _oferta_foto(new));
    return new;
  elsif tg_op = 'DELETE' then
    if exists (select 1 from lojas where id = old.loja) then    -- loja sendo apagada: o histórico vai junto
      insert into oferta_historico (oferta, loja, quem, acao, antes) values (old.id, old.loja, v_quem, 'removeu', _oferta_foto(old));
    end if;
    return old;
  end if;
  a := _oferta_foto(old); d := _oferta_foto(new);
  if a = d then return new; end if;
  if new.situacao = 'pendente' and coalesce(new.motivo, '') like 'Suspensa automaticamente%' and old.situacao <> 'pendente' then v_quem := 'sistema'; end if;
  -- guarda só os campos que mudaram
  insert into oferta_historico (oferta, loja, quem, acao, antes, depois)
  select new.id, new.loja, v_quem, 'alterou',
         jsonb_object_agg(x.key, x.value) , jsonb_object_agg(x.key, d -> x.key)
  from jsonb_each(a) x where x.value is distinct from d -> x.key;
  return new;
end $$;

drop trigger if exists oferta_historico_trg on ofertas;
create trigger oferta_historico_trg after insert or update or delete on ofertas
for each row execute function _oferta_historico_trg();

-- ofertas que já existem ganham um registro inicial
insert into oferta_historico (oferta, loja, em, quem, acao, depois)
select o.id, o.loja, o.criado_em, 'loja', 'criou', _oferta_foto(o) from ofertas o
where not exists (select 1 from oferta_historico h where h.oferta = o.id);

create or replace function public.adm_oferta_historico(p_oferta bigint default null, p_loja uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if p_oferta is null and p_loja is null then raise exception 'Informe a oferta ou a loja.'; end if;
  return coalesce((select jsonb_agg(x order by x_id desc) from (
    select h.id x_id, jsonb_build_object('oferta', h.oferta, 'em', h.em, 'quem', h.quem, 'acao', h.acao, 'antes', h.antes, 'depois', h.depois,
             'produto', coalesce(h.depois ->> 'produto', h.antes ->> 'produto', (select produto from ofertas where id = h.oferta))) x
    from oferta_historico h
    where (p_oferta is null or h.oferta = p_oferta) and (p_loja is null or h.loja = p_loja)
    order by h.id desc limit 300) t), '[]'::jsonb);
end $$;

-- ---------- 4) CNPJ da loja na oferta ----------
create or replace function public._liq_json(o ofertas, l lojas, p_fotos boolean) returns jsonb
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
                               'horario', l.horario, 'contato', l.contato, 'lat', l.lat, 'lng', l.lng, 'entrega', l.faz_entrega,
                               'cnpj', case when p_fotos then l.cnpj end))
$$;

-- painel da loja: diz se o compromisso já foi aceito
create or replace function public.loja_liquida(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); c liquida%rowtype;
begin
  select * into c from liquida where id = 1;
  if not _liq_pode_loja(l) then return jsonb_build_object('liberada', false); end if;
  return jsonb_build_object(
    'liberada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'publica', c.publica, 'min_ofertas', c.min_ofertas,
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'entrega', l.faz_entrega, 'horario', l.horario,
    'compromisso', l.teste or l.liquida_termo_em is not null, 'compromisso_em', l.liquida_termo_em,
    'segmentos', to_jsonb(_liq_segmentos()),
    'ofertas', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo,
                   'ver', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'ver'), 0),
                   'whatsapp', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'whatsapp'), 0))
                 order by o.criado_em) from ofertas o where o.loja = l.id), '[]'::jsonb));
end $$;

-- adm: cada loja mostra se aceitou o compromisso
create or replace function public.adm_liquida() returns jsonb
language plpgsql security definer set search_path = public as $$
declare c liquida%rowtype;
begin
  perform _so_adm();
  select * into c from liquida where id = 1;
  return jsonb_build_object(
    'ajustes', to_jsonb(c),
    'segmentos', to_jsonb(_liq_segmentos()),
    'totais', jsonb_build_object(
      'aprovadas', (select count(*) from ofertas where situacao = 'aprovada'),
      'pendentes', (select count(*) from ofertas where situacao = 'pendente'),
      'lojas', (select count(distinct loja) from ofertas where situacao = 'aprovada'),
      'ver', coalesce((select sum(n) from oferta_contagem where tipo = 'ver'), 0),
      'whatsapp', coalesce((select sum(n) from oferta_contagem where tipo = 'whatsapp'), 0),
      'rota', coalesce((select sum(n) from oferta_contagem where tipo = 'rota'), 0)),
    'pendentes', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo) order by o.atualizado_em)
        from ofertas o join lojas l on l.id = o.loja where o.situacao = 'pendente'), '[]'::jsonb),
    'avisos', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'texto', a.texto, 'em', a.criado_em, 'oferta', o.id,
                   'produto', o.produto, 'loja', l.nome, 'preco_antes', o.preco_antes, 'preco', o.preco, 'situacao', o.situacao) order by a.criado_em)
        from oferta_avisos a join ofertas o on o.id = a.oferta join lojas l on l.id = o.loja where a.resolvido_em is null), '[]'::jsonb),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'teste', l.liquida_teste,
                   'compromisso', l.teste or l.liquida_termo_em is not null, 'compromisso_em', l.liquida_termo_em,
                   'aprovadas', (select count(*) from ofertas o where o.loja = l.id and o.situacao = 'aprovada'),
                   'pendentes', (select count(*) from ofertas o where o.loja = l.id and o.situacao = 'pendente'),
                   'ver', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'ver'), 0),
                   'whatsapp', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'whatsapp'), 0),
                   'rota', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'rota'), 0))
                 order by l.nome) from lojas l where l.situacao = 'ativa'), '[]'::jsonb),
    'aprovadas', coalesce((select jsonb_agg(_liq_json(o, l, false) || jsonb_build_object('situacao', o.situacao,
                   'ver', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'ver'), 0),
                   'whatsapp', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'whatsapp'), 0)) order by l.nome, o.id)
        from ofertas o join lojas l on l.id = o.loja where o.situacao = 'aprovada'), '[]'::jsonb));
end $$;

-- ---------- permissões ----------
revoke execute on function
  public._liq_texto_suspeito(text, text), public._liq_mesmo_produto(text, text), public._oferta_foto(ofertas), public._oferta_historico_trg(),
  public.loja_liquida_compromisso(text, text), public.adm_oferta_historico(bigint, uuid)
from public, anon, authenticated;
grant execute on function public.loja_liquida_compromisso(text, text) to anon, authenticated;
grant execute on function public.adm_oferta_historico(bigint, uuid) to authenticated;
