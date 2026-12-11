-- =====================================================================
-- CIRCUITO DO COMÉRCIO · dados para a apresentação
-- Deixa 20 empresas fictícias ativas, cada uma com vale-compras de
-- valores e quantidades variados (41 vales no total) na edição atual.
-- Pode rodar mais de uma vez: cada execução apaga os vales das
-- empresas fictícias e cria de novo.
-- Também monta 8 prêmios (10, 8, 6, 5, 4, 3, 3 e 2 vales), refazendo os
-- prêmios e sorteios que existirem na edição atual.
-- Precisa do 6-premios-e-entrega.sql já executado.
-- Tudo sai com o botão "Apagar dados fictícios" do adm.
-- =====================================================================
do $$
declare
  v_ed bigint; r record; j int; v_qtd int; v_valor numeric; v_q int;
  valores numeric[] := array[50, 80, 100, 120, 150, 200, 250, 300];
begin
  if not exists (select 1 from information_schema.tables where table_schema = 'public' and table_name = 'sorteios') then
    raise exception 'Rode antes os arquivos 5-vale-compras.sql e 6-premios-e-entrega.sql.';
  end if;
  select id into v_ed from edicoes where atual;

  -- 20 empresas de exemplo (as 12 primeiras são as mesmas das outras queries de demonstração)
  insert into lojas (codigo, nome, sigla, responsavel, situacao, demo)
  select 'DEMO' || lpad(t.i::text, 2, '0'), t.n, t.s, 'Loja de exemplo', 'ativa', true
  from (values (1,'Loja de Tecidos','LT'),(2,'Calçados','CA'),(3,'Ótica','OT'),(4,'Livraria','LV'),(5,'Cafeteria','CF'),
               (6,'Moda Feminina','MF'),(7,'Brinquedos','BR'),(8,'Perfumaria','PF'),(9,'Joalheria','JO'),(10,'Eletrodomésticos','EL'),
               (11,'Pet Shop','PS'),(12,'Farmácia','FA'),(13,'Papelaria','PA'),(14,'Moda Masculina','MM'),(15,'Móveis e Decoração','MD'),
               (16,'Materiais de Construção','MC'),(17,'Supermercado','SU'),(18,'Padaria e Confeitaria','PC'),(19,'Artigos Esportivos','AE'),(20,'Floricultura','FL')) as t(i, n, s)
  on conflict (codigo) do nothing;
  update lojas set situacao = 'ativa' where demo and codigo like 'DEMO%';

  -- recomeça os vales das empresas fictícias (sorteios já feitos com eles também saem)
  delete from premios where edicao = v_ed and loja in (select id from lojas where demo and codigo like 'DEMO%');

  -- de 1 a 3 vales por empresa, com valores variados
  for r in select id, substr(codigo, 5)::int as i from lojas where demo and codigo like 'DEMO%' order by codigo loop
    v_qtd := 1 + r.i % 3;
    for j in 1..v_qtd loop
      v_valor := valores[1 + (r.i * 5 + j * 3) % 8];
      insert into premios (edicao, nome, loja, valor, demo)
      values (v_ed, 'Vale-compras de R$ ' || replace(to_char(v_valor, 'FM999999990.00'), '.', ','), r.id, v_valor, true);
    end loop;
  end loop;

  -- prêmios: 1º com 10 vales, 2º com 8, depois 6, 5, 4, 3, 3 e 2 (41 no total)
  delete from sorteios where edicao = v_ed;
  j := 0;
  foreach v_q in array array[10, 8, 6, 5, 4, 3, 3, 2] loop
    j := j + 1;
    insert into sorteios (edicao, ordem, qtd) values (v_ed, j, v_q);
  end loop;
  perform _distribuir(v_ed);
end $$;

-- conferência: deve mostrar 20 empresas, 41 vale-compras e 8 prêmios
select
  (select count(*) from lojas where demo and codigo like 'DEMO%' and situacao = 'ativa') as empresas,
  (select count(*) from premios p join lojas l on l.id = p.loja where l.demo and l.codigo like 'DEMO%'
     and p.edicao = (select id from edicoes where atual)) as vale_compras,
  (select sum(p.valor) from premios p join lojas l on l.id = p.loja where l.demo and l.codigo like 'DEMO%'
     and p.edicao = (select id from edicoes where atual)) as total_em_reais,
  (select count(*) from sorteios where edicao = (select id from edicoes where atual)) as premios;
