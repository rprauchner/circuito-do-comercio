-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Lembrete pelo WhatsApp só para quem autorizou
--
-- Cria uma consulta nova para o painel do adm: a lista dos WhatsApp dos
-- clientes que marcaram, no cadastro ou no passaporte, que aceitam
-- receber novidades (cláusula 9 do termo). Com ela, a aba
-- "Participantes" mostra o botão de WhatsApp só ao lado de quem autorizou.
--
-- Só o adm consegue chamar. Não altera nenhuma tabela nem função
-- existente. Pode rodar mais de uma vez.
-- =====================================================================

do $$ begin
  if to_regprocedure('public._so_adm()') is null
     or not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'clientes' and column_name = 'publicidade') then
    raise exception 'Falta a coluna de autorização de novidades ou a função _so_adm. Nada foi alterado.';
  end if;
end $$;

create or replace function public.adm_contatos_autorizados() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(c.whatsapp) from clientes c where c.publicidade and not c.teste), '[]'::jsonb);
end $$;

revoke execute on function public.adm_contatos_autorizados() from public, anon, authenticated;
grant execute on function public.adm_contatos_autorizados() to authenticated;
