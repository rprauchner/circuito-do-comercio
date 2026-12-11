-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Horário de liberação e fechamento dos carimbos
-- Rode no SQL Editor, uma vez, DEPOIS do 32-recados.sql.
--
-- No modo "Automático nas datas", além dos dias, a organização pode dizer
-- a que horas os carimbos abrem e fecham em cada dia (horário de Brasília).
-- Sem horário preenchido, continua valendo o dia inteiro, como hoje.
-- Quem decide a hora é o servidor, não o relógio do celular ou do computador.
-- A loja tem 30 minutos depois do fechamento para confirmar os carimbos
-- de quem leu o QR Code antes de fechar.
-- =====================================================================

alter table edicoes add column if not exists hora_abre time;
alter table edicoes add column if not exists hora_fecha time;

-- pode pedir carimbo agora?
create or replace function public._aberta(e edicoes) returns boolean
language sql stable set search_path = public as $$
  select coalesce(e.modo = 'aberto' or (e.modo = 'auto'
    and (now() at time zone 'America/Sao_Paulo')::date between e.d1 and e.d2
    and (e.hora_abre is null or (now() at time zone 'America/Sao_Paulo')::time >= e.hora_abre)
    and (e.hora_fecha is null or (now() at time zone 'America/Sao_Paulo')::time < e.hora_fecha)), false)
$$;

-- a loja pode confirmar agora? (30 minutos de tolerância depois do fechamento)
create or replace function public._aberta_confirma(e edicoes) returns boolean
language sql stable set search_path = public as $$
  select coalesce(public._aberta(e) or (e.modo = 'auto' and e.hora_fecha is not null
    and (now() at time zone 'America/Sao_Paulo')::date between e.d1 and e.d2
    and (now() at time zone 'America/Sao_Paulo') >= (now() at time zone 'America/Sao_Paulo')::date + e.hora_fecha
    and (now() at time zone 'America/Sao_Paulo') <  (now() at time zone 'America/Sao_Paulo')::date + e.hora_fecha + interval '30 minutes'), false)
$$;

create or replace function public._ed_json(e edicoes) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object('id', e.id, 'nome', e.nome, 'd1', e.d1, 'd2', e.d2, 'modo', e.modo, 'aberta', public._aberta(e),
    'hora_abre', to_char(e.hora_abre, 'HH24:MI'), 'hora_fecha', to_char(e.hora_fecha, 'HH24:MI'))
$$;

drop function if exists public.adm_datas(date, date);
create or replace function public.adm_datas(p_d1 date, p_d2 date, p_abre time default null, p_fecha time default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if p_d1 is null or p_d2 is null or p_d1 > p_d2 then raise exception 'Confira as datas: o primeiro dia vem antes do último.'; end if;
  if (p_abre is null) <> (p_fecha is null) then raise exception 'Preencha os dois horários, ou deixe os dois em branco para valer o dia inteiro.'; end if;
  if p_abre is not null and p_abre >= p_fecha then raise exception 'O horário de abertura precisa ser antes do fechamento.'; end if;
  update edicoes set d1 = p_d1, d2 = p_d2, hora_abre = p_abre, hora_fecha = p_fecha where atual;
end $$;

create or replace function public.confirmar_leitura(p_token text, p_id bigint, p_tipo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype; r leituras%rowtype; v_vis boolean; v_com boolean; v_n int := 0;
begin
  if l.situacao <> 'ativa' then raise exception 'Sua loja não está ativa nesta edição.'; end if;
  select * into e from edicoes where atual;
  if not _aberta_confirma(e) then raise exception 'Carimbos bloqueados. A administração libera nos dias e horários do Circuito.'; end if;
  if p_tipo not in ('visita', 'compra') then raise exception 'Tipo de carimbo inválido.'; end if;
  perform pg_advisory_xact_lock(e.id);
  select * into r from leituras where id = p_id and loja = l.id and edicao = e.id;
  if not found then raise exception 'Leitura não encontrada. Ela pode ter sido cancelada.'; end if;
  v_vis := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'visita');
  v_com := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'compra');
  if p_tipo = 'visita' and v_vis then raise exception 'Este cliente já tem o carimbo de visita desta loja.'; end if;
  if p_tipo = 'compra' and v_com then raise exception 'A compra deste cliente já foi carimbada.'; end if;
  if not v_vis then
    insert into carimbos (edicao, cliente, loja, tipo) values (e.id, r.cliente, l.id, 'visita');
    perform _cupom(e.id, r.cliente); v_n := v_n + 1;
  end if;
  if p_tipo = 'compra' then
    insert into carimbos (edicao, cliente, loja, tipo) values (e.id, r.cliente, l.id, 'compra');
    perform _cupom(e.id, r.cliente); v_n := v_n + 1;
  end if;
  delete from leituras where id = r.id;
  return jsonb_build_object('carimbos', v_n, 'cliente', (select nome from clientes where id = r.cliente));
end $$;

revoke execute on function public._aberta_confirma(edicoes), public.adm_datas(date, date, time, time) from public, anon, authenticated;
grant execute on function public.adm_datas(date, date, time, time) to authenticated;
