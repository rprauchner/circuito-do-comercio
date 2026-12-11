-- =====================================================================
-- 55 - PAPÉIS POR CIDADE (organizador) E TELAS
-- Rode DEPOIS do 54. O que faz: cadastro de organizador de cidade, lista de
--   cidades para a plataforma, e os painéis passam a dizer de que cidade são
--   (o site usa isso para levar cada um ao endereço certo).
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regclass('public.cidades') is null or to_regclass('public.cliente_cidades') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 54-cidades.sql.';
  end if;
  for r in select * from (values
    ('entidades_do_sorteio','','6442a8480c33172324cfe0863b4d77a8','b364736485a2a9a2ed1a67076527d32f'),
    ('painel_adm','','6ec859a48d590d1508772a5d48f14242','3b23f0cd0e68dc543634ec64b44792fe'),
    ('painel_entidade','','28aeac57f3424030ca4614256fdf61d4','47a8090de996780d840c552d251413d9'),
    ('painel_loja','p_token text','aba31d3cab2d648cd9607749df083dab','795087d14a26cac2f48f4a5002a9648e')
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

-- quem pode cadastrar um organizador: só a plataforma. O organizador cuida de UMA cidade e,
-- por ser também a entidade dela, abre o painel da entidade e faz o sorteio.
create or replace function public.adm_organizador_add(p_email text, p_cidade text, p_entidade text) returns void
language plpgsql security definer set search_path = public as $$
declare v uuid; v_c text := lower(trim(coalesce(p_cidade, '')));
begin
  perform _so_plataforma();
  if not exists (select 1 from cidades where id = v_c) then raise exception 'Cidade não encontrada.'; end if;
  select id into v from auth.users where lower(email) = lower(trim(coalesce(p_email, '')));
  if v is null then raise exception 'Usuário não encontrado. Crie-o antes no Supabase, em Authentication > Users.'; end if;
  if length(trim(coalesce(p_entidade, ''))) < 2 then raise exception 'Informe o nome da entidade organizadora.'; end if;
  if exists (select 1 from equipe where usuario = v and papel = 'adm') then raise exception 'Este usuário já é administrador da plataforma.'; end if;
  insert into equipe (usuario, papel, entidade, cidade) values (v, 'organizador', trim(p_entidade), v_c)
  on conflict (usuario) do update set papel = 'organizador', entidade = excluded.entidade, cidade = excluded.cidade;
end $$;
revoke execute on function public.adm_organizador_add(text, text, text) from public, anon;
grant execute on function public.adm_organizador_add(text, text, text) to authenticated;

-- lista das cidades para a plataforma, com um resumo de cada uma
create or replace function public.adm_cidades() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_plataforma();
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', c.id, 'nome', c.nome, 'uf', c.uf, 'entidades', c.entidades, 'ativa', c.ativa,
      'lojas', (select count(*) from lojas l where l.cidade = c.id and l.situacao = 'ativa' and not l.teste and not l.demo),
      'participantes', (select count(*) from cliente_cidades k join clientes x on x.id = k.cliente where k.cidade = c.id and not x.teste and not x.demo),
      'edicao', (select e.nome from edicoes e where e.cidade = c.id and e.atual),
      'organizadores', (select count(*) from equipe q where q.cidade = c.id and q.papel = 'organizador')) order by (c.id <> 'sao-borja'), c.nome)
    from cidades c), '[]'::jsonb);
end $$;
revoke execute on function public.adm_cidades() from public, anon;
grant execute on function public.adm_cidades() to authenticated;

-- liga ou desliga uma cidade (só marca; quem decide publicar a pasta do site é a plataforma)
create or replace function public.adm_cidade_ativa(p_id text, p_ativa boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_plataforma();
  if p_id = 'sao-borja' and not coalesce(p_ativa, false) then raise exception 'São Borja não pode ser desligada.'; end if;
  update cidades set ativa = coalesce(p_ativa, false) where id = p_id;
  if not found then raise exception 'Cidade não encontrada.'; end if;
end $$;
revoke execute on function public.adm_cidade_ativa(text, boolean) from public, anon;
grant execute on function public.adm_cidade_ativa(text, boolean) to authenticated;

CREATE OR REPLACE FUNCTION public.entidades_do_sorteio()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  return coalesce((select jsonb_agg(n order by lower(n)) from (
    select distinct trim(entidade) as n from equipe where papel <> 'adm' and cidade = _cidade() and coalesce(trim(entidade), '') <> '') x), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.painel_adm()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  select * into e from edicoes where atual and cidade = _cidade();
  return jsonb_build_object(
    'eu', jsonb_build_object('papel', _papel(), 'cidade', _cidade()),
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'clientes', (select count(*) from clientes where not teste and id in (select cliente from cliente_cidades where cidade = _cidade())),
      'lojas_ativas', (select count(*) from lojas where cidade = _cidade() and situacao = 'ativa' and not teste),
      'lojas_pendentes', (select count(*) from lojas where cidade = _cidade() and situacao = 'pendente' and not teste),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'compras', (select count(*) from carimbos where edicao = e.id and tipo = 'compra'),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'leituras', (select count(*) from leituras where edicao = e.id),
      'demo', (select count(*) from clientes where demo and not teste) + (select count(*) from lojas where cidade = _cidade() and demo and not teste)),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
                 'situacao', l.situacao, 'demo', l.demo,
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'no_mapa', l.lat is not null,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_pend', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id and p.situacao = 'pendente'),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l where l.cidade = _cidade() and not l.teste), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c where not c.teste and c.id in (select cliente from cliente_cidades where cidade = _cidade())), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor, 'situacao', p.situacao,
                 'novo_nome', p.novo_nome, 'novo_valor', p.novo_valor, 'alteracao_em', p.alteracao_em,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.cidade = _cidade() and l.id = p.loja), p.oferecido_por),
                 'sorteio_ordem', (select s.ordem from sorteios s where s.id = p.sorteio), 'entregue_em', p.entregue_em,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = (select s.cupom from sorteios s where s.id = p.sorteio)),
                 'numero', (select q.numero from cupons q where q.id = (select s.cupom from sorteios s where s.id = p.sorteio))) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id),
    'sem_premio', (select count(*) from premios p where p.edicao = e.id and p.sorteio is null and p.situacao = 'aceito'),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario where q.cidade = _cidade() or (q.cidade is null and _papel() = 'adm')), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual and x.cidade = _cidade()), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste and id in (select cliente from cliente_cidades where cidade = _cidade())),
                                  'lojas', (select count(*) from lojas where cidade = _cidade() and termo_em is not null and not teste)));
end $function$;

CREATE OR REPLACE FUNCTION public.painel_entidade()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual and cidade = _cidade();
  return jsonb_build_object(
    'cidade', _cidade(),
    'entidade', (select coalesce(entidade, 'Administração') from equipe where usuario = auth.uid()),
    'edicao', jsonb_build_object('nome', e.nome),
    'cupons_total', (select count(*) from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id and not c.teste),
    'sorteios', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'sorteado_em', s.sorteado_em,
                   'qtd', (select count(*) from premios p where p.sorteio = s.id),
                   'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
                   'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome) end) order by s.ordem)
                 from sorteios s left join cupons q on q.id = s.cupom left join clientes c on c.id = q.cliente where s.edicao = e.id), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.painel_loja(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual and cidade = _cidade();
  delete from leituras where loja = l.id and criado_em < now() - interval '10 minutes';
  return jsonb_build_object(
    'cidade', l.cidade,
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
end $function$;

commit;

select 'Pronto: papéis por cidade instalados. Cidades: ' || (select string_agg(nome, ', ' order by (id <> 'sao-borja'), nome) from public.cidades) as resultado;
