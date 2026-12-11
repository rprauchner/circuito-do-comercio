-- =====================================================================
-- HOMOLOGAÇÃO · PARTE 4 de 4
-- Monta o banco de TESTES (um projeto Supabase separado do real).
-- NUNCA rode no projeto real. Rode as partes em ordem: 1, 2, 3, 4.
-- Contém, nesta ordem: 55-cidades-papeis.sql, 56-regras-da-edicao.sql, 57-isolamento-entre-cidades.sql, 58-edicoes-anteriores.sql, 59-freio-por-conexao.sql, 60-historico-do-adm.sql
-- =====================================================================


-- >>>>>>>>>> 55-cidades-papeis.sql
-- =====================================================================
-- 55 - PAPÉIS POR CIDADE (organizador) E TELAS
-- Rode DEPOIS do 54. O que faz: cadastro de organizador de cidade, lista de
--   cidades para a plataforma, e os painéis passam a dizer de que cidade são
--   (o site usa isso para levar cada um ao endereço certo).
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regclass('public.cidades') is null or to_regclass('public.cliente_cidades') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 54-cidades.sql.';
  end if;
  for r in select * from (values
    ('entidades_do_sorteio','','6442a8480c33172324cfe0863b4d77a8','b364736485a2a9a2ed1a67076527d32f'),
    ('painel_adm','','6ec859a48d590d1508772a5d48f14242','3b23f0cd0e68dc543634ec64b44792fe'),
    ('painel_entidade','','28aeac57f3424030ca4614256fdf61d4','47a8090de996780d840c552d251413d9'),
    ('painel_loja','p_token text','aba31d3cab2d648cd9607749df083dab','795087d14a26cac2f48f4a5002a9648e')
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

-- quem pode cadastrar um organizador: só a plataforma. O organizador cuida de UMA cidade e,
-- por ser também a entidade dela, abre o painel da entidade e faz o sorteio.
create or replace function public.adm_organizador_add(p_email text, p_cidade text, p_entidade text) returns void
language plpgsql security definer set search_path = public as $$
declare v uuid; v_c text := lower(trim(coalesce(p_cidade, '')));
begin
  perform _so_plataforma();
  if not exists (select 1 from cidades where id = v_c) then raise exception 'Cidade não encontrada.'; end if;
  select id into v from auth.users where lower(email) = lower(trim(coalesce(p_email, '')));
  if v is null then raise exception 'Usuário não encontrado. Crie-o antes no Supabase, em Authentication > Users.'; end if;
  if length(trim(coalesce(p_entidade, ''))) < 2 then raise exception 'Informe o nome da entidade organizadora.'; end if;
  if exists (select 1 from equipe where usuario = v and papel = 'adm') then raise exception 'Este usuário já é administrador da plataforma.'; end if;
  insert into equipe (usuario, papel, entidade, cidade) values (v, 'organizador', trim(p_entidade), v_c)
  on conflict (usuario) do update set papel = 'organizador', entidade = excluded.entidade, cidade = excluded.cidade;
end $$;
revoke execute on function public.adm_organizador_add(text, text, text) from public, anon;
grant execute on function public.adm_organizador_add(text, text, text) to authenticated;

-- lista das cidades para a plataforma, com um resumo de cada uma
create or replace function public.adm_cidades() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_plataforma();
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', c.id, 'nome', c.nome, 'uf', c.uf, 'entidades', c.entidades, 'ativa', c.ativa,
      'lojas', (select count(*) from lojas l where l.cidade = c.id and l.situacao = 'ativa' and not l.teste and not l.demo),
      'participantes', (select count(*) from cliente_cidades k join clientes x on x.id = k.cliente where k.cidade = c.id and not x.teste and not x.demo),
      'edicao', (select e.nome from edicoes e where e.cidade = c.id and e.atual),
      'organizadores', (select count(*) from equipe q where q.cidade = c.id and q.papel = 'organizador')) order by (c.id <> 'sao-borja'), c.nome)
    from cidades c), '[]'::jsonb);
end $$;
revoke execute on function public.adm_cidades() from public, anon;
grant execute on function public.adm_cidades() to authenticated;

-- liga ou desliga uma cidade (só marca; quem decide publicar a pasta do site é a plataforma)
create or replace function public.adm_cidade_ativa(p_id text, p_ativa boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_plataforma();
  if p_id = 'sao-borja' and not coalesce(p_ativa, false) then raise exception 'São Borja não pode ser desligada.'; end if;
  update cidades set ativa = coalesce(p_ativa, false) where id = p_id;
  if not found then raise exception 'Cidade não encontrada.'; end if;
end $$;
revoke execute on function public.adm_cidade_ativa(text, boolean) from public, anon;
grant execute on function public.adm_cidade_ativa(text, boolean) to authenticated;

CREATE OR REPLACE FUNCTION public.entidades_do_sorteio()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  return coalesce((select jsonb_agg(n order by lower(n)) from (
    select distinct trim(entidade) as n from equipe where papel <> 'adm' and cidade = _cidade() and coalesce(trim(entidade), '') <> '') x), '[]'::jsonb);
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
  select * into e from edicoes where atual and cidade = _cidade();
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
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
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
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual and x.cidade = _cidade()), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste and id in (select cliente from cliente_cidades where cidade = _cidade())),
                                  'lojas', (select count(*) from lojas where cidade = _cidade() and termo_em is not null and not teste)));
end $function$;

CREATE OR REPLACE FUNCTION public.painel_entidade()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual and cidade = _cidade();
  return jsonb_build_object(
    'cidade', _cidade(),
    'entidade', (select coalesce(entidade, 'Administração') from equipe where usuario = auth.uid()),
    'edicao', jsonb_build_object('nome', e.nome),
    'cupons_total', (select count(*) from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id and not c.teste),
    'sorteios', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'sorteado_em', s.sorteado_em,
                   'qtd', (select count(*) from premios p where p.sorteio = s.id),
                   'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
                   'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome) end) order by s.ordem)
                 from sorteios s left join cupons q on q.id = s.cupom left join clientes c on c.id = q.cliente where s.edicao = e.id), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.painel_loja(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual and cidade = _cidade();
  delete from leituras where loja = l.id and criado_em < now() - interval '10 minutes';
  return jsonb_build_object(
    'cidade', l.cidade,
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao,
                               'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'experiencia_ok', l.experiencia_ok, 'lat', l.lat, 'lng', l.lng),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb),
    'entregas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'valor', p.valor, 'premio', p.nome, 'ordem', s.ordem, 'numero', q.numero, 'nome', c.nome, 'entregue_em', p.entregue_em)
                   order by (p.entregue_em is not null), s.ordem, p.id)
                 from premios p join sorteios s on s.id = p.sorteio join cupons q on q.id = s.cupom join clientes c on c.id = q.cliente
                 where p.loja = l.id and s.edicao = e.id), '[]'::jsonb),
    'ofertas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'valor', p.valor, 'situacao', p.situacao,
                   'novo_nome', p.novo_nome, 'novo_valor', p.novo_valor, 'alteracao_em', p.alteracao_em, 'sorteado', exists (select 1 from sorteios s where s.id = p.sorteio and s.cupom is not null),
                   'ordem', (select s.ordem from sorteios s where s.id = p.sorteio)) order by p.id)
                 from premios p where p.edicao = e.id and p.loja = l.id), '[]'::jsonb));
end $function$;

commit;

select 'Pronto: papéis por cidade instalados. Cidades: ' || (select string_agg(nome, ', ' order by (id <> 'sao-borja'), nome) from public.cidades) as resultado;


-- >>>>>>>>>> 56-regras-da-edicao.sql
-- =====================================================================
-- 56 - REGRAS DA EDIÇÃO (ajustáveis pelo painel de administração)
-- Rode DEPOIS do 55. O que faz: cada edição passa a guardar as suas regras:
--   quantos carimbos formam um cupom, se a visita sem compra vale carimbo
--   e se o limite por loja é por edição ou por dia.
-- O padrão é a regra de hoje (5 carimbos, visita vale, limite por edição):
--   nada muda em São Borja enquanto você não alterar na tela
--   "Regras da edição" do painel. As regras travam no primeiro carimbo.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regclass('public.cidades') is null or to_regprocedure('public.adm_cidades()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes os scripts 54-cidades.sql e 55-cidades-papeis.sql.';
  end if;
  for r in select * from (values
    ('_cupom','p_edicao bigint, p_cliente uuid','26c37ee7e93b3edc6f5476a96e0706dd','a18ec93937cc9c08eb1a36ce426a8e78'),
    ('_ed_json','e edicoes','7b7f445184292a8bf336210a2cfd62c4','c4a21dac92b1d53d2a6da5afdf8b5e58'),
    ('pedir_carimbo','p_token text, p_codigo text','d1dea57a72884d09ce99d4ec5b4f0d3f','43d1d0e72daede26c4a31046467c72e0'),
    ('confirmar_leitura','p_token text, p_id bigint, p_tipo text','b48e86c660dad132b5787ba3e11d597a','b0800018734d0a5337e2f512ed4a0782'),
    ('painel_loja','p_token text','795087d14a26cac2f48f4a5002a9648e','5ab6006e337176f0aac4bf89ad7eecac'),
    ('painel_adm','','3b23f0cd0e68dc543634ec64b44792fe','507c181f8e1b9770305e3743e7180f83'),
    ('adm_nova_edicao','p_nome text, p_d1 date, p_d2 date','3000810a9571f0fa4bd7ec61bb96c9b5','dff482ac7b3ed4e94fceb63b9859a9f5')
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

-- ---------- as regras ficam na edição (cada cidade tem a sua edição, logo as suas regras) ----------
alter table public.edicoes add column if not exists carimbos_por_cupom integer not null default 5;
alter table public.edicoes add column if not exists visita_vale boolean not null default true;
alter table public.edicoes add column if not exists limite_por_dia boolean not null default false;
do $ck$
begin
  if not exists (select 1 from pg_constraint where conrelid = 'public.edicoes'::regclass and conname = 'edicoes_carimbos_por_cupom_ck') then
    alter table public.edicoes add constraint edicoes_carimbos_por_cupom_ck check (carimbos_por_cupom between 3 and 10);
  end if;
end $ck$;

-- ---------- carimbo: "período" vazio = vale para a edição inteira; com data = vale para aquele dia ----------
-- A trava contra carimbo repetido continua no banco: um de cada tipo por cliente, loja e período.
alter table public.carimbos add column if not exists periodo text not null default '';
do $ix$
declare c text;
begin
  if to_regclass('public.carimbos_um_por_periodo') is null then
    create unique index carimbos_um_por_periodo on public.carimbos (edicao, cliente, loja, tipo, periodo);
  end if;
  for c in
    select k.conname from pg_constraint k
     where k.conrelid = 'public.carimbos'::regclass and k.contype = 'u'
       and (select array_agg(a.attname::text order by a.attname::text) from unnest(k.conkey) x
              join pg_attribute a on a.attrelid = k.conrelid and a.attnum = x) = array['cliente', 'edicao', 'loja', 'tipo']
  loop
    execute format('alter table public.carimbos drop constraint %I', c);
  end loop;
end $ix$;

-- o período em que o limite por loja se aplica agora, conforme a regra da edição
create or replace function public._periodo(e public.edicoes) returns text
language sql stable set search_path = public as $$
  select case when e.limite_por_dia then to_char(now() at time zone 'America/Sao_Paulo', 'YYYY-MM-DD') else '' end
$$;
revoke execute on function public._periodo(public.edicoes) from public, anon, authenticated;

-- ---------- o adm da plataforma define as regras; depois do primeiro carimbo, ficam travadas ----------
create or replace function public.adm_regras(p_por_cupom integer, p_visita_vale boolean, p_limite_dia boolean) returns void
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  perform _so_plataforma();
  select * into e from edicoes where atual and cidade = _cidade();
  if not found then raise exception 'Esta cidade ainda não tem edição. Crie a edição antes de definir as regras.'; end if;
  if p_por_cupom is null or p_por_cupom < 3 or p_por_cupom > 10 then raise exception 'Os carimbos para um cupom ficam entre 3 e 10.'; end if;
  if p_visita_vale is null or p_limite_dia is null then raise exception 'Informe todas as regras.'; end if;
  if exists (select 1 from carimbos where edicao = e.id) then
    raise exception 'Esta edição já tem carimbos. As regras só mudam antes do primeiro carimbo.';
  end if;
  update edicoes set carimbos_por_cupom = p_por_cupom, visita_vale = p_visita_vale, limite_por_dia = p_limite_dia where id = e.id;
end $$;
revoke execute on function public.adm_regras(integer, boolean, boolean) from public, anon;
grant execute on function public.adm_regras(integer, boolean, boolean) to authenticated;

-- A cada N carimbos que contam (N é a regra da edição), gera um cupom numerado.
create or replace function public._cupom(p_edicao bigint, p_cliente uuid) returns void
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype; n int; q int;
begin
  select * into e from edicoes where id = p_edicao;
  -- carimbos que contam: todos, ou só os de compra quando a visita não vale carimbo
  select count(*) into n from carimbos where edicao = p_edicao and cliente = p_cliente and (e.visita_vale or tipo = 'compra');
  select count(*) into q from cupons where edicao = p_edicao and cliente = p_cliente;
  if n / e.carimbos_por_cupom > q then
    insert into cupons (edicao, numero, cliente)
    values (p_edicao, (select coalesce(max(numero), 0) + 1 from cupons where edicao = p_edicao), p_cliente);
  end if;
end $$;

-- a edição que vai para o site, agora com as regras (o passaporte, a loja e o adm leem daqui)
create or replace function public._ed_json(e edicoes) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object('id', e.id, 'nome', e.nome, 'd1', e.d1, 'd2', e.d2, 'modo', e.modo, 'aberta', public._aberta(e),
    'hora_abre', to_char(e.hora_abre, 'HH24:MI'), 'hora_fecha', to_char(e.hora_fecha, 'HH24:MI'),
    'por_cupom', e.carimbos_por_cupom, 'visita_vale', e.visita_vale, 'limite_dia', e.limite_por_dia)
$$;

CREATE OR REPLACE FUNCTION public.pedir_carimbo(p_token text, p_codigo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype; l lojas%rowtype; n int; v_ult timestamptz; v_falta int;
begin
  if c.teste then raise exception 'Este passaporte é de teste: ele não carimba no Circuito.'; end if;
  perform set_config('circuito.cidade', coalesce((select cidade from lojas where codigo = upper(trim(coalesce(p_codigo, '')))), _cidade()), true);
  select * into e from edicoes where atual and cidade = _cidade();
  if not _aberta(e) then raise exception 'Os carimbos só são liberados nos dias do Circuito.'; end if;
  select * into l from lojas where codigo = upper(trim(coalesce(p_codigo, '')));
  if not found then raise exception 'QR Code ou código de loja não reconhecido.'; end if;
  if l.teste then raise exception 'Esta é uma loja de teste: ela não carimba o passaporte.'; end if;
  if l.situacao <> 'ativa' then raise exception 'Esta loja não está participando desta edição.'; end if;
  -- limite por loja: na edição inteira ou, se a regra da edição disser, por dia
  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id and periodo = _periodo(e);
  if n >= 2 then
    raise exception '%', case when e.visita_vale then 'Você já tem os dois carimbos desta loja' else 'Você já tem o carimbo desta loja' end
                      || case when e.limite_por_dia then ' hoje.' else '.' end;
  end if;

  perform pg_advisory_xact_lock(hashtext('pedir:' || c.id::text));      -- dois pedidos ao mesmo tempo entram em fila
  -- pedir de novo na MESMA loja (o cliente releu o QR) não conta para o freio
  select max(criado_em) into v_ult from leitura_log where cliente = c.id and edicao = e.id and loja <> l.id;
  if v_ult is not null and v_ult > now() - interval '60 seconds'
     and not exists (select 1 from leitura_log where cliente = c.id and edicao = e.id and loja = l.id and criado_em > now() - interval '5 minutes') then
    v_falta := greatest(1, ceil(extract(epoch from (v_ult + interval '60 seconds' - now())))::int);
    raise exception 'Aguarde % segundos para pedir carimbo em outra loja.', v_falta;
  end if;
  if (select count(distinct loja) from leitura_log where cliente = c.id and edicao = e.id and criado_em > now() - interval '1 hour' and loja <> l.id) >= 20 then
    raise exception 'Muitos pedidos de carimbo em pouco tempo. Tente de novo mais tarde.';
  end if;

  insert into leitura_log (edicao, cliente, loja) values (e.id, c.id, l.id);
  insert into leituras (edicao, cliente, loja) values (e.id, c.id, l.id)
  on conflict (edicao, cliente, loja) do update set criado_em = now();
  return jsonb_build_object('loja', l.nome);
end $function$;

CREATE OR REPLACE FUNCTION public.confirmar_leitura(p_token text, p_id bigint, p_tipo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype; r leituras%rowtype; v_vis boolean; v_com boolean; v_n int := 0;
begin
  if l.situacao <> 'ativa' then raise exception 'Sua loja não está ativa nesta edição.'; end if;
  select * into e from edicoes where atual and cidade = _cidade();
  if not _aberta_confirma(e) then raise exception 'Carimbos bloqueados. A administração libera nos dias e horários do Circuito.'; end if;
  if p_tipo not in ('visita', 'compra') then raise exception 'Tipo de carimbo inválido.'; end if;
  perform pg_advisory_xact_lock(e.id);
  select * into r from leituras where id = p_id and loja = l.id and edicao = e.id;
  if not found then raise exception 'Leitura não encontrada. Ela pode ter sido cancelada.'; end if;
  v_vis := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'visita' and periodo = _periodo(e));
  v_com := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'compra' and periodo = _periodo(e));
  if p_tipo = 'visita' and v_vis then raise exception 'Este cliente já tem o carimbo de visita desta loja.'; end if;
  if p_tipo = 'compra' and v_com then raise exception 'A compra deste cliente já foi carimbada.'; end if;
  if not v_vis then
    insert into carimbos (edicao, cliente, loja, tipo, periodo) values (e.id, r.cliente, l.id, 'visita', _periodo(e));
    perform _cupom(e.id, r.cliente);
    if e.visita_vale then v_n := v_n + 1; end if;   -- visita que não vale carimbo fica só registrada
  end if;
  if p_tipo = 'compra' then
    insert into carimbos (edicao, cliente, loja, tipo, periodo) values (e.id, r.cliente, l.id, 'compra', _periodo(e));
    perform _cupom(e.id, r.cliente); v_n := v_n + 1;
  end if;
  delete from leituras where id = r.id;
  return jsonb_build_object('carimbos', v_n, 'cliente', (select nome from clientes where id = r.cliente));
end $function$;

CREATE OR REPLACE FUNCTION public.painel_loja(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual and cidade = _cidade();
  delete from leituras where loja = l.id and criado_em < now() - interval '10 minutes';
  return jsonb_build_object(
    'cidade', l.cidade,
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao,
                               'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'experiencia_ok', l.experiencia_ok, 'lat', l.lat, 'lng', l.lng),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita' and k.periodo = _periodo(e))) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb),
    'entregas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'valor', p.valor, 'premio', p.nome, 'ordem', s.ordem, 'numero', q.numero, 'nome', c.nome, 'entregue_em', p.entregue_em)
                   order by (p.entregue_em is not null), s.ordem, p.id)
                 from premios p join sorteios s on s.id = p.sorteio join cupons q on q.id = s.cupom join clientes c on c.id = q.cliente
                 where p.loja = l.id and s.edicao = e.id), '[]'::jsonb),
    'ofertas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'valor', p.valor, 'situacao', p.situacao,
                   'novo_nome', p.novo_nome, 'novo_valor', p.novo_valor, 'alteracao_em', p.alteracao_em, 'sorteado', exists (select 1 from sorteios s where s.id = p.sorteio and s.cupom is not null),
                   'ordem', (select s.ordem from sorteios s where s.id = p.sorteio)) order by p.id)
                 from premios p where p.edicao = e.id and p.loja = l.id), '[]'::jsonb));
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
  select * into e from edicoes where atual and cidade = _cidade();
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
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual and x.cidade = _cidade()), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste and id in (select cliente from cliente_cidades where cidade = _cidade())),
                                  'lojas', (select count(*) from lojas where cidade = _cidade() and termo_em is not null and not teste)));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_nova_edicao(p_nome text, p_d1 date, p_d2 date)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v edicoes%rowtype;
begin
  perform _so_plataforma();
  if length(trim(coalesce(p_nome, ''))) < 3 then raise exception 'Informe o nome da nova edição.'; end if;
  if p_d1 is null or p_d2 is null or p_d1 > p_d2 then raise exception 'Confira as datas: o primeiro dia vem antes do último.'; end if;
  select * into v from edicoes where atual and cidade = _cidade();   -- a nova edição herda as regras da anterior
  delete from leituras where edicao in (select id from edicoes where atual and cidade = _cidade());
  update edicoes set atual = false, encerrada_em = now() where atual and cidade = _cidade();
  insert into edicoes (nome, d1, d2, modo, atual, carimbos_por_cupom, visita_vale, limite_por_dia)
  values (trim(p_nome), p_d1, p_d2, 'fechado', true, coalesce(v.carimbos_por_cupom, 5), coalesce(v.visita_vale, true), coalesce(v.limite_por_dia, false));
end $function$;

commit;

select 'Pronto: regras por edição instaladas. ' || coalesce((select string_agg(c.nome || ': ' || e.carimbos_por_cupom || ' carimbos por cupom, visita '
         || case when e.visita_vale then 'vale carimbo' else 'não vale carimbo' end || ', limite por ' || case when e.limite_por_dia then 'dia' else 'edição' end,
         ' · ' order by (c.id <> 'sao-borja'), c.nome)
       from public.edicoes e join public.cidades c on c.id = e.cidade where e.atual), 'Nenhuma cidade tem edição atual.') as resultado;


-- >>>>>>>>>> 57-isolamento-entre-cidades.sql
-- =====================================================================
-- 57 - ISOLAMENTO ENTRE CIDADES (reforço)
-- Rode DEPOIS do 54. Corrige pontos que o 54 deixou passar: funções do
--   painel de administração que recebem o código de uma loja, item, recado
--   ou prêmio passam a conferir se ele é da cidade do painel; a aba
--   Resultados lista só as lojas da cidade; Recados mostra só as conversas
--   das lojas da cidade.
-- Para São Borja, com um único administrador, nada muda na prática.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regclass('public.cidades') is null or to_regprocedure('public._so_plataforma()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 54-cidades.sql.';
  end if;
  for r in select * from (values
    ('adm_conversa','p_loja uuid','876530cf5901aa54d51616ec95d90076','1788d8ac5100eb7ee65223083d62e50b'),
    ('adm_dados_pedido','p_loja uuid, p_aceitar boolean','4441644277c09bdeeba957318601839f','af109fdf7d72e21abb58ba0a8c52af55'),
    ('adm_experiencia_es_salvar','p_loja uuid, p_texto text','ed01bad09686bc73548a4dacdc6f7644','19c3be1f87e5348922f63d6880ed84b5'),
    ('adm_experiencia_remover','p_loja uuid','bba839dcab034f23967dcee0a58b7089','2356c0ef2f65420a58e2e5e5e136b648'),
    ('adm_experiencia_salvar','p_loja uuid, p_texto text, p_texto_es text','e4aa94cf84ec9322e34e736a992b8004','9bd29dcf483b058a4f5c812ff35cb56d'),
    ('adm_loja_situacao','p_id uuid, p_situacao text','a1a53868f125bcf99946991ad6ef87b3','3dce061fc79437a347bfdc00a65ff276'),
    ('adm_premio_alteracao','p_id bigint, p_aceitar boolean','04482b7bfb1a9f5faa5afb6126b15055','cc0e70a56864e61991fbd43050bf7bc0'),
    ('adm_premio_del','p_id bigint','50e3eb4f04591a75d45bb042460fa541','943180512ac01bcb510ff5b6422837e0'),
    ('adm_recado_arquivar','p_id bigint','22a887e0f05c11ade1b457e6a16c4bb3','5ca9df59c6d1d3ab64d06f4d36304d16'),
    ('adm_recados','','74c4d205b8cebea32d1befccf0b3e049','36e442595cefd12972301fe75cd5f401'),
    ('adm_recados_novas','','ea5f188b995a66c24d5d18abfdcd26b8','a0ee72c94895fba9e31898d15ebcff2a'),
    ('adm_resultados','','4c073d29b8ca0441d9a338ebabc230a8','5285427e82f5d2d0ae147f8bce40975e'),
    ('adm_senha_pedido_ignorar','p_loja uuid','e5b6f1300e054ceb29cf6f8afc256e87','e8e87bcf67f42527a9e089bd72b53473'),
    ('adm_sorteio_ata','p_sorteio bigint','395e6bc3c85fe7e358ebf204ecc0d6a8','2737eb5ffc06ba6d581b92990c588c6f'),
    ('adm_sorteio_del','p_id bigint','9d7ef34f4f21596ceea6bbca8381a186','d6cf1971c5f11618782dfa4b522fbbd2')
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

CREATE OR REPLACE FUNCTION public.adm_conversa(p_loja uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja and cidade = _cidade()) then raise exception 'Loja não encontrada.'; end if;
  update loja_mensagens set lida_em = now() where loja = p_loja and de = 'loja' and lida_em is null;
  return _conversa_json(p_loja);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_dados_pedido(p_loja uuid, p_aceitar boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare a loja_alteracoes%rowtype;
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja and cidade = _cidade()) then raise exception 'Loja não encontrada.'; end if;
  select * into a from loja_alteracoes where loja = p_loja and recusado_em is null;
  if not found then raise exception 'Este pedido não está mais em aberto.'; end if;
  if not p_aceitar then update loja_alteracoes set recusado_em = now() where loja = p_loja; return; end if;
  if exists (select 1 from lojas where cidade = _cidade() and cnpj = a.cnpj and id <> p_loja) then raise exception 'Este CNPJ já está em outra loja do Circuito.'; end if;
  update lojas set cnpj = a.cnpj where id = p_loja and cnpj is distinct from a.cnpj;
  update lojas set nome = a.nome, responsavel = a.responsavel, email = a.email,
    sigla = upper(case when position(' ' in a.nome) > 0 then left(a.nome, 1) || substr(a.nome, position(' ' in a.nome) + 1, 1) else left(a.nome, 2) end)
  where id = p_loja;
  delete from loja_alteracoes where loja = p_loja;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_experiencia_es_salvar(p_loja uuid, p_texto text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v text := nullif(trim(coalesce(p_texto, '')), '');
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja and cidade = _cidade()) then raise exception 'Loja não encontrada.'; end if;
  if length(v) > 300 then raise exception 'Use até 300 caracteres.'; end if;
  update lojas set experiencia_es = v where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_experiencia_remover(p_loja uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja and cidade = _cidade()) then raise exception 'Loja não encontrada.'; end if;
  update lojas set experiencia = null, experiencia_es = null, experiencia_ok = false where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_experiencia_salvar(p_loja uuid, p_texto text, p_texto_es text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v text := nullif(trim(coalesce(p_texto, '')), ''); v_es text := nullif(trim(coalesce(p_texto_es, '')), '');
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja and cidade = _cidade()) then raise exception 'Loja não encontrada.'; end if;
  if v is null then raise exception 'Escreva a experiência, ou use Remover.'; end if;
  if length(v) > 300 or length(v_es) > 300 then raise exception 'Use até 300 caracteres.'; end if;
  update lojas set experiencia = v, experiencia_es = v_es, experiencia_ok = true where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_loja_situacao(p_id uuid, p_situacao text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_id and cidade = _cidade()) then raise exception 'Loja não encontrada.'; end if;
  if p_situacao not in ('ativa', 'desativada') then raise exception 'Situação inválida.'; end if;
  update lojas set situacao = p_situacao where id = p_id;
  if p_situacao <> 'ativa' then delete from leituras where loja = p_id; end if;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_premio_alteracao(p_id bigint, p_aceitar boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare p premios%rowtype;
begin
  perform _so_adm();
  if not exists (select 1 from premios zp join edicoes ze on ze.id = zp.edicao where zp.id = p_id and ze.cidade = _cidade()) then raise exception 'Item não encontrado.'; end if;
  select * into p from premios where id = p_id and alteracao_em is not null;
  if not found then raise exception 'Não há alteração pedida para este item.'; end if;
  if coalesce(p_aceitar, false) then
    if exists (select 1 from sorteios s where s.id = p.sorteio and s.cupom is not null) then raise exception 'Este item já foi sorteado e não pode mais ser alterado.'; end if;
    update premios set nome = novo_nome, valor = novo_valor, novo_nome = null, novo_valor = null, alteracao_em = null where id = p_id;
  else
    update premios set novo_nome = null, novo_valor = null, alteracao_em = null where id = p_id;
  end if;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_premio_del(p_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  if not exists (select 1 from premios zp join edicoes ze on ze.id = zp.edicao where zp.id = p_id and ze.cidade = _cidade()) then raise exception 'Item não encontrado.'; end if;
  if exists (select 1 from premios p join sorteios s on s.id = p.sorteio where p.id = p_id and s.cupom is not null) then
    raise exception 'Este vale-compras faz parte de um prêmio já sorteado e não pode ser removido.';
  end if;
  delete from premios where id = p_id;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_recado_arquivar(p_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  if not exists (select 1 from recados where id = p_id and cidade = _cidade()) then raise exception 'Recado não encontrado.'; end if;
  update recados set arquivado_em = now() where id = p_id and arquivado_em is null;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_recados()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return jsonb_build_object(
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome) order by l.nome) from lojas l where l.cidade = _cidade() and l.situacao <> 'desativada' and not l.teste), '[]'::jsonb),
    'recados', coalesce((select jsonb_agg(x order by x_id desc) from (
        select r.id x_id, jsonb_build_object('id', r.id, 'em', r.criado_em, 'titulo', r.titulo, 'texto', r.texto, 'importante', r.importante,
                 'loja', (select nome from lojas where cidade = _cidade() and id = r.loja),
                 'alvo', (select count(*) from lojas l where l.cidade = _cidade() and l.situacao = 'ativa' and not l.teste and (r.loja is null or l.id = r.loja)),
                 'lidos', (select count(*) from recado_leituras k join lojas l on l.id = k.loja and l.cidade = _cidade() where k.recado = r.id and l.situacao = 'ativa' and not l.teste),
                 'faltam', coalesce((select jsonb_agg(l.nome order by l.nome) from lojas l where l.cidade = _cidade() and l.situacao = 'ativa' and not l.teste and (r.loja is null or l.id = r.loja)
                                      and not exists (select 1 from recado_leituras k where k.recado = r.id and k.loja = l.id)), '[]'::jsonb)) x
        from recados r where r.cidade = _cidade() and r.arquivado_em is null order by r.id desc limit 30) t), '[]'::jsonb),
    'conversas', coalesce((select jsonb_agg(jsonb_build_object('loja', l.id, 'nome', l.nome, 'ultima', u.texto, 'ultima_em', u.criado_em, 'de', u.de,
                 'nao_lidas', (select count(*) from loja_mensagens m where m.loja = l.id and m.de = 'loja' and m.lida_em is null)) order by u.criado_em desc)
        from lojas l join lateral (select * from loja_mensagens m where m.loja = l.id order by m.id desc limit 1) u on true where l.cidade = _cidade()), '[]'::jsonb),
    'novas', (select count(*) from loja_mensagens m join lojas l on l.id = m.loja and l.cidade = _cidade() where m.de = 'loja' and m.lida_em is null));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_recados_novas()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return (select count(*) from loja_mensagens m join lojas l on l.id = m.loja and l.cidade = _cidade() where m.de = 'loja' and m.lida_em is null);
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
  select id into v_ed from edicoes where atual and cidade = _cidade();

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

CREATE OR REPLACE FUNCTION public.adm_senha_pedido_ignorar(p_loja uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja and cidade = _cidade()) then raise exception 'Loja não encontrada.'; end if;
  delete from loja_senha_pedidos where loja = p_loja;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_sorteio_ata(p_sorteio bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare a sorteio_atas%rowtype;
begin
  perform _so_adm();
  if not exists (select 1 from sorteios zs join edicoes ze on ze.id = zs.edicao where zs.id = p_sorteio and ze.cidade = _cidade()) then return null; end if;
  select * into a from sorteio_atas where sorteio = p_sorteio order by id desc limit 1;
  if not found then return null; end if;
  return to_jsonb(a) - 'por' || jsonb_build_object(
    'em_utc', to_char(a.em at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
    'atas_do_premio', (select count(*) from sorteio_atas where sorteio = p_sorteio),
    'vigente', exists (select 1 from sorteios s join cupons q on q.id = s.cupom where s.id = a.sorteio and q.numero = a.cupom_numero));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_sorteio_del(p_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare s sorteios%rowtype;
begin
  perform _so_adm();
  if not exists (select 1 from sorteios zs join edicoes ze on ze.id = zs.edicao where zs.id = p_id and ze.cidade = _cidade()) then return; end if;
  select * into s from sorteios where id = p_id;
  if not found then return; end if;
  if s.cupom is not null then raise exception 'Este prêmio já foi sorteado e não pode ser removido.'; end if;
  delete from sorteios where id = p_id;
  update sorteios set ordem = ordem - 1 where edicao = s.edicao and ordem > s.ordem;
end $function$;

commit;

select 'Pronto: 15 funções do painel agora conferem a cidade.' as resultado;


-- >>>>>>>>>> 58-edicoes-anteriores.sql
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


-- >>>>>>>>>> 59-freio-por-conexao.sql
-- =====================================================================
-- 59 - FREIO POR CONEXÃO (proteção contra abuso)
-- Rode DEPOIS do 58.
-- O que faz: limita quantas vezes a mesma conexão de internet pode tentar
--   entrar, se cadastrar ou pedir senha num intervalo de tempo. Soma-se aos
--   limites por conta que já existiam (5 erros de senha = 15 min de espera).
--     entrar como cliente ........ 30 em 15 min
--     entrar como loja ........... 20 em 15 min
--     entrar como funcionário .... 20 em 15 min
--     cliente esqueci a senha .... 10 por hora
--     loja pede nova senha ....... 10 por hora
--     cadastro de cliente ........ 40 por hora
--     cadastro de loja ........... 10 por hora
-- Os limites são folgados de propósito: várias pessoas podem sair pela
--   mesma conexão (rede do celular, wi-fi da loja).
-- Não guarda o endereço de internet: só um resumo cifrado, apagado em 1 dia.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public.adm_edicao(bigint,text,jsonb)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 58-edicoes-anteriores.sql.';
  end if;
  for r in select * from (values
    ('cadastrar_cliente','p_nome text, p_whatsapp text, p_senha text, p_termo text, p_cpf text, p_pais text, p_publicidade boolean','e8a72afca1b2cbb6bb96fd5ab3306720','7dd7ff68ce1caef69bfe09fee38e1f0f'),
    ('cadastrar_loja','p_nome text, p_cnpj text, p_responsavel text, p_email text, p_senha text, p_logo text, p_termo text, p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision','91f89b0d8b814851e59b48738c7ace55','fc93014a8da6bbb6db6c3d37b0593ccd'),
    ('cliente_redefinir_senha','p_whatsapp text, p_doc text, p_senha text','e92235f63d5e1f548c5c431972cfa641','a702f82c40f874457a279c9f96bf6c6d'),
    ('entrar_cliente','p_whatsapp text, p_senha text','2c88b11b66322d35e95880ce757496df','b5ed79a73bd9a6f12235e30ee00f6cf9'),
    ('entrar_funcionario','p_cnpj text, p_codigo text','4f7e6849ca937280d29daf86fc7ed7a8','a18e06c98d1dd80c451adc0fb112b189'),
    ('entrar_loja','p_cnpj text, p_senha text','a16b8e8402078b96920a072fa4871bf2','157bedaa74af04e600a33c297a02e4bc'),
    ('loja_pedir_senha','p_cnpj text','ab03f0bdbcb9c5087092776e8732f406','bb519f4bd6f030c499d0bc0b2defc0f5')
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

create table if not exists freio_conexao (
  id bigint generated always as identity primary key,
  acao text not null,
  conexao text not null,           -- resumo cifrado do endereço, nunca o endereço
  fonte text not null,             -- de qual cabeçalho veio (para conferência)
  criado_em timestamptz not null default now()
);
create index if not exists freio_conexao_busca on freio_conexao (acao, conexao, criado_em);
alter table freio_conexao enable row level security;
revoke all on freio_conexao from anon, authenticated;

-- Resumo da conexão de quem chamou. Sem cabeçalho (SQL Editor, testes): devolve nulo e não freia.
create or replace function _conexao(out conexao text, out fonte text)
language plpgsql stable security definer set search_path = public as $f$
declare h json; v text; x text[];
begin
  begin h := nullif(current_setting('request.headers', true), '')::json;
  exception when others then h := null; end;
  if h is null then return; end if;
  if nullif(trim(h->>'cf-connecting-ip'), '') is not null then v := trim(h->>'cf-connecting-ip'); fonte := 'cf';
  elsif nullif(trim(h->>'x-real-ip'), '') is not null then v := trim(h->>'x-real-ip'); fonte := 'real';
  elsif nullif(trim(h->>'x-forwarded-for'), '') is not null then
    x := regexp_split_to_array(h->>'x-forwarded-for', '\s*,\s*');
    v := x[array_length(x, 1)]; fonte := 'xff';          -- o último foi posto pelo servidor, não pelo navegador
  end if;
  if v is null then fonte := null; return; end if;
  conexao := _hash(coalesce((select valor from segredos where chave = 'cpf_pepper'), '') || '|conexao|' || v);
end $f$;

-- true = pode seguir (e conta a tentativa); false = passou do limite.
create or replace function _freio(p_acao text, p_max int, p_janela interval)
returns boolean language plpgsql security definer set search_path = public as $f$
declare k record;
begin
  select * into k from _conexao();
  if k.conexao is null then return true; end if;
  perform pg_advisory_xact_lock(hashtext('freio:' || p_acao || k.conexao));
  if (select count(*) from freio_conexao where acao = p_acao and conexao = k.conexao and criado_em > now() - p_janela) >= p_max then
    return false;
  end if;
  insert into freio_conexao (acao, conexao, fonte) values (p_acao, k.conexao, k.fonte);
  if random() < 0.02 then delete from freio_conexao where criado_em < now() - interval '1 day'; end if;
  return true;
end $f$;
revoke all on function _conexao(), _freio(text, int, interval) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.cadastrar_cliente(p_nome text, p_whatsapp text, p_senha text, p_termo text, p_cpf text, p_pais text DEFAULT 'BR'::text, p_publicidade boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_pais text := upper(coalesce(nullif(trim(p_pais), ''), 'BR'));
        v_fone text := _fone(p_whatsapp); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_id uuid;
        v_doc text := regexp_replace(coalesce(p_cpf, ''), '[^0-9]', '', 'g');
        v_codigo text; v_es boolean := v_pais = 'AR'; v_pub boolean := coalesce(p_publicidade, false);
begin
  if not _freio('cadastrar_cliente', 40, interval '1 hour') then raise exception 'Muitas tentativas. Tente de novo em uma hora.'; end if;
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
end $function$;

CREATE OR REPLACE FUNCTION public.cadastrar_loja(p_nome text, p_cnpj text, p_responsavel text, p_email text, p_senha text, p_logo text, p_termo text, p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_nome text := trim(coalesce(p_nome, '')); v_cnpj text := _cnpj(p_cnpj); v_mail text := lower(trim(coalesce(p_email, '')));
        v_sal text := replace(gen_random_uuid()::text, '-', ''); v_cod text; v_sig text; v_id uuid;
begin
  if not _freio('cadastrar_loja', 10, interval '1 hour') then raise exception 'Muitas tentativas. Tente de novo em uma hora.'; end if;
  if length(v_nome) < 3 then raise exception 'Informe o nome da loja.'; end if;
  if length(v_cnpj) <> 14 then raise exception 'O CNPJ precisa ter 14 caracteres.'; end if;
  if length(trim(coalesce(p_responsavel, ''))) < 3 then raise exception 'Informe o responsável.'; end if;
  if v_mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'Informe um e-mail de contato válido.'; end if;
  if length(trim(coalesce(p_endereco, ''))) < 5 then raise exception 'Informe o endereço da loja.'; end if;
  if length(trim(coalesce(p_horario, ''))) < 3 then raise exception 'Informe o horário de funcionamento.'; end if;
  if length(regexp_replace(coalesce(p_contato, ''), '[^0-9]', '', 'g')) < 8 then raise exception 'Informe um telefone de contato da loja.'; end if;
  if not _pos_ok(p_lat, p_lng) then raise exception 'Posição no mapa inválida.'; end if;
  if length(coalesce(p_senha, '')) < 6 then raise exception 'A senha precisa ter pelo menos 6 caracteres.'; end if;
  if coalesce(p_logo, '') not like 'data:image/%' or length(p_logo) > 80000 then raise exception 'Envie o logotipo da loja.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if exists (select 1 from lojas where cnpj = v_cnpj) then raise exception 'Este CNPJ já está cadastrado. Use a opção "Entrar".'; end if;
  v_sig := upper(case when position(' ' in v_nome) > 0 then left(v_nome, 1) || substr(v_nome, position(' ' in v_nome) + 1, 1) else left(v_nome, 2) end);
  loop
    v_cod := upper(substr(md5(gen_random_uuid()::text), 1, 5));
    exit when not exists (select 1 from lojas where codigo = v_cod);
  end loop;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, logo, situacao, sal, senha_hash, termo_versao, termo_em, endereco, horario, contato, lat, lng)
  values (v_cod, v_nome, v_sig, v_cnpj, trim(p_responsavel), v_mail, p_logo, 'pendente', v_sal, _hash(v_sal || p_senha), p_termo, now(),
          trim(p_endereco), trim(p_horario), trim(p_contato), p_lat, p_lng)
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao_loja(v_id));
end $function$;

CREATE OR REPLACE FUNCTION public.cliente_redefinir_senha(p_whatsapp text, p_doc text, p_senha text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_fone text := _fone(p_whatsapp); v_doc text := regexp_replace(coalesce(p_doc, ''), '[^0-9]', '', 'g');
        c clientes%rowtype; v_sal text := replace(gen_random_uuid()::text, '-', ''); v_ok boolean := false;
begin
  if not _freio('cliente_redefinir_senha', 10, interval '1 hour') then return jsonb_build_object('erro', 'Muitas tentativas. Tente de novo em uma hora.'); end if;
  if length(v_fone) < 10 or length(v_doc) < 7 then return jsonb_build_object('erro', 'WhatsApp ou documento não conferem.'); end if;
  if coalesce(p_senha, '') !~ '^[0-9]{6}$' then return jsonb_build_object('erro', 'A senha precisa ter 6 números.'); end if;
  if (select count(*) from senha_tentativas where tipo = 'cliente_esqueci' and chave = v_fone and criado_em > now() - interval '1 hour') >= 3 then
    return jsonb_build_object('erro', 'Muitas tentativas. Tente de novo em uma hora.');
  end if;
  select * into c from clientes where whatsapp = v_fone;
  if found and c.cpf_codigo is not null and not c.teste then
    v_ok := c.cpf_codigo = case when c.pais = 'AR' then _dni_codigo(v_doc) else _cpf_codigo(v_doc) end;
  end if;
  insert into senha_tentativas (tipo, chave, ok, alvo) values ('cliente_esqueci', v_fone, v_ok, case when v_ok then c.id end);
  if not v_ok then return jsonb_build_object('erro', 'WhatsApp ou documento não conferem.'); end if;
  if exists (select 1 from sorteios s join cupons q on q.id = s.cupom where q.cliente = c.id) then
    return jsonb_build_object('erro', 'Por segurança, quem já foi sorteado redefine a senha com a organização do Circuito.');
  end if;
  update clientes set sal = v_sal, senha_hash = _hash(v_sal || p_senha), tentativas = 0, bloqueado_ate = null where id = c.id;
  delete from sessoes_cliente where cliente = c.id;
  return jsonb_build_object('token', _nova_sessao(c.id));
end $function$;

CREATE OR REPLACE FUNCTION public.entrar_cliente(p_whatsapp text, p_senha text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c clientes%rowtype;
begin
  if not _freio('entrar_cliente', 30, interval '15 minutes') then return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.'); end if;
  select * into c from clientes where whatsapp = _fone(p_whatsapp);
  if not found or c.senha_hash is null then return jsonb_build_object('erro', 'WhatsApp ou senha não conferem.'); end if;
  if c.bloqueado_ate is not null and c.bloqueado_ate > now() then
    return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.');
  end if;
  if c.senha_hash <> _hash(c.sal || coalesce(p_senha, '')) then
    if c.tentativas >= 4 then update clientes set tentativas = 0, bloqueado_ate = now() + interval '15 minutes' where id = c.id;
    else update clientes set tentativas = tentativas + 1 where id = c.id; end if;
    return jsonb_build_object('erro', 'WhatsApp ou senha não conferem.');
  end if;
  update clientes set tentativas = 0, bloqueado_ate = null where id = c.id;
  return jsonb_build_object('token', _nova_sessao(c.id));
end $function$;

CREATE OR REPLACE FUNCTION public.entrar_funcionario(p_cnpj text, p_codigo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_cnpj text := _cnpj(p_cnpj); v_cod text := regexp_replace(coalesce(p_codigo, ''), '[^0-9]', '', 'g'); l lojas%rowtype; f funcionarios%rowtype; v_tok text;
begin
  if not _freio('entrar_funcionario', 20, interval '15 minutes') then return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.'); end if;
  if length(v_cnpj) <> 14 or length(v_cod) <> 6 then return jsonb_build_object('erro', 'CNPJ ou código não conferem.'); end if;
  if (select count(*) from senha_tentativas where tipo = 'func_login' and chave = v_cnpj and not ok and criado_em > now() - interval '15 minutes') >= 5 then
    return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.');
  end if;
  select * into l from lojas where cnpj = v_cnpj and cnpj <> '' and situacao <> 'desativada';
  if found then select * into f from funcionarios x where x.loja = l.id and x.ativo and x.codigo_hash = _hash(x.sal || v_cod) limit 1; end if;
  insert into senha_tentativas (tipo, chave, ok) values ('func_login', v_cnpj, f.id is not null);
  if f.id is null then return jsonb_build_object('erro', 'CNPJ ou código não conferem.'); end if;
  v_tok := _nova_sessao_loja(l.id);
  insert into sessao_func (token_hash, funcionario) values (_hash(v_tok), f.id);
  delete from sessao_func s where not exists (select 1 from sessoes_loja k where k.token_hash = s.token_hash);      -- limpa sobras de sessões antigas
  update funcionarios set ultimo_acesso = now() where id = f.id;
  return jsonb_build_object('token', v_tok);
end $function$;

CREATE OR REPLACE FUNCTION public.entrar_loja(p_cnpj text, p_senha text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype;
begin
  if not _freio('entrar_loja', 20, interval '15 minutes') then return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.'); end if;
  select * into l from lojas where cnpj = _cnpj(p_cnpj) and cnpj <> '';
  if not found or l.senha_hash is null then return jsonb_build_object('erro', 'CNPJ ou senha não conferem.'); end if;
  if l.bloqueado_ate is not null and l.bloqueado_ate > now() then
    return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.');
  end if;
  if l.senha_hash <> _hash(l.sal || coalesce(p_senha, '')) then
    if l.tentativas >= 4 then update lojas set tentativas = 0, bloqueado_ate = now() + interval '15 minutes' where id = l.id;
    else update lojas set tentativas = tentativas + 1 where id = l.id; end if;
    return jsonb_build_object('erro', 'CNPJ ou senha não conferem.');
  end if;
  update lojas set tentativas = 0, bloqueado_ate = null where id = l.id;
  return jsonb_build_object('token', _nova_sessao_loja(l.id));
end $function$;

CREATE OR REPLACE FUNCTION public.loja_pedir_senha(p_cnpj text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_cnpj text := _cnpj(p_cnpj); v_id uuid;
begin
  if not _freio('loja_pedir_senha', 10, interval '1 hour') then return jsonb_build_object('erro', 'Muitas tentativas. Tente de novo em uma hora.'); end if;
  if length(v_cnpj) <> 14 then return jsonb_build_object('erro', 'O CNPJ precisa ter 14 caracteres.'); end if;
  if (select count(*) from senha_tentativas where tipo = 'loja_pedido' and chave = v_cnpj and criado_em > now() - interval '1 hour') >= 3 then
    return jsonb_build_object('erro', 'Pedido já registrado. Aguarde o contato da organização.');
  end if;
  select id into v_id from lojas where cnpj = v_cnpj and cnpj <> '' and situacao <> 'desativada';
  insert into senha_tentativas (tipo, chave, ok, alvo) values ('loja_pedido', v_cnpj, v_id is not null, v_id);
  if v_id is not null then
    insert into loja_senha_pedidos (loja) values (v_id) on conflict (loja) do update set pedido_em = now();
  end if;
  return jsonb_build_object('ok', true);          -- a mesma resposta, exista a loja ou não
end $function$;

commit;

select 'Pronto: freio por conexão ativo em 7 pontos de entrada.' as resultado;


-- >>>>>>>>>> 60-historico-do-adm.sql
-- =====================================================================
-- 60 - HISTÓRICO DE AÇÕES DA ADMINISTRAÇÃO
-- Rode DEPOIS do 59.
-- O que faz: tudo o que alguém da administração (adm, organizador ou
--   entidade) altera passa a ficar registrado: quem, quando, onde e o
--   que mudou (antes e depois). Vale para edições, regras, lojas,
--   prêmios, sorteio e ata, equipe, cidades e recados. Em carimbos, cupons
--   e participantes fica só a quantidade (sem dados pessoais).
-- O registro não pode ser alterado nem apagado pelo site. No painel:
--   Configuração > Histórico.
-- Senhas, logotipos e listas do sorteio não são copiados para o histórico.
-- Seguro: confere a função antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  select md5(replace(prosrc, E'\r', '')) into v from pg_proc where proname = '_freio';
  if v is null then raise exception 'NADA FOI ALTERADO. Rode antes o script 59-freio-por-conexao.sql.'; end if;
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '_papel' and pg_get_function_identity_arguments(p.oid) = '';
  if v is null or v not in ('53978c7d6bc78e1cb7f2f2598a7e452d', '121f3837f203bfecc598c6e236325d5c') then
    raise exception 'NADA FOI ALTERADO. A função _papel está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

CREATE OR REPLACE FUNCTION public._papel()
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare q equipe%rowtype;
begin
  select * into q from equipe where usuario = auth.uid();
  if not found then return null; end if;
  perform set_config('circuito.ator', q.usuario::text, true);          -- quem está agindo (para o histórico)
  perform set_config('circuito.ator_papel', q.papel, true);
  if q.cidade is not null then perform set_config('circuito.cidade', q.cidade, true); end if;
  return q.papel;
end $function$;

create table if not exists historico (
  id bigint generated always as identity primary key,
  em timestamptz not null default now(),
  usuario uuid,
  email text,
  papel text,
  cidade text,
  funcao text,                 -- o que foi chamado no painel (quando se sabe)
  tabela text not null,
  operacao text not null,      -- criou / alterou / apagou
  registro text,               -- código ou nome do que mudou
  dados jsonb                  -- antes e depois (alteração) ou a linha (criou/apagou) ou a quantidade
);
create index if not exists historico_cidade_id on historico (cidade, id desc);
alter table historico enable row level security;
revoke all on historico from anon, authenticated;

-- ninguém altera nem apaga o histórico
create or replace function _historico_fixo() returns trigger language plpgsql as $f$
begin
  raise exception 'O histórico não pode ser alterado nem apagado.';
end $f$;
drop trigger if exists historico_fixo on historico;
create trigger historico_fixo before update or delete on historico for each row execute function _historico_fixo();
drop trigger if exists historico_fixo_trunc on historico;
create trigger historico_fixo_trunc before truncate on historico for each statement execute function _historico_fixo();

-- campos que nunca vão para o histórico (senhas, imagens, listas grandes)
create or replace function _historico_limpa(j jsonb) returns jsonb language sql immutable as $f$
  select j - array['sal','senha_hash','tentativas','bloqueado_ate','codigo_hash','lista','digital_lista','digital_anterior','digital_ata']
           || case when j ? 'logo' then jsonb_build_object('logo', case when j->>'logo' is null then null else '(imagem)' end) else '{}'::jsonb end
$f$;

create or replace function _historico_grava(p_tabela text, p_op text, p_registro text, p_dados jsonb)
returns void language plpgsql security definer set search_path = public as $f$
declare v_u uuid := nullif(current_setting('circuito.ator', true), '')::uuid; v_mail text; v_fn text; v_cid text;
begin
  begin select email into v_mail from auth.users where id = v_u; exception when others then v_mail := null; end;
  begin v_fn := nullif(regexp_replace(coalesce(current_setting('request.path', true), ''), '^.*/', ''), '');
  exception when others then v_fn := null; end;
  begin v_cid := _cidade(); exception when others then v_cid := null; end;
  insert into historico (usuario, email, papel, cidade, funcao, tabela, operacao, registro, dados)
  values (v_u, v_mail, nullif(current_setting('circuito.ator_papel', true), ''), v_cid, v_fn, p_tabela, p_op, p_registro, p_dados);
end $f$;

-- uma linha por item alterado
create or replace function _historico_linha() returns trigger language plpgsql security definer set search_path = public as $f$
declare v_new jsonb; v_old jsonb; v_dif jsonb := '{}'::jsonb; k text; v_reg text; v_op text;
begin
  if nullif(current_setting('circuito.ator', true), '') is null then return null; end if;   -- só ações da administração
  if TG_OP <> 'DELETE' then v_new := _historico_limpa(to_jsonb(NEW)); end if;
  if TG_OP <> 'INSERT' then v_old := _historico_limpa(to_jsonb(OLD)); end if;
  if TG_OP = 'UPDATE' then
    for k in select jsonb_object_keys(v_new) loop
      if (v_new->k) is distinct from (v_old->k) then v_dif := v_dif || jsonb_build_object(k, jsonb_build_array(v_old->k, v_new->k)); end if;
    end loop;
    if (to_jsonb(NEW)->'senha_hash') is distinct from (to_jsonb(OLD)->'senha_hash') then v_dif := v_dif || '{"senha": ["(anterior)", "(trocada)"]}'::jsonb; end if;
    if (to_jsonb(NEW)->'logo') is distinct from (to_jsonb(OLD)->'logo') then v_dif := v_dif || '{"logo": ["(imagem anterior)", "(nova imagem)"]}'::jsonb; end if;
    if v_dif = '{}'::jsonb then return null; end if;
  end if;
  v_reg := coalesce(v_new, v_old)->>'nome';
  v_reg := coalesce(nullif(concat_ws(' · ', coalesce(v_new, v_old)->>'codigo', v_reg), ''),
                    coalesce(v_new, v_old)->>'titulo', coalesce(v_new, v_old)->>'id', coalesce(v_new, v_old)->>'usuario',
                    coalesce(v_new, v_old)->>'loja');
  if TG_TABLE_NAME = 'equipe' then
    begin select email into v_reg from auth.users where id = (coalesce(v_new, v_old)->>'usuario')::uuid; exception when others then null; end;
  elsif TG_TABLE_NAME in ('sorteios', 'sorteio_atas') and coalesce(v_new, v_old) ? 'ordem' then
    v_reg := (coalesce(v_new, v_old)->>'ordem') || 'º prêmio';
  end if;
  v_op := case TG_OP when 'INSERT' then 'criou' when 'UPDATE' then 'alterou' else 'apagou' end;
  perform _historico_grava(TG_TABLE_NAME, v_op, v_reg, case TG_OP when 'UPDATE' then v_dif when 'INSERT' then v_new else v_old end);
  return null;
end $f$;

-- carimbos, cupons e participantes: só a quantidade, sem dados pessoais
create or replace function _historico_lote() returns trigger language plpgsql security definer set search_path = public as $f$
declare n bigint;
begin
  if nullif(current_setting('circuito.ator', true), '') is null then return null; end if;
  if TG_OP = 'DELETE' then select count(*) into n from velhos; else select count(*) into n from novos; end if;
  if n = 0 then return null; end if;
  perform _historico_grava(TG_TABLE_NAME, case TG_OP when 'INSERT' then 'criou' when 'UPDATE' then 'alterou' else 'apagou' end,
                           n || ' ' || TG_TABLE_NAME, jsonb_build_object('quantidade', n));
  return null;
end $f$;

do $t$
declare t text;
begin
  foreach t in array array['edicoes','lojas','premios','sorteios','sorteio_atas','equipe','cidades','recados','loja_alteracoes'] loop
    if to_regclass('public.' || t) is not null then
      execute format('drop trigger if exists historico on %I', t);
      execute format('create trigger historico after insert or update or delete on %I for each row execute function _historico_linha()', t);
    end if;
  end loop;
  foreach t in array array['carimbos','cupons','clientes'] loop
    execute format('drop trigger if exists historico_i on %I', t);
    execute format('drop trigger if exists historico_u on %I', t);
    execute format('drop trigger if exists historico_d on %I', t);
    execute format('create trigger historico_i after insert on %I referencing new table as novos for each statement execute function _historico_lote()', t);
    execute format('create trigger historico_u after update on %I referencing new table as novos for each statement execute function _historico_lote()', t);
    execute format('create trigger historico_d after delete on %I referencing old table as velhos for each statement execute function _historico_lote()', t);
  end loop;
end $t$;

-- leitura no painel: a cidade do painel (o adm da plataforma vê também o que não tem cidade)
create or replace function adm_historico(p_antes bigint default null, p_limite int default 100)
returns jsonb language plpgsql security definer set search_path = public as $f$
declare v_cid text;
begin
  perform _so_adm();
  v_cid := _cidade();
  return jsonb_build_object('itens', coalesce((
    select jsonb_agg(jsonb_build_object('id', h.id, 'em', h.em, 'email', h.email, 'papel', h.papel, 'funcao', h.funcao,
                                        'tabela', h.tabela, 'operacao', h.operacao, 'registro', h.registro, 'dados', h.dados) order by h.id desc)
      from (select * from historico x
             where (x.cidade = v_cid or (x.cidade is null and _papel() = 'adm'))
               and (p_antes is null or x.id < p_antes)
             order by x.id desc limit least(greatest(coalesce(p_limite, 100), 1), 200)) h), '[]'::jsonb));
end $f$;

revoke all on function _historico_limpa(jsonb), _historico_grava(text, text, text, jsonb) from public, anon, authenticated;
revoke all on function _historico_linha(), _historico_lote(), _historico_fixo() from public, anon, authenticated;
revoke all on function adm_historico(bigint, int) from public, anon;
grant execute on function adm_historico(bigint, int) to authenticated;

commit;

select 'Pronto: histórico de ações da administração ativo.' as resultado;

