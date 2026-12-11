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
