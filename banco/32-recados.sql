-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Recados: canal entre a organização e as lojas
-- Rode no SQL Editor, uma vez, DEPOIS do 31-liquida-seguranca.sql.
--
-- - Recado: a organização escreve para todas as lojas ou para uma só.
--   Aparece no painel da loja, que confirma com "Li". A organização vê
--   quantas leram e quais faltam.
-- - Conversa: a loja escreve para a organização e recebe a resposta no
--   próprio painel. Uma conversa por loja.
-- Nada é enviado por WhatsApp ou e-mail. Não mexe em mais nada.
-- =====================================================================

create table if not exists recados (
  id bigint generated always as identity primary key,
  criado_em timestamptz not null default now(),
  autor uuid,
  loja uuid references lojas(id) on delete cascade,      -- vazio = todas as lojas
  titulo text not null,
  texto text not null,
  importante boolean not null default false,
  arquivado_em timestamptz);
create table if not exists recado_leituras (
  recado bigint not null references recados(id) on delete cascade,
  loja uuid not null references lojas(id) on delete cascade,
  lido_em timestamptz not null default now(),
  primary key (recado, loja));
create table if not exists loja_mensagens (
  id bigint generated always as identity primary key,
  loja uuid not null references lojas(id) on delete cascade,
  criado_em timestamptz not null default now(),
  de text not null check (de in ('loja', 'adm')),
  autor uuid,
  texto text not null,
  lida_em timestamptz);
create index if not exists loja_mensagens_loja on loja_mensagens (loja, id);
alter table recados enable row level security;
alter table recado_leituras enable row level security;
alter table loja_mensagens enable row level security;
revoke all on recados, recado_leituras, loja_mensagens from anon, authenticated;

-- ---------- organização ----------
create or replace function public.adm_recado_enviar(p_titulo text, p_texto text, p_loja uuid default null, p_importante boolean default false) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_id bigint; v_t text := trim(coalesce(p_titulo, '')); v_x text := trim(coalesce(p_texto, ''));
begin
  perform _so_adm();
  if length(v_t) < 3 or length(v_t) > 80 then raise exception 'O título precisa ter de 3 a 80 letras.'; end if;
  if length(v_x) < 3 or length(v_x) > 1000 then raise exception 'O recado precisa ter de 3 a 1000 letras.'; end if;
  if p_loja is not null and not exists (select 1 from lojas where id = p_loja) then raise exception 'Loja não encontrada.'; end if;
  insert into recados (autor, loja, titulo, texto, importante) values (auth.uid(), p_loja, v_t, v_x, coalesce(p_importante, false)) returning id into v_id;
  return v_id;
end $$;

create or replace function public.adm_recado_arquivar(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update recados set arquivado_em = now() where id = p_id and arquivado_em is null;
end $$;

create or replace function public.adm_recados() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return jsonb_build_object(
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome) order by l.nome) from lojas l where l.situacao <> 'desativada' and not l.teste), '[]'::jsonb),
    'recados', coalesce((select jsonb_agg(x order by x_id desc) from (
        select r.id x_id, jsonb_build_object('id', r.id, 'em', r.criado_em, 'titulo', r.titulo, 'texto', r.texto, 'importante', r.importante,
                 'loja', (select nome from lojas where id = r.loja),
                 'alvo', (select count(*) from lojas l where l.situacao = 'ativa' and not l.teste and (r.loja is null or l.id = r.loja)),
                 'lidos', (select count(*) from recado_leituras k join lojas l on l.id = k.loja where k.recado = r.id and l.situacao = 'ativa' and not l.teste),
                 'faltam', coalesce((select jsonb_agg(l.nome order by l.nome) from lojas l where l.situacao = 'ativa' and not l.teste and (r.loja is null or l.id = r.loja)
                                      and not exists (select 1 from recado_leituras k where k.recado = r.id and k.loja = l.id)), '[]'::jsonb)) x
        from recados r where r.arquivado_em is null order by r.id desc limit 30) t), '[]'::jsonb),
    'conversas', coalesce((select jsonb_agg(jsonb_build_object('loja', l.id, 'nome', l.nome, 'ultima', u.texto, 'ultima_em', u.criado_em, 'de', u.de,
                 'nao_lidas', (select count(*) from loja_mensagens m where m.loja = l.id and m.de = 'loja' and m.lida_em is null)) order by u.criado_em desc)
        from lojas l join lateral (select * from loja_mensagens m where m.loja = l.id order by m.id desc limit 1) u on true), '[]'::jsonb),
    'novas', (select count(*) from loja_mensagens where de = 'loja' and lida_em is null));
end $$;

create or replace function public.adm_recados_novas() returns int
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return (select count(*) from loja_mensagens where de = 'loja' and lida_em is null);
end $$;

create or replace function public._conversa_json(p_loja uuid) returns jsonb language sql stable as $$
  select coalesce(jsonb_agg(jsonb_build_object('de', m.de, 'texto', m.texto, 'em', m.criado_em) order by m.id), '[]'::jsonb)
  from (select * from loja_mensagens where loja = p_loja order by id desc limit 100) m
$$;

create or replace function public.adm_conversa(p_loja uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update loja_mensagens set lida_em = now() where loja = p_loja and de = 'loja' and lida_em is null;
  return _conversa_json(p_loja);
end $$;

create or replace function public.adm_responder(p_loja uuid, p_texto text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_x text := trim(coalesce(p_texto, ''));
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja) then raise exception 'Loja não encontrada.'; end if;
  if length(v_x) < 2 or length(v_x) > 1000 then raise exception 'A mensagem precisa ter de 2 a 1000 letras.'; end if;
  insert into loja_mensagens (loja, de, autor, texto) values (p_loja, 'adm', auth.uid(), v_x);
  return _conversa_json(p_loja);
end $$;

-- ---------- loja ----------
create or replace function public.loja_recados(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object(
    'recados', coalesce((select jsonb_agg(x order by x_id desc) from (
        select r.id x_id, jsonb_build_object('id', r.id, 'em', r.criado_em, 'titulo', r.titulo, 'texto', r.texto, 'importante', r.importante,
                 'so_voce', r.loja is not null, 'lido', exists (select 1 from recado_leituras k where k.recado = r.id and k.loja = l.id)) x
        from recados r where r.arquivado_em is null and (r.loja is null or r.loja = l.id) order by r.id desc limit 20) t), '[]'::jsonb),
    'respostas_novas', (select count(*) from loja_mensagens where loja = l.id and de = 'adm' and lida_em is null),
    'tem_conversa', exists (select 1 from loja_mensagens where loja = l.id));
end $$;

create or replace function public.loja_recado_lido(p_token text, p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if not exists (select 1 from recados r where r.id = p_id and (r.loja is null or r.loja = l.id)) then raise exception 'Recado não encontrado.'; end if;
  insert into recado_leituras (recado, loja) values (p_id, l.id) on conflict do nothing;
end $$;

create or replace function public.loja_conversa(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  update loja_mensagens set lida_em = now() where loja = l.id and de = 'adm' and lida_em is null;
  return _conversa_json(l.id);
end $$;

create or replace function public.loja_mensagem(p_token text, p_texto text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_x text := trim(coalesce(p_texto, ''));
begin
  if length(v_x) < 2 or length(v_x) > 1000 then raise exception 'A mensagem precisa ter de 2 a 1000 letras.'; end if;
  if (select count(*) from loja_mensagens where loja = l.id and de = 'loja' and criado_em > now() - interval '24 hours') >= 10 then
    raise exception 'Limite de 10 mensagens por dia. Se for urgente, fale com a organização por telefone.';
  end if;
  insert into loja_mensagens (loja, de, texto) values (l.id, 'loja', v_x);
  return _conversa_json(l.id);
end $$;

-- ---------- permissões ----------
revoke execute on function
  public.adm_recado_enviar(text, text, uuid, boolean), public.adm_recado_arquivar(bigint), public.adm_recados(), public.adm_recados_novas(),
  public._conversa_json(uuid), public.adm_conversa(uuid), public.adm_responder(uuid, text),
  public.loja_recados(text), public.loja_recado_lido(text, bigint), public.loja_conversa(text), public.loja_mensagem(text, text)
from public, anon, authenticated;
grant execute on function public.adm_recado_enviar(text, text, uuid, boolean), public.adm_recado_arquivar(bigint), public.adm_recados(), public.adm_recados_novas(),
  public.adm_conversa(uuid), public.adm_responder(uuid, text) to authenticated;
grant execute on function public.loja_recados(text), public.loja_recado_lido(text, bigint), public.loja_conversa(text), public.loja_mensagem(text, text) to anon, authenticated;
