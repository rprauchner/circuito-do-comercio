-- =====================================================================
-- 87 - VITRINE: GUARDAR OFERTA PARA A CAMPANHA E CONTAGEM POR DIA
-- Não depende dos scripts 85 e 86 (pode rodar antes ou depois deles).
-- O que faz:
--   * A loja pode cadastrar uma oferta e GUARDAR para o primeiro dia da
--     campanha (ex.: Liquida, 25/01). A oferta fica pronta no painel da
--     loja e só aparece na vitrine naquele dia, sozinha.
--   * Se a data da campanha mudar, as ofertas guardadas acompanham.
--   * Guardar e soltar ficam no histórico da oferta.
--   * Visualizações e contatos das ofertas passam a ser contados também
--     POR DIA. Os totais de sempre continuam iguais.
--   * A organização ganha um resumo por período (antes, durante e
--     depois da campanha) e o dia a dia da campanha.
-- Nenhuma oferta começa guardada: nada muda até alguém marcar a opção.
-- Seguro: confere antes o que vai usar; se algo estiver diferente do
-- esperado, não altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  if to_regclass('public.ofertas') is null or to_regclass('public.oferta_contagem') is null or to_regclass('public.oferta_vendas') is null
     or to_regclass('public.liquida') is null or to_regclass('public.lojas') is null or to_regclass('public.oferta_historico') is null
     or to_regprocedure('public._hoje_br()') is null or to_regprocedure('public._loj(text)') is null or to_regprocedure('public._cidade()') is null
     or to_regprocedure('public._so_liquida()') is null or to_regprocedure('public._liq_cfg(text)') is null
     or to_regprocedure('public.loja_oferta_salvar(text,bigint,text,text,numeric,numeric,text,integer,boolean,timestamptz,timestamptz,text[],text,date,integer)') is null
     or to_regprocedure('public.adm_oferta_salvar(uuid,bigint,text,text,numeric,numeric,text,integer,boolean,timestamptz,timestamptz,text[],text,date,integer)') is null then
    raise exception 'NADA FOI ALTERADO. Faltam partes da vitrine neste banco (scripts até o 84). Avise antes de seguir.';
  end if;
  -- a única função existente que este script troca: confere se ela está como o esperado antes de mexer
  select md5(regexp_replace(trim(replace(p.prosrc, E'\r', '')), '\s+', ' ', 'g')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '_liq_vigente' and pg_get_function_identity_arguments(p.oid) = 'o ofertas';
  if v is null or v not in ('dddad03227c884381fff3c88b994cf3a', '542eca3488c4955cc3e956897f041ac7') then
    raise exception 'NADA FOI ALTERADO. A função _liq_vigente está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

-- ---------------------------------------------------------------------
-- 1. A oferta guardada
--    inicio = dia em que a oferta passa a aparecer na vitrine.
--    Vazio = aparece logo ao publicar, como sempre.
-- ---------------------------------------------------------------------
alter table public.ofertas add column if not exists inicio date;

-- oferta no ar: ganha uma condição (guardada só vale a partir do dia marcado). O resto continua igual.
create or replace function public._liq_vigente(o public.ofertas) returns boolean
language sql stable as $$ select o.situacao = 'aprovada' and (o.valida_ate is null or o.valida_ate >= _hoje_br()) and (o.quantidade is null or o.quantidade > 0) and (o.inicio is null or o.inicio <= _hoje_br()) $$;

-- ---------------------------------------------------------------------
-- 2. Guardar (ou soltar) uma oferta
--    Guardar = marcar o primeiro dia da campanha da cidade da loja.
-- ---------------------------------------------------------------------
create or replace function public._oferta_guardar(p_id bigint, p_guardar boolean) returns void
language plpgsql security definer set search_path = public as $f$
declare o ofertas%rowtype; c liquida; v_ini date; v_quem text;
begin
  select * into o from ofertas where id = p_id;
  if not found then return; end if;
  if coalesce(p_guardar, false) then
    c := _liq_cfg((select cidade from lojas where id = o.loja));
    if c.id = 0 or c.d1 is null or c.d1 <= _hoje_br() then
      raise exception 'Não há campanha por começar: publique a oferta normalmente.';
    end if;
    if o.relampago_inicio is not null then
      raise exception 'Oferta-relâmpago já tem hora para começar e não pode ser guardada.';
    end if;
    if o.valida_ate is not null and o.valida_ate < c.d1 then
      raise exception 'A validade termina antes do início da campanha (%). Corrija a validade.', to_char(c.d1, 'DD/MM');
    end if;
    v_ini := c.d1;
  end if;
  -- nada a fazer: já está como pedido, ou era uma guardada cujo dia já chegou (já está na vitrine)
  if o.inicio is not distinct from v_ini or (v_ini is null and o.inicio <= _hoje_br()) then return; end if;
  update ofertas set inicio = v_ini where id = p_id;
  -- fica no histórico da oferta, como as outras alterações
  v_quem := case when auth.uid() is not null
                 then 'organização (' || coalesce((select email from auth.users where id = auth.uid()), 'adm') || ')'
                 else 'loja' end;
  insert into oferta_historico (oferta, loja, quem, acao, antes, depois)
  values (o.id, o.loja, v_quem, 'alterou', jsonb_build_object('inicio', o.inicio), jsonb_build_object('inicio', v_ini));
end $f$;
revoke all on function public._oferta_guardar(bigint, boolean) from public, anon, authenticated;

-- A loja salva a oferta e diz se ela fica guardada. Usa a função de sempre para salvar
-- (as mesmas regras e conferências) e, na mesma operação, marca ou desmarca o dia.
create or replace function public.loja_oferta_salvar_campanha(
  p_token text, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric,
  p_pagamento text, p_quantidade int, p_destaque boolean, p_relampago_inicio timestamptz, p_relampago_fim timestamptz,
  p_fotos text[], p_tipo text default 'oferta', p_valida_ate date default null, p_pix_desconto int default null,
  p_guardar boolean default false) returns bigint
language plpgsql security definer set search_path = public as $f$
declare v_id bigint;
begin
  v_id := loja_oferta_salvar(p_token, p_id, p_produto, p_segmento, p_preco_antes, p_preco, p_pagamento, p_quantidade,
                             p_destaque, p_relampago_inicio, p_relampago_fim, p_fotos, p_tipo, p_valida_ate, p_pix_desconto);
  perform _oferta_guardar(v_id, p_guardar);
  return v_id;
end $f$;
revoke all on function public.loja_oferta_salvar_campanha(text, bigint, text, text, numeric, numeric, text, integer, boolean, timestamptz, timestamptz, text[], text, date, integer, boolean) from public;
grant execute on function public.loja_oferta_salvar_campanha(text, bigint, text, text, numeric, numeric, text, integer, boolean, timestamptz, timestamptz, text[], text, date, integer, boolean) to anon, authenticated;

-- O mesmo para o cadastro que a organização faz em nome da loja.
create or replace function public.adm_oferta_salvar_campanha(
  p_loja uuid, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric,
  p_pagamento text, p_quantidade int, p_destaque boolean, p_relampago_inicio timestamptz, p_relampago_fim timestamptz,
  p_fotos text[], p_tipo text default 'oferta', p_valida_ate date default null, p_pix_desconto int default null,
  p_guardar boolean default false) returns bigint
language plpgsql security definer set search_path = public as $f$
declare v_id bigint;
begin
  v_id := adm_oferta_salvar(p_loja, p_id, p_produto, p_segmento, p_preco_antes, p_preco, p_pagamento, p_quantidade,
                            p_destaque, p_relampago_inicio, p_relampago_fim, p_fotos, p_tipo, p_valida_ate, p_pix_desconto);
  perform _oferta_guardar(v_id, p_guardar);
  return v_id;
end $f$;
revoke all on function public.adm_oferta_salvar_campanha(uuid, bigint, text, text, numeric, numeric, text, integer, boolean, timestamptz, timestamptz, text[], text, date, integer, boolean) from public, anon;
grant execute on function public.adm_oferta_salvar_campanha(uuid, bigint, text, text, numeric, numeric, text, integer, boolean, timestamptz, timestamptz, text[], text, date, integer, boolean) to authenticated;

-- Se o primeiro dia da campanha mudar, as ofertas guardadas para o dia antigo passam para o novo.
create or replace function public._liquida_muda_inicio() returns trigger
language plpgsql security definer set search_path = public as $f$
begin
  if old.d1 is not null and new.d1 is not null and new.d1 <> old.d1 then
    with m as (
      update ofertas o set inicio = new.d1
        from lojas l
       where l.id = o.loja and l.cidade = new.cidade and o.inicio = old.d1 and o.inicio > _hoje_br()
      returning o.id, o.loja)
    insert into oferta_historico (oferta, loja, quem, acao, antes, depois)
    select m.id, m.loja, 'sistema', 'alterou', jsonb_build_object('inicio', old.d1), jsonb_build_object('inicio', new.d1) from m;
  end if;
  return null;
end $f$;
revoke all on function public._liquida_muda_inicio() from public, anon, authenticated;
drop trigger if exists liquida_muda_inicio on public.liquida;
create trigger liquida_muda_inicio after update of d1 on public.liquida for each row execute function public._liquida_muda_inicio();

-- ---------------------------------------------------------------------
-- 3. O que os painéis precisam saber sobre as guardadas
-- ---------------------------------------------------------------------
-- Painel da loja: o dia em que as guardadas aparecem (vazio se não há campanha por começar) e quais ofertas dela estão guardadas.
create or replace function public.loja_guardadas(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare l lojas%rowtype := _loj(p_token); c liquida;
begin
  c := _liq_cfg(l.cidade);
  return jsonb_build_object(
    'inicio', case when c.id <> 0 and c.d1 > _hoje_br() then c.d1 end,
    'campanha', case when c.id <> 0 then c.nome end,
    'ofertas', coalesce((select jsonb_object_agg(o.id::text, o.inicio) from ofertas o where o.loja = l.id and o.inicio > _hoje_br()), '{}'::jsonb));
end $f$;
revoke all on function public.loja_guardadas(text) from public;
grant execute on function public.loja_guardadas(text) to anon, authenticated;

-- Painel da organização (só da cidade dela): quantas ofertas aprovadas ainda estão guardadas, quais são e quantas por loja.
create or replace function public.adm_liquida_guardadas() returns jsonb
language plpgsql security definer set search_path = public as $f$
declare c liquida; cid text;
begin
  perform _so_liquida();
  cid := _cidade(); c := _liq_cfg(cid);
  return jsonb_build_object(
    'inicio', case when c.id <> 0 and c.d1 > _hoje_br() then c.d1 end,
    'total', (select count(*) from ofertas o join lojas l on l.id = o.loja and l.cidade = cid where o.situacao = 'aprovada' and o.inicio > _hoje_br()),
    'ofertas', coalesce((select jsonb_object_agg(o.id::text, o.inicio) from ofertas o join lojas l on l.id = o.loja and l.cidade = cid where o.inicio > _hoje_br()), '{}'::jsonb),
    'por_loja', coalesce((select jsonb_object_agg(t.loja::text, t.n)
                            from (select o.loja, count(*) n from ofertas o join lojas l on l.id = o.loja and l.cidade = cid
                                   where o.situacao = 'aprovada' and o.inicio > _hoje_br() group by o.loja) t), '{}'::jsonb));
end $f$;
revoke all on function public.adm_liquida_guardadas() from public, anon;
grant execute on function public.adm_liquida_guardadas() to authenticated;

-- ---------------------------------------------------------------------
-- 4. Contagem por dia
--    A contagem de sempre (oferta_contagem) continua sendo o total.
--    Cada visualização ou contato novo também soma no dia em que aconteceu.
-- ---------------------------------------------------------------------
create table if not exists public.oferta_contagem_dia (
  oferta bigint not null references public.ofertas(id) on delete cascade,
  tipo text not null check (tipo in ('ver','whatsapp','rota')),
  dia date not null,
  n int not null default 0,
  primary key (oferta, tipo, dia));
create index if not exists oferta_contagem_dia_dia on public.oferta_contagem_dia (dia);
alter table public.oferta_contagem_dia enable row level security;   -- sem política: só as funções abaixo leem e gravam
revoke all on table public.oferta_contagem_dia from anon, authenticated;

-- o dia em que a contagem por dia começou (o dia em que este script rodou pela primeira vez): uma linha só
create table if not exists public.oferta_contagem_desde (
  unico boolean primary key default true check (unico),
  dia date not null);
alter table public.oferta_contagem_desde enable row level security;
revoke all on table public.oferta_contagem_desde from anon, authenticated;
insert into public.oferta_contagem_desde (dia) values (public._hoje_br()) on conflict (unico) do nothing;

create or replace function public._oferta_contagem_dia() returns trigger
language plpgsql security definer set search_path = public as $f$
declare v int := new.n - case when tg_op = 'UPDATE' then old.n else 0 end;
begin
  if v > 0 then
    insert into oferta_contagem_dia (oferta, tipo, dia, n) values (new.oferta, new.tipo, _hoje_br(), v)
    on conflict (oferta, tipo, dia) do update set n = oferta_contagem_dia.n + excluded.n;
  end if;
  return null;
end $f$;
revoke all on function public._oferta_contagem_dia() from public, anon, authenticated;
drop trigger if exists oferta_contagem_dia on public.oferta_contagem;
create trigger oferta_contagem_dia after insert or update of n on public.oferta_contagem for each row execute function public._oferta_contagem_dia();

-- ---------------------------------------------------------------------
-- 5. Resumo por período, para a organização (só da cidade dela)
--    antes = tudo o que veio antes do primeiro dia da campanha (inclui o
--    que foi contado antes deste script, que não tem data);
--    desde = o dia em que a contagem por dia começou;
--    campanha = do primeiro ao último dia; depois = do dia seguinte em diante.
--    Vendas = as informadas pelas lojas no botão "Vendi", pela data do registro.
-- ---------------------------------------------------------------------
create or replace function public.adm_liquida_periodos() returns jsonb
language plpgsql security definer set search_path = public as $f$
declare c liquida; cid text;
begin
  perform _so_liquida();
  cid := _cidade(); c := _liq_cfg(cid);
  if c.id = 0 or c.d1 is null or c.d2 is null then return jsonb_build_object('d1', null); end if;
  return (
    with kd as (select d.dia, d.tipo, sum(d.n)::bigint n
                  from oferta_contagem_dia d join ofertas o on o.id = d.oferta join lojas l on l.id = o.loja and l.cidade = cid
                 group by d.dia, d.tipo),
         kt as (select k.tipo, sum(k.n)::bigint n
                  from oferta_contagem k join ofertas o on o.id = k.oferta join lojas l on l.id = o.loja and l.cidade = cid
                 group by k.tipo),
         vd as (select (v.criado_em at time zone 'America/Sao_Paulo')::date dia, count(*)::bigint registros,
                       sum(v.quantidade)::bigint unidades, sum(v.preco * v.quantidade) valor
                  from oferta_vendas v join lojas l on l.id = v.loja and l.cidade = cid
                 group by 1)
    select jsonb_build_object(
      'd1', c.d1, 'd2', c.d2, 'hoje', _hoje_br(),
      'desde', (select dia from oferta_contagem_desde),
      'antes', jsonb_build_object(
        'ver', greatest(0, coalesce((select n from kt where tipo = 'ver'), 0) - coalesce((select sum(n) from kd where tipo = 'ver' and dia >= c.d1), 0)),
        'whatsapp', greatest(0, coalesce((select n from kt where tipo = 'whatsapp'), 0) - coalesce((select sum(n) from kd where tipo = 'whatsapp' and dia >= c.d1), 0)),
        'rota', greatest(0, coalesce((select n from kt where tipo = 'rota'), 0) - coalesce((select sum(n) from kd where tipo = 'rota' and dia >= c.d1), 0)),
        'registros', coalesce((select sum(registros) from vd where dia < c.d1), 0),
        'unidades', coalesce((select sum(unidades) from vd where dia < c.d1), 0),
        'valor', coalesce((select sum(valor) from vd where dia < c.d1), 0)),
      'campanha', jsonb_build_object(
        'ver', coalesce((select sum(n) from kd where tipo = 'ver' and dia between c.d1 and c.d2), 0),
        'whatsapp', coalesce((select sum(n) from kd where tipo = 'whatsapp' and dia between c.d1 and c.d2), 0),
        'rota', coalesce((select sum(n) from kd where tipo = 'rota' and dia between c.d1 and c.d2), 0),
        'registros', coalesce((select sum(registros) from vd where dia between c.d1 and c.d2), 0),
        'unidades', coalesce((select sum(unidades) from vd where dia between c.d1 and c.d2), 0),
        'valor', coalesce((select sum(valor) from vd where dia between c.d1 and c.d2), 0)),
      'depois', jsonb_build_object(
        'ver', coalesce((select sum(n) from kd where tipo = 'ver' and dia > c.d2), 0),
        'whatsapp', coalesce((select sum(n) from kd where tipo = 'whatsapp' and dia > c.d2), 0),
        'rota', coalesce((select sum(n) from kd where tipo = 'rota' and dia > c.d2), 0),
        'registros', coalesce((select sum(registros) from vd where dia > c.d2), 0),
        'unidades', coalesce((select sum(unidades) from vd where dia > c.d2), 0),
        'valor', coalesce((select sum(valor) from vd where dia > c.d2), 0)),
      'dias', (select jsonb_agg(jsonb_build_object('dia', g.dia,
                        'ver', coalesce((select n from kd where tipo = 'ver' and dia = g.dia), 0),
                        'whatsapp', coalesce((select n from kd where tipo = 'whatsapp' and dia = g.dia), 0),
                        'rota', coalesce((select n from kd where tipo = 'rota' and dia = g.dia), 0),
                        'registros', coalesce((select registros from vd where dia = g.dia), 0),
                        'valor', coalesce((select valor from vd where dia = g.dia), 0)) order by g.dia)
                 from (select generate_series(c.d1::timestamp, least(c.d2, c.d1 + 44)::timestamp, interval '1 day')::date dia) g)));
end $f$;
revoke all on function public.adm_liquida_periodos() from public, anon;
grant execute on function public.adm_liquida_periodos() to authenticated;

commit;
select 'Pronto: as lojas já podem guardar ofertas para a campanha, e a vitrine passa a contar visualizações e contatos por dia.' as resultado;
