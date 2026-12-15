-- =====================================================================
-- 76 - SORTEIO ENTRE AS LOJAS
-- Rode DEPOIS do 75.
-- O que faz:
--   - a organização da cidade pode ligar um sorteio entre as lojas da
--     edição: concorre a loja que atender um mínimo de clientes diferentes
--     (cada cliente conta uma vez por loja, com visita ou compra);
--   - cada loja que atinge o mínimo tem UMA chance, e ganha no máximo um
--     prêmio por edição;
--   - a organização cadastra os prêmios das lojas e sorteia um a um; cada
--     sorteio guarda a lista de lojas que concorreram;
--   - a loja vê no painel dela quantos clientes já atendeu e quantos faltam.
-- Vem desligado: só vale quando a organização define o mínimo.
-- Não muda nenhuma função que já existe. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
begin
  if to_regprocedure('public._ed_resumo(bigint)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 74-comparativos.sql.';
  end if;
end $conf$;

alter table public.edicoes add column if not exists sorteio_lojas_min int;

create table if not exists public.sorteio_lojas (
  id bigserial primary key,
  edicao bigint not null references public.edicoes(id) on delete cascade,
  ordem int not null,
  premio text not null,
  loja uuid references public.lojas(id) on delete set null,
  loja_nome text,
  clientes int,
  minimo int,
  sorteado_em timestamptz,
  por uuid,
  por_email text,
  concorrentes jsonb
);
create index if not exists sorteio_lojas_edicao on public.sorteio_lojas (edicao, ordem);
alter table public.sorteio_lojas enable row level security;
drop trigger if exists historico on public.sorteio_lojas;
create trigger historico after insert or delete or update on public.sorteio_lojas for each row execute function _historico_linha();

-- Clientes diferentes atendidos por cada loja ativa da cidade na edição (uso interno).
create or replace function public._sl_lojas(p_ed bigint) returns table (loja uuid, nome text, clientes int)
language sql stable security definer set search_path = public as $f$
  select l.id, l.nome,
         (select count(distinct k.cliente)::int from carimbos k join clientes c on c.id = k.cliente
           where k.edicao = e.id and k.loja = l.id and not c.teste)
    from edicoes e join lojas l on l.cidade = e.cidade and l.situacao = 'ativa' and not l.teste
   where e.id = p_ed;
$f$;
revoke all on function public._sl_lojas(bigint) from public, anon, authenticated;

-- A tela da organização.
create or replace function public.adm_sorteio_lojas() returns jsonb
language plpgsql stable security definer set search_path = public as $f$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  select * into e from edicoes where atual and cidade = _cidade();
  if not found then return jsonb_build_object('edicao', null); end if;
  return jsonb_build_object(
    'edicao', jsonb_build_object('id', e.id, 'nome', e.nome, 'd1', e.d1, 'd2', e.d2, 'terminou', e.d2 < _hoje_br()),
    'minimo', e.sorteio_lojas_min,
    'travado', exists (select 1 from sorteio_lojas s where s.edicao = e.id and s.sorteado_em is not null),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'clientes', x.clientes,
                         'apta', e.sorteio_lojas_min is not null and x.clientes >= e.sorteio_lojas_min,
                         'ganhou', exists (select 1 from sorteio_lojas s where s.edicao = e.id and s.loja = x.loja)) order by x.clientes desc, x.nome)
                       from _sl_lojas(e.id) x), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'premio', s.premio, 'loja', s.loja_nome, 'clientes', s.clientes,
                         'minimo', s.minimo, 'sorteado_em', s.sorteado_em, 'por', s.por_email, 'concorrentes', s.concorrentes) order by s.ordem)
                         from sorteio_lojas s where s.edicao = e.id), '[]'::jsonb));
end $f$;

-- Liga, muda ou desliga o sorteio: o mínimo de clientes diferentes por loja (vazio = desligado).
create or replace function public.adm_sorteio_lojas_config(p_min int) returns void
language plpgsql security definer set search_path = public as $f$
declare e edicoes%rowtype; v int := nullif(p_min, 0);
begin
  perform _so_adm();
  select * into e from edicoes where atual and cidade = _cidade();
  if not found then raise exception 'Esta cidade ainda não tem edição.'; end if;
  if v is not null and (v < 1 or v > 500) then raise exception 'O mínimo de clientes fica entre 1 e 500.'; end if;
  if exists (select 1 from sorteio_lojas s where s.edicao = e.id and s.sorteado_em is not null) then
    raise exception 'Já houve sorteio entre as lojas nesta edição. O mínimo não muda mais.';
  end if;
  update edicoes set sorteio_lojas_min = v where id = e.id;
end $f$;

create or replace function public.adm_sorteio_lojas_premio(p_premio text) returns void
language plpgsql security definer set search_path = public as $f$
declare e edicoes%rowtype; v text := btrim(regexp_replace(coalesce(p_premio, ''), '\s+', ' ', 'g'));
begin
  perform _so_adm();
  select * into e from edicoes where atual and cidade = _cidade();
  if not found then raise exception 'Esta cidade ainda não tem edição.'; end if;
  if length(v) < 3 or length(v) > 120 then raise exception 'Descreva o prêmio com 3 a 120 letras.'; end if;
  if (select count(*) from sorteio_lojas where edicao = e.id) >= 20 then raise exception 'O sorteio entre as lojas aceita até 20 prêmios por edição.'; end if;
  insert into sorteio_lojas (edicao, ordem, premio)
  values (e.id, (select coalesce(max(ordem), 0) + 1 from sorteio_lojas where edicao = e.id), v);
end $f$;

create or replace function public.adm_sorteio_lojas_premio_del(p_id bigint) returns void
language plpgsql security definer set search_path = public as $f$
declare v_s sorteio_lojas%rowtype;
begin
  perform _so_adm();
  select s.* into v_s from sorteio_lojas s join edicoes e on e.id = s.edicao where s.id = p_id and e.cidade = _cidade();
  if not found then raise exception 'Prêmio não encontrado.'; end if;
  if v_s.sorteado_em is not null then raise exception 'Este prêmio já foi sorteado e não pode ser excluído.'; end if;
  delete from sorteio_lojas where id = v_s.id;
  update sorteio_lojas set ordem = ordem - 1 where edicao = v_s.edicao and ordem > v_s.ordem;
end $f$;

-- Sorteia um prêmio entre as lojas que atingiram o mínimo e ainda não ganharam nesta edição.
create or replace function public.adm_sorteio_lojas_sortear(p_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare e edicoes%rowtype; v_s sorteio_lojas%rowtype; v_loja uuid; v_nome text; v_cli int; v_lista jsonb;
begin
  perform _so_adm();
  select * into e from edicoes where atual and cidade = _cidade();
  if not found then raise exception 'Esta cidade ainda não tem edição.'; end if;
  perform pg_advisory_xact_lock(e.id);
  select * into v_s from sorteio_lojas where id = p_id and edicao = e.id;
  if not found then raise exception 'Prêmio não encontrado.'; end if;
  if v_s.sorteado_em is not null then raise exception 'Este prêmio já foi sorteado.'; end if;
  if e.sorteio_lojas_min is null then raise exception 'Defina antes o mínimo de clientes para a loja concorrer.'; end if;

  with concorre as materialized (
    select x.loja, x.nome, x.clientes from _sl_lojas(e.id) x
     where x.clientes >= e.sorteio_lojas_min
       and x.loja not in (select s.loja from sorteio_lojas s where s.edicao = e.id and s.loja is not null)
  ), escolhida as (select loja from concorre order by gen_random_uuid() limit 1)
  select coalesce(jsonb_agg(jsonb_build_object('nome', k.nome, 'clientes', k.clientes) order by k.nome), '[]'::jsonb), (select loja from escolhida)
    into v_lista, v_loja from concorre k;
  if v_loja is null then raise exception 'Nenhuma loja atingiu o mínimo de % clientes (ou todas as que atingiram já ganharam).', e.sorteio_lojas_min; end if;

  select x.nome, x.clientes into v_nome, v_cli from _sl_lojas(e.id) x where x.loja = v_loja;
  update sorteio_lojas set loja = v_loja, loja_nome = v_nome, clientes = v_cli, minimo = e.sorteio_lojas_min, sorteado_em = clock_timestamp(),
         por = auth.uid(), por_email = (select email from auth.users where id = auth.uid()), concorrentes = v_lista
   where id = v_s.id;
  return jsonb_build_object('loja', v_nome, 'premio', v_s.premio, 'ordem', v_s.ordem, 'concorreram', jsonb_array_length(v_lista));
end $f$;

-- O que a loja vê no painel dela.
create or replace function public.loja_sorteio_lojas(p_token text) returns jsonb
language plpgsql stable security definer set search_path = public as $f$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype; v_cli int;
begin
  select * into e from edicoes where atual and cidade = l.cidade;
  if not found or e.sorteio_lojas_min is null then return jsonb_build_object('ativo', false); end if;
  select count(distinct k.cliente)::int into v_cli from carimbos k join clientes c on c.id = k.cliente
   where k.edicao = e.id and k.loja = l.id and not c.teste;
  return jsonb_build_object('ativo', true, 'edicao', e.nome, 'minimo', e.sorteio_lojas_min, 'clientes', v_cli,
    'falta', greatest(e.sorteio_lojas_min - v_cli, 0),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem, 'premio', s.premio, 'sorteado', s.sorteado_em is not null,
                           'loja', s.loja_nome, 'meu', s.loja = l.id) order by s.ordem) from sorteio_lojas s where s.edicao = e.id), '[]'::jsonb));
end $f$;

revoke all on function public.adm_sorteio_lojas() from public, anon;
revoke all on function public.adm_sorteio_lojas_config(int) from public, anon;
revoke all on function public.adm_sorteio_lojas_premio(text) from public, anon;
revoke all on function public.adm_sorteio_lojas_premio_del(bigint) from public, anon;
revoke all on function public.adm_sorteio_lojas_sortear(bigint) from public, anon;
grant execute on function public.adm_sorteio_lojas() to authenticated;
grant execute on function public.adm_sorteio_lojas_config(int) to authenticated;
grant execute on function public.adm_sorteio_lojas_premio(text) to authenticated;
grant execute on function public.adm_sorteio_lojas_premio_del(bigint) to authenticated;
grant execute on function public.adm_sorteio_lojas_sortear(bigint) to authenticated;
grant execute on function public.loja_sorteio_lojas(text) to anon, authenticated;

commit;

select 'Pronto: sorteio entre as lojas (desligado até a organização definir o mínimo).' as resultado;
