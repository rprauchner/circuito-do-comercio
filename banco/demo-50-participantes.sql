-- =====================================================================
-- CIRCUITO DO COMÉRCIO · dados para a apresentação
-- Cria 50 participantes fictícios com 100 passaportes completos
-- (100 cupons) na edição atual. Pode rodar mais de uma vez: cada
-- execução apaga os 50 anteriores e cria de novo.
-- Tudo fica marcado como demonstração e sai com o botão
-- "Apagar dados fictícios" do adm.
-- =====================================================================
do $$
declare
  v_ed bigint; v_cli uuid; v_n int; i int; j int; r record; v_t timestamptz;
  nomes text[] := array['Ana','Bruno','Camila','Diego','Eduarda','Felipe','Gabriela','Henrique','Isabela','João',
                        'Karina','Lucas','Mariana','Nicolas','Olívia','Paulo','Rafaela','Samuel','Tatiana','Vinícius',
                        'Yasmin','Leonardo','Júlia','Mateus','Larissa'];
  sobrenomes text[] := array['Silveira','Machado','Fontoura','Azevedo','Bittencourt','Moraes','Pacheco','Trindade','Xavier','Zanella'];
  passaportes int[] := array[1, 2, 2, 2, 3];   -- a cada 5 pessoas: 10 passaportes; 50 pessoas: 100
begin
  select id into v_ed from edicoes where atual;

  -- garante 12 lojas de exemplo ativas (cada loja carimba no máximo 2 vezes por pessoa)
  insert into lojas (codigo, nome, sigla, responsavel, situacao, demo)
  select 'DEMO' || lpad(t.i::text, 2, '0'), t.n, t.s, 'Loja de exemplo', 'ativa', true
  from (values (1,'Loja de Tecidos','LT'),(2,'Calçados','CA'),(3,'Ótica','OT'),(4,'Livraria','LV'),(5,'Cafeteria','CF'),(6,'Moda Feminina','MF'),
               (7,'Brinquedos','BR'),(8,'Perfumaria','PF'),(9,'Joalheria','JO'),(10,'Eletrodomésticos','EL'),(11,'Pet Shop','PS'),(12,'Farmácia','FA')) as t(i, n, s)
  on conflict (codigo) do nothing;

  -- apaga os 50 da execução anterior (carimbos e cupons deles saem junto)
  delete from clientes where demo and whatsapp like '5590001%';

  for i in 1..50 loop
    insert into clientes (nome, whatsapp, termo_versao, termo_em, demo)
    values (nomes[1 + (i - 1) % 25] || ' ' || sobrenomes[1 + ((i - 1) * 7) % 10], '5590001' || lpad(i::text, 4, '0'), '1.0', now() - interval '1 day', true)
    returning id into v_cli;

    v_n := 5 * passaportes[1 + (i - 1) % 5] + (i % 4);     -- carimbos: passaportes completos + alguns em andamento
    v_t := now() - interval '6 hours' + random() * interval '90 minutes';
    j := 0;
    for r in select id from lojas where situacao = 'ativa' order by random() loop
      exit when j >= v_n;
      v_t := v_t + (2 + random() * 9) * interval '1 minute';
      insert into carimbos (edicao, cliente, loja, tipo, criado_em) values (v_ed, v_cli, r.id, 'visita', v_t);
      j := j + 1;
      if j < v_n then
        insert into carimbos (edicao, cliente, loja, tipo, criado_em) values (v_ed, v_cli, r.id, 'compra', v_t + interval '1 second');
        j := j + 1;
      end if;
    end loop;
  end loop;

  -- um cupom a cada 5 carimbos, numerados na ordem em que foram completados
  insert into cupons (edicao, numero, cliente, criado_em)
  select v_ed, (select coalesce(max(numero), 0) from cupons where edicao = v_ed) + row_number() over (order by t.criado_em, t.id), t.cliente, t.criado_em
  from (select k.id, k.cliente, k.criado_em, row_number() over (partition by k.cliente order by k.criado_em, k.id) rn
        from carimbos k join clientes c on c.id = k.cliente
        where k.edicao = v_ed and c.demo and c.whatsapp like '5590001%') t
  where t.rn % 5 = 0;
end $$;

-- conferência: deve mostrar 50 participantes e 100 passaportes
select
  (select count(*) from clientes where demo and whatsapp like '5590001%') as participantes,
  (select count(*) from cupons q join clientes c on c.id = q.cliente where c.demo and c.whatsapp like '5590001%'
     and q.edicao = (select id from edicoes where atual)) as passaportes_completos,
  (select count(*) from carimbos k join clientes c on c.id = k.cliente where c.demo and c.whatsapp like '5590001%'
     and k.edicao = (select id from edicoes where atual)) as carimbos;
