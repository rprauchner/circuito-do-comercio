-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Ata do sorteio (registro para conferência)
-- Rode no SQL Editor, uma vez, DEPOIS do 38-busca-da-vitrine.sql.
--
-- O sorteio continua igual para quem usa: mesmo botão, mesma regra
-- (todo cupom tem a mesma chance; cliente de teste e quem já ganhou
-- nesta edição ficam de fora). A diferença é que cada sorteio passa a
-- gravar uma ata com:
--   - a lista completa dos cupons que concorreram (número e nome);
--   - a impressão digital (SHA-256) dessa lista;
--   - quem sorteou, quando, e o cupom ganhador;
--   - os itens do prêmio naquele momento;
--   - um elo com a ata anterior, para que apagar ou mexer em uma ata
--     apareça na conferência das seguintes.
-- A lista e o ganhador saem da mesma consulta, então o cupom sorteado
-- está sempre dentro da lista gravada.
-- Nenhuma tela ou função do site altera ou apaga uma ata.
-- =====================================================================

create table if not exists sorteio_atas (
  id bigint generated always as identity primary key,
  edicao bigint not null,
  edicao_nome text not null,
  sorteio bigint not null,
  ordem int not null,
  em timestamptz not null default now(),
  por uuid,
  por_email text,
  por_papel text,
  cupons_total int not null,          -- todos os cupons da edição
  fora_ja_ganhou int not null,        -- cupons de quem já tinha ganhado outro prêmio
  fora_teste int not null,            -- cupons de clientes de teste
  participantes int not null,         -- cupons que concorreram
  lista jsonb not null,               -- [{numero, nome}], em ordem de número
  digital_lista text not null,        -- SHA-256 do texto "numero;nome" de cada cupom, um por linha, em ordem de número
  cupom_numero int not null,
  ganhador text not null,
  premios jsonb not null,             -- itens do prêmio na hora do sorteio
  digital_anterior text,              -- digital_ata da ata anterior
  digital_ata text not null);         -- SHA-256 de: anterior|edição|ordem|data e hora|digital_lista|cupom
create index if not exists sorteio_atas_sorteio on sorteio_atas (sorteio);
alter table sorteio_atas enable row level security;
revoke all on sorteio_atas from anon, authenticated;

create or replace function public.sortear(p_sorteio bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype; s sorteios%rowtype; v_c bigint; v_lista jsonb; v_txt text; v_n int;
        v_tot int; v_ja int; v_teste int; v_dig text; v_ant text; v_num int; v_nome text; v_em timestamptz := clock_timestamp();
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  perform pg_advisory_xact_lock(e.id);
  select * into s from sorteios where id = p_sorteio and edicao = e.id;
  if not found then raise exception 'Prêmio não encontrado.'; end if;
  if s.cupom is not null then raise exception 'Este prêmio já foi sorteado.'; end if;
  if not exists (select 1 from premios where sorteio = s.id) then raise exception 'Este prêmio ainda não tem vale-compras.'; end if;

  -- lista de quem concorre e escolha do ganhador na MESMA consulta (mesma fotografia dos dados)
  with concorre as materialized (
    select q.id, q.numero, c.nome
    from cupons q join clientes c on c.id = q.cliente
    where q.edicao = e.id
      and not c.teste
      and q.cliente not in (select q2.cliente from sorteios s2 join cupons q2 on q2.id = s2.cupom where s2.edicao = e.id)
  ), escolhido as (
    select id from concorre order by gen_random_uuid() limit 1
  )
  select coalesce(jsonb_agg(jsonb_build_object('numero', k.numero, 'nome', k.nome) order by k.numero), '[]'::jsonb),
         string_agg(k.numero || ';' || k.nome, E'\n' order by k.numero), count(*), (select id from escolhido)
    into v_lista, v_txt, v_n, v_c
  from concorre k;
  if v_c is null then raise exception 'Não há cupons disponíveis para sortear.'; end if;

  select q.numero, c.nome into v_num, v_nome from cupons q join clientes c on c.id = q.cliente where q.id = v_c;
  select count(*) into v_tot from cupons where edicao = e.id;
  select count(*) into v_teste from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id and c.teste;
  v_ja := v_tot - v_teste - v_n;
  v_dig := encode(sha256(convert_to(v_txt, 'UTF8')), 'hex');
  select digital_ata into v_ant from sorteio_atas order by id desc limit 1;

  update sorteios set cupom = v_c, sorteado_em = v_em where id = s.id;
  insert into sorteio_atas (edicao, edicao_nome, sorteio, ordem, em, por, por_email, por_papel, cupons_total, fora_ja_ganhou, fora_teste, participantes,
                            lista, digital_lista, cupom_numero, ganhador, premios, digital_anterior, digital_ata)
  values (e.id, e.nome, s.id, s.ordem, v_em, auth.uid(), (select email from auth.users where id = auth.uid()), _papel(), v_tot, v_ja, v_teste, v_n,
          v_lista, v_dig, v_num, v_nome,
          (select coalesce(jsonb_agg(jsonb_build_object('nome', p.nome, 'valor', p.valor, 'loja', coalesce(l.nome, p.oferecido_por)) order by p.valor desc nulls last, p.id), '[]'::jsonb)
             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
          v_ant,
          encode(sha256(convert_to(coalesce(v_ant, '') || '|' || e.id || '|' || s.ordem || '|' || to_char(v_em at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' || v_dig || '|' || v_num, 'UTF8')), 'hex'));
  return jsonb_build_object('numero', v_num, 'nome', v_nome, 'ordem', s.ordem);
end $$;

-- a ata de um prêmio (só o administrador; a entidade continua vendo apenas prêmios, total de cupons e ganhador)
create or replace function public.adm_sorteio_ata(p_sorteio bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a sorteio_atas%rowtype;
begin
  perform _so_adm();
  select * into a from sorteio_atas where sorteio = p_sorteio order by id desc limit 1;
  if not found then return null; end if;
  return to_jsonb(a) - 'por' || jsonb_build_object(
    'em_utc', to_char(a.em at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
    'atas_do_premio', (select count(*) from sorteio_atas where sorteio = p_sorteio),
    'vigente', exists (select 1 from sorteios s join cupons q on q.id = s.cupom where s.id = a.sorteio and q.numero = a.cupom_numero));
end $$;

revoke execute on function public.adm_sorteio_ata(bigint) from public, anon, authenticated;
grant execute on function public.adm_sorteio_ata(bigint) to authenticated;
