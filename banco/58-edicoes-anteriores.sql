-- =====================================================================
-- 58 - EDIÇÕES ANTERIORES (consulta pelo painel)
-- Rode DEPOIS do 56 e do 57. O que faz: o painel de administração passa a
--   abrir uma edição encerrada para consulta: resultados, participantes,
--   relatórios, sorteio e ata. É somente leitura: nada da edição encerrada
--   pode ser alterado, e a edição atual não muda.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public.adm_regras(integer, boolean, boolean)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 56-regras-da-edicao.sql.';
  end if;
  for r in select * from (values
    ('adm_carimbos','p_loja uuid, p_tipo text, p_de date, p_ate date, p_busca text','500257f7eff51cd8d497a02e9597a7cc','612c7a376879f86f01bf1fbf0da436e3'),
    ('adm_crm','p_busca text, p_segmento text, p_loja uuid, p_min integer','34e484d690c8ea4c2d0170de4c2f377b','db641e27bd9457ddcfec701601690218'),
    ('adm_resultados','','5285427e82f5d2d0ae147f8bce40975e','3b805ba704f634baf2c36c7338dd3d40'),
    ('painel_adm','','507c181f8e1b9770305e3743e7180f83','fe7546353e6d5f6aee85471ed86decea')
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Confira se o 56 e o 57 já foram rodados e avise antes de seguir.', ruins; end if;
end $conf$;

-- a edição que o painel mostra: a atual da cidade ou, durante uma consulta, a encerrada escolhida
create or replace function public._ed_vista() returns public.edicoes
language plpgsql stable security definer set search_path = public as $$
declare e edicoes%rowtype; v text := nullif(current_setting('circuito.edicao_vista', true), '');
begin
  if v is not null then
    select * into e from edicoes where id = v::bigint and cidade = _cidade();
    if found then return e; end if;
  end if;
  select * into e from edicoes where atual and cidade = _cidade();
  return e;
end $$;
revoke execute on function public._ed_vista() from public, anon, authenticated;

-- porta única da consulta: confere quem chama e a cidade, e devolve a leitura pedida daquela edição
create or replace function public.adm_edicao(p_edicao bigint, p_o_que text, p_args jsonb default '{}'::jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if not exists (select 1 from edicoes where id = p_edicao and cidade = _cidade()) then raise exception 'Edição não encontrada.'; end if;
  if p_o_que is null or p_o_que not in ('painel', 'resultados', 'crm', 'carimbos') then raise exception 'Consulta desconhecida.'; end if;
  perform set_config('circuito.edicao_vista', p_edicao::text, true);
  p_args := coalesce(p_args, '{}'::jsonb);
  return case p_o_que
    when 'painel' then painel_adm()
    when 'resultados' then adm_resultados()
    when 'crm' then adm_crm(p_args->>'p_busca', p_args->>'p_segmento', (p_args->>'p_loja')::uuid, (p_args->>'p_min')::integer)
    when 'carimbos' then adm_carimbos((p_args->>'p_loja')::uuid, p_args->>'p_tipo', (p_args->>'p_de')::date, (p_args->>'p_ate')::date, p_args->>'p_busca')
  end;
end $$;
revoke execute on function public.adm_edicao(bigint, text, jsonb) from public, anon;
grant execute on function public.adm_edicao(bigint, text, jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.adm_carimbos(p_loja uuid, p_tipo text, p_de date, p_ate date, p_busca text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint;
begin
  perform _so_adm();
  v_ed := (_ed_vista()).id;   -- a edição atual ou, em consulta, uma encerrada
  return coalesce((select jsonb_agg(x.j) from (
    select jsonb_build_object('em', k.criado_em, 'cliente', c.nome, 'whatsapp', c.whatsapp, 'loja', l.nome, 'tipo', k.tipo) j
    from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja and l.cidade = _cidade()
    where k.edicao = v_ed and not c.teste and not l.teste
      and (p_loja is null or k.loja = p_loja)
      and (coalesce(p_tipo, '') = '' or k.tipo = p_tipo)
      and (p_de is null or (k.criado_em at time zone 'America/Sao_Paulo')::date >= p_de)
      and (p_ate is null or (k.criado_em at time zone 'America/Sao_Paulo')::date <= p_ate)
      and (coalesce(p_busca, '') = '' or c.nome ilike '%' || p_busca || '%')
    order by k.criado_em desc, k.id desc
    limit 5000) x), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_crm(p_busca text, p_segmento text, p_loja uuid, p_min integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint;
begin
  perform _so_adm();
  v_ed := (_ed_vista()).id;   -- a edição atual ou, em consulta, uma encerrada
  return coalesce((select jsonb_agg(x.j) from (
    select jsonb_build_object(
             'nome', b.nome, 'whatsapp', b.whatsapp, 'criado_em', b.criado_em, 'termo_em', b.termo_em,
             'visitas', b.visitas, 'compras', b.compras, 'carimbos', b.carimbos, 'cupons', b.cupons,
             'ultimo', b.ultimo, 'lojas', b.lojas, 'lojas_compra', b.lojas_compra, 'premio', b.premio) j,
           b.nome
    from (
      select c.id, c.nome, c.whatsapp, c.criado_em, c.termo_em,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'visita') visitas,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra') compras,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id) carimbos,
        (select count(*) from cupons q where q.edicao = v_ed and q.cliente = c.id) cupons,
        (select max(k.criado_em) from carimbos k where k.edicao = v_ed and k.cliente = c.id) ultimo,
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja and l.cidade = _cidade() where k.edicao = v_ed and k.cliente = c.id) lojas,
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja and l.cidade = _cidade() where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra') lojas_compra,
        (select min(s.ordem) from sorteios s join cupons q on q.id = s.cupom where s.edicao = v_ed and q.cliente = c.id) premio
      from clientes c where not c.teste and c.id in (select cliente from cliente_cidades where cidade = _cidade())
        and (coalesce(p_busca, '') = ''
             or c.nome ilike '%' || p_busca || '%'
             or (length(regexp_replace(coalesce(p_busca, ''), '\D', '', 'g')) >= 3 and c.whatsapp like '%' || regexp_replace(p_busca, '\D', '', 'g') || '%'))
        and (p_loja is null or exists (select 1 from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.loja = p_loja))
    ) b
    where (p_min is null or b.carimbos >= p_min)
      and (coalesce(p_segmento, '') = ''
           or (p_segmento = 'compra' and b.compras > 0)
           or (p_segmento = 'so_visita' and b.visitas > 0 and b.compras = 0)
           or (p_segmento = 'com_cupom' and b.cupons > 0)
           or (p_segmento = 'premiado' and b.premio is not null))
    order by b.nome
    limit 5000) x), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_resultados()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint; r jsonb;
begin
  perform _so_adm();
  v_ed := (_ed_vista()).id;   -- a edição atual ou, em consulta, uma encerrada

  with base as (            -- carimbos da edição, sem testes, no horário de Brasília
    select k.cliente, k.loja, k.tipo, (k.criado_em at time zone 'America/Sao_Paulo') as t, coalesce(c.pais, 'BR') as pais
    from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja and l.cidade = _cidade()
    where k.edicao = v_ed and not c.teste and not l.teste),
  cli as (select * from clientes where not teste and id in (select cliente from cliente_cidades where cidade = _cidade())),
  por_cli as (select cliente, count(distinct loja) as lojas, count(distinct t::date) as dias from base group by cliente),
  por_loja as (
    select l.id, l.nome,
      count(*) filter (where b.tipo = 'visita') as visitas, count(*) filter (where b.tipo = 'compra') as compras, count(distinct b.cliente) as clientes,
      exists (select 1 from premios p where p.loja = l.id and p.edicao = v_ed) as tem_item,
      (l.experiencia is not null and l.experiencia_ok) as tem_exp
    from lojas l left join base b on b.loja = l.id
    where l.cidade = _cidade() and l.situacao = 'ativa' and not l.teste group by l.id)
  select jsonb_build_object(
    'edicao', (select jsonb_build_object('nome', nome, 'd1', d1, 'd2', d2) from edicoes where id = v_ed),
    'funil', jsonb_build_object(
      'cadastrados', (select count(*) from cli),
      'carimbaram', (select count(*) from por_cli),
      'compraram', (select count(distinct cliente) from base where tipo = 'compra'),
      'com_cupom', (select count(distinct u.cliente) from cupons u join cli c on c.id = u.cliente where u.edicao = v_ed),
      'cupons', (select count(*) from cupons u join cli c on c.id = u.cliente where u.edicao = v_ed)),
    'totais', jsonb_build_object(
      'visitas', (select count(*) from base where tipo = 'visita'), 'compras', (select count(*) from base where tipo = 'compra'),
      'lojas_ativas', (select count(*) from por_loja), 'lojas_com_carimbo', (select count(*) from por_loja where clientes > 0),
      'media_lojas', (select round(avg(lojas), 1) from por_cli), 'voltaram', (select count(*) from por_cli where dias > 1),
      'publicidade', (select count(*) from cli where publicidade)),
    'dias', coalesce((select jsonb_agg(x order by x ->> 'dia') from (
        select jsonb_build_object('dia', t::date, 'clientes', count(distinct cliente), 'lojas', count(distinct loja),
          'visitas', count(*) filter (where tipo = 'visita'), 'compras', count(*) filter (where tipo = 'compra')) x from base group by t::date) q), '[]'::jsonb),
    'horas', coalesce((select jsonb_agg(x order by x ->> 'dia', (x ->> 'hora')::int) from (
        select jsonb_build_object('dia', t::date, 'hora', extract(hour from t)::int,
          'visitas', count(*) filter (where tipo = 'visita'), 'compras', count(*) filter (where tipo = 'compra')) x from base group by t::date, extract(hour from t)) q), '[]'::jsonb),
    'lojas_por_cliente', coalesce((select jsonb_agg(jsonb_build_object('faixa', f, 'clientes', n) order by o) from (
        select case when lojas >= 10 then '10 ou mais' when lojas >= 5 then '5 a 9' else lojas::text end as f, min(lojas) as o, count(*) as n from por_cli group by 1) q), '[]'::jsonb),
    'origem', coalesce((select jsonb_agg(x order by x ->> 'pais' desc) from (
        select jsonb_build_object('pais', g.pais, 'cadastrados', g.n, 'participaram', g.part,
          'visitas', (select count(*) from base b where b.pais = g.pais and b.tipo = 'visita'),
          'compras', (select count(*) from base b where b.pais = g.pais and b.tipo = 'compra')) x
        from (select coalesce(c.pais, 'BR') as pais, count(*) as n, count(*) filter (where exists (select 1 from por_cli p where p.cliente = c.id)) as part
              from cli c group by 1) g) q), '[]'::jsonb),
    'cadastros', coalesce((select jsonb_agg(jsonb_build_object('dia', d, 'n', n) order by d) from (
        select (criado_em at time zone 'America/Sao_Paulo')::date as d, count(*) as n from cli group by 1) q), '[]'::jsonb),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'visitas', visitas, 'compras', compras, 'clientes', clientes, 'tem_item', tem_item, 'tem_exp', tem_exp)
        order by clientes desc, nome) from por_loja), '[]'::jsonb),
    'pares', coalesce((select jsonb_agg(jsonb_build_object('a', a, 'b', b, 'clientes', n) order by n desc, a, b) from (
        select la.nome as a, lb.nome as b, count(*) as n
        from (select distinct cliente, loja from base) x join (select distinct cliente, loja from base) y on y.cliente = x.cliente and y.loja > x.loja
          join lojas la on la.id = x.loja and la.cidade = _cidade() join lojas lb on lb.id = y.loja and lb.cidade = _cidade()
        group by la.nome, lb.nome having count(*) >= 2 order by n desc, la.nome, lb.nome limit 12) q), '[]'::jsonb)
  ) into r;
  return r;
end $function$;

CREATE OR REPLACE FUNCTION public.painel_adm()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  e := _ed_vista();   -- a edição atual ou, em consulta, uma encerrada
  return jsonb_build_object(
    'eu', jsonb_build_object('papel', _papel(), 'cidade', _cidade()),
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'clientes', (select count(*) from clientes where not teste and id in (select cliente from cliente_cidades where cidade = _cidade())),
      'lojas_ativas', (select count(*) from lojas where cidade = _cidade() and situacao = 'ativa' and not teste),
      'lojas_pendentes', (select count(*) from lojas where cidade = _cidade() and situacao = 'pendente' and not teste),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'compras', (select count(*) from carimbos where edicao = e.id and tipo = 'compra'),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'leituras', (select count(*) from leituras where edicao = e.id),
      'demo', (select count(*) from clientes where demo and not teste) + (select count(*) from lojas where cidade = _cidade() and demo and not teste)),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
                 'situacao', l.situacao, 'demo', l.demo,
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'no_mapa', l.lat is not null,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_pend', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id and p.situacao = 'pendente'),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l where l.cidade = _cidade() and not l.teste), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id and (coalesce(e.visita_vale, true) or k.tipo = 'compra')),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c where not c.teste and c.id in (select cliente from cliente_cidades where cidade = _cidade())), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor, 'situacao', p.situacao,
                 'novo_nome', p.novo_nome, 'novo_valor', p.novo_valor, 'alteracao_em', p.alteracao_em,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.cidade = _cidade() and l.id = p.loja), p.oferecido_por),
                 'sorteio_ordem', (select s.ordem from sorteios s where s.id = p.sorteio), 'entregue_em', p.entregue_em,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = (select s.cupom from sorteios s where s.id = p.sorteio)),
                 'numero', (select q.numero from cupons q where q.id = (select s.cupom from sorteios s where s.id = p.sorteio))) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id),
    'sem_premio', (select count(*) from premios p where p.edicao = e.id and p.sorteio is null and p.situacao = 'aceito'),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario where q.cidade = _cidade() or (q.cidade is null and _papel() = 'adm')), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual and x.cidade = _cidade()), '[]'::jsonb),
    'consulta', coalesce(not e.atual, false),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste and id in (select cliente from cliente_cidades where cidade = _cidade())),
                                  'lojas', (select count(*) from lojas where cidade = _cidade() and termo_em is not null and not teste)));
end $function$;

commit;

select 'Pronto: ' || (select count(*) from public.edicoes where not atual) || ' edições encerradas disponíveis para consulta no painel.' as resultado;
