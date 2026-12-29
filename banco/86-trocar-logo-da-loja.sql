-- =====================================================================
-- 86 - TROCAR A LOGO DA LOJA
-- Não depende de nenhum script recente (pode rodar em qualquer ordem).
-- O que faz:
--   * Cria a função que deixa o DONO da loja trocar a logo pelo painel,
--     em "Minha loja". A logo nova vale na hora: no carimbo, no mapa,
--     na vitrine e no cartaz de balcão.
--   * Quem entra com código de funcionário não troca a logo.
--   * A imagem passa pela mesma conferência do cadastro (tamanho) e por
--     uma mais rígida de formato (JPG, PNG ou WebP já reduzida pelo site).
-- Não altera nenhuma função nem tabela que já existe: só acrescenta.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

create or replace function public.loja_logo_salvar(p_token text, p_logo text)
returns void language plpgsql security definer set search_path = public as $function$
declare l lojas%rowtype := _dono(p_token);
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  if coalesce(p_logo, '') !~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$' or length(p_logo) > 80000 then
    raise exception 'Não foi possível usar essa imagem. Tente um PNG ou JPG.';
  end if;
  update lojas set logo = p_logo where id = l.id and logo is distinct from p_logo;
end $function$;

revoke all on function public.loja_logo_salvar(text, text) from public;
grant execute on function public.loja_logo_salvar(text, text) to anon, authenticated;

commit;
select 'Pronto: a loja já pode trocar a logo em "Minha loja".' as resultado;
