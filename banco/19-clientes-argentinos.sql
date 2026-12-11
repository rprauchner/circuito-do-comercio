-- =====================================================================
-- CIRCUITO DO COMÉRCIO · cadastro de clientes da Argentina
-- Rode no SQL Editor DEPOIS do 18-liquida-ofertas.sql (uma única vez).
--  * Brasileiros: CPF + WhatsApp com DDD (como antes).
--  * Argentinos: DNI + celular argentino (guardado como 549 + código de área + número).
--  * Um documento = um passaporte. O DNI, como o CPF, é guardado só como código.
-- =====================================================================

alter table public.clientes add column if not exists pais text not null default 'BR';

create or replace function public._dni_codigo(p text) returns text
language plpgsql stable security definer set search_path = public as $$
declare v_pepper text;
begin
  select valor into v_pepper from segredos where chave = 'cpf_pepper';
  return _hash(v_pepper || 'AR-DNI:' || regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g'));
end $$;

drop function if exists public.cadastrar_cliente(text, text, text, text, text);

create or replace function public.cadastrar_cliente(p_nome text, p_whatsapp text, p_senha text, p_termo text, p_cpf text, p_pais text default 'BR') returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_pais text := upper(coalesce(nullif(trim(p_pais), ''), 'BR'));
        v_fone text := _fone(p_whatsapp); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_id uuid;
        v_doc text := regexp_replace(coalesce(p_cpf, ''), '[^0-9]', '', 'g');
        v_codigo text; v_es boolean := v_pais = 'AR';
begin
  if v_pais not in ('BR', 'AR') then raise exception 'País inválido.'; end if;
  if length(trim(coalesce(p_nome, ''))) < 5 or position(' ' in trim(p_nome)) = 0 then
    raise exception '%', case when v_es then 'Ingresá nombre y apellido.' else 'Informe nome e sobrenome.' end;
  end if;
  if v_es then
    if v_fone !~ '^549[0-9]{10}$' then raise exception 'Ingresá el celular con característica, sin 0 y sin 15.'; end if;
  elsif v_fone !~ '^[0-9]{10,11}$' then raise exception 'Informe o WhatsApp com DDD.';
  end if;
  if coalesce(p_senha, '') !~ '^[0-9]{6}$' then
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

  insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, cpf_codigo, pais)
  values (trim(p_nome), v_fone, v_sal, _hash(v_sal || p_senha), p_termo, now(), v_codigo, v_pais)
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao(v_id));
exception when unique_violation then
  raise exception '%', case when v_es then 'Este documento o celular ya tiene pasaporte. Tocá "Ya tengo" para entrar.' else 'Este CPF ou WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.' end;
end $$;

revoke execute on function public._dni_codigo(text), public.cadastrar_cliente(text, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.cadastrar_cliente(text, text, text, text, text, text) to anon, authenticated;
