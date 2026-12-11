-- =====================================================================
-- 65 - MÓDULOS POR CIDADE
-- Rode DEPOIS do 64.
-- O que faz: registra quais módulos extras cada cidade contratou (o
--   primeiro é a Liquida), com data de início e validade. Só a
--   administração da plataforma liga e desliga; a entidade apenas vê os
--   módulos da sua cidade. A Visão geral passa a mostrar os módulos.
-- Nesta etapa é só o registro: nada é bloqueado. A Liquida de São Borja
--   entra como contratada, para continuar como está.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
begin
  if to_regprocedure('public.adm_plataforma()') is null or to_regclass('public.historico') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes os scripts até o 64.';
  end if;
end $conf$;

-- catálogo: um módulo novo é uma linha nova aqui
create table if not exists modulos (
  id text primary key,
  nome text not null,
  descricao text not null default '',
  ordem int not null default 0
);
insert into modulos (id, nome, descricao, ordem)
values ('liquida', 'Liquida', 'Vitrine de ofertas das lojas da cidade.', 1)
on conflict (id) do update set nome = excluded.nome, descricao = excluded.descricao, ordem = excluded.ordem;

create table if not exists modulos_cidade (
  cidade text not null references cidades(id),
  modulo text not null references modulos(id),
  ativo boolean not null default true,
  desde date,
  ate date,
  atualizado_em timestamptz not null default now(),
  primary key (cidade, modulo)
);
alter table modulos enable row level security;
alter table modulos_cidade enable row level security;
revoke all on modulos, modulos_cidade from anon, authenticated;
drop trigger if exists historico on modulos_cidade;
create trigger historico after insert or update or delete on modulos_cidade for each row execute function _historico_linha();

-- a Liquida já funciona em São Borja: entra como contratada (só na primeira vez)
insert into modulos_cidade (cidade, modulo, ativo, desde)
select 'sao-borja', 'liquida', true, current_date
 where exists (select 1 from cidades where id = 'sao-borja')
on conflict do nothing;

-- o módulo está valendo para a cidade? (para as próximas etapas usarem)
create or replace function _modulo_ok(p_cidade text, p_modulo text) returns boolean language sql stable security definer set search_path = public as $f$
  select exists (select 1 from modulos_cidade k where k.cidade = p_cidade and k.modulo = p_modulo and k.ativo
                 and (k.ate is null or k.ate >= (now() at time zone 'America/Sao_Paulo')::date))
$f$;

create or replace function _modulos_json(p_cidade text) returns jsonb language sql stable security definer set search_path = public as $f$
  select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'nome', m.nome, 'descricao', m.descricao,
           'contratado', coalesce(k.ativo, false), 'desde', k.desde, 'ate', k.ate, 'valendo', _modulo_ok(p_cidade, m.id)) order by m.ordem, m.nome), '[]'::jsonb)
    from modulos m left join modulos_cidade k on k.modulo = m.id and k.cidade = p_cidade
$f$;

-- leitura: plataforma e a entidade da cidade
create or replace function adm_modulos() returns jsonb language plpgsql security definer set search_path = public as $f$
begin
  perform _so_adm();
  return jsonb_build_object('pode_editar', _papel() = 'adm', 'modulos', _modulos_json(_cidade()));
end $f$;

-- gravação: só a plataforma
create or replace function adm_modulo_salvar(p_modulo text, p_ativo boolean, p_desde date default null, p_ate date default null)
returns void language plpgsql security definer set search_path = public as $f$
declare v_cid text;
begin
  perform _so_plataforma();
  v_cid := _cidade();
  if not exists (select 1 from modulos where id = p_modulo) then raise exception 'Módulo desconhecido.'; end if;
  if p_ativo is null then raise exception 'Informe se o módulo está contratado.'; end if;
  if p_desde is not null and p_ate is not null and p_ate < p_desde then raise exception 'A validade termina depois da data de início.'; end if;
  insert into modulos_cidade (cidade, modulo, ativo, desde, ate) values (v_cid, p_modulo, p_ativo, coalesce(p_desde, case when p_ativo then current_date end), p_ate)
  on conflict (cidade, modulo) do update set ativo = excluded.ativo, desde = coalesce(p_desde, modulos_cidade.desde, excluded.desde), ate = p_ate, atualizado_em = now();
end $f$;

-- a Visão geral ganha os módulos de cada cidade
create or replace function adm_plataforma() returns jsonb language plpgsql security definer set search_path = public as $f$
begin
  perform _so_plataforma();
  return jsonb_build_object('cidades', coalesce((select jsonb_agg(jsonb_build_object(
      'id', c.id, 'nome', c.nome, 'uf', c.uf, 'ativa', c.ativa,
      'modulos', _modulos_json(c.id),
      'entidade', (select jsonb_build_object('nome', z.nome_fantasia, 'razao_social', z.razao_social, 'cnpj', z.cnpj,
                     'rep_nome', z.rep_nome, 'rep_cargo', z.rep_cargo, 'rep_whatsapp', z.rep_whatsapp,
                     'mandato_fim', z.mandato_fim, 'licenca_versao', z.licenca_versao, 'licenca_aceite_em', z.licenca_aceite_em,
                     'licenca_ate', z.licenca_ate, 'situacao', z.situacao, 'suspensa_em', z.suspensa_em)
                   from entidades z where z.cidade = c.id),
      'acessos', (select count(*) from equipe q where q.cidade = c.id and q.papel = 'organizador'),
      'lojas', (select count(*) from lojas l where l.cidade = c.id and l.situacao = 'ativa' and not l.teste),
      'lojas_pendentes', (select count(*) from lojas l where l.cidade = c.id and l.situacao = 'pendente' and not l.teste),
      'participantes', (select count(*) from cliente_cidades k join clientes x on x.id = k.cliente where k.cidade = c.id and not x.teste),
      'encerradas', (select count(*) from edicoes e where e.cidade = c.id and not e.atual),
      'edicao', (select jsonb_build_object('nome', e.nome, 'd1', e.d1, 'd2', e.d2, 'modo', e.modo, 'aberta', _aberta(e),
                     'circularam', (select count(distinct k.cliente) from carimbos k join clientes x on x.id = k.cliente where k.edicao = e.id and not x.teste),
                     'carimbos', (select count(*) from carimbos k join clientes x on x.id = k.cliente where k.edicao = e.id and not x.teste),
                     'compras', (select count(*) from carimbos k join clientes x on x.id = k.cliente where k.edicao = e.id and k.tipo = 'compra' and not x.teste),
                     'cupons', (select count(*) from cupons q join clientes x on x.id = q.cliente where q.edicao = e.id and not x.teste),
                     'premios', (select count(*) from sorteios s where s.edicao = e.id),
                     'sorteados', (select count(*) from sorteios s where s.edicao = e.id and s.cupom is not null))
                   from edicoes e where e.cidade = c.id and e.atual))
      order by (c.id <> 'sao-borja'), c.nome) from cidades c), '[]'::jsonb));
end $f$;

revoke all on function _modulo_ok(text, text), _modulos_json(text) from public, anon, authenticated;
revoke all on function adm_modulos(), adm_modulo_salvar(text, boolean, date, date), adm_plataforma() from public, anon;
grant execute on function adm_modulos(), adm_modulo_salvar(text, boolean, date, date), adm_plataforma() to authenticated;

commit;

select 'Pronto: módulos por cidade registrados. Módulos no catálogo: ' || (select string_agg(nome, ', ' order by ordem) from modulos) as resultado;
