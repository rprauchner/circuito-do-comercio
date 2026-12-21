# Dados de teste da Liquida: ofertas, contagens, reservas, vendas e origens em São Borja, e uma segunda cidade (Itaqui) com dados próprios.
import h
ADM='00000000-0000-0000-0000-0000000000a1'; ENT='00000000-0000-0000-0000-0000000000e1'; ITA='00000000-0000-0000-0000-0000000000b1'
def usuarios(D):
    o,e=h.sq(D, "insert into auth.users (id,email) values ('%s','dono@teste.com'),('%s','acisb@teste.com'),('%s','acii@teste.com') on conflict do nothing; select tornar_adm('dono@teste.com'); update cidades set ativa = true where id = 'itaqui';" % (ADM,ENT,ITA)); assert 'ERROR' not in e, e
    for a in (('acisb@teste.com','sao-borja','Entidade Teste',ENT),('acii@teste.com','itaqui','ACII',ITA)):
        r=h.rpc(D,'adm_organizador_add',{'p_email':a[0],'p_cidade':a[1],'p_entidade':a[2]},ADM,a[1]); assert not r['error'], r
def liquida(D, itaqui=True, d1="current_date - 2", d2="current_date + 3"):
    s = """
update liquida set nome = 'Liquida São Borja 2027', d1 = %s, d2 = %s, publica = true, todas_lojas = true where cidade = 'sao-borja';
update lojas set liquida_termo_em = now() where cidade = 'sao-borja' and situacao = 'ativa';
-- ofertas de São Borja: 5 lojas, 9 aprovadas, 2 pendentes, 1 retirada
with l as (select id, nome, row_number() over (order by nome) n from lojas where cidade = 'sao-borja' and situacao = 'ativa')
insert into ofertas (loja, produto, segmento, preco_antes, preco, quantidade, situacao, tipo, motivo)
select l.id, v.produto, v.seg, v.antes, v.preco, v.qt, v.sit, 'oferta', v.motivo from l join (values
  (1, 'Boneca de pano', 'Brinquedos', 120, 79.90, 10, 'aprovada', null),
  (1, 'Quebra-cabeça 500 peças', 'Brinquedos', 90, 59.90, 6, 'aprovada', null),
  (1, 'Carrinho de controle', 'Brinquedos', 300, 30, 2, 'pendente', 'Desconto acima de 80%%'),
  (2, 'Café especial 250 g', 'Alimentação', 48, 36, 20, 'aprovada', null),
  (2, 'Kit degustação', 'Alimentação', 150, 99, 5, 'aprovada', null),
  (3, 'Tênis casual', 'Calçados', 299.90, 199.90, 8, 'aprovada', null),
  (3, 'Sandália de couro', 'Calçados', 180, 129.90, 4, 'aprovada', null),
  (3, 'Bota de inverno', 'Calçados', 400, 240, 3, 'retirada', 'Acabou o estoque'),
  (4, 'Liquidificador 900 W', 'Eletrodomésticos', 320, 249, 5, 'aprovada', null),
  (5, 'Remédio para pulgas', 'Pet', 110, 89, 12, 'aprovada', null),
  (5, 'Ração 15 kg', 'Pet', 210, 179.90, 7, 'aprovada', null),
  (5, 'Coleira com telefone 55 99999-0000', 'Pet', 60, 45, 3, 'pendente', 'Texto com telefone')
) v(n, produto, seg, antes, preco, qt, sit, motivo) on l.n = v.n;
-- contagens
insert into oferta_contagem (oferta, tipo, n)
select o.id, t.tipo, case t.tipo when 'ver' then 40 + (o.id %% 7) * 23 when 'whatsapp' then 3 + (o.id %% 5) * 2 else 1 + (o.id %% 3) end
from ofertas o join lojas l on l.id = o.loja and l.cidade = 'sao-borja' cross join (values ('ver'), ('whatsapp'), ('rota')) t(tipo) where o.situacao in ('aprovada', 'retirada');
-- aviso do público
insert into oferta_avisos (oferta, texto) select id, 'O preço anterior não confere.' from ofertas where produto = 'Tênis casual';
-- reservas
insert into reservas (codigo, oferta, loja, nome, whatsapp, produto, preco, quantidade, situacao, criado_em, respondido_em, encerrado_em, expira_em)
select 'R' || lpad((row_number() over ())::text, 4, '0'), o.id, o.loja, 'Cliente ' || v.k, '5599999' || lpad(v.k::text, 4, '0'), o.produto, o.preco, v.qt, v.sit,
       now() - (v.h || ' hours')::interval, case when v.sit <> 'pedida' then now() - ((v.h - 1) || ' hours')::interval end,
       case when v.sit in ('retirada', 'nao_veio', 'cancelada', 'recusada') then now() - ((v.h - 2) || ' hours')::interval end,
       case when v.sit = 'pedida' and v.k = 9 then now() - interval '3 hours' else now() + interval '20 hours' end
from (values (1, 'Boneca de pano', 1, 'retirada', 40), (2, 'Boneca de pano', 2, 'retirada', 30), (3, 'Tênis casual', 1, 'retirada', 28), (4, 'Tênis casual', 1, 'confirmada', 5),
             (5, 'Café especial 250 g', 3, 'retirada', 20), (6, 'Liquidificador 900 W', 1, 'nao_veio', 44), (7, 'Ração 15 kg', 1, 'recusada', 26), (8, 'Ração 15 kg', 2, 'pedida', 1),
             (9, 'Sandália de couro', 1, 'pedida', 30), (10, 'Kit degustação', 1, 'cancelada', 12)) v(k, produto, qt, sit, h)
join ofertas o on o.produto = v.produto;
-- vendas informadas
insert into oferta_vendas (oferta, loja, produto, preco, quantidade, baixou, criado_em)
select o.id, o.loja, o.produto, o.preco, v.qt, v.qt, now() - (v.h || ' hours')::interval
from (values ('Boneca de pano', 2, 3), ('Quebra-cabeça 500 peças', 1, 26), ('Café especial 250 g', 4, 2), ('Café especial 250 g', 2, 50), ('Tênis casual', 1, 4), ('Tênis casual', 2, 27),
             ('Liquidificador 900 W', 1, 70), ('Remédio para pulgas', 3, 9), ('Ração 15 kg', 1, 200)) v(produto, qt, h)
join ofertas o on o.produto = v.produto;
-- origens
insert into origens_visitas (cidade, dia, origem, pagina, n) values
  ('sao-borja', current_date, 'ig', 'liquida', 14), ('sao-borja', current_date - 1, 'ig', 'liquida', 31), ('sao-borja', current_date - 9, 'ig', 'liquida', 8),
  ('sao-borja', current_date, 'wa', 'liquida', 22), ('sao-borja', current_date - 2, 'wa', 'liquida', 40), ('sao-borja', current_date - 1, 'loja', 'liquida', 17),
  ('sao-borja', current_date - 3, 'qr', 'liquida', 5), ('sao-borja', current_date - 1, 'tela', 'liquida', 3), ('sao-borja', current_date - 1, 'wa', 'passaporte', 6)
on conflict do nothing;
""" % (d1, d2)
    o,e=h.sq(D, s); assert 'ERROR' not in e, e
    if itaqui:
        s2 = """
insert into modulos_cidade (cidade, modulo, ativo, desde) values ('itaqui', 'liquida', true, current_date) on conflict (cidade, modulo) do update set ativo = true, ate = null;
insert into liquida (id, cidade, nome, d1, d2, publica, todas_lojas, min_ofertas) select (select max(id) + 1 from liquida), 'itaqui', 'Liquida Itaqui', current_date - 1, current_date + 5, true, true, 1 where not exists (select 1 from liquida where cidade = 'itaqui');
"""
        o,e=h.sq(D, s2); assert 'ERROR' not in e, e
