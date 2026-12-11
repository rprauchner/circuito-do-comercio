-- =====================================================================
-- HOMOLOGAÇÃO · MARCAR ESTE BANCO COMO AMBIENTE DE TESTES
-- Rode só no projeto circuito-homologacao, depois do 63. NUNCA no real.
-- Com a marca, a limpeza (zerar a edição) continua funcionando aqui.
-- =====================================================================
do $t$
begin
  if (select count(*) from clientes where not demo and not teste) > 50 then
    raise exception 'PAREI: este parece ser o banco REAL (tem participantes de verdade). A marca de testes é só para a homologação.';
  end if;
  delete from segredos where chave = 'ambiente';
  insert into segredos (chave, valor) values ('ambiente', 'testes');
end $t$;
select 'Pronto: este banco está marcado como ambiente de testes.' as resultado;
