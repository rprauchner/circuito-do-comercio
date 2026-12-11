-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Liquida São Borja (vitrine de ofertas)
-- Rode no SQL Editor DEPOIS do 17-sorteio-lojas.sql (uma única vez).
-- Não mexe no Natal: carimbos, cupons e prêmios continuam iguais.
--  * A vitrine começa FECHADA ao público. Só a administração vê (prévia).
--  * Só lojas liberadas pela administração cadastram ofertas (para testes).
--    Depois, um botão libera para todas as lojas ativas.
--  * Toda oferta passa pela aprovação da administração.
-- =====================================================================

-- ---------- 1) tabelas ----------
create table if not exists public.liquida (
  id int primary key default 1 check (id = 1),
  nome text not null default 'Liquida São Borja 2027',
  d1 date not null default '2027-01-25',
  d2 date not null default '2027-01-30',
  publica boolean not null default false,       -- vitrine aberta ao público
  todas_lojas boolean not null default false,   -- todas as lojas ativas podem cadastrar
  min_ofertas int not null default 5
);
insert into public.liquida (id) values (1) on conflict (id) do nothing;
alter table public.liquida enable row level security;

alter table public.lojas add column if not exists liquida_teste boolean not null default false;

create table if not exists public.ofertas (
  id bigint generated always as identity primary key,
  loja uuid not null references public.lojas(id) on delete cascade,
  produto text not null,
  segmento text not null,
  preco_antes numeric(10,2) not null,
  preco numeric(10,2) not null,
  pagamento text,
  quantidade int,
  destaque boolean not null default false,
  relampago_inicio timestamptz,
  relampago_fim timestamptz,
  fotos text[] not null default '{}',
  miniatura text,
  situacao text not null default 'pendente' check (situacao in ('pendente','aprovada','recusada','retirada')),
  motivo text,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index if not exists ofertas_loja_idx on public.ofertas (loja);
create index if not exists ofertas_sit_idx on public.ofertas (situacao);
alter table public.ofertas enable row level security;

create table if not exists public.oferta_avisos (
  id bigint generated always as identity primary key,
  oferta bigint not null references public.ofertas(id) on delete cascade,
  texto text not null,
  criado_em timestamptz not null default now(),
  resolvido_em timestamptz
);
alter table public.oferta_avisos enable row level security;

create table if not exists public.oferta_contagem (
  oferta bigint not null references public.ofertas(id) on delete cascade,
  tipo text not null check (tipo in ('ver','whatsapp','rota')),
  n int not null default 0,
  primary key (oferta, tipo)
);
alter table public.oferta_contagem enable row level security;

-- ---------- 2) internas ----------
create or replace function public._liq_segmentos() returns text[]
language sql immutable as $$
  select array['Moda e calçados','Casa e decoração','Papelaria','Brinquedos','Gastronomia','Beleza e serviços','Outros']
$$;

create or replace function public._sem_acento(p text) returns text
language sql immutable as $$
  select lower(translate(coalesce(p, ''), 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ', 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC'))
$$;

create or replace function public._liq_pode_loja(l public.lojas) returns boolean
language sql stable security definer set search_path = public as $$
  select l.situacao = 'ativa' and (l.liquida_teste or (select todas_lojas from liquida where id = 1))
$$;

create or replace function public._liq_json(o public.ofertas, l public.lojas, p_fotos boolean) returns jsonb
language sql stable as $$
  select jsonb_build_object(
    'id', o.id, 'produto', o.produto, 'segmento', o.segmento,
    'preco_antes', o.preco_antes, 'preco', o.preco,
    'desconto', round((1 - o.preco / nullif(o.preco_antes, 0)) * 100),
    'pagamento', o.pagamento, 'quantidade', o.quantidade, 'destaque', o.destaque,
    'relampago_inicio', o.relampago_inicio, 'relampago_fim', o.relampago_fim,
    'relampago_agora', o.relampago_inicio is not null and now() between o.relampago_inicio and o.relampago_fim,
    'miniatura', o.miniatura,
    'fotos', case when p_fotos then to_jsonb(o.fotos) else null end,
    'loja', jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo, 'endereco', l.endereco,
                               'horario', l.horario, 'contato', l.contato, 'lat', l.lat, 'lng', l.lng))
$$;

-- ---------- 3) lojista ----------
create or replace function public.loja_liquida(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); c liquida%rowtype;
begin
  select * into c from liquida where id = 1;
  if not _liq_pode_loja(l) then return jsonb_build_object('liberada', false); end if;
  return jsonb_build_object(
    'liberada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'publica', c.publica, 'min_ofertas', c.min_ofertas,
    'segmentos', to_jsonb(_liq_segmentos()),
    'ofertas', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo,
                   'ver', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'ver'), 0),
                   'whatsapp', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'whatsapp'), 0))
                 order by o.criado_em) from ofertas o where o.loja = l.id), '[]'::jsonb));
end $$;

create or replace function public.loja_oferta_salvar(
  p_token text, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric,
  p_pagamento text, p_quantidade int, p_destaque boolean, p_relampago_inicio timestamptz, p_relampago_fim timestamptz,
  p_fotos text[]) returns bigint
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_id bigint; v_f text; v_fotos text[] := coalesce(p_fotos, '{}');
begin
  if not _liq_pode_loja(l) then raise exception 'O cadastro de ofertas ainda não está liberado para a sua loja.'; end if;
  if length(trim(coalesce(p_produto, ''))) < 3 then raise exception 'Informe o produto ou serviço.'; end if;
  if length(p_produto) > 80 then raise exception 'Nome do produto muito longo (até 80 letras).'; end if;
  if not (p_segmento = any(_liq_segmentos())) then raise exception 'Escolha o segmento.'; end if;
  if p_preco_antes is null or p_preco is null or p_preco <= 0 then raise exception 'Informe o preço de dezembro e o preço na Liquida.'; end if;
  if p_preco >= p_preco_antes then raise exception 'O preço na Liquida precisa ser menor que o preço de dezembro.'; end if;
  if p_preco_antes > 50000 then raise exception 'Valor acima do permitido. Fale com a administração.'; end if;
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
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque, relampago_inicio, relampago_fim, fotos, miniatura)
    values (l.id, trim(p_produto), p_segmento, p_preco_antes, p_preco, nullif(trim(coalesce(p_pagamento, '')), ''), p_quantidade,
            coalesce(p_destaque, false), p_relampago_inicio, p_relampago_fim, v_fotos, v_fotos[1])
    returning id into v_id;
  else
    update ofertas set produto = trim(p_produto), segmento = p_segmento, preco_antes = p_preco_antes, preco = p_preco,
      pagamento = nullif(trim(coalesce(p_pagamento, '')), ''), quantidade = p_quantidade, destaque = coalesce(p_destaque, false),
      relampago_inicio = p_relampago_inicio, relampago_fim = p_relampago_fim, fotos = v_fotos, miniatura = v_fotos[1],
      situacao = 'pendente', motivo = null, atualizado_em = now()
    where id = p_id and loja = l.id and situacao <> 'retirada'
    returning id into v_id;
    if v_id is null then raise exception 'Oferta não encontrada ou retirada pela administração.'; end if;
  end if;
  return v_id;
end $$;

create or replace function public.loja_oferta_del(p_token text, p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  delete from ofertas where id = p_id and loja = l.id;
end $$;

-- ---------- 4) vitrine pública ----------
create or replace function public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina int) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; v_previa boolean := coalesce(_papel() = 'adm', false); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), '');
begin
  select * into c from liquida where id = 1;
  if not c.publica and not v_previa then
    return jsonb_build_object('fechada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2);
  end if;
  return jsonb_build_object(
    'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'previa', not c.publica, 'segmentos', to_jsonb(_liq_segmentos()),
    'total_ofertas', (select count(*) from ofertas o join lojas l on l.id = o.loja where o.situacao = 'aprovada' and l.situacao = 'ativa'),
    'total_lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja where o.situacao = 'aprovada' and l.situacao = 'ativa'),
    'relampago', coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.relampago_fim)
        from ofertas o join lojas l on l.id = o.loja
        where o.situacao = 'aprovada' and l.situacao = 'ativa' and now() between o.relampago_inicio and o.relampago_fim), '[]'::jsonb),
    'pagina', v_pag,
    'ofertas', coalesce((select jsonb_agg(x.j order by x.k1, x.k2, x.id) from (
        select _liq_json(o, l, false) j, o.id,
          case p_ordem when 'preco' then o.preco else -(1 - o.preco / o.preco_antes) end k1,
          case when o.destaque then 0 else 1 end k2
        from ofertas o join lojas l on l.id = o.loja
        where o.situacao = 'aprovada' and l.situacao = 'ativa'
          and (p_segmento is null or p_segmento = '' or o.segmento = p_segmento)
          and (v_busca is null or _sem_acento(o.produto || ' ' || l.nome || ' ' || o.segmento) like '%' || _sem_acento(v_busca) || '%')
        order by k1, k2, o.id
        offset (v_pag - 1) * v_tam limit v_tam + 1) x), '[]'::jsonb));
end $$;

create or replace function public.liquida_oferta(p_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; o ofertas%rowtype; l lojas%rowtype;
begin
  select * into c from liquida where id = 1;
  if not c.publica and _papel() is distinct from 'adm' then raise exception 'A vitrine ainda não está aberta.'; end if;
  select * into o from ofertas where id = p_id and situacao = 'aprovada';
  if not found then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  select * into l from lojas where id = o.loja and situacao = 'ativa';
  if not found then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  return _liq_json(o, l, true) || jsonb_build_object('outras',
    (select count(*) from ofertas where loja = l.id and situacao = 'aprovada' and id <> o.id));
end $$;

create or replace function public.liquida_evento(p_id bigint, p_tipo text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_tipo not in ('ver','whatsapp','rota') then return; end if;
  if _papel() is not null then return; end if;                       -- prévia da administração não conta
  if not (select publica from liquida where id = 1) then return; end if;
  if not exists (select 1 from ofertas where id = p_id and situacao = 'aprovada') then return; end if;
  insert into oferta_contagem (oferta, tipo, n) values (p_id, p_tipo, 1)
  on conflict (oferta, tipo) do update set n = oferta_contagem.n + 1;
end $$;

create or replace function public.liquida_avisar(p_id bigint, p_texto text) returns void
language plpgsql security definer set search_path = public as $$
declare v text := trim(coalesce(p_texto, ''));
begin
  if length(v) < 5 then raise exception 'Conte em poucas palavras o que está errado.'; end if;
  if length(v) > 300 then raise exception 'Use até 300 letras.'; end if;
  if not exists (select 1 from ofertas where id = p_id and situacao = 'aprovada') then raise exception 'Oferta não encontrada.'; end if;
  if (select count(*) from oferta_avisos where oferta = p_id and resolvido_em is null) >= 30 then return; end if;
  insert into oferta_avisos (oferta, texto) values (p_id, v);
end $$;

-- ---------- 5) administração ----------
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
    'pendentes', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao) order by o.atualizado_em)
        from ofertas o join lojas l on l.id = o.loja where o.situacao = 'pendente'), '[]'::jsonb),
    'avisos', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'texto', a.texto, 'em', a.criado_em, 'oferta', o.id,
                   'produto', o.produto, 'loja', l.nome, 'preco_antes', o.preco_antes, 'preco', o.preco, 'situacao', o.situacao) order by a.criado_em)
        from oferta_avisos a join ofertas o on o.id = a.oferta join lojas l on l.id = o.loja where a.resolvido_em is null), '[]'::jsonb),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'teste', l.liquida_teste,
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

create or replace function public.adm_liquida_salvar(p_nome text, p_d1 date, p_d2 date, p_publica boolean, p_todas boolean, p_min int) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if length(trim(coalesce(p_nome, ''))) < 3 then raise exception 'Informe o nome da campanha.'; end if;
  if p_d1 is null or p_d2 is null or p_d2 < p_d1 then raise exception 'Confira as datas.'; end if;
  if p_min is null or p_min < 0 or p_min > 30 then raise exception 'Mínimo de ofertas entre 0 e 30.'; end if;
  update liquida set nome = trim(p_nome), d1 = p_d1, d2 = p_d2, publica = coalesce(p_publica, false),
    todas_lojas = coalesce(p_todas, false), min_ofertas = p_min where id = 1;
end $$;

create or replace function public.adm_loja_liquida(p_loja uuid, p_on boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update lojas set liquida_teste = coalesce(p_on, false) where id = p_loja;
end $$;

create or replace function public.adm_oferta_situacao(p_id bigint, p_situacao text, p_motivo text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if p_situacao not in ('aprovada','recusada','retirada','pendente') then raise exception 'Situação inválida.'; end if;
  if p_situacao in ('recusada','retirada') and length(trim(coalesce(p_motivo, ''))) < 3 then raise exception 'Informe o motivo para a loja.'; end if;
  update ofertas set situacao = p_situacao, motivo = case when p_situacao in ('recusada','retirada') then trim(p_motivo) else null end,
    atualizado_em = now() where id = p_id;
  if not found then raise exception 'Oferta não encontrada.'; end if;
  if p_situacao <> 'aprovada' then update oferta_avisos set resolvido_em = now() where oferta = p_id and resolvido_em is null; end if;
end $$;

create or replace function public.adm_aviso_resolver(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update oferta_avisos set resolvido_em = now() where id = p_id;
end $$;

-- Apaga TODAS as ofertas, avisos e contagens (para recomeçar depois dos testes).
create or replace function public.adm_liquida_zerar() returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  delete from ofertas;
end $$;

-- ---------- 6) permissões ----------
revoke execute on function
  public._liq_segmentos(), public._sem_acento(text), public._liq_pode_loja(public.lojas), public._liq_json(public.ofertas, public.lojas, boolean),
  public.loja_liquida(text),
  public.loja_oferta_salvar(text, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[]),
  public.loja_oferta_del(text, bigint),
  public.liquida_vitrine(text, text, text, int), public.liquida_oferta(bigint), public.liquida_evento(bigint, text), public.liquida_avisar(bigint, text),
  public.adm_liquida(), public.adm_liquida_salvar(text, date, date, boolean, boolean, int), public.adm_loja_liquida(uuid, boolean),
  public.adm_oferta_situacao(bigint, text, text), public.adm_aviso_resolver(bigint), public.adm_liquida_zerar()
from public, anon, authenticated;
grant execute on function
  public.loja_liquida(text),
  public.loja_oferta_salvar(text, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[]),
  public.loja_oferta_del(text, bigint),
  public.liquida_vitrine(text, text, text, int), public.liquida_oferta(bigint), public.liquida_evento(bigint, text), public.liquida_avisar(bigint, text)
to anon, authenticated;
grant execute on function
  public.adm_liquida(), public.adm_liquida_salvar(text, date, date, boolean, boolean, int), public.adm_loja_liquida(uuid, boolean),
  public.adm_oferta_situacao(bigint, text, text), public.adm_aviso_resolver(bigint), public.adm_liquida_zerar()
to authenticated;
