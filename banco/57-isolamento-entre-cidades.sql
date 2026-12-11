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
