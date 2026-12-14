-- =====================================================================
-- 71 - SEGMENTO DA LOJA E ASSOCIAÇÃO À ENTIDADE
-- Rode DEPOIS do 68 (não depende dos scripts do Instagram).
-- O que faz:
--   1) Cada loja passa a ter um segmento, escolhido de uma lista fechada.
--      A própria loja informa no painel dela; a organização pode corrigir.
--   2) A organização marca quais lojas são associadas à entidade.
--      A loja não vê nem altera essa marcação.
--   3) Novo resultado da edição: movimento por segmento e comparação
--      entre associadas e não associadas. Só números, sem nomes de
--      clientes.
-- Não muda nenhuma função que já existe: só cria coisas novas.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
begin
  if to_regprocedure('public._so_adm()') is null or to_regprocedure('public._ed_vista()') is null or to_regprocedure('public._loj(text)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes os scripts até o 68.';
  end if;
end $conf$;

alter table public.lojas add column if not exists segmento text;
alter table public.lojas add column if not exists associada boolean not null default false;

-- lista fechada de segmentos do comércio (para mudar a lista, basta trocar esta função)
create or replace function public._loja_segmentos() returns text[]
language sql immutable as $f$
  select array['Moda e calçados', 'Infantil e brinquedos', 'Casa e decoração', 'Móveis e eletrodomésticos', 'Supermercado e alimentos',
               'Bares, restaurantes e cafés', 'Farmácia e saúde', 'Beleza e estética', 'Papelaria e livraria', 'Ótica, joias e relógios',
               'Informática e celulares', 'Materiais de construção', 'Veículos e autopeças', 'Esporte e lazer', 'Pet e agropecuária',
               'Serviços', 'Outros']
$f$;
revoke all on function public._loja_segmentos() from public, anon, authenticated;

-- painel da loja: o segmento dela e a lista para escolher (a associação não aparece para a loja)
create or replace function public.loja_classe(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object('segmento', l.segmento, 'segmentos', to_jsonb(_loja_segmentos()));
end $f$;

create or replace function public.loja_segmento_salvar(p_token text, p_segmento text) returns void
language plpgsql security definer set search_path = public as $f$
declare l lojas%rowtype := _loj(p_token);
begin
  if p_segmento is null or not (p_segmento = any (_loja_segmentos())) then raise exception 'Escolha um segmento da lista.'; end if;
  update lojas set segmento = p_segmento where id = l.id and segmento is distinct from p_segmento;
end $f$;

-- organização: segmento e associação de cada loja da cidade
create or replace function public.adm_lojas_classe() returns jsonb
language plpgsql security definer set search_path = public as $f$
begin
  perform _so_adm();
  return jsonb_build_object(
    'segmentos', to_jsonb(_loja_segmentos()),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'segmento', l.segmento, 'associada', l.associada, 'situacao', l.situacao) order by l.nome)
                         from lojas l where l.cidade = _cidade() and not l.teste), '[]'::jsonb));
end $f$;

create or replace function public.adm_loja_classificar(p_loja uuid, p_segmento text, p_associada boolean) returns void
language plpgsql security definer set search_path = public as $f$
declare v_seg text := nullif(trim(coalesce(p_segmento, '')), '');
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja and cidade = _cidade()) then raise exception 'Loja não encontrada.'; end if;
  if v_seg is not null and not (v_seg = any (_loja_segmentos())) then raise exception 'Escolha um segmento da lista.'; end if;
  update lojas set segmento = v_seg, associada = coalesce(p_associada, false)
   where id = p_loja and (segmento is distinct from v_seg or associada is distinct from coalesce(p_associada, false));
end $f$;

-- resultado da edição por segmento e por associação. p_edicao nulo = edição atual; em consulta, o painel informa a encerrada.
create or replace function public.adm_segmentos(p_edicao bigint default null) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare v_ed bigint; r jsonb;
begin
  perform _so_adm();
  select id into v_ed from edicoes where cidade = _cidade() and (case when p_edicao is null then atual else id = p_edicao end) limit 1;
  if v_ed is null then raise exception 'Edição não encontrada.'; end if;
  with base as (
    select k.cliente, k.loja, k.tipo
      from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja and l.cidade = _cidade()
     where k.edicao = v_ed and not c.teste and not l.teste),
  lj as (select l.id, coalesce(l.segmento, '') as segmento, l.associada from lojas l where l.cidade = _cidade() and l.situacao = 'ativa' and not l.teste),
  por_seg as (
    select j.segmento, count(distinct j.id) as lojas, count(distinct b.loja) as lojas_com_carimbo,
           count(*) filter (where b.tipo = 'visita') as visitas, count(*) filter (where b.tipo = 'compra') as compras, count(distinct b.cliente) as clientes
      from lj j left join base b on b.loja = j.id group by j.segmento),
  por_ass as (
    select j.associada, count(distinct j.id) as lojas, count(distinct b.loja) as lojas_com_carimbo,
           count(*) filter (where b.tipo = 'visita') as visitas, count(*) filter (where b.tipo = 'compra') as compras, count(distinct b.cliente) as clientes
      from lj j left join base b on b.loja = j.id group by j.associada)
  select jsonb_build_object(
    'edicao', (select jsonb_build_object('id', id, 'nome', nome) from edicoes where id = v_ed),
    'lojas', (select count(*) from lj),
    'sem_segmento', (select count(*) from lj where segmento = ''),
    'associadas', (select count(*) from lj where associada),
    'por_segmento', coalesce((select jsonb_agg(jsonb_build_object('segmento', nullif(segmento, ''), 'lojas', lojas, 'lojas_com_carimbo', lojas_com_carimbo,
                       'visitas', visitas, 'compras', compras, 'clientes', clientes) order by (visitas + compras) desc, lojas desc, segmento) from por_seg), '[]'::jsonb),
    'por_associacao', coalesce((select jsonb_agg(jsonb_build_object('associada', associada, 'lojas', lojas, 'lojas_com_carimbo', lojas_com_carimbo,
                       'visitas', visitas, 'compras', compras, 'clientes', clientes) order by associada desc) from por_ass), '[]'::jsonb))
    into r;
  return r;
end $f$;

revoke all on function public.loja_classe(text) from public;
revoke all on function public.loja_segmento_salvar(text, text) from public;
grant execute on function public.loja_classe(text) to anon, authenticated;
grant execute on function public.loja_segmento_salvar(text, text) to anon, authenticated;
revoke all on function public.adm_lojas_classe() from public, anon;
revoke all on function public.adm_loja_classificar(uuid, text, boolean) from public, anon;
revoke all on function public.adm_segmentos(bigint) from public, anon;
grant execute on function public.adm_lojas_classe() to authenticated;
grant execute on function public.adm_loja_classificar(uuid, text, boolean) to authenticated;
grant execute on function public.adm_segmentos(bigint) to authenticated;

commit;

select 'Pronto: segmento e associação instalados. Lojas sem segmento: '
       || (select count(*) from lojas where segmento is null and not teste) || '.' as resultado;
