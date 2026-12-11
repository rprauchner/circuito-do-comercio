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
