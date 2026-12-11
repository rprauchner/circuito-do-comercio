-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Natal pronto para uso (a Liquida continua em testes)
-- Rode no SQL Editor, uma vez, DEPOIS do 29-publicacao-imediata.sql.
-- No fim aparece uma tabela com o que foi feito.
--
-- 1) Blindagem do Natal contra dados de teste
--    - passaporte de teste não carimba, nem em loja real;
--    - loja de teste não cadastra brinde nem vale-compras do Natal;
--    - o sorteio e a contagem de cupons da entidade ignoram clientes de teste;
--    - o botão "Apagar dados fictícios" do adm do Natal passa a apagar só
--      os exemplos da apresentação. O ambiente de testes da Liquida só é
--      apagado pela aba Testes do site de testes.
-- 2) Limpeza
--    - apaga as lojas, os clientes e os prêmios de exemplo da apresentação;
--    - apaga brindes e vales que lojas de teste tenham cadastrado;
--    - como o Natal ainda não começou (antes de 04/12/2026), zera os
--      carimbos, cupons, leituras de QR e sorteios feitos nos ensaios;
--    - se os carimbos estiverem em "Liberado agora", passa para
--      "Automático nas datas" (abre sozinho no primeiro dia e fecha
--      depois do último).
--
-- NÃO mexe em: lojas e clientes reais, brindes e vales das lojas reais,
-- prêmios do sorteio montados pelo adm, nem no ambiente de testes da
-- Liquida (lojas de teste, ofertas e clientes de teste continuam).
-- Pode rodar de novo sem problema: na segunda vez não acha nada para apagar.
-- =====================================================================

-- ---------- 1a) passaporte de teste não carimba ----------
create or replace function public.pedir_carimbo(p_token text, p_codigo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype; l lojas%rowtype; n int;
begin
  if c.teste then raise exception 'Este passaporte é de teste: ele não carimba no Circuito.'; end if;
  select * into e from edicoes where atual;
  if not _aberta(e) then raise exception 'Os carimbos só são liberados nos dias do Circuito.'; end if;
  select * into l from lojas where codigo = upper(trim(coalesce(p_codigo, '')));
  if not found then raise exception 'QR Code ou código de loja não reconhecido.'; end if;
  if l.teste then raise exception 'Esta é uma loja de teste: ela não carimba o passaporte.'; end if;
  if l.situacao <> 'ativa' then raise exception 'Esta loja não está participando desta edição.'; end if;
  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id;
  if n >= 2 then raise exception 'Você já tem os dois carimbos desta loja.'; end if;
  insert into leituras (edicao, cliente, loja) values (e.id, c.id, l.id)
  on conflict (edicao, cliente, loja) do update set criado_em = now();
  return jsonb_build_object('loja', l.nome);
end $$;

-- ---------- 1b) loja de teste não oferece brinde nem vale no Natal ----------
create or replace function public.loja_premio_add(p_token text, p_tipo text, p_valor numeric, p_descricao text, p_qtd int) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_ed bigint; v_nome text; v_valor numeric;
        v_limite_vale constant numeric := 500; v_limite_loja constant numeric := 5000;
begin
  if l.teste then raise exception 'Esta é uma loja de teste: ela não oferece brindes nem vales no Circuito.'; end if;
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select id into v_ed from edicoes where atual;
  if p_qtd is null or p_qtd < 1 or p_qtd > 20 then raise exception 'A quantidade deve ficar entre 1 e 20.'; end if;
  if (select count(*) from premios where edicao = v_ed and loja = l.id) + p_qtd > 60 then raise exception 'Limite de 60 itens por loja. Fale com a administração.'; end if;
  if p_tipo = 'vale' then
    if p_valor is null or p_valor <= 0 then raise exception 'Informe o valor do vale-compras.'; end if;
    if p_valor > v_limite_vale then raise exception 'Cada vale-compras pode ter no máximo R$ 500,00. Para valor maior, fale com a administração.'; end if;
    v_valor := round(p_valor, 2);
    if (select coalesce(sum(valor), 0) from premios where edicao = v_ed and loja = l.id) + v_valor * p_qtd > v_limite_loja then
      raise exception 'Sua loja chegaria a mais de R$ 5.000,00 em vales-compras nesta edição. Reduza a quantidade ou o valor.';
    end if;
    v_nome := 'Vale-compras de R$ ' || replace(to_char(v_valor, 'FM999999990.00'), '.', ',');
  elsif p_tipo = 'brinde' then
    v_nome := trim(coalesce(p_descricao, ''));
    if length(v_nome) < 3 then raise exception 'Descreva o brinde.'; end if;
    if length(v_nome) > 80 then raise exception 'Descreva o brinde em até 80 caracteres.'; end if;
  else
    raise exception 'Escolha brinde ou vale-compras.';
  end if;
  insert into premios (edicao, nome, loja, valor, situacao) select v_ed, v_nome, l.id, v_valor, 'pendente' from generate_series(1, p_qtd);
end $$;

-- ---------- 1c) sorteio: cupom de cliente de teste nunca é sorteado ----------
create or replace function public.sortear(p_sorteio bigint) returns jsonb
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
  where q.edicao = e.id
    and q.cliente not in (select id from clientes where teste)
    and q.cliente not in (select q2.cliente from sorteios s2 join cupons q2 on q2.id = s2.cupom where s2.edicao = e.id)
  order by gen_random_uuid() limit 1;
  if v_c is null then raise exception 'Não há cupons disponíveis para sortear.'; end if;
  update sorteios set cupom = v_c, sorteado_em = now() where id = s.id;
  return (select jsonb_build_object('numero', q.numero, 'nome', c.nome, 'ordem', s.ordem) from cupons q join clientes c on c.id = q.cliente where q.id = v_c);
end $$;

-- ---------- 1d) painel da entidade: contagem de cupons sem teste ----------
-- (continua mostrando só prêmios, total de cupons e número + nome do ganhador)
create or replace function public.painel_entidade() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  return jsonb_build_object(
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
end $$;

-- ---------- 1e) painel do adm: "dados fictícios" conta só os exemplos da apresentação ----------
create or replace function public.painel_adm() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'clientes', (select count(*) from clientes where not teste),
      'lojas_ativas', (select count(*) from lojas where situacao = 'ativa' and not teste),
      'lojas_pendentes', (select count(*) from lojas where situacao = 'pendente' and not teste),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'compras', (select count(*) from carimbos where edicao = e.id and tipo = 'compra'),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'leituras', (select count(*) from leituras where edicao = e.id),
      'demo', (select count(*) from clientes where demo and not teste) + (select count(*) from lojas where demo and not teste)),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
                 'situacao', l.situacao, 'demo', l.demo,
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'no_mapa', l.lat is not null,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_pend', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id and p.situacao = 'pendente'),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l where not l.teste), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c where not c.teste), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor, 'situacao', p.situacao,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.id = p.loja), p.oferecido_por),
                 'sorteio_ordem', (select s.ordem from sorteios s where s.id = p.sorteio), 'entregue_em', p.entregue_em,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = (select s.cupom from sorteios s where s.id = p.sorteio)),
                 'numero', (select q.numero from cupons q where q.id = (select s.cupom from sorteios s where s.id = p.sorteio))) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id),
    'sem_premio', (select count(*) from premios p where p.edicao = e.id and p.sorteio is null and p.situacao = 'aceito'),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste),
                                  'lojas', (select count(*) from lojas where termo_em is not null and not teste)));
end $$;

-- ---------- 1f) apagar dados fictícios ----------
-- Sem parâmetro (adm do Natal): só os exemplos da apresentação.
-- Com p_tudo = true (aba Testes do site de testes): tudo, inclusive o ambiente de testes da Liquida.
drop function if exists public.adm_apagar_demo();
create or replace function public.adm_apagar_demo(p_tudo boolean default false) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if coalesce(p_tudo, false) then
    delete from premios where demo;
    delete from clientes where demo;
    delete from lojas where demo;
  else
    delete from premios p where p.demo and not exists (select 1 from lojas l where l.id = p.loja and l.teste);
    delete from clientes where demo and not teste;
    delete from lojas where demo and not teste;
  end if;
end $$;
revoke execute on function public.adm_apagar_demo(boolean) from public, anon;
grant execute on function public.adm_apagar_demo(boolean) to authenticated;

-- ### LIMPEZA (início) ###
create temp table if not exists _pronto (ordem int, item text, resultado text);
truncate _pronto;

do $$
declare
  e edicoes%rowtype;
  v_hoje date := (now() at time zone 'America/Sao_Paulo')::date;
  v_antes boolean;
  n_lojas int := 0; n_cli int := 0; n_prem int := 0; n_prem_teste int := 0;
  n_car int := 0; n_cup int := 0; n_lei int := 0; n_sor int := 0; n_vazios int := 0; n_slots int := 0;
  v_falsos bigint[];
  v_modo text; v_modo_txt text; v_datas text;
begin
  select * into e from edicoes where atual;
  v_antes := v_hoje < date '2026-12-04';

  -- prêmios do sorteio montados só com vales de exemplo ou de lojas de teste (os da apresentação)
  select coalesce(array_agg(s.id), '{}') into v_falsos from sorteios s
   where s.edicao = e.id
     and exists (select 1 from premios p where p.sorteio = s.id)
     and not exists (select 1 from premios p where p.sorteio = s.id
                      and not (p.demo or p.loja in (select id from lojas where demo or teste)));

  -- exemplos da apresentação (marcados como demonstração e que aparecem no Natal)
  delete from premios p
   where (p.demo and not exists (select 1 from lojas l where l.id = p.loja and l.teste))
      or p.loja in (select id from lojas where demo and not teste);
  get diagnostics n_prem = row_count;
  delete from clientes where demo and not teste;  get diagnostics n_cli = row_count;
  delete from lojas where demo and not teste;     get diagnostics n_lojas = row_count;

  -- brindes e vales que lojas de teste tenham cadastrado
  delete from premios p using lojas l where l.id = p.loja and l.teste;
  get diagnostics n_prem_teste = row_count;

  -- tira os prêmios do sorteio que ficaram sem vale por serem de exemplo e renumera os outros (1º, 2º, 3º…)
  delete from sorteios where id = any(v_falsos) and (v_antes or cupom is null);
  get diagnostics n_slots = row_count;
  update sorteios s set ordem = x.n
    from (select id, row_number() over (order by ordem, id) n from sorteios where edicao = e.id) x
   where s.id = x.id and s.ordem <> x.n;

  -- ensaios: antes de 04/12 nenhum carimbo é de verdade
  if v_antes and e.id is not null then
    select count(*) into n_sor from sorteios where edicao = e.id and cupom is not null;
    update sorteios set cupom = null, sorteado_em = null where edicao = e.id;
    update premios set cupom = null, sorteado_em = null, entregue_em = null where edicao = e.id;
    delete from cupons where edicao = e.id;   get diagnostics n_cup = row_count;
    delete from carimbos where edicao = e.id; get diagnostics n_car = row_count;
    delete from leituras where edicao = e.id; get diagnostics n_lei = row_count;
  end if;

  -- liberação dos carimbos
  v_modo := e.modo;
  if v_antes and e.modo = 'aberto' then
    update edicoes set modo = 'auto' where id = e.id;
    v_modo := 'auto';
  end if;
  v_modo_txt := case v_modo
    when 'auto' then 'Automático nas datas: abre sozinho no primeiro dia e fecha depois do último'
                     || case when e.modo = 'aberto' then ' (estava "Liberado agora")' else '' end
    when 'fechado' then 'Bloqueado. No adm, troque para "Automático nas datas" para abrir sozinho no dia'
    when 'aberto' then 'Liberado agora'
    else coalesce(v_modo, 'sem edição atual') end;
  v_datas := coalesce(to_char(e.d1, 'DD/MM/YYYY') || ' a ' || to_char(e.d2, 'DD/MM/YYYY'), 'sem edição atual')
             || case when e.d1 is distinct from date '2026-12-04' or e.d2 is distinct from date '2026-12-05'
                     then '. Confira no adm: o Natal é 04 e 05/12' else '' end;
  select count(*) into n_vazios from sorteios s where s.edicao = e.id and not exists (select 1 from premios p where p.sorteio = s.id);

  insert into _pronto values
    (1,  'Edição atual', coalesce(e.nome, '—') || ', ' || v_datas),
    (2,  'Liberação dos carimbos', v_modo_txt),
    (3,  'Lojas de exemplo da apresentação apagadas', n_lojas::text),
    (4,  'Clientes de exemplo da apresentação apagados', n_cli::text),
    (5,  'Prêmios de exemplo apagados', n_prem::text),
    (6,  'Brindes e vales de lojas de teste apagados', n_prem_teste::text),
    (6,  'Prêmios do sorteio de exemplo apagados', n_slots::text),
    (7,  'Carimbos de ensaio apagados', case when v_antes then n_car::text else 'não mexeu: o Natal já começou' end),
    (8,  'Cupons de ensaio apagados', case when v_antes then n_cup::text else 'não mexeu: o Natal já começou' end),
    (9,  'Leituras de QR de ensaio apagadas', case when v_antes then n_lei::text else 'não mexeu: o Natal já começou' end),
    (10, 'Sorteios de ensaio desfeitos', case when v_antes then n_sor::text else 'não mexeu: o Natal já começou' end),
    (11, 'Lojas participando (ativas)', (select count(*) from lojas where situacao = 'ativa' and not teste)::text),
    (12, 'Lojas aguardando aprovação', (select count(*) from lojas where situacao = 'pendente' and not teste)::text),
    (13, 'Clientes cadastrados', (select count(*) from clientes where not teste)::text),
    (14, 'Brindes e vales das lojas', (select count(*) from premios where edicao = e.id)::text),
    (15, 'Prêmios do sorteio sem nenhum vale', case when n_vazios = 0 then '0' else n_vazios || '. Monte ou exclua no Painel do adm' end),
    (16, 'Ambiente de testes da Liquida (continua)',
         (select count(*) from lojas where teste) || ' lojas de teste, '
         || (select count(*) from ofertas o join lojas l on l.id = o.loja where l.teste) || ' ofertas delas, '
         || (select count(*) from clientes where teste) || ' clientes de teste');
end $$;

select item as "Natal pronto para uso", resultado as "Resultado" from _pronto order by ordem;
-- ### LIMPEZA (fim) ###
