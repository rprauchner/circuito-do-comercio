-- =====================================================================
-- 74 - COMPARATIVOS: ENTRE EDIÇÕES (entidade) E ENTRE CIDADES E REGIÕES (plataforma)
-- Rode DEPOIS do 73.
-- O que faz:
--   - a organização de cada cidade ganha a tela "Comparativo", que põe as
--     edições da cidade lado a lado (participantes, carimbos, compras,
--     cupons, lojas, clientes que voltaram, segmentos, associadas);
--   - a administração da plataforma ganha o "Comparativo geral", com os
--     mesmos números de todas as cidades, agrupados também por região;
--   - cada cidade passa a ter uma região, que só a plataforma define.
-- Só números somados: nenhum participante é identificado.
-- Não muda nenhuma função que já existe. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
begin
  if to_regprocedure('public.adm_nao_associadas()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 73-lojas-nao-associadas.sql.';
  end if;
end $conf$;

alter table public.cidades add column if not exists regiao text;

-- Os números de uma edição (uso interno das duas telas).
create or replace function public._ed_resumo(p_ed bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $f$
declare e edicoes%rowtype; v_ant bigint; r jsonb;
begin
  select * into e from edicoes where id = p_ed;
  if not found then return null; end if;
  select x.id into v_ant from edicoes x where x.cidade = e.cidade and x.d1 < e.d1 order by x.d1 desc, x.id desc limit 1;
  with base as (
    select k.cliente, k.loja, k.tipo, (k.criado_em at time zone 'America/Sao_Paulo')::date as dia, coalesce(c.pais, 'BR') as pais,
           coalesce(l.segmento, '') as segmento, l.associada
      from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja and l.cidade = e.cidade
     where k.edicao = e.id and not c.teste and not l.teste),
  por_cli as (select cliente, count(distinct loja) as lojas, count(distinct dia) as dias, bool_or(pais <> 'BR') as fora from base group by cliente),
  antes as (                      -- quem já tinha participado de uma edição anterior da mesma cidade
    select distinct k.cliente from carimbos k join edicoes x on x.id = k.edicao
     where x.cidade = e.cidade and x.d1 < e.d1 and k.cliente in (select cliente from por_cli)),
  da_ant as (select distinct k.cliente from carimbos k where k.edicao = v_ant and k.cliente in (select cliente from por_cli)),
  ant as (select count(distinct k.cliente) as n from carimbos k join clientes c on c.id = k.cliente where k.edicao = v_ant and not c.teste)
  select jsonb_build_object(
    'participantes', (select count(*) from por_cli),
    'carimbos', (select count(*) from base),
    'visitas', (select count(*) from base where tipo = 'visita'),
    'compras', (select count(*) from base where tipo = 'compra'),
    'compraram', (select count(distinct cliente) from base where tipo = 'compra'),
    'lojas', (select count(distinct loja) from base),
    'cupons', (select count(*) from cupons u join clientes c on c.id = u.cliente where u.edicao = e.id and not c.teste),
    'com_cupom', (select count(distinct u.cliente) from cupons u join clientes c on c.id = u.cliente where u.edicao = e.id and not c.teste),
    'media_lojas', (select round(avg(lojas), 1) from por_cli),
    'dias', (select count(distinct dia) from base),
    'voltaram_outro_dia', (select count(*) from por_cli where dias > 1),
    'de_fora', (select count(*) from por_cli where fora),
    'itens', (select count(*) from premios p where p.edicao = e.id and p.situacao = 'aceito'),
    'valor_premios', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.situacao = 'aceito'),
    'lojas_com_item', (select count(distinct p.loja) from premios p where p.edicao = e.id and p.situacao = 'aceito' and p.loja is not null),
    'lojas_com_experiencia', (select count(*) from lojas l where l.cidade = e.cidade and not l.teste and _exp_tem(e.id, l.id)),
    'tem_anterior', v_ant is not null,
    'recorrentes', (select count(*) from antes),
    'novos', (select count(*) from por_cli) - (select count(*) from antes),
    'da_anterior', (select count(*) from da_ant),
    'anterior_participantes', (select n from ant),
    'associadas', jsonb_build_object('lojas', (select count(distinct loja) from base where associada), 'carimbos', (select count(*) from base where associada),
                                     'clientes', (select count(distinct cliente) from base where associada)),
    'nao_associadas', jsonb_build_object('lojas', (select count(distinct loja) from base where not associada), 'carimbos', (select count(*) from base where not associada),
                                     'clientes', (select count(distinct cliente) from base where not associada)),
    'segmentos', coalesce((select jsonb_agg(jsonb_build_object('segmento', nullif(s.segmento, ''), 'lojas', s.lojas, 'carimbos', s.carimbos, 'clientes', s.clientes)
                             order by s.carimbos desc, s.segmento)
                           from (select segmento, count(distinct loja) as lojas, count(*) as carimbos, count(distinct cliente) as clientes from base group by segmento) s), '[]'::jsonb))
    into r;
  return r;
end $f$;
revoke all on function public._ed_resumo(bigint) from public, anon, authenticated;

-- Comparativo entre as edições da cidade (organização da cidade e plataforma).
create or replace function public.adm_comparativo() returns jsonb
language plpgsql stable security definer set search_path = public as $f$
declare v_cid text; v_a bigint; v_b bigint;
begin
  perform _so_adm();
  v_cid := _cidade();
  -- as duas edições mais recentes que tiveram carimbos, para a evolução loja a loja
  select max(id) filter (where n = 1), max(id) filter (where n = 2) into v_b, v_a
    from (select x.id, row_number() over (order by x.d1 desc, x.id desc) as n
            from edicoes x where x.cidade = v_cid and exists (select 1 from carimbos k where k.edicao = x.id)) z;
  return jsonb_build_object(
    'cidade', (select jsonb_build_object('id', c.id, 'nome', c.nome) from cidades c where c.id = v_cid),
    'edicoes', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'nome', x.nome, 'd1', x.d1, 'd2', x.d2, 'atual', x.atual,
                           'carimbos_por_cupom', x.carimbos_por_cupom, 'r', _ed_resumo(x.id)) order by x.d1, x.id)
                         from edicoes x where x.cidade = v_cid), '[]'::jsonb),
    'par', case when v_a is null then null else jsonb_build_object('antes', v_a, 'agora', v_b) end,
    'lojas', case when v_a is null then '[]'::jsonb else coalesce((
        select jsonb_agg(jsonb_build_object('nome', l.nome, 'segmento', l.segmento, 'associada', l.associada, 'antes', t.antes, 'agora', t.agora) order by (t.agora - t.antes) desc, l.nome)
          from (select k.loja, count(distinct k.cliente) filter (where k.edicao = v_a) as antes, count(distinct k.cliente) filter (where k.edicao = v_b) as agora
                  from carimbos k join clientes c on c.id = k.cliente where k.edicao in (v_a, v_b) and not c.teste group by k.loja) t
          join lojas l on l.id = t.loja and l.cidade = v_cid and not l.teste), '[]'::jsonb) end);
end $f$;

-- Comparativo geral: todas as cidades e regiões (só a administração da plataforma).
create or replace function public.adm_comparativo_geral() returns jsonb
language plpgsql stable security definer set search_path = public as $f$
begin
  perform _so_plataforma();
  return jsonb_build_object(
    'cidades', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'uf', c.uf, 'regiao', c.regiao, 'ativa', c.ativa,
                           'lojas_ativas', (select count(*) from lojas l where l.cidade = c.id and l.situacao = 'ativa' and not l.teste),
                           'associadas', (select count(*) from lojas l where l.cidade = c.id and l.situacao = 'ativa' and not l.teste and l.associada),
                           'cadastrados', (select count(*) from cliente_cidades k join clientes x on x.id = k.cliente where k.cidade = c.id and not x.teste))
                           order by (c.id <> 'sao-borja'), c.nome) from cidades c), '[]'::jsonb),
    'edicoes', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'cidade', x.cidade, 'nome', x.nome, 'd1', x.d1, 'd2', x.d2, 'atual', x.atual,
                           'r', _ed_resumo(x.id)) order by x.d1, x.id) from edicoes x), '[]'::jsonb));
end $f$;

-- A região de uma cidade (só a administração da plataforma).
create or replace function public.adm_cidade_regiao(p_cidade text, p_regiao text) returns void
language plpgsql security definer set search_path = public as $f$
declare v text := nullif(btrim(regexp_replace(coalesce(p_regiao, ''), '\s+', ' ', 'g')), '');
begin
  perform _so_plataforma();
  if v is not null and length(v) > 60 then raise exception 'O nome da região pode ter até 60 letras.'; end if;
  update cidades set regiao = v where id = p_cidade;
  if not found then raise exception 'Cidade não encontrada.'; end if;
end $f$;

revoke all on function public.adm_comparativo() from public, anon;
revoke all on function public.adm_comparativo_geral() from public, anon;
revoke all on function public.adm_cidade_regiao(text, text) from public, anon;
grant execute on function public.adm_comparativo() to authenticated;
grant execute on function public.adm_comparativo_geral() to authenticated;
grant execute on function public.adm_cidade_regiao(text, text) to authenticated;

commit;

select 'Pronto: comparativo entre edições e comparativo geral.' as resultado;
