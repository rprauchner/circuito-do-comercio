-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Vitrine: botão "Vendi" e movimento da vitrine
-- Rode no SQL Editor DEPOIS do 48-rodizio-entre-lojas.sql.
--
-- O que muda:
--   1. a loja registra, em cada oferta, quantas unidades vendeu (botão
--      "Vendi"). O valor é unidades x preço da oferta naquele momento;
--   2. se a oferta tem quantidade informada, ela baixa a cada venda.
--      Ao chegar a zero, a oferta fica "Esgotada" e sai da vitrine até
--      a loja informar a nova quantidade;
--   3. o painel do adm soma o que a vitrine movimentou: vendas
--      informadas pelas lojas + reservas retiradas.
--
-- Mexe SÓ na vitrine. Nada do Circuito de Natal é tocado.
--   - novo: tabela oferta_vendas e as funções loja_vendi,
--     loja_venda_desfazer, loja_vendas, adm_vendas e adm_vendas_zerar;
--   - alterado: só a função _liq_vigente, que ganha uma condição
--     (quantidade zero = fora da vitrine). Oferta sem quantidade
--     informada continua igual.
--
-- Pode rodar mais de uma vez. Precisa dos scripts 40 (reservas) e
-- 47 (equipe da loja) já rodados. Se faltar algo, nada é alterado.
-- Enquanto o site novo não for publicado, nada muda para ninguém.
-- =====================================================================

do $$
declare v_src text;
begin
  if to_regclass('public.reservas') is null or to_regclass('public.funcionarios') is null
     or to_regprocedure('public._func(text)') is null or to_regprocedure('public._loj(text)') is null
     or to_regprocedure('public._liq_pode_loja(public.lojas)') is null or to_regprocedure('public._so_adm()') is null
     or to_regprocedure('public._hoje_br()') is null or to_regprocedure('public._liq_vigente(public.ofertas)') is null then
    raise exception 'Rode antes os scripts 40-reservas.sql e 47-equipe-da-loja.sql. Nada foi alterado.';
  end if;
  -- a única função existente que este script troca: confere se ela está como o esperado antes de mexer
  select prosrc into v_src from pg_proc where oid = to_regprocedure('public._liq_vigente(public.ofertas)');
  if v_src !~ 'o\.situacao\s*=\s*''aprovada''\s+and\s+\(o\.valida_ate is null or o\.valida_ate >= _hoje_br\(\)\)' then
    raise exception 'A função _liq_vigente está diferente do esperado. Nada foi alterado: avise antes de continuar.';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 1. Registro das vendas informadas pela loja
--    Guarda o nome e o preço da oferta no momento: a soma não muda se a
--    oferta for editada ou removida depois.
-- ---------------------------------------------------------------------
create table if not exists public.oferta_vendas (
  id bigint generated always as identity primary key,
  oferta bigint references public.ofertas(id) on delete set null,
  loja uuid not null references public.lojas(id) on delete cascade,
  produto text not null,
  preco numeric(10,2) not null check (preco >= 0),                        -- preço unitário da oferta na hora do registro
  quantidade integer not null check (quantidade between 1 and 999),
  baixou integer not null default 0,                                      -- unidades que saíram da quantidade da oferta (para desfazer)
  funcionario bigint references public.funcionarios(id) on delete set null,   -- quem registrou (nulo = acesso principal da loja)
  criado_em timestamptz not null default now());
create index if not exists oferta_vendas_loja on public.oferta_vendas (loja, criado_em desc);
create index if not exists oferta_vendas_oferta on public.oferta_vendas (oferta);
alter table public.oferta_vendas enable row level security;
revoke all on public.oferta_vendas from anon, authenticated;

-- ---------------------------------------------------------------------
-- 2. Oferta vigente: aprovada, dentro da validade e com estoque.
--    Só entra a última condição. Oferta sem quantidade informada
--    ("enquanto durar") continua vigente como antes.
-- ---------------------------------------------------------------------
create or replace function public._liq_vigente(o public.ofertas) returns boolean
language sql stable as $$ select o.situacao = 'aprovada' and (o.valida_ate is null or o.valida_ate >= _hoje_br()) and (o.quantidade is null or o.quantidade > 0) $$;

-- ---------------------------------------------------------------------
-- 3. A loja registra uma venda
-- ---------------------------------------------------------------------
create or replace function public.loja_vendi(p_token text, p_oferta bigint, p_quantidade integer default 1) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_f bigint := _func(p_token); o ofertas%rowtype;
        v_q int := coalesce(p_quantidade, 1); v_baixou int := 0; v_resta int; v_id bigint;
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  if not _liq_pode_loja(l) then raise exception 'A vitrine ainda não está liberada para a sua loja.'; end if;
  if v_q < 1 or v_q > 999 then raise exception 'Informe de 1 a 999 unidades.'; end if;
  select * into o from ofertas where id = p_oferta and loja = l.id for update;
  if not found then raise exception 'Oferta não encontrada.'; end if;
  if o.situacao <> 'aprovada' then raise exception 'Só dá para registrar venda de oferta que está na vitrine.'; end if;
  if o.preco is null then raise exception 'Esta oferta não tem preço informado: não dá para somar a venda.'; end if;
  if o.quantidade is not null then
    if o.quantidade < 1 then raise exception 'Esta oferta está esgotada. Informe a nova quantidade na oferta antes de registrar outra venda.'; end if;
    if v_q > o.quantidade then
      raise exception 'A oferta tem só % na quantidade informada. Corrija a quantidade da oferta se chegou mais.', o.quantidade || case when o.quantidade = 1 then ' unidade' else ' unidades' end;
    end if;
    v_resta := o.quantidade - v_q; v_baixou := v_q;
    update ofertas set quantidade = v_resta where id = o.id;
  end if;
  insert into oferta_vendas (oferta, loja, produto, preco, quantidade, baixou, funcionario)
  values (o.id, l.id, o.produto, o.preco, v_q, v_baixou, v_f) returning id into v_id;
  return jsonb_build_object('id', v_id, 'quantidade', v_q, 'valor', o.preco * v_q, 'resta', v_resta, 'esgotou', coalesce(v_resta = 0, false));
end $$;

-- A loja desfaz um registro feito por engano (até 7 dias). Devolve as unidades à oferta, se ela ainda existir e tiver quantidade.
create or replace function public.loja_venda_desfazer(p_token text, p_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v oferta_vendas%rowtype; v_q int;
begin
  select * into v from oferta_vendas where id = p_id and loja = l.id for update;
  if not found then raise exception 'Registro de venda não encontrado.'; end if;
  if v.criado_em < now() - interval '7 days' then raise exception 'Só dá para desfazer registro dos últimos 7 dias.'; end if;
  if v.baixou > 0 and v.oferta is not null then
    update ofertas set quantidade = quantidade + v.baixou where id = v.oferta and loja = l.id and quantidade is not null returning quantidade into v_q;
  end if;
  delete from oferta_vendas where id = v.id;
  return jsonb_build_object('quantidade', v_q);                           -- nova quantidade da oferta, quando as unidades foram devolvidas
end $$;

-- O que a loja já registrou: total, soma por oferta e os registros dos últimos 7 dias (para desfazer).
create or replace function public.loja_vendas(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if not _liq_pode_loja(l) then return jsonb_build_object('liberada', false); end if;
  return jsonb_build_object(
    'liberada', true,
    'total', (select jsonb_build_object('registros', count(*), 'unidades', coalesce(sum(quantidade), 0), 'valor', coalesce(sum(preco * quantidade), 0))
              from oferta_vendas where loja = l.id),
    'ofertas', coalesce((select jsonb_object_agg(x.oferta::text, jsonb_build_object('unidades', x.u, 'valor', x.v))
                 from (select oferta, sum(quantidade) u, sum(preco * quantidade) v from oferta_vendas where loja = l.id and oferta is not null group by oferta) x), '{}'::jsonb),
    'recentes', coalesce((select jsonb_agg(jsonb_build_object('id', v.id, 'oferta', v.oferta, 'produto', v.produto, 'quantidade', v.quantidade,
                   'valor', v.preco * v.quantidade, 'em', v.criado_em, 'por', (select f.apelido from funcionarios f where f.id = v.funcionario)) order by v.criado_em desc, v.id desc)
                 from (select * from oferta_vendas where loja = l.id and criado_em > now() - interval '7 days' order by criado_em desc, id desc limit 40) v), '[]'::jsonb));
end $$;

-- ---------------------------------------------------------------------
-- 4. Painel do adm: quanto a vitrine movimentou
--    vendas informadas pelas lojas (botão "Vendi") + reservas retiradas
-- ---------------------------------------------------------------------
create or replace function public.adm_vendas() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return jsonb_build_object(
    'registros', (select count(*) from oferta_vendas),
    'unidades', (select coalesce(sum(quantidade), 0) from oferta_vendas),
    'valor', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas),
    'hoje', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas where (criado_em at time zone 'America/Sao_Paulo')::date = _hoje_br()),
    'semana', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas where criado_em > now() - interval '7 days'),
    'reservas', (select coalesce(sum(preco * quantidade), 0) from reservas where situacao = 'retirada'),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('nome', t.nome, 'registros', t.registros, 'unidades', t.unidades, 'valor', t.valor,
                   'reservas', t.reservas, 'total', t.valor + t.reservas) order by t.valor + t.reservas desc, t.nome)
        from (select l.nome,
                (select count(*) from oferta_vendas v where v.loja = l.id) registros,
                (select coalesce(sum(v.quantidade), 0) from oferta_vendas v where v.loja = l.id) unidades,
                (select coalesce(sum(v.preco * v.quantidade), 0) from oferta_vendas v where v.loja = l.id) valor,
                (select coalesce(sum(r.preco * r.quantidade), 0) from reservas r where r.loja = l.id and r.situacao = 'retirada') reservas
              from lojas l
              where exists (select 1 from oferta_vendas v where v.loja = l.id)
                 or exists (select 1 from reservas r where r.loja = l.id and r.situacao = 'retirada')) t), '[]'::jsonb),
    'recentes', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'produto', v.produto, 'quantidade', v.quantidade, 'valor', v.preco * v.quantidade, 'em', v.criado_em)
                   order by v.criado_em desc, v.id desc)
        from (select * from oferta_vendas order by criado_em desc, id desc limit 15) v join lojas l on l.id = v.loja), '[]'::jsonb));
end $$;

-- Apaga os registros de venda (para limpar os testes antes de abrir a vitrine). Não mexe em ofertas nem em reservas.
create or replace function public.adm_vendas_zerar() returns integer
language plpgsql security definer set search_path = public as $$
declare v_n int;
begin
  perform _so_adm();
  with d as (delete from oferta_vendas returning 1) select count(*) into v_n from d;
  return v_n;
end $$;

revoke execute on function
  public.loja_vendi(text, bigint, integer), public.loja_venda_desfazer(text, bigint), public.loja_vendas(text),
  public.adm_vendas(), public.adm_vendas_zerar()
from public, anon, authenticated;
grant execute on function public.loja_vendi(text, bigint, integer), public.loja_venda_desfazer(text, bigint), public.loja_vendas(text) to anon, authenticated;
grant execute on function public.adm_vendas(), public.adm_vendas_zerar() to authenticated;
