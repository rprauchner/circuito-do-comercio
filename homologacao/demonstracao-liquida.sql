-- =====================================================================
-- HOMOLOGAÇÃO · DADOS DE DEMONSTRAÇÃO DA LIQUIDA (só para o banco de TESTES)
-- Rode no projeto circuito-homologacao, depois do script 78. NUNCA no real.
--
-- Serve para ver a tela "Liquida" do painel com números, sem precisar
-- cadastrar ofertas e simular visitas à mão. Cria, nas lojas de exemplo
-- de São Borja:
--   - 14 ofertas em 7 lojas: 11 na vitrine, 2 em conferência e 1 retirada;
--   - visualizações e cliques (WhatsApp e Como chegar) em cada oferta;
--   - 10 reservas em situações diferentes e 9 vendas informadas ("Vendi");
--   - 1 aviso do público e chegadas por canal de divulgação.
-- A campanha fica em andamento (começou anteontem, termina em 3 dias),
-- com a vitrine aberta e todas as lojas liberadas. As datas e o nome
-- podem ser trocados depois, em Liquida > Gestão > Ajustes da campanha.
--
-- Se São Borja já tiver alguma oferta, o script para e não mexe em nada.
-- Para recriar a demonstração: Liquida > Gestão > Limpeza > "Apagar todas
-- as ofertas", e rode de novo (as reservas, vendas e chegadas de teste
-- que sobrarem em São Borja são apagadas antes de criar as novas).
-- =====================================================================
do $t$
declare v_n int;
begin
  if not exists (select 1 from segredos where chave = 'ambiente' and valor = 'testes') then
    raise exception 'PAREI: este banco não está marcado como ambiente de testes. Estes dados são só para a homologação.';
  end if;
  if (select count(*) from clientes where not demo and not teste) > 50 then
    raise exception 'PAREI: este parece ser o banco REAL (tem participantes de verdade). Estes dados são só para a homologação.';
  end if;
  if to_regprocedure('public.adm_origens()') is null then
    raise exception 'PAREI: rode antes os scripts até o 78.';
  end if;
  if (select count(*) from lojas where cidade = 'sao-borja' and codigo in ('DEMO01','DEMO02','DEMO05','DEMO06','DEMO07','DEMO08','DEMO10','DEMO11') and demo) < 8 then
    raise exception 'PAREI: não achei as lojas de exemplo de São Borja (DEMO01 a DEMO12). Este script é para o banco de testes montado pelas partes 1 a 4.';
  end if;
  if exists (select 1 from ofertas o join lojas l on l.id = o.loja and l.cidade = 'sao-borja') then
    raise exception 'NADA FOI ALTERADO: São Borja já tem ofertas. Para recriar a demonstração, apague as ofertas em Liquida > Gestão > Limpeza e rode de novo.';
  end if;

  -- sobras de testes anteriores em São Borja (as ofertas já foram apagadas pelo painel)
  delete from oferta_vendas v using lojas l where l.id = v.loja and l.cidade = 'sao-borja';
  delete from reservas r using lojas l where l.id = r.loja and l.cidade = 'sao-borja';
  delete from origens_visitas where cidade = 'sao-borja';

  -- campanha em andamento, vitrine aberta
  update liquida set d1 = _hoje_br() - 2, d2 = _hoje_br() + 3, publica = true, todas_lojas = true where cidade = 'sao-borja';
  if not found then
    insert into liquida (id, cidade, nome, d1, d2, publica, todas_lojas, min_ofertas)
    values ((select coalesce(max(id), 0) + 1 from liquida), 'sao-borja', 'Liquida São Borja 2027', _hoje_br() - 2, _hoje_br() + 3, true, true, 5);
  end if;
  insert into modulos_cidade (cidade, modulo, ativo, desde) values ('sao-borja', 'liquida', true, _hoje_br())
  on conflict (cidade, modulo) do update set ativo = true, ate = null;
  -- as 7 lojas com oferta aceitaram o compromisso da vitrine; a DEMO01 aceitou e ainda não publicou
  update lojas set liquida_termo_em = coalesce(liquida_termo_em, now())
   where cidade = 'sao-borja' and codigo in ('DEMO01','DEMO02','DEMO05','DEMO06','DEMO07','DEMO08','DEMO10','DEMO11');

  -- ofertas
  insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, situacao, motivo, tipo)
  select l.id, v.produto, v.seg, v.antes, v.preco, v.pag, v.qt, v.sit, v.motivo, 'oferta'
    from (values
      ('DEMO07', 'Boneca de pano',              'Brinquedos',        120.00,  79.90, 'Pix ou cartão',   10, 'aprovada', null),
      ('DEMO07', 'Quebra-cabeça 500 peças',     'Brinquedos',         90.00,  59.90, 'Pix ou cartão',    6, 'aprovada', null),
      ('DEMO07', 'Carrinho de controle remoto', 'Brinquedos',        300.00,  30.00, 'Só no Pix',        2, 'pendente', 'Desconto acima de 80%'),
      ('DEMO05', 'Café especial 250 g',         'Gastronomia',        48.00,  36.00, 'Pix ou cartão',   20, 'aprovada', null),
      ('DEMO05', 'Kit degustação de cafés',     'Gastronomia',       150.00,  99.00, 'Pix ou cartão',    5, 'aprovada', null),
      ('DEMO02', 'Tênis casual',                'Moda e calçados',   299.90, 199.90, '3x sem juros',     8, 'aprovada', null),
      ('DEMO02', 'Sandália de couro',           'Moda e calçados',   180.00, 129.90, '3x sem juros',     4, 'aprovada', null),
      ('DEMO02', 'Bota de inverno',             'Moda e calçados',   400.00, 240.00, '3x sem juros',     3, 'retirada', 'Acabou o estoque'),
      ('DEMO10', 'Liquidificador 900 W',        'Casa e decoração',  320.00, 249.00, '5x sem juros',     5, 'aprovada', null),
      ('DEMO11', 'Ração 15 kg',                 'Outros',            210.00, 179.90, 'Pix ou cartão',    7, 'aprovada', null),
      ('DEMO11', 'Coleira com plaquinha',       'Outros',             60.00,  45.00, 'Chame no 55 99999-0000', 3, 'pendente', 'Texto com telefone'),
      ('DEMO06', 'Vestido de verão',            'Moda e calçados',   189.00, 129.00, '3x sem juros',     6, 'aprovada', null),
      ('DEMO06', 'Blusa de linho',              'Moda e calçados',   120.00,  84.00, '3x sem juros',     9, 'aprovada', null),
      ('DEMO08', 'Kit perfume e hidratante',    'Beleza e serviços', 210.00, 159.00, 'Pix ou cartão',    4, 'aprovada', null)
    ) v(cod, produto, seg, antes, preco, pag, qt, sit, motivo)
    join lojas l on l.codigo = v.cod and l.cidade = 'sao-borja';

  -- visualizações e cliques
  insert into oferta_contagem (oferta, tipo, n)
  select o.id, t.tipo, case t.tipo when 'ver' then v.ver when 'whatsapp' then v.wa else v.rota end
    from (values
      ('Boneca de pano', 163, 12, 4), ('Quebra-cabeça 500 peças', 86, 5, 2), ('Café especial 250 g', 132, 11, 6), ('Kit degustação de cafés', 155, 9, 3),
      ('Tênis casual', 278, 24, 7), ('Sandália de couro', 140, 10, 3), ('Bota de inverno', 61, 4, 1), ('Liquidificador 900 W', 96, 8, 2),
      ('Ração 15 kg', 121, 7, 5), ('Vestido de verão', 204, 19, 4), ('Blusa de linho', 117, 6, 2), ('Kit perfume e hidratante', 88, 5, 1)
    ) v(produto, ver, wa, rota)
    join ofertas o on o.produto = v.produto join lojas l on l.id = o.loja and l.cidade = 'sao-borja'
    cross join (values ('ver'), ('whatsapp'), ('rota')) t(tipo);

  -- um aviso do público
  insert into oferta_avisos (oferta, texto)
  select o.id, 'O preço anterior não confere com o que vi na loja.' from ofertas o join lojas l on l.id = o.loja and l.cidade = 'sao-borja' where o.produto = 'Tênis casual';

  -- reservas: nome e telefone fictícios (aparecem só para a loja)
  insert into reservas (codigo, oferta, loja, nome, whatsapp, produto, preco, quantidade, situacao, criado_em, respondido_em, encerrado_em, expira_em)
  select 'D' || lpad(v.k::text, 3, '0'), o.id, o.loja, 'Cliente de exemplo ' || v.k, '55559000' || lpad(v.k::text, 4, '0'), o.produto, o.preco, v.qt, v.sit,
         now() - make_interval(hours => v.h),
         case when v.sit <> 'pedida' then now() - make_interval(hours => v.h - 1) end,
         case when v.sit in ('retirada', 'nao_veio', 'cancelada', 'recusada') then now() - make_interval(hours => v.h - 2) end,
         case when v.k = 9 then now() - interval '3 hours' else now() + interval '20 hours' end
    from (values
      (1, 'Boneca de pano', 1, 'retirada', 40), (2, 'Boneca de pano', 2, 'retirada', 30), (3, 'Tênis casual', 1, 'retirada', 28), (4, 'Tênis casual', 1, 'confirmada', 5),
      (5, 'Café especial 250 g', 3, 'retirada', 20), (6, 'Liquidificador 900 W', 1, 'nao_veio', 44), (7, 'Ração 15 kg', 1, 'recusada', 26), (8, 'Vestido de verão', 2, 'pedida', 1),
      (9, 'Sandália de couro', 1, 'pedida', 30), (10, 'Kit degustação de cafés', 1, 'cancelada', 12)
    ) v(k, produto, qt, sit, h)
    join ofertas o on o.produto = v.produto join lojas l on l.id = o.loja and l.cidade = 'sao-borja';

  -- vendas que as lojas informaram no botão "Vendi"
  insert into oferta_vendas (oferta, loja, produto, preco, quantidade, baixou, criado_em)
  select o.id, o.loja, o.produto, o.preco, v.qt, v.qt, now() - make_interval(hours => v.h)
    from (values
      ('Boneca de pano', 2, 3), ('Quebra-cabeça 500 peças', 1, 26), ('Café especial 250 g', 4, 2), ('Café especial 250 g', 2, 50), ('Tênis casual', 1, 4), ('Tênis casual', 2, 27),
      ('Liquidificador 900 W', 1, 46), ('Vestido de verão', 3, 9), ('Kit perfume e hidratante', 1, 31)
    ) v(produto, qt, h)
    join ofertas o on o.produto = v.produto join lojas l on l.id = o.loja and l.cidade = 'sao-borja';

  -- chegadas pelos links de divulgação
  insert into origens_visitas (cidade, dia, origem, pagina, n) values
    ('sao-borja', _hoje_br(), 'ig', 'liquida', 14), ('sao-borja', _hoje_br() - 1, 'ig', 'liquida', 31), ('sao-borja', _hoje_br() - 2, 'ig', 'liquida', 22),
    ('sao-borja', _hoje_br(), 'wa', 'liquida', 22), ('sao-borja', _hoje_br() - 1, 'wa', 'liquida', 40), ('sao-borja', _hoje_br() - 2, 'wa', 'liquida', 35),
    ('sao-borja', _hoje_br(), 'loja', 'liquida', 9), ('sao-borja', _hoje_br() - 1, 'loja', 'liquida', 17),
    ('sao-borja', _hoje_br() - 1, 'qr', 'liquida', 5), ('sao-borja', _hoje_br() - 1, 'tela', 'liquida', 3);

  select count(*) into v_n from ofertas o join lojas l on l.id = o.loja and l.cidade = 'sao-borja';
  raise notice 'Demonstração da Liquida criada: % ofertas.', v_n;
end $t$;

select 'Pronto: demonstração da Liquida em São Borja. Ofertas: '
       || (select count(*) from ofertas o join lojas l on l.id = o.loja and l.cidade = 'sao-borja')
       || ', reservas: ' || (select count(*) from reservas r join lojas l on l.id = r.loja and l.cidade = 'sao-borja')
       || ', vendas informadas: ' || (select count(*) from oferta_vendas v join lojas l on l.id = v.loja and l.cidade = 'sao-borja') || '.' as resultado;
