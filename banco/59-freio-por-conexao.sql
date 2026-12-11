-- =====================================================================
-- 59 - FREIO POR CONEXÃO (proteção contra abuso)
-- Rode DEPOIS do 58.
-- O que faz: limita quantas vezes a mesma conexão de internet pode tentar
--   entrar, se cadastrar ou pedir senha num intervalo de tempo. Soma-se aos
--   limites por conta que já existiam (5 erros de senha = 15 min de espera).
--     entrar como cliente ........ 30 em 15 min
--     entrar como loja ........... 20 em 15 min
--     entrar como funcionário .... 20 em 15 min
--     cliente esqueci a senha .... 10 por hora
--     loja pede nova senha ....... 10 por hora
--     cadastro de cliente ........ 40 por hora
--     cadastro de loja ........... 10 por hora
-- Os limites são folgados de propósito: várias pessoas podem sair pela
--   mesma conexão (rede do celular, wi-fi da loja).
-- Não guarda o endereço de internet: só um resumo cifrado, apagado em 1 dia.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public.adm_edicao(bigint,text,jsonb)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 58-edicoes-anteriores.sql.';
  end if;
  for r in select * from (values
    ('cadastrar_cliente','p_nome text, p_whatsapp text, p_senha text, p_termo text, p_cpf text, p_pais text, p_publicidade boolean','e8a72afca1b2cbb6bb96fd5ab3306720','7dd7ff68ce1caef69bfe09fee38e1f0f'),
    ('cadastrar_loja','p_nome text, p_cnpj text, p_responsavel text, p_email text, p_senha text, p_logo text, p_termo text, p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision','91f89b0d8b814851e59b48738c7ace55','fc93014a8da6bbb6db6c3d37b0593ccd'),
    ('cliente_redefinir_senha','p_whatsapp text, p_doc text, p_senha text','e92235f63d5e1f548c5c431972cfa641','a702f82c40f874457a279c9f96bf6c6d'),
    ('entrar_cliente','p_whatsapp text, p_senha text','2c88b11b66322d35e95880ce757496df','b5ed79a73bd9a6f12235e30ee00f6cf9'),
    ('entrar_funcionario','p_cnpj text, p_codigo text','4f7e6849ca937280d29daf86fc7ed7a8','a18e06c98d1dd80c451adc0fb112b189'),
    ('entrar_loja','p_cnpj text, p_senha text','a16b8e8402078b96920a072fa4871bf2','157bedaa74af04e600a33c297a02e4bc'),
    ('loja_pedir_senha','p_cnpj text','ab03f0bdbcb9c5087092776e8732f406','bb519f4bd6f030c499d0bc0b2defc0f5')
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

create table if not exists freio_conexao (
  id bigint generated always as identity primary key,
  acao text not null,
  conexao text not null,           -- resumo cifrado do endereço, nunca o endereço
  fonte text not null,             -- de qual cabeçalho veio (para conferência)
  criado_em timestamptz not null default now()
);
create index if not exists freio_conexao_busca on freio_conexao (acao, conexao, criado_em);
alter table freio_conexao enable row level security;
revoke all on freio_conexao from anon, authenticated;

-- Resumo da conexão de quem chamou. Sem cabeçalho (SQL Editor, testes): devolve nulo e não freia.
create or replace function _conexao(out conexao text, out fonte text)
language plpgsql stable security definer set search_path = public as $f$
declare h json; v text; x text[];
begin
  begin h := nullif(current_setting('request.headers', true), '')::json;
  exception when others then h := null; end;
  if h is null then return; end if;
  if nullif(trim(h->>'cf-connecting-ip'), '') is not null then v := trim(h->>'cf-connecting-ip'); fonte := 'cf';
  elsif nullif(trim(h->>'x-real-ip'), '') is not null then v := trim(h->>'x-real-ip'); fonte := 'real';
  elsif nullif(trim(h->>'x-forwarded-for'), '') is not null then
    x := regexp_split_to_array(h->>'x-forwarded-for', '\s*,\s*');
    v := x[array_length(x, 1)]; fonte := 'xff';          -- o último foi posto pelo servidor, não pelo navegador
  end if;
  if v is null then fonte := null; return; end if;
  conexao := _hash(coalesce((select valor from segredos where chave = 'cpf_pepper'), '') || '|conexao|' || v);
end $f$;

-- true = pode seguir (e conta a tentativa); false = passou do limite.
create or replace function _freio(p_acao text, p_max int, p_janela interval)
returns boolean language plpgsql security definer set search_path = public as $f$
declare k record;
begin
  select * into k from _conexao();
  if k.conexao is null then return true; end if;
  perform pg_advisory_xact_lock(hashtext('freio:' || p_acao || k.conexao));
  if (select count(*) from freio_conexao where acao = p_acao and conexao = k.conexao and criado_em > now() - p_janela) >= p_max then
    return false;
  end if;
  insert into freio_conexao (acao, conexao, fonte) values (p_acao, k.conexao, k.fonte);
  if random() < 0.02 then delete from freio_conexao where criado_em < now() - interval '1 day'; end if;
  return true;
end $f$;
revoke all on function _conexao(), _freio(text, int, interval) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.cadastrar_cliente(p_nome text, p_whatsapp text, p_senha text, p_termo text, p_cpf text, p_pais text DEFAULT 'BR'::text, p_publicidade boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_pais text := upper(coalesce(nullif(trim(p_pais), ''), 'BR'));
        v_fone text := _fone(p_whatsapp); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_id uuid;
        v_doc text := regexp_replace(coalesce(p_cpf, ''), '[^0-9]', '', 'g');
        v_codigo text; v_es boolean := v_pais = 'AR'; v_pub boolean := coalesce(p_publicidade, false);
begin
  if not _freio('cadastrar_cliente', 40, interval '1 hour') then raise exception 'Muitas tentativas. Tente de novo em uma hora.'; end if;
  if v_pais not in ('BR', 'AR') then raise exception 'País inválido.'; end if;
  if length(trim(coalesce(p_nome, ''))) < 5 or position(' ' in trim(p_nome)) = 0 then
    raise exception '%', case when v_es then 'Ingresá nombre y apellido.' else 'Informe nome e sobrenome.' end;
  end if;
  if v_es then
    if v_fone !~ '^549[0-9]{10}$' then raise exception 'Ingresá el celular con característica, sin 0 y sin 15.'; end if;
  else
    if v_fone !~ '^[0-9]{10,11}$' then raise exception 'Informe o WhatsApp com DDD.'; end if;
  end if;
  if length(coalesce(p_senha, '')) < 6 then
    raise exception '%', case when v_es then 'La clave debe tener 6 números.' else 'A senha precisa ter 6 números.' end;
  end if;
  if coalesce(p_termo, '') = '' then
    raise exception '%', case when v_es then 'Tenés que aceptar los términos de uso.' else 'É preciso aceitar o termo de adesão.' end;
  end if;

  if v_es then
    if v_doc !~ '^[0-9]{7,8}$' or v_doc ~ '^(\d)\1+$' then raise exception 'DNI inválido. Revisá los números.'; end if;
    v_codigo := _dni_codigo(v_doc);
  else
    if not _cpf_valido(v_doc) then raise exception 'CPF inválido. Confira os 11 números.'; end if;
    v_codigo := _cpf_codigo(v_doc);
  end if;

  if exists (select 1 from clientes where whatsapp = v_fone) then
    raise exception '%', case when v_es then 'Este celular ya tiene pasaporte. Tocá "Ya tengo" para entrar.' else 'Este WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.' end;
  end if;
  if exists (select 1 from clientes where cpf_codigo = v_codigo) then
    raise exception '%', case when v_es then 'Este DNI ya tiene un pasaporte. Tocá "Ya tengo" para entrar.' else 'Este CPF já tem um passaporte. Toque em "Já tenho" para entrar.' end;
  end if;

  insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, cpf_codigo, pais,
                        publicidade, publicidade_em)
  values (trim(p_nome), v_fone, v_sal, _hash(v_sal || p_senha), p_termo, now(), v_codigo, v_pais,
          v_pub, case when v_pub then now() end)
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao(v_id));
exception when unique_violation then
  raise exception '%', case when v_es then 'Este documento o celular ya tiene pasaporte. Tocá "Ya tengo" para entrar.' else 'Este CPF ou WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.' end;
end $function$;

CREATE OR REPLACE FUNCTION public.cadastrar_loja(p_nome text, p_cnpj text, p_responsavel text, p_email text, p_senha text, p_logo text, p_termo text, p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_nome text := trim(coalesce(p_nome, '')); v_cnpj text := _cnpj(p_cnpj); v_mail text := lower(trim(coalesce(p_email, '')));
        v_sal text := replace(gen_random_uuid()::text, '-', ''); v_cod text; v_sig text; v_id uuid;
begin
  if not _freio('cadastrar_loja', 10, interval '1 hour') then raise exception 'Muitas tentativas. Tente de novo em uma hora.'; end if;
  if length(v_nome) < 3 then raise exception 'Informe o nome da loja.'; end if;
  if length(v_cnpj) <> 14 then raise exception 'O CNPJ precisa ter 14 caracteres.'; end if;
  if length(trim(coalesce(p_responsavel, ''))) < 3 then raise exception 'Informe o responsável.'; end if;
  if v_mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'Informe um e-mail de contato válido.'; end if;
  if length(trim(coalesce(p_endereco, ''))) < 5 then raise exception 'Informe o endereço da loja.'; end if;
  if length(trim(coalesce(p_horario, ''))) < 3 then raise exception 'Informe o horário de funcionamento.'; end if;
  if length(regexp_replace(coalesce(p_contato, ''), '[^0-9]', '', 'g')) < 8 then raise exception 'Informe um telefone de contato da loja.'; end if;
  if not _pos_ok(p_lat, p_lng) then raise exception 'Posição no mapa inválida.'; end if;
  if length(coalesce(p_senha, '')) < 6 then raise exception 'A senha precisa ter pelo menos 6 caracteres.'; end if;
  if coalesce(p_logo, '') not like 'data:image/%' or length(p_logo) > 80000 then raise exception 'Envie o logotipo da loja.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if exists (select 1 from lojas where cnpj = v_cnpj) then raise exception 'Este CNPJ já está cadastrado. Use a opção "Entrar".'; end if;
  v_sig := upper(case when position(' ' in v_nome) > 0 then left(v_nome, 1) || substr(v_nome, position(' ' in v_nome) + 1, 1) else left(v_nome, 2) end);
  loop
    v_cod := upper(substr(md5(gen_random_uuid()::text), 1, 5));
    exit when not exists (select 1 from lojas where codigo = v_cod);
  end loop;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, logo, situacao, sal, senha_hash, termo_versao, termo_em, endereco, horario, contato, lat, lng)
  values (v_cod, v_nome, v_sig, v_cnpj, trim(p_responsavel), v_mail, p_logo, 'pendente', v_sal, _hash(v_sal || p_senha), p_termo, now(),
          trim(p_endereco), trim(p_horario), trim(p_contato), p_lat, p_lng)
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao_loja(v_id));
end $function$;

CREATE OR REPLACE FUNCTION public.cliente_redefinir_senha(p_whatsapp text, p_doc text, p_senha text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_fone text := _fone(p_whatsapp); v_doc text := regexp_replace(coalesce(p_doc, ''), '[^0-9]', '', 'g');
        c clientes%rowtype; v_sal text := replace(gen_random_uuid()::text, '-', ''); v_ok boolean := false;
begin
  if not _freio('cliente_redefinir_senha', 10, interval '1 hour') then return jsonb_build_object('erro', 'Muitas tentativas. Tente de novo em uma hora.'); end if;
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
end $function$;

CREATE OR REPLACE FUNCTION public.entrar_cliente(p_whatsapp text, p_senha text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c clientes%rowtype;
begin
  if not _freio('entrar_cliente', 30, interval '15 minutes') then return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.'); end if;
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
end $function$;

CREATE OR REPLACE FUNCTION public.entrar_funcionario(p_cnpj text, p_codigo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_cnpj text := _cnpj(p_cnpj); v_cod text := regexp_replace(coalesce(p_codigo, ''), '[^0-9]', '', 'g'); l lojas%rowtype; f funcionarios%rowtype; v_tok text;
begin
  if not _freio('entrar_funcionario', 20, interval '15 minutes') then return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.'); end if;
  if length(v_cnpj) <> 14 or length(v_cod) <> 6 then return jsonb_build_object('erro', 'CNPJ ou código não conferem.'); end if;
  if (select count(*) from senha_tentativas where tipo = 'func_login' and chave = v_cnpj and not ok and criado_em > now() - interval '15 minutes') >= 5 then
    return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.');
  end if;
  select * into l from lojas where cnpj = v_cnpj and cnpj <> '' and situacao <> 'desativada';
  if found then select * into f from funcionarios x where x.loja = l.id and x.ativo and x.codigo_hash = _hash(x.sal || v_cod) limit 1; end if;
  insert into senha_tentativas (tipo, chave, ok) values ('func_login', v_cnpj, f.id is not null);
  if f.id is null then return jsonb_build_object('erro', 'CNPJ ou código não conferem.'); end if;
  v_tok := _nova_sessao_loja(l.id);
  insert into sessao_func (token_hash, funcionario) values (_hash(v_tok), f.id);
  delete from sessao_func s where not exists (select 1 from sessoes_loja k where k.token_hash = s.token_hash);      -- limpa sobras de sessões antigas
  update funcionarios set ultimo_acesso = now() where id = f.id;
  return jsonb_build_object('token', v_tok);
end $function$;

CREATE OR REPLACE FUNCTION public.entrar_loja(p_cnpj text, p_senha text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype;
begin
  if not _freio('entrar_loja', 20, interval '15 minutes') then return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.'); end if;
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
end $function$;

CREATE OR REPLACE FUNCTION public.loja_pedir_senha(p_cnpj text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_cnpj text := _cnpj(p_cnpj); v_id uuid;
begin
  if not _freio('loja_pedir_senha', 10, interval '1 hour') then return jsonb_build_object('erro', 'Muitas tentativas. Tente de novo em uma hora.'); end if;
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
end $function$;

commit;

select 'Pronto: freio por conexão ativo em 7 pontos de entrada.' as resultado;
