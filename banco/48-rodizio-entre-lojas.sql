-- 48 · Rodízio entre lojas na vitrine de ofertas
--
-- O que muda: a ordem padrão da vitrine (sem busca) deixa de ser "maior desconto" e passa a ser um rodízio:
--   1. a lista sai em rodadas, com UMA oferta de cada loja por rodada;
--   2. a ordem das lojas é sorteada a cada visita (o site manda uma semente por visita, e o "Ver mais" continua na mesma ordem);
--   3. dentro da loja, primeiro a oferta de destaque (uma por loja), depois as de maior desconto.
-- O cliente continua podendo escolher maior desconto, menor preço, mais recentes e termina primeiro. Na busca vale a relevância.
-- As ofertas-relâmpago continuam na seção própria, no topo.
--
-- Só mexe na vitrine: nada do Circuito de Natal usa esta função.
-- Pode rodar mais de uma vez. Precisa do script 38 (busca da vitrine) já rodado.
-- Enquanto o site novo não for publicado, nada muda: o site antigo não pede o rodízio e continua vendo "maior desconto".

do $$ begin
  if to_regprocedure('public._liq_pontos(text[], text, text, text)') is null
     or to_regprocedure('public.liquida_vitrine(text, text, text, integer, text, uuid, boolean)') is null then
    raise exception 'Rode antes o script 38-busca-da-vitrine.sql. Nada foi alterado.';
  end if;
end $$;

create or replace function public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina integer, p_token text default null, p_loja uuid default null, p_entrega boolean default false) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; v_quem text := _liq_quem(p_token); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), ''); v_so_teste boolean := v_quem = 'teste';
        v_q text[]; v_nq int := 0; v_loja_nome text; v_ofertas jsonb; v_parcial boolean := false; v_sug jsonb := '[]'::jsonb;
        v_ordem text := coalesce(nullif(p_ordem, ''), '');
        v_sem text;                                                    -- semente do sorteio da ordem das lojas (uma por visita)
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
  -- Rodízio entre lojas: o site pede 'rodizio:<semente da visita>'. A semente só aceita letras e números.
  if v_ordem like 'rodizio%' then
    v_sem := nullif(left(regexp_replace(substr(v_ordem, 9), '[^0-9A-Za-z]', '', 'g'), 24), '');
    v_ordem := 'rodizio';
  end if;
  if v_ordem not in ('preco', 'recentes', 'termina', 'desconto', 'rodizio') then v_ordem := case when v_busca is null then 'desconto' else 'relevancia' end; end if;
  if v_ordem = 'rodizio' and v_busca is not null then v_ordem := 'relevancia'; end if;           -- na busca vale o que o cliente digitou
  if v_ordem = 'rodizio' and v_sem is null then v_sem := to_char(_hoje_br(), 'YYYYMMDD'); end if;   -- sem semente, o sorteio muda uma vez por dia

  with base as materialized (
    select o as o, l as l, case when v_busca is null then 1000 else _liq_pontos(v_q, o.produto, l.nome, o.segmento) end k
    from ofertas o join lojas l on l.id = o.loja
    where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
      and (p_loja is null or o.loja = p_loja)
      and (p_segmento is null or p_segmento = '' or (p_segmento = '__servicos' and o.tipo = 'servico') or o.segmento = p_segmento)
      and (not coalesce(p_entrega, false) or l.faz_entrega)
  ), achou as (
    select b.*, max(floor(b.k / 1000)) over () mx from base b where b.k >= 1000
  ), vez as (
    -- A vez de cada oferta dentro da sua loja (1ª = a de destaque, depois as de maior desconto) e o lugar da loja no sorteio desta visita.
    select a.*,
        row_number() over (partition by (a.o).loja order by case when (a.o).destaque then 0 else 1 end,
                                                             -(1 - (a.o).preco / nullif((a.o).preco_antes, 0)) nulls last, (a.o).id) vez,
        md5(coalesce(v_sem, '') || (a.o).loja::text) sorte
    from achou a
    where v_busca is null or a.mx < v_nq or floor(a.k / 1000) = v_nq      -- se alguma oferta tem todas as palavras, só elas; senão, as que têm parte
  ), fila as (
    select a.*, row_number() over (order by
        case when v_ordem = 'relevancia' then -a.k end,
        case when v_ordem = 'rodizio' then a.vez end,                     -- rodada: uma oferta de cada loja por vez
        case when v_ordem = 'rodizio' then a.sorte end,                   -- dentro da rodada, as lojas na ordem sorteada
        case v_ordem when 'preco' then (a.o).preco
                     when 'recentes' then -extract(epoch from (a.o).criado_em)
                     when 'termina' then ((a.o).valida_ate - date '2000-01-01')::numeric
                     else -(1 - (a.o).preco / nullif((a.o).preco_antes, 0)) end nulls last,
        case when (a.o).destaque then 0 else 1 end, (a.o).id) rn
    from vez a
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

revoke execute on function public.liquida_vitrine(text, text, text, integer, text, uuid, boolean) from public;
grant execute on function public.liquida_vitrine(text, text, text, integer, text, uuid, boolean) to anon, authenticated;
