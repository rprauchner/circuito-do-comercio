-- =====================================================================
-- CIRCUITO DO COMÉRCIO · tradução das experiências para espanhol
-- Rode no SQL Editor DEPOIS do 23-experiencia-espanhol.sql (uma única vez).
-- A administração vê as experiências de todas as lojas, traduz
-- automaticamente as que faltam e corrige o texto em espanhol.
-- =====================================================================
create or replace function public.adm_experiencias() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'experiencia', experiencia, 'experiencia_es', experiencia_es) order by nome)
    from lojas where situacao <> 'desativada' and nullif(trim(coalesce(experiencia, '')), '') is not null), '[]'::jsonb);
end $$;

create or replace function public.adm_experiencia_es_salvar(p_loja uuid, p_texto text) returns void
language plpgsql security definer set search_path = public as $$
declare v text := nullif(trim(coalesce(p_texto, '')), '');
begin
  perform _so_adm();
  if length(v) > 300 then raise exception 'Use até 300 caracteres.'; end if;
  update lojas set experiencia_es = v where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
end $$;

revoke execute on function public.adm_experiencias(), public.adm_experiencia_es_salvar(uuid, text) from public, anon, authenticated;
grant execute on function public.adm_experiencias(), public.adm_experiencia_es_salvar(uuid, text) to authenticated;
