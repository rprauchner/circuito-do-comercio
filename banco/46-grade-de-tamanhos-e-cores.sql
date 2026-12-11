-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Vitrine: grade de tamanhos e cores da oferta
-- Rode no SQL Editor, uma vez, DEPOIS do 45-senhas.sql.
--
-- A loja informa os tamanhos e as cores disponíveis de cada oferta
-- (roupas e calçados, principalmente). O cliente vê a grade na oferta e
-- escolhe tamanho e cor ao reservar.
-- Mexe SÓ na vitrine: uma tabela nova e três funções novas. Nenhuma
-- função existente é alterada; nada do Natal é tocado.
-- =====================================================================

create table if not exists oferta_grade (
  oferta bigint primary key references ofertas(id) on delete cascade,
  tamanhos text[] not null default '{}',
  cores text[] not null default '{}');
alter table oferta_grade enable row level security;
revoke all on oferta_grade from anon, authenticated;

-- limpa a lista: tira espaços e repetidos, no máximo 30 itens de até 20 letras, só letras, números e . / - +
create or replace function public._grade_limpa(p text[], p_o_que text) returns text[] language plpgsql immutable as $$
declare v text; r text[] := '{}';
begin
  foreach v in array coalesce(p, '{}') loop
    v := trim(regexp_replace(coalesce(v, ''), '\s+', ' ', 'g'));
    if v = '' or lower(v) = any (select lower(x) from unnest(r) x) then continue; end if;
    if length(v) > 20 then raise exception 'Cada % pode ter até 20 letras: "%".', p_o_que, left(v, 30); end if;
    if v !~ '^[[:alnum:] ./+-]+$' then raise exception 'Use só letras e números em "%".', v; end if;
    r := r || v;
  end loop;
  if coalesce(array_length(r, 1), 0) > 30 then raise exception 'Informe no máximo 30 opções de %.', p_o_que; end if;
  return r;
end $$;

create or replace function public._grade_gravar(p_oferta bigint, p_tamanhos text[], p_cores text[]) returns void language plpgsql as $$
declare t text[] := public._grade_limpa(p_tamanhos, 'tamanho'); c text[] := public._grade_limpa(p_cores, 'cor');
begin
  if t = '{}' and c = '{}' then delete from public.oferta_grade where oferta = p_oferta; return; end if;
  insert into public.oferta_grade (oferta, tamanhos, cores) values (p_oferta, t, c)
  on conflict (oferta) do update set tamanhos = excluded.tamanhos, cores = excluded.cores;
end $$;

create or replace function public.loja_oferta_grade(p_token text, p_oferta bigint, p_tamanhos text[], p_cores text[]) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if not exists (select 1 from ofertas where id = p_oferta and loja = l.id) then raise exception 'Oferta não encontrada.'; end if;
  perform _grade_gravar(p_oferta, p_tamanhos, p_cores);
end $$;

create or replace function public.adm_oferta_grade(p_oferta bigint, p_tamanhos text[], p_cores text[]) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if not exists (select 1 from ofertas where id = p_oferta) then raise exception 'Oferta não encontrada.'; end if;
  perform _grade_gravar(p_oferta, p_tamanhos, p_cores);
end $$;

-- leitura pública: a grade das ofertas pedidas, no formato { "<id>": { tamanhos: [...], cores: [...] } }
create or replace function public.ofertas_grade(p_ids bigint[]) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(g.oferta::text, jsonb_build_object('tamanhos', g.tamanhos, 'cores', g.cores)), '{}'::jsonb)
  from oferta_grade g where g.oferta = any ((coalesce(p_ids, '{}'::bigint[]))[1:60])
$$;

revoke execute on function public._grade_limpa(text[], text), public._grade_gravar(bigint, text[], text[]),
  public.loja_oferta_grade(text, bigint, text[], text[]), public.adm_oferta_grade(bigint, text[], text[]), public.ofertas_grade(bigint[])
from public, anon, authenticated;
grant execute on function public.loja_oferta_grade(text, bigint, text[], text[]), public.ofertas_grade(bigint[]) to anon, authenticated;
grant execute on function public.adm_oferta_grade(bigint, text[], text[]) to authenticated;
