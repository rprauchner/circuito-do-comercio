-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Várias cidades · ETAPA 1 de 4: a base
--
-- Faz o banco conhecer "cidade", SEM mudar nada do que funciona hoje:
--   * cria a tabela de cidades (São Borja ativa; Itaqui cadastrada e
--     ainda desligada);
--   * marca cada loja, cada edição e cada pessoa da equipe com a sua
--     cidade. Tudo o que já existe fica em São Borja;
--   * cria o papel "organizador" (quem organiza UMA cidade), ao lado
--     de "adm" (a plataforma, todas as cidades) e "entidade".
--
-- Nenhuma função existente é alterada nesta etapa: o site continua
-- exatamente como está. Pode rodar mais de uma vez.
-- =====================================================================

create table if not exists public.cidades (
  id         text primary key check (id ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and length(id) between 2 and 40),
  nome       text not null,
  uf         text not null default 'RS' check (uf ~ '^[A-Z]{2}$'),
  entidades  text,                               -- quem apoia ou organiza, para os textos da cidade
  organizador_ve_contatos boolean not null default false,  -- o organizador da cidade vê nome e WhatsApp dos participantes dela?
  ativa      boolean not null default false,     -- desligada: a cidade ainda não aparece para o público
  criado_em  timestamptz not null default now()
);
alter table public.cidades enable row level security;   -- como as outras tabelas: só as funções leem

insert into public.cidades (id, nome, uf, entidades, organizador_ve_contatos, ativa)
values ('sao-borja', 'São Borja', 'RS', 'ACISB e Sindilojas', true, true)
on conflict (id) do nothing;
insert into public.cidades (id, nome, uf, entidades, organizador_ve_contatos, ativa)
values ('itaqui', 'Itaqui', 'RS', null, true, false)
on conflict (id) do nothing;

-- cada loja e cada edição pertencem a uma cidade; o que já existe é de São Borja
alter table public.lojas   add column if not exists cidade text not null default 'sao-borja' references public.cidades(id);
alter table public.edicoes add column if not exists cidade text not null default 'sao-borja' references public.cidades(id);
create index if not exists lojas_cidade_idx   on public.lojas(cidade);
create index if not exists edicoes_cidade_idx on public.edicoes(cidade);

-- equipe: cidade vazia = plataforma (vê todas); preenchida = só aquela cidade
alter table public.equipe add column if not exists cidade text references public.cidades(id);
alter table public.equipe drop constraint if exists equipe_papel_check;
alter table public.equipe add constraint equipe_papel_check check (papel in ('adm', 'organizador', 'entidade'));
alter table public.equipe drop constraint if exists equipe_cidade_do_papel;
alter table public.equipe add constraint equipe_cidade_do_papel
  check (papel <> 'organizador' or cidade is not null);    -- organizador sempre tem cidade
update public.equipe set cidade = 'sao-borja' where papel = 'entidade' and cidade is null;   -- as entidades de hoje são de São Borja

-- Qual cidade este pedido está vendo? O site manda o cabeçalho x-cidade (a pasta do endereço: /itaqui).
-- Sem cabeçalho, ou com cidade desconhecida, vale São Borja: é o que mantém o site atual funcionando igual.
create or replace function public._cidade() returns text
language plpgsql stable security definer set search_path = public as $$
declare h text;
begin
  begin
    h := lower(nullif(current_setting('request.headers', true), '')::json ->> 'x-cidade');
  exception when others then h := null;
  end;
  if h is not null and exists (select 1 from cidades where id = h) then return h; end if;
  return 'sao-borja';
end $$;
revoke execute on function public._cidade() from public, anon, authenticated;

select 'Etapa 1 instalada: ' || (select count(*) from public.cidades) || ' cidades, ' ||
       (select count(*) from public.lojas where cidade = 'sao-borja') || ' lojas em São Borja.' as resultado;
