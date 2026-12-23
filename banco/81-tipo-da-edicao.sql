-- =====================================================================
-- 81 - TIPO DA EDIÇÃO: CIRCUITO (CARIMBOS) OU LIQUIDA (VITRINE)
-- Rode DEPOIS do 79 (o 80 é só o de Itaqui; tanto faz a ordem).
-- O que faz:
--   Cada edição passa a ter um tipo.
--   * Circuito: como sempre, com carimbos, cupons e sorteio.
--   * Liquida: a edição acontece na vitrine de ofertas. Os carimbos
--     ficam sempre bloqueados e a data da edição é a data da vitrine
--     (mudou num lugar, muda no outro).
--   Ao criar uma edição nova, o painel pergunta o tipo. A edição atual
--   pode ter o tipo corrigido em Configuração enquanto não tiver carimbos.
--   Todas as edições que já existem ficam como Circuito; nada muda nelas.
-- Seguro: confere as funções antes; se alguma estiver diferente do
-- esperado, não altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text; n text;
begin
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '_aberta' and pg_get_function_identity_arguments(p.oid) = 'e edicoes';
  if v is null or v not in ('1a3e437e1f546d46c0e014683d92e544', '174cca1263e60bf19d0019921e3898c4') then
    raise exception 'NADA FOI ALTERADO. A função _aberta está diferente do esperado. Avise antes de seguir.';
  end if;
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '_ed_json' and pg_get_function_identity_arguments(p.oid) = 'e edicoes';
  if v is null or v not in ('c4a21dac92b1d53d2a6da5afdf8b5e58', 'f97b9d5ecfbbd022e87b20f038cd16eb') then
    raise exception 'NADA FOI ALTERADO. A função _ed_json está diferente do esperado. Avise antes de seguir.';
  end if;
  select md5(replace(p.prosrc, E'\r', '')), pg_get_function_identity_arguments(p.oid) into v, n from pg_proc p join pg_namespace s on s.oid = p.pronamespace
   where s.nspname = 'public' and p.proname = 'adm_nova_edicao';
  if v is null or not ((n = 'p_nome text, p_d1 date, p_d2 date' and v = '230be1c55a06891bdbd4637a152743a7')
                    or (n = 'p_nome text, p_d1 date, p_d2 date, p_tipo text' and v = '53f363c44464c6599e43b8153da1344a')) then
    raise exception 'NADA FOI ALTERADO. A função adm_nova_edicao está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

-- 1. o tipo da edição
alter table public.edicoes add column if not exists tipo text not null default 'circuito';
do $c$ begin
  if not exists (select 1 from pg_constraint where conname = 'edicoes_tipo_check') then
    alter table public.edicoes add constraint edicoes_tipo_check check (tipo in ('circuito', 'liquida'));
  end if;
end $c$;

-- 2. edição da Liquida nunca abre carimbos
create or replace function public._aberta(e public.edicoes) returns boolean
language sql stable set search_path = public as $f$
  select coalesce(e.tipo = 'circuito' and (e.modo = 'aberto' or (e.modo = 'auto'
    and (now() at time zone 'America/Sao_Paulo')::date between e.d1 and e.d2
    and (e.hora_abre is null or (now() at time zone 'America/Sao_Paulo')::time >= e.hora_abre)
    and (e.hora_fecha is null or (now() at time zone 'America/Sao_Paulo')::time < e.hora_fecha))), false)
$f$;

-- 3. as telas recebem o tipo junto com os dados da edição
create or replace function public._ed_json(e public.edicoes) returns jsonb
language sql stable set search_path = public as $f$
  select jsonb_build_object('id', e.id, 'nome', e.nome, 'd1', e.d1, 'd2', e.d2, 'modo', e.modo, 'aberta', public._aberta(e),
    'hora_abre', to_char(e.hora_abre, 'HH24:MI'), 'hora_fecha', to_char(e.hora_fecha, 'HH24:MI'),
    'por_cupom', e.carimbos_por_cupom, 'visita_vale', e.visita_vale, 'limite_dia', e.limite_por_dia, 'tipo', e.tipo)
$f$;

-- 4. edição da Liquida: carimbos sempre bloqueados e sem horário; a data dela é a data da vitrine (um lugar só)
create or replace function public._ed_tipo_antes() returns trigger language plpgsql set search_path = public as $f$
begin
  if new.tipo = 'liquida' then new.modo := 'fechado'; new.hora_abre := null; new.hora_fecha := null; end if;
  return new;
end $f$;
drop trigger if exists ed_tipo_antes on public.edicoes;
create trigger ed_tipo_antes before insert or update on public.edicoes for each row execute function public._ed_tipo_antes();

create or replace function public._ed_tipo_datas() returns trigger language plpgsql security definer set search_path = public as $f$
begin
  if new.tipo = 'liquida' and new.atual then
    update liquida set d1 = new.d1, d2 = new.d2 where cidade = new.cidade and (d1, d2) is distinct from (new.d1, new.d2);
  end if;
  return null;
end $f$;
drop trigger if exists ed_tipo_datas on public.edicoes;
create trigger ed_tipo_datas after insert or update on public.edicoes for each row execute function public._ed_tipo_datas();

create or replace function public._liquida_datas_edicao() returns trigger language plpgsql security definer set search_path = public as $f$
begin
  update edicoes set d1 = new.d1, d2 = new.d2 where cidade = new.cidade and atual and tipo = 'liquida' and (d1, d2) is distinct from (new.d1, new.d2);
  return null;
end $f$;
drop trigger if exists liquida_datas_edicao on public.liquida;
create trigger liquida_datas_edicao after update of d1, d2 on public.liquida for each row execute function public._liquida_datas_edicao();
revoke all on function public._ed_tipo_antes(), public._ed_tipo_datas(), public._liquida_datas_edicao() from public, anon, authenticated;

-- 5. nova edição já nasce com o tipo
drop function if exists public.adm_nova_edicao(text, date, date);
create or replace function public.adm_nova_edicao(p_nome text, p_d1 date, p_d2 date, p_tipo text default 'circuito') returns void
language plpgsql security definer set search_path = public as $f$
declare v edicoes%rowtype; t text := coalesce(p_tipo, 'circuito');
begin
  perform _so_adm();          -- a entidade organizadora cria as edições da sua cidade
  if t not in ('circuito', 'liquida') then raise exception 'Escolha o tipo da edição: Circuito ou Liquida.'; end if;
  if t = 'liquida' and not _modulo_ok(_cidade(), 'liquida') then raise exception 'Esta cidade ainda não tem a vitrine de ofertas (Liquida) contratada.'; end if;
  if length(trim(coalesce(p_nome, ''))) < 3 then raise exception 'Informe o nome da nova edição.'; end if;
  if p_d1 is null or p_d2 is null or p_d1 > p_d2 then raise exception 'Confira as datas: o primeiro dia vem antes do último.'; end if;
  select * into v from edicoes where atual and cidade = _cidade();   -- a nova edição herda as regras da anterior
  if v.id is not null then perform _exp_arquivar(v.id); end if;   -- as experiências ficam guardadas com a edição que encerra
  delete from leituras where edicao in (select id from edicoes where atual and cidade = _cidade());
  update edicoes set atual = false, encerrada_em = now() where atual and cidade = _cidade();
  insert into edicoes (nome, d1, d2, modo, atual, carimbos_por_cupom, visita_vale, limite_por_dia, tipo)
  values (trim(p_nome), p_d1, p_d2, 'fechado', true, coalesce(v.carimbos_por_cupom, 5), coalesce(v.visita_vale, true), coalesce(v.limite_por_dia, false), t);
end $f$;
revoke all on function public.adm_nova_edicao(text, date, date, text) from public, anon;
grant execute on function public.adm_nova_edicao(text, date, date, text) to authenticated;

-- 6. corrigir o tipo da edição atual (só enquanto ela não tem carimbos)
create or replace function public.adm_edicao_tipo(p_tipo text) returns void
language plpgsql security definer set search_path = public as $f$
declare v edicoes%rowtype; l liquida%rowtype;
begin
  perform _so_adm();
  if p_tipo is null or p_tipo not in ('circuito', 'liquida') then raise exception 'Escolha o tipo da edição: Circuito ou Liquida.'; end if;
  select * into v from edicoes where atual and cidade = _cidade();
  if v.id is null then raise exception 'Não há edição atual.'; end if;
  if v.tipo = p_tipo then return; end if;
  if exists (select 1 from carimbos where edicao = v.id) then raise exception 'Esta edição já tem carimbos, então o tipo não pode mais mudar.'; end if;
  if p_tipo = 'liquida' then
    if not _modulo_ok(_cidade(), 'liquida') then raise exception 'Esta cidade ainda não tem a vitrine de ofertas (Liquida) contratada.'; end if;
    select * into l from liquida where cidade = _cidade();
    update edicoes set tipo = 'liquida', d1 = coalesce(l.d1, d1), d2 = coalesce(l.d2, d2) where id = v.id;   -- a data que vale é a da vitrine
  else
    update edicoes set tipo = 'circuito' where id = v.id;
  end if;
end $f$;
revoke all on function public.adm_edicao_tipo(text) from public, anon;
grant execute on function public.adm_edicao_tipo(text) to authenticated;

commit;
select 'Pronto: as edições agora têm tipo (Circuito ou Liquida).' as resultado,
       (select string_agg(nome || ' = ' || tipo, ', ' order by id) from public.edicoes where atual) as edicoes_atuais;
