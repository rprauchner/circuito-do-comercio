-- =====================================================================
-- CIRCUITO DO COMÉRCIO · dados fictícios para a apresentação
-- Rode DEPOIS do 1-banco.sql. Tudo aqui é marcado como demonstração e
-- sai com o botão "Apagar dados fictícios" na página do adm.
-- =====================================================================

-- 12 lojas de exemplo, já ativas
insert into public.lojas (codigo, nome, sigla, cnpj, responsavel, situacao, demo)
select 'DEMO' || lpad(i::text, 2, '0'), n, s, null, 'Loja de exemplo', 'ativa', true
from (values
  (1, 'Loja de Tecidos', 'LT'), (2, 'Calçados', 'CA'), (3, 'Ótica', 'OT'), (4, 'Livraria', 'LV'),
  (5, 'Cafeteria', 'CF'), (6, 'Moda Feminina', 'MF'), (7, 'Brinquedos', 'BR'), (8, 'Perfumaria', 'PF'),
  (9, 'Joalheria', 'JO'), (10, 'Eletrodomésticos', 'EL'), (11, 'Pet Shop', 'PS'), (12, 'Farmácia', 'FA')
) as t(i, n, s);

-- 16 clientes de exemplo (telefones inexistentes)
insert into public.clientes (nome, whatsapp, termo_versao, termo_em, demo)
select n, '5590000' || (1000 + i)::text, '1.0', now() - interval '1 day', true
from (values
  (1, 'Marina Teixeira'), (2, 'João Batista Lopes'), (3, 'Carla Menezes'), (4, 'Rafael Antunes'),
  (5, 'Luciana Prates'), (6, 'Pedro Vargas'), (7, 'Simone Dorneles'), (8, 'Tiago Fagundes'),
  (9, 'Beatriz Nogueira'), (10, 'André Camargo'), (11, 'Vera Saldanha'), (12, 'Gustavo Pires'),
  (13, 'Helena Brum'), (14, 'Marcelo Quadros'), (15, 'Daniela Rosa'), (16, 'Fábio Leal')
) as t(i, n);

-- visitas sorteadas nas últimas horas
insert into public.carimbos (edicao, cliente, loja, tipo, criado_em)
select e.id, c.id, l.id, 'visita', now() - interval '10 minutes' - random() * interval '5 hours'
from public.edicoes e, public.clientes c, public.lojas l
where e.atual and c.demo and l.demo and random() < 0.32;

-- parte das visitas virou compra
insert into public.carimbos (edicao, cliente, loja, tipo, criado_em)
select k.edicao, k.cliente, k.loja, 'compra', k.criado_em + interval '1 second'
from public.carimbos k join public.clientes c on c.id = k.cliente
where c.demo and k.tipo = 'visita' and random() < 0.45;

-- um cupom a cada 5 carimbos, na ordem em que aconteceram
insert into public.cupons (edicao, numero, cliente, criado_em)
select t.edicao, row_number() over (order by t.criado_em, t.id), t.cliente, t.criado_em
from (select k.id, k.edicao, k.cliente, k.criado_em,
             row_number() over (partition by k.cliente order by k.criado_em, k.id) rn
      from public.carimbos k join public.edicoes e on e.id = k.edicao and e.atual) t
where t.rn % 5 = 0;

-- prêmios de exemplo
insert into public.premios (edicao, nome, oferecido_por, demo)
select e.id, t.n, t.o, true
from public.edicoes e, (values
  ('Vale-compras de R$ 300', 'Calçados'), ('Cesta de Natal', 'Farmácia'),
  ('Kit de perfumaria', 'Perfumaria'), ('Café da manhã para dois', 'Cafeteria')
) as t(n, o)
where e.atual;

-- para a apresentação: carimbos liberados agora (depois volte para "Automático nas datas" no adm)
update public.edicoes set modo = 'aberto' where atual;
