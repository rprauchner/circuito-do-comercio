-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Senhas: cada um resolve a sua
-- Rode no SQL Editor, uma vez, DEPOIS do 44-entidades-no-comprovante.sql.
--
--   CLIENTE  esqueceu: redefine sozinho com WhatsApp + CPF (ou DNI).
--            logado:   troca a senha em "Meus dados".
--   LOJA     esqueceu: pede pelo CNPJ; a organização gera uma senha
--                      provisória com um clique e manda para o telefone
--                      cadastrado da loja.
--            logada:   troca a senha em "Meus dados".
--   ENTIDADE a organização troca a senha pelo painel (sem SQL).
--
-- Proteções: 3 tentativas por hora; a resposta não revela se o cadastro
-- existe; trocar a senha encerra as sessões antigas; quem já foi sorteado
-- só redefine com a organização; tudo fica registrado e vira alerta.
-- Só cria tabelas e funções novas; o login e os carimbos não mudam.
-- =====================================================================

create table if not exists senha_tentativas (
  id bigint generated always as identity primary key,
  tipo text not null,                 -- cliente_esqueci · loja_pedido
  chave text not null,                -- WhatsApp ou CNPJ digitado (só números)
  ok boolean not null default false,
  alvo uuid,
  criado_em timestamptz not null default now());
create index if not exists senha_tentativas_chave on senha_tentativas (tipo, chave, criado_em);
alter table senha_tentativas enable row level security;
revoke all on senha_tentativas from anon, authenticated;

create table if not exists loja_senha_pedidos (
  loja uuid primary key references lojas(id) on delete cascade,
  pedido_em timestamptz not null default now());
alter table loja_senha_pedidos enable row level security;
revoke all on loja_senha_pedidos from anon, authenticated;

-- ---------- CLIENTE: esqueci a senha ----------
-- Devolve {token} quando dá certo ou {erro}. Não usa "raise" para que a tentativa fique registrada mesmo quando falha.
create or replace function public.cliente_redefinir_senha(p_whatsapp text, p_doc text, p_senha text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_fone text := _fone(p_whatsapp); v_doc text := regexp_replace(coalesce(p_doc, ''), '[^0-9]', '', 'g');
        c clientes%rowtype; v_sal text := replace(gen_random_uuid()::text, '-', ''); v_ok boolean := false;
begin
  if length(v_fone) < 10 or length(v_doc) < 7 then return jsonb_build_object('erro', 'WhatsApp ou documento não conferem.'); end if;
  if coalesce(p_senha, '') !~ '^[0-9]{6}$' then return jsonb_build_object('erro', 'A senha precisa ter 6 números.'); end if;
  if (select count(*) from senha_tentativas where tipo = 'cliente_esqueci' and chave = v_fone and criado_em > now() - interval '1 hour') >= 3 then
    return jsonb_build_object('erro', 'Muitas tentativas. Tente de novo em uma hora.');
  end if;
  select * into c from clientes where whatsapp = v_fone;
  if found and c.cpf_codigo is not null and not c.teste then
    v_ok := c.cpf_codigo = case when c.pais = 'AR' then _dni_codigo(v_doc) else _cpf_codigo(v_doc) end;
  end if;
  insert into senha_tentativas (tipo, chave, ok, alvo) values ('cliente_esqueci', v_fone, v_ok, case when v_ok then c.id end);
  if not v_ok then return jsonb_build_object('erro', 'WhatsApp ou documento não conferem.'); end if;
  if exists (select 1 from sorteios s join cupons q on q.id = s.cupom where q.cliente = c.id) then
    return jsonb_build_object('erro', 'Por segurança, quem já foi sorteado redefine a senha com a organização do Circuito.');
  end if;
  update clientes set sal = v_sal, senha_hash = _hash(v_sal || p_senha), tentativas = 0, bloqueado_ate = null where id = c.id;
  delete from sessoes_cliente where cliente = c.id;
  return jsonb_build_object('token', _nova_sessao(c.id));
end $$;

-- ---------- CLIENTE e LOJA: trocar a senha estando logado ----------
create or replace function public.cliente_trocar_senha(p_token text, p_atual text, p_nova text) returns void
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); v_sal text := replace(gen_random_uuid()::text, '-', '');
begin
  if c.senha_hash is distinct from _hash(c.sal || coalesce(p_atual, '')) then raise exception 'A senha atual não confere.'; end if;
  if coalesce(p_nova, '') !~ '^[0-9]{6}$' then raise exception 'A senha nova precisa ter 6 números.'; end if;
  if p_nova = p_atual then raise exception 'A senha nova é igual à atual.'; end if;
  update clientes set sal = v_sal, senha_hash = _hash(v_sal || p_nova), tentativas = 0, bloqueado_ate = null where id = c.id;
  delete from sessoes_cliente where cliente = c.id and token_hash <> _hash(p_token);      -- os outros aparelhos saem; este continua
end $$;

create or replace function public.loja_trocar_senha(p_token text, p_atual text, p_nova text) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_sal text := replace(gen_random_uuid()::text, '-', '');
begin
  if l.senha_hash is distinct from _hash(l.sal || coalesce(p_atual, '')) then raise exception 'A senha atual não confere.'; end if;
  if length(coalesce(p_nova, '')) < 6 or length(p_nova) > 72 then raise exception 'A senha nova precisa ter pelo menos 6 caracteres.'; end if;
  if p_nova = p_atual then raise exception 'A senha nova é igual à atual.'; end if;
  update lojas set sal = v_sal, senha_hash = _hash(v_sal || p_nova), tentativas = 0, bloqueado_ate = null where id = l.id;
  delete from sessoes_loja where loja = l.id and token_hash <> _hash(p_token);
  delete from loja_senha_pedidos where loja = l.id;
end $$;

-- ---------- LOJA: esqueci a senha (pede à organização) ----------
create or replace function public.loja_pedir_senha(p_cnpj text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_cnpj text := _cnpj(p_cnpj); v_id uuid;
begin
  if length(v_cnpj) <> 14 then return jsonb_build_object('erro', 'O CNPJ precisa ter 14 caracteres.'); end if;
  if (select count(*) from senha_tentativas where tipo = 'loja_pedido' and chave = v_cnpj and criado_em > now() - interval '1 hour') >= 3 then
    return jsonb_build_object('erro', 'Pedido já registrado. Aguarde o contato da organização.');
  end if;
  select id into v_id from lojas where cnpj = v_cnpj and cnpj <> '' and situacao <> 'desativada';
  insert into senha_tentativas (tipo, chave, ok, alvo) values ('loja_pedido', v_cnpj, v_id is not null, v_id);
  if v_id is not null then
    insert into loja_senha_pedidos (loja) values (v_id) on conflict (loja) do update set pedido_em = now();
  end if;
  return jsonb_build_object('ok', true);          -- a mesma resposta, exista a loja ou não
end $$;

-- ---------- ORGANIZAÇÃO ----------
create or replace function public.adm_senha_pedidos() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('loja', l.id, 'nome', l.nome, 'codigo', l.codigo, 'responsavel', l.responsavel, 'contato', l.contato, 'em', p.pedido_em) order by p.pedido_em)
    from loja_senha_pedidos p join lojas l on l.id = p.loja), '[]'::jsonb);
end $$;

-- Gera uma senha provisória de 6 números, encerra as sessões da loja e devolve a senha para a organização repassar.
create or replace function public.adm_loja_senha_provisoria(p_loja uuid) returns text
language plpgsql security definer set search_path = public as $$
declare v_sal text := replace(gen_random_uuid()::text, '-', ''); v_senha text;
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja and coalesce(cnpj, '') <> '') then raise exception 'Esta loja não tem CNPJ cadastrado.'; end if;
  v_senha := (100000 + ('x' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 7))::bit(28)::int % 900000)::text;      -- 6 números, sem zero na frente
  update lojas set sal = v_sal, senha_hash = _hash(v_sal || v_senha), tentativas = 0, bloqueado_ate = null where id = p_loja;
  delete from sessoes_loja where loja = p_loja;
  delete from loja_senha_pedidos where loja = p_loja;
  return v_senha;
end $$;

create or replace function public.adm_senha_pedido_ignorar(p_loja uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  delete from loja_senha_pedidos where loja = p_loja;
end $$;

-- Troca a senha de um acesso de entidade (usuário de e-mail e senha do Supabase).
create or replace function public.adm_entidade_senha(p_usuario uuid, p_senha text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  perform _so_adm();
  if length(coalesce(p_senha, '')) < 8 or length(p_senha) > 72 then raise exception 'A senha precisa ter de 8 a 72 caracteres.'; end if;
  if not exists (select 1 from equipe where usuario = p_usuario and papel <> 'adm') then raise exception 'Este usuário não é um acesso de entidade.'; end if;
  update auth.users set encrypted_password = crypt(p_senha, gen_salt('bf')) where id = p_usuario;
  if not found then raise exception 'Usuário não encontrado.'; end if;
end $$;

-- ---------- alertas ----------
create or replace function public._alertas_senhas() returns jsonb
language sql stable security definer set search_path = public as $$
  select
    coalesce((select jsonb_agg(jsonb_build_object('nivel', 'medio', 'titulo', 'Tentativas de redefinir senha sem sucesso',
        'detalhe', case when x.tipo = 'cliente_esqueci' then 'WhatsApp ' else 'CNPJ ' end || x.chave || ': ' || x.n || ' tentativas erradas nas últimas 24 horas.') order by x.n desc)
      from (select tipo, chave, count(*) n from senha_tentativas where not ok and tipo = 'cliente_esqueci' and criado_em > now() - interval '24 hours' group by tipo, chave having count(*) >= 3) x), '[]'::jsonb)
    ||
    coalesce((select jsonb_agg(jsonb_build_object('nivel', 'medio', 'titulo', 'Senha redefinida mais de uma vez',
        'detalhe', c.nome || ' (' || c.whatsapp || '): ' || x.n || ' redefinições nas últimas 24 horas.') order by x.n desc)
      from (select alvo, count(*) n from senha_tentativas where ok and tipo = 'cliente_esqueci' and criado_em > now() - interval '24 hours' group by alvo having count(*) >= 2) x
      join clientes c on c.id = x.alvo), '[]'::jsonb)
$$;

create or replace function public.adm_alertas() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  return _alertas_pedidos(v_ed) || _alertas_senhas() || _adm_alertas_base();
end $$;

revoke execute on function
  public.cliente_redefinir_senha(text, text, text), public.cliente_trocar_senha(text, text, text), public.loja_trocar_senha(text, text, text), public.loja_pedir_senha(text),
  public.adm_senha_pedidos(), public.adm_loja_senha_provisoria(uuid), public.adm_senha_pedido_ignorar(uuid), public.adm_entidade_senha(uuid, text),
  public._alertas_senhas(), public.adm_alertas()
from public, anon, authenticated;
grant execute on function public.cliente_redefinir_senha(text, text, text), public.cliente_trocar_senha(text, text, text), public.loja_trocar_senha(text, text, text), public.loja_pedir_senha(text) to anon, authenticated;
grant execute on function public.adm_senha_pedidos(), public.adm_loja_senha_provisoria(uuid), public.adm_senha_pedido_ignorar(uuid), public.adm_entidade_senha(uuid, text), public.adm_alertas() to authenticated;
