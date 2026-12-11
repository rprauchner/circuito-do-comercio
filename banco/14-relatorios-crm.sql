-- =====================================================================
-- CIRCUITO DO COMÉRCIO · relatórios e CRM da administração
-- Rode no SQL Editor DEPOIS do 13-loja-cadastra-brindes.sql (uma única vez).
-- Duas consultas filtradas no banco, só para a administração:
--  * adm_crm: uma linha por participante, com perfil de compras e visitas.
--  * adm_carimbos: histórico de carimbos, com filtros por loja, tipo e período.
-- Ambas param em 5.000 linhas; o site mostra as primeiras e baixa tudo em CSV.
-- =====================================================================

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
      where (coalesce(p_busca, '') = ''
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
    where k.edicao = v_ed
      and (p_loja is null or k.loja = p_loja)
      and (coalesce(p_tipo, '') = '' or k.tipo = p_tipo)
      and (p_de is null or (k.criado_em at time zone 'America/Sao_Paulo')::date >= p_de)
      and (p_ate is null or (k.criado_em at time zone 'America/Sao_Paulo')::date <= p_ate)
      and (coalesce(p_busca, '') = '' or c.nome ilike '%' || p_busca || '%')
    order by k.criado_em desc, k.id desc
    limit 5000) x), '[]'::jsonb);
end $$;

revoke execute on function public.adm_crm(text, text, uuid, int), public.adm_carimbos(uuid, text, date, date, text) from public, anon, authenticated;
grant execute on function public.adm_crm(text, text, uuid, int), public.adm_carimbos(uuid, text, date, date, text) to authenticated;
