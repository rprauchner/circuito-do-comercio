-- =====================================================================
-- 61 - ENTIDADE ORGANIZADORA
-- Rode DEPOIS do 60.
-- A hierarquia passa a ser: administração da plataforma > entidade da
--   cidade > lojas > clientes.
-- O que muda:
--   1. Cadastro formal da entidade, uma por cidade: identificação,
--      representante legal (que também responde pela operação e pelos
--      dados), fim do mandato e licença de uso. Só a plataforma cadastra.
--   2. A entidade tem o painel completo da SUA cidade: agora também cria
--      edições e define as regras. Continuam só com a plataforma: cidades,
--      entidades, acessos, zerar edição e limpeza.
--   3. A plataforma pode suspender a entidade: todos os acessos dela param
--      na hora, sem apagar nada.
--   4. Proteção dos participantes: nome e WhatsApp de quem aceitou o termo
--      anterior à versão 4.0 aparecem só para a plataforma. A entidade vê
--      esses participantes como "Participante (termo anterior)", sem
--      contato. O nome do contemplado no sorteio continua visível.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regclass('public.historico') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 60-historico-do-adm.sql.';
  end if;
  for r in select * from (values
    ('_adm_alertas_base','','a5a6a47eda48632bf08d3f41ee0a2275','a801526cb428c9087fa170f4cc40b4cd'),
    ('_papel','','121f3837f203bfecc598c6e236325d5c','1b37401754820307c37313cc3e3887d9'),
    ('_sorteios_json','p_ed bigint','831e80f6c3e8b95bd69771a11567d0a7','27db535af417d8e8b1c4650bbd6e5a8e'),
    ('adm_carimbos','p_loja uuid, p_tipo text, p_de date, p_ate date, p_busca text','612c7a376879f86f01bf1fbf0da436e3','08dcee342dba27b67ddf703b59c5b2d8'),
    ('adm_contatos_autorizados','','a92d8cefc02857824b73bd406025a92f','a068eea3e147741cb273aeaa61d82420'),
    ('adm_crm','p_busca text, p_segmento text, p_loja uuid, p_min integer','db641e27bd9457ddcfec701601690218','c3baa8ad4cbe757786a25b64f0d40ba6'),
    ('adm_nova_edicao','p_nome text, p_d1 date, p_d2 date','dff482ac7b3ed4e94fceb63b9859a9f5','e845c252e5c1e398b1c530e7668271a9'),
    ('adm_regras','p_por_cupom integer, p_visita_vale boolean, p_limite_dia boolean','f82a509fcbdd721c7136c291b5cc80b6','3ac056681896829fff90b8de7dc66a0d'),
    ('painel_adm','','fe7546353e6d5f6aee85471ed86decea','6c7aa98c5488befbdc08ada79d412f31')
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

-- ---------- cadastro da entidade: uma por cidade ----------
create table if not exists entidades (
  cidade text primary key references cidades(id),
  razao_social text not null,
  nome_fantasia text not null,
  cnpj text not null,
  endereco text not null,
  telefone text not null,
  email text not null,
  logo text,
  rep_nome text not null,          -- representante legal: responde também pela operação e pelos dados (LGPD)
  rep_cargo text not null,
  rep_whatsapp text not null,
  rep_email text not null,
  mandato_fim date,
  licenca_versao text,
  licenca_aceite_em date,
  licenca_ate date,
  situacao text not null default 'ativa' check (situacao in ('ativa', 'suspensa')),
  suspensa_em timestamptz,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
alter table entidades enable row level security;
revoke all on entidades from anon, authenticated;
drop trigger if exists historico on entidades;
create trigger historico after insert or update or delete on entidades for each row execute function _historico_linha();

-- ---------- quem pode ver nome e contato de um participante ----------
-- A plataforma vê todos. A entidade vê quem aceitou o termo 4.0 ou mais novo (o que prevê esse acesso).
create or replace function _pessoa_ok(p_termo text) returns boolean language sql stable as $f$
  select coalesce(nullif(current_setting('circuito.ator_papel', true), '') = 'adm', false)
      or coalesce(substring(coalesce(p_termo, '') from '^[0-9]+')::int, 0) >= 4
$f$;
create or replace function _v_nome(p_nome text, p_termo text) returns text language sql stable as $f$
  select case when _pessoa_ok(p_termo) then p_nome else 'Participante (termo anterior)' end
$f$;
create or replace function _v_fone(p_fone text, p_termo text) returns text language sql stable as $f$
  select case when _pessoa_ok(p_termo) then p_fone end
$f$;
revoke all on function _pessoa_ok(text), _v_nome(text, text), _v_fone(text, text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._adm_alertas_base()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint; r jsonb := '[]'::jsonb;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual and cidade = _cidade();
  -- loja com 20 ou mais compras carimbadas na mesma hora
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'alto', 'titulo', 'Muitas compras em uma hora',
          'detalhe', l.nome || ': ' || x.n || ' compras entre ' || to_char(x.h at time zone 'America/Sao_Paulo', 'DD/MM HH24:MI') || ' e ' || to_char((x.h + interval '1 hour') at time zone 'America/Sao_Paulo', 'HH24:MI') || '.') order by x.n desc)
        from (select k.loja, date_trunc('hour', k.criado_em) h, count(*) n from carimbos k
              where k.edicao = v_ed and k.tipo = 'compra' group by 1, 2 having count(*) >= 20) x
        join lojas l on l.id = x.loja and l.cidade = _cidade()), '[]'::jsonb);
  -- cliente com 5 carimbos em menos de 10 minutos
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'alto', 'titulo', 'Carimbos em rajada',
          'detalhe', _v_nome(c.nome, c.termo_versao) || ' (' || coalesce(_v_fone(c.whatsapp, c.termo_versao), 'contato reservado') || '): ' || x.n || ' carimbos em ' || extract(minute from x.dur)::int || ' min.') order by x.n desc)
        from (select k.cliente, count(*) n, max(k.criado_em) - min(k.criado_em) dur from carimbos k
              where k.edicao = v_ed group by k.cliente having count(*) >= 5 and max(k.criado_em) - min(k.criado_em) < interval '10 minutes') x
        join clientes c on c.id = x.cliente), '[]'::jsonb);
  -- ganhador de prêmio que nunca fez compra
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'medio', 'titulo', 'Ganhador sem nenhuma compra carimbada',
          'detalhe', s.ordem || 'º prêmio: cupom ' || lpad(q.numero::text, 4, '0') || ', ' || _v_nome(c.nome, c.termo_versao) || ' (' || coalesce(_v_fone(c.whatsapp, c.termo_versao), 'contato reservado') || ').') order by s.ordem)
        from sorteios s join cupons q on q.id = s.cupom join clientes c on c.id = q.cliente
        where s.edicao = v_ed and not exists (select 1 from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra')), '[]'::jsonb);
  -- nomes iguais com números diferentes
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'baixo', 'titulo', 'Nome repetido em passaportes diferentes',
          'detalhe', x.nome || ': ' || x.n || ' cadastros. Confira se é a mesma pessoa.') order by x.nome)
        from (select min(nome) nome, count(*) n from clientes where array_length(regexp_split_to_array(trim(nome), '\s+'), 1) >= 2
              group by lower(trim(nome)) having count(*) > 1) x), '[]'::jsonb);
  -- loja perto do limite de vales
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'baixo', 'titulo', 'Loja perto do limite de vales',
          'detalhe', l.nome || ': R$ ' || translate(to_char(x.total, 'FM999G999G990D00'), ',.', '.,') || ' de R$ 5.000,00.') order by x.total desc)
        from (select loja, sum(valor) total from premios where edicao = v_ed and valor is not null group by loja having sum(valor) >= 4000) x
        join lojas l on l.id = x.loja and l.cidade = _cidade()), '[]'::jsonb);
  return r;
end $function$;

CREATE OR REPLACE FUNCTION public._papel()
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare q equipe%rowtype;
begin
  select * into q from equipe where usuario = auth.uid();
  if not found then return null; end if;
  if q.papel <> 'adm' and exists (select 1 from entidades z where z.cidade = q.cidade and z.situacao = 'suspensa') then
    raise exception 'O acesso desta entidade está suspenso. Fale com a administração do Circuito.';
  end if;
  perform set_config('circuito.ator', q.usuario::text, true);          -- quem está agindo (para o histórico)
  perform set_config('circuito.ator_papel', q.papel, true);
  if q.cidade is not null then perform set_config('circuito.cidade', q.cidade, true); end if;
  return q.papel;
end $function$;

CREATE OR REPLACE FUNCTION public._sorteios_json(p_ed bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'sorteado_em', s.sorteado_em,
           'qtd', (select count(*) from premios p where p.sorteio = s.id),
           'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
           'vales', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                     from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
           'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', _v_fone(c.whatsapp, c.termo_versao),
             'compras', (select coalesce(jsonb_agg(distinct l.nome), '[]'::jsonb) from carimbos k join lojas l on l.id = k.loja
                         where k.edicao = p_ed and k.cliente = q.cliente and k.tipo = 'compra')) end) order by s.ordem), '[]'::jsonb)
  from sorteios s left join cupons q on q.id = s.cupom left join clientes c on c.id = q.cliente where s.edicao = p_ed
$function$;

CREATE OR REPLACE FUNCTION public.adm_carimbos(p_loja uuid, p_tipo text, p_de date, p_ate date, p_busca text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint;
begin
  perform _so_adm();
  v_ed := (_ed_vista()).id;   -- a edição atual ou, em consulta, uma encerrada
  return coalesce((select jsonb_agg(x.j) from (
    select jsonb_build_object('em', k.criado_em, 'cliente', _v_nome(c.nome, c.termo_versao), 'whatsapp', _v_fone(c.whatsapp, c.termo_versao), 'loja', l.nome, 'tipo', k.tipo) j
    from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja and l.cidade = _cidade()
    where k.edicao = v_ed and not c.teste and not l.teste
      and (p_loja is null or k.loja = p_loja)
      and (coalesce(p_tipo, '') = '' or k.tipo = p_tipo)
      and (p_de is null or (k.criado_em at time zone 'America/Sao_Paulo')::date >= p_de)
      and (p_ate is null or (k.criado_em at time zone 'America/Sao_Paulo')::date <= p_ate)
      and (coalesce(p_busca, '') = '' or (_pessoa_ok(c.termo_versao) and c.nome ilike '%' || p_busca || '%'))
    order by k.criado_em desc, k.id desc
    limit 5000) x), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_contatos_autorizados()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(c.whatsapp) from clientes c where c.publicidade and _pessoa_ok(c.termo_versao) and not c.teste and c.id in (select cliente from cliente_cidades where cidade = _cidade())), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_crm(p_busca text, p_segmento text, p_loja uuid, p_min integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint;
begin
  perform _so_adm();
  v_ed := (_ed_vista()).id;   -- a edição atual ou, em consulta, uma encerrada
  return coalesce((select jsonb_agg(x.j) from (
    select jsonb_build_object(
             'nome', b.nome, 'whatsapp', b.whatsapp, 'criado_em', b.criado_em, 'termo_em', b.termo_em,
             'visitas', b.visitas, 'compras', b.compras, 'carimbos', b.carimbos, 'cupons', b.cupons,
             'ultimo', b.ultimo, 'lojas', b.lojas, 'lojas_compra', b.lojas_compra, 'premio', b.premio) j,
           b.nome
    from (
      select c.id, _v_nome(c.nome, c.termo_versao) nome, _v_fone(c.whatsapp, c.termo_versao) whatsapp, c.criado_em, c.termo_em,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'visita') visitas,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra') compras,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id) carimbos,
        (select count(*) from cupons q where q.edicao = v_ed and q.cliente = c.id) cupons,
        (select max(k.criado_em) from carimbos k where k.edicao = v_ed and k.cliente = c.id) ultimo,
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja and l.cidade = _cidade() where k.edicao = v_ed and k.cliente = c.id) lojas,
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja and l.cidade = _cidade() where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra') lojas_compra,
        (select min(s.ordem) from sorteios s join cupons q on q.id = s.cupom where s.edicao = v_ed and q.cliente = c.id) premio
      from clientes c where not c.teste and c.id in (select cliente from cliente_cidades where cidade = _cidade())
        and (coalesce(p_busca, '') = ''
             or (_pessoa_ok(c.termo_versao) and c.nome ilike '%' || p_busca || '%')
             or (length(regexp_replace(coalesce(p_busca, ''), '\D', '', 'g')) >= 3 and _pessoa_ok(c.termo_versao) and c.whatsapp like '%' || regexp_replace(p_busca, '\D', '', 'g') || '%'))
        and (p_loja is null or exists (select 1 from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.loja = p_loja))
    ) b
    where (p_min is null or b.carimbos >= p_min)
      and (coalesce(p_segmento, '') = ''
           or (p_segmento = 'compra' and b.compras > 0)
           or (p_segmento = 'so_visita' and b.visitas > 0 and b.compras = 0)
           or (p_segmento = 'com_cupom' and b.cupons > 0)
           or (p_segmento = 'premiado' and b.premio is not null))
    order by b.nome
    limit 5000) x), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_nova_edicao(p_nome text, p_d1 date, p_d2 date)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v edicoes%rowtype;
begin
  perform _so_adm();          -- a entidade organizadora cria as edições da sua cidade
  if length(trim(coalesce(p_nome, ''))) < 3 then raise exception 'Informe o nome da nova edição.'; end if;
  if p_d1 is null or p_d2 is null or p_d1 > p_d2 then raise exception 'Confira as datas: o primeiro dia vem antes do último.'; end if;
  select * into v from edicoes where atual and cidade = _cidade();   -- a nova edição herda as regras da anterior
  delete from leituras where edicao in (select id from edicoes where atual and cidade = _cidade());
  update edicoes set atual = false, encerrada_em = now() where atual and cidade = _cidade();
  insert into edicoes (nome, d1, d2, modo, atual, carimbos_por_cupom, visita_vale, limite_por_dia)
  values (trim(p_nome), p_d1, p_d2, 'fechado', true, coalesce(v.carimbos_por_cupom, 5), coalesce(v.visita_vale, true), coalesce(v.limite_por_dia, false));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_regras(p_por_cupom integer, p_visita_vale boolean, p_limite_dia boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare e edicoes%rowtype;
begin
  perform _so_adm();          -- a entidade organizadora define as regras da sua cidade
  select * into e from edicoes where atual and cidade = _cidade();
  if not found then raise exception 'Esta cidade ainda não tem edição. Crie a edição antes de definir as regras.'; end if;
  if p_por_cupom is null or p_por_cupom < 3 or p_por_cupom > 10 then raise exception 'Os carimbos para um cupom ficam entre 3 e 10.'; end if;
  if p_visita_vale is null or p_limite_dia is null then raise exception 'Informe todas as regras.'; end if;
  if exists (select 1 from carimbos where edicao = e.id) then
    raise exception 'Esta edição já tem carimbos. As regras só mudam antes do primeiro carimbo.';
  end if;
  update edicoes set carimbos_por_cupom = p_por_cupom, visita_vale = p_visita_vale, limite_por_dia = p_limite_dia where id = e.id;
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
  e := _ed_vista();   -- a edição atual ou, em consulta, uma encerrada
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
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', _v_nome(c.nome, c.termo_versao), 'whatsapp', _v_fone(c.whatsapp, c.termo_versao), 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id and (coalesce(e.visita_vale, true) or k.tipo = 'compra')),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c where not c.teste and c.id in (select cliente from cliente_cidades where cidade = _cidade())), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor, 'situacao', p.situacao,
                 'novo_nome', p.novo_nome, 'novo_valor', p.novo_valor, 'alteracao_em', p.alteracao_em,
                 'oferecido_por', coalesce((select l.nome from lojas l where l.cidade = _cidade() and l.id = p.loja), p.oferecido_por),
                 'sorteio_ordem', (select s.ordem from sorteios s where s.id = p.sorteio), 'entregue_em', p.entregue_em,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = (select s.cupom from sorteios s where s.id = p.sorteio)),
                 'numero', (select q.numero from cupons q where q.id = (select s.cupom from sorteios s where s.id = p.sorteio))) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id),
    'sem_premio', (select count(*) from premios p where p.edicao = e.id and p.sorteio is null and p.situacao = 'aceito'),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', _v_nome(c.nome, c.termo_versao), 'whatsapp', _v_fone(c.whatsapp, c.termo_versao), 'em', q.criado_em) order by q.numero)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('usuario', q.usuario, 'email', u.email, 'papel', q.papel, 'entidade', q.entidade, 'eu', q.usuario = auth.uid()) order by q.papel, u.email)
                 from equipe q join auth.users u on u.id = q.usuario where q.cidade = _cidade() or (q.cidade is null and _papel() = 'adm')), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual and x.cidade = _cidade()), '[]'::jsonb),
    'consulta', coalesce(not e.atual, false),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste and id in (select cliente from cliente_cidades where cidade = _cidade())),
                                  'lojas', (select count(*) from lojas where cidade = _cidade() and termo_em is not null and not teste)));
end $function$;

-- ---------- cadastro: leitura (plataforma e a própria entidade) ----------
create or replace function adm_entidade() returns jsonb language plpgsql security definer set search_path = public as $f$
declare z entidades%rowtype; v_cid text;
begin
  perform _so_adm();
  v_cid := _cidade();
  select * into z from entidades where cidade = v_cid;
  return jsonb_build_object('cidade', v_cid, 'pode_editar', _papel() = 'adm',
    'entidade', case when z.cidade is null then null else to_jsonb(z) end,
    'acessos', (select count(*) from equipe q where q.cidade = v_cid and q.papel = 'organizador'));
end $f$;

-- ---------- cadastro: gravação (só a plataforma) ----------
create or replace function adm_entidade_salvar(p jsonb) returns void language plpgsql security definer set search_path = public as $f$
declare v_cid text; t jsonb := coalesce(p, '{}'::jsonb);
        v_razao text := trim(coalesce(t->>'razao_social', '')); v_fant text := trim(coalesce(t->>'nome_fantasia', ''));
        v_cnpj text := _cnpj(t->>'cnpj'); v_end text := trim(coalesce(t->>'endereco', ''));
        v_tel text := trim(coalesce(t->>'telefone', '')); v_mail text := lower(trim(coalesce(t->>'email', '')));
        v_rn text := trim(coalesce(t->>'rep_nome', '')); v_rc text := trim(coalesce(t->>'rep_cargo', ''));
        v_rw text := regexp_replace(coalesce(t->>'rep_whatsapp', ''), '[^0-9]', '', 'g'); v_rm text := lower(trim(coalesce(t->>'rep_email', '')));
        v_logo text := nullif(t->>'logo', ''); v_mand date; v_la date; v_lf date; v_lv text := nullif(trim(coalesce(t->>'licenca_versao', '')), '');
begin
  perform _so_plataforma();
  v_cid := _cidade();
  if length(v_razao) < 3 then raise exception 'Informe a razão social.'; end if;
  if length(v_fant) < 2 then raise exception 'Informe o nome fantasia (como a entidade é conhecida).'; end if;
  if length(v_cnpj) <> 14 or not _cnpj_valido(v_cnpj) then raise exception 'CNPJ inválido. Confira os 14 caracteres.'; end if;
  if length(v_end) < 5 then raise exception 'Informe o endereço.'; end if;
  if length(regexp_replace(v_tel, '[^0-9]', '', 'g')) < 8 then raise exception 'Informe o telefone da entidade.'; end if;
  if v_mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'Informe o e-mail institucional.'; end if;
  if length(v_rn) < 5 or position(' ' in v_rn) = 0 then raise exception 'Informe o nome completo do representante legal.'; end if;
  if length(v_rc) < 3 then raise exception 'Informe o cargo do representante legal.'; end if;
  if length(v_rw) < 10 then raise exception 'Informe o WhatsApp do representante legal, com DDD.'; end if;
  if v_rm !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'Informe o e-mail do representante legal.'; end if;
  if v_logo is not null and (v_logo not like 'data:image/%' or length(v_logo) > 80000) then raise exception 'Logotipo inválido ou grande demais.'; end if;
  begin
    v_mand := nullif(t->>'mandato_fim', '')::date; v_la := nullif(t->>'licenca_aceite_em', '')::date; v_lf := nullif(t->>'licenca_ate', '')::date;
  exception when others then raise exception 'Confira as datas informadas.'; end;
  if v_la is not null and v_lf is not null and v_lf < v_la then raise exception 'A licença termina depois da data do aceite.'; end if;
  if (v_la is not null or v_lf is not null) and v_lv is null then raise exception 'Informe a versão do termo de licença aceito.'; end if;
  insert into entidades (cidade, razao_social, nome_fantasia, cnpj, endereco, telefone, email, logo, rep_nome, rep_cargo, rep_whatsapp, rep_email,
                         mandato_fim, licenca_versao, licenca_aceite_em, licenca_ate)
  values (v_cid, v_razao, v_fant, v_cnpj, v_end, v_tel, v_mail, v_logo, v_rn, v_rc, v_rw, v_rm, v_mand, v_lv, v_la, v_lf)
  on conflict (cidade) do update set razao_social = excluded.razao_social, nome_fantasia = excluded.nome_fantasia, cnpj = excluded.cnpj,
    endereco = excluded.endereco, telefone = excluded.telefone, email = excluded.email,
    logo = case when t ? 'logo' then excluded.logo else entidades.logo end,
    rep_nome = excluded.rep_nome, rep_cargo = excluded.rep_cargo, rep_whatsapp = excluded.rep_whatsapp, rep_email = excluded.rep_email,
    mandato_fim = excluded.mandato_fim, licenca_versao = excluded.licenca_versao, licenca_aceite_em = excluded.licenca_aceite_em,
    licenca_ate = excluded.licenca_ate, atualizado_em = now();
  update cidades set entidades = v_fant where id = v_cid;          -- o nome que aparece nas telas da cidade
  update equipe set entidade = v_fant where cidade = v_cid and papel = 'organizador';   -- e no comprovante do sorteio
end $f$;

-- ---------- suspender ou reativar (só a plataforma) ----------
create or replace function adm_entidade_situacao(p_situacao text) returns void language plpgsql security definer set search_path = public as $f$
begin
  perform _so_plataforma();
  if p_situacao is null or p_situacao not in ('ativa', 'suspensa') then raise exception 'Situação inválida.'; end if;
  update entidades set situacao = p_situacao, suspensa_em = case when p_situacao = 'suspensa' then now() end, atualizado_em = now()
   where cidade = _cidade();
  if not found then raise exception 'Esta cidade ainda não tem entidade cadastrada.'; end if;
end $f$;

revoke all on function adm_entidade(), adm_entidade_salvar(jsonb), adm_entidade_situacao(text) from public, anon;
grant execute on function adm_entidade(), adm_entidade_salvar(jsonb), adm_entidade_situacao(text) to authenticated;

commit;

select 'Pronto: entidade organizadora por cidade, com cadastro, licença e suspensão.' as resultado;
