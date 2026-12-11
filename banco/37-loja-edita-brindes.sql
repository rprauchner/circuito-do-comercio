-- =====================================================================
-- CIRCUITO DO COMÉRCIO · A loja edita brindes e vales, com aceite da organização
-- Rode no SQL Editor, uma vez, DEPOIS do 36-experiencias-com-aceite.sql.
--
-- - Item ainda aguardando aceite: a loja corrige direto.
-- - Item já aceito: a loja pede a alteração; o item continua valendo como
--   está até a organização aceitar ou recusar o pedido.
-- - Item de prêmio já sorteado não pode mais ser alterado.
-- (A experiência já funciona assim desde o script 36.)
-- =====================================================================

alter table premios add column if not exists novo_nome text;
alter table premios add column if not exists novo_valor numeric(10,2);
alter table premios add column if not exists alteracao_em timestamptz;

create or replace function public.loja_premio_editar(p_token text, p_id bigint, p_valor numeric, p_descricao text) returns text
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); p premios%rowtype; v_nome text; v_valor numeric;
        v_limite_vale constant numeric := 500; v_limite_loja constant numeric := 5000;
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select * into p from premios where id = p_id and loja = l.id and edicao = (select id from edicoes where atual);
  if not found then raise exception 'Item não encontrado.'; end if;
  if exists (select 1 from sorteios s where s.id = p.sorteio and s.cupom is not null) then raise exception 'Este item já foi sorteado e não pode mais ser alterado.'; end if;
  if p.valor is not null then                                  -- vale-compras
    if p_valor is null or p_valor <= 0 then raise exception 'Informe o valor do vale-compras.'; end if;
    if p_valor > v_limite_vale then raise exception 'Cada vale-compras pode ter no máximo R$ 500,00. Para valor maior, fale com a administração.'; end if;
    v_valor := round(p_valor, 2);
    if (select coalesce(sum(valor), 0) from premios where edicao = p.edicao and loja = l.id and id <> p.id) + v_valor > v_limite_loja then
      raise exception 'Sua loja chegaria a mais de R$ 5.000,00 em vales-compras nesta edição. Reduza o valor.';
    end if;
    v_nome := 'Vale-compras de R$ ' || replace(to_char(v_valor, 'FM999999990.00'), '.', ',');
  else                                                         -- brinde
    v_nome := trim(coalesce(p_descricao, ''));
    if length(v_nome) < 3 then raise exception 'Descreva o brinde.'; end if;
    if length(v_nome) > 80 then raise exception 'Descreva o brinde em até 80 caracteres.'; end if;
  end if;
  if v_nome = p.nome and v_valor is not distinct from p.valor then      -- igual ao que já vale: desfaz o pedido, se houver
    update premios set novo_nome = null, novo_valor = null, alteracao_em = null where id = p.id;
    return 'igual';
  end if;
  if p.situacao = 'pendente' then
    update premios set nome = v_nome, valor = v_valor, novo_nome = null, novo_valor = null, alteracao_em = null where id = p.id;
    return 'alterado';
  end if;
  update premios set novo_nome = v_nome, novo_valor = v_valor, alteracao_em = now() where id = p.id;
  return 'pedido';
end $$;

create or replace function public.adm_premio_alteracao(p_id bigint, p_aceitar boolean) returns void
language plpgsql security definer set search_path = public as $$
declare p premios%rowtype;
begin
  perform _so_adm();
  select * into p from premios where id = p_id and alteracao_em is not null;
  if not found then raise exception 'Não há alteração pedida para este item.'; end if;
  if coalesce(p_aceitar, false) then
    if exists (select 1 from sorteios s where s.id = p.sorteio and s.cupom is not null) then raise exception 'Este item já foi sorteado e não pode mais ser alterado.'; end if;
    update premios set nome = novo_nome, valor = novo_valor, novo_nome = null, novo_valor = null, alteracao_em = null where id = p_id;
  else
    update premios set novo_nome = null, novo_valor = null, alteracao_em = null where id = p_id;
  end if;
end $$;

CREATE OR REPLACE FUNCTION public.painel_loja(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao,
                               'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'experiencia_ok', l.experiencia_ok, 'lat', l.lat, 'lng', l.lng),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb),
    'entregas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'valor', p.valor, 'premio', p.nome, 'ordem', s.ordem, 'numero', q.numero, 'nome', c.nome, 'entregue_em', p.entregue_em)
                   order by (p.entregue_em is not null), s.ordem, p.id)
                 from premios p join sorteios s on s.id = p.sorteio join cupons q on q.id = s.cupom join clientes c on c.id = q.cliente
                 where p.loja = l.id and s.edicao = e.id), '[]'::jsonb),
    'ofertas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'valor', p.valor, 'situacao', p.situacao,
                   'novo_nome', p.novo_nome, 'novo_valor', p.novo_valor, 'alteracao_em', p.alteracao_em, 'sorteado', exists (select 1 from sorteios s where s.id = p.sorteio and s.cupom is not null),
                   'ordem', (select s.ordem from sorteios s where s.id = p.sorteio)) order by p.id)
                 from premios p where p.edicao = e.id and p.loja = l.id), '[]'::jsonb));
end $$;

CREATE OR REPLACE FUNCTION public.painel_adm()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'clientes', (select count(*) from clientes where not teste),
      'lojas_ativas', (select count(*) from lojas where situacao = 'ativa' and not teste),
      'lojas_pendentes', (select count(*) from lojas where situacao = 'pendente' and not teste),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'compras', (select count(*) from carimbos where edicao = e.id and tipo = 'compra'),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'leituras', (select count(*) from leituras where edicao = e.id),
      'demo', (select count(*) from clientes where demo and not teste) + (select count(*) from lojas where demo and not teste)),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
                 'situacao', l.situacao, 'demo', l.demo,
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'no_mapa', l.lat is not null,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_pend', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id and p.situacao = 'pendente'),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l where not l.teste), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c where not c.teste), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor, 'situacao', p.situacao,
                 'novo_nome', p.novo_nome, 'novo_valor', p.novo_valor, 'alteracao_em', p.alteracao_em,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.id = p.loja), p.oferecido_por),
                 'sorteio_ordem', (select s.ordem from sorteios s where s.id = p.sorteio), 'entregue_em', p.entregue_em,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = (select s.cupom from sorteios s where s.id = p.sorteio)),
                 'numero', (select q.numero from cupons q where q.id = (select s.cupom from sorteios s where s.id = p.sorteio))) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id),
    'sem_premio', (select count(*) from premios p where p.edicao = e.id and p.sorteio is null and p.situacao = 'aceito'),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste),
                                  'lojas', (select count(*) from lojas where termo_em is not null and not teste)));
end $$;

revoke execute on function public.loja_premio_editar(text, bigint, numeric, text), public.adm_premio_alteracao(bigint, boolean) from public, anon, authenticated;
grant execute on function public.loja_premio_editar(text, bigint, numeric, text) to anon, authenticated;
grant execute on function public.adm_premio_alteracao(bigint, boolean) to authenticated;
