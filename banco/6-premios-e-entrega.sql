-- =====================================================================
-- CIRCUITO DO COMÉRCIO · prêmios com vários vale-compras e entrega
-- Rode no SQL Editor DEPOIS do 5-vale-compras.sql (uma única vez).
--  * O adm monta os prêmios (1º, 2º, 3º…), cada um com uma quantidade
--    de vale-compras. O sorteio passa a ser por prêmio.
--  * O cliente vê a lista de prêmios e, se ganhar, o comprovante.
--  * A loja registra a entrega de cada vale-compras dela.
-- Sorteios feitos no modelo antigo (um por vale) são desfeitos.
-- =====================================================================

create table if not exists public.sorteios (
  id bigint generated always as identity primary key,
  edicao bigint not null references public.edicoes(id) on delete cascade,
  ordem int not null,
  qtd int not null,
  cupom bigint references public.cupons(id) on delete set null,
  sorteado_em timestamptz
);
alter table public.sorteios enable row level security;

alter table public.premios
  add column if not exists sorteio bigint references public.sorteios(id) on delete set null,
  add column if not exists entregue_em timestamptz;
update public.premios set cupom = null, sorteado_em = null where cupom is not null;

drop function if exists public.sortear(bigint);

-- ---------- funções internas ----------
create or replace function public._sorteios_json(p_ed bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'sorteado_em', s.sorteado_em,
           'qtd', (select count(*) from premios p where p.sorteio = s.id),
           'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
           'vales', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                     from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
           'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp) end) order by s.ordem), '[]'::jsonb)
  from sorteios s left join cupons q on q.id = s.cupom left join clientes c on c.id = q.cliente where s.edicao = p_ed
$$;

-- Distribui os vale-compras ainda sem prêmio: os de maior valor vão para os primeiros prêmios.
create or replace function public._distribuir(p_ed bigint) returns void
language plpgsql security definer set search_path = public as $$
declare s record; v_falta int;
begin
  for s in select id, qtd from sorteios where edicao = p_ed and cupom is null order by ordem loop
    v_falta := s.qtd - (select count(*) from premios where sorteio = s.id);
    if v_falta > 0 then
      update premios set sorteio = s.id where id in
        (select id from premios where edicao = p_ed and sorteio is null order by valor desc nulls last, id limit v_falta);
    end if;
  end loop;
end $$;

-- ---------- adm: prêmios ----------
create or replace function public.adm_sorteio_add(p_qtd int) returns void
language plpgsql security definer set search_path = public as $$
declare v_ed bigint; v_livres int;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  if p_qtd is null or p_qtd < 1 or p_qtd > 200 then raise exception 'Informe quantos vale-compras tem o prêmio.'; end if;
  select count(*) into v_livres from premios where edicao = v_ed and sorteio is null;
  if v_livres < p_qtd then raise exception 'Só há % vale-compras fora dos prêmios. Cadastre mais vales nas lojas ou diminua a quantidade.', v_livres; end if;
  insert into sorteios (edicao, ordem, qtd) values (v_ed, (select coalesce(max(ordem), 0) + 1 from sorteios where edicao = v_ed), p_qtd);
  perform _distribuir(v_ed);
end $$;

create or replace function public.adm_sorteio_del(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare s sorteios%rowtype;
begin
  perform _so_adm();
  select * into s from sorteios where id = p_id;
  if not found then return; end if;
  if s.cupom is not null then raise exception 'Este prêmio já foi sorteado e não pode ser removido.'; end if;
  delete from sorteios where id = p_id;
  update sorteios set ordem = ordem - 1 where edicao = s.edicao and ordem > s.ordem;
end $$;

-- Refaz a distribuição dos vales entre os prêmios ainda não sorteados.
create or replace function public.adm_sorteio_redistribuir() returns void
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  update premios set sorteio = null where edicao = v_ed and sorteio in (select id from sorteios where edicao = v_ed and cupom is null);
  perform _distribuir(v_ed);
end $$;

create or replace function public.adm_premio_del(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if exists (select 1 from premios p join sorteios s on s.id = p.sorteio where p.id = p_id and s.cupom is not null) then
    raise exception 'Este vale-compras faz parte de um prêmio já sorteado e não pode ser removido.';
  end if;
  delete from premios where id = p_id;
end $$;

create or replace function public.adm_zerar_edicao() returns void
language plpgsql security definer set search_path = public as $$
declare v bigint;
begin
  perform _so_adm();
  select id into v from edicoes where atual;
  update sorteios set cupom = null, sorteado_em = null where edicao = v;
  update premios set cupom = null, sorteado_em = null, entregue_em = null where edicao = v;
  delete from cupons where edicao = v;
  delete from carimbos where edicao = v;
  delete from leituras where edicao = v;
end $$;

create or replace function public.painel_adm() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'clientes', (select count(*) from clientes),
      'lojas_ativas', (select count(*) from lojas where situacao = 'ativa'),
      'lojas_pendentes', (select count(*) from lojas where situacao = 'pendente'),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'compras', (select count(*) from carimbos where edicao = e.id and tipo = 'compra'),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'leituras', (select count(*) from leituras where edicao = e.id),
      'demo', (select count(*) from clientes where demo) + (select count(*) from lojas where demo)),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
                 'situacao', l.situacao, 'demo', l.demo,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.id = p.loja), p.oferecido_por),
                 'sorteio_ordem', (select s.ordem from sorteios s where s.id = p.sorteio), 'entregue_em', p.entregue_em,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = (select s.cupom from sorteios s where s.id = p.sorteio)),
                 'numero', (select q.numero from cupons q where q.id = (select s.cupom from sorteios s where s.id = p.sorteio))) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id),
    'sem_premio', (select count(*) from premios p where p.edicao = e.id and p.sorteio is null),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null), 'lojas', (select count(*) from lojas where termo_em is not null)));
end $$;

-- ---------- entidade ----------
create or replace function public.painel_entidade() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'entidade', (select coalesce(entidade, 'Administração') from equipe where usuario = auth.uid()),
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'participantes', (select count(distinct cliente) from carimbos where edicao = e.id),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'lojas', (select count(*) from lojas where situacao = 'ativa')),
    'por_loja', coalesce((select jsonb_agg(jsonb_build_object('nome', t.nome, 'visitas', t.v, 'compras', t.c) order by t.v + t.c desc, t.nome)
                 from (select l.nome, count(k.id) filter (where k.tipo = 'visita') v, count(k.id) filter (where k.tipo = 'compra') c
                       from lojas l left join carimbos k on k.loja = l.id and k.edicao = e.id where l.situacao = 'ativa' group by l.id, l.nome) t), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero desc)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id));
end $$;

-- Sorteia um cupom para o prêmio inteiro. Quem já ganhou nesta edição fica fora.
create function public.sortear(p_sorteio bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype; s sorteios%rowtype; v_c bigint;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  perform pg_advisory_xact_lock(e.id);
  select * into s from sorteios where id = p_sorteio and edicao = e.id;
  if not found then raise exception 'Prêmio não encontrado.'; end if;
  if s.cupom is not null then raise exception 'Este prêmio já foi sorteado.'; end if;
  if not exists (select 1 from premios where sorteio = s.id) then raise exception 'Este prêmio ainda não tem vale-compras.'; end if;
  select q.id into v_c from cupons q
  where q.edicao = e.id and q.cliente not in (select q2.cliente from sorteios s2 join cupons q2 on q2.id = s2.cupom where s2.edicao = e.id)
  order by gen_random_uuid() limit 1;
  if v_c is null then raise exception 'Não há cupons disponíveis para sortear.'; end if;
  update sorteios set cupom = v_c, sorteado_em = now() where id = s.id;
  return (select jsonb_build_object('numero', q.numero, 'nome', c.nome, 'ordem', s.ordem) from cupons q join clientes c on c.id = q.cliente where q.id = v_c);
end $$;

-- ---------- cliente e loja ----------
create or replace function public.passaporte(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where cliente = c.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'cliente', jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp),
    'edicao', _ed_json(e),
    'carimbos', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'sigla', l.sigla, 'logo', l.logo, 'tipo', k.tipo, 'em', k.criado_em) order by k.criado_em, k.id)
                 from carimbos k join lojas l on l.id = k.loja where k.edicao = e.id and k.cliente = c.id), '[]'::jsonb),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'loja', l.nome) order by r.criado_em)
                 from leituras r join lojas l on l.id = r.loja where r.edicao = e.id and r.cliente = c.id), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'em', q.criado_em) order by q.numero)
                 from cupons q where q.edicao = e.id and q.cliente = c.id), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem,
                   'qtd', (select count(*) from premios p where p.sorteio = s.id),
                   'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
                   'sorteado', s.cupom is not null) order by s.ordem)
                 from sorteios s where s.edicao = e.id), '[]'::jsonb),
    'ganhos', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem, 'numero', q.numero, 'sorteado_em', s.sorteado_em,
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id)) order by s.ordem)
                 from sorteios s join cupons q on q.id = s.cupom where s.edicao = e.id and q.cliente = c.id), '[]'::jsonb));
end $$;

create or replace function public.painel_loja(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb),
    'entregas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'valor', p.valor, 'ordem', s.ordem, 'numero', q.numero, 'nome', c.nome, 'entregue_em', p.entregue_em)
                   order by (p.entregue_em is not null), s.ordem, p.id)
                 from premios p join sorteios s on s.id = p.sorteio join cupons q on q.id = s.cupom join clientes c on c.id = q.cliente
                 where p.loja = l.id and s.edicao = e.id), '[]'::jsonb));
end $$;

-- A loja marca (ou desmarca) a entrega de um vale-compras dela ao ganhador.
create or replace function public.registrar_entrega(p_token text, p_premio bigint, p_entregue boolean) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if not exists (select 1 from premios p join sorteios s on s.id = p.sorteio where p.id = p_premio and p.loja = l.id and s.cupom is not null) then
    raise exception 'Vale-compras não encontrado ou ainda não sorteado.';
  end if;
  update premios set entregue_em = case when coalesce(p_entregue, true) then now() else null end where id = p_premio;
end $$;

-- ---------- permissões ----------
revoke execute on function
  public._sorteios_json(bigint), public._distribuir(bigint),
  public.adm_sorteio_add(int), public.adm_sorteio_del(bigint), public.adm_sorteio_redistribuir(),
  public.sortear(bigint), public.registrar_entrega(text, bigint, boolean)
from public, anon, authenticated;
grant execute on function public.adm_sorteio_add(int), public.adm_sorteio_del(bigint), public.adm_sorteio_redistribuir(), public.sortear(bigint) to authenticated;
grant execute on function public.registrar_entrega(text, bigint, boolean) to anon, authenticated;
