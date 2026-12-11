-- =====================================================================
-- 67 - OFERTA DE MÓDULOS NO PAINEL DA ENTIDADE
-- Rode DEPOIS do 66.
-- O que faz:
--   1. Cada módulo do catálogo ganha um texto de apresentação (chamada e
--      benefícios), que o painel da entidade mostra na tela inicial
--      quando a cidade ainda não contratou o módulo.
--   2. Registra quando a entidade clica em "Quero saber mais", para a
--      Visão geral mostrar quem pediu informações.
-- Não altera nenhuma função antiga. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
begin
  if to_regprocedure('public._modulo_ok(text,text)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes os scripts até o 66.';
  end if;
end $conf$;

alter table modulos add column if not exists chamada text not null default '';
alter table modulos add column if not exists beneficios text[] not null default '{}';

update modulos set
  chamada = 'A vitrine de ofertas das lojas da sua cidade, o ano inteiro',
  beneficios = array[
    'As lojas publicam ofertas com foto, preço anterior e preço novo',
    'O cliente acha a loja no mapa, chama no WhatsApp e reserva o produto',
    'Você acompanha visualizações, reservas e vendas de cada loja',
    'Campanhas com data marcada, como uma liquidação de verão ou o aniversário da cidade']
 where id = 'liquida';

create table if not exists modulos_interesse (
  id bigint generated always as identity primary key,
  cidade text not null references cidades(id),
  modulo text not null references modulos(id),
  usuario uuid,
  em timestamptz not null default now()
);
create index if not exists modulos_interesse_busca on modulos_interesse (cidade, modulo, em desc);
alter table modulos_interesse enable row level security;
revoke all on modulos_interesse from anon, authenticated;

create or replace function _modulos_json(p_cidade text) returns jsonb language sql stable security definer set search_path = public as $f$
  select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'nome', m.nome, 'descricao', m.descricao,
           'chamada', m.chamada, 'beneficios', to_jsonb(m.beneficios),
           'contratado', coalesce(k.ativo, false), 'desde', k.desde, 'ate', k.ate, 'valendo', _modulo_ok(p_cidade, m.id),
           'interesse_em', (select max(i.em) from modulos_interesse i where i.cidade = p_cidade and i.modulo = m.id)) order by m.ordem, m.nome), '[]'::jsonb)
    from modulos m left join modulos_cidade k on k.modulo = m.id and k.cidade = p_cidade
$f$;

-- a entidade pede informações sobre um módulo (no máximo um registro por dia, por cidade e módulo)
create or replace function adm_modulo_interesse(p_modulo text) returns void language plpgsql security definer set search_path = public as $f$
declare v_cid text;
begin
  perform _so_adm();
  v_cid := _cidade();
  if not exists (select 1 from modulos where id = p_modulo) then raise exception 'Módulo desconhecido.'; end if;
  if exists (select 1 from modulos_interesse where cidade = v_cid and modulo = p_modulo and em > now() - interval '1 day') then return; end if;
  insert into modulos_interesse (cidade, modulo, usuario) values (v_cid, p_modulo, auth.uid());
end $f$;

revoke all on function _modulos_json(text) from public, anon, authenticated;
revoke all on function adm_modulo_interesse(text) from public, anon;
grant execute on function adm_modulo_interesse(text) to authenticated;

commit;

select 'Pronto: oferta de módulos ativa. Módulos com apresentação: ' || coalesce((select string_agg(nome, ', ') from modulos where chamada <> ''), 'nenhum') as resultado;
