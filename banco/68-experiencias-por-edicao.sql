-- =====================================================================
-- 68 - EXPERIÊNCIAS POR EDIÇÃO
-- Rode DEPOIS do 67.
-- O que faz:
--   1) Ao criar uma nova edição, as experiências das lojas da cidade são
--      guardadas junto com a edição que encerra, e o cadastro das lojas
--      fica em branco para elas cadastrarem as da nova edição.
--   2) Na consulta de uma edição encerrada, o painel mostra as
--      experiências daquela edição (lista, lojas e resultados).
--   3) Uma vez só, ao rodar: em cada cidade que já tem edição encerrada,
--      as experiências que estão hoje no cadastro das lojas são guardadas
--      na última edição encerrada e o cadastro fica em branco.
-- Nada é apagado: os textos saem do cadastro da loja e vão para o arquivo
--   da edição (tabela edicao_experiencias).
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public._ed_vista()') is null or to_regprocedure('public._so_plataforma()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes os scripts até o 67.';
  end if;
  for r in select * from (values
    ('adm_nova_edicao','e845c252e5c1e398b1c530e7668271a9','230be1c55a06891bdbd4637a152743a7'),
    ('adm_resultados','3b805ba704f634baf2c36c7338dd3d40','50eac0beea91ff0f85350a03144e3733'),
    ('painel_adm','6c7aa98c5488befbdc08ada79d412f31','29a18c230e49860b6589a2bdd0b1c44d'),
    ('adm_experiencias','f48531bb7f658ad0fd84c6f263468afd','ca584de1c64ed885504e2e80afd1b1d7'),
    ('adm_edicao','4de55427e7bd9c4dd1e168f11307d3f4','79a582ab229a2f7a4d0426fe3d368e03')
  ) t(nome, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome;
    if v is null or v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Confira se os scripts até o 67 já foram rodados e avise antes de seguir.', ruins; end if;
end $conf$;

-- arquivo das experiências de cada edição encerrada
create table if not exists public.edicao_experiencias (
  edicao bigint not null references public.edicoes(id) on delete cascade,
  loja uuid not null references public.lojas(id) on delete cascade,
  texto text not null,
  texto_es text,
  ok boolean not null default false,
  arquivada_em timestamptz not null default now(),
  primary key (edicao, loja)
);
alter table public.edicao_experiencias enable row level security;
revoke all on public.edicao_experiencias from public, anon, authenticated;
alter table public.edicoes add column if not exists exp_arquivadas boolean not null default false;

-- guarda as experiências da cidade na edição informada e deixa o cadastro das lojas em branco
create or replace function public._exp_arquivar(p_ed bigint) returns integer
language plpgsql security definer set search_path = public as $f$
declare v_cid text; n integer;
begin
  select cidade into v_cid from edicoes where id = p_ed;
  if v_cid is null then return 0; end if;
  insert into edicao_experiencias (edicao, loja, texto, texto_es, ok)
  select p_ed, l.id, l.experiencia, l.experiencia_es, l.experiencia_ok from lojas l
   where l.cidade = v_cid and nullif(trim(coalesce(l.experiencia, '')), '') is not null
  on conflict (edicao, loja) do nothing;
  get diagnostics n = row_count;
  update lojas set experiencia = null, experiencia_es = null, experiencia_ok = false
   where cidade = v_cid and (experiencia is not null or experiencia_es is not null or experiencia_ok);
  update edicoes set exp_arquivadas = true where id = p_ed;
  return n;
end $f$;
revoke all on function public._exp_arquivar(bigint) from public, anon, authenticated;

-- a experiência de uma loja na edição que o painel mostra: a do cadastro (edição atual) ou a guardada (edição encerrada)
create or replace function public._exp_texto(p_ed bigint, p_loja uuid) returns text
language sql stable security definer set search_path = public as $f$
  select case when p_ed is null or exists (select 1 from edicoes where id = p_ed and atual)
    then (select experiencia from lojas where id = p_loja)
    else (select texto from edicao_experiencias where edicao = p_ed and loja = p_loja) end
$f$;
create or replace function public._exp_tem(p_ed bigint, p_loja uuid) returns boolean
language sql stable security definer set search_path = public as $f$
  select case when p_ed is null or exists (select 1 from edicoes where id = p_ed and atual)
    then coalesce((select experiencia is not null and experiencia_ok from lojas where id = p_loja), false)
    else exists (select 1 from edicao_experiencias where edicao = p_ed and loja = p_loja and ok) end
$f$;
revoke all on function public._exp_texto(bigint, uuid) from public, anon, authenticated;
revoke all on function public._exp_tem(bigint, uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.adm_nova_edicao(p_nome text, p_d1 date, p_d2 date)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v edicoes%rowtype;
begin
  perform _so_adm();          -- a entidade organizadora cria as edições da sua cidade
  if length(trim(coalesce(p_nome, ''))) < 3 then raise exception 'Informe o nome da nova edição.'; end if;
  if p_d1 is null or p_d2 is null or p_d1 > p_d2 then raise exception 'Confira as datas: o primeiro dia vem antes do último.'; end if;
  select * into v from edicoes where atual and cidade = _cidade();   -- a nova edição herda as regras da anterior
  if v.id is not null then perform _exp_arquivar(v.id); end if;   -- as experiências ficam guardadas com a edição que encerra
  delete from leituras where edicao in (select id from edicoes where atual and cidade = _cidade());
  update edicoes set atual = false, encerrada_em = now() where atual and cidade = _cidade();
  insert into edicoes (nome, d1, d2, modo, atual, carimbos_por_cupom, visita_vale, limite_por_dia)
  values (trim(p_nome), p_d1, p_d2, 'fechado', true, coalesce(v.carimbos_por_cupom, 5), coalesce(v.visita_vale, true), coalesce(v.limite_por_dia, false));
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
      _exp_tem(v_ed, l.id) as tem_exp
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
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', _exp_texto(e.id, l.id), 'no_mapa', l.lat is not null,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_pend', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id and p.situacao = 'pendente'),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l where l.cidade = _cidade() and not l.teste), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', _v_nome(c.nome, c.termo_versao), 'whatsapp', _v_fone(c.whatsapp, c.termo_versao), 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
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
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', _v_nome(c.nome, c.termo_versao), 'whatsapp', _v_fone(c.whatsapp, c.termo_versao), 'em', q.criado_em) order by q.numero)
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

CREATE OR REPLACE FUNCTION public.adm_experiencias()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  e := _ed_vista();   -- em consulta de edição encerrada, mostra as experiências guardadas com ela
  if e.id is not null and not e.atual then
    return coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'experiencia', x.texto, 'experiencia_es', x.texto_es, 'ok', x.ok) order by x.ok, l.nome)
      from edicao_experiencias x join lojas l on l.id = x.loja where x.edicao = e.id and l.cidade = _cidade() and not l.teste), '[]'::jsonb);
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'experiencia', experiencia, 'experiencia_es', experiencia_es, 'ok', experiencia_ok) order by experiencia_ok, nome)
    from lojas where cidade = _cidade() and situacao <> 'desativada' and not teste and nullif(trim(coalesce(experiencia, '')), '') is not null), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_edicao(p_edicao bigint, p_o_que text, p_args jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  if not exists (select 1 from edicoes where id = p_edicao and cidade = _cidade()) then raise exception 'Edição não encontrada.'; end if;
  if p_o_que is null or p_o_que not in ('painel', 'resultados', 'crm', 'carimbos', 'experiencias') then raise exception 'Consulta desconhecida.'; end if;
  perform set_config('circuito.edicao_vista', p_edicao::text, true);
  p_args := coalesce(p_args, '{}'::jsonb);
  return case p_o_que
    when 'painel' then painel_adm()
    when 'resultados' then adm_resultados()
    when 'experiencias' then adm_experiencias()
    when 'crm' then adm_crm(p_args->>'p_busca', p_args->>'p_segmento', (p_args->>'p_loja')::uuid, (p_args->>'p_min')::integer)
    when 'carimbos' then adm_carimbos((p_args->>'p_loja')::uuid, p_args->>'p_tipo', (p_args->>'p_de')::date, (p_args->>'p_ate')::date, p_args->>'p_busca')
  end;
end $function$;

-- uma vez só: o que está hoje no cadastro das lojas pertence à última edição encerrada de cada cidade
do $retro$
declare r record; n integer;
begin
  for r in select c.cidade,
                  (select x.id from edicoes x where x.cidade = c.cidade and not x.atual order by coalesce(x.encerrada_em, x.criado_em) desc, x.id desc limit 1) as ult
             from (select distinct cidade from edicoes) c loop
    if r.ult is not null and not exists (select 1 from edicoes where id = r.ult and exp_arquivadas) then
      n := _exp_arquivar(r.ult);
      raise notice 'Cidade %: % experiências guardadas na edição encerrada %.', r.cidade, n, r.ult;
    end if;
  end loop;
  -- edições encerradas mais antigas não têm experiências próprias guardadas: ficam marcadas para não receberem as de outra edição
  update edicoes set exp_arquivadas = true where not atual and not exp_arquivadas;
end $retro$;

commit;

select 'Pronto: as experiências agora são guardadas com cada edição. Guardadas até agora: '
       || (select count(*) from edicao_experiencias) || '.' as resultado;
