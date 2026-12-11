-- =====================================================================
-- CIRCUITO DO COMÉRCIO · termo versão 3.0 aprovado pelo advogado
-- Rode no SQL Editor, uma vez, DEPOIS do 27-vitrine-por-loja.sql.
--  * autorização facultativa de publicidade (cláusulas 3.3, 9.1 a 9.4)
--  * cadastro grava a escolha junto com a versão do termo aceita
--  * cliente liga e desliga a autorização sozinho (cláusula 9.3)
--  * rotina de anonimização dos 90 dias (cláusulas 5.1 e 5.2)
-- =====================================================================

-- ---------- 1) a autorização ----------
alter table public.clientes add column if not exists publicidade boolean not null default false;
alter table public.clientes add column if not exists publicidade_em timestamptz;

comment on column public.clientes.publicidade is
  'Autorização facultativa de comunicações promocionais (cláusula 9 do termo). Nunca é requisito para participar.';

-- ---------- 2) cadastro com a caixa facultativa ----------
drop function if exists public.cadastrar_cliente(text, text, text, text, text, text);

create or replace function public.cadastrar_cliente(p_nome text, p_whatsapp text, p_senha text, p_termo text,
                                                    p_cpf text, p_pais text default 'BR',
                                                    p_publicidade boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_pais text := upper(coalesce(nullif(trim(p_pais), ''), 'BR'));
        v_fone text := _fone(p_whatsapp); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_id uuid;
        v_doc text := regexp_replace(coalesce(p_cpf, ''), '[^0-9]', '', 'g');
        v_codigo text; v_es boolean := v_pais = 'AR'; v_pub boolean := coalesce(p_publicidade, false);
begin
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
end $$;

-- ---------- 3) o cliente muda de ideia quando quiser (cláusula 9.3) ----------
-- p_on nulo apenas lê a escolha atual; true ou false grava.
create or replace function public.cliente_publicidade(p_token text, p_on boolean default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token);
begin
  if p_on is null then return jsonb_build_object('publicidade', c.publicidade); end if;
  update clientes set publicidade = p_on, publicidade_em = case when p_on then now() end where id = c.id;
  return jsonb_build_object('publicidade', p_on);
end $$;

-- ---------- 4) anonimização dos 90 dias (cláusulas 5.1 e 5.2) ----------
-- Anonimiza quem participou apenas de edições encerradas há mais de 90 dias.
-- Mantém as estatísticas da campanha: carimbos, cupons e sorteios continuam,
-- sem nome, sem WhatsApp, sem documento e sem senha.
create or replace function public.anonimizar_vencidos(p_dias int default 90) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_corte timestamptz := now() - (greatest(coalesce(p_dias, 90), 1) || ' days')::interval;
        v_n int;
begin
  perform _so_adm();
  with alvo as (
    select c.id from clientes c
     where not c.demo and not c.teste
       and c.nome <> 'Participante anonimizado'
       and not exists (
         select 1 from carimbos k join edicoes e on e.id = k.edicao
          where k.cliente = c.id and (e.atual or e.encerrada_em is null or e.encerrada_em > v_corte))
       and c.criado_em < v_corte)
  update clientes c
     set nome = 'Participante anonimizado',
         whatsapp = 'anon' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 12),
         cpf_codigo = null,
         senha_hash = _hash(gen_random_uuid()::text),
         sal = replace(gen_random_uuid()::text, '-', ''),
         publicidade = false,
         publicidade_em = null
    from alvo a where a.id = c.id;
  get diagnostics v_n = row_count;
  delete from sessoes_cliente s
   where s.cliente in (select id from clientes where nome = 'Participante anonimizado');
  return jsonb_build_object('anonimizados', v_n, 'corte', v_corte::date);
end $$;

-- ---------- 5) permissões ----------
revoke execute on function
  public.cadastrar_cliente(text, text, text, text, text, text, boolean),
  public.cliente_publicidade(text, boolean),
  public.anonimizar_vencidos(int)
from public, anon, authenticated;
grant execute on function
  public.cadastrar_cliente(text, text, text, text, text, text, boolean),
  public.cliente_publicidade(text, boolean)
to anon, authenticated;
grant execute on function public.anonimizar_vencidos(int) to authenticated;

-- ---------- 6) conferência ----------
select (select count(*) from public.clientes where publicidade) as com_autorizacao,
       (select count(*) from public.clientes) as clientes;
