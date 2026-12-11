-- =====================================================================
-- CIRCUITO DO COMÉRCIO · "Meus dados" da loja: editável, com aprovação
-- Rode no SQL Editor, uma vez, DEPOIS do 40-reservas.sql.
--
-- A loja pede para mudar nome, CNPJ, responsável ou e-mail. Nada muda
-- na hora: o pedido fica guardado e só vale depois que a organização
-- aceitar. Enquanto isso a loja continua funcionando com os dados atuais
-- (inclusive o CNPJ de acesso).
-- Cria uma tabela nova e funções novas; a única função que já existia e
-- muda é loja_meus_dados, que passa a informar também o pedido em aberto.
-- Carimbos, sorteio e passaporte não são tocados.
-- =====================================================================

create table if not exists loja_alteracoes (
  loja uuid primary key references lojas(id) on delete cascade,     -- um pedido por loja; pedir de novo substitui
  nome text not null, cnpj text not null, responsavel text not null, email text not null,
  pedido_em timestamptz not null default now(),
  recusado_em timestamptz);                                          -- preenchido quando a organização não aceita
alter table loja_alteracoes enable row level security;
revoke all on loja_alteracoes from anon, authenticated;

create or replace function public.loja_meus_dados(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object(
    'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
    'contato', l.contato, 'endereco', l.endereco, 'horario', l.horario, 'no_mapa', l.lat is not null, 'situacao', l.situacao,
    'cadastro_em', l.criado_em, 'termo_versao', l.termo_versao, 'termo_em', l.termo_em,
    'liquida_termo_versao', l.liquida_termo_versao, 'liquida_termo_em', l.liquida_termo_em,
    'pedido', (select jsonb_build_object('nome', a.nome, 'cnpj', a.cnpj, 'responsavel', a.responsavel, 'email', a.email, 'em', a.pedido_em, 'recusado_em', a.recusado_em)
               from loja_alteracoes a where a.loja = l.id));
end $$;

create or replace function public.loja_dados_pedir(p_token text, p_nome text, p_cnpj text, p_responsavel text, p_email text) returns text
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
        v_nome text := trim(regexp_replace(coalesce(p_nome, ''), '\s+', ' ', 'g')); v_cnpj text := _cnpj(p_cnpj);
        v_resp text := trim(regexp_replace(coalesce(p_responsavel, ''), '\s+', ' ', 'g')); v_mail text := lower(trim(coalesce(p_email, '')));
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  if length(v_nome) < 3 or length(v_nome) > 80 then raise exception 'Informe o nome da loja (até 80 letras).'; end if;
  if length(v_cnpj) <> 14 then raise exception 'O CNPJ precisa ter 14 caracteres.'; end if;
  if v_cnpj <> coalesce(l.cnpj, '') and not l.demo and not _cnpj_valido(v_cnpj) then raise exception 'CNPJ inválido. Confira os 14 caracteres e tente de novo.'; end if;
  if length(v_resp) < 3 or length(v_resp) > 80 then raise exception 'Informe o responsável.'; end if;
  if v_mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' or length(v_mail) > 120 then raise exception 'Informe um e-mail de contato válido.'; end if;
  if exists (select 1 from lojas where cnpj = v_cnpj and id <> l.id) then raise exception 'Este CNPJ já está em outra loja do Circuito.'; end if;
  if v_nome = l.nome and v_cnpj = coalesce(l.cnpj, '') and v_resp = coalesce(l.responsavel, '') and v_mail = coalesce(l.email, '') then
    delete from loja_alteracoes where loja = l.id;
    raise exception 'Nada foi alterado.';
  end if;
  insert into loja_alteracoes (loja, nome, cnpj, responsavel, email) values (l.id, v_nome, v_cnpj, v_resp, v_mail)
  on conflict (loja) do update set nome = excluded.nome, cnpj = excluded.cnpj, responsavel = excluded.responsavel, email = excluded.email, pedido_em = now(), recusado_em = null;
  return 'pedido';
end $$;

create or replace function public.loja_dados_pedido_cancelar(p_token text) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  delete from loja_alteracoes where loja = l.id;
end $$;

-- ---------- organização ----------
create or replace function public.adm_dados_pedidos() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('loja', l.id, 'codigo', l.codigo, 'em', a.pedido_em,
      'atual', jsonb_build_object('nome', l.nome, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email),
      'novo', jsonb_build_object('nome', a.nome, 'cnpj', a.cnpj, 'responsavel', a.responsavel, 'email', a.email)) order by a.pedido_em)
    from loja_alteracoes a join lojas l on l.id = a.loja where a.recusado_em is null), '[]'::jsonb);
end $$;

create or replace function public.adm_dados_pedido(p_loja uuid, p_aceitar boolean) returns void
language plpgsql security definer set search_path = public as $$
declare a loja_alteracoes%rowtype;
begin
  perform _so_adm();
  select * into a from loja_alteracoes where loja = p_loja and recusado_em is null;
  if not found then raise exception 'Este pedido não está mais em aberto.'; end if;
  if not p_aceitar then update loja_alteracoes set recusado_em = now() where loja = p_loja; return; end if;
  if exists (select 1 from lojas where cnpj = a.cnpj and id <> p_loja) then raise exception 'Este CNPJ já está em outra loja do Circuito.'; end if;
  update lojas set cnpj = a.cnpj where id = p_loja and cnpj is distinct from a.cnpj;
  update lojas set nome = a.nome, responsavel = a.responsavel, email = a.email,
    sigla = upper(case when position(' ' in a.nome) > 0 then left(a.nome, 1) || substr(a.nome, position(' ' in a.nome) + 1, 1) else left(a.nome, 2) end)
  where id = p_loja;
  delete from loja_alteracoes where loja = p_loja;
end $$;

revoke execute on function public.loja_meus_dados(text), public.loja_dados_pedir(text, text, text, text, text), public.loja_dados_pedido_cancelar(text),
  public.adm_dados_pedidos(), public.adm_dados_pedido(uuid, boolean) from public, anon, authenticated;
grant execute on function public.loja_meus_dados(text), public.loja_dados_pedir(text, text, text, text, text), public.loja_dados_pedido_cancelar(text) to anon, authenticated;
grant execute on function public.adm_dados_pedidos(), public.adm_dados_pedido(uuid, boolean) to authenticated;
