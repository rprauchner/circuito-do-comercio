-- =====================================================================
-- CIRCUITO DO COMÉRCIO · correção do cadastro e login do cliente
-- Rode este arquivo no SQL Editor DEPOIS do 1-banco.sql (uma única vez).
-- O cliente passa a entrar com WhatsApp e senha guardados no próprio
-- banco, sem depender de e-mail. Loja, entidade e adm não mudam.
-- =====================================================================

alter table public.clientes
  add column if not exists sal text,
  add column if not exists senha_hash text,
  add column if not exists tentativas int not null default 0,
  add column if not exists bloqueado_ate timestamptz;

create table if not exists public.sessoes_cliente (
  token_hash text primary key,
  cliente uuid not null references public.clientes(id) on delete cascade,
  criado_em timestamptz not null default now()
);
alter table public.sessoes_cliente enable row level security;

-- versões antigas (dependiam do login por e-mail)
drop function if exists public.cadastrar_cliente(text, text);
drop function if exists public.passaporte();
drop function if exists public.pedir_carimbo(text);
drop function if exists public.cancelar_leitura(bigint);

-- ---------- funções internas ----------
create or replace function public._hash(p text) returns text
language sql immutable as $$ select encode(sha256(convert_to(p, 'UTF8')), 'hex') $$;

create or replace function public._fone(p text) returns text
language sql immutable as $$
  select case when length(d) > 11 and left(d, 2) = '55' then substr(d, 3) else d end
  from (select regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g') d) t
$$;

create or replace function public._nova_sessao(p_cliente uuid) returns text
language plpgsql security definer set search_path = public as $$
declare v text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
begin
  delete from sessoes_cliente where cliente = p_cliente and criado_em < now() - interval '90 days';
  insert into sessoes_cliente (token_hash, cliente) values (_hash(v), p_cliente);
  return v;
end $$;

create or replace function public._cli(p_token text) returns public.clientes
language plpgsql stable security definer set search_path = public as $$
declare c clientes%rowtype;
begin
  select k.* into c from sessoes_cliente s join clientes k on k.id = s.cliente where s.token_hash = _hash(coalesce(p_token, ''));
  if not found then raise exception 'Sessão expirada. Entre de novo com seu WhatsApp e senha.'; end if;
  return c;
end $$;

-- ---------- cliente ----------
create or replace function public.cadastrar_cliente(p_nome text, p_whatsapp text, p_senha text, p_termo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_fone text := _fone(p_whatsapp); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_id uuid;
begin
  if length(trim(coalesce(p_nome, ''))) < 5 or position(' ' in trim(p_nome)) = 0 then raise exception 'Informe nome e sobrenome.'; end if;
  if v_fone !~ '^[0-9]{10,11}$' then raise exception 'Informe o WhatsApp com DDD.'; end if;
  if coalesce(p_senha, '') !~ '^[0-9]{6}$' then raise exception 'A senha precisa ter 6 números.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if exists (select 1 from clientes where whatsapp = v_fone) then raise exception 'Este WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.'; end if;
  insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em)
  values (trim(p_nome), v_fone, v_sal, _hash(v_sal || p_senha), p_termo, now()) returning id into v_id;
  return jsonb_build_object('token', _nova_sessao(v_id));
end $$;

-- Devolve {token} ou {erro}. Após 5 senhas erradas, bloqueia o número por 15 minutos.
create or replace function public.entrar_cliente(p_whatsapp text, p_senha text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype;
begin
  select * into c from clientes where whatsapp = _fone(p_whatsapp);
  if not found or c.senha_hash is null then return jsonb_build_object('erro', 'WhatsApp ou senha não conferem.'); end if;
  if c.bloqueado_ate is not null and c.bloqueado_ate > now() then
    return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.');
  end if;
  if c.senha_hash <> _hash(c.sal || coalesce(p_senha, '')) then
    if c.tentativas >= 4 then update clientes set tentativas = 0, bloqueado_ate = now() + interval '15 minutes' where id = c.id;
    else update clientes set tentativas = tentativas + 1 where id = c.id; end if;
    return jsonb_build_object('erro', 'WhatsApp ou senha não conferem.');
  end if;
  update clientes set tentativas = 0, bloqueado_ate = null where id = c.id;
  return jsonb_build_object('token', _nova_sessao(c.id));
end $$;

create or replace function public.sair_cliente(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from sessoes_cliente where token_hash = _hash(coalesce(p_token, ''))
$$;

create or replace function public.passaporte(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where cliente = c.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'cliente', jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp),
    'edicao', _ed_json(e),
    'carimbos', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'sigla', l.sigla, 'logo', l.logo, 'tipo', k.tipo, 'em', k.criado_em) order by k.criado_em, k.id)
                 from carimbos k join lojas l on l.id = k.loja where k.edicao = e.id and k.cliente = c.id), '[]'::jsonb),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'loja', l.nome) order by r.criado_em)
                 from leituras r join lojas l on l.id = r.loja where r.edicao = e.id and r.cliente = c.id), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'em', q.criado_em) order by q.numero)
                 from cupons q where q.edicao = e.id and q.cliente = c.id), '[]'::jsonb));
end $$;

create or replace function public.pedir_carimbo(p_token text, p_codigo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype; l lojas%rowtype; n int;
begin
  select * into e from edicoes where atual;
  if not _aberta(e) then raise exception 'Os carimbos só são liberados nos dias do Circuito.'; end if;
  select * into l from lojas where codigo = upper(trim(coalesce(p_codigo, '')));
  if not found then raise exception 'QR Code ou código de loja não reconhecido.'; end if;
  if l.situacao <> 'ativa' then raise exception 'Esta loja não está participando desta edição.'; end if;
  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id;
  if n >= 2 then raise exception 'Você já tem os dois carimbos desta loja.'; end if;
  insert into leituras (edicao, cliente, loja) values (e.id, c.id, l.id)
  on conflict (edicao, cliente, loja) do update set criado_em = now();
  return jsonb_build_object('loja', l.nome);
end $$;

create or replace function public.cancelar_leitura(p_token text, p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token);
begin
  delete from leituras where id = p_id and cliente = c.id;
end $$;

-- ---------- permissões ----------
revoke execute on function
  public._hash(text), public._fone(text), public._nova_sessao(uuid), public._cli(text),
  public.cadastrar_cliente(text, text, text, text), public.entrar_cliente(text, text), public.sair_cliente(text),
  public.passaporte(text), public.pedir_carimbo(text, text), public.cancelar_leitura(text, bigint)
from public, anon, authenticated;
grant execute on function
  public.cadastrar_cliente(text, text, text, text), public.entrar_cliente(text, text), public.sair_cliente(text),
  public.passaporte(text), public.pedir_carimbo(text, text), public.cancelar_leitura(text, bigint)
to anon, authenticated;
