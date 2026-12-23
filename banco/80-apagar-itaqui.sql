-- 80-apagar-itaqui.sql
-- O que faz: apaga a cidade de Itaqui do banco (o Circuito não vai começar por lá).
--   * Só apaga se Itaqui estiver sem uso: nenhuma loja e nenhuma edição com carimbo, cupom ou sorteio.
--     Se houver qualquer um desses, o script PARA com um aviso e não muda nada.
--   * Cliente que só abriu o endereço de Itaqui (teste): sai da lista de Itaqui, mas o cadastro dele NÃO é apagado.
--   * Apaga o que é só configuração da cidade: entidade, organizadores, módulos, vitrine vazia, recados, edições vazias.
--   * O histórico de ações do painel é mantido (é registro, não depende da cidade).
--   * Os logins criados para Itaqui continuam existindo em Authentication, mas ficam sem acesso a nada.
-- Pode rodar mais de uma vez: se Itaqui já não existe, só avisa. Não mexe em São Borja.
-- Não tem volta: para ter Itaqui de novo, é criar a cidade outra vez pelo painel.
begin;
do $apaga$
declare n_lojas int; n_cli int; n_mov int; n_of int;
begin
  if not exists (select 1 from public.cidades where id = 'itaqui') then
    raise notice 'Itaqui já não está no banco. Nada a fazer.'; return;
  end if;
  select count(*) into n_lojas from public.lojas where cidade = 'itaqui';
  select count(*) into n_cli from public.cliente_cidades where cidade = 'itaqui';
  select (select count(*) from public.carimbos c join public.edicoes e on e.id = c.edicao where e.cidade = 'itaqui')
       + (select count(*) from public.cupons c join public.edicoes e on e.id = c.edicao where e.cidade = 'itaqui')
       + (select count(*) from public.sorteios c join public.edicoes e on e.id = c.edicao where e.cidade = 'itaqui') into n_mov;
  if n_lojas > 0 or n_mov > 0 then
    raise exception 'Itaqui NÃO foi apagada porque tem uso: % loja(s), % carimbo(s)/cupom(ns)/sorteio(s). Nada foi alterado.', n_lojas, n_mov;
  end if;
  if n_cli > 0 then raise notice '% cliente(s) saíram da lista de Itaqui; o cadastro deles continua.', n_cli; end if;
  delete from public.cliente_cidades where cidade = 'itaqui';
  delete from public.associacao_pedidos where cidade = 'itaqui';
  delete from public.associacao_config where cidade = 'itaqui';
  delete from public.origens_visitas where cidade = 'itaqui';
  delete from public.modulos_interesse where cidade = 'itaqui';
  delete from public.modulos_cidade where cidade = 'itaqui';
  delete from public.recados where cidade = 'itaqui';
  delete from public.liquida where cidade = 'itaqui';
  delete from public.entidades where cidade = 'itaqui';
  delete from public.equipe where cidade = 'itaqui';
  delete from public.edicoes where cidade = 'itaqui';
  delete from public.cidades where id = 'itaqui';
end
$apaga$;
commit;
select case when exists (select 1 from public.cidades where id = 'itaqui') then 'ATENÇÃO: Itaqui continua no banco.' else 'Pronto: Itaqui não está mais no banco.' end as resultado,
       (select string_agg(nome, ', ' order by nome) from public.cidades) as cidades_que_ficaram;
