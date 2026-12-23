-- =====================================================================
-- 79 - FREIOS AUTOMÁTICOS NA CONFIRMAÇÃO DE CARIMBOS
-- Rode DEPOIS do 78.
-- O que faz:
--   Em vez de avisar o organizador depois, o sistema freia na hora.
--   1. Carimbos em rajada: se a loja confirmou 6 clientes diferentes em
--      um minuto, o próximo espera alguns segundos.
--   2. Muitas compras em uma hora: com 20 compras da loja na última
--      hora, cada nova compra espera 30 segundos da anterior.
--   A loja vê o aviso de espera e confirma de novo; o pedido do cliente
--   continua na tela. Nada é bloqueado e nenhum carimbo é apagado.
--   Cada vez que um freio atua fica registrado (tabela freio_log), e só
--   a administração da plataforma consulta, pela função adm_freios().
-- Já existiam e continuam iguais: 60 segundos entre lojas para o
-- cliente, limite de pedidos por hora e pausa nas tentativas de senha.
-- Seguro: confere a função antes; se estiver diferente do esperado, não
-- altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'confirmar_leitura' and pg_get_function_identity_arguments(p.oid) = 'p_token text, p_id bigint, p_tipo text';
  if v is null then raise exception 'NADA FOI ALTERADO. A função confirmar_leitura não existe.'; end if;
  if v not in ('b0800018734d0a5337e2f512ed4a0782', '713e3f2b0aa6152a5a37f9191c0fe7a0') then
    raise exception 'NADA FOI ALTERADO. A função confirmar_leitura está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

create table if not exists public.freio_log (
  id bigint generated always as identity primary key,
  loja uuid not null references public.lojas(id) on delete cascade,
  tipo text not null,
  criado_em timestamptz not null default now()
);
create index if not exists freio_log_loja_em on public.freio_log (loja, criado_em);
alter table public.freio_log enable row level security;   -- sem política: só as funções leem e gravam
revoke all on table public.freio_log from anon, authenticated;

CREATE OR REPLACE FUNCTION public.confirmar_leitura(p_token text, p_id bigint, p_tipo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype; r leituras%rowtype; v_vis boolean; v_com boolean; v_n int := 0;
        v_q int; v_ini timestamptz; v_esp int; v_fr text;
begin
  if l.situacao <> 'ativa' then raise exception 'Sua loja não está ativa nesta edição.'; end if;
  select * into e from edicoes where atual and cidade = _cidade();
  if not _aberta_confirma(e) then raise exception 'Carimbos bloqueados. A administração libera nos dias e horários do Circuito.'; end if;
  if p_tipo not in ('visita', 'compra') then raise exception 'Tipo de carimbo inválido.'; end if;
  perform pg_advisory_xact_lock(e.id);
  select * into r from leituras where id = p_id and loja = l.id and edicao = e.id;
  if not found then raise exception 'Leitura não encontrada. Ela pode ter sido cancelada.'; end if;
  v_vis := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'visita' and periodo = _periodo(e));
  v_com := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'compra' and periodo = _periodo(e));
  if p_tipo = 'visita' and v_vis then raise exception 'Este cliente já tem o carimbo de visita desta loja.'; end if;
  if p_tipo = 'compra' and v_com then raise exception 'A compra deste cliente já foi carimbada.'; end if;
  -- freios automáticos: a loja espera alguns segundos; nada é bloqueado e ninguém precisa decidir
  select count(distinct k.cliente), min(k.criado_em) into v_q, v_ini from carimbos k
   where k.loja = l.id and k.edicao = e.id and k.criado_em > now() - interval '60 seconds' and k.cliente <> r.cliente;
  if v_q >= 6 then
    v_fr := 'rajada'; v_esp := greatest(1, ceil(extract(epoch from (v_ini + interval '60 seconds' - now())))::int);
  elsif p_tipo = 'compra' and (select count(*) from carimbos k where k.loja = l.id and k.edicao = e.id and k.tipo = 'compra' and k.criado_em > now() - interval '1 hour') >= 20 then
    select max(k.criado_em) into v_ini from carimbos k where k.loja = l.id and k.edicao = e.id and k.tipo = 'compra';
    if v_ini > now() - interval '30 seconds' then
      v_fr := 'compras_hora'; v_esp := greatest(1, ceil(extract(epoch from (v_ini + interval '30 seconds' - now())))::int);
    end if;
  end if;
  if v_fr is not null then
    insert into freio_log (loja, tipo) values (l.id, v_fr);
    return jsonb_build_object('espera', 'Muitos carimbos seguidos. O próximo libera em ' || v_esp || case when v_esp = 1 then ' segundo.' else ' segundos.' end, 'segundos', v_esp);
  end if;
  if not v_vis then
    insert into carimbos (edicao, cliente, loja, tipo, periodo) values (e.id, r.cliente, l.id, 'visita', _periodo(e));
    perform _cupom(e.id, r.cliente);
    if e.visita_vale then v_n := v_n + 1; end if;   -- visita que não vale carimbo fica só registrada
  end if;
  if p_tipo = 'compra' then
    insert into carimbos (edicao, cliente, loja, tipo, periodo) values (e.id, r.cliente, l.id, 'compra', _periodo(e));
    perform _cupom(e.id, r.cliente); v_n := v_n + 1;
  end if;
  delete from leituras where id = r.id;
  return jsonb_build_object('carimbos', v_n, 'cliente', (select nome from clientes where id = r.cliente));
end $function$;

-- quantas vezes cada freio atuou nos últimos 30 dias, por loja da cidade (só a plataforma)
create or replace function public.adm_freios()
 returns jsonb
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
begin
  perform _so_plataforma();
  return coalesce((select jsonb_agg(to_jsonb(x)) from (
    select l.nome as loja, f.tipo, count(*)::int as vezes, max(f.criado_em) as ultimo
      from freio_log f join lojas l on l.id = f.loja
     where l.cidade = _cidade() and f.criado_em > now() - interval '30 days'
     group by l.nome, f.tipo order by count(*) desc, l.nome limit 50) x), '[]'::jsonb);
end $function$;
revoke all on function public.adm_freios() from public, anon;
grant execute on function public.adm_freios() to authenticated;

commit;

select 'Pronto: os freios automáticos estão ligados na confirmação de carimbos.' as resultado;
