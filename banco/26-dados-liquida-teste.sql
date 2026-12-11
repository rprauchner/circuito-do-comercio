-- =====================================================================
-- LIQUIDA · AMBIENTE DE TESTES — 10 empresas fictícias com 30 produtos cada
-- Rode no SQL Editor DEPOIS do 25-separar-testes-do-natal.sql.
-- Tudo marcado como teste: não aparece em nenhuma tela do Natal.
-- As lojas entram no painel com CNPJ 00.000.000/0002-NN e senha demo2026.
-- Para apagar tudo isto depois: aba Testes do adm, "Apagar o ambiente de testes".
-- =====================================================================

do $$
declare
  v_loja uuid; n int; v_cod text; v_sal text; v_seg text;
  v_antes numeric; v_preco numeric; v_desc int; i int;
  v_nomes text[]; v_tipo text; v_pix int; v_val date; v_dest boolean;
  v_ri timestamptz; v_rf timestamptz;
begin
  -- ---------- Moda Fictícia ----------
  n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
  v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash,
                     termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, liquida_teste, faz_entrega)
  values (v_cod, $n$Moda Fictícia$n$, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null,
          'ativa', true, true, v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
          $e$Rua Aparício Mariense, 1120$e$, $h$seg a sex 9h às 19h, sáb 9h às 13h$h$, '(55) 99999-00' || lpad(n::text, 2, '0'),
          -28.6578 + (random() - 0.5) * 0.02, -56.0045 + (random() - 0.5) * 0.02,
          'Loja fictícia criada para testar a vitrine de ofertas.', true, true)
  returning id into v_loja;

  v_nomes := array['Vestido midi floral','Blusa de linho','Calça wide leg','Camisa social slim','Saia plissada','Jaqueta jeans','Blazer alfaiataria','Macacão pantalona','Shorts alfaiataria','Camiseta básica algodão','Tricô gola alta','Cardigã canelado','Vestido longo festa','Conjunto moletom','Calça cargo','Camisa xadrez flanela','Top cropped','Legging fitness','Pijama longo','Robe atoalhado','Casaco puffer','Colete alfaiataria','Kimono estampado','Body manga longa','Bermuda sarja','Camisa polo piquê','Regata canelada','Saia jeans','Vestido chemise','Blusa de tricô'];
  v_seg := $s$Moda e calçados$s$;
  for i in 1..30 loop
    v_tipo  := case when false and i % 3 = 0 then 'servico' else 'oferta' end;
    v_desc  := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then 45 + (n % 3) * 5 else 10 + ((i * 7) + n * 4) % (18 + (n % 7) * 5) end;
    v_antes := round((39 + ((i * 37) % 60) * 5.2542)::numeric, 2);
    v_preco := round(v_antes * (100 - v_desc) / 100, 2);
    v_dest  := (v_tipo = 'oferta' and i % 8 = 0);
    v_pix   := case when i % 5 = 0 then 5 + (i % 3) * 5 else null end;
    v_val   := case when i % 6 = 0 then _hoje_br() + (10 + i)::int else null end;
    v_ri    := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then now() - ((n % 2 + 1) || ' hour')::interval else null end;
    v_rf    := case when v_ri is not null then now() + ((2 + n % 6) || ' hour')::interval else null end;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque,
                         relampago_inicio, relampago_fim, situacao, tipo, valida_ate, pix_desconto, criado_em)
    values (v_loja, v_nomes[i], v_seg,
            case when v_tipo = 'oferta' then v_antes end,
            case when v_tipo = 'oferta' then v_preco else round(v_antes, 2) end,
            case when i % 4 = 0 then 'Pix, débito e crédito em até 3x' when i % 4 = 1 then 'Crédito em até 6x sem juros' else null end,
            case when i % 7 = 0 then 2 + (i % 5) else null end,
            v_dest, v_ri, v_rf, 'aprovada', v_tipo, v_val, v_pix, now() - (i || ' minutes')::interval);
  end loop;

  -- ---------- Calçados do Pampa ----------
  n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
  v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash,
                     termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, liquida_teste, faz_entrega)
  values (v_cod, $n$Calçados do Pampa$n$, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null,
          'ativa', true, true, v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
          $e$Av. Presidente Vargas, 2310$e$, $h$seg a sex 8h30 às 18h30, sáb 8h30 às 12h30$h$, '(55) 99999-00' || lpad(n::text, 2, '0'),
          -28.6578 + (random() - 0.5) * 0.02, -56.0045 + (random() - 0.5) * 0.02,
          'Loja fictícia criada para testar a vitrine de ofertas.', true, false)
  returning id into v_loja;

  v_nomes := array['Tênis branco couro','Tênis de corrida','Bota cano curto','Bota texana','Sandália anabela','Rasteirinha trançada','Sapatilha bico fino','Mocassim couro','Chinelo slide','Tênis casual lona','Scarpin salto 7','Sandália salto bloco','Coturno militar','Tênis infantil velcro','Sapato social bico fino','Papete masculina','Tamanco madeira','Tênis plataforma','Bota over the knee','Sapato boneca','Chuteira para society','Sandália papete feminina','Tênis slip on','Bota chelsea','Sandália de tiras','Sapato oxford','Tênis de caminhada','Mule bico quadrado','Bota tratorada','Chinelo de dedo premium'];
  v_seg := $s$Moda e calçados$s$;
  for i in 1..30 loop
    v_tipo  := case when false and i % 3 = 0 then 'servico' else 'oferta' end;
    v_desc  := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then 45 + (n % 3) * 5 else 10 + ((i * 7) + n * 4) % (18 + (n % 7) * 5) end;
    v_antes := round((59 + ((i * 37) % 60) * 7.4576)::numeric, 2);
    v_preco := round(v_antes * (100 - v_desc) / 100, 2);
    v_dest  := (v_tipo = 'oferta' and i % 8 = 0);
    v_pix   := case when i % 5 = 0 then 5 + (i % 3) * 5 else null end;
    v_val   := case when i % 6 = 0 then _hoje_br() + (10 + i)::int else null end;
    v_ri    := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then now() - ((n % 2 + 1) || ' hour')::interval else null end;
    v_rf    := case when v_ri is not null then now() + ((2 + n % 6) || ' hour')::interval else null end;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque,
                         relampago_inicio, relampago_fim, situacao, tipo, valida_ate, pix_desconto, criado_em)
    values (v_loja, v_nomes[i], v_seg,
            case when v_tipo = 'oferta' then v_antes end,
            case when v_tipo = 'oferta' then v_preco else round(v_antes, 2) end,
            case when i % 4 = 0 then 'Pix, débito e crédito em até 3x' when i % 4 = 1 then 'Crédito em até 6x sem juros' else null end,
            case when i % 7 = 0 then 2 + (i % 5) else null end,
            v_dest, v_ri, v_rf, 'aprovada', v_tipo, v_val, v_pix, now() - (i || ' minutes')::interval);
  end loop;

  -- ---------- Casa & Cia Teste ----------
  n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
  v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash,
                     termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, liquida_teste, faz_entrega)
  values (v_cod, $n$Casa & Cia Teste$n$, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null,
          'ativa', true, true, v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
          $e$Rua Silveira Martins, 455$e$, $h$seg a sáb 9h às 19h$h$, '(55) 99999-00' || lpad(n::text, 2, '0'),
          -28.6578 + (random() - 0.5) * 0.02, -56.0045 + (random() - 0.5) * 0.02,
          'Loja fictícia criada para testar a vitrine de ofertas.', true, true)
  returning id into v_loja;

  v_nomes := array['Jogo de panelas 5 peças','Conjunto de taças cristal','Jogo de lençol casal','Edredom queen','Travesseiro viscoelástico','Toalha de banho gigante','Faqueiro 24 peças','Liquidificador 1200W','Air fryer 5L','Cafeteira italiana','Tapete sala 2x1,5m','Cortina blackout','Luminária de mesa','Vaso decorativo cerâmica','Quadro decorativo','Conjunto de potes herméticos','Espelho redondo 60cm','Manta de tricô','Jogo americano 4 peças','Organizador de gavetas','Cesto de roupa dobrável','Sanduicheira grill','Panela de pressão 4,5L','Jarra de vidro com tampa','Luminária de chão','Almofada decorativa','Escorredor de louça inox','Conjunto de bowls','Garrafa térmica 1L','Suporte de temperos'];
  v_seg := $s$Casa e decoração$s$;
  for i in 1..30 loop
    v_tipo  := case when false and i % 3 = 0 then 'servico' else 'oferta' end;
    v_desc  := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then 45 + (n % 3) * 5 else 10 + ((i * 7) + n * 4) % (18 + (n % 7) * 5) end;
    v_antes := round((25 + ((i * 37) % 60) * 19.7458)::numeric, 2);
    v_preco := round(v_antes * (100 - v_desc) / 100, 2);
    v_dest  := (v_tipo = 'oferta' and i % 8 = 0);
    v_pix   := case when i % 5 = 0 then 5 + (i % 3) * 5 else null end;
    v_val   := case when i % 6 = 0 then _hoje_br() + (10 + i)::int else null end;
    v_ri    := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then now() - ((n % 2 + 1) || ' hour')::interval else null end;
    v_rf    := case when v_ri is not null then now() + ((2 + n % 6) || ' hour')::interval else null end;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque,
                         relampago_inicio, relampago_fim, situacao, tipo, valida_ate, pix_desconto, criado_em)
    values (v_loja, v_nomes[i], v_seg,
            case when v_tipo = 'oferta' then v_antes end,
            case when v_tipo = 'oferta' then v_preco else round(v_antes, 2) end,
            case when i % 4 = 0 then 'Pix, débito e crédito em até 3x' when i % 4 = 1 then 'Crédito em até 6x sem juros' else null end,
            case when i % 7 = 0 then 2 + (i % 5) else null end,
            v_dest, v_ri, v_rf, 'aprovada', v_tipo, v_val, v_pix, now() - (i || ' minutes')::interval);
  end loop;

  -- ---------- Papelaria Guarani ----------
  n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
  v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash,
                     termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, liquida_teste, faz_entrega)
  values (v_cod, $n$Papelaria Guarani$n$, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null,
          'ativa', true, true, v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
          $e$Rua Marechal Deodoro, 780$e$, $h$seg a sex 8h às 18h, sáb 8h às 12h$h$, '(55) 99999-00' || lpad(n::text, 2, '0'),
          -28.6578 + (random() - 0.5) * 0.02, -56.0045 + (random() - 0.5) * 0.02,
          'Loja fictícia criada para testar a vitrine de ofertas.', true, false)
  returning id into v_loja;

  v_nomes := array['Caderno capa dura 200f','Kit canetas gel 12 cores','Mochila escolar reforçada','Estojo duplo','Agenda 2027 permanente','Bloco adesivo colorido','Marca-texto pastel','Lapiseira 0,7','Conjunto de réguas','Tesoura escolar','Cola bastão 40g','Papel sulfite A4 500f','Caderno argolado universitário','Pasta catálogo 50 envelopes','Caneta esferográfica caixa','Fichário universitário','Giz de cera 24 cores','Tinta guache 6 cores','Pincel atômico','Grampeador médio','Calculadora científica','Mapa escolar','Caderno de desenho A3','Lápis de cor 48 cores','Apontador com depósito','Borracha branca','Fita adesiva colorida','Papel cartão pacote','Quadro branco 60x40','Mouse pad escolar'];
  v_seg := $s$Papelaria$s$;
  for i in 1..30 loop
    v_tipo  := case when false and i % 3 = 0 then 'servico' else 'oferta' end;
    v_desc  := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then 45 + (n % 3) * 5 else 10 + ((i * 7) + n * 4) % (18 + (n % 7) * 5) end;
    v_antes := round((4 + ((i * 37) % 60) * 2.4576)::numeric, 2);
    v_preco := round(v_antes * (100 - v_desc) / 100, 2);
    v_dest  := (v_tipo = 'oferta' and i % 8 = 0);
    v_pix   := case when i % 5 = 0 then 5 + (i % 3) * 5 else null end;
    v_val   := case when i % 6 = 0 then _hoje_br() + (10 + i)::int else null end;
    v_ri    := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then now() - ((n % 2 + 1) || ' hour')::interval else null end;
    v_rf    := case when v_ri is not null then now() + ((2 + n % 6) || ' hour')::interval else null end;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque,
                         relampago_inicio, relampago_fim, situacao, tipo, valida_ate, pix_desconto, criado_em)
    values (v_loja, v_nomes[i], v_seg,
            case when v_tipo = 'oferta' then v_antes end,
            case when v_tipo = 'oferta' then v_preco else round(v_antes, 2) end,
            case when i % 4 = 0 then 'Pix, débito e crédito em até 3x' when i % 4 = 1 then 'Crédito em até 6x sem juros' else null end,
            case when i % 7 = 0 then 2 + (i % 5) else null end,
            v_dest, v_ri, v_rf, 'aprovada', v_tipo, v_val, v_pix, now() - (i || ' minutes')::interval);
  end loop;

  -- ---------- Mundo dos Brinquedos ----------
  n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
  v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash,
                     termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, liquida_teste, faz_entrega)
  values (v_cod, $n$Mundo dos Brinquedos$n$, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null,
          'ativa', true, true, v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
          $e$Av. Presidente Vargas, 1890$e$, $h$seg a sáb 9h30 às 19h$h$, '(55) 99999-00' || lpad(n::text, 2, '0'),
          -28.6578 + (random() - 0.5) * 0.02, -56.0045 + (random() - 0.5) * 0.02,
          'Loja fictícia criada para testar a vitrine de ofertas.', true, true)
  returning id into v_loja;

  v_nomes := array['Quebra-cabeça 500 peças','Blocos de montar 200 peças','Boneca articulada','Carrinho controle remoto','Jogo da vida','Pista de corrida com looping','Pelúcia urso grande','Massinha 12 cores','Patinete 3 rodas','Bicicleta aro 16','Triciclo infantil','Kit médico infantil','Cozinha infantil completa','Jogo de dominó','Dinossauro articulado','Casinha de boneca','Pista de carrinhos','Boneca que bebe e fala','Blocos clássicos 500 peças','Cubo mágico','Jogo de tabuleiro família','Fantasia super-herói','Bola de futebol infantil','Piscina de bolinhas','Caminhão de brinquedo','Kit ferramentas infantil','Boneco de ação','Jogo de memória','Skate infantil','Avião de brinquedo'];
  v_seg := $s$Brinquedos$s$;
  for i in 1..30 loop
    v_tipo  := case when false and i % 3 = 0 then 'servico' else 'oferta' end;
    v_desc  := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then 45 + (n % 3) * 5 else 10 + ((i * 7) + n * 4) % (18 + (n % 7) * 5) end;
    v_antes := round((19 + ((i * 37) % 60) * 11.3729)::numeric, 2);
    v_preco := round(v_antes * (100 - v_desc) / 100, 2);
    v_dest  := (v_tipo = 'oferta' and i % 8 = 0);
    v_pix   := case when i % 5 = 0 then 5 + (i % 3) * 5 else null end;
    v_val   := case when i % 6 = 0 then _hoje_br() + (10 + i)::int else null end;
    v_ri    := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then now() - ((n % 2 + 1) || ' hour')::interval else null end;
    v_rf    := case when v_ri is not null then now() + ((2 + n % 6) || ' hour')::interval else null end;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque,
                         relampago_inicio, relampago_fim, situacao, tipo, valida_ate, pix_desconto, criado_em)
    values (v_loja, v_nomes[i], v_seg,
            case when v_tipo = 'oferta' then v_antes end,
            case when v_tipo = 'oferta' then v_preco else round(v_antes, 2) end,
            case when i % 4 = 0 then 'Pix, débito e crédito em até 3x' when i % 4 = 1 then 'Crédito em até 6x sem juros' else null end,
            case when i % 7 = 0 then 2 + (i % 5) else null end,
            v_dest, v_ri, v_rf, 'aprovada', v_tipo, v_val, v_pix, now() - (i || ' minutes')::interval);
  end loop;

  -- ---------- Cantinho Gourmet ----------
  n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
  v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash,
                     termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, liquida_teste, faz_entrega)
  values (v_cod, $n$Cantinho Gourmet$n$, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null,
          'ativa', true, true, v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
          $e$Rua Padre Cacique, 212$e$, $h$ter a dom 11h às 22h$h$, '(55) 99999-00' || lpad(n::text, 2, '0'),
          -28.6578 + (random() - 0.5) * 0.02, -56.0045 + (random() - 0.5) * 0.02,
          'Loja fictícia criada para testar a vitrine de ofertas.', true, true)
  returning id into v_loja;

  v_nomes := array['Pizza grande 2 sabores','Hambúrguer artesanal duplo','Porção de batata rústica','Lasanha à bolonhesa','Risoto de camarão','Salada caesar','Sanduíche natural','Torta de limão fatia','Bolo de chocolate inteiro','Brownie recheado','Café expresso duplo','Cappuccino artesanal','Suco natural 500ml','Milk-shake 400ml','Açaí 500ml com acompanhamentos','Marmita executiva','Feijoada individual','Churrasco misto','Costela no bafo kg','Pão de queijo cento','Cesta de café da manhã','Combo família 4 lanches','Pastel de carne','Empada de frango','Quiche de alho-poró','Tábua de frios','Caldo de kenga','Sopa de abóbora','Cuca de banana','Doce de leite caseiro'];
  v_seg := $s$Gastronomia$s$;
  for i in 1..30 loop
    v_tipo  := case when false and i % 3 = 0 then 'servico' else 'oferta' end;
    v_desc  := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then 45 + (n % 3) * 5 else 10 + ((i * 7) + n * 4) % (18 + (n % 7) * 5) end;
    v_antes := round((9 + ((i * 37) % 60) * 3.0508)::numeric, 2);
    v_preco := round(v_antes * (100 - v_desc) / 100, 2);
    v_dest  := (v_tipo = 'oferta' and i % 8 = 0);
    v_pix   := case when i % 5 = 0 then 5 + (i % 3) * 5 else null end;
    v_val   := case when i % 6 = 0 then _hoje_br() + (10 + i)::int else null end;
    v_ri    := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then now() - ((n % 2 + 1) || ' hour')::interval else null end;
    v_rf    := case when v_ri is not null then now() + ((2 + n % 6) || ' hour')::interval else null end;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque,
                         relampago_inicio, relampago_fim, situacao, tipo, valida_ate, pix_desconto, criado_em)
    values (v_loja, v_nomes[i], v_seg,
            case when v_tipo = 'oferta' then v_antes end,
            case when v_tipo = 'oferta' then v_preco else round(v_antes, 2) end,
            case when i % 4 = 0 then 'Pix, débito e crédito em até 3x' when i % 4 = 1 then 'Crédito em até 6x sem juros' else null end,
            case when i % 7 = 0 then 2 + (i % 5) else null end,
            v_dest, v_ri, v_rf, 'aprovada', v_tipo, v_val, v_pix, now() - (i || ' minutes')::interval);
  end loop;

  -- ---------- Studio Beleza Teste ----------
  n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
  v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash,
                     termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, liquida_teste, faz_entrega)
  values (v_cod, $n$Studio Beleza Teste$n$, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null,
          'ativa', true, true, v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
          $e$Rua Bento Gonçalves, 640$e$, $h$ter a sáb 9h às 19h$h$, '(55) 99999-00' || lpad(n::text, 2, '0'),
          -28.6578 + (random() - 0.5) * 0.02, -56.0045 + (random() - 0.5) * 0.02,
          'Loja fictícia criada para testar a vitrine de ofertas.', true, false)
  returning id into v_loja;

  v_nomes := array['Corte feminino','Corte masculino','Escova progressiva','Hidratação capilar','Coloração completa','Mechas babylights','Manicure e pedicure','Alongamento de unhas','Design de sobrancelha','Micropigmentação de sobrancelha','Extensão de cílios','Limpeza de pele profunda','Massagem relaxante 50min','Drenagem linfática','Depilação a cera perna inteira','Maquiagem social','Penteado para festa','Barba e cabelo','Cronograma capilar 4 sessões','Botox capilar','Selagem térmica','Spa dos pés','Esmaltação em gel','Peeling de diamante','Bronzeamento natural','Shampoo profissional 1L','Máscara de reconstrução','Óleo de argan 60ml','Kit alisamento caseiro','Escova modeladora'];
  v_seg := $s$Beleza e serviços$s$;
  for i in 1..30 loop
    v_tipo  := case when true and i % 3 = 0 then 'servico' else 'oferta' end;
    v_desc  := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then 45 + (n % 3) * 5 else 10 + ((i * 7) + n * 4) % (18 + (n % 7) * 5) end;
    v_antes := round((25 + ((i * 37) % 60) * 6.1864)::numeric, 2);
    v_preco := round(v_antes * (100 - v_desc) / 100, 2);
    v_dest  := (v_tipo = 'oferta' and i % 8 = 0);
    v_pix   := case when i % 5 = 0 then 5 + (i % 3) * 5 else null end;
    v_val   := case when i % 6 = 0 then _hoje_br() + (10 + i)::int else null end;
    v_ri    := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then now() - ((n % 2 + 1) || ' hour')::interval else null end;
    v_rf    := case when v_ri is not null then now() + ((2 + n % 6) || ' hour')::interval else null end;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque,
                         relampago_inicio, relampago_fim, situacao, tipo, valida_ate, pix_desconto, criado_em)
    values (v_loja, v_nomes[i], v_seg,
            case when v_tipo = 'oferta' then v_antes end,
            case when v_tipo = 'oferta' then v_preco else round(v_antes, 2) end,
            case when i % 4 = 0 then 'Pix, débito e crédito em até 3x' when i % 4 = 1 then 'Crédito em até 6x sem juros' else null end,
            case when i % 7 = 0 then 2 + (i % 5) else null end,
            v_dest, v_ri, v_rf, 'aprovada', v_tipo, v_val, v_pix, now() - (i || ' minutes')::interval);
  end loop;

  -- ---------- Ótica Visão Clara ----------
  n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
  v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash,
                     termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, liquida_teste, faz_entrega)
  values (v_cod, $n$Ótica Visão Clara$n$, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null,
          'ativa', true, true, v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
          $e$Rua Aparício Mariense, 530$e$, $h$seg a sex 9h às 18h30, sáb 9h às 12h$h$, '(55) 99999-00' || lpad(n::text, 2, '0'),
          -28.6578 + (random() - 0.5) * 0.02, -56.0045 + (random() - 0.5) * 0.02,
          'Loja fictícia criada para testar a vitrine de ofertas.', true, false)
  returning id into v_loja;

  v_nomes := array['Armação acetato redonda','Armação metal quadrada','Óculos de sol polarizado','Lentes antirreflexo par','Lentes multifocais par','Lentes de contato mensais','Solução para lentes 360ml','Óculos infantil flexível','Clip-on solar','Armação balgriff','Lentes com proteção UV par','Óculos de grau esportivo','Estojo rígido','Cordinha para óculos','Kit limpeza de lentes','Armação titânio','Óculos de sol aviador','Lentes com filtro de luz azul par','Lupa de leitura','Óculos de natação graduado','Armação infantil silicone','Lentes fotossensíveis','Óculos de leitura +1,50','Armação gatinho','Óculos de sol redondo','Lentes de contato coloridas','Exame de vista completo','Ajuste e solda de armação','Troca de plaquetas','Armação dobrável'];
  v_seg := $s$Outros$s$;
  for i in 1..30 loop
    v_tipo  := case when false and i % 3 = 0 then 'servico' else 'oferta' end;
    v_desc  := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then 45 + (n % 3) * 5 else 10 + ((i * 7) + n * 4) % (18 + (n % 7) * 5) end;
    v_antes := round((39 + ((i * 37) % 60) * 14.4237)::numeric, 2);
    v_preco := round(v_antes * (100 - v_desc) / 100, 2);
    v_dest  := (v_tipo = 'oferta' and i % 8 = 0);
    v_pix   := case when i % 5 = 0 then 5 + (i % 3) * 5 else null end;
    v_val   := case when i % 6 = 0 then _hoje_br() + (10 + i)::int else null end;
    v_ri    := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then now() - ((n % 2 + 1) || ' hour')::interval else null end;
    v_rf    := case when v_ri is not null then now() + ((2 + n % 6) || ' hour')::interval else null end;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque,
                         relampago_inicio, relampago_fim, situacao, tipo, valida_ate, pix_desconto, criado_em)
    values (v_loja, v_nomes[i], v_seg,
            case when v_tipo = 'oferta' then v_antes end,
            case when v_tipo = 'oferta' then v_preco else round(v_antes, 2) end,
            case when i % 4 = 0 then 'Pix, débito e crédito em até 3x' when i % 4 = 1 then 'Crédito em até 6x sem juros' else null end,
            case when i % 7 = 0 then 2 + (i % 5) else null end,
            v_dest, v_ri, v_rf, 'aprovada', v_tipo, v_val, v_pix, now() - (i || ' minutes')::interval);
  end loop;

  -- ---------- Pet Amigo Fictício ----------
  n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
  v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash,
                     termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, liquida_teste, faz_entrega)
  values (v_cod, $n$Pet Amigo Fictício$n$, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null,
          'ativa', true, true, v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
          $e$Av. Juca Baptista, 77$e$, $h$seg a sáb 8h30 às 19h$h$, '(55) 99999-00' || lpad(n::text, 2, '0'),
          -28.6578 + (random() - 0.5) * 0.02, -56.0045 + (random() - 0.5) * 0.02,
          'Loja fictícia criada para testar a vitrine de ofertas.', true, true)
  returning id into v_loja;

  v_nomes := array['Ração premium cão 15kg','Ração gatos castrados 10kg','Caminha para cães média','Arranhador para gatos','Coleira peitoral','Guia retrátil 5m','Comedouro duplo inox','Bebedouro automático','Brinquedo mordedor','Bolinha sonora','Areia sanitária 12kg','Caixa de areia com tampa','Shampoo antipulgas','Antipulgas 3 doses','Vermífugo','Tapete higiênico 30un','Casinha de madeira','Transporte box nº2','Escova removedora de pelos','Cortador de unhas pet','Petisco bifinho 500g','Osso natural defumado','Sachê gatos caixa 12','Roupinha de frio pet','Banho e tosa porte pequeno','Banho e tosa porte grande','Consulta veterinária','Aplicação de vacina','Hidratação de pelagem','Corte de unhas'];
  v_seg := $s$Outros$s$;
  for i in 1..30 loop
    v_tipo  := case when false and i % 3 = 0 then 'servico' else 'oferta' end;
    v_desc  := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then 45 + (n % 3) * 5 else 10 + ((i * 7) + n * 4) % (18 + (n % 7) * 5) end;
    v_antes := round((12 + ((i * 37) % 60) * 6.9153)::numeric, 2);
    v_preco := round(v_antes * (100 - v_desc) / 100, 2);
    v_dest  := (v_tipo = 'oferta' and i % 8 = 0);
    v_pix   := case when i % 5 = 0 then 5 + (i % 3) * 5 else null end;
    v_val   := case when i % 6 = 0 then _hoje_br() + (10 + i)::int else null end;
    v_ri    := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then now() - ((n % 2 + 1) || ' hour')::interval else null end;
    v_rf    := case when v_ri is not null then now() + ((2 + n % 6) || ' hour')::interval else null end;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque,
                         relampago_inicio, relampago_fim, situacao, tipo, valida_ate, pix_desconto, criado_em)
    values (v_loja, v_nomes[i], v_seg,
            case when v_tipo = 'oferta' then v_antes end,
            case when v_tipo = 'oferta' then v_preco else round(v_antes, 2) end,
            case when i % 4 = 0 then 'Pix, débito e crédito em até 3x' when i % 4 = 1 then 'Crédito em até 6x sem juros' else null end,
            case when i % 7 = 0 then 2 + (i % 5) else null end,
            v_dest, v_ri, v_rf, 'aprovada', v_tipo, v_val, v_pix, now() - (i || ' minutes')::interval);
  end loop;

  -- ---------- Esporte Total Teste ----------
  n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
  v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash,
                     termo_versao, termo_em, endereco, horario, contato, lat, lng, experiencia, liquida_teste, faz_entrega)
  values (v_cod, $n$Esporte Total Teste$n$, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null,
          'ativa', true, true, v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
          $e$Rua Dr. Pereira, 1045$e$, $h$seg a sex 9h às 19h, sáb 9h às 13h$h$, '(55) 99999-00' || lpad(n::text, 2, '0'),
          -28.6578 + (random() - 0.5) * 0.02, -56.0045 + (random() - 0.5) * 0.02,
          'Loja fictícia criada para testar a vitrine de ofertas.', true, false)
  returning id into v_loja;

  v_nomes := array['Bicicleta aro 29 21v','Capacete ciclismo','Par de halteres 5kg','Kettlebell 12kg','Esteira dobrável','Bola de futebol campo','Bola de vôlei','Bola de basquete','Raquete de beach tennis','Kit elásticos de treino','Colchonete EVA','Corda de pular profissional','Luva de musculação','Tênis de futsal','Meião esportivo par','Camisa dry fit','Short de compressão','Garrafa squeeze 1L','Mochila esportiva','Barraca 4 pessoas','Saco de dormir','Cadeira de camping','Prancha de stand up','Caiaque individual','Rede de descanso','Bastão de trekking par','Óculos de natação','Touca de silicone','Luva de goleiro','Bomba de ar com manômetro'];
  v_seg := $s$Outros$s$;
  for i in 1..30 loop
    v_tipo  := case when false and i % 3 = 0 then 'servico' else 'oferta' end;
    v_desc  := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then 45 + (n % 3) * 5 else 10 + ((i * 7) + n * 4) % (18 + (n % 7) * 5) end;
    v_antes := round((29 + ((i * 37) % 60) * 38.3220)::numeric, 2);
    v_preco := round(v_antes * (100 - v_desc) / 100, 2);
    v_dest  := (v_tipo = 'oferta' and i % 8 = 0);
    v_pix   := case when i % 5 = 0 then 5 + (i % 3) * 5 else null end;
    v_val   := case when i % 6 = 0 then _hoje_br() + (10 + i)::int else null end;
    v_ri    := case when v_tipo = 'oferta' and n % 4 = 1 and i = (4 + n % 3) then now() - ((n % 2 + 1) || ' hour')::interval else null end;
    v_rf    := case when v_ri is not null then now() + ((2 + n % 6) || ' hour')::interval else null end;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque,
                         relampago_inicio, relampago_fim, situacao, tipo, valida_ate, pix_desconto, criado_em)
    values (v_loja, v_nomes[i], v_seg,
            case when v_tipo = 'oferta' then v_antes end,
            case when v_tipo = 'oferta' then v_preco else round(v_antes, 2) end,
            case when i % 4 = 0 then 'Pix, débito e crédito em até 3x' when i % 4 = 1 then 'Crédito em até 6x sem juros' else null end,
            case when i % 7 = 0 then 2 + (i % 5) else null end,
            v_dest, v_ri, v_rf, 'aprovada', v_tipo, v_val, v_pix, now() - (i || ' minutes')::interval);
  end loop;

end $$;

-- conferência
select l.nome, l.codigo, l.cnpj, count(o.id) as ofertas
  from public.lojas l left join public.ofertas o on o.loja = l.id
 where l.teste group by l.nome, l.codigo, l.cnpj order by l.codigo;
