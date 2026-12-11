-- =====================================================================
-- CIRCUITO DO COMÉRCIO · experiência da loja em espanhol
-- Rode no SQL Editor DEPOIS do 22-remover-sorteio-lojas.sql (uma única vez).
-- A loja pode escrever a experiência também em espanhol (opcional),
-- para os clientes que usam o site em espanhol.
-- =====================================================================
alter table public.lojas add column if not exists experiencia_es text;

drop function if exists public.loja_dados_salvar(text, text, text, text, double precision, double precision, text);
create or replace function public.loja_dados_salvar(p_token text, p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision,
  p_experiencia text, p_experiencia_es text default null) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_exp text := nullif(trim(coalesce(p_experiencia, '')), ''); v_es text := nullif(trim(coalesce(p_experiencia_es, '')), '');
begin
  if length(trim(coalesce(p_endereco, ''))) < 5 then raise exception 'Informe o endereço da loja.'; end if;
  if length(trim(coalesce(p_horario, ''))) < 3 then raise exception 'Informe o horário de funcionamento.'; end if;
  if length(regexp_replace(coalesce(p_contato, ''), '[^0-9]', '', 'g')) < 8 then raise exception 'Informe um telefone de contato da loja.'; end if;
  if not _pos_ok(p_lat, p_lng) then raise exception 'Posição no mapa inválida.'; end if;
  if length(v_exp) > 300 or length(v_es) > 300 then raise exception 'Descreva a experiência em até 300 caracteres.'; end if;
  update lojas set endereco = trim(p_endereco), horario = trim(p_horario), contato = trim(p_contato), lat = p_lat, lng = p_lng,
    experiencia = v_exp, experiencia_es = case when p_experiencia_es is null then experiencia_es else v_es end
  where id = l.id;
end $$;

-- a loja lê o próprio texto em espanhol para editar
create or replace function public.loja_experiencia_es(p_token text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object('texto', l.experiencia_es);
end $$;

create or replace function public.lojas_publicas() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
           'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'experiencia_es', l.experiencia_es,
           'lat', l.lat, 'lng', l.lng) order by l.nome), '[]'::jsonb)
  from lojas l where l.situacao = 'ativa'
$$;

revoke execute on function public.loja_dados_salvar(text, text, text, text, double precision, double precision, text, text), public.loja_experiencia_es(text) from public, anon, authenticated;
grant execute on function public.loja_dados_salvar(text, text, text, text, double precision, double precision, text, text), public.loja_experiencia_es(text) to anon, authenticated;
grant execute on function public.lojas_publicas() to anon, authenticated;
