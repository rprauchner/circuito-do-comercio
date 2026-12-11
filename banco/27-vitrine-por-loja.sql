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
