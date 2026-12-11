-- =====================================================================
-- CIRCUITO DO COMÉRCIO · escolher os vale-compras de cada prêmio
-- Rode no SQL Editor DEPOIS do 11-vales-no-painel-da-loja.sql (uma única vez).
--  * O adm escolhe, um a um, quais vale-compras entram em cada prêmio.
--  * O cliente vê cada vale-compras do prêmio com a loja de origem.
-- Os prêmios já montados continuam como estão.
-- =====================================================================

-- p_id nulo: cria o próximo prêmio. p_id preenchido: troca os vales de um prêmio ainda não sorteado.
create or replace function public.adm_sorteio_salvar(p_id bigint, p_vales bigint[]) returns void
language plpgsql security definer set search_path = public as $$
declare v_ed bigint; s sorteios%rowtype; v_id bigint; v_n int;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  select count(distinct x) into v_n from unnest(coalesce(p_vales, '{}'::bigint[])) x;
  if v_n < 1 then raise exception 'Escolha pelo menos um vale-compras para o prêmio.'; end if;
  if p_id is not null then
    select * into s from sorteios where id = p_id and edicao = v_ed;
    if not found then raise exception 'Prêmio não encontrado.'; end if;
    if s.cupom is not null then raise exception 'Este prêmio já foi sorteado e não muda mais.'; end if;
  end if;
  if (select count(*) from premios p where p.id = any(p_vales) and p.edicao = v_ed and (p.sorteio is null or p.sorteio = p_id)) <> v_n then
    raise exception 'Algum vale-compras escolhido já está em outro prêmio. Atualize a página e tente de novo.';
  end if;
  if p_id is null then
    insert into sorteios (edicao, ordem, qtd) values (v_ed, (select coalesce(max(ordem), 0) + 1 from sorteios where edicao = v_ed), v_n) returning id into v_id;
  else
    v_id := p_id;
    update premios set sorteio = null where sorteio = v_id;
    update sorteios set qtd = v_n where id = v_id;
  end if;
  update premios set sorteio = v_id where id = any(p_vales);
end $$;

revoke execute on function public.adm_sorteio_salvar(bigint, bigint[]) from public, anon, authenticated;
grant execute on function public.adm_sorteio_salvar(bigint, bigint[]) to authenticated;

create or replace function public.passaporte(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where cliente = c.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'cliente', jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp),
    'edicao', _ed_json(e),
    'carimbos', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'loja_id', l.id, 'sigla', l.sigla, 'logo', l.logo, 'tipo', k.tipo, 'em', k.criado_em) order by k.criado_em, k.id)
                 from carimbos k join lojas l on l.id = k.loja where k.edicao = e.id and k.cliente = c.id), '[]'::jsonb),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'loja', l.nome) order by r.criado_em)
                 from leituras r join lojas l on l.id = r.loja where r.edicao = e.id and r.cliente = c.id), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'em', q.criado_em) order by q.numero)
                 from cupons q where q.edicao = e.id and q.cliente = c.id), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem,
                   'qtd', (select count(*) from premios p where p.sorteio = s.id),
                   'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
                   'lojas', (select coalesce(jsonb_agg(distinct coalesce(l.nome, p.oferecido_por)), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id and coalesce(l.nome, p.oferecido_por) is not null),
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
                   'sorteado', s.cupom is not null) order by s.ordem)
                 from sorteios s where s.edicao = e.id), '[]'::jsonb),
    'ganhos', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem, 'numero', q.numero, 'sorteado_em', s.sorteado_em,
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id)) order by s.ordem)
                 from sorteios s join cupons q on q.id = s.cupom where s.edicao = e.id and q.cliente = c.id), '[]'::jsonb));
end $$;
