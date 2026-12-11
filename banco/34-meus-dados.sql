-- =====================================================================
-- CIRCUITO DO COMÉRCIO · "Meus dados"
-- Rode no SQL Editor, uma vez, DEPOIS do 33-horario-dos-carimbos.sql.
--
-- O cliente (no passaporte) e a loja (no painel) passam a ver os dados
-- que o Circuito guarda sobre eles. Só leitura. O CPF do cliente não é
-- guardado de forma legível: fica só um código de conferência, então a
-- tela informa apenas se ele foi informado.
-- =====================================================================

create or replace function public.cliente_dados(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); v_ed bigint;
begin
  select id into v_ed from edicoes where atual;
  return jsonb_build_object(
    'nome', c.nome, 'whatsapp', c.whatsapp, 'pais', coalesce(c.pais, 'BR'), 'cpf_informado', c.cpf_codigo is not null,
    'cadastro_em', c.criado_em, 'termo_versao', c.termo_versao, 'termo_em', c.termo_em,
    'publicidade', coalesce(c.publicidade, false), 'publicidade_em', c.publicidade_em,
    'carimbos', (select count(*) from carimbos where edicao = v_ed and cliente = c.id),
    'cupons', (select count(*) from cupons where edicao = v_ed and cliente = c.id));
end $$;

create or replace function public.loja_meus_dados(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object(
    'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
    'contato', l.contato, 'endereco', l.endereco, 'horario', l.horario, 'no_mapa', l.lat is not null, 'situacao', l.situacao,
    'cadastro_em', l.criado_em, 'termo_versao', l.termo_versao, 'termo_em', l.termo_em,
    'liquida_termo_versao', l.liquida_termo_versao, 'liquida_termo_em', l.liquida_termo_em);
end $$;

revoke execute on function public.cliente_dados(text), public.loja_meus_dados(text) from public, anon, authenticated;
grant execute on function public.cliente_dados(text), public.loja_meus_dados(text) to anon, authenticated;
