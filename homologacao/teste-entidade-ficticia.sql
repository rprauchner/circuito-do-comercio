-- =====================================================================
-- TESTE · ENTIDADE FICTÍCIA (só para o banco de HOMOLOGAÇÃO)
-- Rode DEPOIS do 61, no projeto circuito-homologacao. NUNCA no real.
-- O que faz:
--   1. Cadastra uma entidade fictícia completa em São Borja.
--   2. Se existir o usuário entidade@teste.com (Authentication > Users),
--      dá a ele o acesso da entidade.
--   3. Marca metade dos participantes de exemplo com o termo 4.0, para a
--      entidade ver os dois casos: com nome e "Participante (termo anterior)".
-- Pode rodar mais de uma vez.
-- =====================================================================
do $t$
declare v uuid; v_msg text;
begin
  if to_regclass('public.entidades') is null then raise exception 'Rode antes o script 61-entidade-organizadora.sql.'; end if;
  if (select count(*) from clientes where not demo and not teste) > 50 then
    raise exception 'PAREI: este parece ser o banco REAL (tem participantes de verdade). Este script é só para a homologação.';
  end if;

  insert into entidades (cidade, razao_social, nome_fantasia, cnpj, endereco, telefone, email, logo,
                         rep_nome, rep_cargo, rep_whatsapp, rep_email, mandato_fim, licenca_versao, licenca_aceite_em, licenca_ate, situacao)
  values ('sao-borja', 'Sindicato do Comércio Varejista de Exemplo', 'Sindicato Exemplo', '11222333000181',
          'Rua do Comércio, 100, sala 2, Centro, São Borja/RS', '(55) 3000-0000', 'contato@sindicatoexemplo.org.br',
          'data:image/svg+xml;utf8,<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 240 120"><rect width="240" height="120" rx="16" fill="%231D2A44"/><text x="120" y="70" font-family="Arial" font-size="30" font-weight="700" fill="%23F7A823" text-anchor="middle">EXEMPLO</text></svg>',
          'Maria Exemplo da Silva', 'Presidente', '55990000000', 'presidencia@sindicatoexemplo.org.br',
          current_date + 45, '1.0', current_date, current_date + 365, 'ativa')
  on conflict (cidade) do update set razao_social = excluded.razao_social, nome_fantasia = excluded.nome_fantasia, cnpj = excluded.cnpj,
    endereco = excluded.endereco, telefone = excluded.telefone, email = excluded.email, logo = excluded.logo,
    rep_nome = excluded.rep_nome, rep_cargo = excluded.rep_cargo, rep_whatsapp = excluded.rep_whatsapp, rep_email = excluded.rep_email,
    mandato_fim = excluded.mandato_fim, licenca_versao = excluded.licenca_versao, licenca_aceite_em = excluded.licenca_aceite_em,
    licenca_ate = excluded.licenca_ate, situacao = 'ativa', suspensa_em = null, atualizado_em = now();
  update cidades set entidades = 'Sindicato Exemplo' where id = 'sao-borja';

  select id into v from auth.users where lower(email) = 'entidade@teste.com';
  if v is not null and not exists (select 1 from equipe where usuario = v and papel = 'adm') then
    insert into equipe (usuario, papel, entidade, cidade) values (v, 'organizador', 'Sindicato Exemplo', 'sao-borja')
    on conflict (usuario) do update set papel = 'organizador', entidade = excluded.entidade, cidade = excluded.cidade;
    v_msg := 'Acesso da entidade liberado para entidade@teste.com.';
  else
    v_msg := 'Acesso NÃO criado: crie o usuário entidade@teste.com em Authentication > Users e rode este script de novo.';
  end if;

  update clientes set termo_versao = '3.0' where not teste;
  update clientes set termo_versao = '4.0' where id in (select id from (select id, row_number() over (order by nome) n from clientes where not teste) x where n % 2 = 0);

  perform set_config('circuito.msg', v_msg, false);
end $t$;

select 'Pronto: entidade fictícia cadastrada em São Borja. ' || current_setting('circuito.msg') as resultado;
