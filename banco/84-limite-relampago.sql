-- =====================================================================
-- 84 - OFERTA-RELÂMPAGO: ATÉ 2 POR LOJA AO MESMO TEMPO
-- Pode rodar em qualquer ordem em relação ao 82 e ao 83.
-- O que faz: cada loja pode ter no máximo 2 ofertas-relâmpago valendo
-- no mesmo horário. Ao tentar marcar a terceira, a loja vê um aviso
-- claro e a oferta não é salva como relâmpago.
--   * Contam as ofertas publicadas ou aguardando aprovação cujo horário
--     de relâmpago ainda não terminou e se cruza com o da nova.
--   * Ofertas-relâmpago que já existem não são alteradas; a regra vale
--     para o que for criado ou tiver o horário mudado daqui em diante.
-- Não altera nenhuma função existente. Pode rodar mais de uma vez.
-- =====================================================================
begin;

create or replace function public._oferta_relampago_limite() returns trigger
language plpgsql set search_path = public as $f$
declare n int;
begin
  if new.relampago_inicio is null or new.relampago_fim is null or new.relampago_fim <= now() then return new; end if;
  if tg_op = 'UPDATE' and new.relampago_inicio is not distinct from old.relampago_inicio and new.relampago_fim is not distinct from old.relampago_fim then
    return new;      -- o horário não mudou: edição de outro campo
  end if;
  select count(*) into n from ofertas o
   where o.loja = new.loja and o.id is distinct from new.id and o.situacao in ('aprovada', 'pendente')
     and o.relampago_fim > now() and o.relampago_inicio < new.relampago_fim and o.relampago_fim > new.relampago_inicio;
  if n >= 2 then
    raise exception 'Cada loja pode ter até 2 ofertas-relâmpago ao mesmo tempo. Espere uma terminar ou tire o relâmpago de outra oferta.';
  end if;
  return new;
end $f$;
revoke all on function public._oferta_relampago_limite() from public, anon, authenticated;

drop trigger if exists oferta_relampago_limite on public.ofertas;
create trigger oferta_relampago_limite before insert or update of relampago_inicio, relampago_fim on public.ofertas
  for each row execute function public._oferta_relampago_limite();

commit;
select 'Pronto: até 2 ofertas-relâmpago por loja ao mesmo tempo.' as resultado,
       (select count(*) from (select o.loja from public.ofertas o where o.situacao in ('aprovada', 'pendente') and o.relampago_fim > now() group by o.loja having count(*) > 2) x) as lojas_hoje_acima_do_limite;
