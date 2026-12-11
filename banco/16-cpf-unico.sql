-- =====================================================================
-- CIRCUITO DO COMÉRCIO · CPF único por passaporte
-- Rode no SQL Editor DEPOIS do 15-protecoes-antifraude.sql (uma única vez).
--  * Cadastro do cliente exige CPF válido (dígitos verificadores).
--  * Um CPF = um passaporte. O CPF NÃO é guardado em texto: só um código
--    (hash com um segredo interno) que serve para comparar, sem permitir ler o número.
--  * Clientes já cadastrados continuam entrando normalmente (sem CPF).
-- =====================================================================

-- ---------- 1) segredo interno (ninguém acessa pelo site) ----------
create table if not exists public.segredos (
  chave text primary key,
  valor text not null
);
alter table public.segredos enable row level security;

insert into public.segredos (chave, valor)
values ('cpf_pepper', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''))
on conflict (chave) do nothing;

revoke all on public.segredos from public, anon, authenticated;

-- ---------- 2) coluna do código do CPF ----------
alter table public.clientes add column if not exists cpf_codigo text;

create unique index if not exists clientes_cpf_codigo_key
  on public.clientes (cpf_codigo) where cpf_codigo is not null;

-- ---------- 3) funções internas ----------
create or replace function public._cpf_valido(p text) returns boolean
language plpgsql immutable as $$
declare s text := regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g');
        i int; soma int; d1 int; d2 int;
begin
  if length(s) <> 11 then return false; end if;
  if s ~ '^(\d)\1{10}$' then return false; end if;   -- 00000000000, 11111111111...
  soma := 0;
  for i in 1..9 loop
    soma := soma + (substr(s, i, 1)::int) * (11 - i);
  end loop;
  d1 := (soma * 10) % 11 % 10;
  if d1 <> substr(s, 10, 1)::int then return false; end if;
  soma := 0;
  for i in 1..10 loop
    soma := soma + (substr(s, i, 1)::int) * (12 - i);
  end loop;
  d2 := (soma * 10) % 11 % 10;
  return d2 = substr(s, 11, 1)::int;
end $$;

create or replace function public._cpf_codigo(p text) returns text
language plpgsql stable security definer set search_path = public as $$
declare v_pepper text;
begin
  select valor into v_pepper from segredos where chave = 'cpf_pepper';
  return _hash(v_pepper || regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g'));
end $$;

-- ---------- 4) cadastro do cliente com CPF ----------
drop function if exists public.cadastrar_cliente(text, text, text, text);

create or replace function public.cadastrar_cliente(p_nome text, p_whatsapp text, p_senha text, p_termo text, p_cpf text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_fone text := _fone(p_whatsapp); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_id uuid;
        v_cpf text := regexp_replace(coalesce(p_cpf, ''), '[^0-9]', '', 'g');
        v_codigo text;
begin
  if length(trim(coalesce(p_nome, ''))) < 5 or position(' ' in trim(p_nome)) = 0 then raise exception 'Informe nome e sobrenome.'; end if;
  if v_fone !~ '^[0-9]{10,11}$' then raise exception 'Informe o WhatsApp com DDD.'; end if;
  if coalesce(p_senha, '') !~ '^[0-9]{6}$' then raise exception 'A senha precisa ter 6 números.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if not _cpf_valido(v_cpf) then raise exception 'CPF inválido. Confira os 11 números.'; end if;
  if exists (select 1 from clientes where whatsapp = v_fone) then raise exception 'Este WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.'; end if;

  v_codigo := _cpf_codigo(v_cpf);
  if exists (select 1 from clientes where cpf_codigo = v_codigo) then
    raise exception 'Este CPF já tem um passaporte. Toque em "Já tenho" para entrar.';
  end if;

  insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, cpf_codigo)
  values (trim(p_nome), v_fone, v_sal, _hash(v_sal || p_senha), p_termo, now(), v_codigo)
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao(v_id));
exception when unique_violation then
  raise exception 'Este CPF ou WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.';
end $$;

-- ---------- 5) permissões ----------
revoke execute on function
  public._cpf_valido(text), public._cpf_codigo(text),
  public.cadastrar_cliente(text, text, text, text, text)
from public, anon, authenticated;
grant execute on function
  public.cadastrar_cliente(text, text, text, text, text)
to anon, authenticated;
