-- =====================================================================
-- 78 - LIQUIDA: OS TOTAIS DO PAINEL SÃO SÓ DA CIDADE
-- Rode DEPOIS do 77.
-- O que corrige:
--   No painel da Liquida, as listas (lojas, ofertas, avisos) já eram só
--   da cidade do painel. Os números somados, não: ofertas na vitrine,
--   visualizações, cliques, reservas, vendas informadas e o movimento
--   por loja somavam todas as cidades do banco.
--   Com uma cidade só usando a Liquida, a soma dava o mesmo número.
--   Com duas, a entidade de uma veria os totais das duas somados e, no
--   quadro "Movimento da vitrine", as lojas da outra cidade.
--   Agora cada painel soma só a própria cidade.
-- Não cria tabela, não apaga nada e não muda o formato do que as funções
-- devolvem: muda só o que entra na soma.
-- Seguro: confere as quatro funções antes; se alguma estiver diferente
-- do esperado, não altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public.adm_origens()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 77-origem-das-visitas.sql.';
  end if;
  for r in select * from (values
    ('adm_liquida','','3403c0d75fc7badad254a1a60323c56f','f2e783abac5187c7ded0bef2d061f9f8'),
    ('adm_reservas','','b08b7e79f37fb5d455833bdec83420b1','45561a8f07952aaef9c6c3bef09048fb'),
    ('adm_reservas_arquivo','','90692f6d4bee558ada3baf89cb4372e7','d3236cc538d6faf8242d9076fea5394c'),
    ('adm_vendas','','990c92cc3633a993cfbfa9b0f58bcb5b','171653d2ae67f12d949e1bd9dda4a1b8')
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

-- painel da Liquida: os seis totais passam a contar só as ofertas das lojas da cidade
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
      'aprovadas', (select count(*) from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where o.situacao = 'aprovada'),
      'pendentes', (select count(*) from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where o.situacao = 'pendente'),
      'lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where o.situacao = 'aprovada'),
      'ver', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta join lojas l on l.id = o.loja and l.cidade = _cidade() where k.tipo = 'ver'), 0),
      'whatsapp', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta join lojas l on l.id = o.loja and l.cidade = _cidade() where k.tipo = 'whatsapp'), 0),
      'rota', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta join lojas l on l.id = o.loja and l.cidade = _cidade() where k.tipo = 'rota'), 0)),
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

-- reservas: os números do alto passam a contar só as reservas das lojas da cidade
CREATE OR REPLACE FUNCTION public.adm_reservas()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  return jsonb_build_object(
    'total', (select count(*) from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade()),
    'retiradas', (select count(*) from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() where r.situacao = 'retirada'),
    'valor_retirado', (select coalesce(sum(r.preco * r.quantidade), 0) from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() where r.situacao = 'retirada'),
    'aguardando', (select count(*) from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() where _reserva_situacao(r) = 'pedida'),
    'confirmadas', (select count(*) from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() where _reserva_situacao(r) = 'confirmada'),
    'sem_resposta', (select count(*) from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() where r.situacao = 'pedida' and r.expira_em < now()),
    'lojas', coalesce((select jsonb_agg(x order by (x ->> 'total')::int desc, x ->> 'nome') from (
        select jsonb_build_object('nome', l.nome, 'total', count(*), 'retiradas', count(*) filter (where r.situacao = 'retirada'),
                 'valor', coalesce(sum(r.preco * r.quantidade) filter (where r.situacao = 'retirada'), 0),
                 'recusadas', count(*) filter (where r.situacao = 'recusada'),
                 'sem_resposta', count(*) filter (where r.situacao = 'pedida' and r.expira_em < now()),
                 'nao_veio', count(*) filter (where r.situacao = 'nao_veio')) x
        from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() group by l.id, l.nome) t), '[]'::jsonb));
end $function$;

-- movimento da vitrine: totais, lista por loja e últimos registros só da cidade
CREATE OR REPLACE FUNCTION public.adm_vendas()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_liquida();
  return jsonb_build_object(
    'registros', (select count(*) from oferta_vendas v join lojas l on l.id = v.loja and l.cidade = _cidade()),
    'unidades', (select coalesce(sum(v.quantidade), 0) from oferta_vendas v join lojas l on l.id = v.loja and l.cidade = _cidade()),
    'valor', (select coalesce(sum(v.preco * v.quantidade), 0) from oferta_vendas v join lojas l on l.id = v.loja and l.cidade = _cidade()),
    'hoje', (select coalesce(sum(v.preco * v.quantidade), 0) from oferta_vendas v join lojas l on l.id = v.loja and l.cidade = _cidade() where (v.criado_em at time zone 'America/Sao_Paulo')::date = _hoje_br()),
    'semana', (select coalesce(sum(v.preco * v.quantidade), 0) from oferta_vendas v join lojas l on l.id = v.loja and l.cidade = _cidade() where v.criado_em > now() - interval '7 days'),
    'reservas', (select coalesce(sum(r.preco * r.quantidade), 0) from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() where r.situacao = 'retirada'),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('nome', t.nome, 'registros', t.registros, 'unidades', t.unidades, 'valor', t.valor,
                   'reservas', t.reservas, 'total', t.valor + t.reservas) order by t.valor + t.reservas desc, t.nome)
        from (select l.nome,
                (select count(*) from oferta_vendas v where v.loja = l.id) registros,
                (select coalesce(sum(v.quantidade), 0) from oferta_vendas v where v.loja = l.id) unidades,
                (select coalesce(sum(v.preco * v.quantidade), 0) from oferta_vendas v where v.loja = l.id) valor,
                (select coalesce(sum(r.preco * r.quantidade), 0) from reservas r where r.loja = l.id and r.situacao = 'retirada') reservas
              from lojas l
              where l.cidade = _cidade()
                and (exists (select 1 from oferta_vendas v where v.loja = l.id)
                  or exists (select 1 from reservas r where r.loja = l.id and r.situacao = 'retirada'))) t), '[]'::jsonb),
    'recentes', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'produto', v.produto, 'quantidade', v.quantidade, 'valor', v.preco * v.quantidade, 'em', v.criado_em)
                   order by v.criado_em desc, v.id desc)
        from (select zv.* from oferta_vendas zv join lojas zl on zl.id = zv.loja and zl.cidade = _cidade() order by zv.criado_em desc, zv.id desc limit 15) v
        join lojas l on l.id = v.loja), '[]'::jsonb));
end $function$;

-- arquivo de reservas: os desfechos passam a somar só as reservas das lojas da cidade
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
      from reservas x join lojas zl on zl.id = x.loja and zl.cidade = _cidade())
    select jsonb_build_object(
      'desfechos', (select coalesce(jsonb_object_agg(d.desfecho, jsonb_build_object('n', d.n, 'unidades', d.u, 'valor', d.v)), '{}'::jsonb)
                    from (select desfecho, count(*) n, sum(quantidade) u, sum(valor) v from r group by desfecho) d),
      'reservas', coalesce((select jsonb_agg(jsonb_build_object('codigo', t.codigo, 'loja', l.nome, 'produto', t.produto, 'quantidade', t.quantidade,
                     'preco', t.preco, 'valor', t.valor, 'em', t.criado_em, 'fim', t.fim, 'desfecho', t.desfecho) order by coalesce(t.fim, t.criado_em) desc, t.id desc)
                   from (select * from r where desfecho <> 'aberta' order by coalesce(fim, criado_em) desc, id desc limit 3000) t
                   join lojas l on l.id = t.loja and l.cidade = _cidade()), '[]'::jsonb)));
end $function$;

commit;

select 'Pronto: o painel da Liquida soma só a cidade do painel. Cidades com ofertas cadastradas: '
       || coalesce((select string_agg(x.cidade, ', ' order by x.cidade) from (select distinct l.cidade from ofertas o join lojas l on l.id = o.loja) x), 'nenhuma') as resultado;
