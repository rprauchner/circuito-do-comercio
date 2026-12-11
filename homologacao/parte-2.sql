-- =====================================================================
-- HOMOLOGAÇÃO · PARTE 2 de 4
-- Monta o banco de TESTES (um projeto Supabase separado do real).
-- NUNCA rode no projeto real. Rode as partes em ordem: 1, 2, 3, 4.
-- Contém, nesta ordem: 19-clientes-argentinos.sql, 20-vitrine-permanente.sql, 21-ambiente-de-testes.sql, 22-remover-sorteio-lojas.sql, 23-experiencia-espanhol.sql, 24-traduzir-experiencias.sql, 25-separar-testes-do-natal.sql, 27-vitrine-por-loja.sql, 28-termo-3.0-publicidade.sql, 29-publicacao-imediata.sql, 30-natal-pronto-para-uso.sql (sem a limpeza de produção), 31-liquida-seguranca.sql, 32-recados.sql, 33-horario-dos-carimbos.sql, 34-meus-dados.sql, 35-resumo-dos-premios.sql, 36-experiencias-com-aceite.sql, 37-loja-edita-brindes.sql, 38-busca-da-vitrine.sql
-- =====================================================================


-- >>>>>>>>>> 19-clientes-argentinos.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · cadastro de clientes da Argentina
-- Rode no SQL Editor DEPOIS do 18-liquida-ofertas.sql (uma única vez).
--  * Brasileiros: CPF + WhatsApp com DDD (como antes).
--  * Argentinos: DNI + celular argentino (guardado como 549 + código de área + número).
--  * Um documento = um passaporte. O DNI, como o CPF, é guardado só como código.
-- =====================================================================

alter table public.clientes add column if not exists pais text not null default 'BR';

create or replace function public._dni_codigo(p text) returns text
language plpgsql stable security definer set search_path = public as $$
declare v_pepper text;
begin
  select valor into v_pepper from segredos where chave = 'cpf_pepper';
  return _hash(v_pepper || 'AR-DNI:' || regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g'));
end $$;

drop function if exists public.cadastrar_cliente(text, text, text, text, text);

create or replace function public.cadastrar_cliente(p_nome text, p_whatsapp text, p_senha text, p_termo text, p_cpf text, p_pais text default 'BR') returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_pais text := upper(coalesce(nullif(trim(p_pais), ''), 'BR'));
        v_fone text := _fone(p_whatsapp); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_id uuid;
        v_doc text := regexp_replace(coalesce(p_cpf, ''), '[^0-9]', '', 'g');
        v_codigo text; v_es boolean := v_pais = 'AR';
begin
  if v_pais not in ('BR', 'AR') then raise exception 'País inválido.'; end if;
  if length(trim(coalesce(p_nome, ''))) < 5 or position(' ' in trim(p_nome)) = 0 then
    raise exception '%', case when v_es then 'Ingresá nombre y apellido.' else 'Informe nome e sobrenome.' end;
  end if;
  if v_es then
    if v_fone !~ '^549[0-9]{10}$' then raise exception 'Ingresá el celular con característica, sin 0 y sin 15.'; end if;
  elsif v_fone !~ '^[0-9]{10,11}$' then raise exception 'Informe o WhatsApp com DDD.';
  end if;
  if coalesce(p_senha, '') !~ '^[0-9]{6}$' then
    raise exception '%', case when v_es then 'La clave debe tener 6 números.' else 'A senha precisa ter 6 números.' end;
  end if;
  if coalesce(p_termo, '') = '' then
    raise exception '%', case when v_es then 'Tenés que aceptar los términos de uso.' else 'É preciso aceitar o termo de adesão.' end;
  end if;

  if v_es then
    if v_doc !~ '^[0-9]{7,8}$' or v_doc ~ '^(\d)\1+$' then raise exception 'DNI inválido. Revisá los números.'; end if;
    v_codigo := _dni_codigo(v_doc);
  else
    if not _cpf_valido(v_doc) then raise exception 'CPF inválido. Confira os 11 números.'; end if;
    v_codigo := _cpf_codigo(v_doc);
  end if;

  if exists (select 1 from clientes where whatsapp = v_fone) then
    raise exception '%', case when v_es then 'Este celular ya tiene pasaporte. Tocá "Ya tengo" para entrar.' else 'Este WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.' end;
  end if;
  if exists (select 1 from clientes where cpf_codigo = v_codigo) then
    raise exception '%', case when v_es then 'Este DNI ya tiene un pasaporte. Tocá "Ya tengo" para entrar.' else 'Este CPF já tem um passaporte. Toque em "Já tenho" para entrar.' end;
  end if;

  insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, cpf_codigo, pais)
  values (trim(p_nome), v_fone, v_sal, _hash(v_sal || p_senha), p_termo, now(), v_codigo, v_pais)
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao(v_id));
exception when unique_violation then
  raise exception '%', case when v_es then 'Este documento o celular ya tiene pasaporte. Tocá "Ya tengo" para entrar.' else 'Este CPF ou WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.' end;
end $$;

revoke execute on function public._dni_codigo(text), public.cadastrar_cliente(text, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.cadastrar_cliente(text, text, text, text, text, text) to anon, authenticated;


-- >>>>>>>>>> 20-vitrine-permanente.sql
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


-- >>>>>>>>>> 21-ambiente-de-testes.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · ambiente de testes
-- Rode no SQL Editor DEPOIS do 20-vitrine-permanente.sql (uma única vez).
--  * Fecha a vitrine para todos: público e lojas reais não veem nada.
--  * Só a administração, as lojas de teste e os clientes de teste veem a
--    vitrine (em prévia). Clientes de teste veem só ofertas de lojas de teste.
--  * A administração cria lojas e clientes de teste com login pronto e apaga
--    tudo com "Apagar dados fictícios".
-- =====================================================================

-- ---------- 1) fecha a vitrine para todos ----------
update public.liquida set publica = false, todas_lojas = false where id = 1;
update public.lojas set liquida_teste = false where not demo;

-- ---------- 2) quem pode cadastrar ofertas: só lojas de teste (ou liberadas) ----------
create or replace function public._liq_pode_loja(l public.lojas) returns boolean
language sql stable security definer set search_path = public as $$
  select l.situacao = 'ativa' and (l.demo or l.liquida_teste or (select todas_lojas from liquida where id = 1))
$$;

-- cliente de teste? (sem erro quando não há sessão)
create or replace function public._cli_teste(p_token text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select k.demo from sessoes_cliente s join clientes k on k.id = s.cliente
                   where p_token is not null and s.token_hash = _hash(p_token)), false)
$$;

-- quem vê a vitrine fechada: 'adm' vê tudo; 'teste' vê só lojas de teste; null não vê
create or replace function public._liq_quem(p_token text) returns text
language sql stable security definer set search_path = public as $$
  select case when (select publica from liquida where id = 1) then 'publico'
              when coalesce(_papel() = 'adm', false) then 'adm'
              when _cli_teste(p_token) then 'teste' end
$$;

-- ---------- 3) vitrine com prévia para clientes de teste ----------
drop function if exists public.liquida_vitrine(text, text, text, int);
drop function if exists public.liquida_oferta(bigint);
drop function if exists public.liquida_favoritas(bigint[]);

create or replace function public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina int, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; v_quem text := _liq_quem(p_token); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), ''); v_so_teste boolean := v_quem = 'teste';
begin
  select * into c from liquida where id = 1;
  if v_quem is null then
    return jsonb_build_object('fechada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'campanha_ativa', _hoje_br() between c.d1 and c.d2);
  end if;
  return jsonb_build_object(
    'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'previa', not c.publica, 'teste', v_so_teste, 'segmentos', to_jsonb(_liq_segmentos()),
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'campanha_futura', _hoje_br() < c.d1,
    'total_ofertas', (select count(*) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'total_lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'relampago', coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.relampago_fim)
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo) and now() between o.relampago_inicio and o.relampago_fim), '[]'::jsonb),
    'pagina', v_pag,
    'ofertas', coalesce((select jsonb_agg(x.j order by x.k1, x.k2, x.id) from (
        select _liq_json(o, l, false) j, o.id,
          case p_ordem when 'preco' then o.preco else -(1 - o.preco / nullif(o.preco_antes, 0)) end k1,
          case when o.destaque then 0 else 1 end k2
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
          and (p_segmento is null or p_segmento = '' or (p_segmento = '__servicos' and o.tipo = 'servico') or o.segmento = p_segmento)
          and (v_busca is null or _sem_acento(o.produto || ' ' || l.nome || ' ' || o.segmento) like '%' || _sem_acento(v_busca) || '%')
        order by k1 nulls last, k2, o.id
        offset (v_pag - 1) * v_tam limit v_tam + 1) x), '[]'::jsonb));
end $$;

create or replace function public.liquida_favoritas(p_ids bigint[], p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_quem text := _liq_quem(p_token);
begin
  if v_quem is null then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.id desc)
    from ofertas o join lojas l on l.id = o.loja
    where o.id = any((coalesce(p_ids, '{}'::bigint[]))[1:60]) and _liq_vigente(o) and l.situacao = 'ativa' and (v_quem <> 'teste' or l.demo)), '[]'::jsonb);
end $$;

create or replace function public.liquida_oferta(p_id bigint, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_quem text := _liq_quem(p_token); o ofertas%rowtype; l lojas%rowtype;
begin
  if v_quem is null then raise exception 'A vitrine ainda não está aberta.'; end if;
  select * into o from ofertas where id = p_id;
  if not found or not _liq_vigente(o) then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  select * into l from lojas where id = o.loja and situacao = 'ativa' and (v_quem <> 'teste' or demo);
  if not found then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  return _liq_json(o, l, true) || jsonb_build_object('outras',
    (select count(*) from ofertas x where x.loja = l.id and _liq_vigente(x) and x.id <> o.id));
end $$;

-- o cliente é de teste? (o passaporte mostra o link da vitrine de teste)
drop function if exists public.cliente_teste(text);
create or replace function public.cliente_teste(p_token text) returns jsonb
language sql stable security definer set search_path = public as $$ select jsonb_build_object('teste', _cli_teste(p_token)) $$;

-- ---------- 4) administração: criar e listar dados de teste ----------
-- Lojas: CNPJ 00.000.000/0002-NN, senha demo2026. Clientes: WhatsApp (00) 90000-NNNN, senha 123456.
create or replace function public.adm_teste_criar(p_lojas int, p_clientes int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i int; n int; v_cod text; v_sal text; v_lojas int := 0; v_cli int := 0;
        lojas_n text[] := array['Loja Teste Moda','Loja Teste Calçados','Loja Teste Casa','Loja Teste Papelaria','Loja Teste Brinquedos',
                                'Loja Teste Café','Loja Teste Beleza','Loja Teste Ótica','Loja Teste Pet','Loja Teste Esportes'];
        nomes text[] := array['Ana Teste','Bruno Teste','Carla Teste','Diego Teste','Elisa Teste','Fábio Teste','Gabi Teste','Hugo Teste',
                              'Iara Teste','João Teste','Kátia Teste','Luís Teste','Marta Teste','Nico Teste','Olga Teste','Pedro Teste',
                              'Rita Teste','Saulo Teste','Tânia Teste','Vera Teste'];
begin
  perform _so_adm();
  if coalesce(p_lojas, 0) not between 0 and 10 or coalesce(p_clientes, 0) not between 0 and 20 then raise exception 'Até 10 lojas e 20 clientes de teste.'; end if;
  for i in 1..coalesce(p_lojas, 0) loop
    n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
    exit when n > 99;
    v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
    insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, sal, senha_hash, termo_versao, termo_em,
                       endereco, horario, contato, lat, lng, experiencia)
    values (v_cod, lojas_n[1 + (n - 1) % 10] || ' ' || n, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null, 'ativa', true,
            v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
            'Rua de Teste, ' || (100 + n), 'seg a sex 8h30 às 18h30, sáb 8h30 às 12h', '(55) 99999-00' || lpad(n::text, 2, '0'),
            -28.6578 + (random() - 0.5) * 0.01, -56.0045 + (random() - 0.5) * 0.01, 'Experiência de teste');
    v_lojas := v_lojas + 1;
  end loop;
  for i in 1..coalesce(p_clientes, 0) loop
    n := coalesce((select max(substr(whatsapp, 8)::int) from clientes where demo and whatsapp ~ '^0090000[0-9]{4}$'), 0) + 1;
    exit when n > 9999;
    v_sal := replace(gen_random_uuid()::text, '-', '');
    insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, demo)
    values (nomes[1 + (n - 1) % 20] || ' ' || n, '0090000' || lpad(n::text, 4, '0'), v_sal, _hash(v_sal || '123456'), 'teste', now(), true);
    v_cli := v_cli + 1;
  end loop;
  return jsonb_build_object('lojas', v_lojas, 'clientes', v_cli);
end $$;

create or replace function public.adm_teste_lista() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return jsonb_build_object(
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('nome', nome, 'codigo', codigo, 'cnpj', cnpj,
                 'ofertas', (select count(*) from ofertas o where o.loja = l.id)) order by codigo)
               from lojas l where demo and sal is not null and senha_hash is not null), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', nome, 'whatsapp', whatsapp) order by whatsapp)
               from clientes where demo and whatsapp ~ '^0090000[0-9]{4}$'), '[]'::jsonb),
    'outros', jsonb_build_object('lojas', (select count(*) from lojas where demo), 'clientes', (select count(*) from clientes where demo)));
end $$;

-- ---------- 5) permissões ----------
revoke execute on function
  public._cli_teste(text), public._liq_quem(text),
  public.liquida_vitrine(text, text, text, int, text), public.liquida_favoritas(bigint[], text), public.liquida_oferta(bigint, text),
  public.cliente_teste(text), public.adm_teste_criar(int, int), public.adm_teste_lista()
from public, anon, authenticated;
grant execute on function
  public.liquida_vitrine(text, text, text, int, text), public.liquida_favoritas(bigint[], text), public.liquida_oferta(bigint, text),
  public.cliente_teste(text)
to anon, authenticated;
grant execute on function public.adm_teste_criar(int, int), public.adm_teste_lista() to authenticated;


-- >>>>>>>>>> 22-remover-sorteio-lojas.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · remove o sorteio entre lojas
-- Rode no SQL Editor DEPOIS do 21-ambiente-de-testes.sql (uma única vez).
-- Apaga as funções, a tabela e todos os registros do sorteio entre lojas.
-- Não mexe no sorteio dos clientes nem em nenhum outro dado.
-- =====================================================================
drop function if exists public.adm_lojas_sortear();
drop function if exists public.adm_lojas_sorteio();
drop function if exists public._movimento_lojas(bigint);
drop table if exists public.sorteio_lojas;


-- >>>>>>>>>> 23-experiencia-espanhol.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · experiência da loja em espanhol
-- Rode no SQL Editor DEPOIS do 22-remover-sorteio-lojas.sql (uma única vez).
-- A loja pode escrever a experiência também em espanhol (opcional),
-- para os clientes que usam o site em espanhol.
-- =====================================================================
alter table public.lojas add column if not exists experiencia_es text;

drop function if exists public.loja_dados_salvar(text, text, text, text, double precision, double precision, text);
create or replace function public.loja_dados_salvar(p_token text, p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision,
  p_experiencia text, p_experiencia_es text default null) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_exp text := nullif(trim(coalesce(p_experiencia, '')), ''); v_es text := nullif(trim(coalesce(p_experiencia_es, '')), '');
begin
  if length(trim(coalesce(p_endereco, ''))) < 5 then raise exception 'Informe o endereço da loja.'; end if;
  if length(trim(coalesce(p_horario, ''))) < 3 then raise exception 'Informe o horário de funcionamento.'; end if;
  if length(regexp_replace(coalesce(p_contato, ''), '[^0-9]', '', 'g')) < 8 then raise exception 'Informe um telefone de contato da loja.'; end if;
  if not _pos_ok(p_lat, p_lng) then raise exception 'Posição no mapa inválida.'; end if;
  if length(v_exp) > 300 or length(v_es) > 300 then raise exception 'Descreva a experiência em até 300 caracteres.'; end if;
  update lojas set endereco = trim(p_endereco), horario = trim(p_horario), contato = trim(p_contato), lat = p_lat, lng = p_lng,
    experiencia = v_exp, experiencia_es = case when p_experiencia_es is null then experiencia_es else v_es end
  where id = l.id;
end $$;

-- a loja lê o próprio texto em espanhol para editar
create or replace function public.loja_experiencia_es(p_token text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object('texto', l.experiencia_es);
end $$;

create or replace function public.lojas_publicas() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
           'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'experiencia_es', l.experiencia_es,
           'lat', l.lat, 'lng', l.lng) order by l.nome), '[]'::jsonb)
  from lojas l where l.situacao = 'ativa'
$$;

revoke execute on function public.loja_dados_salvar(text, text, text, text, double precision, double precision, text, text), public.loja_experiencia_es(text) from public, anon, authenticated;
grant execute on function public.loja_dados_salvar(text, text, text, text, double precision, double precision, text, text), public.loja_experiencia_es(text) to anon, authenticated;
grant execute on function public.lojas_publicas() to anon, authenticated;


-- >>>>>>>>>> 24-traduzir-experiencias.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · tradução das experiências para espanhol
-- Rode no SQL Editor DEPOIS do 23-experiencia-espanhol.sql (uma única vez).
-- A administração vê as experiências de todas as lojas, traduz
-- automaticamente as que faltam e corrige o texto em espanhol.
-- =====================================================================
create or replace function public.adm_experiencias() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'experiencia', experiencia, 'experiencia_es', experiencia_es) order by nome)
    from lojas where situacao <> 'desativada' and nullif(trim(coalesce(experiencia, '')), '') is not null), '[]'::jsonb);
end $$;

create or replace function public.adm_experiencia_es_salvar(p_loja uuid, p_texto text) returns void
language plpgsql security definer set search_path = public as $$
declare v text := nullif(trim(coalesce(p_texto, '')), '');
begin
  perform _so_adm();
  if length(v) > 300 then raise exception 'Use até 300 caracteres.'; end if;
  update lojas set experiencia_es = v where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
end $$;

revoke execute on function public.adm_experiencias(), public.adm_experiencia_es_salvar(uuid, text) from public, anon, authenticated;
grant execute on function public.adm_experiencias(), public.adm_experiencia_es_salvar(uuid, text) to authenticated;


-- >>>>>>>>>> 25-separar-testes-do-natal.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · separar o ambiente de testes do Natal
-- Rode no SQL Editor, uma vez, DEPOIS do 24-traduzir-experiencias.sql.
--
-- O banco continua sendo UM SÓ: quem já tem cadastro no Circuito entra
-- no Liquida com o mesmo WhatsApp e a mesma senha, sem recadastro.
-- O que muda é que loja e cliente de teste passam a ser invisíveis em
-- TODA a parte do Natal: mapa, lista de lojas, carimbo, painel do adm,
-- painel da entidade e relatórios. Eles só existem na vitrine.
-- =====================================================================

-- ---------- 1) marca de teste ----------
alter table public.lojas    add column if not exists teste boolean not null default false;
alter table public.clientes add column if not exists teste boolean not null default false;

-- lojas TESTE01, TESTE02… e clientes (00) 90000-NNNN já criados
update public.lojas    set teste = true where codigo ~ '^TESTE[0-9]{2}$';
update public.clientes set teste = true where demo and whatsapp ~ '^0090000[0-9]{4}$';

create index if not exists lojas_teste_idx    on public.lojas (teste)    where teste;
create index if not exists clientes_teste_idx on public.clientes (teste) where teste;

-- ---------- 2) lista e mapa de lojas do cliente (Natal) ----------
create or replace function public.lojas_publicas() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
           'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'experiencia_es', l.experiencia_es,
           'lat', l.lat, 'lng', l.lng) order by l.nome), '[]'::jsonb)
  from lojas l where l.situacao = 'ativa' and not l.teste
$$;

-- ---------- 3) carimbo: loja de teste não carimba no Natal ----------
create or replace function public.pedir_carimbo(p_token text, p_codigo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype; l lojas%rowtype; n int;
begin
  select * into e from edicoes where atual;
  if not _aberta(e) then raise exception 'Os carimbos só são liberados nos dias do Circuito.'; end if;
  select * into l from lojas where codigo = upper(trim(coalesce(p_codigo, '')));
  if not found then raise exception 'QR Code ou código de loja não reconhecido.'; end if;
  if l.teste then raise exception 'Esta é uma loja de teste: ela não carimba o passaporte.'; end if;
  if l.situacao <> 'ativa' then raise exception 'Esta loja não está participando desta edição.'; end if;
  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id;
  if n >= 2 then raise exception 'Você já tem os dois carimbos desta loja.'; end if;
  insert into leituras (edicao, cliente, loja) values (e.id, c.id, l.id)
  on conflict (edicao, cliente, loja) do update set criado_em = now();
  return jsonb_build_object('loja', l.nome);
end $$;

-- ---------- 4) painel do adm: sem lojas e clientes de teste ----------
-- (eles continuam na aba Testes, com senha, código e contagem de ofertas)
create or replace function public.painel_adm() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'clientes', (select count(*) from clientes where not teste),
      'lojas_ativas', (select count(*) from lojas where situacao = 'ativa' and not teste),
      'lojas_pendentes', (select count(*) from lojas where situacao = 'pendente' and not teste),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'compras', (select count(*) from carimbos where edicao = e.id and tipo = 'compra'),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'leituras', (select count(*) from leituras where edicao = e.id),
      'demo', (select count(*) from clientes where demo) + (select count(*) from lojas where demo)),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
                 'situacao', l.situacao, 'demo', l.demo,
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'no_mapa', l.lat is not null,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_pend', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id and p.situacao = 'pendente'),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l where not l.teste), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c where not c.teste), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor, 'situacao', p.situacao,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.id = p.loja), p.oferecido_por),
                 'sorteio_ordem', (select s.ordem from sorteios s where s.id = p.sorteio), 'entregue_em', p.entregue_em,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = (select s.cupom from sorteios s where s.id = p.sorteio)),
                 'numero', (select q.numero from cupons q where q.id = (select s.cupom from sorteios s where s.id = p.sorteio))) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id),
    'sem_premio', (select count(*) from premios p where p.edicao = e.id and p.sorteio is null and p.situacao = 'aceito'),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste),
                                  'lojas', (select count(*) from lojas where termo_em is not null and not teste)));
end $$;

-- ---------- 5) relatórios: sem teste ----------
-- mesmos relatórios de antes, só com o filtro de teste
create or replace function public.adm_crm(p_busca text, p_segmento text, p_loja uuid, p_min int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  return coalesce((select jsonb_agg(x.j) from (
    select jsonb_build_object(
             'nome', b.nome, 'whatsapp', b.whatsapp, 'criado_em', b.criado_em, 'termo_em', b.termo_em,
             'visitas', b.visitas, 'compras', b.compras, 'carimbos', b.carimbos, 'cupons', b.cupons,
             'ultimo', b.ultimo, 'lojas', b.lojas, 'lojas_compra', b.lojas_compra, 'premio', b.premio) j,
           b.nome
    from (
      select c.id, c.nome, c.whatsapp, c.criado_em, c.termo_em,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'visita') visitas,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra') compras,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id) carimbos,
        (select count(*) from cupons q where q.edicao = v_ed and q.cliente = c.id) cupons,
        (select max(k.criado_em) from carimbos k where k.edicao = v_ed and k.cliente = c.id) ultimo,
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja where k.edicao = v_ed and k.cliente = c.id) lojas,
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra') lojas_compra,
        (select min(s.ordem) from sorteios s join cupons q on q.id = s.cupom where s.edicao = v_ed and q.cliente = c.id) premio
      from clientes c
      where not c.teste
        and (coalesce(p_busca, '') = ''
             or c.nome ilike '%' || p_busca || '%'
             or (length(regexp_replace(coalesce(p_busca, ''), '\D', '', 'g')) >= 3 and c.whatsapp like '%' || regexp_replace(p_busca, '\D', '', 'g') || '%'))
        and (p_loja is null or exists (select 1 from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.loja = p_loja))
    ) b
    where (p_min is null or b.carimbos >= p_min)
      and (coalesce(p_segmento, '') = ''
           or (p_segmento = 'compra' and b.compras > 0)
           or (p_segmento = 'so_visita' and b.visitas > 0 and b.compras = 0)
           or (p_segmento = 'com_cupom' and b.cupons > 0)
           or (p_segmento = 'premiado' and b.premio is not null))
    order by b.nome
    limit 5000) x), '[]'::jsonb);
end $$;

create or replace function public.adm_carimbos(p_loja uuid, p_tipo text, p_de date, p_ate date, p_busca text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  return coalesce((select jsonb_agg(x.j) from (
    select jsonb_build_object('em', k.criado_em, 'cliente', c.nome, 'whatsapp', c.whatsapp, 'loja', l.nome, 'tipo', k.tipo) j
    from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja
    where k.edicao = v_ed and not c.teste and not l.teste
      and (p_loja is null or k.loja = p_loja)
      and (coalesce(p_tipo, '') = '' or k.tipo = p_tipo)
      and (p_de is null or (k.criado_em at time zone 'America/Sao_Paulo')::date >= p_de)
      and (p_ate is null or (k.criado_em at time zone 'America/Sao_Paulo')::date <= p_ate)
      and (coalesce(p_busca, '') = '' or c.nome ilike '%' || p_busca || '%')
    order by k.criado_em desc, k.id desc
    limit 5000) x), '[]'::jsonb);
end $$;

-- ---------- 6) novas lojas e clientes de teste já nascem marcados ----------
create or replace function public.adm_teste_criar(p_lojas int, p_clientes int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i int; n int; v_cod text; v_sal text; v_lojas int := 0; v_cli int := 0;
        lojas_n text[] := array['Loja Teste Moda','Loja Teste Calçados','Loja Teste Casa','Loja Teste Papelaria','Loja Teste Brinquedos',
                                'Loja Teste Café','Loja Teste Beleza','Loja Teste Ótica','Loja Teste Pet','Loja Teste Esportes'];
        nomes text[] := array['Ana Teste','Bruno Teste','Carla Teste','Diego Teste','Elisa Teste','Fábio Teste','Gabi Teste','Hugo Teste',
                              'Iara Teste','João Teste','Kátia Teste','Luís Teste','Marta Teste','Nico Teste','Olga Teste','Pedro Teste',
                              'Rita Teste','Saulo Teste','Tânia Teste','Vera Teste'];
begin
  perform _so_adm();
  if coalesce(p_lojas, 0) not between 0 and 10 or coalesce(p_clientes, 0) not between 0 and 20 then raise exception 'Até 10 lojas e 20 clientes de teste.'; end if;
  for i in 1..coalesce(p_lojas, 0) loop
    n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
    exit when n > 99;
    v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
    insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash, termo_versao, termo_em,
                       endereco, horario, contato, lat, lng, experiencia, liquida_teste)
    values (v_cod, lojas_n[1 + (n - 1) % 10] || ' ' || n, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null, 'ativa', true, true,
            v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
            'Rua de Teste, ' || (100 + n), 'seg a sex 8h30 às 18h30, sáb 8h30 às 12h', '(55) 99999-00' || lpad(n::text, 2, '0'),
            -28.6578 + (random() - 0.5) * 0.01, -56.0045 + (random() - 0.5) * 0.01, 'Experiência de teste', true);
    v_lojas := v_lojas + 1;
  end loop;
  for i in 1..coalesce(p_clientes, 0) loop
    n := coalesce((select max(substr(whatsapp, 8)::int) from clientes where demo and whatsapp ~ '^0090000[0-9]{4}$'), 0) + 1;
    exit when n > 9999;
    v_sal := replace(gen_random_uuid()::text, '-', '');
    insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, demo, teste)
    values (nomes[1 + (n - 1) % 20] || ' ' || n, '0090000' || lpad(n::text, 4, '0'), v_sal, _hash(v_sal || '123456'), 'teste', now(), true, true);
    v_cli := v_cli + 1;
  end loop;
  return jsonb_build_object('lojas', v_lojas, 'clientes', v_cli);
end $$;

-- ---------- 7) vitrine aberta (só o site do Liquida tem essas páginas) ----------
-- O site de produção não leva as pastas /liquida/ e /ofertas/, então abrir a
-- vitrine aqui não muda nada no Natal: quem acessa é só o site de testes.
update public.liquida set publica = true where id = 1;

-- ---------- 8) permissões (as mesmas de antes) ----------
revoke execute on function
  public.lojas_publicas(), public.pedir_carimbo(text, text), public.painel_adm(),
  public.adm_crm(text, text, uuid, int), public.adm_carimbos(uuid, text, date, date, text), public.adm_teste_criar(int, int)
from public, anon, authenticated;
grant execute on function public.lojas_publicas(), public.pedir_carimbo(text, text) to anon, authenticated;
grant execute on function public.painel_adm(),
  public.adm_crm(text, text, uuid, int), public.adm_carimbos(uuid, text, date, date, text), public.adm_teste_criar(int, int) to authenticated;

-- ---------- 9) conferência ----------
select (select count(*) from public.lojas where teste)    as lojas_de_teste,
       (select count(*) from public.clientes where teste) as clientes_de_teste,
       (select count(*) from public.lojas where situacao = 'ativa' and not teste) as lojas_do_natal,
       (select publica from public.liquida where id = 1)  as vitrine_aberta;


-- >>>>>>>>>> 27-vitrine-por-loja.sql
-- =====================================================================
-- LIQUIDA · navegar a vitrine por loja
-- Rode no SQL Editor DEPOIS do 26-dados-liquida-teste.sql (uma única vez).
--  * liquida_lojas(): as lojas que têm oferta no ar, com contagem, menor
--    preço, maior desconto e os segmentos de cada uma.
--  * liquida_vitrine() ganha o filtro p_loja, para listar as ofertas de
--    uma loja só.
-- A regra de quem enxerga a vitrine não muda: continua valendo _liq_quem.
-- =====================================================================

-- ---------- 1) lojas da vitrine ----------
create or replace function public.liquida_lojas(p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_quem text := _liq_quem(p_token); v_so_teste boolean := v_quem = 'teste';
begin
  if v_quem is null then return jsonb_build_object('fechada', true); end if;
  return jsonb_build_object('lojas', coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
             'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato,
             'lat', l.lat, 'lng', l.lng, 'entrega', l.faz_entrega,
             'ofertas', t.n, 'servicos', t.ns, 'menor_preco', t.menor, 'desconto_max', t.dmax,
             'segmentos', t.segs) order by t.n desc, l.nome)
      from lojas l
      join lateral (
        select count(*) n,
               count(*) filter (where o.tipo = 'servico') ns,
               min(o.preco) menor,
               max(case when o.preco_antes is not null and o.preco is not null
                        then round((1 - o.preco / nullif(o.preco_antes, 0)) * 100) end) dmax,
               coalesce(jsonb_agg(distinct o.segmento), '[]'::jsonb) segs
          from ofertas o
         where o.loja = l.id and _liq_vigente(o)) t on t.n > 0
     where l.situacao = 'ativa' and (not v_so_teste or l.demo)), '[]'::jsonb));
end $$;

-- ---------- 2) vitrine com filtro de loja ----------
drop function if exists public.liquida_vitrine(text, text, text, int, text);
create or replace function public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina int,
                                                  p_token text default null, p_loja uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; v_quem text := _liq_quem(p_token); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), ''); v_so_teste boolean := v_quem = 'teste';
        v_loja_nome text;
begin
  select * into c from liquida where id = 1;
  if v_quem is null then
    return jsonb_build_object('fechada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'campanha_ativa', _hoje_br() between c.d1 and c.d2);
  end if;
  if p_loja is not null then
    select nome into v_loja_nome from lojas where id = p_loja and situacao = 'ativa' and (not v_so_teste or demo);
    if v_loja_nome is null then raise exception 'Loja não encontrada na vitrine.'; end if;
  end if;
  return jsonb_build_object(
    'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'previa', not c.publica, 'teste', v_so_teste, 'segmentos', to_jsonb(_liq_segmentos()),
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'campanha_futura', _hoje_br() < c.d1,
    'loja_nome', v_loja_nome,
    'total_ofertas', (select count(*) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'total_lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'relampago', coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.relampago_fim)
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo) and now() between o.relampago_inicio and o.relampago_fim), '[]'::jsonb),
    'pagina', v_pag,
    'ofertas', coalesce((select jsonb_agg(x.j order by x.k1, x.k2, x.id) from (
        select _liq_json(o, l, false) j, o.id,
          case p_ordem when 'preco' then o.preco else -(1 - o.preco / nullif(o.preco_antes, 0)) end k1,
          case when o.destaque then 0 else 1 end k2
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
          and (p_loja is null or o.loja = p_loja)
          and (p_segmento is null or p_segmento = '' or (p_segmento = '__servicos' and o.tipo = 'servico') or o.segmento = p_segmento)
          and (v_busca is null or _sem_acento(o.produto || ' ' || l.nome || ' ' || o.segmento) like '%' || _sem_acento(v_busca) || '%')
        order by k1 nulls last, k2, o.id
        offset (v_pag - 1) * v_tam limit v_tam + 1) x), '[]'::jsonb));
end $$;

-- ---------- 3) permissões ----------
revoke execute on function
  public.liquida_lojas(text), public.liquida_vitrine(text, text, text, int, text, uuid)
from public, anon, authenticated;
grant execute on function
  public.liquida_lojas(text), public.liquida_vitrine(text, text, text, int, text, uuid)
to anon, authenticated;

-- ---------- 4) conferência ----------
select jsonb_array_length(public.liquida_lojas()->'lojas') as lojas_na_vitrine,
       public.liquida_vitrine(null, null, null, 1)->>'total_ofertas' as ofertas;


-- >>>>>>>>>> 28-termo-3.0-publicidade.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · termo versão 3.0 aprovado pelo advogado
-- Rode no SQL Editor, uma vez, DEPOIS do 27-vitrine-por-loja.sql.
--  * autorização facultativa de publicidade (cláusulas 3.3, 9.1 a 9.4)
--  * cadastro grava a escolha junto com a versão do termo aceita
--  * cliente liga e desliga a autorização sozinho (cláusula 9.3)
--  * rotina de anonimização dos 90 dias (cláusulas 5.1 e 5.2)
-- =====================================================================

-- ---------- 1) a autorização ----------
alter table public.clientes add column if not exists publicidade boolean not null default false;
alter table public.clientes add column if not exists publicidade_em timestamptz;

comment on column public.clientes.publicidade is
  'Autorização facultativa de comunicações promocionais (cláusula 9 do termo). Nunca é requisito para participar.';

-- ---------- 2) cadastro com a caixa facultativa ----------
drop function if exists public.cadastrar_cliente(text, text, text, text, text, text);

create or replace function public.cadastrar_cliente(p_nome text, p_whatsapp text, p_senha text, p_termo text,
                                                    p_cpf text, p_pais text default 'BR',
                                                    p_publicidade boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_pais text := upper(coalesce(nullif(trim(p_pais), ''), 'BR'));
        v_fone text := _fone(p_whatsapp); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_id uuid;
        v_doc text := regexp_replace(coalesce(p_cpf, ''), '[^0-9]', '', 'g');
        v_codigo text; v_es boolean := v_pais = 'AR'; v_pub boolean := coalesce(p_publicidade, false);
begin
  if v_pais not in ('BR', 'AR') then raise exception 'País inválido.'; end if;
  if length(trim(coalesce(p_nome, ''))) < 5 or position(' ' in trim(p_nome)) = 0 then
    raise exception '%', case when v_es then 'Ingresá nombre y apellido.' else 'Informe nome e sobrenome.' end;
  end if;
  if v_es then
    if v_fone !~ '^549[0-9]{10}$' then raise exception 'Ingresá el celular con característica, sin 0 y sin 15.'; end if;
  else
    if v_fone !~ '^[0-9]{10,11}$' then raise exception 'Informe o WhatsApp com DDD.'; end if;
  end if;
  if length(coalesce(p_senha, '')) < 6 then
    raise exception '%', case when v_es then 'La clave debe tener 6 números.' else 'A senha precisa ter 6 números.' end;
  end if;
  if coalesce(p_termo, '') = '' then
    raise exception '%', case when v_es then 'Tenés que aceptar los términos de uso.' else 'É preciso aceitar o termo de adesão.' end;
  end if;

  if v_es then
    if v_doc !~ '^[0-9]{7,8}$' or v_doc ~ '^(\d)\1+$' then raise exception 'DNI inválido. Revisá los números.'; end if;
    v_codigo := _dni_codigo(v_doc);
  else
    if not _cpf_valido(v_doc) then raise exception 'CPF inválido. Confira os 11 números.'; end if;
    v_codigo := _cpf_codigo(v_doc);
  end if;

  if exists (select 1 from clientes where whatsapp = v_fone) then
    raise exception '%', case when v_es then 'Este celular ya tiene pasaporte. Tocá "Ya tengo" para entrar.' else 'Este WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.' end;
  end if;
  if exists (select 1 from clientes where cpf_codigo = v_codigo) then
    raise exception '%', case when v_es then 'Este DNI ya tiene un pasaporte. Tocá "Ya tengo" para entrar.' else 'Este CPF já tem um passaporte. Toque em "Já tenho" para entrar.' end;
  end if;

  insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, cpf_codigo, pais,
                        publicidade, publicidade_em)
  values (trim(p_nome), v_fone, v_sal, _hash(v_sal || p_senha), p_termo, now(), v_codigo, v_pais,
          v_pub, case when v_pub then now() end)
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao(v_id));
exception when unique_violation then
  raise exception '%', case when v_es then 'Este documento o celular ya tiene pasaporte. Tocá "Ya tengo" para entrar.' else 'Este CPF ou WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.' end;
end $$;

-- ---------- 3) o cliente muda de ideia quando quiser (cláusula 9.3) ----------
-- p_on nulo apenas lê a escolha atual; true ou false grava.
create or replace function public.cliente_publicidade(p_token text, p_on boolean default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token);
begin
  if p_on is null then return jsonb_build_object('publicidade', c.publicidade); end if;
  update clientes set publicidade = p_on, publicidade_em = case when p_on then now() end where id = c.id;
  return jsonb_build_object('publicidade', p_on);
end $$;

-- ---------- 4) anonimização dos 90 dias (cláusulas 5.1 e 5.2) ----------
-- Anonimiza quem participou apenas de edições encerradas há mais de 90 dias.
-- Mantém as estatísticas da campanha: carimbos, cupons e sorteios continuam,
-- sem nome, sem WhatsApp, sem documento e sem senha.
create or replace function public.anonimizar_vencidos(p_dias int default 90) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_corte timestamptz := now() - (greatest(coalesce(p_dias, 90), 1) || ' days')::interval;
        v_n int;
begin
  perform _so_adm();
  with alvo as (
    select c.id from clientes c
     where not c.demo and not c.teste
       and c.nome <> 'Participante anonimizado'
       and not exists (
         select 1 from carimbos k join edicoes e on e.id = k.edicao
          where k.cliente = c.id and (e.atual or e.encerrada_em is null or e.encerrada_em > v_corte))
       and c.criado_em < v_corte)
  update clientes c
     set nome = 'Participante anonimizado',
         whatsapp = 'anon' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 12),
         cpf_codigo = null,
         senha_hash = _hash(gen_random_uuid()::text),
         sal = replace(gen_random_uuid()::text, '-', ''),
         publicidade = false,
         publicidade_em = null
    from alvo a where a.id = c.id;
  get diagnostics v_n = row_count;
  delete from sessoes_cliente s
   where s.cliente in (select id from clientes where nome = 'Participante anonimizado');
  return jsonb_build_object('anonimizados', v_n, 'corte', v_corte::date);
end $$;

-- ---------- 5) permissões ----------
revoke execute on function
  public.cadastrar_cliente(text, text, text, text, text, text, boolean),
  public.cliente_publicidade(text, boolean),
  public.anonimizar_vencidos(int)
from public, anon, authenticated;
grant execute on function
  public.cadastrar_cliente(text, text, text, text, text, text, boolean),
  public.cliente_publicidade(text, boolean)
to anon, authenticated;
grant execute on function public.anonimizar_vencidos(int) to authenticated;

-- ---------- 6) conferência ----------
select (select count(*) from public.clientes where publicidade) as com_autorizacao,
       (select count(*) from public.clientes) as clientes;


-- >>>>>>>>>> 29-publicacao-imediata.sql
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


-- >>>>>>>>>> 30-sem-limpeza.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Natal pronto para uso (a Liquida continua em testes)
-- Rode no SQL Editor, uma vez, DEPOIS do 29-publicacao-imediata.sql.
-- No fim aparece uma tabela com o que foi feito.
--
-- 1) Blindagem do Natal contra dados de teste
--    - passaporte de teste não carimba, nem em loja real;
--    - loja de teste não cadastra brinde nem vale-compras do Natal;
--    - o sorteio e a contagem de cupons da entidade ignoram clientes de teste;
--    - o botão "Apagar dados fictícios" do adm do Natal passa a apagar só
--      os exemplos da apresentação. O ambiente de testes da Liquida só é
--      apagado pela aba Testes do site de testes.
-- 2) Limpeza
--    - apaga as lojas, os clientes e os prêmios de exemplo da apresentação;
--    - apaga brindes e vales que lojas de teste tenham cadastrado;
--    - como o Natal ainda não começou (antes de 04/12/2026), zera os
--      carimbos, cupons, leituras de QR e sorteios feitos nos ensaios;
--    - se os carimbos estiverem em "Liberado agora", passa para
--      "Automático nas datas" (abre sozinho no primeiro dia e fecha
--      depois do último).
--
-- NÃO mexe em: lojas e clientes reais, brindes e vales das lojas reais,
-- prêmios do sorteio montados pelo adm, nem no ambiente de testes da
-- Liquida (lojas de teste, ofertas e clientes de teste continuam).
-- Pode rodar de novo sem problema: na segunda vez não acha nada para apagar.
-- =====================================================================

-- ---------- 1a) passaporte de teste não carimba ----------
create or replace function public.pedir_carimbo(p_token text, p_codigo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype; l lojas%rowtype; n int;
begin
  if c.teste then raise exception 'Este passaporte é de teste: ele não carimba no Circuito.'; end if;
  select * into e from edicoes where atual;
  if not _aberta(e) then raise exception 'Os carimbos só são liberados nos dias do Circuito.'; end if;
  select * into l from lojas where codigo = upper(trim(coalesce(p_codigo, '')));
  if not found then raise exception 'QR Code ou código de loja não reconhecido.'; end if;
  if l.teste then raise exception 'Esta é uma loja de teste: ela não carimba o passaporte.'; end if;
  if l.situacao <> 'ativa' then raise exception 'Esta loja não está participando desta edição.'; end if;
  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id;
  if n >= 2 then raise exception 'Você já tem os dois carimbos desta loja.'; end if;
  insert into leituras (edicao, cliente, loja) values (e.id, c.id, l.id)
  on conflict (edicao, cliente, loja) do update set criado_em = now();
  return jsonb_build_object('loja', l.nome);
end $$;

-- ---------- 1b) loja de teste não oferece brinde nem vale no Natal ----------
create or replace function public.loja_premio_add(p_token text, p_tipo text, p_valor numeric, p_descricao text, p_qtd int) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_ed bigint; v_nome text; v_valor numeric;
        v_limite_vale constant numeric := 500; v_limite_loja constant numeric := 5000;
begin
  if l.teste then raise exception 'Esta é uma loja de teste: ela não oferece brindes nem vales no Circuito.'; end if;
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select id into v_ed from edicoes where atual;
  if p_qtd is null or p_qtd < 1 or p_qtd > 20 then raise exception 'A quantidade deve ficar entre 1 e 20.'; end if;
  if (select count(*) from premios where edicao = v_ed and loja = l.id) + p_qtd > 60 then raise exception 'Limite de 60 itens por loja. Fale com a administração.'; end if;
  if p_tipo = 'vale' then
    if p_valor is null or p_valor <= 0 then raise exception 'Informe o valor do vale-compras.'; end if;
    if p_valor > v_limite_vale then raise exception 'Cada vale-compras pode ter no máximo R$ 500,00. Para valor maior, fale com a administração.'; end if;
    v_valor := round(p_valor, 2);
    if (select coalesce(sum(valor), 0) from premios where edicao = v_ed and loja = l.id) + v_valor * p_qtd > v_limite_loja then
      raise exception 'Sua loja chegaria a mais de R$ 5.000,00 em vales-compras nesta edição. Reduza a quantidade ou o valor.';
    end if;
    v_nome := 'Vale-compras de R$ ' || replace(to_char(v_valor, 'FM999999990.00'), '.', ',');
  elsif p_tipo = 'brinde' then
    v_nome := trim(coalesce(p_descricao, ''));
    if length(v_nome) < 3 then raise exception 'Descreva o brinde.'; end if;
    if length(v_nome) > 80 then raise exception 'Descreva o brinde em até 80 caracteres.'; end if;
  else
    raise exception 'Escolha brinde ou vale-compras.';
  end if;
  insert into premios (edicao, nome, loja, valor, situacao) select v_ed, v_nome, l.id, v_valor, 'pendente' from generate_series(1, p_qtd);
end $$;

-- ---------- 1c) sorteio: cupom de cliente de teste nunca é sorteado ----------
create or replace function public.sortear(p_sorteio bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype; s sorteios%rowtype; v_c bigint;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  perform pg_advisory_xact_lock(e.id);
  select * into s from sorteios where id = p_sorteio and edicao = e.id;
  if not found then raise exception 'Prêmio não encontrado.'; end if;
  if s.cupom is not null then raise exception 'Este prêmio já foi sorteado.'; end if;
  if not exists (select 1 from premios where sorteio = s.id) then raise exception 'Este prêmio ainda não tem vale-compras.'; end if;
  select q.id into v_c from cupons q
  where q.edicao = e.id
    and q.cliente not in (select id from clientes where teste)
    and q.cliente not in (select q2.cliente from sorteios s2 join cupons q2 on q2.id = s2.cupom where s2.edicao = e.id)
  order by gen_random_uuid() limit 1;
  if v_c is null then raise exception 'Não há cupons disponíveis para sortear.'; end if;
  update sorteios set cupom = v_c, sorteado_em = now() where id = s.id;
  return (select jsonb_build_object('numero', q.numero, 'nome', c.nome, 'ordem', s.ordem) from cupons q join clientes c on c.id = q.cliente where q.id = v_c);
end $$;

-- ---------- 1d) painel da entidade: contagem de cupons sem teste ----------
-- (continua mostrando só prêmios, total de cupons e número + nome do ganhador)
create or replace function public.painel_entidade() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'entidade', (select coalesce(entidade, 'Administração') from equipe where usuario = auth.uid()),
    'edicao', jsonb_build_object('nome', e.nome),
    'cupons_total', (select count(*) from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id and not c.teste),
    'sorteios', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'sorteado_em', s.sorteado_em,
                   'qtd', (select count(*) from premios p where p.sorteio = s.id),
                   'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
                   'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome) end) order by s.ordem)
                 from sorteios s left join cupons q on q.id = s.cupom left join clientes c on c.id = q.cliente where s.edicao = e.id), '[]'::jsonb));
end $$;

-- ---------- 1e) painel do adm: "dados fictícios" conta só os exemplos da apresentação ----------
create or replace function public.painel_adm() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'clientes', (select count(*) from clientes where not teste),
      'lojas_ativas', (select count(*) from lojas where situacao = 'ativa' and not teste),
      'lojas_pendentes', (select count(*) from lojas where situacao = 'pendente' and not teste),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'compras', (select count(*) from carimbos where edicao = e.id and tipo = 'compra'),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'leituras', (select count(*) from leituras where edicao = e.id),
      'demo', (select count(*) from clientes where demo and not teste) + (select count(*) from lojas where demo and not teste)),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
                 'situacao', l.situacao, 'demo', l.demo,
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'no_mapa', l.lat is not null,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_pend', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id and p.situacao = 'pendente'),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l where not l.teste), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c where not c.teste), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor, 'situacao', p.situacao,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.id = p.loja), p.oferecido_por),
                 'sorteio_ordem', (select s.ordem from sorteios s where s.id = p.sorteio), 'entregue_em', p.entregue_em,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = (select s.cupom from sorteios s where s.id = p.sorteio)),
                 'numero', (select q.numero from cupons q where q.id = (select s.cupom from sorteios s where s.id = p.sorteio))) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id),
    'sem_premio', (select count(*) from premios p where p.edicao = e.id and p.sorteio is null and p.situacao = 'aceito'),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste),
                                  'lojas', (select count(*) from lojas where termo_em is not null and not teste)));
end $$;

-- ---------- 1f) apagar dados fictícios ----------
-- Sem parâmetro (adm do Natal): só os exemplos da apresentação.
-- Com p_tudo = true (aba Testes do site de testes): tudo, inclusive o ambiente de testes da Liquida.
drop function if exists public.adm_apagar_demo();
create or replace function public.adm_apagar_demo(p_tudo boolean default false) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if coalesce(p_tudo, false) then
    delete from premios where demo;
    delete from clientes where demo;
    delete from lojas where demo;
  else
    delete from premios p where p.demo and not exists (select 1 from lojas l where l.id = p.loja and l.teste);
    delete from clientes where demo and not teste;
    delete from lojas where demo and not teste;
  end if;
end $$;
revoke execute on function public.adm_apagar_demo(boolean) from public, anon;
grant execute on function public.adm_apagar_demo(boolean) to authenticated;




-- >>>>>>>>>> 31-liquida-seguranca.sql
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


-- >>>>>>>>>> 32-recados.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Recados: canal entre a organização e as lojas
-- Rode no SQL Editor, uma vez, DEPOIS do 31-liquida-seguranca.sql.
--
-- - Recado: a organização escreve para todas as lojas ou para uma só.
--   Aparece no painel da loja, que confirma com "Li". A organização vê
--   quantas leram e quais faltam.
-- - Conversa: a loja escreve para a organização e recebe a resposta no
--   próprio painel. Uma conversa por loja.
-- Nada é enviado por WhatsApp ou e-mail. Não mexe em mais nada.
-- =====================================================================

create table if not exists recados (
  id bigint generated always as identity primary key,
  criado_em timestamptz not null default now(),
  autor uuid,
  loja uuid references lojas(id) on delete cascade,      -- vazio = todas as lojas
  titulo text not null,
  texto text not null,
  importante boolean not null default false,
  arquivado_em timestamptz);
create table if not exists recado_leituras (
  recado bigint not null references recados(id) on delete cascade,
  loja uuid not null references lojas(id) on delete cascade,
  lido_em timestamptz not null default now(),
  primary key (recado, loja));
create table if not exists loja_mensagens (
  id bigint generated always as identity primary key,
  loja uuid not null references lojas(id) on delete cascade,
  criado_em timestamptz not null default now(),
  de text not null check (de in ('loja', 'adm')),
  autor uuid,
  texto text not null,
  lida_em timestamptz);
create index if not exists loja_mensagens_loja on loja_mensagens (loja, id);
alter table recados enable row level security;
alter table recado_leituras enable row level security;
alter table loja_mensagens enable row level security;
revoke all on recados, recado_leituras, loja_mensagens from anon, authenticated;

-- ---------- organização ----------
create or replace function public.adm_recado_enviar(p_titulo text, p_texto text, p_loja uuid default null, p_importante boolean default false) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_id bigint; v_t text := trim(coalesce(p_titulo, '')); v_x text := trim(coalesce(p_texto, ''));
begin
  perform _so_adm();
  if length(v_t) < 3 or length(v_t) > 80 then raise exception 'O título precisa ter de 3 a 80 letras.'; end if;
  if length(v_x) < 3 or length(v_x) > 1000 then raise exception 'O recado precisa ter de 3 a 1000 letras.'; end if;
  if p_loja is not null and not exists (select 1 from lojas where id = p_loja) then raise exception 'Loja não encontrada.'; end if;
  insert into recados (autor, loja, titulo, texto, importante) values (auth.uid(), p_loja, v_t, v_x, coalesce(p_importante, false)) returning id into v_id;
  return v_id;
end $$;

create or replace function public.adm_recado_arquivar(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update recados set arquivado_em = now() where id = p_id and arquivado_em is null;
end $$;

create or replace function public.adm_recados() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return jsonb_build_object(
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome) order by l.nome) from lojas l where l.situacao <> 'desativada' and not l.teste), '[]'::jsonb),
    'recados', coalesce((select jsonb_agg(x order by x_id desc) from (
        select r.id x_id, jsonb_build_object('id', r.id, 'em', r.criado_em, 'titulo', r.titulo, 'texto', r.texto, 'importante', r.importante,
                 'loja', (select nome from lojas where id = r.loja),
                 'alvo', (select count(*) from lojas l where l.situacao = 'ativa' and not l.teste and (r.loja is null or l.id = r.loja)),
                 'lidos', (select count(*) from recado_leituras k join lojas l on l.id = k.loja where k.recado = r.id and l.situacao = 'ativa' and not l.teste),
                 'faltam', coalesce((select jsonb_agg(l.nome order by l.nome) from lojas l where l.situacao = 'ativa' and not l.teste and (r.loja is null or l.id = r.loja)
                                      and not exists (select 1 from recado_leituras k where k.recado = r.id and k.loja = l.id)), '[]'::jsonb)) x
        from recados r where r.arquivado_em is null order by r.id desc limit 30) t), '[]'::jsonb),
    'conversas', coalesce((select jsonb_agg(jsonb_build_object('loja', l.id, 'nome', l.nome, 'ultima', u.texto, 'ultima_em', u.criado_em, 'de', u.de,
                 'nao_lidas', (select count(*) from loja_mensagens m where m.loja = l.id and m.de = 'loja' and m.lida_em is null)) order by u.criado_em desc)
        from lojas l join lateral (select * from loja_mensagens m where m.loja = l.id order by m.id desc limit 1) u on true), '[]'::jsonb),
    'novas', (select count(*) from loja_mensagens where de = 'loja' and lida_em is null));
end $$;

create or replace function public.adm_recados_novas() returns int
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return (select count(*) from loja_mensagens where de = 'loja' and lida_em is null);
end $$;

create or replace function public._conversa_json(p_loja uuid) returns jsonb language sql stable as $$
  select coalesce(jsonb_agg(jsonb_build_object('de', m.de, 'texto', m.texto, 'em', m.criado_em) order by m.id), '[]'::jsonb)
  from (select * from loja_mensagens where loja = p_loja order by id desc limit 100) m
$$;

create or replace function public.adm_conversa(p_loja uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update loja_mensagens set lida_em = now() where loja = p_loja and de = 'loja' and lida_em is null;
  return _conversa_json(p_loja);
end $$;

create or replace function public.adm_responder(p_loja uuid, p_texto text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_x text := trim(coalesce(p_texto, ''));
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja) then raise exception 'Loja não encontrada.'; end if;
  if length(v_x) < 2 or length(v_x) > 1000 then raise exception 'A mensagem precisa ter de 2 a 1000 letras.'; end if;
  insert into loja_mensagens (loja, de, autor, texto) values (p_loja, 'adm', auth.uid(), v_x);
  return _conversa_json(p_loja);
end $$;

-- ---------- loja ----------
create or replace function public.loja_recados(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object(
    'recados', coalesce((select jsonb_agg(x order by x_id desc) from (
        select r.id x_id, jsonb_build_object('id', r.id, 'em', r.criado_em, 'titulo', r.titulo, 'texto', r.texto, 'importante', r.importante,
                 'so_voce', r.loja is not null, 'lido', exists (select 1 from recado_leituras k where k.recado = r.id and k.loja = l.id)) x
        from recados r where r.arquivado_em is null and (r.loja is null or r.loja = l.id) order by r.id desc limit 20) t), '[]'::jsonb),
    'respostas_novas', (select count(*) from loja_mensagens where loja = l.id and de = 'adm' and lida_em is null),
    'tem_conversa', exists (select 1 from loja_mensagens where loja = l.id));
end $$;

create or replace function public.loja_recado_lido(p_token text, p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if not exists (select 1 from recados r where r.id = p_id and (r.loja is null or r.loja = l.id)) then raise exception 'Recado não encontrado.'; end if;
  insert into recado_leituras (recado, loja) values (p_id, l.id) on conflict do nothing;
end $$;

create or replace function public.loja_conversa(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  update loja_mensagens set lida_em = now() where loja = l.id and de = 'adm' and lida_em is null;
  return _conversa_json(l.id);
end $$;

create or replace function public.loja_mensagem(p_token text, p_texto text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_x text := trim(coalesce(p_texto, ''));
begin
  if length(v_x) < 2 or length(v_x) > 1000 then raise exception 'A mensagem precisa ter de 2 a 1000 letras.'; end if;
  if (select count(*) from loja_mensagens where loja = l.id and de = 'loja' and criado_em > now() - interval '24 hours') >= 10 then
    raise exception 'Limite de 10 mensagens por dia. Se for urgente, fale com a organização por telefone.';
  end if;
  insert into loja_mensagens (loja, de, texto) values (l.id, 'loja', v_x);
  return _conversa_json(l.id);
end $$;

-- ---------- permissões ----------
revoke execute on function
  public.adm_recado_enviar(text, text, uuid, boolean), public.adm_recado_arquivar(bigint), public.adm_recados(), public.adm_recados_novas(),
  public._conversa_json(uuid), public.adm_conversa(uuid), public.adm_responder(uuid, text),
  public.loja_recados(text), public.loja_recado_lido(text, bigint), public.loja_conversa(text), public.loja_mensagem(text, text)
from public, anon, authenticated;
grant execute on function public.adm_recado_enviar(text, text, uuid, boolean), public.adm_recado_arquivar(bigint), public.adm_recados(), public.adm_recados_novas(),
  public.adm_conversa(uuid), public.adm_responder(uuid, text) to authenticated;
grant execute on function public.loja_recados(text), public.loja_recado_lido(text, bigint), public.loja_conversa(text), public.loja_mensagem(text, text) to anon, authenticated;


-- >>>>>>>>>> 33-horario-dos-carimbos.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Horário de liberação e fechamento dos carimbos
-- Rode no SQL Editor, uma vez, DEPOIS do 32-recados.sql.
--
-- No modo "Automático nas datas", além dos dias, a organização pode dizer
-- a que horas os carimbos abrem e fecham em cada dia (horário de Brasília).
-- Sem horário preenchido, continua valendo o dia inteiro, como hoje.
-- Quem decide a hora é o servidor, não o relógio do celular ou do computador.
-- A loja tem 30 minutos depois do fechamento para confirmar os carimbos
-- de quem leu o QR Code antes de fechar.
-- =====================================================================

alter table edicoes add column if not exists hora_abre time;
alter table edicoes add column if not exists hora_fecha time;

-- pode pedir carimbo agora?
create or replace function public._aberta(e edicoes) returns boolean
language sql stable set search_path = public as $$
  select coalesce(e.modo = 'aberto' or (e.modo = 'auto'
    and (now() at time zone 'America/Sao_Paulo')::date between e.d1 and e.d2
    and (e.hora_abre is null or (now() at time zone 'America/Sao_Paulo')::time >= e.hora_abre)
    and (e.hora_fecha is null or (now() at time zone 'America/Sao_Paulo')::time < e.hora_fecha)), false)
$$;

-- a loja pode confirmar agora? (30 minutos de tolerância depois do fechamento)
create or replace function public._aberta_confirma(e edicoes) returns boolean
language sql stable set search_path = public as $$
  select coalesce(public._aberta(e) or (e.modo = 'auto' and e.hora_fecha is not null
    and (now() at time zone 'America/Sao_Paulo')::date between e.d1 and e.d2
    and (now() at time zone 'America/Sao_Paulo') >= (now() at time zone 'America/Sao_Paulo')::date + e.hora_fecha
    and (now() at time zone 'America/Sao_Paulo') <  (now() at time zone 'America/Sao_Paulo')::date + e.hora_fecha + interval '30 minutes'), false)
$$;

create or replace function public._ed_json(e edicoes) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object('id', e.id, 'nome', e.nome, 'd1', e.d1, 'd2', e.d2, 'modo', e.modo, 'aberta', public._aberta(e),
    'hora_abre', to_char(e.hora_abre, 'HH24:MI'), 'hora_fecha', to_char(e.hora_fecha, 'HH24:MI'))
$$;

drop function if exists public.adm_datas(date, date);
create or replace function public.adm_datas(p_d1 date, p_d2 date, p_abre time default null, p_fecha time default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if p_d1 is null or p_d2 is null or p_d1 > p_d2 then raise exception 'Confira as datas: o primeiro dia vem antes do último.'; end if;
  if (p_abre is null) <> (p_fecha is null) then raise exception 'Preencha os dois horários, ou deixe os dois em branco para valer o dia inteiro.'; end if;
  if p_abre is not null and p_abre >= p_fecha then raise exception 'O horário de abertura precisa ser antes do fechamento.'; end if;
  update edicoes set d1 = p_d1, d2 = p_d2, hora_abre = p_abre, hora_fecha = p_fecha where atual;
end $$;

create or replace function public.confirmar_leitura(p_token text, p_id bigint, p_tipo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype; r leituras%rowtype; v_vis boolean; v_com boolean; v_n int := 0;
begin
  if l.situacao <> 'ativa' then raise exception 'Sua loja não está ativa nesta edição.'; end if;
  select * into e from edicoes where atual;
  if not _aberta_confirma(e) then raise exception 'Carimbos bloqueados. A administração libera nos dias e horários do Circuito.'; end if;
  if p_tipo not in ('visita', 'compra') then raise exception 'Tipo de carimbo inválido.'; end if;
  perform pg_advisory_xact_lock(e.id);
  select * into r from leituras where id = p_id and loja = l.id and edicao = e.id;
  if not found then raise exception 'Leitura não encontrada. Ela pode ter sido cancelada.'; end if;
  v_vis := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'visita');
  v_com := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'compra');
  if p_tipo = 'visita' and v_vis then raise exception 'Este cliente já tem o carimbo de visita desta loja.'; end if;
  if p_tipo = 'compra' and v_com then raise exception 'A compra deste cliente já foi carimbada.'; end if;
  if not v_vis then
    insert into carimbos (edicao, cliente, loja, tipo) values (e.id, r.cliente, l.id, 'visita');
    perform _cupom(e.id, r.cliente); v_n := v_n + 1;
  end if;
  if p_tipo = 'compra' then
    insert into carimbos (edicao, cliente, loja, tipo) values (e.id, r.cliente, l.id, 'compra');
    perform _cupom(e.id, r.cliente); v_n := v_n + 1;
  end if;
  delete from leituras where id = r.id;
  return jsonb_build_object('carimbos', v_n, 'cliente', (select nome from clientes where id = r.cliente));
end $$;

revoke execute on function public._aberta_confirma(edicoes), public.adm_datas(date, date, time, time) from public, anon, authenticated;
grant execute on function public.adm_datas(date, date, time, time) to authenticated;


-- >>>>>>>>>> 34-meus-dados.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · "Meus dados"
-- Rode no SQL Editor, uma vez, DEPOIS do 33-horario-dos-carimbos.sql.
--
-- O cliente (no passaporte) e a loja (no painel) passam a ver os dados
-- que o Circuito guarda sobre eles. Só leitura. O CPF do cliente não é
-- guardado de forma legível: fica só um código de conferência, então a
-- tela informa apenas se ele foi informado.
-- =====================================================================

create or replace function public.cliente_dados(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); v_ed bigint;
begin
  select id into v_ed from edicoes where atual;
  return jsonb_build_object(
    'nome', c.nome, 'whatsapp', c.whatsapp, 'pais', coalesce(c.pais, 'BR'), 'cpf_informado', c.cpf_codigo is not null,
    'cadastro_em', c.criado_em, 'termo_versao', c.termo_versao, 'termo_em', c.termo_em,
    'publicidade', coalesce(c.publicidade, false), 'publicidade_em', c.publicidade_em,
    'carimbos', (select count(*) from carimbos where edicao = v_ed and cliente = c.id),
    'cupons', (select count(*) from cupons where edicao = v_ed and cliente = c.id));
end $$;

create or replace function public.loja_meus_dados(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object(
    'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
    'contato', l.contato, 'endereco', l.endereco, 'horario', l.horario, 'no_mapa', l.lat is not null, 'situacao', l.situacao,
    'cadastro_em', l.criado_em, 'termo_versao', l.termo_versao, 'termo_em', l.termo_em,
    'liquida_termo_versao', l.liquida_termo_versao, 'liquida_termo_em', l.liquida_termo_em);
end $$;

revoke execute on function public.cliente_dados(text), public.loja_meus_dados(text) from public, anon, authenticated;
grant execute on function public.cliente_dados(text), public.loja_meus_dados(text) to anon, authenticated;


-- >>>>>>>>>> 35-resumo-dos-premios.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Resumo dos prêmios (para a tela de entrada do cliente)
-- Rode no SQL Editor, uma vez, DEPOIS do 34-meus-dados.sql.
--
-- Devolve só números: total em vale-compras, quantidade de brindes e de
-- lojas que oferecem prêmios na edição atual. Conta apenas os itens já
-- colocados em um prêmio do sorteio pelo adm. Não expõe nome de ninguém.
-- =====================================================================
create or replace function public.premios_resumo() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'total', coalesce(sum(p.valor), 0),
    'vales', count(*) filter (where p.valor is not null),
    'brindes', count(*) filter (where p.valor is null),
    'lojas', count(distinct coalesce(p.loja::text, p.oferecido_por)),
    'premios', count(distinct p.sorteio))
  from premios p join sorteios s on s.id = p.sorteio
  where p.edicao = (select id from edicoes where atual)
$$;
revoke execute on function public.premios_resumo() from public;
grant execute on function public.premios_resumo() to anon, authenticated;


-- >>>>>>>>>> 36-experiencias-com-aceite.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Experiências: a organização aceita e edita
-- Rode no SQL Editor, uma vez, DEPOIS do 35-resumo-dos-premios.sql.
--
-- - A experiência que a loja escreve (ou altera) fica "aguardando a
--   organização" e só aparece no mapa e no passaporte depois de aceita.
-- - A organização pode corrigir o texto (português e espanhol), aceitar
--   ou remover.
-- - As experiências que já estão no ar hoje continuam no ar (entram como
--   aceitas); a organização pode editá-las ou removê-las quando quiser.
-- =====================================================================

alter table lojas add column if not exists experiencia_ok boolean not null default false;
-- só na primeira vez: o que já estava publicado continua publicado
do $$ begin
  if not exists (select 1 from lojas where experiencia_ok) then
    update lojas set experiencia_ok = true where nullif(trim(coalesce(experiencia, '')), '') is not null;
  end if;
end $$;

-- público: só experiência aceita
create or replace function public.lojas_publicas() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
           'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato,
           'experiencia', case when l.experiencia_ok then l.experiencia end, 'experiencia_es', case when l.experiencia_ok then l.experiencia_es end,
           'lat', l.lat, 'lng', l.lng) order by l.nome), '[]'::jsonb)
  from lojas l where l.situacao = 'ativa' and not l.teste
$$;

-- loja: ao mudar o texto, volta para a organização
CREATE OR REPLACE FUNCTION public.loja_dados_salvar(p_token text, p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision, p_experiencia text, p_experiencia_es text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare l lojas%rowtype := _loj(p_token); v_exp text := nullif(trim(coalesce(p_experiencia, '')), ''); v_es text := nullif(trim(coalesce(p_experiencia_es, '')), '');
begin
  if length(trim(coalesce(p_endereco, ''))) < 5 then raise exception 'Informe o endereço da loja.'; end if;
  if length(trim(coalesce(p_horario, ''))) < 3 then raise exception 'Informe o horário de funcionamento.'; end if;
  if length(regexp_replace(coalesce(p_contato, ''), '[^0-9]', '', 'g')) < 8 then raise exception 'Informe um telefone de contato da loja.'; end if;
  if not _pos_ok(p_lat, p_lng) then raise exception 'Posição no mapa inválida.'; end if;
  if length(v_exp) > 300 or length(v_es) > 300 then raise exception 'Descreva a experiência em até 300 caracteres.'; end if;
  update lojas set endereco = trim(p_endereco), horario = trim(p_horario), contato = trim(p_contato), lat = p_lat, lng = p_lng,
    experiencia = v_exp, experiencia_es = case when p_experiencia_es is null then experiencia_es else v_es end,
    experiencia_ok = case when v_exp is not distinct from l.experiencia then experiencia_ok else false end   -- texto novo ou alterado volta para a organização
  where id = l.id;
end $$;

-- painel da loja: informa se a experiência já foi aceita
CREATE OR REPLACE FUNCTION public.painel_loja(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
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
                   'ordem', (select s.ordem from sorteios s where s.id = p.sorteio)) order by p.id)
                 from premios p where p.edicao = e.id and p.loja = l.id), '[]'::jsonb));
end $$;

-- organização: lista (pendentes primeiro), editar, aceitar, remover
create or replace function public.adm_experiencias() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'experiencia', experiencia, 'experiencia_es', experiencia_es, 'ok', experiencia_ok) order by experiencia_ok, nome)
    from lojas where situacao <> 'desativada' and not teste and nullif(trim(coalesce(experiencia, '')), '') is not null), '[]'::jsonb);
end $$;

create or replace function public.adm_experiencia_salvar(p_loja uuid, p_texto text, p_texto_es text default null) returns void
language plpgsql security definer set search_path = public as $$
declare v text := nullif(trim(coalesce(p_texto, '')), ''); v_es text := nullif(trim(coalesce(p_texto_es, '')), '');
begin
  perform _so_adm();
  if v is null then raise exception 'Escreva a experiência, ou use Remover.'; end if;
  if length(v) > 300 or length(v_es) > 300 then raise exception 'Use até 300 caracteres.'; end if;
  update lojas set experiencia = v, experiencia_es = v_es, experiencia_ok = true where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
end $$;

create or replace function public.adm_experiencia_remover(p_loja uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update lojas set experiencia = null, experiencia_es = null, experiencia_ok = false where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
end $$;

revoke execute on function public.adm_experiencia_salvar(uuid, text, text), public.adm_experiencia_remover(uuid) from public, anon, authenticated;
grant execute on function public.adm_experiencia_salvar(uuid, text, text), public.adm_experiencia_remover(uuid) to authenticated;


-- >>>>>>>>>> 37-loja-edita-brindes.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · A loja edita brindes e vales, com aceite da organização
-- Rode no SQL Editor, uma vez, DEPOIS do 36-experiencias-com-aceite.sql.
--
-- - Item ainda aguardando aceite: a loja corrige direto.
-- - Item já aceito: a loja pede a alteração; o item continua valendo como
--   está até a organização aceitar ou recusar o pedido.
-- - Item de prêmio já sorteado não pode mais ser alterado.
-- (A experiência já funciona assim desde o script 36.)
-- =====================================================================

alter table premios add column if not exists novo_nome text;
alter table premios add column if not exists novo_valor numeric(10,2);
alter table premios add column if not exists alteracao_em timestamptz;

create or replace function public.loja_premio_editar(p_token text, p_id bigint, p_valor numeric, p_descricao text) returns text
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); p premios%rowtype; v_nome text; v_valor numeric;
        v_limite_vale constant numeric := 500; v_limite_loja constant numeric := 5000;
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select * into p from premios where id = p_id and loja = l.id and edicao = (select id from edicoes where atual);
  if not found then raise exception 'Item não encontrado.'; end if;
  if exists (select 1 from sorteios s where s.id = p.sorteio and s.cupom is not null) then raise exception 'Este item já foi sorteado e não pode mais ser alterado.'; end if;
  if p.valor is not null then                                  -- vale-compras
    if p_valor is null or p_valor <= 0 then raise exception 'Informe o valor do vale-compras.'; end if;
    if p_valor > v_limite_vale then raise exception 'Cada vale-compras pode ter no máximo R$ 500,00. Para valor maior, fale com a administração.'; end if;
    v_valor := round(p_valor, 2);
    if (select coalesce(sum(valor), 0) from premios where edicao = p.edicao and loja = l.id and id <> p.id) + v_valor > v_limite_loja then
      raise exception 'Sua loja chegaria a mais de R$ 5.000,00 em vales-compras nesta edição. Reduza o valor.';
    end if;
    v_nome := 'Vale-compras de R$ ' || replace(to_char(v_valor, 'FM999999990.00'), '.', ',');
  else                                                         -- brinde
    v_nome := trim(coalesce(p_descricao, ''));
    if length(v_nome) < 3 then raise exception 'Descreva o brinde.'; end if;
    if length(v_nome) > 80 then raise exception 'Descreva o brinde em até 80 caracteres.'; end if;
  end if;
  if v_nome = p.nome and v_valor is not distinct from p.valor then      -- igual ao que já vale: desfaz o pedido, se houver
    update premios set novo_nome = null, novo_valor = null, alteracao_em = null where id = p.id;
    return 'igual';
  end if;
  if p.situacao = 'pendente' then
    update premios set nome = v_nome, valor = v_valor, novo_nome = null, novo_valor = null, alteracao_em = null where id = p.id;
    return 'alterado';
  end if;
  update premios set novo_nome = v_nome, novo_valor = v_valor, alteracao_em = now() where id = p.id;
  return 'pedido';
end $$;

create or replace function public.adm_premio_alteracao(p_id bigint, p_aceitar boolean) returns void
language plpgsql security definer set search_path = public as $$
declare p premios%rowtype;
begin
  perform _so_adm();
  select * into p from premios where id = p_id and alteracao_em is not null;
  if not found then raise exception 'Não há alteração pedida para este item.'; end if;
  if coalesce(p_aceitar, false) then
    if exists (select 1 from sorteios s where s.id = p.sorteio and s.cupom is not null) then raise exception 'Este item já foi sorteado e não pode mais ser alterado.'; end if;
    update premios set nome = novo_nome, valor = novo_valor, novo_nome = null, novo_valor = null, alteracao_em = null where id = p_id;
  else
    update premios set novo_nome = null, novo_valor = null, alteracao_em = null where id = p_id;
  end if;
end $$;

CREATE OR REPLACE FUNCTION public.painel_loja(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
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
end $$;

CREATE OR REPLACE FUNCTION public.painel_adm()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'clientes', (select count(*) from clientes where not teste),
      'lojas_ativas', (select count(*) from lojas where situacao = 'ativa' and not teste),
      'lojas_pendentes', (select count(*) from lojas where situacao = 'pendente' and not teste),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'compras', (select count(*) from carimbos where edicao = e.id and tipo = 'compra'),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'leituras', (select count(*) from leituras where edicao = e.id),
      'demo', (select count(*) from clientes where demo and not teste) + (select count(*) from lojas where demo and not teste)),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
                 'situacao', l.situacao, 'demo', l.demo,
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'no_mapa', l.lat is not null,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_pend', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id and p.situacao = 'pendente'),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l where not l.teste), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c where not c.teste), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor, 'situacao', p.situacao,
                 'novo_nome', p.novo_nome, 'novo_valor', p.novo_valor, 'alteracao_em', p.alteracao_em,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.id = p.loja), p.oferecido_por),
                 'sorteio_ordem', (select s.ordem from sorteios s where s.id = p.sorteio), 'entregue_em', p.entregue_em,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = (select s.cupom from sorteios s where s.id = p.sorteio)),
                 'numero', (select q.numero from cupons q where q.id = (select s.cupom from sorteios s where s.id = p.sorteio))) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id),
    'sem_premio', (select count(*) from premios p where p.edicao = e.id and p.sorteio is null and p.situacao = 'aceito'),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste),
                                  'lojas', (select count(*) from lojas where termo_em is not null and not teste)));
end $$;

revoke execute on function public.loja_premio_editar(text, bigint, numeric, text), public.adm_premio_alteracao(bigint, boolean) from public, anon, authenticated;
grant execute on function public.loja_premio_editar(text, bigint, numeric, text) to anon, authenticated;
grant execute on function public.adm_premio_alteracao(bigint, boolean) to authenticated;


-- >>>>>>>>>> 38-busca-da-vitrine.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Vitrine de ofertas: busca por palavras, filtros e ordenações
-- Rode no SQL Editor, uma vez, DEPOIS do 37-loja-edita-brindes.sql.
--
-- Mexe SÓ na vitrine: troca a função liquida_vitrine e cria funções de apoio
-- com o prefixo _liq_. Nenhuma tabela muda e nada do Natal é tocado.
--
-- Busca: separa em palavras (a ordem não importa), ignora acento e maiúsculas,
-- trata singular e plural como iguais, tolera erro pequeno de digitação e
-- ordena por relevância. Se nenhuma oferta tiver todas as palavras, mostra as
-- que têm parte delas. Procura em nome da oferta, nome da loja e categoria.
-- Novos: filtro "faz entrega" e ordenações "mais recentes" e "termina primeiro".
-- =====================================================================

-- distância de edição entre duas palavras curtas (quantas letras trocar, pôr ou tirar)
create or replace function public._liq_lev(a text, b text) returns int
language plpgsql immutable as $$
declare la int := length(a); lb int := length(b); ant int[]; atu int[]; i int; j int; c int;
begin
  if la = 0 then return lb; end if;
  if lb = 0 then return la; end if;
  for j in 0..lb loop ant[j + 1] := j; end loop;
  for i in 1..la loop
    atu[1] := i;
    for j in 1..lb loop
      c := case when substr(a, i, 1) = substr(b, j, 1) then 0 else 1 end;
      atu[j + 1] := least(ant[j + 1] + 1, atu[j] + 1, ant[j] + c);
    end loop;
    ant := atu;
  end loop;
  return ant[lb + 1];
end $$;

-- texto -> palavras sem acento, minúsculas e no singular (tira o "s" final)
create or replace function public._liq_palavras(p text) returns text[]
language sql immutable as $$
  select coalesce(array_agg(case when length(x) > 3 and right(x, 1) = 's' then left(x, length(x) - 1) else x end order by n), '{}')
  from regexp_split_to_table(public._sem_acento(coalesce(p, '')), '[^a-z0-9]+') with ordinality t(x, n)
  where x <> ''
$$;

-- palavras da busca: as mesmas, sem as de ligação (de, para, com…), no máximo 8
create or replace function public._liq_busca(p text) returns text[]
language sql immutable as $$
  select case when cardinality(u) > 0 then u[1:8] else t[1:8] end
  from (select public._liq_palavras(p) t,
               coalesce((select array_agg(x order by n) from unnest(public._liq_palavras(p)) with ordinality q(x, n)
                         where x not in ('de','da','do','das','dos','e','a','o','as','os','para','pra','com','em','no','na','um','uma','por')), '{}') u) z
$$;

-- pontuação de uma oferta para a busca: (palavras encontradas × 1000) + força do acerto
--   no nome do produto: igual 3 · começa com 2,5 · parecida 2 · e +1,5 se for a primeira palavra do nome
--   no nome da loja ou na categoria: igual 1,8 · começa com 1,5 · parecida 1,2
create or replace function public._liq_pontos(q text[], p_produto text, p_loja text, p_segmento text) returns numeric
language plpgsql immutable as $$
declare dp text[] := public._liq_palavras(p_produto); dl text[] := public._liq_palavras(coalesce(p_loja, '') || ' ' || coalesce(p_segmento, ''));
        t text; w text; i int; s numeric; melhor numeric; total numeric := 0; n int := 0; tol int; fortes int := 0;
begin
  foreach t in array q loop
    melhor := 0; tol := case when length(t) >= 8 then 2 else 1 end;
    for i in 1..cardinality(dp) loop
      w := dp[i];
      s := case when w = t then 3
                when length(t) >= 3 and left(w, length(t)) = t then 2.5
                when length(t) >= 4 and abs(length(w) - length(t)) <= tol and public._liq_lev(w, t) <= tol then 2
                else 0 end;
      if s > 0 and i = 1 then s := s + 1.5; end if;
      if s > melhor then melhor := s; end if;
    end loop;
    if melhor < 1.8 then
      for i in 1..cardinality(dl) loop
        w := dl[i];
        s := case when w = t then 1.8
                  when length(t) >= 3 and left(w, length(t)) = t then 1.5
                  when length(t) >= 4 and abs(length(w) - length(t)) <= tol and public._liq_lev(w, t) <= tol then 1.2
                  else 0 end;
        if s > melhor then melhor := s; end if;
      end loop;
    end if;
    if melhor > 0 then n := n + 1; total := total + melhor; if length(t) >= 3 and t !~ '^[0-9]+$' then fortes := fortes + 1; end if; end if;
  end loop;
  if fortes = 0 and exists (select 1 from unnest(q) x where length(x) >= 3 and x !~ '^[0-9]+$') then return 0; end if;   -- só número ou palavra de 1 ou 2 letras bateu: não conta
  return n * 1000 + total;
end $$;

drop function if exists public.liquida_vitrine(text, text, text, integer, text, uuid);
create or replace function public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina integer, p_token text default null, p_loja uuid default null, p_entrega boolean default false) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; v_quem text := _liq_quem(p_token); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), ''); v_so_teste boolean := v_quem = 'teste';
        v_q text[]; v_nq int := 0; v_loja_nome text; v_ofertas jsonb; v_parcial boolean := false; v_sug jsonb := '[]'::jsonb;
        v_ordem text := coalesce(nullif(p_ordem, ''), '');
begin
  select * into c from liquida where id = 1;
  if v_quem is null then
    return jsonb_build_object('fechada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'campanha_ativa', _hoje_br() between c.d1 and c.d2);
  end if;
  if p_loja is not null then
    select nome into v_loja_nome from lojas where id = p_loja and situacao = 'ativa' and (not v_so_teste or demo);
    if v_loja_nome is null then raise exception 'Loja não encontrada na vitrine.'; end if;
  end if;
  if v_busca is not null then v_q := _liq_busca(left(v_busca, 80)); v_nq := cardinality(v_q); if v_nq = 0 then v_busca := null; end if; end if;
  if v_ordem not in ('preco', 'recentes', 'termina', 'desconto') then v_ordem := case when v_busca is null then 'desconto' else 'relevancia' end; end if;

  with base as materialized (
    select o as o, l as l, case when v_busca is null then 1000 else _liq_pontos(v_q, o.produto, l.nome, o.segmento) end k
    from ofertas o join lojas l on l.id = o.loja
    where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
      and (p_loja is null or o.loja = p_loja)
      and (p_segmento is null or p_segmento = '' or (p_segmento = '__servicos' and o.tipo = 'servico') or o.segmento = p_segmento)
      and (not coalesce(p_entrega, false) or l.faz_entrega)
  ), achou as (
    select b.*, max(floor(b.k / 1000)) over () mx from base b where b.k >= 1000
  ), fila as (
    select a.*, row_number() over (order by
        case when v_ordem = 'relevancia' then -a.k end,
        case v_ordem when 'preco' then (a.o).preco
                     when 'recentes' then -extract(epoch from (a.o).criado_em)
                     when 'termina' then ((a.o).valida_ate - date '2000-01-01')::numeric
                     else -(1 - (a.o).preco / nullif((a.o).preco_antes, 0)) end nulls last,
        case when (a.o).destaque then 0 else 1 end, (a.o).id) rn
    from achou a
    where v_busca is null or a.mx < v_nq or floor(a.k / 1000) = v_nq      -- se alguma oferta tem todas as palavras, só elas; senão, as que têm parte
  )
  select coalesce(jsonb_agg(_liq_json(f.o, f.l, false) order by f.rn), '[]'::jsonb), coalesce(bool_or(v_busca is not null and f.mx < v_nq), false)
    into v_ofertas, v_parcial
  from (select * from fila order by rn offset (v_pag - 1) * v_tam limit v_tam + 1) f;

  if v_busca is not null and v_pag = 1 and jsonb_array_length(v_ofertas) = 0 then       -- nada encontrado: sugere as de maior desconto
    select coalesce(jsonb_agg(x.j order by x.d, x.id), '[]'::jsonb) into v_sug from (
      select _liq_json(o, l, false) j, o.id, -(1 - o.preco / nullif(o.preco_antes, 0)) d
      from ofertas o join lojas l on l.id = o.loja
      where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
      order by d nulls last, o.id limit 8) x;
  end if;

  return jsonb_build_object(
    'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'previa', not c.publica, 'teste', v_so_teste, 'segmentos', to_jsonb(_liq_segmentos()),
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'campanha_futura', _hoje_br() < c.d1,
    'loja_nome', v_loja_nome,
    'total_ofertas', (select count(*) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'total_lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'relampago', coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.relampago_fim)
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo) and now() between o.relampago_inicio and o.relampago_fim), '[]'::jsonb),
    -- exemplos para o campo de busca: as primeiras palavras mais comuns nos nomes das ofertas no ar
    'exemplos', coalesce((select jsonb_agg(w order by n desc, w) from (
        select lower(split_part(trim(o.produto), ' ', 1)) w, count(*) n
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
        group by 1 having length(lower(split_part(trim(o.produto), ' ', 1))) >= 4 order by n desc, w limit 3) e), '[]'::jsonb),
    'pagina', v_pag, 'ordem', v_ordem, 'busca_parcial', v_parcial, 'sugestoes', v_sug,
    'ofertas', v_ofertas);
end $$;

revoke execute on function public._liq_lev(text, text), public._liq_palavras(text), public._liq_busca(text), public._liq_pontos(text[], text, text, text) from public, anon, authenticated;
revoke execute on function public.liquida_vitrine(text, text, text, integer, text, uuid, boolean) from public;
grant execute on function public.liquida_vitrine(text, text, text, integer, text, uuid, boolean) to anon, authenticated;

