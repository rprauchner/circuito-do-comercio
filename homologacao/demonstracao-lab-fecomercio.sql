-- =====================================================================
-- DEMONSTRAÇÃO PARA O LAB FECOMÉRCIO (só para o banco de HOMOLOGAÇÃO)
-- Rode no projeto circuito-homologacao, depois do script 73. NUNCA no real.
--
-- Cria uma cidade fictícia, "Cidade Exemplo" (endereço /exemplo/ no site de
-- testes), separada de São Borja e sem a Liquida:
--   - a entidade fictícia "Entidade Exemplo", organizadora da cidade;
--   - uma edição aberta para carimbos até 31/01/2027 (3 carimbos por cupom);
--   - 12 lojas fictícias, com segmento, associadas ou não, experiências e 4 prêmios montados;
--   - 40 participantes fictícios com carimbos dos últimos dois dias;
--   - 10 passaportes vazios para o grupo testar;
--   - convite de associação e selo ligados, com 2 pedidos de associação.
-- O acesso da entidade vai para o usuário lab@circuitodocomercio.com.br, se ele
-- já existir em Authentication > Users. Se não existir, crie e rode de novo.
--   - uma edição anterior encerrada (Circuito de Inverno), para o comparativo.
-- Pode rodar mais de uma vez: só cria o que ainda falta e confere o acesso da entidade.
-- =====================================================================
do $t$
declare
  v_ed bigint; v_uid uuid; v_msg text; v_sal text; v_cli uuid; i int; j int; k int; n int;
  v_ts timestamptz; v_criou boolean := false; v_cli_s bigint;
  lj record;
  lojas_def jsonb := '[
    ["EXE01","Moda Bella","MB","Moda e calçados",true,"#D9467A","Rua das Flores, 120","Prova de looks com consultora de estilo"],
    ["EXE02","Calçados Passo Firme","PF","Moda e calçados",true,"#1D2A44","Avenida Central, 455",null],
    ["EXE03","Brinquedos Arco-Íris","BA","Infantil e brinquedos",true,"#F0532D","Rua do Comércio, 78","Espaço de brincar para as crianças enquanto os pais compram"],
    ["EXE04","Casa & Cia","CC","Casa e decoração",false,"#2E7D5B","Rua São João, 310",null],
    ["EXE05","Café do Largo","CL","Bares, restaurantes e cafés",true,"#7A4A2A","Praça da Matriz, 12","Degustação de café coado na hora"],
    ["EXE06","Farmácia Bem Viver","BV","Farmácia e saúde",false,"#2B7BB9","Avenida Central, 980",null],
    ["EXE07","Ótica Visão Clara","VC","Ótica, joias e relógios",true,"#5B3FA0","Rua das Flores, 45","Ajuste e limpeza de óculos na hora"],
    ["EXE08","Papelaria Ponto Final","PP","Papelaria e livraria",false,"#E0A100","Rua do Comércio, 210",null],
    ["EXE09","Esporte Total","ET","Esporte e lazer",false,"#0F8A8A","Avenida Brasil, 77",null],
    ["EXE10","Beleza Pura Estética","BP","Beleza e estética",true,"#C2185B","Rua São João, 18","Maquiagem expressa de 10 minutos"],
    ["EXE11","Pet Amigo","PA","Pet e agropecuária",false,"#6D8B2F","Avenida Brasil, 640",null],
    ["EXE12","TecCell Informática","TC","Informática e celulares",false,"#37474F","Avenida Central, 22",null]]';
  pesos int[] := array[14,12,11,9,9,7,6,5,4,3,1,0];
  nomes text[] := array['Ana','Bruno','Carla','Diego','Elisa','Fábio','Gabriela','Hugo','Isabel','João','Karen','Lucas','Mariana','Nelson',
                        'Olívia','Paulo','Queila','Rafael','Sofia','Tiago'];
  sobren text[] := array['Lima','Souza','Pereira','Costa','Rocha'];
begin
  if to_regclass('public.associacao_config') is null or to_regproc('public.adm_nao_associadas') is null then
    raise exception 'Rode antes os scripts 71, 72 e 73.';
  end if;
  if (select count(*) from clientes where not demo and not teste) > 50 then
    raise exception 'PAREI: este parece ser o banco REAL (tem participantes de verdade). Este script é só para a homologação.';
  end if;

  if not exists (select 1 from cidades where id = 'exemplo') then
    v_criou := true;
    insert into cidades (id, nome, uf, entidades, organizador_ve_contatos, ativa)
    values ('exemplo', 'Cidade Exemplo', 'RS', 'Entidade Exemplo', false, true);

    insert into entidades (cidade, razao_social, nome_fantasia, cnpj, endereco, telefone, email, logo,
                           rep_nome, rep_cargo, rep_whatsapp, rep_email, mandato_fim, licenca_versao, licenca_aceite_em, licenca_ate, situacao)
    values ('exemplo', 'Associação Comercial de Exemplo', 'Entidade Exemplo', '11222333000181',
            'Rua do Comércio, 1, Centro, Cidade Exemplo/RS', '(00) 3000-0000', 'contato@entidadeexemplo.org.br',
            'data:image/svg+xml;utf8,<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 240 120"><rect width="240" height="120" rx="16" fill="%231D2A44"/><text x="120" y="70" font-family="Arial" font-size="28" font-weight="700" fill="%23F7A823" text-anchor="middle">EXEMPLO</text></svg>',
            'Pessoa Exemplo', 'Presidente', '00900000000', 'presidencia@entidadeexemplo.org.br',
            current_date + 365, '1.0', current_date, current_date + 365, 'ativa');

    insert into edicoes (nome, d1, d2, modo, atual, cidade, carimbos_por_cupom, visita_vale, limite_por_dia)
    values ('Circuito de Demonstração', current_date - 2, date '2027-01-31', 'aberto', true, 'exemplo', 3, true, false)
    returning id into v_ed;

    -- lojas: CNPJ 00.000.000/0003-01 a 0003-12, senha lab2026
    for i in 0 .. jsonb_array_length(lojas_def) - 1 loop
      v_sal := 'lab' || (lojas_def -> i ->> 0);
      insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, logo, situacao, demo, teste, sal, senha_hash,
                         termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, experiencia_ok,
                         segmento, associada, cidade)
      values (lojas_def -> i ->> 0, lojas_def -> i ->> 1, lojas_def -> i ->> 2, '000000000003' || lpad((i + 1)::text, 2, '0'),
              'Responsável Exemplo', null,
              'data:image/svg+xml;utf8,<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120"><circle cx="60" cy="60" r="58" fill="'
                || replace(lojas_def -> i ->> 5, '#', '%23') || '"/><text x="60" y="74" font-family="Arial" font-size="40" font-weight="700" fill="%23ffffff" text-anchor="middle">'
                || (lojas_def -> i ->> 2) || '</text></svg>',
              'ativa', true, false, v_sal, _hash(v_sal || 'lab2026'), '4.0', now(),
              (lojas_def -> i ->> 6) || ', Centro, Cidade Exemplo', 'seg a sex 8h30 às 18h30, sáb 8h30 às 12h',
              '(00) 90000-03' || lpad((i + 1)::text, 2, '0'),
              -28.6578 + ((i % 4) - 1.5) * 0.0018, -56.0045 + ((i / 4) - 1) * 0.0022,
              lojas_def -> i ->> 7, (lojas_def -> i ->> 7) is not null,
              lojas_def -> i ->> 3, (lojas_def -> i ->> 4)::boolean, 'exemplo');
    end loop;

    -- prêmios oferecidos pelas lojas (vale-compras e brindes)
    insert into premios (edicao, nome, loja, valor, situacao)
    select v_ed, x.nome, (select id from lojas where codigo = x.cod), x.valor, 'aceito'
      from (values ('Vale-compras', 'EXE01', 300::numeric), ('Vale-compras', 'EXE02', 200), ('Kit de brinquedos', 'EXE03', 150),
                   ('Vale-compras', 'EXE07', 250), ('Café da tarde para 2', 'EXE05', 80), ('Dia de beleza', 'EXE10', 180)) x(nome, cod, valor);
    -- os itens montados em 4 prêmios, do maior para o menor
    for i in 1 .. 4 loop
      insert into sorteios (edicao, ordem, qtd)
      values (v_ed, i, case i when 1 then 2 when 4 then 2 else 1 end) returning id into v_cli_s;
      update premios set sorteio = v_cli_s
       where edicao = v_ed and loja in (select id from lojas where codigo = any(case i when 1 then array['EXE01','EXE05'] when 2 then array['EXE07']
                                                                                   when 3 then array['EXE02'] else array['EXE03','EXE10'] end));
    end loop;

    -- 40 participantes fictícios, com carimbos nos dois primeiros dias
    perform setseed(0.42);
    for i in 1 .. 40 loop
      v_sal := replace(gen_random_uuid()::text, '-', '');
      insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, demo, teste, publicidade, publicidade_em)
      values (nomes[1 + (i - 1) % 20] || ' ' || sobren[1 + (i - 1) / 8 % 5] || ' (exemplo)', '0092000' || lpad(i::text, 4, '0'),
              v_sal, _hash(v_sal || replace(gen_random_uuid()::text, '-', '')), '4.0', now() - interval '3 days', true, false,
              i % 3 <> 0, case when i % 3 <> 0 then now() - interval '3 days' end)
      returning id into v_cli;
      insert into cliente_cidades (cliente, cidade) values (v_cli, 'exemplo');
      n := 1 + (i * 7) % 5;                                   -- de 1 a 5 lojas por pessoa
      for lj in
        select l.id, row_number() over () r
          from lojas l
          join generate_subscripts(pesos, 1) g on l.codigo = 'EXE' || lpad(g::text, 2, '0')
         where l.cidade = 'exemplo' and pesos[g] > 0
         order by -ln(random()) / pesos[g]
         limit n
      loop
        v_ts := (current_date - 2) + interval '9 hours' + (floor(random() * 2)) * interval '1 day' + random() * interval '9 hours';
        insert into carimbos (edicao, cliente, loja, tipo, criado_em, periodo) values (v_ed, v_cli, lj.id, 'visita', v_ts, '');
        if random() < 0.55 then
          insert into carimbos (edicao, cliente, loja, tipo, criado_em, periodo) values (v_ed, v_cli, lj.id, 'compra', v_ts + interval '12 minutes', '');
        end if;
      end loop;
      for j in 1 .. 3 loop perform _cupom(v_ed, v_cli); end loop;
    end loop;

    -- 10 passaportes vazios para o grupo: WhatsApp (00) 91000-0001 a 0010, senha lab2026
    for i in 1 .. 10 loop
      v_sal := replace(gen_random_uuid()::text, '-', '');
      insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, demo, teste)
      values ('Participante Lab ' || i, '0091000' || lpad(i::text, 4, '0'), v_sal, _hash(v_sal || 'lab2026'), '4.0', now(), false, false)
      returning id into v_cli;
      insert into cliente_cidades (cliente, cidade) values (v_cli, 'exemplo');
    end loop;

    -- convite de associação e selo ligados, com dois pedidos de lojas não associadas
    insert into associacao_config (cidade, convite_ativo, selo_ativo, convite)
    values ('exemplo', true, true, 'Lojas associadas têm participação garantida nas próximas edições do Circuito e apoio da entidade na divulgação.')
    on conflict (cidade) do update set convite_ativo = true, selo_ativo = true, convite = excluded.convite;
    insert into associacao_pedidos (loja, cidade, situacao, pedido_em)
    select id, 'exemplo', 'pedido', now() - interval '5 hours' from lojas where codigo in ('EXE04', 'EXE09');
  end if;

  select id into v_uid from auth.users where lower(email) = 'lab@circuitodocomercio.com.br';
  if v_uid is not null and not exists (select 1 from equipe where usuario = v_uid and papel = 'adm') then
    insert into equipe (usuario, papel, entidade, cidade) values (v_uid, 'organizador', 'Entidade Exemplo', 'exemplo')
    on conflict (usuario) do update set papel = 'organizador', entidade = excluded.entidade, cidade = excluded.cidade;
    v_msg := 'Acesso da entidade liberado para lab@circuitodocomercio.com.br.';
  else
    v_msg := 'Acesso da entidade NÃO criado: crie o usuário lab@circuitodocomercio.com.br em Authentication > Users e rode este script de novo.';
  end if;
  perform set_config('circuito.msg', case when v_criou then 'Cidade Exemplo criada. ' else 'A Cidade Exemplo já existia: nada foi recriado. ' end || v_msg, false);
end $t$;

-- Uma edição anterior, já encerrada, para a tela "Comparativo" ter o que comparar.
do $t$
declare v_ed bigint; v_cli uuid; lj record; i int := 0; n int; v_ts timestamptz;
  pesos int[] := array[10,9,12,6,7,0,5,4,0,6,3,0];
begin
  if not exists (select 1 from cidades where id = 'exemplo') or exists (select 1 from edicoes where cidade = 'exemplo' and not atual) then return; end if;
  insert into edicoes (nome, d1, d2, modo, atual, cidade, carimbos_por_cupom, visita_vale, limite_por_dia, encerrada_em, exp_arquivadas)
  values ('Circuito de Inverno', date '2026-07-10', date '2026-07-11', 'auto', false, 'exemplo', 5, true, false, timestamptz '2026-07-11 21:00-03', true)
  returning id into v_ed;
  insert into edicao_experiencias (edicao, loja, texto, ok)
  select v_ed, id, experiencia, true from lojas where codigo in ('EXE03', 'EXE05');
  insert into premios (edicao, nome, loja, valor, situacao)
  select v_ed, 'Vale-compras', id, 150, 'aceito' from lojas where codigo in ('EXE01', 'EXE03', 'EXE05');
  perform setseed(0.17);
  -- 8 participantes que só estiveram na edição anterior
  for i in 1 .. 8 loop
    insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, demo, teste)
    values ('Participante de Inverno ' || i || ' (exemplo)', '0093000' || lpad(i::text, 4, '0'), 'inv' || i, _hash('inv' || i || gen_random_uuid()::text), '4.0', timestamptz '2026-07-09 12:00-03', true, false)
    returning id into v_cli;
    insert into cliente_cidades (cliente, cidade) values (v_cli, 'exemplo');
  end loop;
  i := 0;
  for v_cli in select id from clientes where (whatsapp like '0092000%' and right(whatsapp, 2)::int <= 16) or whatsapp like '0093000%' order by whatsapp loop
    i := i + 1; n := 1 + (i * 3) % 4;
    for lj in
      select l.id from lojas l join generate_subscripts(pesos, 1) g on l.codigo = 'EXE' || lpad(g::text, 2, '0')
       where l.cidade = 'exemplo' and pesos[g] > 0 order by -ln(random()) / pesos[g] limit n
    loop
      v_ts := timestamptz '2026-07-10 09:00-03' + floor(random() * 2) * interval '1 day' + random() * interval '9 hours';
      insert into carimbos (edicao, cliente, loja, tipo, criado_em, periodo) values (v_ed, v_cli, lj.id, 'visita', v_ts, '');
      if random() < 0.4 then
        insert into carimbos (edicao, cliente, loja, tipo, criado_em, periodo) values (v_ed, v_cli, lj.id, 'compra', v_ts + interval '10 minutes', '');
      end if;
    end loop;
    perform _cupom(v_ed, v_cli);
  end loop;
  perform set_config('circuito.msg', current_setting('circuito.msg') || ' Edição anterior (Circuito de Inverno) criada para o comparativo.', false);
end $t$;

-- A região da cidade de exemplo, se o script 74 já rodou.
do $t$
begin
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'cidades' and column_name = 'regiao') then
    execute $q$update cidades set regiao = 'Região Exemplo' where id = 'exemplo' and regiao is null$q$;
  end if;
end $t$;

select 'Pronto: ' || current_setting('circuito.msg') as resultado;
