-- =====================================================================
-- CIRCUITO DO COMÉRCIO · mapa das lojas participantes
-- Rode no SQL Editor DEPOIS do 7-entidade-minima.sql (uma única vez).
--  * A loja informa endereço, horário, contato e marca o ponto no mapa,
--    no cadastro ou depois, pelo painel.
--  * Qualquer pessoa vê o mapa e a lista das lojas ativas, sem cadastro.
--    São públicos: nome, logotipo, endereço, horário, contato e posição.
-- =====================================================================

alter table public.lojas
  add column if not exists endereco text,
  add column if not exists horario text,
  add column if not exists contato text,
  add column if not exists lat double precision,
  add column if not exists lng double precision;

drop function if exists public.cadastrar_loja(text, text, text, text, text, text, text);

create or replace function public._pos_ok(p_lat double precision, p_lng double precision) returns boolean
language sql immutable as $$
  select (p_lat is null and p_lng is null) or (p_lat between -90 and 90 and p_lng between -180 and 180)
$$;

-- Lista pública das lojas ativas, para o mapa. Não exige login.
create or replace function public.lojas_publicas() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
           'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'lat', l.lat, 'lng', l.lng) order by l.nome), '[]'::jsonb)
  from lojas l where l.situacao = 'ativa'
$$;

create or replace function public.cadastrar_loja(p_nome text, p_cnpj text, p_responsavel text, p_email text, p_senha text, p_logo text, p_termo text,
  p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_nome text := trim(coalesce(p_nome, '')); v_cnpj text := _cnpj(p_cnpj); v_mail text := lower(trim(coalesce(p_email, '')));
        v_sal text := replace(gen_random_uuid()::text, '-', ''); v_cod text; v_sig text; v_id uuid;
begin
  if length(v_nome) < 3 then raise exception 'Informe o nome da loja.'; end if;
  if length(v_cnpj) <> 14 then raise exception 'O CNPJ precisa ter 14 caracteres.'; end if;
  if length(trim(coalesce(p_responsavel, ''))) < 3 then raise exception 'Informe o responsável.'; end if;
  if v_mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'Informe um e-mail de contato válido.'; end if;
  if length(trim(coalesce(p_endereco, ''))) < 5 then raise exception 'Informe o endereço da loja.'; end if;
  if length(trim(coalesce(p_horario, ''))) < 3 then raise exception 'Informe o horário de funcionamento.'; end if;
  if length(regexp_replace(coalesce(p_contato, ''), '[^0-9]', '', 'g')) < 8 then raise exception 'Informe um telefone de contato da loja.'; end if;
  if not _pos_ok(p_lat, p_lng) then raise exception 'Posição no mapa inválida.'; end if;
  if length(coalesce(p_senha, '')) < 6 then raise exception 'A senha precisa ter pelo menos 6 caracteres.'; end if;
  if coalesce(p_logo, '') not like 'data:image/%' or length(p_logo) > 80000 then raise exception 'Envie o logotipo da loja.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if exists (select 1 from lojas where cnpj = v_cnpj) then raise exception 'Este CNPJ já está cadastrado. Use a opção "Entrar".'; end if;
  v_sig := upper(case when position(' ' in v_nome) > 0 then left(v_nome, 1) || substr(v_nome, position(' ' in v_nome) + 1, 1) else left(v_nome, 2) end);
  loop
    v_cod := upper(substr(md5(gen_random_uuid()::text), 1, 5));
    exit when not exists (select 1 from lojas where codigo = v_cod);
  end loop;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, logo, situacao, sal, senha_hash, termo_versao, termo_em, endereco, horario, contato, lat, lng)
  values (v_cod, v_nome, v_sig, v_cnpj, trim(p_responsavel), v_mail, p_logo, 'pendente', v_sal, _hash(v_sal || p_senha), p_termo, now(),
          trim(p_endereco), trim(p_horario), trim(p_contato), p_lat, p_lng)
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao_loja(v_id));
end $$;

-- A loja completa ou corrige os dados que aparecem no mapa.
create or replace function public.loja_dados_salvar(p_token text, p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if length(trim(coalesce(p_endereco, ''))) < 5 then raise exception 'Informe o endereço da loja.'; end if;
  if length(trim(coalesce(p_horario, ''))) < 3 then raise exception 'Informe o horário de funcionamento.'; end if;
  if length(regexp_replace(coalesce(p_contato, ''), '[^0-9]', '', 'g')) < 8 then raise exception 'Informe um telefone de contato da loja.'; end if;
  if not _pos_ok(p_lat, p_lng) then raise exception 'Posição no mapa inválida.'; end if;
  update lojas set endereco = trim(p_endereco), horario = trim(p_horario), contato = trim(p_contato), lat = p_lat, lng = p_lng where id = l.id;
end $$;

create or replace function public.painel_loja(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao,
                               'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'lat', l.lat, 'lng', l.lng),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb),
    'entregas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'valor', p.valor, 'ordem', s.ordem, 'numero', q.numero, 'nome', c.nome, 'entregue_em', p.entregue_em)
                   order by (p.entregue_em is not null), s.ordem, p.id)
                 from premios p join sorteios s on s.id = p.sorteio join cupons q on q.id = s.cupom join clientes c on c.id = q.cliente
                 where p.loja = l.id and s.edicao = e.id), '[]'::jsonb));
end $$;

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
                   'sorteado', s.cupom is not null) order by s.ordem)
                 from sorteios s where s.edicao = e.id), '[]'::jsonb),
    'ganhos', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem, 'numero', q.numero, 'sorteado_em', s.sorteado_em,
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id)) order by s.ordem)
                 from sorteios s join cupons q on q.id = s.cupom where s.edicao = e.id and q.cliente = c.id), '[]'::jsonb));
end $$;

create or replace function public.painel_adm() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  perform _so_adm();
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'clientes', (select count(*) from clientes),
      'lojas_ativas', (select count(*) from lojas where situacao = 'ativa'),
      'lojas_pendentes', (select count(*) from lojas where situacao = 'pendente'),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'compras', (select count(*) from carimbos where edicao = e.id and tipo = 'compra'),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'leituras', (select count(*) from leituras where edicao = e.id),
      'demo', (select count(*) from clientes where demo) + (select count(*) from lojas where demo)),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
                 'situacao', l.situacao, 'demo', l.demo,
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'no_mapa', l.lat is not null,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.id = p.loja), p.oferecido_por),
                 'sorteio_ordem', (select s.ordem from sorteios s where s.id = p.sorteio), 'entregue_em', p.entregue_em,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = (select s.cupom from sorteios s where s.id = p.sorteio)),
                 'numero', (select q.numero from cupons q where q.id = (select s.cupom from sorteios s where s.id = p.sorteio))) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id),
    'sem_premio', (select count(*) from premios p where p.edicao = e.id and p.sorteio is null),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null), 'lojas', (select count(*) from lojas where termo_em is not null)));
end $$;

revoke execute on function
  public._pos_ok(double precision, double precision), public.lojas_publicas(),
  public.cadastrar_loja(text, text, text, text, text, text, text, text, text, text, double precision, double precision),
  public.loja_dados_salvar(text, text, text, text, double precision, double precision)
from public, anon, authenticated;
grant execute on function
  public.lojas_publicas(),
  public.cadastrar_loja(text, text, text, text, text, text, text, text, text, text, double precision, double precision),
  public.loja_dados_salvar(text, text, text, text, double precision, double precision)
to anon, authenticated;
