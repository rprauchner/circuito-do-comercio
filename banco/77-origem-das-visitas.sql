-- =====================================================================
-- 77 - ORIGEM DAS VISITAS (contagem por canal de divulgação)
-- Não depende do 74, 75 nem do 76.
-- O que faz:
--   - quem chega por um link de divulgação marcado (?via=ig, ?via=wa,
--     ?via=loja, ?via=qr, ?via=tela, ?via=fb) é contado uma vez;
--   - guarda só o TOTAL por dia, canal e página (vitrine ou passaporte).
--     Não guarda nome, telefone, aparelho, endereço de rede nem qualquer
--     dado do cliente;
--   - a organização da cidade vê os totais na aba Liquida.
-- Não muda nenhuma função nem tabela que já existe. Pode rodar mais de
-- uma vez.
-- =====================================================================
begin;

do $conf$
begin
  if to_regprocedure('public._cidade()') is null or to_regprocedure('public._so_adm()') is null or to_regprocedure('public._hoje_br()') is null then
    raise exception 'NADA FOI ALTERADO. Este banco não tem as funções básicas do Circuito.';
  end if;
end $conf$;

create table if not exists public.origens_visitas (
  cidade text not null references public.cidades(id) on delete cascade,
  dia date not null,
  origem text not null check (origem in ('ig', 'wa', 'loja', 'qr', 'tela', 'fb')),
  pagina text not null check (pagina in ('liquida', 'passaporte')),
  n int not null default 0,
  primary key (cidade, dia, origem, pagina)
);
alter table public.origens_visitas enable row level security;   -- sem política: só as funções abaixo leem e gravam
revoke all on table public.origens_visitas from anon, authenticated;

-- Chamada pelo site quando alguém chega por um link marcado. Canal ou página fora da lista: não faz nada.
create or replace function public.visita_origem(p_origem text, p_pagina text) returns void
language plpgsql security definer set search_path = public as $f$
begin
  if p_origem is null or p_pagina is null
     or p_origem not in ('ig', 'wa', 'loja', 'qr', 'tela', 'fb') or p_pagina not in ('liquida', 'passaporte') then
    return;
  end if;
  insert into origens_visitas (cidade, dia, origem, pagina, n) values (_cidade(), _hoje_br(), p_origem, p_pagina, 1)
  on conflict (cidade, dia, origem, pagina) do update set n = origens_visitas.n + 1;
end $f$;

-- A organização da cidade: totais por canal.
create or replace function public.adm_origens() returns jsonb
language plpgsql stable security definer set search_path = public as $f$
declare c text := _cidade(); h date := _hoje_br();
begin
  perform _so_adm();
  return jsonb_build_object(
    'desde', (select min(dia) from origens_visitas where cidade = c),
    'total', coalesce((select sum(n) from origens_visitas where cidade = c), 0),
    'canais', coalesce((select jsonb_agg(jsonb_build_object('origem', x.origem, 'total', x.total, 'hoje', x.hoje, 'semana', x.semana,
                          'liquida', x.liquida, 'passaporte', x.passaporte) order by x.total desc, x.origem)
                        from (select origem, sum(n)::int as total,
                                     coalesce(sum(n) filter (where dia = h), 0)::int as hoje,
                                     coalesce(sum(n) filter (where dia > h - 7), 0)::int as semana,
                                     coalesce(sum(n) filter (where pagina = 'liquida'), 0)::int as liquida,
                                     coalesce(sum(n) filter (where pagina = 'passaporte'), 0)::int as passaporte
                                from origens_visitas where cidade = c group by origem) x), '[]'::jsonb));
end $f$;

revoke all on function public.visita_origem(text, text) from public;
revoke all on function public.adm_origens() from public, anon;
grant execute on function public.visita_origem(text, text) to anon, authenticated;
grant execute on function public.adm_origens() to authenticated;

commit;

select 'Script 77 aplicado: contagem por canal de divulgação pronta.' as resultado;
