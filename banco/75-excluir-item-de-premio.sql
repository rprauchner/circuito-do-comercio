-- =====================================================================
-- 75 - EXCLUIR VALES E BRINDES SEM DEIXAR O PRÊMIO ERRADO
-- Rode DEPOIS do 74.
-- O que faz:
--   - ao excluir um vale ou brinde que está dentro de um prêmio ainda não
--     sorteado, a contagem de itens do prêmio é corrigida na hora;
--   - se o prêmio ficar sem nenhum item, ele é removido e os seguintes
--     sobem uma posição;
--   - corrige a contagem de prêmios não sorteados que já estejam errados.
-- Item de prêmio já sorteado continua sem poder ser excluído.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'adm_premio_del';
  if v is null then raise exception 'NADA FOI ALTERADO. A função adm_premio_del não existe neste banco.'; end if;
  if v not in ('943180512ac01bcb510ff5b6422837e0', '76b9e90f0f10bb4053cc2b564956731e') then
    raise exception 'NADA FOI ALTERADO. A função adm_premio_del deste banco é diferente da esperada (%). Avise antes de continuar.', v;
  end if;
end $conf$;

create or replace function public.adm_premio_del(p_id bigint) returns void
language plpgsql security definer set search_path = public as $f$
declare v_s bigint; v_sor sorteios%rowtype;
begin
  perform _so_adm();
  if not exists (select 1 from premios zp join edicoes ze on ze.id = zp.edicao where zp.id = p_id and ze.cidade = _cidade()) then raise exception 'Item não encontrado.'; end if;
  if exists (select 1 from premios p join sorteios s on s.id = p.sorteio where p.id = p_id and s.cupom is not null) then
    raise exception 'Este item faz parte de um prêmio já sorteado e não pode ser excluído.';
  end if;
  select sorteio into v_s from premios where id = p_id;
  delete from premios where id = p_id;
  if v_s is not null then
    if exists (select 1 from premios where sorteio = v_s) then
      update sorteios set qtd = (select count(*) from premios where sorteio = v_s) where id = v_s;
    else                                      -- o prêmio ficou vazio: sai, e os seguintes sobem uma posição
      select * into v_sor from sorteios where id = v_s;
      delete from sorteios where id = v_s;
      update sorteios set ordem = ordem - 1 where edicao = v_sor.edicao and ordem > v_sor.ordem;
    end if;
  end if;
end $f$;

-- prêmios não sorteados cuja contagem já esteja diferente dos itens
update sorteios s set qtd = n.n
  from (select sorteio, count(*) as n from premios where sorteio is not null group by sorteio) n
 where n.sorteio = s.id and s.cupom is null and s.qtd <> n.n;

commit;

select 'Pronto: excluir vales e brindes mantém os prêmios certos.' as resultado;
