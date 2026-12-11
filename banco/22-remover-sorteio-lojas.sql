-- =====================================================================
-- CIRCUITO DO COMÉRCIO · remove o sorteio entre lojas
-- Rode no SQL Editor DEPOIS do 21-ambiente-de-testes.sql (uma única vez).
-- Apaga as funções, a tabela e todos os registros do sorteio entre lojas.
-- Não mexe no sorteio dos clientes nem em nenhum outro dado.
-- =====================================================================
drop function if exists public.adm_lojas_sortear();
drop function if exists public.adm_lojas_sorteio();
drop function if exists public._movimento_lojas(bigint);
drop table if exists public.sorteio_lojas;
