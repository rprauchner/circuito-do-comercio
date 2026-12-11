-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Proteção contra pedido de carimbo sem ir à loja
-- Rode no SQL Editor, uma vez, DEPOIS do 42-resultados.sql.
--
-- Um teste mostrou que, com o código do cartaz, alguém podia pedir carimbo
-- em todas as lojas em menos de um segundo, sem sair de casa, e ficar 20
-- minutos na tela de cada lojista esperando uma confirmação distraída.
-- Este script:
--   A) põe um freio no pedido: 60 segundos entre lojas diferentes e no
--      máximo 20 lojas por hora, por passaporte;
--   B) faz o pedido valer 5 minutos (eram 20): pedido velho some sozinho;
--   C) cria dois alertas para a organização: quem pede carimbo em muitas
--      lojas em pouco tempo e quem pede em várias lojas sem ser confirmado.
-- Quem está de fato na loja não percebe diferença. Nada muda na confirmação
-- pelo lojista, nos cupons nem no sorteio.
-- =====================================================================

-- registro dos pedidos (as "leituras" somem ao confirmar; este registro fica para o freio e para os alertas)
create table if not exists leitura_log (
  id bigint generated always as identity primary key,
  edicao bigint not null, cliente uuid not null references clientes(id) on delete cascade, loja uuid not null references lojas(id) on delete cascade,
  criado_em timestamptz not null default now());
create index if not exists leitura_log_cliente on leitura_log (cliente, criado_em);
alter table leitura_log enable row level security;
revoke all on leitura_log from anon, authenticated;

-- ---------- A) freio no pedido ----------
create or replace function public.pedir_carimbo(p_token text, p_codigo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype; l lojas%rowtype; n int; v_ult timestamptz; v_falta int;
begin
  if c.teste then raise exception 'Este passaporte é de teste: ele não carimba no Circuito.'; end if;
  select * into e from edicoes where atual;
  if not _aberta(e) then raise exception 'Os carimbos só são liberados nos dias do Circuito.'; end if;
  select * into l from lojas where codigo = upper(trim(coalesce(p_codigo, '')));
  if not found then raise exception 'QR Code ou código de loja não reconhecido.'; end if;
  if l.teste then raise exception 'Esta é uma loja de teste: ela não carimba o passaporte.'; end if;
  if l.situacao <> 'ativa' then raise exception 'Esta loja não está participando desta edição.'; end if;
  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id;
  if n >= 2 then raise exception 'Você já tem os dois carimbos desta loja.'; end if;

  perform pg_advisory_xact_lock(hashtext('pedir:' || c.id::text));      -- dois pedidos ao mesmo tempo entram em fila
  -- pedir de novo na MESMA loja (o cliente releu o QR) não conta para o freio
  select max(criado_em) into v_ult from leitura_log where cliente = c.id and edicao = e.id and loja <> l.id;
  if v_ult is not null and v_ult > now() - interval '60 seconds'
     and not exists (select 1 from leitura_log where cliente = c.id and edicao = e.id and loja = l.id and criado_em > now() - interval '5 minutes') then
    v_falta := greatest(1, ceil(extract(epoch from (v_ult + interval '60 seconds' - now())))::int);
    raise exception 'Aguarde % segundos para pedir carimbo em outra loja.', v_falta;
  end if;
  if (select count(distinct loja) from leitura_log where cliente = c.id and edicao = e.id and criado_em > now() - interval '1 hour' and loja <> l.id) >= 20 then
    raise exception 'Muitos pedidos de carimbo em pouco tempo. Tente de novo mais tarde.';
  end if;

  insert into leitura_log (edicao, cliente, loja) values (e.id, c.id, l.id);
  insert into leituras (edicao, cliente, loja) values (e.id, c.id, l.id)
  on conflict (edicao, cliente, loja) do update set criado_em = now();
  return jsonb_build_object('loja', l.nome);
end $$;
revoke execute on function public.pedir_carimbo(text, text) from public, anon, authenticated;
grant execute on function public.pedir_carimbo(text, text) to anon, authenticated;

-- ---------- B) o pedido vale 5 minutos ----------
-- Troca só o prazo dentro das funções que já existem (painel da loja e passaporte), sem reescrevê-las.
do $do$
declare f record; v text;
begin
  for f in select p.oid, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname in ('painel_loja', 'passaporte') and p.prosrc like '%interval ''20 minutes''%' loop
    v := replace(pg_get_functiondef(f.oid), 'interval ''20 minutes''', 'interval ''5 minutes''');
    execute v;
    raise notice 'Prazo do pedido ajustado para 5 minutos em %', f.proname;
  end loop;
end $do$;

-- ---------- C) alertas novos ----------
-- Função separada; adm_alertas passa a somar o resultado dela ao que já mostrava.
create or replace function public._alertas_pedidos(p_edicao bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select
    -- pediu carimbo em 5 ou mais lojas diferentes dentro de 10 minutos
    coalesce((select jsonb_agg(jsonb_build_object('nivel', 'alto', 'titulo', 'Pedidos de carimbo em muitas lojas em pouco tempo',
        'detalhe', c.nome || ' (' || c.whatsapp || '): ' || x.n || ' lojas em 10 minutos, por volta de ' || to_char(x.t at time zone 'America/Sao_Paulo', 'DD/MM HH24:MI') || '.') order by x.n desc)
      from (select a.cliente, max(a.criado_em) t, max(a.n) n from (
              select g.cliente, g.criado_em, (select count(distinct h.loja) from leitura_log h where h.cliente = g.cliente and h.edicao = p_edicao
                      and h.criado_em between g.criado_em - interval '10 minutes' and g.criado_em) n
              from leitura_log g where g.edicao = p_edicao) a where a.n >= 5 group by a.cliente) x
      join clientes c on c.id = x.cliente), '[]'::jsonb)
    ||
    -- pediu em 4 ou mais lojas que nunca confirmaram (sinal de pedido feito de longe)
    coalesce((select jsonb_agg(jsonb_build_object('nivel', 'medio', 'titulo', 'Pediu carimbo em várias lojas sem ser confirmado',
        'detalhe', c.nome || ' (' || c.whatsapp || '): ' || x.n || ' lojas pedidas e não confirmadas.') order by x.n desc)
      from (select g.cliente, count(distinct g.loja) n from leitura_log g
            where g.edicao = p_edicao and g.criado_em < now() - interval '5 minutes'
              and not exists (select 1 from carimbos k where k.edicao = p_edicao and k.cliente = g.cliente and k.loja = g.loja)
            group by g.cliente having count(distinct g.loja) >= 4) x
      join clientes c on c.id = x.cliente), '[]'::jsonb)
$$;
revoke execute on function public._alertas_pedidos(bigint) from public, anon, authenticated;

-- adm_alertas continua como está, só muda de nome para _adm_alertas_base; a nova adm_alertas soma os dois resultados.
-- (Não reescreve o texto da função antiga, então funciona qualquer que seja a versão instalada.)
do $do$
begin
  if to_regprocedure('public._adm_alertas_base()') is null then
    alter function public.adm_alertas() rename to _adm_alertas_base;
    raise notice 'adm_alertas antiga guardada como _adm_alertas_base.';
  else
    raise notice '_adm_alertas_base já existia: nada a renomear.';
  end if;
end $do$;

create or replace function public.adm_alertas() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  return _alertas_pedidos(v_ed) || _adm_alertas_base();
end $$;

revoke execute on function public._adm_alertas_base(), public.adm_alertas() from public, anon, authenticated;
grant execute on function public.adm_alertas() to authenticated;
