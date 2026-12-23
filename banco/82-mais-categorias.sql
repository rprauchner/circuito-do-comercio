-- =====================================================================
-- 82 - MAIS RAMOS DE LOJA E MAIS CATEGORIAS DE PRODUTO NA LIQUIDA
-- Rode depois do 81.
-- O que faz:
--   * Ramo da loja: de 17 para 41 opções (todas as antigas continuam).
--   * Categoria de produto da Liquida: de 7 para 32 opções (todas as
--     antigas continuam).
--   * Na vitrine, o cliente só vê como filtro as categorias que têm
--     oferta no ar, para a tela não encher de botões vazios.
-- Não altera nenhuma loja nem nenhuma oferta já cadastrada.
-- Seguro: confere as funções antes; se alguma estiver diferente do
-- esperado, não altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '_loja_segmentos' and pg_get_function_identity_arguments(p.oid) = '';
  if v is null or v not in ('3651b52205c903068f6b980c6d859e2b', '5d264700df47630b25c22c55358d9e78') then
    raise exception 'NADA FOI ALTERADO. A função _loja_segmentos está diferente do esperado. Avise antes de seguir.';
  end if;
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '_liq_segmentos' and pg_get_function_identity_arguments(p.oid) = '';
  if v is null or v not in ('f00118cc4143b64eeca3cfa4e224d1d9', '08961d0de55a30c335246b4eac9ac491') then
    raise exception 'NADA FOI ALTERADO. A função _liq_segmentos está diferente do esperado. Avise antes de seguir.';
  end if;
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'liquida_vitrine' and pg_get_function_identity_arguments(p.oid) = 'p_segmento text, p_busca text, p_ordem text, p_pagina integer, p_token text, p_loja uuid, p_entrega boolean';
  if v is null or v not in ('8f9c8382d534c1051eed57ba3d97adfc', '2176155bc67ecb9bc62c6341936fb0e5') then
    raise exception 'NADA FOI ALTERADO. A função liquida_vitrine está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

-- 1. ramos de loja
create or replace function public._loja_segmentos() returns text[] language sql immutable as $function$
  select array['Moda e calçados', 'Moda íntima e praia', 'Bolsas, malas e acessórios', 'Infantil e brinquedos',
               'Tecidos, aviamentos e armarinho', 'Ótica, joias e relógios', 'Perfumaria e cosméticos', 'Beleza e estética',
               'Farmácia e saúde', 'Produtos naturais e suplementos', 'Supermercado e alimentos', 'Padaria e confeitaria',
               'Açougue, hortifrúti e mercearia', 'Bebidas e conveniência', 'Doces, chocolates e sorvetes',
               'Bares, restaurantes e cafés', 'Casa e decoração', 'Cama, mesa e banho', 'Utilidades domésticas e presentes',
               'Móveis e eletrodomésticos', 'Informática e celulares', 'Games, eletrônicos e som', 'Instrumentos musicais',
               'Papelaria e livraria', 'Festas e embalagens', 'Artesanato e artigos regionais', 'Floricultura e jardinagem',
               'Materiais de construção', 'Ferragens e ferramentas', 'Tintas e acabamentos', 'Elétrica e iluminação',
               'Veículos e autopeças', 'Bicicletas e motos', 'Postos de combustível', 'Esporte e lazer',
               'Caça, pesca e camping', 'Pet e agropecuária', 'Uniformes e EPIs', 'Bazar e variedades', 'Serviços',
               'Outros']
$function$;

-- 2. categorias de produto da Liquida
create or replace function public._liq_segmentos() returns text[] language sql immutable as $function$
  select array['Moda e calçados', 'Moda íntima e praia', 'Bolsas e acessórios', 'Joias, relógios e óculos',
               'Bebês e infantil', 'Brinquedos', 'Papelaria', 'Livros', 'Casa e decoração', 'Cama, mesa e banho',
               'Utilidades domésticas', 'Presentes', 'Móveis e colchões', 'Eletrodomésticos', 'Eletrônicos e celulares',
               'Informática e games', 'Perfumaria e cosméticos', 'Beleza e serviços', 'Saúde e bem-estar',
               'Esporte e fitness', 'Bicicletas, camping e pesca', 'Pet', 'Jardim e flores', 'Ferramentas e construção',
               'Automotivo', 'Alimentos e bebidas', 'Doces e chocolates', 'Gastronomia', 'Festas', 'Artesanato e regionais',
               'Instrumentos musicais', 'Outros']
$function$;

-- 3. vitrine: filtros só das categorias com oferta no ar (o resto da função é igual)
CREATE OR REPLACE FUNCTION public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina integer, p_token text DEFAULT NULL::text, p_loja uuid DEFAULT NULL::uuid, p_entrega boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c liquida%rowtype; v_quem text := _liq_quem(p_token); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), ''); v_so_teste boolean := v_quem = 'teste';
        v_q text[]; v_nq int := 0; v_loja_nome text; v_ofertas jsonb; v_parcial boolean := false; v_sug jsonb := '[]'::jsonb;
        v_ordem text := coalesce(nullif(p_ordem, ''), '');
        v_sem text;                                                    -- semente do sorteio da ordem das lojas (uma por visita)
begin
  c := _liq_cfg(_cidade());
  if v_quem is null then
    return jsonb_build_object('fechada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'campanha_ativa', _hoje_br() between c.d1 and c.d2);
  end if;
  if p_loja is not null then
    select nome into v_loja_nome from lojas where id = p_loja and cidade = _cidade() and situacao = 'ativa' and (not v_so_teste or demo);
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
    from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade()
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
      from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade()
      where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
      order by d nulls last, o.id limit 8) x;
  end if;

  return jsonb_build_object(
    'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'previa', not c.publica, 'teste', v_so_teste, 'segmentos', coalesce((select jsonb_agg(u.s order by u.n) from unnest(_liq_segmentos()) with ordinality u(s, n)      -- só as categorias que têm oferta no ar
        where exists (select 1 from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade()
                      where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo) and o.segmento = u.s)), '[]'::jsonb),
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'campanha_futura', _hoje_br() < c.d1,
    'loja_nome', v_loja_nome,
    'total_ofertas', (select count(*) from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'total_lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'relampago', coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.relampago_fim)
        from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade()
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo) and now() between o.relampago_inicio and o.relampago_fim), '[]'::jsonb),
    -- exemplos para o campo de busca: as primeiras palavras mais comuns nos nomes das ofertas no ar
    'exemplos', coalesce((select jsonb_agg(w order by n desc, w) from (
        select lower(split_part(trim(o.produto), ' ', 1)) w, count(*) n
        from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade()
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
        group by 1 having length(lower(split_part(trim(o.produto), ' ', 1))) >= 4 order by n desc, w limit 3) e), '[]'::jsonb),
    'pagina', v_pag, 'ordem', v_ordem, 'busca_parcial', v_parcial, 'sugestoes', v_sug,
    'ofertas', v_ofertas);
end $function$;

commit;
select 'Pronto: ' || cardinality(public._loja_segmentos()) || ' ramos de loja e ' || cardinality(public._liq_segmentos()) || ' categorias de produto.' as resultado;
