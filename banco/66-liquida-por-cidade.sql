-- =====================================================================
-- 66 - LIQUIDA POR CIDADE
-- Rode DEPOIS do 65.
-- O que muda:
--   1. Cada cidade tem a sua própria Liquida: nome, datas, vitrine aberta
--      ou fechada, quais lojas entram. Antes havia uma configuração só.
--      A configuração atual fica sendo a de São Borja.
--   2. A vitrine pública de uma cidade mostra só as lojas e ofertas dela.
--   3. O painel da Liquida só mexe em ofertas, avisos e lojas da própria
--      cidade.
--   4. A Liquida obedece ao módulo contratado (script 65): na cidade sem
--      o módulo, a vitrine fica fechada, as lojas não veem a Liquida e a
--      entidade não abre o painel dela. A plataforma continua enxergando.
-- Em São Borja, com o módulo contratado, nada muda.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public._modulo_ok(text,text)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 65-modulos-por-cidade.sql.';
  end if;
  for r in select * from (values
    ('_liq_pode_loja','l lojas','863159b83e89063cad8764a77331064e','eda1c8c6799d7bf2aea50cffcc4d3e76'),
    ('_liq_quem','p_token text','ce44f250efdced72601f53c1b79dc659','50fdc75baf7ce30534a1180fec8425db'),
    ('adm_aviso_resolver','p_id bigint','5bd16e24730e4c7ffe1d097d6cb22397','4808770c2868c09ce1360d110c9bab53'),
    ('adm_liquida','','50e22b690bd703e42be625d1567eca99','3403c0d75fc7badad254a1a60323c56f'),
    ('adm_liquida_salvar','p_nome text, p_d1 date, p_d2 date, p_publica boolean, p_todas boolean, p_min integer','1b8bf663a66105203dc42c750e6c79b9','3beaddc346600b50b48a0129777b02cf'),
    ('adm_loja_liquida','p_loja uuid, p_on boolean','2facc266e2bdf5508ec1883839117a81','f2bef8ec177d7378ec4c20dfaa0ae8f8'),
    ('adm_loja_ofertas','p_loja uuid','6e140ab6bd1e07acd386598ee7447182','9de2717bb024bcd83cb89bbb0520eacd'),
    ('adm_oferta_grade','p_oferta bigint, p_tamanhos text[], p_cores text[]','453579337206c01f5871eaa8f8dfa6bd','22ce85914983dbc69d04d1d8caf4cc97'),
    ('adm_oferta_historico','p_oferta bigint, p_loja uuid','b65fb91929d89bb141be3afca4caf66f','5938d0a908f424e615d11f0de5b69d45'),
    ('adm_oferta_salvar','p_loja uuid, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric, p_pagamento text, p_quantidade integer, p_destaque boolean, p_relampago_inicio timestamp with time zone, p_relampago_fim timestamp with time zone, p_fotos text[], p_tipo text, p_valida_ate date, p_pix_desconto integer','99bc9f0ee920958f41b2e20d3191b659','83433819708340dba8c29cc8c06a33ae'),
    ('adm_oferta_situacao','p_id bigint, p_situacao text, p_motivo text','1d26260926cd4161073d283851f41467','fe85d8a5e5794dfaf6660d074d2b8f13'),
    ('adm_reservas','','5e3700511d90af56df9d35ab99dac085','b08b7e79f37fb5d455833bdec83420b1'),
    ('adm_reservas_arquivo','','3b084bbc8d35e97b7e0c143360de7920','90692f6d4bee558ada3baf89cb4372e7'),
    ('adm_vendas','','fb6d83aeb8d89cbf94b522d274a18560','990c92cc3633a993cfbfa9b0f58bcb5b'),
    ('liquida_evento','p_id bigint, p_tipo text','7af7bbca763767b146a6eb455157b165','d2247268c4c5689ee9386e14ba750f87'),
    ('liquida_favoritas','p_ids bigint[], p_token text','3986d66ce83a8e0167ae126f3fd53c1a','264a9170d456ab6d3d5e5e58e3ed0b0e'),
    ('liquida_lojas','p_token text','e4147193043c2b5f6f6c106ef5fea778','81650c1e94e075bc272bedf42fcc709e'),
    ('liquida_oferta','p_id bigint, p_token text','a2fe68d482645afb575c3d91a9ce710a','8b0936b9a696b1bef30317ae3d444883'),
    ('liquida_reservar','p_oferta bigint, p_nome text, p_whatsapp text, p_quantidade integer, p_obs text, p_token text','1fea53981145d792e85998198ab23ede','a8a87c73576a96fb3d1dd6e590df9c62'),
    ('liquida_vitrine','p_segmento text, p_busca text, p_ordem text, p_pagina integer, p_token text, p_loja uuid, p_entrega boolean','ac0fff1d1c4fb7a2f20c1175894fae5c','8f9c8382d534c1051eed57ba3d97adfc'),
    ('loja_liquida','p_token text','90939cfebff944df8cdd50c3bf50f202','c47e481bd29d56ebff719ba5fbea2683')
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

-- ---------- a configuração da Liquida passa a ter cidade ----------
alter table liquida add column if not exists cidade text references cidades(id);
alter table liquida drop constraint if exists liquida_id_check;
alter table liquida alter column id drop default;
update liquida set cidade = 'sao-borja' where cidade is null and id = 1;
create unique index if not exists liquida_uma_por_cidade on liquida (cidade);

-- a configuração de uma cidade; se ela ainda não tem, devolve uma fechada (nada é gravado)
create or replace function _liq_cfg(p_cidade text) returns liquida language plpgsql stable security definer set search_path = public as $f$
declare c liquida;
begin
  select * into c from liquida where cidade = p_cidade;
  if not found then
    c.id := 0; c.cidade := p_cidade;
    c.nome := 'Liquida ' || coalesce((select nome from cidades where id = p_cidade), '');
    c.d1 := _hoje_br() + 30; c.d2 := _hoje_br() + 35; c.publica := false; c.todas_lojas := false; c.min_ofertas := 5;
  end if;
  return c;
end $f$;

-- painel da Liquida: administração da cidade, e só com o módulo contratado (a plataforma sempre passa)
create or replace function _so_liquida() returns void language plpgsql security definer set search_path = public as $f$
begin
  perform _so_adm();
  if _papel() <> 'adm' and not _modulo_ok(_cidade(), 'liquida') then
    raise exception 'A Liquida não está contratada para esta cidade. Fale com a administração do Circuito.';
  end if;
end $f$;
revoke all on function _liq_cfg(text), _so_liquida() from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._liq_pode_loja(l lojas)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select _modulo_ok(l.cidade, 'liquida') and l.situacao = 'ativa' and (l.demo or l.liquida_teste or (_liq_cfg(l.cidade)).todas_lojas)
$function$;

CREATE OR REPLACE FUNCTION public._liq_quem(p_token text)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select case when (_liq_cfg(_cidade())).publica and _modulo_ok(_cidade(), 'liquida') then 'publico'
              when coalesce(_papel() = 'adm', false) then 'adm'
              when _modulo_ok(_cidade(), 'liquida') and _cli_teste(p_token) then 'teste' end
$function$;

CREATE OR REPLACE FUNCTION public.adm_aviso_resolver(p_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  update oferta_avisos set resolvido_em = now() where id = p_id and oferta in (select zo.id from ofertas zo join lojas zl on zl.id = zo.loja where zl.cidade = _cidade());
end $function$;

CREATE OR REPLACE FUNCTION public.adm_liquida()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c liquida%rowtype;
begin
  perform _so_liquida();
  c := _liq_cfg(_cidade());
  return jsonb_build_object(
    'ajustes', to_jsonb(c),
    'segmentos', to_jsonb(_liq_segmentos()),
    'totais', jsonb_build_object(
      'aprovadas', (select count(*) from ofertas where situacao = 'aprovada'),
      'pendentes', (select count(*) from ofertas where situacao = 'pendente'),
      'lojas', (select count(distinct loja) from ofertas where situacao = 'aprovada'),
      'ver', coalesce((select sum(n) from oferta_contagem where tipo = 'ver'), 0),
      'whatsapp', coalesce((select sum(n) from oferta_contagem where tipo = 'whatsapp'), 0),
      'rota', coalesce((select sum(n) from oferta_contagem where tipo = 'rota'), 0)),
    'pendentes', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo) order by o.atualizado_em)
        from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where o.situacao = 'pendente'), '[]'::jsonb),
    'avisos', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'texto', a.texto, 'em', a.criado_em, 'oferta', o.id,
                   'produto', o.produto, 'loja', l.nome, 'preco_antes', o.preco_antes, 'preco', o.preco, 'situacao', o.situacao) order by a.criado_em)
        from oferta_avisos a join ofertas o on o.id = a.oferta join lojas l on l.id = o.loja and l.cidade = _cidade() where a.resolvido_em is null), '[]'::jsonb),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'teste', l.liquida_teste,
                   'compromisso', l.teste or l.liquida_termo_em is not null, 'compromisso_em', l.liquida_termo_em,
                   'aprovadas', (select count(*) from ofertas o where o.loja = l.id and o.situacao = 'aprovada'),
                   'pendentes', (select count(*) from ofertas o where o.loja = l.id and o.situacao = 'pendente'),
                   'ver', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'ver'), 0),
                   'whatsapp', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'whatsapp'), 0),
                   'rota', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'rota'), 0))
                 order by l.nome) from lojas l where l.cidade = _cidade() and l.situacao = 'ativa'), '[]'::jsonb),
    'aprovadas', coalesce((select jsonb_agg(_liq_json(o, l, false) || jsonb_build_object('situacao', o.situacao,
                   'ver', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'ver'), 0),
                   'whatsapp', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'whatsapp'), 0)) order by l.nome, o.id)
        from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where o.situacao = 'aprovada'), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_liquida_salvar(p_nome text, p_d1 date, p_d2 date, p_publica boolean, p_todas boolean, p_min integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  if length(trim(coalesce(p_nome, ''))) < 3 then raise exception 'Informe o nome da campanha.'; end if;
  if p_d1 is null or p_d2 is null or p_d2 < p_d1 then raise exception 'Confira as datas.'; end if;
  if p_min is null or p_min < 0 or p_min > 30 then raise exception 'Mínimo de ofertas entre 0 e 30.'; end if;
  update liquida set nome = trim(p_nome), d1 = p_d1, d2 = p_d2, publica = coalesce(p_publica, false),
    todas_lojas = coalesce(p_todas, false), min_ofertas = p_min where cidade = _cidade();
  if not found then
    insert into liquida (id, cidade, nome, d1, d2, publica, todas_lojas, min_ofertas)
    values ((select coalesce(max(id), 0) + 1 from liquida), _cidade(), trim(p_nome), p_d1, p_d2, coalesce(p_publica, false), coalesce(p_todas, false), p_min);
  end if;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_loja_liquida(p_loja uuid, p_on boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  update lojas set liquida_teste = coalesce(p_on, false) where id = p_loja and cidade = _cidade();
end $function$;

CREATE OR REPLACE FUNCTION public.adm_loja_ofertas(p_loja uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype;
begin
  perform _so_liquida();
  select * into l from lojas where cidade = _cidade() and id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
  return jsonb_build_object('loja', jsonb_build_object('id', l.id, 'nome', l.nome),
    'segmentos', to_jsonb(_liq_segmentos()),
    'ofertas', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo) order by o.criado_em)
                         from ofertas o where o.loja = l.id), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_oferta_grade(p_oferta bigint, p_tamanhos text[], p_cores text[])
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  if not exists (select 1 from ofertas zo join lojas zl on zl.id = zo.loja where zo.id = p_oferta and zl.cidade = _cidade()) then raise exception 'Oferta não encontrada.'; end if;
  perform _grade_gravar(p_oferta, p_tamanhos, p_cores);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_oferta_historico(p_oferta bigint DEFAULT NULL::bigint, p_loja uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  if p_oferta is null and p_loja is null then raise exception 'Informe a oferta ou a loja.'; end if;
  return coalesce((select jsonb_agg(x order by x_id desc) from (
    select h.id x_id, jsonb_build_object('oferta', h.oferta, 'em', h.em, 'quem', h.quem, 'acao', h.acao, 'antes', h.antes, 'depois', h.depois,
             'produto', coalesce(h.depois ->> 'produto', h.antes ->> 'produto', (select produto from ofertas where id = h.oferta))) x
    from oferta_historico h
    where (p_oferta is null or h.oferta = p_oferta) and (p_loja is null or h.loja = p_loja) and h.loja in (select zl.id from lojas zl where zl.cidade = _cidade())
    order by h.id desc limit 300) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_oferta_salvar(p_loja uuid, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric, p_pagamento text, p_quantidade integer, p_destaque boolean, p_relampago_inicio timestamp with time zone, p_relampago_fim timestamp with time zone, p_fotos text[], p_tipo text DEFAULT 'oferta'::text, p_valida_ate date DEFAULT NULL::date, p_pix_desconto integer DEFAULT NULL::integer)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype;
begin
  perform _so_liquida();
  select * into l from lojas where cidade = _cidade() and id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
  return _oferta_salvar(l, false, p_id, p_produto, p_segmento, p_preco_antes, p_preco, p_pagamento, p_quantidade,
                        p_destaque, p_relampago_inicio, p_relampago_fim, p_fotos, p_tipo, p_valida_ate, p_pix_desconto);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_oferta_situacao(p_id bigint, p_situacao text, p_motivo text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  if p_situacao not in ('aprovada','recusada','retirada','pendente') then raise exception 'Situação inválida.'; end if;
  if p_situacao in ('recusada','retirada') and length(trim(coalesce(p_motivo, ''))) < 3 then raise exception 'Informe o motivo para a loja.'; end if;
  update ofertas set situacao = p_situacao, motivo = case when p_situacao in ('recusada','retirada') then trim(p_motivo) else null end,
    atualizado_em = now() where id = p_id and loja in (select zl.id from lojas zl where zl.cidade = _cidade());
  if not found then raise exception 'Oferta não encontrada.'; end if;
  if p_situacao <> 'aprovada' then update oferta_avisos set resolvido_em = now() where oferta = p_id and resolvido_em is null; end if;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_reservas()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  return jsonb_build_object(
    'total', (select count(*) from reservas),
    'retiradas', (select count(*) from reservas where situacao = 'retirada'),
    'valor_retirado', (select coalesce(sum(preco * quantidade), 0) from reservas where situacao = 'retirada'),
    'aguardando', (select count(*) from reservas r where _reserva_situacao(r) = 'pedida'),
    'confirmadas', (select count(*) from reservas r where _reserva_situacao(r) = 'confirmada'),
    'sem_resposta', (select count(*) from reservas r where r.situacao = 'pedida' and r.expira_em < now()),
    'lojas', coalesce((select jsonb_agg(x order by (x ->> 'total')::int desc, x ->> 'nome') from (
        select jsonb_build_object('nome', l.nome, 'total', count(*), 'retiradas', count(*) filter (where r.situacao = 'retirada'),
                 'valor', coalesce(sum(r.preco * r.quantidade) filter (where r.situacao = 'retirada'), 0),
                 'recusadas', count(*) filter (where r.situacao = 'recusada'),
                 'sem_resposta', count(*) filter (where r.situacao = 'pedida' and r.expira_em < now()),
                 'nao_veio', count(*) filter (where r.situacao = 'nao_veio')) x
        from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() group by l.id, l.nome) t), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_reservas_arquivo()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  return (
    with r as (
      select x.id, x.codigo, x.loja, x.produto, x.quantidade, x.preco, coalesce(x.preco, 0) * x.quantidade as valor, x.criado_em,
             -- quando encerrou: a data registrada ou, se venceu sem ninguém encerrar, o fim do prazo
             coalesce(x.encerrado_em, case when x.situacao in ('pedida', 'confirmada') and x.expira_em < now() then x.expira_em end) as fim,
             case when x.situacao = 'retirada' then 'comprada'
                  when x.situacao = 'cancelada' then 'cancelada'
                  when x.situacao = 'nao_veio' or (x.situacao = 'confirmada' and x.expira_em < now()) then 'nao_retirada'
                  when x.situacao = 'recusada' then 'recusada'
                  when x.situacao = 'pedida' and x.expira_em < now() then 'sem_resposta'
                  else 'aberta' end as desfecho
      from reservas x)
    select jsonb_build_object(
      'desfechos', (select coalesce(jsonb_object_agg(d.desfecho, jsonb_build_object('n', d.n, 'unidades', d.u, 'valor', d.v)), '{}'::jsonb)
                    from (select desfecho, count(*) n, sum(quantidade) u, sum(valor) v from r group by desfecho) d),
      'reservas', coalesce((select jsonb_agg(jsonb_build_object('codigo', t.codigo, 'loja', l.nome, 'produto', t.produto, 'quantidade', t.quantidade,
                     'preco', t.preco, 'valor', t.valor, 'em', t.criado_em, 'fim', t.fim, 'desfecho', t.desfecho) order by coalesce(t.fim, t.criado_em) desc, t.id desc)
                   from (select * from r where desfecho <> 'aberta' order by coalesce(fim, criado_em) desc, id desc limit 3000) t
                   join lojas l on l.id = t.loja and l.cidade = _cidade()), '[]'::jsonb)));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_vendas()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  return jsonb_build_object(
    'registros', (select count(*) from oferta_vendas),
    'unidades', (select coalesce(sum(quantidade), 0) from oferta_vendas),
    'valor', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas),
    'hoje', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas where (criado_em at time zone 'America/Sao_Paulo')::date = _hoje_br()),
    'semana', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas where criado_em > now() - interval '7 days'),
    'reservas', (select coalesce(sum(preco * quantidade), 0) from reservas where situacao = 'retirada'),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('nome', t.nome, 'registros', t.registros, 'unidades', t.unidades, 'valor', t.valor,
                   'reservas', t.reservas, 'total', t.valor + t.reservas) order by t.valor + t.reservas desc, t.nome)
        from (select l.nome,
                (select count(*) from oferta_vendas v where v.loja = l.id) registros,
                (select coalesce(sum(v.quantidade), 0) from oferta_vendas v where v.loja = l.id) unidades,
                (select coalesce(sum(v.preco * v.quantidade), 0) from oferta_vendas v where v.loja = l.id) valor,
                (select coalesce(sum(r.preco * r.quantidade), 0) from reservas r where r.loja = l.id and r.situacao = 'retirada') reservas
              from lojas l
              where exists (select 1 from oferta_vendas v where v.loja = l.id)
                 or exists (select 1 from reservas r where r.loja = l.id and r.situacao = 'retirada')) t), '[]'::jsonb),
    'recentes', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'produto', v.produto, 'quantidade', v.quantidade, 'valor', v.preco * v.quantidade, 'em', v.criado_em)
                   order by v.criado_em desc, v.id desc)
        from (select * from oferta_vendas order by criado_em desc, id desc limit 15) v join lojas l on l.id = v.loja and l.cidade = _cidade()), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.liquida_evento(p_id bigint, p_tipo text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_tipo not in ('ver','whatsapp','rota') then return; end if;
  if _papel() is not null then return; end if;                       -- prévia da administração não conta
  if not coalesce((_liq_cfg(_cidade())).publica and _modulo_ok(_cidade(), 'liquida'), false) then return; end if;
  if not exists (select 1 from ofertas where id = p_id and situacao = 'aprovada') then return; end if;
  insert into oferta_contagem (oferta, tipo, n) values (p_id, p_tipo, 1)
  on conflict (oferta, tipo) do update set n = oferta_contagem.n + 1;
end $function$;

CREATE OR REPLACE FUNCTION public.liquida_favoritas(p_ids bigint[], p_token text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_quem text := _liq_quem(p_token);
begin
  if v_quem is null then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.id desc)
    from ofertas o join lojas l on l.id = o.loja
    where o.id = any((coalesce(p_ids, '{}'::bigint[]))[1:60]) and _liq_vigente(o) and l.situacao = 'ativa' and l.cidade = _cidade() and (v_quem <> 'teste' or l.demo)), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.liquida_lojas(p_token text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_quem text := _liq_quem(p_token); v_so_teste boolean := v_quem = 'teste';
begin
  if v_quem is null then return jsonb_build_object('fechada', true); end if;
  return jsonb_build_object('lojas', coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
             'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato,
             'lat', l.lat, 'lng', l.lng, 'entrega', l.faz_entrega,
             'ofertas', t.n, 'servicos', t.ns, 'menor_preco', t.menor, 'desconto_max', t.dmax,
             'segmentos', t.segs) order by t.n desc, l.nome)
      from lojas l
      join lateral (
        select count(*) n,
               count(*) filter (where o.tipo = 'servico') ns,
               min(o.preco) menor,
               max(case when o.preco_antes is not null and o.preco is not null
                        then round((1 - o.preco / nullif(o.preco_antes, 0)) * 100) end) dmax,
               coalesce(jsonb_agg(distinct o.segmento), '[]'::jsonb) segs
          from ofertas o
         where o.loja = l.id and _liq_vigente(o)) t on t.n > 0
     where l.situacao = 'ativa' and l.cidade = _cidade() and (not v_so_teste or l.demo)), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.liquida_oferta(p_id bigint, p_token text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_quem text := _liq_quem(p_token); o ofertas%rowtype; l lojas%rowtype;
begin
  if v_quem is null then raise exception 'A vitrine ainda não está aberta.'; end if;
  select * into o from ofertas where id = p_id;
  if not found or not _liq_vigente(o) then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  select * into l from lojas where id = o.loja and cidade = _cidade() and situacao = 'ativa' and (v_quem <> 'teste' or demo);
  if not found then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  return _liq_json(o, l, true) || jsonb_build_object('outras',
    (select count(*) from ofertas x where x.loja = l.id and _liq_vigente(x) and x.id <> o.id));
end $function$;

CREATE OR REPLACE FUNCTION public.liquida_reservar(p_oferta bigint, p_nome text, p_whatsapp text, p_quantidade integer DEFAULT 1, p_obs text DEFAULT NULL::text, p_token text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_quem text := _liq_quem(p_token); o ofertas%rowtype; l lojas%rowtype; r reservas%rowtype;
        v_nome text := trim(regexp_replace(coalesce(p_nome, ''), '\s+', ' ', 'g')); v_fone text := regexp_replace(coalesce(p_whatsapp, ''), '\D', '', 'g');
        v_qtd int := coalesce(p_quantidade, 1); v_obs text := nullif(trim(coalesce(p_obs, '')), ''); v_cli uuid;
begin
  if v_quem is null then raise exception 'A vitrine ainda não está aberta.'; end if;
  select * into o from ofertas where id = p_oferta;
  if not found or not _liq_vigente(o) then raise exception 'Esta oferta saiu do ar. Não dá mais para reservar.'; end if;
  select * into l from lojas where id = o.loja and cidade = _cidade() and situacao = 'ativa' and (v_quem <> 'teste' or demo);
  if not found then raise exception 'Esta oferta saiu do ar. Não dá mais para reservar.'; end if;
  if length(v_nome) < 3 or length(v_nome) > 80 then raise exception 'Informe o seu nome.'; end if;
  if length(v_fone) < 10 or length(v_fone) > 13 then raise exception 'Informe o seu WhatsApp com DDD.'; end if;
  if v_qtd < 1 or v_qtd > 5 then raise exception 'Reserve de 1 a 5 unidades.'; end if;
  if o.quantidade is not null and v_qtd > o.quantidade then raise exception 'A loja informou só % unidade(s) nesta oferta.', o.quantidade; end if;
  if length(v_obs) > 140 then raise exception 'Use até 140 letras na observação.'; end if;
  if exists (select 1 from reservas x where x.oferta = o.id and x.whatsapp = v_fone and _reserva_situacao(x) in ('pedida', 'confirmada')) then
    raise exception 'Você já tem uma reserva desta oferta. Veja em Minhas reservas.'; end if;
  if (select count(*) from reservas x where x.whatsapp = v_fone and _reserva_situacao(x) in ('pedida', 'confirmada')) >= 5 then
    raise exception 'Você já tem 5 reservas em aberto. Retire ou cancele alguma antes de reservar outra.'; end if;
  if (select count(*) from reservas x where x.whatsapp = v_fone and x.criado_em > now() - interval '1 hour') >= 8 then
    raise exception 'Muitas reservas em pouco tempo. Tente de novo mais tarde.'; end if;
  begin v_cli := (_cli(p_token)).id; exception when others then v_cli := null; end;

  insert into reservas (codigo, oferta, loja, cliente, nome, whatsapp, produto, preco, quantidade, obs, expira_em)
  values (lpad((floor(random() * 9000) + 1000)::int::text, 4, '0'), o.id, l.id, v_cli, v_nome, v_fone, o.produto, o.preco, v_qtd, v_obs, now() + interval '24 hours')
  returning * into r;
  return _reserva_json(r, l, false);
end $function$;

CREATE OR REPLACE FUNCTION public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina integer, p_token text DEFAULT NULL::text, p_loja uuid DEFAULT NULL::uuid, p_entrega boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c liquida%rowtype; v_quem text := _liq_quem(p_token); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), ''); v_so_teste boolean := v_quem = 'teste';
        v_q text[]; v_nq int := 0; v_loja_nome text; v_ofertas jsonb; v_parcial boolean := false; v_sug jsonb := '[]'::jsonb;
        v_ordem text := coalesce(nullif(p_ordem, ''), '');
        v_sem text;                                                    -- semente do sorteio da ordem das lojas (uma por visita)
begin
  c := _liq_cfg(_cidade());
  if v_quem is null then
    return jsonb_build_object('fechada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'campanha_ativa', _hoje_br() between c.d1 and c.d2);
  end if;
  if p_loja is not null then
    select nome into v_loja_nome from lojas where id = p_loja and cidade = _cidade() and situacao = 'ativa' and (not v_so_teste or demo);
    if v_loja_nome is null then raise exception 'Loja não encontrada na vitrine.'; end if;
  end if;
  if v_busca is not null then v_q := _liq_busca(left(v_busca, 80)); v_nq := cardinality(v_q); if v_nq = 0 then v_busca := null; end if; end if;
  -- Rodízio entre lojas: o site pede 'rodizio:<semente da visita>'. A semente só aceita letras e números.
  if v_ordem like 'rodizio%' then
    v_sem := nullif(left(regexp_replace(substr(v_ordem, 9), '[^0-9A-Za-z]', '', 'g'), 24), '');
    v_ordem := 'rodizio';
  end if;
  if v_ordem not in ('preco', 'recentes', 'termina', 'desconto', 'rodizio') then v_ordem := case when v_busca is null then 'desconto' else 'relevancia' end; end if;
  if v_ordem = 'rodizio' and v_busca is not null then v_ordem := 'relevancia'; end if;           -- na busca vale o que o cliente digitou
  if v_ordem = 'rodizio' and v_sem is null then v_sem := to_char(_hoje_br(), 'YYYYMMDD'); end if;   -- sem semente, o sorteio muda uma vez por dia

  with base as materialized (
    select o as o, l as l, case when v_busca is null then 1000 else _liq_pontos(v_q, o.produto, l.nome, o.segmento) end k
    from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade()
    where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
      and (p_loja is null or o.loja = p_loja)
      and (p_segmento is null or p_segmento = '' or (p_segmento = '__servicos' and o.tipo = 'servico') or o.segmento = p_segmento)
      and (not coalesce(p_entrega, false) or l.faz_entrega)
  ), achou as (
    select b.*, max(floor(b.k / 1000)) over () mx from base b where b.k >= 1000
  ), vez as (
    -- A vez de cada oferta dentro da sua loja (1ª = a de destaque, depois as de maior desconto) e o lugar da loja no sorteio desta visita.
    select a.*,
        row_number() over (partition by (a.o).loja order by case when (a.o).destaque then 0 else 1 end,
                                                             -(1 - (a.o).preco / nullif((a.o).preco_antes, 0)) nulls last, (a.o).id) vez,
        md5(coalesce(v_sem, '') || (a.o).loja::text) sorte
    from achou a
    where v_busca is null or a.mx < v_nq or floor(a.k / 1000) = v_nq      -- se alguma oferta tem todas as palavras, só elas; senão, as que têm parte
  ), fila as (
    select a.*, row_number() over (order by
        case when v_ordem = 'relevancia' then -a.k end,
        case when v_ordem = 'rodizio' then a.vez end,                     -- rodada: uma oferta de cada loja por vez
        case when v_ordem = 'rodizio' then a.sorte end,                   -- dentro da rodada, as lojas na ordem sorteada
        case v_ordem when 'preco' then (a.o).preco
                     when 'recentes' then -extract(epoch from (a.o).criado_em)
                     when 'termina' then ((a.o).valida_ate - date '2000-01-01')::numeric
                     else -(1 - (a.o).preco / nullif((a.o).preco_antes, 0)) end nulls last,
        case when (a.o).destaque then 0 else 1 end, (a.o).id) rn
    from vez a
  )
  select coalesce(jsonb_agg(_liq_json(f.o, f.l, false) order by f.rn), '[]'::jsonb), coalesce(bool_or(v_busca is not null and f.mx < v_nq), false)
    into v_ofertas, v_parcial
  from (select * from fila order by rn offset (v_pag - 1) * v_tam limit v_tam + 1) f;

  if v_busca is not null and v_pag = 1 and jsonb_array_length(v_ofertas) = 0 then       -- nada encontrado: sugere as de maior desconto
    select coalesce(jsonb_agg(x.j order by x.d, x.id), '[]'::jsonb) into v_sug from (
      select _liq_json(o, l, false) j, o.id, -(1 - o.preco / nullif(o.preco_antes, 0)) d
      from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade()
      where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
      order by d nulls last, o.id limit 8) x;
  end if;

  return jsonb_build_object(
    'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'previa', not c.publica, 'teste', v_so_teste, 'segmentos', to_jsonb(_liq_segmentos()),
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'campanha_futura', _hoje_br() < c.d1,
    'loja_nome', v_loja_nome,
    'total_ofertas', (select count(*) from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'total_lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'relampago', coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.relampago_fim)
        from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade()
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo) and now() between o.relampago_inicio and o.relampago_fim), '[]'::jsonb),
    -- exemplos para o campo de busca: as primeiras palavras mais comuns nos nomes das ofertas no ar
    'exemplos', coalesce((select jsonb_agg(w order by n desc, w) from (
        select lower(split_part(trim(o.produto), ' ', 1)) w, count(*) n
        from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade()
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
        group by 1 having length(lower(split_part(trim(o.produto), ' ', 1))) >= 4 order by n desc, w limit 3) e), '[]'::jsonb),
    'pagina', v_pag, 'ordem', v_ordem, 'busca_parcial', v_parcial, 'sugestoes', v_sug,
    'ofertas', v_ofertas);
end $function$;

CREATE OR REPLACE FUNCTION public.loja_liquida(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); c liquida%rowtype;
begin
  c := _liq_cfg(l.cidade);
  if not _liq_pode_loja(l) then return jsonb_build_object('liberada', false); end if;
  return jsonb_build_object(
    'liberada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'publica', c.publica, 'min_ofertas', c.min_ofertas,
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'entrega', l.faz_entrega, 'horario', l.horario,
    'compromisso', l.teste or l.liquida_termo_em is not null, 'compromisso_em', l.liquida_termo_em,
    'segmentos', to_jsonb(_liq_segmentos()),
    'ofertas', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo,
                   'ver', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'ver'), 0),
                   'whatsapp', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'whatsapp'), 0))
                 order by o.criado_em) from ofertas o where o.loja = l.id), '[]'::jsonb));
end $function$;

commit;

select 'Pronto: Liquida por cidade. Cidades com Liquida configurada: ' || coalesce((select string_agg(cidade, ', ') from liquida), 'nenhuma') as resultado;
