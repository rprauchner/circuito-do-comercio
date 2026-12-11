-- =====================================================================
-- CIRCUITO DO COMÉRCIO · ambiente de testes
-- Rode no SQL Editor DEPOIS do 20-vitrine-permanente.sql (uma única vez).
--  * Fecha a vitrine para todos: público e lojas reais não veem nada.
--  * Só a administração, as lojas de teste e os clientes de teste veem a
--    vitrine (em prévia). Clientes de teste veem só ofertas de lojas de teste.
--  * A administração cria lojas e clientes de teste com login pronto e apaga
--    tudo com "Apagar dados fictícios".
-- =====================================================================

-- ---------- 1) fecha a vitrine para todos ----------
update public.liquida set publica = false, todas_lojas = false where id = 1;
update public.lojas set liquida_teste = false where not demo;

-- ---------- 2) quem pode cadastrar ofertas: só lojas de teste (ou liberadas) ----------
create or replace function public._liq_pode_loja(l public.lojas) returns boolean
language sql stable security definer set search_path = public as $$
  select l.situacao = 'ativa' and (l.demo or l.liquida_teste or (select todas_lojas from liquida where id = 1))
$$;

-- cliente de teste? (sem erro quando não há sessão)
create or replace function public._cli_teste(p_token text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select k.demo from sessoes_cliente s join clientes k on k.id = s.cliente
                   where p_token is not null and s.token_hash = _hash(p_token)), false)
$$;

-- quem vê a vitrine fechada: 'adm' vê tudo; 'teste' vê só lojas de teste; null não vê
create or replace function public._liq_quem(p_token text) returns text
language sql stable security definer set search_path = public as $$
  select case when (select publica from liquida where id = 1) then 'publico'
              when coalesce(_papel() = 'adm', false) then 'adm'
              when _cli_teste(p_token) then 'teste' end
$$;

-- ---------- 3) vitrine com prévia para clientes de teste ----------
drop function if exists public.liquida_vitrine(text, text, text, int);
drop function if exists public.liquida_oferta(bigint);
drop function if exists public.liquida_favoritas(bigint[]);

create or replace function public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina int, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; v_quem text := _liq_quem(p_token); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), ''); v_so_teste boolean := v_quem = 'teste';
begin
  select * into c from liquida where id = 1;
  if v_quem is null then
    return jsonb_build_object('fechada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'campanha_ativa', _hoje_br() between c.d1 and c.d2);
  end if;
  return jsonb_build_object(
    'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'previa', not c.publica, 'teste', v_so_teste, 'segmentos', to_jsonb(_liq_segmentos()),
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'campanha_futura', _hoje_br() < c.d1,
    'total_ofertas', (select count(*) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'total_lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'relampago', coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.relampago_fim)
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo) and now() between o.relampago_inicio and o.relampago_fim), '[]'::jsonb),
    'pagina', v_pag,
    'ofertas', coalesce((select jsonb_agg(x.j order by x.k1, x.k2, x.id) from (
        select _liq_json(o, l, false) j, o.id,
          case p_ordem when 'preco' then o.preco else -(1 - o.preco / nullif(o.preco_antes, 0)) end k1,
          case when o.destaque then 0 else 1 end k2
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
          and (p_segmento is null or p_segmento = '' or (p_segmento = '__servicos' and o.tipo = 'servico') or o.segmento = p_segmento)
          and (v_busca is null or _sem_acento(o.produto || ' ' || l.nome || ' ' || o.segmento) like '%' || _sem_acento(v_busca) || '%')
        order by k1 nulls last, k2, o.id
        offset (v_pag - 1) * v_tam limit v_tam + 1) x), '[]'::jsonb));
end $$;

create or replace function public.liquida_favoritas(p_ids bigint[], p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_quem text := _liq_quem(p_token);
begin
  if v_quem is null then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.id desc)
    from ofertas o join lojas l on l.id = o.loja
    where o.id = any((coalesce(p_ids, '{}'::bigint[]))[1:60]) and _liq_vigente(o) and l.situacao = 'ativa' and (v_quem <> 'teste' or l.demo)), '[]'::jsonb);
end $$;

create or replace function public.liquida_oferta(p_id bigint, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_quem text := _liq_quem(p_token); o ofertas%rowtype; l lojas%rowtype;
begin
  if v_quem is null then raise exception 'A vitrine ainda não está aberta.'; end if;
  select * into o from ofertas where id = p_id;
  if not found or not _liq_vigente(o) then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  select * into l from lojas where id = o.loja and situacao = 'ativa' and (v_quem <> 'teste' or demo);
  if not found then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  return _liq_json(o, l, true) || jsonb_build_object('outras',
    (select count(*) from ofertas x where x.loja = l.id and _liq_vigente(x) and x.id <> o.id));
end $$;

-- o cliente é de teste? (o passaporte mostra o link da vitrine de teste)
drop function if exists public.cliente_teste(text);
create or replace function public.cliente_teste(p_token text) returns jsonb
language sql stable security definer set search_path = public as $$ select jsonb_build_object('teste', _cli_teste(p_token)) $$;

-- ---------- 4) administração: criar e listar dados de teste ----------
-- Lojas: CNPJ 00.000.000/0002-NN, senha demo2026. Clientes: WhatsApp (00) 90000-NNNN, senha 123456.
create or replace function public.adm_teste_criar(p_lojas int, p_clientes int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i int; n int; v_cod text; v_sal text; v_lojas int := 0; v_cli int := 0;
        lojas_n text[] := array['Loja Teste Moda','Loja Teste Calçados','Loja Teste Casa','Loja Teste Papelaria','Loja Teste Brinquedos',
                                'Loja Teste Café','Loja Teste Beleza','Loja Teste Ótica','Loja Teste Pet','Loja Teste Esportes'];
        nomes text[] := array['Ana Teste','Bruno Teste','Carla Teste','Diego Teste','Elisa Teste','Fábio Teste','Gabi Teste','Hugo Teste',
                              'Iara Teste','João Teste','Kátia Teste','Luís Teste','Marta Teste','Nico Teste','Olga Teste','Pedro Teste',
                              'Rita Teste','Saulo Teste','Tânia Teste','Vera Teste'];
begin
  perform _so_adm();
  if coalesce(p_lojas, 0) not between 0 and 10 or coalesce(p_clientes, 0) not between 0 and 20 then raise exception 'Até 10 lojas e 20 clientes de teste.'; end if;
  for i in 1..coalesce(p_lojas, 0) loop
    n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
    exit when n > 99;
    v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
    insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, sal, senha_hash, termo_versao, termo_em,
                       endereco, horario, contato, lat, lng, experiencia)
    values (v_cod, lojas_n[1 + (n - 1) % 10] || ' ' || n, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null, 'ativa', true,
            v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
            'Rua de Teste, ' || (100 + n), 'seg a sex 8h30 às 18h30, sáb 8h30 às 12h', '(55) 99999-00' || lpad(n::text, 2, '0'),
            -28.6578 + (random() - 0.5) * 0.01, -56.0045 + (random() - 0.5) * 0.01, 'Experiência de teste');
    v_lojas := v_lojas + 1;
  end loop;
  for i in 1..coalesce(p_clientes, 0) loop
    n := coalesce((select max(substr(whatsapp, 8)::int) from clientes where demo and whatsapp ~ '^0090000[0-9]{4}$'), 0) + 1;
    exit when n > 9999;
    v_sal := replace(gen_random_uuid()::text, '-', '');
    insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, demo)
    values (nomes[1 + (n - 1) % 20] || ' ' || n, '0090000' || lpad(n::text, 4, '0'), v_sal, _hash(v_sal || '123456'), 'teste', now(), true);
    v_cli := v_cli + 1;
  end loop;
  return jsonb_build_object('lojas', v_lojas, 'clientes', v_cli);
end $$;

create or replace function public.adm_teste_lista() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return jsonb_build_object(
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('nome', nome, 'codigo', codigo, 'cnpj', cnpj,
                 'ofertas', (select count(*) from ofertas o where o.loja = l.id)) order by codigo)
               from lojas l where demo and sal is not null and senha_hash is not null), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', nome, 'whatsapp', whatsapp) order by whatsapp)
               from clientes where demo and whatsapp ~ '^0090000[0-9]{4}$'), '[]'::jsonb),
    'outros', jsonb_build_object('lojas', (select count(*) from lojas where demo), 'clientes', (select count(*) from clientes where demo)));
end $$;

-- ---------- 5) permissões ----------
revoke execute on function
  public._cli_teste(text), public._liq_quem(text),
  public.liquida_vitrine(text, text, text, int, text), public.liquida_favoritas(bigint[], text), public.liquida_oferta(bigint, text),
  public.cliente_teste(text), public.adm_teste_criar(int, int), public.adm_teste_lista()
from public, anon, authenticated;
grant execute on function
  public.liquida_vitrine(text, text, text, int, text), public.liquida_favoritas(bigint[], text), public.liquida_oferta(bigint, text),
  public.cliente_teste(text)
to anon, authenticated;
grant execute on function public.adm_teste_criar(int, int), public.adm_teste_lista() to authenticated;
