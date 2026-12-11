-- =====================================================================
-- CIRCUITO DO COMÉRCIO · separar o ambiente de testes do Natal
-- Rode no SQL Editor, uma vez, DEPOIS do 24-traduzir-experiencias.sql.
--
-- O banco continua sendo UM SÓ: quem já tem cadastro no Circuito entra
-- no Liquida com o mesmo WhatsApp e a mesma senha, sem recadastro.
-- O que muda é que loja e cliente de teste passam a ser invisíveis em
-- TODA a parte do Natal: mapa, lista de lojas, carimbo, painel do adm,
-- painel da entidade e relatórios. Eles só existem na vitrine.
-- =====================================================================

-- ---------- 1) marca de teste ----------
alter table public.lojas    add column if not exists teste boolean not null default false;
alter table public.clientes add column if not exists teste boolean not null default false;

-- lojas TESTE01, TESTE02… e clientes (00) 90000-NNNN já criados
update public.lojas    set teste = true where codigo ~ '^TESTE[0-9]{2}$';
update public.clientes set teste = true where demo and whatsapp ~ '^0090000[0-9]{4}$';

create index if not exists lojas_teste_idx    on public.lojas (teste)    where teste;
create index if not exists clientes_teste_idx on public.clientes (teste) where teste;

-- ---------- 2) lista e mapa de lojas do cliente (Natal) ----------
create or replace function public.lojas_publicas() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
           'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'experiencia_es', l.experiencia_es,
           'lat', l.lat, 'lng', l.lng) order by l.nome), '[]'::jsonb)
  from lojas l where l.situacao = 'ativa' and not l.teste
$$;

-- ---------- 3) carimbo: loja de teste não carimba no Natal ----------
create or replace function public.pedir_carimbo(p_token text, p_codigo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype; l lojas%rowtype; n int;
begin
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

-- ---------- 4) painel do adm: sem lojas e clientes de teste ----------
-- (eles continuam na aba Testes, com senha, código e contagem de ofertas)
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
      'demo', (select count(*) from clientes where demo) + (select count(*) from lojas where demo)),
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

-- ---------- 5) relatórios: sem teste ----------
-- mesmos relatórios de antes, só com o filtro de teste
create or replace function public.adm_crm(p_busca text, p_segmento text, p_loja uuid, p_min int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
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
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja where k.edicao = v_ed and k.cliente = c.id) lojas,
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra') lojas_compra,
        (select min(s.ordem) from sorteios s join cupons q on q.id = s.cupom where s.edicao = v_ed and q.cliente = c.id) premio
      from clientes c
      where not c.teste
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
end $$;

create or replace function public.adm_carimbos(p_loja uuid, p_tipo text, p_de date, p_ate date, p_busca text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  return coalesce((select jsonb_agg(x.j) from (
    select jsonb_build_object('em', k.criado_em, 'cliente', c.nome, 'whatsapp', c.whatsapp, 'loja', l.nome, 'tipo', k.tipo) j
    from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja
    where k.edicao = v_ed and not c.teste and not l.teste
      and (p_loja is null or k.loja = p_loja)
      and (coalesce(p_tipo, '') = '' or k.tipo = p_tipo)
      and (p_de is null or (k.criado_em at time zone 'America/Sao_Paulo')::date >= p_de)
      and (p_ate is null or (k.criado_em at time zone 'America/Sao_Paulo')::date <= p_ate)
      and (coalesce(p_busca, '') = '' or c.nome ilike '%' || p_busca || '%')
    order by k.criado_em desc, k.id desc
    limit 5000) x), '[]'::jsonb);
end $$;

-- ---------- 6) novas lojas e clientes de teste já nascem marcados ----------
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
    insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash, termo_versao, termo_em,
                       endereco, horario, contato, lat, lng, experiencia, liquida_teste)
    values (v_cod, lojas_n[1 + (n - 1) % 10] || ' ' || n, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null, 'ativa', true, true,
            v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
            'Rua de Teste, ' || (100 + n), 'seg a sex 8h30 às 18h30, sáb 8h30 às 12h', '(55) 99999-00' || lpad(n::text, 2, '0'),
            -28.6578 + (random() - 0.5) * 0.01, -56.0045 + (random() - 0.5) * 0.01, 'Experiência de teste', true);
    v_lojas := v_lojas + 1;
  end loop;
  for i in 1..coalesce(p_clientes, 0) loop
    n := coalesce((select max(substr(whatsapp, 8)::int) from clientes where demo and whatsapp ~ '^0090000[0-9]{4}$'), 0) + 1;
    exit when n > 9999;
    v_sal := replace(gen_random_uuid()::text, '-', '');
    insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, demo, teste)
    values (nomes[1 + (n - 1) % 20] || ' ' || n, '0090000' || lpad(n::text, 4, '0'), v_sal, _hash(v_sal || '123456'), 'teste', now(), true, true);
    v_cli := v_cli + 1;
  end loop;
  return jsonb_build_object('lojas', v_lojas, 'clientes', v_cli);
end $$;

-- ---------- 7) vitrine aberta (só o site do Liquida tem essas páginas) ----------
-- O site de produção não leva as pastas /liquida/ e /ofertas/, então abrir a
-- vitrine aqui não muda nada no Natal: quem acessa é só o site de testes.
update public.liquida set publica = true where id = 1;

-- ---------- 8) permissões (as mesmas de antes) ----------
revoke execute on function
  public.lojas_publicas(), public.pedir_carimbo(text, text), public.painel_adm(),
  public.adm_crm(text, text, uuid, int), public.adm_carimbos(uuid, text, date, date, text), public.adm_teste_criar(int, int)
from public, anon, authenticated;
grant execute on function public.lojas_publicas(), public.pedir_carimbo(text, text) to anon, authenticated;
grant execute on function public.painel_adm(),
  public.adm_crm(text, text, uuid, int), public.adm_carimbos(uuid, text, date, date, text), public.adm_teste_criar(int, int) to authenticated;

-- ---------- 9) conferência ----------
select (select count(*) from public.lojas where teste)    as lojas_de_teste,
       (select count(*) from public.clientes where teste) as clientes_de_teste,
       (select count(*) from public.lojas where situacao = 'ativa' and not teste) as lojas_do_natal,
       (select publica from public.liquida where id = 1)  as vitrine_aberta;
