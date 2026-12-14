-- =====================================================================
-- 72 - CONVITE DE ASSOCIAÇÃO E SELO DE LOJA ASSOCIADA
-- Rode DEPOIS do 71.
-- O que faz:
--   1) Convite: a loja que não é associada vê, no painel dela, um convite
--      da entidade com o botão "Quero me associar". O pedido aparece no
--      painel da organização, com o contato da loja.
--   2) Selo: o cliente vê "Associada" ao lado das lojas associadas, na
--      lista de lojas participantes.
--   Os dois começam DESLIGADOS. A organização liga cada um no painel,
--   em Lojas, e escreve o texto do convite.
-- Não muda nenhuma função que já existe: só cria coisas novas.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
begin
  if to_regprocedure('public.adm_lojas_classe()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 71-segmento-e-associacao.sql.';
  end if;
end $conf$;

create table if not exists public.associacao_config (
  cidade text primary key references public.cidades(id) on delete cascade,
  convite_ativo boolean not null default false,
  selo_ativo boolean not null default false,
  convite text,
  atualizado_em timestamptz not null default now()
);
alter table public.associacao_config enable row level security;
revoke all on public.associacao_config from public, anon, authenticated;

create table if not exists public.associacao_pedidos (
  id bigint generated always as identity primary key,
  loja uuid not null references public.lojas(id) on delete cascade,
  cidade text not null,
  situacao text not null default 'pedido' check (situacao in ('pedido', 'associou', 'descartado')),
  pedido_em timestamptz not null default now(),
  resolvido_em timestamptz
);
alter table public.associacao_pedidos enable row level security;
revoke all on public.associacao_pedidos from public, anon, authenticated;
create unique index if not exists associacao_pedidos_aberto on public.associacao_pedidos (loja) where situacao = 'pedido';
create index if not exists associacao_pedidos_cidade on public.associacao_pedidos (cidade, situacao);

-- nome da entidade da cidade, para os textos (sem cadastro, "a entidade")
create or replace function public._assoc_entidade(p_cidade text) returns text
language sql stable security definer set search_path = public as $f$
  select coalesce((select nullif(trim(coalesce(nome_fantasia, razao_social)), '') from entidades where cidade = p_cidade), 'a entidade')
$f$;
revoke all on function public._assoc_entidade(text) from public, anon, authenticated;

-- clientes que passaram pela loja na edição atual; se ainda não houver, na última edição com carimbos
create or replace function public._assoc_clientes(p_loja uuid) returns jsonb
language sql stable security definer set search_path = public as $f$
  select coalesce((
    select jsonb_build_object('edicao', e.nome, 'clientes', x.n)
      from (select k.edicao, count(distinct k.cliente) n from carimbos k join clientes c on c.id = k.cliente and not c.teste
             where k.loja = p_loja group by k.edicao) x
      join edicoes e on e.id = x.edicao
     order by e.atual desc, e.d1 desc limit 1), jsonb_build_object('edicao', null, 'clientes', 0))
$f$;
revoke all on function public._assoc_clientes(uuid) from public, anon, authenticated;

-- painel da loja: o convite (só quando ligado e a loja não é associada)
create or replace function public.loja_associacao(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare l lojas%rowtype := _loj(p_token); c associacao_config%rowtype; ped record;
begin
  select * into c from associacao_config where cidade = l.cidade;
  select situacao, pedido_em into ped from associacao_pedidos where loja = l.id order by id desc limit 1;
  return jsonb_build_object(
    'mostrar', coalesce(c.convite_ativo, false) and not l.associada,
    'associada', l.associada,
    'entidade', _assoc_entidade(l.cidade),
    'convite', c.convite,
    'pedido', case when ped.situacao is not null then jsonb_build_object('situacao', ped.situacao, 'em', ped.pedido_em) end,
    'resultado', _assoc_clientes(l.id));
end $f$;

create or replace function public.loja_associacao_pedir(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare l lojas%rowtype := _loj(p_token);
begin
  if l.associada then raise exception 'Sua loja já consta como associada.'; end if;
  if not coalesce((select convite_ativo from associacao_config where cidade = l.cidade), false) then
    raise exception 'O convite de associação não está aberto agora.';
  end if;
  if exists (select 1 from associacao_pedidos where loja = l.id and situacao = 'pedido') then
    raise exception 'Seu pedido já foi enviado. A entidade vai entrar em contato.';
  end if;
  if (select count(*) from associacao_pedidos where loja = l.id and pedido_em > now() - interval '1 day') >= 3 then
    raise exception 'Muitos pedidos em pouco tempo. Tente de novo amanhã.';
  end if;
  insert into associacao_pedidos (loja, cidade) values (l.id, l.cidade);
  return jsonb_build_object('situacao', 'pedido', 'entidade', _assoc_entidade(l.cidade));
end $f$;

-- cliente: quais lojas mostram o selo (só quando o selo está ligado na cidade)
create or replace function public.lojas_associadas() returns jsonb
language plpgsql stable security definer set search_path = public as $f$
declare v_cid text := _cidade();
begin
  if not coalesce((select selo_ativo from associacao_config where cidade = v_cid), false) then
    return jsonb_build_object('ativo', false, 'ids', '[]'::jsonb);
  end if;
  return jsonb_build_object('ativo', true, 'entidade', _assoc_entidade(v_cid),
    'ids', coalesce((select jsonb_agg(id) from lojas where cidade = v_cid and associada and situacao = 'ativa' and not teste), '[]'::jsonb));
end $f$;

-- organização: configuração e pedidos da cidade
create or replace function public.adm_associacao() returns jsonb
language plpgsql security definer set search_path = public as $f$
declare c associacao_config%rowtype;
begin
  perform _so_adm();
  select * into c from associacao_config where cidade = _cidade();
  return jsonb_build_object(
    'convite_ativo', coalesce(c.convite_ativo, false), 'selo_ativo', coalesce(c.selo_ativo, false), 'convite', c.convite,
    'entidade', _assoc_entidade(_cidade()),
    'pedidos', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'loja', l.nome, 'responsavel', l.responsavel, 'email', l.email, 'contato', l.contato,
                   'segmento', l.segmento, 'em', p.pedido_em, 'resultado', _assoc_clientes(l.id)) order by p.pedido_em)
                 from associacao_pedidos p join lojas l on l.id = p.loja where p.cidade = _cidade() and p.situacao = 'pedido'), '[]'::jsonb),
    'resolvidos', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'situacao', p.situacao, 'em', p.resolvido_em) order by p.resolvido_em desc)
                 from (select * from associacao_pedidos where cidade = _cidade() and situacao <> 'pedido' order by resolvido_em desc limit 10) p join lojas l on l.id = p.loja), '[]'::jsonb));
end $f$;

create or replace function public.adm_associacao_config(p_convite_ativo boolean, p_selo_ativo boolean, p_convite text) returns void
language plpgsql security definer set search_path = public as $f$
declare v_txt text := nullif(trim(coalesce(p_convite, '')), '');
begin
  perform _so_adm();
  if length(v_txt) > 600 then raise exception 'O texto do convite passou de 600 letras.'; end if;
  if coalesce(p_convite_ativo, false) and v_txt is null then raise exception 'Escreva o texto do convite antes de ligá-lo.'; end if;
  insert into associacao_config (cidade, convite_ativo, selo_ativo, convite, atualizado_em)
  values (_cidade(), coalesce(p_convite_ativo, false), coalesce(p_selo_ativo, false), v_txt, now())
  on conflict (cidade) do update set convite_ativo = excluded.convite_ativo, selo_ativo = excluded.selo_ativo, convite = excluded.convite, atualizado_em = now();
end $f$;

-- organização resolve um pedido: "associou" já marca a loja como associada
create or replace function public.adm_associacao_resolver(p_pedido bigint, p_situacao text) returns void
language plpgsql security definer set search_path = public as $f$
declare v_loja uuid;
begin
  perform _so_adm();
  if p_situacao not in ('associou', 'descartado') then raise exception 'Situação inválida.'; end if;
  update associacao_pedidos set situacao = p_situacao, resolvido_em = now()
   where id = p_pedido and cidade = _cidade() and situacao = 'pedido' returning loja into v_loja;
  if v_loja is null then raise exception 'Pedido não encontrado ou já resolvido.'; end if;
  if p_situacao = 'associou' then update lojas set associada = true where id = v_loja; end if;
end $f$;

revoke all on function public.loja_associacao(text) from public;
revoke all on function public.loja_associacao_pedir(text) from public;
revoke all on function public.lojas_associadas() from public;
grant execute on function public.loja_associacao(text) to anon, authenticated;
grant execute on function public.loja_associacao_pedir(text) to anon, authenticated;
grant execute on function public.lojas_associadas() to anon, authenticated;
revoke all on function public.adm_associacao() from public, anon;
revoke all on function public.adm_associacao_config(boolean, boolean, text) from public, anon;
revoke all on function public.adm_associacao_resolver(bigint, text) from public, anon;
grant execute on function public.adm_associacao() to authenticated;
grant execute on function public.adm_associacao_config(boolean, boolean, text) to authenticated;
grant execute on function public.adm_associacao_resolver(bigint, text) to authenticated;

commit;

select 'Pronto: convite de associação e selo instalados. Os dois começam desligados: ligue no painel, em Lojas.' as resultado;
