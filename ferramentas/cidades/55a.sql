-- ---------- ETAPA 2, parte A: estrutura e funções centrais ----------

-- participação do cliente em cada cidade (o cadastro é um só; cada cidade vê só quem entrou nela)
create table if not exists public.cliente_cidades (
  cliente uuid not null references public.clientes(id) on delete cascade,
  cidade  text not null references public.cidades(id),
  desde   timestamptz not null default now(),
  primary key (cliente, cidade)
);
alter table public.cliente_cidades enable row level security;
create index if not exists cliente_cidades_cidade_idx on public.cliente_cidades(cidade);
insert into public.cliente_cidades (cliente, cidade, desde)
select id, 'sao-borja', criado_em from public.clientes on conflict do nothing;   -- quem já existe é de São Borja

-- recados da administração para as lojas: cada recado é de uma cidade
alter table public.recados add column if not exists cidade text not null default 'sao-borja' references public.cidades(id);

-- Qual cidade vale neste pedido, por ordem:
--   1) a que o próprio banco fixou (a cidade da loja que entrou, ou a do organizador);
--   2) a que o site pediu no cabeçalho x-cidade (a pasta do endereço);
--   3) São Borja.
create or replace function public._cidade() returns text
language plpgsql stable security definer set search_path = public as $$
declare h text;
begin
  h := nullif(current_setting('circuito.cidade', true), '');
  if h is not null then return h; end if;
  begin
    h := lower(nullif(current_setting('request.headers', true), '')::json ->> 'x-cidade');
  exception when others then h := null;
  end;
  if h is not null and exists (select 1 from cidades where id = h) then return h; end if;
  return 'sao-borja';
end $$;
revoke execute on function public._cidade() from public, anon, authenticated;

-- loja e edição novas nascem na cidade do pedido
alter table public.lojas   alter column cidade set default public._cidade();
alter table public.edicoes alter column cidade set default public._cidade();
alter table public.recados alter column cidade set default public._cidade();

-- uma edição atual POR CIDADE (antes: uma só no sistema)
drop index if exists public.edicoes_uma_atual;
create unique index if not exists edicoes_uma_atual_por_cidade on public.edicoes(cidade) where atual;

-- a loja que entra fixa a cidade dela: nada do que ela faz enxerga outra cidade
create or replace function public._loj(p_token text) returns lojas
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype;
begin
  select k.* into l from sessoes_loja s join lojas k on k.id = s.loja where s.token_hash = _hash(coalesce(p_token, ''));
  if not found then raise exception 'Sessão expirada. Entre de novo com CNPJ e senha.'; end if;
  perform set_config('circuito.cidade', l.cidade, true);
  return l;
end $$;

-- papel de quem entrou; quem pertence a uma cidade (organizador, entidade) fica preso a ela
create or replace function public._papel() returns text
language plpgsql security definer set search_path = public as $$
declare q equipe%rowtype;
begin
  select * into q from equipe where usuario = auth.uid();
  if not found then return null; end if;
  if q.cidade is not null then perform set_config('circuito.cidade', q.cidade, true); end if;
  return q.papel;
end $$;

-- administração: "adm" é a plataforma (vê a cidade que escolher); "organizador" só vê a cidade dele
create or replace function public._so_adm() returns void
language plpgsql security definer set search_path = public as $$
begin
  if _papel() not in ('adm', 'organizador') or _papel() is null then raise exception 'Acesso restrito à administração.'; end if;
end $$;

-- o que é só da plataforma (equipe, edições, dados de teste)
create or replace function public._so_plataforma() returns void
language plpgsql security definer set search_path = public as $$
begin
  if _papel() is distinct from 'adm' then raise exception 'Acesso restrito à administração da plataforma.'; end if;
end $$;
revoke execute on function public._so_plataforma() from public, anon, authenticated;
