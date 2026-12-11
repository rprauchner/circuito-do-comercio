-- =====================================================================
-- CIRCUITO DO COMÉRCIO · login da loja com CNPJ e senha
-- Rode no SQL Editor DEPOIS do 3-correcao-login-cliente.sql (uma única vez).
-- A loja passa a entrar com CNPJ e senha guardados no próprio banco.
-- O e-mail continua sendo pedido no cadastro, apenas para contato.
-- Entidade e adm não mudam.
-- =====================================================================

alter table public.lojas
  add column if not exists sal text,
  add column if not exists senha_hash text,
  add column if not exists tentativas int not null default 0,
  add column if not exists bloqueado_ate timestamptz;

create table if not exists public.sessoes_loja (
  token_hash text primary key,
  loja uuid not null references public.lojas(id) on delete cascade,
  criado_em timestamptz not null default now()
);
alter table public.sessoes_loja enable row level security;

-- versões antigas (dependiam do login por e-mail)
drop function if exists public.cadastrar_loja(text, text, text, text, text);
drop function if exists public.painel_loja();
drop function if exists public.confirmar_leitura(bigint, text);
drop function if exists public.recusar_leitura(bigint);

-- ---------- funções internas ----------
-- CNPJ sem pontuação. Aceita letras, por causa do CNPJ alfanumérico.
create or replace function public._cnpj(p text) returns text
language sql immutable as $$ select upper(regexp_replace(coalesce(p, ''), '[^0-9A-Za-z]', '', 'g')) $$;

create or replace function public._nova_sessao_loja(p_loja uuid) returns text
language plpgsql security definer set search_path = public as $$
declare v text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
begin
  delete from sessoes_loja where loja = p_loja and criado_em < now() - interval '90 days';
  insert into sessoes_loja (token_hash, loja) values (_hash(v), p_loja);
  return v;
end $$;

create or replace function public._loj(p_token text) returns public.lojas
language plpgsql stable security definer set search_path = public as $$
declare l lojas%rowtype;
begin
  select k.* into l from sessoes_loja s join lojas k on k.id = s.loja where s.token_hash = _hash(coalesce(p_token, ''));
  if not found then raise exception 'Sessão expirada. Entre de novo com CNPJ e senha.'; end if;
  return l;
end $$;

-- ---------- loja ----------
create or replace function public.cadastrar_loja(p_nome text, p_cnpj text, p_responsavel text, p_email text, p_senha text, p_logo text, p_termo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_nome text := trim(coalesce(p_nome, '')); v_cnpj text := _cnpj(p_cnpj); v_mail text := lower(trim(coalesce(p_email, '')));
        v_sal text := replace(gen_random_uuid()::text, '-', ''); v_cod text; v_sig text; v_id uuid;
begin
  if length(v_nome) < 3 then raise exception 'Informe o nome da loja.'; end if;
  if length(v_cnpj) <> 14 then raise exception 'O CNPJ precisa ter 14 caracteres.'; end if;
  if length(trim(coalesce(p_responsavel, ''))) < 3 then raise exception 'Informe o responsável.'; end if;
  if v_mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'Informe um e-mail de contato válido.'; end if;
  if length(coalesce(p_senha, '')) < 6 then raise exception 'A senha precisa ter pelo menos 6 caracteres.'; end if;
  if coalesce(p_logo, '') not like 'data:image/%' or length(p_logo) > 80000 then raise exception 'Envie o logotipo da loja.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if exists (select 1 from lojas where cnpj = v_cnpj) then raise exception 'Este CNPJ já está cadastrado. Use a opção "Entrar".'; end if;
  v_sig := upper(case when position(' ' in v_nome) > 0 then left(v_nome, 1) || substr(v_nome, position(' ' in v_nome) + 1, 1) else left(v_nome, 2) end);
  loop
    v_cod := upper(substr(md5(gen_random_uuid()::text), 1, 5));
    exit when not exists (select 1 from lojas where codigo = v_cod);
  end loop;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, logo, situacao, sal, senha_hash, termo_versao, termo_em)
  values (v_cod, v_nome, v_sig, v_cnpj, trim(p_responsavel), v_mail, p_logo, 'pendente', v_sal, _hash(v_sal || p_senha), p_termo, now())
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao_loja(v_id));
end $$;

-- Devolve {token} ou {erro}. Após 5 senhas erradas, bloqueia o CNPJ por 15 minutos.
create or replace function public.entrar_loja(p_cnpj text, p_senha text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype;
begin
  select * into l from lojas where cnpj = _cnpj(p_cnpj) and cnpj <> '';
  if not found or l.senha_hash is null then return jsonb_build_object('erro', 'CNPJ ou senha não conferem.'); end if;
  if l.bloqueado_ate is not null and l.bloqueado_ate > now() then
    return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.');
  end if;
  if l.senha_hash <> _hash(l.sal || coalesce(p_senha, '')) then
    if l.tentativas >= 4 then update lojas set tentativas = 0, bloqueado_ate = now() + interval '15 minutes' where id = l.id;
    else update lojas set tentativas = tentativas + 1 where id = l.id; end if;
    return jsonb_build_object('erro', 'CNPJ ou senha não conferem.');
  end if;
  update lojas set tentativas = 0, bloqueado_ate = null where id = l.id;
  return jsonb_build_object('token', _nova_sessao_loja(l.id));
end $$;

create or replace function public.sair_loja(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from sessoes_loja where token_hash = _hash(coalesce(p_token, ''))
$$;

create or replace function public.painel_loja(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb));
end $$;

create or replace function public.confirmar_leitura(p_token text, p_id bigint, p_tipo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype; r leituras%rowtype; v_vis boolean; v_com boolean; v_n int := 0;
begin
  if l.situacao <> 'ativa' then raise exception 'Sua loja não está ativa nesta edição.'; end if;
  select * into e from edicoes where atual;
  if not _aberta(e) then raise exception 'Carimbos bloqueados. A administração libera nos dias do Circuito.'; end if;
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

create or replace function public.recusar_leitura(p_token text, p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  delete from leituras where id = p_id and loja = l.id;
end $$;

-- ---------- adm: definir nova senha para uma loja ----------
-- Serve para quem esqueceu a senha e para lojas cadastradas antes desta mudança.
create or replace function public.adm_loja_senha(p_id uuid, p_senha text) returns void
language plpgsql security definer set search_path = public as $$
declare v_sal text := replace(gen_random_uuid()::text, '-', '');
begin
  perform _so_adm();
  if length(coalesce(p_senha, '')) < 6 then raise exception 'A senha precisa ter pelo menos 6 caracteres.'; end if;
  if not exists (select 1 from lojas where id = p_id and coalesce(cnpj, '') <> '') then raise exception 'Esta loja não tem CNPJ cadastrado.'; end if;
  update lojas set sal = v_sal, senha_hash = _hash(v_sal || p_senha), tentativas = 0, bloqueado_ate = null where id = p_id;
  delete from sessoes_loja where loja = p_id;
end $$;

-- ---------- permissões ----------
revoke execute on function
  public._cnpj(text), public._nova_sessao_loja(uuid), public._loj(text),
  public.cadastrar_loja(text, text, text, text, text, text, text), public.entrar_loja(text, text), public.sair_loja(text),
  public.painel_loja(text), public.confirmar_leitura(text, bigint, text), public.recusar_leitura(text, bigint),
  public.adm_loja_senha(uuid, text)
from public, anon, authenticated;
grant execute on function
  public.cadastrar_loja(text, text, text, text, text, text, text), public.entrar_loja(text, text), public.sair_loja(text),
  public.painel_loja(text), public.confirmar_leitura(text, bigint, text), public.recusar_leitura(text, bigint)
to anon, authenticated;
grant execute on function public.adm_loja_senha(uuid, text) to authenticated;
