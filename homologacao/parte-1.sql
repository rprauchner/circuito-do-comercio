-- =====================================================================
-- HOMOLOGAÇÃO · PARTE 1 de 4
-- Monta o banco de TESTES (um projeto Supabase separado do real).
-- NUNCA rode no projeto real. Rode as partes em ordem: 1, 2, 3, 4.
-- Contém, nesta ordem: 1-banco.sql, 2-dados-ficticios.sql, 3-correcao-login-cliente.sql, 4-login-loja-cnpj.sql, 5-vale-compras.sql, 6-premios-e-entrega.sql, 7-entidade-minima.sql, 8-mapa-lojas.sql, 9-premios-lojas-e-compras.sql, 10-experiencia.sql, 11-vales-no-painel-da-loja.sql, 12-escolher-vales-do-premio.sql, 13-loja-cadastra-brindes.sql, 14-relatorios-crm.sql, 15-protecoes-antifraude.sql, 16-cpf-unico.sql, 18-liquida-ofertas.sql
-- =====================================================================

do $trava$
begin
  if to_regclass('public.lojas') is not null then
    raise exception 'PAREI: este banco já tem o Circuito instalado. A homologação só pode ser montada num projeto novo e vazio.';
  end if;
end $trava$;

-- >>>>>>>>>> 1-banco.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · banco de dados (Supabase / Postgres)
-- Cole este arquivo inteiro no SQL Editor do Supabase e clique em Run.
-- Pode ser executado uma única vez em um projeto novo.
-- =====================================================================

-- ---------- tabelas ----------
create table public.edicoes (
  id bigint generated always as identity primary key,
  nome text not null,
  d1 date not null,
  d2 date not null,
  modo text not null default 'fechado' check (modo in ('fechado','auto','aberto')),
  atual boolean not null default false,
  encerrada_em timestamptz,
  criado_em timestamptz not null default now()
);
create unique index edicoes_uma_atual on public.edicoes (atual) where atual;

create table public.lojas (
  id uuid primary key default gen_random_uuid(),
  codigo text unique not null,
  nome text not null,
  sigla text not null,
  cnpj text,
  responsavel text,
  email text,
  logo text,
  situacao text not null default 'pendente' check (situacao in ('pendente','ativa','desativada')),
  dono uuid unique references auth.users(id) on delete set null,
  termo_versao text,
  termo_em timestamptz,
  demo boolean not null default false,
  criado_em timestamptz not null default now()
);

create table public.clientes (
  id uuid primary key default gen_random_uuid(),
  usuario uuid unique references auth.users(id) on delete set null,
  nome text not null,
  whatsapp text unique not null,
  termo_versao text,
  termo_em timestamptz,
  demo boolean not null default false,
  criado_em timestamptz not null default now()
);

create table public.leituras (
  id bigint generated always as identity primary key,
  edicao bigint not null references public.edicoes(id) on delete cascade,
  cliente uuid not null references public.clientes(id) on delete cascade,
  loja uuid not null references public.lojas(id) on delete cascade,
  criado_em timestamptz not null default now(),
  unique (edicao, cliente, loja)
);

create table public.carimbos (
  id bigint generated always as identity primary key,
  edicao bigint not null references public.edicoes(id) on delete cascade,
  cliente uuid not null references public.clientes(id) on delete cascade,
  loja uuid not null references public.lojas(id) on delete cascade,
  tipo text not null check (tipo in ('visita','compra')),
  criado_em timestamptz not null default now(),
  unique (edicao, cliente, loja, tipo)
);
create index carimbos_cliente on public.carimbos (edicao, cliente);
create index carimbos_loja on public.carimbos (edicao, loja);

create table public.cupons (
  id bigint generated always as identity primary key,
  edicao bigint not null references public.edicoes(id) on delete cascade,
  numero int not null,
  cliente uuid not null references public.clientes(id) on delete cascade,
  criado_em timestamptz not null default now(),
  unique (edicao, numero)
);

create table public.premios (
  id bigint generated always as identity primary key,
  edicao bigint not null references public.edicoes(id) on delete cascade,
  nome text not null,
  oferecido_por text,
  cupom bigint references public.cupons(id) on delete set null,
  sorteado_em timestamptz,
  demo boolean not null default false
);

create table public.equipe (
  usuario uuid primary key references auth.users(id) on delete cascade,
  papel text not null check (papel in ('adm','entidade')),
  entidade text
);

-- Ninguém lê ou grava as tabelas direto pelo site: tudo passa pelas funções abaixo.
alter table public.edicoes  enable row level security;
alter table public.lojas    enable row level security;
alter table public.clientes enable row level security;
alter table public.leituras enable row level security;
alter table public.carimbos enable row level security;
alter table public.cupons   enable row level security;
alter table public.premios  enable row level security;
alter table public.equipe   enable row level security;

-- Edição de Natal: começa bloqueada; o adm libera.
insert into public.edicoes (nome, d1, d2, modo, atual) values ('Natal 2026', '2026-12-04', '2026-12-05', 'fechado', true);

-- ---------- funções internas ----------
create function public._aberta(e public.edicoes) returns boolean
language sql stable set search_path = public as $$
  select coalesce(e.modo = 'aberto' or (e.modo = 'auto' and (now() at time zone 'America/Sao_Paulo')::date between e.d1 and e.d2), false)
$$;

create function public._ed_json(e public.edicoes) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object('id', e.id, 'nome', e.nome, 'd1', e.d1, 'd2', e.d2, 'modo', e.modo, 'aberta', public._aberta(e))
$$;

create function public._papel() returns text
language sql stable security definer set search_path = public as $$
  select papel from equipe where usuario = auth.uid()
$$;

-- A cada 5 carimbos do cliente na edição, gera um cupom numerado.
create function public._cupom(p_edicao bigint, p_cliente uuid) returns void
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  select count(*) into n from carimbos where edicao = p_edicao and cliente = p_cliente;
  if n > 0 and n % 5 = 0 then
    insert into cupons (edicao, numero, cliente)
    values (p_edicao, (select coalesce(max(numero), 0) + 1 from cupons where edicao = p_edicao), p_cliente);
  end if;
end $$;

-- ---------- cliente ----------
create function public.cadastrar_cliente(p_nome text, p_termo text) returns void
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_mail text := coalesce(auth.jwt() ->> 'email', ''); v_fone text;
begin
  if v_uid is null then raise exception 'Entre na sua conta para continuar.'; end if;
  v_fone := split_part(v_mail, '@', 1);
  if v_mail not like '%@cliente.circuitodocomercio.com.br' or v_fone !~ '^[0-9]{10,11}$' then
    raise exception 'Esta conta não é de cliente.';
  end if;
  if length(trim(coalesce(p_nome, ''))) < 5 then raise exception 'Informe nome e sobrenome.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if exists (select 1 from clientes where usuario = v_uid) then return; end if;
  begin
    insert into clientes (usuario, nome, whatsapp, termo_versao, termo_em) values (v_uid, trim(p_nome), v_fone, p_termo, now());
  exception when unique_violation then
    raise exception 'Este WhatsApp já tem passaporte.';
  end;
end $$;

create function public.passaporte() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); c clientes%rowtype; e edicoes%rowtype;
begin
  if v_uid is null then raise exception 'Entre na sua conta para continuar.'; end if;
  select * into e from edicoes where atual;
  select * into c from clientes where usuario = v_uid;
  if not found then return jsonb_build_object('cliente', null, 'edicao', _ed_json(e)); end if;
  delete from leituras where cliente = c.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'cliente', jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp),
    'edicao', _ed_json(e),
    'carimbos', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'sigla', l.sigla, 'logo', l.logo, 'tipo', k.tipo, 'em', k.criado_em) order by k.criado_em, k.id)
                 from carimbos k join lojas l on l.id = k.loja where k.edicao = e.id and k.cliente = c.id), '[]'::jsonb),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'loja', l.nome) order by r.criado_em)
                 from leituras r join lojas l on l.id = r.loja where r.edicao = e.id and r.cliente = c.id), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'em', q.criado_em) order by q.numero)
                 from cupons q where q.edicao = e.id and q.cliente = c.id), '[]'::jsonb));
end $$;

-- O cliente leu o QR fixo da loja: entra na fila de confirmação do painel da loja.
create function public.pedir_carimbo(p_codigo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype; e edicoes%rowtype; l lojas%rowtype; n int;
begin
  select * into c from clientes where usuario = auth.uid();
  if not found then raise exception 'Crie seu passaporte para carimbar.'; end if;
  select * into e from edicoes where atual;
  if not _aberta(e) then raise exception 'Os carimbos só são liberados nos dias do Circuito.'; end if;
  select * into l from lojas where codigo = upper(trim(coalesce(p_codigo, '')));
  if not found then raise exception 'QR Code ou código de loja não reconhecido.'; end if;
  if l.situacao <> 'ativa' then raise exception 'Esta loja não está participando desta edição.'; end if;
  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id;
  if n >= 2 then raise exception 'Você já tem os dois carimbos desta loja.'; end if;
  insert into leituras (edicao, cliente, loja) values (e.id, c.id, l.id)
  on conflict (edicao, cliente, loja) do update set criado_em = now();
  return jsonb_build_object('loja', l.nome);
end $$;

create function public.cancelar_leitura(p_id bigint) returns void
language sql security definer set search_path = public as $$
  delete from leituras r using clientes c where r.id = p_id and c.id = r.cliente and c.usuario = auth.uid()
$$;

-- ---------- loja ----------
create function public.cadastrar_loja(p_nome text, p_cnpj text, p_responsavel text, p_logo text, p_termo text) returns void
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_nome text := trim(coalesce(p_nome, '')); v_cnpj text := regexp_replace(coalesce(p_cnpj, ''), '[^0-9]', '', 'g');
        v_cod text; v_sig text;
begin
  if v_uid is null then raise exception 'Entre na sua conta para continuar.'; end if;
  if exists (select 1 from lojas where dono = v_uid) then return; end if;
  if length(v_nome) < 3 then raise exception 'Informe o nome da loja.'; end if;
  if length(v_cnpj) <> 14 then raise exception 'O CNPJ precisa ter 14 números.'; end if;
  if length(trim(coalesce(p_responsavel, ''))) < 3 then raise exception 'Informe o responsável.'; end if;
  if coalesce(p_logo, '') not like 'data:image/%' or length(p_logo) > 80000 then raise exception 'Envie o logotipo da loja.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if exists (select 1 from lojas where cnpj = v_cnpj) then raise exception 'Este CNPJ já está cadastrado.'; end if;
  v_sig := upper(case when position(' ' in v_nome) > 0 then left(v_nome, 1) || substr(v_nome, position(' ' in v_nome) + 1, 1) else left(v_nome, 2) end);
  loop
    v_cod := upper(substr(md5(gen_random_uuid()::text), 1, 5));
    exit when not exists (select 1 from lojas where codigo = v_cod);
  end loop;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, logo, situacao, dono, termo_versao, termo_em)
  values (v_cod, v_nome, v_sig, v_cnpj, trim(p_responsavel), auth.jwt() ->> 'email', p_logo, 'pendente', v_uid, p_termo, now());
end $$;

create function public.painel_loja() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); l lojas%rowtype; e edicoes%rowtype;
begin
  if v_uid is null then raise exception 'Entre na sua conta para continuar.'; end if;
  select * into e from edicoes where atual;
  select * into l from lojas where dono = v_uid;
  if not found then return jsonb_build_object('loja', null, 'edicao', _ed_json(e)); end if;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb));
end $$;

-- A loja confirma a leitura com um clique: 'visita' (1 carimbo) ou 'compra' (visita + compra).
create function public.confirmar_leitura(p_id bigint, p_tipo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype; e edicoes%rowtype; r leituras%rowtype; v_vis boolean; v_com boolean; v_n int := 0;
begin
  select * into l from lojas where dono = auth.uid();
  if not found then raise exception 'Loja não encontrada.'; end if;
  if l.situacao <> 'ativa' then raise exception 'Sua loja não está ativa nesta edição.'; end if;
  select * into e from edicoes where atual;
  if not _aberta(e) then raise exception 'Carimbos bloqueados. A administração libera nos dias do Circuito.'; end if;
  if p_tipo not in ('visita', 'compra') then raise exception 'Tipo de carimbo inválido.'; end if;
  perform pg_advisory_xact_lock(e.id);
  select * into r from leituras where id = p_id and loja = l.id and edicao = e.id;
  if not found then raise exception 'Leitura não encontrada. Ela pode ter sido cancelada.'; end if;
  v_vis := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'visita');
  v_com := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'compra');
  if p_tipo = 'visita' and v_vis then raise exception 'Este cliente já tem o carimbo de visita desta loja.'; end if;
  if p_tipo = 'compra' and v_com then raise exception 'A compra deste cliente já foi carimbada.'; end if;
  if not v_vis then
    insert into carimbos (edicao, cliente, loja, tipo) values (e.id, r.cliente, l.id, 'visita');
    perform _cupom(e.id, r.cliente); v_n := v_n + 1;
  end if;
  if p_tipo = 'compra' then
    insert into carimbos (edicao, cliente, loja, tipo) values (e.id, r.cliente, l.id, 'compra');
    perform _cupom(e.id, r.cliente); v_n := v_n + 1;
  end if;
  delete from leituras where id = r.id;
  return jsonb_build_object('carimbos', v_n, 'cliente', (select nome from clientes where id = r.cliente));
end $$;

create function public.recusar_leitura(p_id bigint) returns void
language sql security definer set search_path = public as $$
  delete from leituras r using lojas l where r.id = p_id and l.id = r.loja and l.dono = auth.uid()
$$;

-- ---------- entidade (ACISB / Sindilojas) ----------
create function public.painel_entidade() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'entidade', (select coalesce(entidade, 'Administração') from equipe where usuario = auth.uid()),
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'participantes', (select count(distinct cliente) from carimbos where edicao = e.id),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'lojas', (select count(*) from lojas where situacao = 'ativa')),
    'por_loja', coalesce((select jsonb_agg(jsonb_build_object('nome', t.nome, 'visitas', t.v, 'compras', t.c) order by t.v + t.c desc, t.nome)
                 from (select l.nome, count(k.id) filter (where k.tipo = 'visita') v, count(k.id) filter (where k.tipo = 'compra') c
                       from lojas l left join carimbos k on k.loja = l.id and k.edicao = e.id where l.situacao = 'ativa' group by l.id, l.nome) t), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero desc)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'oferecido_por', p.oferecido_por,
                   'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp) end) order by p.id)
                 from premios p left join cupons q on q.id = p.cupom left join clientes c on c.id = q.cliente where p.edicao = e.id), '[]'::jsonb));
end $$;

-- Sorteia um cupom para o prêmio. Quem já ganhou nesta edição fica fora.
create function public.sortear(p_premio bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype; p premios%rowtype; v_c bigint;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  perform pg_advisory_xact_lock(e.id);
  select * into p from premios where id = p_premio and edicao = e.id;
  if not found then raise exception 'Prêmio não encontrado.'; end if;
  if p.cupom is not null then raise exception 'Este prêmio já foi sorteado.'; end if;
  select q.id into v_c from cupons q
  where q.edicao = e.id and q.cliente not in (select q2.cliente from premios p2 join cupons q2 on q2.id = p2.cupom where p2.edicao = e.id)
  order by gen_random_uuid() limit 1;
  if v_c is null then raise exception 'Não há cupons disponíveis para sortear.'; end if;
  update premios set cupom = v_c, sorteado_em = now() where id = p.id;
  return (select jsonb_build_object('numero', q.numero, 'nome', c.nome) from cupons q join clientes c on c.id = q.cliente where q.id = v_c);
end $$;

-- ---------- administração ----------
create function public._so_adm() returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if _papel() is distinct from 'adm' then raise exception 'Acesso restrito à administração.'; end if;
end $$;

create function public.painel_adm() returns jsonb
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
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'oferecido_por', p.oferecido_por,
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = p.cupom),
                 'numero', (select q.numero from cupons q where q.id = p.cupom)) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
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

create function public.adm_modo(p_modo text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if p_modo not in ('fechado', 'auto', 'aberto') then raise exception 'Modo inválido.'; end if;
  update edicoes set modo = p_modo where atual;
end $$;

create function public.adm_datas(p_d1 date, p_d2 date) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if p_d1 is null or p_d2 is null or p_d1 > p_d2 then raise exception 'Confira as datas: o primeiro dia vem antes do último.'; end if;
  update edicoes set d1 = p_d1, d2 = p_d2 where atual;
end $$;

-- Encerra a edição atual (o histórico fica guardado) e abre uma nova, bloqueada.
create function public.adm_nova_edicao(p_nome text, p_d1 date, p_d2 date) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if length(trim(coalesce(p_nome, ''))) < 3 then raise exception 'Informe o nome da nova edição.'; end if;
  if p_d1 is null or p_d2 is null or p_d1 > p_d2 then raise exception 'Confira as datas: o primeiro dia vem antes do último.'; end if;
  delete from leituras;
  update edicoes set atual = false, encerrada_em = now() where atual;
  insert into edicoes (nome, d1, d2, modo, atual) values (trim(p_nome), p_d1, p_d2, 'fechado', true);
end $$;

create function public.adm_loja_situacao(p_id uuid, p_situacao text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if p_situacao not in ('ativa', 'desativada') then raise exception 'Situação inválida.'; end if;
  update lojas set situacao = p_situacao where id = p_id;
  if p_situacao <> 'ativa' then delete from leituras where loja = p_id; end if;
end $$;

create function public.adm_premio_add(p_nome text, p_oferecido_por text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if length(trim(coalesce(p_nome, ''))) < 3 then raise exception 'Informe o prêmio.'; end if;
  insert into premios (edicao, nome, oferecido_por) select id, trim(p_nome), nullif(trim(coalesce(p_oferecido_por, '')), '') from edicoes where atual;
end $$;

create function public.adm_premio_del(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if exists (select 1 from premios where id = p_id and cupom is not null) then raise exception 'Este prêmio já foi sorteado e não pode ser removido.'; end if;
  delete from premios where id = p_id;
end $$;

-- Dá acesso de entidade a um usuário que já existe em Authentication > Users.
create function public.adm_equipe_add(p_email text, p_entidade text) returns void
language plpgsql security definer set search_path = public as $$
declare v uuid;
begin
  perform _so_adm();
  select id into v from auth.users where lower(email) = lower(trim(coalesce(p_email, '')));
  if v is null then raise exception 'Usuário não encontrado. Crie-o antes no Supabase, em Authentication > Users.'; end if;
  if length(trim(coalesce(p_entidade, ''))) < 2 then raise exception 'Informe o nome da entidade.'; end if;
  if exists (select 1 from equipe where usuario = v and papel = 'adm') then raise exception 'Este usuário já é administrador.'; end if;
  insert into equipe (usuario, papel, entidade) values (v, 'entidade', trim(p_entidade))
  on conflict (usuario) do update set entidade = excluded.entidade;
end $$;

create function public.adm_equipe_del(p_usuario uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if p_usuario = auth.uid() then raise exception 'Você não pode remover o seu próprio acesso.'; end if;
  delete from equipe where usuario = p_usuario;
end $$;

-- Apaga carimbos, cupons e sorteios da edição atual (para limpar os testes antes do evento).
create function public.adm_zerar_edicao() returns void
language plpgsql security definer set search_path = public as $$
declare v bigint;
begin
  perform _so_adm();
  select id into v from edicoes where atual;
  update premios set cupom = null, sorteado_em = null where edicao = v;
  delete from cupons where edicao = v;
  delete from carimbos where edicao = v;
  delete from leituras where edicao = v;
end $$;

-- Apaga lojas, clientes e prêmios fictícios da apresentação.
create function public.adm_apagar_demo() returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  delete from premios where demo;
  delete from clientes where demo;
  delete from lojas where demo;
end $$;

-- Usada só aqui no SQL Editor: transforma em administrador um usuário criado em Authentication > Users.
create function public.tornar_adm(p_email text) returns text
language plpgsql security definer set search_path = public as $$
declare v uuid;
begin
  select id into v from auth.users where lower(email) = lower(trim(p_email));
  if v is null then raise exception 'Usuário % não encontrado. Crie-o antes em Authentication > Users.', p_email; end if;
  insert into equipe (usuario, papel) values (v, 'adm') on conflict (usuario) do update set papel = 'adm', entidade = null;
  return 'Pronto: ' || p_email || ' agora é administrador.';
end $$;

-- ---------- permissões ----------
-- Fecha tudo e libera só o que o site usa. tornar_adm e as funções internas ficam fora.
revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function
  public.cadastrar_cliente(text, text), public.passaporte(), public.pedir_carimbo(text), public.cancelar_leitura(bigint),
  public.cadastrar_loja(text, text, text, text, text), public.painel_loja(), public.confirmar_leitura(bigint, text), public.recusar_leitura(bigint),
  public.painel_entidade(), public.sortear(bigint),
  public.painel_adm(), public.adm_modo(text), public.adm_datas(date, date), public.adm_nova_edicao(text, date, date),
  public.adm_loja_situacao(uuid, text), public.adm_premio_add(text, text), public.adm_premio_del(bigint),
  public.adm_equipe_add(text, text), public.adm_equipe_del(uuid), public.adm_zerar_edicao(), public.adm_apagar_demo()
to authenticated;


-- >>>>>>>>>> 2-dados-ficticios.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · dados fictícios para a apresentação
-- Rode DEPOIS do 1-banco.sql. Tudo aqui é marcado como demonstração e
-- sai com o botão "Apagar dados fictícios" na página do adm.
-- =====================================================================

-- 12 lojas de exemplo, já ativas
insert into public.lojas (codigo, nome, sigla, cnpj, responsavel, situacao, demo)
select 'DEMO' || lpad(i::text, 2, '0'), n, s, null, 'Loja de exemplo', 'ativa', true
from (values
  (1, 'Loja de Tecidos', 'LT'), (2, 'Calçados', 'CA'), (3, 'Ótica', 'OT'), (4, 'Livraria', 'LV'),
  (5, 'Cafeteria', 'CF'), (6, 'Moda Feminina', 'MF'), (7, 'Brinquedos', 'BR'), (8, 'Perfumaria', 'PF'),
  (9, 'Joalheria', 'JO'), (10, 'Eletrodomésticos', 'EL'), (11, 'Pet Shop', 'PS'), (12, 'Farmácia', 'FA')
) as t(i, n, s);

-- 16 clientes de exemplo (telefones inexistentes)
insert into public.clientes (nome, whatsapp, termo_versao, termo_em, demo)
select n, '5590000' || (1000 + i)::text, '1.0', now() - interval '1 day', true
from (values
  (1, 'Marina Teixeira'), (2, 'João Batista Lopes'), (3, 'Carla Menezes'), (4, 'Rafael Antunes'),
  (5, 'Luciana Prates'), (6, 'Pedro Vargas'), (7, 'Simone Dorneles'), (8, 'Tiago Fagundes'),
  (9, 'Beatriz Nogueira'), (10, 'André Camargo'), (11, 'Vera Saldanha'), (12, 'Gustavo Pires'),
  (13, 'Helena Brum'), (14, 'Marcelo Quadros'), (15, 'Daniela Rosa'), (16, 'Fábio Leal')
) as t(i, n);

-- visitas sorteadas nas últimas horas
insert into public.carimbos (edicao, cliente, loja, tipo, criado_em)
select e.id, c.id, l.id, 'visita', now() - interval '10 minutes' - random() * interval '5 hours'
from public.edicoes e, public.clientes c, public.lojas l
where e.atual and c.demo and l.demo and random() < 0.32;

-- parte das visitas virou compra
insert into public.carimbos (edicao, cliente, loja, tipo, criado_em)
select k.edicao, k.cliente, k.loja, 'compra', k.criado_em + interval '1 second'
from public.carimbos k join public.clientes c on c.id = k.cliente
where c.demo and k.tipo = 'visita' and random() < 0.45;

-- um cupom a cada 5 carimbos, na ordem em que aconteceram
insert into public.cupons (edicao, numero, cliente, criado_em)
select t.edicao, row_number() over (order by t.criado_em, t.id), t.cliente, t.criado_em
from (select k.id, k.edicao, k.cliente, k.criado_em,
             row_number() over (partition by k.cliente order by k.criado_em, k.id) rn
      from public.carimbos k join public.edicoes e on e.id = k.edicao and e.atual) t
where t.rn % 5 = 0;

-- prêmios de exemplo
insert into public.premios (edicao, nome, oferecido_por, demo)
select e.id, t.n, t.o, true
from public.edicoes e, (values
  ('Vale-compras de R$ 300', 'Calçados'), ('Cesta de Natal', 'Farmácia'),
  ('Kit de perfumaria', 'Perfumaria'), ('Café da manhã para dois', 'Cafeteria')
) as t(n, o)
where e.atual;

-- para a apresentação: carimbos liberados agora (depois volte para "Automático nas datas" no adm)
update public.edicoes set modo = 'aberto' where atual;


-- >>>>>>>>>> 3-correcao-login-cliente.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · correção do cadastro e login do cliente
-- Rode este arquivo no SQL Editor DEPOIS do 1-banco.sql (uma única vez).
-- O cliente passa a entrar com WhatsApp e senha guardados no próprio
-- banco, sem depender de e-mail. Loja, entidade e adm não mudam.
-- =====================================================================

alter table public.clientes
  add column if not exists sal text,
  add column if not exists senha_hash text,
  add column if not exists tentativas int not null default 0,
  add column if not exists bloqueado_ate timestamptz;

create table if not exists public.sessoes_cliente (
  token_hash text primary key,
  cliente uuid not null references public.clientes(id) on delete cascade,
  criado_em timestamptz not null default now()
);
alter table public.sessoes_cliente enable row level security;

-- versões antigas (dependiam do login por e-mail)
drop function if exists public.cadastrar_cliente(text, text);
drop function if exists public.passaporte();
drop function if exists public.pedir_carimbo(text);
drop function if exists public.cancelar_leitura(bigint);

-- ---------- funções internas ----------
create or replace function public._hash(p text) returns text
language sql immutable as $$ select encode(sha256(convert_to(p, 'UTF8')), 'hex') $$;

create or replace function public._fone(p text) returns text
language sql immutable as $$
  select case when length(d) > 11 and left(d, 2) = '55' then substr(d, 3) else d end
  from (select regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g') d) t
$$;

create or replace function public._nova_sessao(p_cliente uuid) returns text
language plpgsql security definer set search_path = public as $$
declare v text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
begin
  delete from sessoes_cliente where cliente = p_cliente and criado_em < now() - interval '90 days';
  insert into sessoes_cliente (token_hash, cliente) values (_hash(v), p_cliente);
  return v;
end $$;

create or replace function public._cli(p_token text) returns public.clientes
language plpgsql stable security definer set search_path = public as $$
declare c clientes%rowtype;
begin
  select k.* into c from sessoes_cliente s join clientes k on k.id = s.cliente where s.token_hash = _hash(coalesce(p_token, ''));
  if not found then raise exception 'Sessão expirada. Entre de novo com seu WhatsApp e senha.'; end if;
  return c;
end $$;

-- ---------- cliente ----------
create or replace function public.cadastrar_cliente(p_nome text, p_whatsapp text, p_senha text, p_termo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_fone text := _fone(p_whatsapp); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_id uuid;
begin
  if length(trim(coalesce(p_nome, ''))) < 5 or position(' ' in trim(p_nome)) = 0 then raise exception 'Informe nome e sobrenome.'; end if;
  if v_fone !~ '^[0-9]{10,11}$' then raise exception 'Informe o WhatsApp com DDD.'; end if;
  if coalesce(p_senha, '') !~ '^[0-9]{6}$' then raise exception 'A senha precisa ter 6 números.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if exists (select 1 from clientes where whatsapp = v_fone) then raise exception 'Este WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.'; end if;
  insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em)
  values (trim(p_nome), v_fone, v_sal, _hash(v_sal || p_senha), p_termo, now()) returning id into v_id;
  return jsonb_build_object('token', _nova_sessao(v_id));
end $$;

-- Devolve {token} ou {erro}. Após 5 senhas erradas, bloqueia o número por 15 minutos.
create or replace function public.entrar_cliente(p_whatsapp text, p_senha text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype;
begin
  select * into c from clientes where whatsapp = _fone(p_whatsapp);
  if not found or c.senha_hash is null then return jsonb_build_object('erro', 'WhatsApp ou senha não conferem.'); end if;
  if c.bloqueado_ate is not null and c.bloqueado_ate > now() then
    return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.');
  end if;
  if c.senha_hash <> _hash(c.sal || coalesce(p_senha, '')) then
    if c.tentativas >= 4 then update clientes set tentativas = 0, bloqueado_ate = now() + interval '15 minutes' where id = c.id;
    else update clientes set tentativas = tentativas + 1 where id = c.id; end if;
    return jsonb_build_object('erro', 'WhatsApp ou senha não conferem.');
  end if;
  update clientes set tentativas = 0, bloqueado_ate = null where id = c.id;
  return jsonb_build_object('token', _nova_sessao(c.id));
end $$;

create or replace function public.sair_cliente(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from sessoes_cliente where token_hash = _hash(coalesce(p_token, ''))
$$;

create or replace function public.passaporte(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where cliente = c.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'cliente', jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp),
    'edicao', _ed_json(e),
    'carimbos', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'sigla', l.sigla, 'logo', l.logo, 'tipo', k.tipo, 'em', k.criado_em) order by k.criado_em, k.id)
                 from carimbos k join lojas l on l.id = k.loja where k.edicao = e.id and k.cliente = c.id), '[]'::jsonb),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'loja', l.nome) order by r.criado_em)
                 from leituras r join lojas l on l.id = r.loja where r.edicao = e.id and r.cliente = c.id), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'em', q.criado_em) order by q.numero)
                 from cupons q where q.edicao = e.id and q.cliente = c.id), '[]'::jsonb));
end $$;

create or replace function public.pedir_carimbo(p_token text, p_codigo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype; l lojas%rowtype; n int;
begin
  select * into e from edicoes where atual;
  if not _aberta(e) then raise exception 'Os carimbos só são liberados nos dias do Circuito.'; end if;
  select * into l from lojas where codigo = upper(trim(coalesce(p_codigo, '')));
  if not found then raise exception 'QR Code ou código de loja não reconhecido.'; end if;
  if l.situacao <> 'ativa' then raise exception 'Esta loja não está participando desta edição.'; end if;
  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id;
  if n >= 2 then raise exception 'Você já tem os dois carimbos desta loja.'; end if;
  insert into leituras (edicao, cliente, loja) values (e.id, c.id, l.id)
  on conflict (edicao, cliente, loja) do update set criado_em = now();
  return jsonb_build_object('loja', l.nome);
end $$;

create or replace function public.cancelar_leitura(p_token text, p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token);
begin
  delete from leituras where id = p_id and cliente = c.id;
end $$;

-- ---------- permissões ----------
revoke execute on function
  public._hash(text), public._fone(text), public._nova_sessao(uuid), public._cli(text),
  public.cadastrar_cliente(text, text, text, text), public.entrar_cliente(text, text), public.sair_cliente(text),
  public.passaporte(text), public.pedir_carimbo(text, text), public.cancelar_leitura(text, bigint)
from public, anon, authenticated;
grant execute on function
  public.cadastrar_cliente(text, text, text, text), public.entrar_cliente(text, text), public.sair_cliente(text),
  public.passaporte(text), public.pedir_carimbo(text, text), public.cancelar_leitura(text, bigint)
to anon, authenticated;


-- >>>>>>>>>> 4-login-loja-cnpj.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · login da loja com CNPJ e senha
-- Rode no SQL Editor DEPOIS do 3-correcao-login-cliente.sql (uma única vez).
-- A loja passa a entrar com CNPJ e senha guardados no próprio banco.
-- O e-mail continua sendo pedido no cadastro, apenas para contato.
-- Entidade e adm não mudam.
-- =====================================================================

alter table public.lojas
  add column if not exists sal text,
  add column if not exists senha_hash text,
  add column if not exists tentativas int not null default 0,
  add column if not exists bloqueado_ate timestamptz;

create table if not exists public.sessoes_loja (
  token_hash text primary key,
  loja uuid not null references public.lojas(id) on delete cascade,
  criado_em timestamptz not null default now()
);
alter table public.sessoes_loja enable row level security;

-- versões antigas (dependiam do login por e-mail)
drop function if exists public.cadastrar_loja(text, text, text, text, text);
drop function if exists public.painel_loja();
drop function if exists public.confirmar_leitura(bigint, text);
drop function if exists public.recusar_leitura(bigint);

-- ---------- funções internas ----------
-- CNPJ sem pontuação. Aceita letras, por causa do CNPJ alfanumérico.
create or replace function public._cnpj(p text) returns text
language sql immutable as $$ select upper(regexp_replace(coalesce(p, ''), '[^0-9A-Za-z]', '', 'g')) $$;

create or replace function public._nova_sessao_loja(p_loja uuid) returns text
language plpgsql security definer set search_path = public as $$
declare v text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
begin
  delete from sessoes_loja where loja = p_loja and criado_em < now() - interval '90 days';
  insert into sessoes_loja (token_hash, loja) values (_hash(v), p_loja);
  return v;
end $$;

create or replace function public._loj(p_token text) returns public.lojas
language plpgsql stable security definer set search_path = public as $$
declare l lojas%rowtype;
begin
  select k.* into l from sessoes_loja s join lojas k on k.id = s.loja where s.token_hash = _hash(coalesce(p_token, ''));
  if not found then raise exception 'Sessão expirada. Entre de novo com CNPJ e senha.'; end if;
  return l;
end $$;

-- ---------- loja ----------
create or replace function public.cadastrar_loja(p_nome text, p_cnpj text, p_responsavel text, p_email text, p_senha text, p_logo text, p_termo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_nome text := trim(coalesce(p_nome, '')); v_cnpj text := _cnpj(p_cnpj); v_mail text := lower(trim(coalesce(p_email, '')));
        v_sal text := replace(gen_random_uuid()::text, '-', ''); v_cod text; v_sig text; v_id uuid;
begin
  if length(v_nome) < 3 then raise exception 'Informe o nome da loja.'; end if;
  if length(v_cnpj) <> 14 then raise exception 'O CNPJ precisa ter 14 caracteres.'; end if;
  if length(trim(coalesce(p_responsavel, ''))) < 3 then raise exception 'Informe o responsável.'; end if;
  if v_mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'Informe um e-mail de contato válido.'; end if;
  if length(coalesce(p_senha, '')) < 6 then raise exception 'A senha precisa ter pelo menos 6 caracteres.'; end if;
  if coalesce(p_logo, '') not like 'data:image/%' or length(p_logo) > 80000 then raise exception 'Envie o logotipo da loja.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if exists (select 1 from lojas where cnpj = v_cnpj) then raise exception 'Este CNPJ já está cadastrado. Use a opção "Entrar".'; end if;
  v_sig := upper(case when position(' ' in v_nome) > 0 then left(v_nome, 1) || substr(v_nome, position(' ' in v_nome) + 1, 1) else left(v_nome, 2) end);
  loop
    v_cod := upper(substr(md5(gen_random_uuid()::text), 1, 5));
    exit when not exists (select 1 from lojas where codigo = v_cod);
  end loop;
  insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, logo, situacao, sal, senha_hash, termo_versao, termo_em)
  values (v_cod, v_nome, v_sig, v_cnpj, trim(p_responsavel), v_mail, p_logo, 'pendente', v_sal, _hash(v_sal || p_senha), p_termo, now())
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao_loja(v_id));
end $$;

-- Devolve {token} ou {erro}. Após 5 senhas erradas, bloqueia o CNPJ por 15 minutos.
create or replace function public.entrar_loja(p_cnpj text, p_senha text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype;
begin
  select * into l from lojas where cnpj = _cnpj(p_cnpj) and cnpj <> '';
  if not found or l.senha_hash is null then return jsonb_build_object('erro', 'CNPJ ou senha não conferem.'); end if;
  if l.bloqueado_ate is not null and l.bloqueado_ate > now() then
    return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.');
  end if;
  if l.senha_hash <> _hash(l.sal || coalesce(p_senha, '')) then
    if l.tentativas >= 4 then update lojas set tentativas = 0, bloqueado_ate = now() + interval '15 minutes' where id = l.id;
    else update lojas set tentativas = tentativas + 1 where id = l.id; end if;
    return jsonb_build_object('erro', 'CNPJ ou senha não conferem.');
  end if;
  update lojas set tentativas = 0, bloqueado_ate = null where id = l.id;
  return jsonb_build_object('token', _nova_sessao_loja(l.id));
end $$;

create or replace function public.sair_loja(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from sessoes_loja where token_hash = _hash(coalesce(p_token, ''))
$$;

create or replace function public.painel_loja(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb));
end $$;

create or replace function public.confirmar_leitura(p_token text, p_id bigint, p_tipo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype; r leituras%rowtype; v_vis boolean; v_com boolean; v_n int := 0;
begin
  if l.situacao <> 'ativa' then raise exception 'Sua loja não está ativa nesta edição.'; end if;
  select * into e from edicoes where atual;
  if not _aberta(e) then raise exception 'Carimbos bloqueados. A administração libera nos dias do Circuito.'; end if;
  if p_tipo not in ('visita', 'compra') then raise exception 'Tipo de carimbo inválido.'; end if;
  perform pg_advisory_xact_lock(e.id);
  select * into r from leituras where id = p_id and loja = l.id and edicao = e.id;
  if not found then raise exception 'Leitura não encontrada. Ela pode ter sido cancelada.'; end if;
  v_vis := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'visita');
  v_com := exists (select 1 from carimbos where edicao = e.id and cliente = r.cliente and loja = l.id and tipo = 'compra');
  if p_tipo = 'visita' and v_vis then raise exception 'Este cliente já tem o carimbo de visita desta loja.'; end if;
  if p_tipo = 'compra' and v_com then raise exception 'A compra deste cliente já foi carimbada.'; end if;
  if not v_vis then
    insert into carimbos (edicao, cliente, loja, tipo) values (e.id, r.cliente, l.id, 'visita');
    perform _cupom(e.id, r.cliente); v_n := v_n + 1;
  end if;
  if p_tipo = 'compra' then
    insert into carimbos (edicao, cliente, loja, tipo) values (e.id, r.cliente, l.id, 'compra');
    perform _cupom(e.id, r.cliente); v_n := v_n + 1;
  end if;
  delete from leituras where id = r.id;
  return jsonb_build_object('carimbos', v_n, 'cliente', (select nome from clientes where id = r.cliente));
end $$;

create or replace function public.recusar_leitura(p_token text, p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  delete from leituras where id = p_id and loja = l.id;
end $$;

-- ---------- adm: definir nova senha para uma loja ----------
-- Serve para quem esqueceu a senha e para lojas cadastradas antes desta mudança.
create or replace function public.adm_loja_senha(p_id uuid, p_senha text) returns void
language plpgsql security definer set search_path = public as $$
declare v_sal text := replace(gen_random_uuid()::text, '-', '');
begin
  perform _so_adm();
  if length(coalesce(p_senha, '')) < 6 then raise exception 'A senha precisa ter pelo menos 6 caracteres.'; end if;
  if not exists (select 1 from lojas where id = p_id and coalesce(cnpj, '') <> '') then raise exception 'Esta loja não tem CNPJ cadastrado.'; end if;
  update lojas set sal = v_sal, senha_hash = _hash(v_sal || p_senha), tentativas = 0, bloqueado_ate = null where id = p_id;
  delete from sessoes_loja where loja = p_id;
end $$;

-- ---------- permissões ----------
revoke execute on function
  public._cnpj(text), public._nova_sessao_loja(uuid), public._loj(text),
  public.cadastrar_loja(text, text, text, text, text, text, text), public.entrar_loja(text, text), public.sair_loja(text),
  public.painel_loja(text), public.confirmar_leitura(text, bigint, text), public.recusar_leitura(text, bigint),
  public.adm_loja_senha(uuid, text)
from public, anon, authenticated;
grant execute on function
  public.cadastrar_loja(text, text, text, text, text, text, text), public.entrar_loja(text, text), public.sair_loja(text),
  public.painel_loja(text), public.confirmar_leitura(text, bigint, text), public.recusar_leitura(text, bigint)
to anon, authenticated;
grant execute on function public.adm_loja_senha(uuid, text) to authenticated;


-- >>>>>>>>>> 5-vale-compras.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · prêmios como vale-compras de cada loja
-- Rode no SQL Editor DEPOIS do 4-login-loja-cnpj.sql (uma única vez).
-- Cada vale-compras cadastrado em uma loja vira um prêmio, e portanto
-- um sorteio. O adm cadastra os vales dentro de cada loja.
-- =====================================================================

alter table public.premios
  add column if not exists loja uuid references public.lojas(id) on delete cascade,
  add column if not exists valor numeric(10,2);

drop function if exists public.adm_premio_add(text, text);

-- Adiciona um ou mais vale-compras de mesmo valor a uma loja, na edição atual.
create or replace function public.adm_vale_add(p_loja uuid, p_valor numeric, p_qtd int) returns void
language plpgsql security definer set search_path = public as $$
declare v_ed bigint; v_nome text;
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja) then raise exception 'Loja não encontrada.'; end if;
  if p_valor is null or p_valor <= 0 or p_valor > 99999 then raise exception 'Informe o valor do vale-compras.'; end if;
  if p_qtd is null or p_qtd < 1 or p_qtd > 50 then raise exception 'A quantidade deve ficar entre 1 e 50.'; end if;
  select id into v_ed from edicoes where atual;
  v_nome := 'Vale-compras de R$ ' || replace(to_char(round(p_valor, 2), 'FM999999990.00'), '.', ',');
  insert into premios (edicao, nome, loja, valor) select v_ed, v_nome, p_loja, round(p_valor, 2) from generate_series(1, p_qtd);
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
                 'ganhador', (select c.nome from cupons q join clientes c on c.id = q.cliente where q.id = p.cupom),
                 'numero', (select q.numero from cupons q where q.id = p.cupom)) order by p.id) from premios p where p.edicao = e.id), '[]'::jsonb),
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

create or replace function public.painel_entidade() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'entidade', (select coalesce(entidade, 'Administração') from equipe where usuario = auth.uid()),
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'participantes', (select count(distinct cliente) from carimbos where edicao = e.id),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'lojas', (select count(*) from lojas where situacao = 'ativa')),
    'por_loja', coalesce((select jsonb_agg(jsonb_build_object('nome', t.nome, 'visitas', t.v, 'compras', t.c) order by t.v + t.c desc, t.nome)
                 from (select l.nome, count(k.id) filter (where k.tipo = 'visita') v, count(k.id) filter (where k.tipo = 'compra') c
                       from lojas l left join carimbos k on k.loja = l.id and k.edicao = e.id where l.situacao = 'ativa' group by l.id, l.nome) t), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero desc)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'valor', p.valor,
                   'oferecido_por', coalesce((select l.nome from lojas l where l.id = p.loja), p.oferecido_por),
                   'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp) end) order by p.id)
                 from premios p left join cupons q on q.id = p.cupom left join clientes c on c.id = q.cliente where p.edicao = e.id), '[]'::jsonb));
end $$;

revoke execute on function public.adm_vale_add(uuid, numeric, int) from public, anon, authenticated;
grant execute on function public.adm_vale_add(uuid, numeric, int) to authenticated;


-- >>>>>>>>>> 6-premios-e-entrega.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · prêmios com vários vale-compras e entrega
-- Rode no SQL Editor DEPOIS do 5-vale-compras.sql (uma única vez).
--  * O adm monta os prêmios (1º, 2º, 3º…), cada um com uma quantidade
--    de vale-compras. O sorteio passa a ser por prêmio.
--  * O cliente vê a lista de prêmios e, se ganhar, o comprovante.
--  * A loja registra a entrega de cada vale-compras dela.
-- Sorteios feitos no modelo antigo (um por vale) são desfeitos.
-- =====================================================================

create table if not exists public.sorteios (
  id bigint generated always as identity primary key,
  edicao bigint not null references public.edicoes(id) on delete cascade,
  ordem int not null,
  qtd int not null,
  cupom bigint references public.cupons(id) on delete set null,
  sorteado_em timestamptz
);
alter table public.sorteios enable row level security;

alter table public.premios
  add column if not exists sorteio bigint references public.sorteios(id) on delete set null,
  add column if not exists entregue_em timestamptz;
update public.premios set cupom = null, sorteado_em = null where cupom is not null;

drop function if exists public.sortear(bigint);

-- ---------- funções internas ----------
create or replace function public._sorteios_json(p_ed bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'sorteado_em', s.sorteado_em,
           'qtd', (select count(*) from premios p where p.sorteio = s.id),
           'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
           'vales', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                     from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
           'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp) end) order by s.ordem), '[]'::jsonb)
  from sorteios s left join cupons q on q.id = s.cupom left join clientes c on c.id = q.cliente where s.edicao = p_ed
$$;

-- Distribui os vale-compras ainda sem prêmio: os de maior valor vão para os primeiros prêmios.
create or replace function public._distribuir(p_ed bigint) returns void
language plpgsql security definer set search_path = public as $$
declare s record; v_falta int;
begin
  for s in select id, qtd from sorteios where edicao = p_ed and cupom is null order by ordem loop
    v_falta := s.qtd - (select count(*) from premios where sorteio = s.id);
    if v_falta > 0 then
      update premios set sorteio = s.id where id in
        (select id from premios where edicao = p_ed and sorteio is null order by valor desc nulls last, id limit v_falta);
    end if;
  end loop;
end $$;

-- ---------- adm: prêmios ----------
create or replace function public.adm_sorteio_add(p_qtd int) returns void
language plpgsql security definer set search_path = public as $$
declare v_ed bigint; v_livres int;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  if p_qtd is null or p_qtd < 1 or p_qtd > 200 then raise exception 'Informe quantos vale-compras tem o prêmio.'; end if;
  select count(*) into v_livres from premios where edicao = v_ed and sorteio is null;
  if v_livres < p_qtd then raise exception 'Só há % vale-compras fora dos prêmios. Cadastre mais vales nas lojas ou diminua a quantidade.', v_livres; end if;
  insert into sorteios (edicao, ordem, qtd) values (v_ed, (select coalesce(max(ordem), 0) + 1 from sorteios where edicao = v_ed), p_qtd);
  perform _distribuir(v_ed);
end $$;

create or replace function public.adm_sorteio_del(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare s sorteios%rowtype;
begin
  perform _so_adm();
  select * into s from sorteios where id = p_id;
  if not found then return; end if;
  if s.cupom is not null then raise exception 'Este prêmio já foi sorteado e não pode ser removido.'; end if;
  delete from sorteios where id = p_id;
  update sorteios set ordem = ordem - 1 where edicao = s.edicao and ordem > s.ordem;
end $$;

-- Refaz a distribuição dos vales entre os prêmios ainda não sorteados.
create or replace function public.adm_sorteio_redistribuir() returns void
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  update premios set sorteio = null where edicao = v_ed and sorteio in (select id from sorteios where edicao = v_ed and cupom is null);
  perform _distribuir(v_ed);
end $$;

create or replace function public.adm_premio_del(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if exists (select 1 from premios p join sorteios s on s.id = p.sorteio where p.id = p_id and s.cupom is not null) then
    raise exception 'Este vale-compras faz parte de um prêmio já sorteado e não pode ser removido.';
  end if;
  delete from premios where id = p_id;
end $$;

create or replace function public.adm_zerar_edicao() returns void
language plpgsql security definer set search_path = public as $$
declare v bigint;
begin
  perform _so_adm();
  select id into v from edicoes where atual;
  update sorteios set cupom = null, sorteado_em = null where edicao = v;
  update premios set cupom = null, sorteado_em = null, entregue_em = null where edicao = v;
  delete from cupons where edicao = v;
  delete from carimbos where edicao = v;
  delete from leituras where edicao = v;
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

-- ---------- entidade ----------
create or replace function public.painel_entidade() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'entidade', (select coalesce(entidade, 'Administração') from equipe where usuario = auth.uid()),
    'edicao', _ed_json(e),
    'totais', jsonb_build_object(
      'participantes', (select count(distinct cliente) from carimbos where edicao = e.id),
      'carimbos', (select count(*) from carimbos where edicao = e.id),
      'cupons', (select count(*) from cupons where edicao = e.id),
      'lojas', (select count(*) from lojas where situacao = 'ativa')),
    'por_loja', coalesce((select jsonb_agg(jsonb_build_object('nome', t.nome, 'visitas', t.v, 'compras', t.c) order by t.v + t.c desc, t.nome)
                 from (select l.nome, count(k.id) filter (where k.tipo = 'visita') v, count(k.id) filter (where k.tipo = 'compra') c
                       from lojas l left join carimbos k on k.loja = l.id and k.edicao = e.id where l.situacao = 'ativa' group by l.id, l.nome) t), '[]'::jsonb),
    'cupons', coalesce((select jsonb_agg(jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em) order by q.numero desc)
                 from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id), '[]'::jsonb),
    'sorteios', _sorteios_json(e.id));
end $$;

-- Sorteia um cupom para o prêmio inteiro. Quem já ganhou nesta edição fica fora.
create function public.sortear(p_sorteio bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype; s sorteios%rowtype; v_c bigint;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  perform pg_advisory_xact_lock(e.id);
  select * into s from sorteios where id = p_sorteio and edicao = e.id;
  if not found then raise exception 'Prêmio não encontrado.'; end if;
  if s.cupom is not null then raise exception 'Este prêmio já foi sorteado.'; end if;
  if not exists (select 1 from premios where sorteio = s.id) then raise exception 'Este prêmio ainda não tem vale-compras.'; end if;
  select q.id into v_c from cupons q
  where q.edicao = e.id and q.cliente not in (select q2.cliente from sorteios s2 join cupons q2 on q2.id = s2.cupom where s2.edicao = e.id)
  order by gen_random_uuid() limit 1;
  if v_c is null then raise exception 'Não há cupons disponíveis para sortear.'; end if;
  update sorteios set cupom = v_c, sorteado_em = now() where id = s.id;
  return (select jsonb_build_object('numero', q.numero, 'nome', c.nome, 'ordem', s.ordem) from cupons q join clientes c on c.id = q.cliente where q.id = v_c);
end $$;

-- ---------- cliente e loja ----------
create or replace function public.passaporte(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where cliente = c.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'cliente', jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp),
    'edicao', _ed_json(e),
    'carimbos', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'sigla', l.sigla, 'logo', l.logo, 'tipo', k.tipo, 'em', k.criado_em) order by k.criado_em, k.id)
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

create or replace function public.painel_loja(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao),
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

-- A loja marca (ou desmarca) a entrega de um vale-compras dela ao ganhador.
create or replace function public.registrar_entrega(p_token text, p_premio bigint, p_entregue boolean) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if not exists (select 1 from premios p join sorteios s on s.id = p.sorteio where p.id = p_premio and p.loja = l.id and s.cupom is not null) then
    raise exception 'Vale-compras não encontrado ou ainda não sorteado.';
  end if;
  update premios set entregue_em = case when coalesce(p_entregue, true) then now() else null end where id = p_premio;
end $$;

-- ---------- permissões ----------
revoke execute on function
  public._sorteios_json(bigint), public._distribuir(bigint),
  public.adm_sorteio_add(int), public.adm_sorteio_del(bigint), public.adm_sorteio_redistribuir(),
  public.sortear(bigint), public.registrar_entrega(text, bigint, boolean)
from public, anon, authenticated;
grant execute on function public.adm_sorteio_add(int), public.adm_sorteio_del(bigint), public.adm_sorteio_redistribuir(), public.sortear(bigint) to authenticated;
grant execute on function public.registrar_entrega(text, bigint, boolean) to anon, authenticated;


-- >>>>>>>>>> 7-entidade-minima.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · painel da entidade só com o necessário
-- Rode no SQL Editor DEPOIS do 6-premios-e-entrega.sql (uma única vez).
-- A entidade passa a receber apenas o que precisa para sortear:
--   * os prêmios (lojas e valores dos vale-compras);
--   * quantos cupons estão concorrendo (só o número);
--   * de cada prêmio sorteado, o número do cupom e o nome do ganhador.
-- Deixa de receber: lista de participantes, WhatsApp de qualquer pessoa,
-- movimento por loja, totais de carimbos e situação das entregas.
-- O corte é feito aqui no banco: esses dados não saem mais para ela.
-- =====================================================================
create or replace function public.painel_entidade() returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype;
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
  return jsonb_build_object(
    'entidade', (select coalesce(entidade, 'Administração') from equipe where usuario = auth.uid()),
    'edicao', jsonb_build_object('nome', e.nome),
    'cupons_total', (select count(*) from cupons where edicao = e.id),
    'sorteios', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'sorteado_em', s.sorteado_em,
                   'qtd', (select count(*) from premios p where p.sorteio = s.id),
                   'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
                   'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome) end) order by s.ordem)
                 from sorteios s left join cupons q on q.id = s.cupom left join clientes c on c.id = q.cliente where s.edicao = e.id), '[]'::jsonb));
end $$;


-- >>>>>>>>>> 8-mapa-lojas.sql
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


-- >>>>>>>>>> 9-premios-lojas-e-compras.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · lojas na lista de prêmios e compras do ganhador
-- Rode no SQL Editor DEPOIS do 8-mapa-lojas.sql (uma única vez).
--  * A lista de prêmios do cliente passa a trazer as lojas que oferecem
--    os vale-compras de cada prêmio.
--  * O comprovante do ganhador, no adm, passa a trazer as lojas onde ele
--    teve compra carimbada. A entidade não recebe essa informação.
-- =====================================================================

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
                   'sorteado', s.cupom is not null) order by s.ordem)
                 from sorteios s where s.edicao = e.id), '[]'::jsonb),
    'ganhos', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem, 'numero', q.numero, 'sorteado_em', s.sorteado_em,
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id)) order by s.ordem)
                 from sorteios s join cupons q on q.id = s.cupom where s.edicao = e.id and q.cliente = c.id), '[]'::jsonb));
end $$;

create or replace function public._sorteios_json(p_ed bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'ordem', s.ordem, 'sorteado_em', s.sorteado_em,
           'qtd', (select count(*) from premios p where p.sorteio = s.id),
           'total', (select coalesce(sum(p.valor), 0) from premios p where p.sorteio = s.id),
           'vales', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                     from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
           'ganhador', case when q.id is null then null else jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp,
             'compras', (select coalesce(jsonb_agg(distinct l.nome), '[]'::jsonb) from carimbos k join lojas l on l.id = k.loja
                         where k.edicao = p_ed and k.cliente = q.cliente and k.tipo = 'compra')) end) order by s.ordem), '[]'::jsonb)
  from sorteios s left join cupons q on q.id = s.cupom left join clientes c on c.id = q.cliente where s.edicao = p_ed
$$;


-- >>>>>>>>>> 10-experiencia.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · experiência oferecida pela loja
-- Rode no SQL Editor DEPOIS do 9-premios-lojas-e-compras.sql (uma única vez).
-- A loja cadastra, pelo painel, a experiência que oferece ao cliente nos
-- dias do Circuito. O texto aparece para todos no mapa das lojas.
-- =====================================================================

alter table public.lojas add column if not exists experiencia text;

drop function if exists public.loja_dados_salvar(text, text, text, text, double precision, double precision);

create or replace function public.loja_dados_salvar(p_token text, p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision, p_experiencia text) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_exp text := nullif(trim(coalesce(p_experiencia, '')), '');
begin
  if length(trim(coalesce(p_endereco, ''))) < 5 then raise exception 'Informe o endereço da loja.'; end if;
  if length(trim(coalesce(p_horario, ''))) < 3 then raise exception 'Informe o horário de funcionamento.'; end if;
  if length(regexp_replace(coalesce(p_contato, ''), '[^0-9]', '', 'g')) < 8 then raise exception 'Informe um telefone de contato da loja.'; end if;
  if not _pos_ok(p_lat, p_lng) then raise exception 'Posição no mapa inválida.'; end if;
  if length(v_exp) > 300 then raise exception 'Descreva a experiência em até 300 caracteres.'; end if;
  update lojas set endereco = trim(p_endereco), horario = trim(p_horario), contato = trim(p_contato), lat = p_lat, lng = p_lng, experiencia = v_exp where id = l.id;
end $$;

create or replace function public.lojas_publicas() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
           'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'lat', l.lat, 'lng', l.lng) order by l.nome), '[]'::jsonb)
  from lojas l where l.situacao = 'ativa'
$$;

create or replace function public.painel_loja(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao,
                               'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'lat', l.lat, 'lng', l.lng),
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
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'no_mapa', l.lat is not null,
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

revoke execute on function public.loja_dados_salvar(text, text, text, text, double precision, double precision, text) from public, anon, authenticated;
grant execute on function public.loja_dados_salvar(text, text, text, text, double precision, double precision, text) to anon, authenticated;


-- >>>>>>>>>> 11-vales-no-painel-da-loja.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · vale-compras oferecidos no painel do lojista
-- Rode no SQL Editor DEPOIS do 10-experiencia.sql (uma única vez).
-- O lojista passa a ver, no painel, os vale-compras que a loja oferece.
-- =====================================================================

create or replace function public.painel_loja(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao,
                               'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'lat', l.lat, 'lng', l.lng),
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
                 where p.loja = l.id and s.edicao = e.id), '[]'::jsonb),
    'vales', coalesce((select jsonb_agg(jsonb_build_object('valor', x.valor, 'qtd', x.qtd) order by x.valor desc)
                 from (select p.valor, count(*) qtd from premios p where p.edicao = e.id and p.loja = l.id group by p.valor) x), '[]'::jsonb));
end $$;


-- >>>>>>>>>> 12-escolher-vales-do-premio.sql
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


-- >>>>>>>>>> 13-loja-cadastra-brindes.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · a loja cadastra seus brindes e vale-compras
-- Rode no SQL Editor DEPOIS do 12-escolher-vales-do-premio.sql (uma única vez).
--  * O lojista cadastra, no painel dele, brindes e vale-compras.
--  * O adm só aceita, exclui e agrupa os itens em prêmios.
--  * Só item aceito entra em prêmio. O que já existe continua aceito.
-- =====================================================================

alter table public.premios add column if not exists situacao text not null default 'aceito';
do $$ begin
  alter table public.premios add constraint premios_situacao_chk check (situacao in ('pendente', 'aceito'));
exception when duplicate_object then null; end $$;

-- ---------- loja ----------
create or replace function public.loja_premio_add(p_token text, p_tipo text, p_valor numeric, p_descricao text, p_qtd int) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_ed bigint; v_nome text; v_valor numeric;
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select id into v_ed from edicoes where atual;
  if p_qtd is null or p_qtd < 1 or p_qtd > 20 then raise exception 'A quantidade deve ficar entre 1 e 20.'; end if;
  if (select count(*) from premios where edicao = v_ed and loja = l.id) + p_qtd > 60 then raise exception 'Limite de 60 itens por loja. Fale com a administração.'; end if;
  if p_tipo = 'vale' then
    if p_valor is null or p_valor <= 0 or p_valor > 99999 then raise exception 'Informe o valor do vale-compras.'; end if;
    v_valor := round(p_valor, 2);
    v_nome := 'Vale-compras de R$ ' || replace(to_char(v_valor, 'FM999999990.00'), '.', ',');
  elsif p_tipo = 'brinde' then
    v_nome := trim(coalesce(p_descricao, ''));
    if length(v_nome) < 3 then raise exception 'Descreva o brinde.'; end if;
    if length(v_nome) > 80 then raise exception 'Descreva o brinde em até 80 caracteres.'; end if;
  else
    raise exception 'Escolha brinde ou vale-compras.';
  end if;
  insert into premios (edicao, nome, loja, valor, situacao) select v_ed, v_nome, l.id, v_valor, 'pendente' from generate_series(1, p_qtd);
end $$;

-- A loja só remove o que ainda não foi aceito.
create or replace function public.loja_premio_del(p_token text, p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  delete from premios where id = p_id and loja = l.id and situacao = 'pendente';
  if not found then raise exception 'Este item já foi aceito. Para retirar, fale com a administração.'; end if;
end $$;

-- ---------- adm ----------
-- p_id nulo: aceita todos os pendentes da edição atual.
create or replace function public.adm_premio_aceitar(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update premios set situacao = 'aceito'
  where situacao = 'pendente' and edicao = (select id from edicoes where atual) and (p_id is null or id = p_id);
end $$;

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
  if (select count(*) from premios p where p.id = any(p_vales) and p.edicao = v_ed and p.situacao = 'aceito' and (p.sorteio is null or p.sorteio = p_id)) <> v_n then
    raise exception 'Algum item escolhido já está em outro prêmio ou ainda não foi aceito. Atualize a página e tente de novo.';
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
                 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'no_mapa', l.lat is not null,
                 'vales', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id),
                 'vales_pend', (select count(*) from premios p where p.edicao = e.id and p.loja = l.id and p.situacao = 'pendente'),
                 'vales_total', (select coalesce(sum(p.valor), 0) from premios p where p.edicao = e.id and p.loja = l.id),
                 'visitas', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'visita'),
                 'compras', (select count(*) from carimbos k where k.edicao = e.id and k.loja = l.id and k.tipo = 'compra'))
                 order by (l.situacao = 'pendente') desc, l.nome) from lojas l), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em, 'termo_versao', c.termo_versao,
                 'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),
                 'cupons', (select count(*) from cupons q where q.edicao = e.id and q.cliente = c.id)) order by c.nome) from clientes c), '[]'::jsonb),
    'premios', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'loja', p.loja, 'valor', p.valor, 'situacao', p.situacao,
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
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null), 'lojas', (select count(*) from lojas where termo_em is not null)));
end $$;

-- ---------- painéis da loja e do cliente ----------
create or replace function public.painel_loja(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao,
                               'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'lat', l.lat, 'lng', l.lng),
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
                   'ordem', (select s.ordem from sorteios s where s.id = p.sorteio)) order by p.id)
                 from premios p where p.edicao = e.id and p.loja = l.id), '[]'::jsonb));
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
                   'lojas', (select coalesce(jsonb_agg(distinct coalesce(l.nome, p.oferecido_por)), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id and coalesce(l.nome, p.oferecido_por) is not null),
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
                   'sorteado', s.cupom is not null) order by s.ordem)
                 from sorteios s where s.edicao = e.id), '[]'::jsonb),
    'ganhos', coalesce((select jsonb_agg(jsonb_build_object('ordem', s.ordem, 'numero', q.numero, 'sorteado_em', s.sorteado_em,
                   'vales', (select coalesce(jsonb_agg(jsonb_build_object('loja', coalesce(l.nome, p.oferecido_por), 'valor', p.valor, 'nome', p.nome, 'entregue_em', p.entregue_em) order by p.valor desc nulls last, p.id), '[]'::jsonb)
                             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id)) order by s.ordem)
                 from sorteios s join cupons q on q.id = s.cupom where s.edicao = e.id and q.cliente = c.id), '[]'::jsonb));
end $$;

revoke execute on function public.loja_premio_add(text, text, numeric, text, int), public.loja_premio_del(text, bigint), public.adm_premio_aceitar(bigint) from public, anon, authenticated;
grant execute on function public.loja_premio_add(text, text, numeric, text, int), public.loja_premio_del(text, bigint) to anon, authenticated;
grant execute on function public.adm_premio_aceitar(bigint) to authenticated;


-- >>>>>>>>>> 14-relatorios-crm.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · relatórios e CRM da administração
-- Rode no SQL Editor DEPOIS do 13-loja-cadastra-brindes.sql (uma única vez).
-- Duas consultas filtradas no banco, só para a administração:
--  * adm_crm: uma linha por participante, com perfil de compras e visitas.
--  * adm_carimbos: histórico de carimbos, com filtros por loja, tipo e período.
-- Ambas param em 5.000 linhas; o site mostra as primeiras e baixa tudo em CSV.
-- =====================================================================

create or replace function public.adm_crm(p_busca text, p_segmento text, p_loja uuid, p_min int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  return coalesce((select jsonb_agg(x.j) from (
    select jsonb_build_object(
             'nome', b.nome, 'whatsapp', b.whatsapp, 'criado_em', b.criado_em, 'termo_em', b.termo_em,
             'visitas', b.visitas, 'compras', b.compras, 'carimbos', b.carimbos, 'cupons', b.cupons,
             'ultimo', b.ultimo, 'lojas', b.lojas, 'lojas_compra', b.lojas_compra, 'premio', b.premio) j,
           b.nome
    from (
      select c.id, c.nome, c.whatsapp, c.criado_em, c.termo_em,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'visita') visitas,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra') compras,
        (select count(*) from carimbos k where k.edicao = v_ed and k.cliente = c.id) carimbos,
        (select count(*) from cupons q where q.edicao = v_ed and q.cliente = c.id) cupons,
        (select max(k.criado_em) from carimbos k where k.edicao = v_ed and k.cliente = c.id) ultimo,
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja where k.edicao = v_ed and k.cliente = c.id) lojas,
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra') lojas_compra,
        (select min(s.ordem) from sorteios s join cupons q on q.id = s.cupom where s.edicao = v_ed and q.cliente = c.id) premio
      from clientes c
      where (coalesce(p_busca, '') = ''
             or c.nome ilike '%' || p_busca || '%'
             or (length(regexp_replace(coalesce(p_busca, ''), '\D', '', 'g')) >= 3 and c.whatsapp like '%' || regexp_replace(p_busca, '\D', '', 'g') || '%'))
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
end $$;

create or replace function public.adm_carimbos(p_loja uuid, p_tipo text, p_de date, p_ate date, p_busca text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  return coalesce((select jsonb_agg(x.j) from (
    select jsonb_build_object('em', k.criado_em, 'cliente', c.nome, 'whatsapp', c.whatsapp, 'loja', l.nome, 'tipo', k.tipo) j
    from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja
    where k.edicao = v_ed
      and (p_loja is null or k.loja = p_loja)
      and (coalesce(p_tipo, '') = '' or k.tipo = p_tipo)
      and (p_de is null or (k.criado_em at time zone 'America/Sao_Paulo')::date >= p_de)
      and (p_ate is null or (k.criado_em at time zone 'America/Sao_Paulo')::date <= p_ate)
      and (coalesce(p_busca, '') = '' or c.nome ilike '%' || p_busca || '%')
    order by k.criado_em desc, k.id desc
    limit 5000) x), '[]'::jsonb);
end $$;

revoke execute on function public.adm_crm(text, text, uuid, int), public.adm_carimbos(uuid, text, date, date, text) from public, anon, authenticated;
grant execute on function public.adm_crm(text, text, uuid, int), public.adm_carimbos(uuid, text, date, date, text) to authenticated;


-- >>>>>>>>>> 15-protecoes-antifraude.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · proteções contra fraude
-- Rode no SQL Editor DEPOIS do 14-relatorios-crm.sql (uma única vez).
--  * CNPJ precisa ter dígitos verificadores válidos (também vale para o formato alfanumérico).
--  * Cada vale-compras: no máximo R$ 500,00. Total por loja na edição: no máximo R$ 5.000,00.
--  * Entrega já registrada não pode ser registrada de novo (só desfazer).
--  * Nova função adm_alertas: aba Alertas do painel da administração.
-- =====================================================================

-- ---------- 1) CNPJ com dígitos verificadores ----------
create or replace function public._cnpj_valido(p text) returns boolean
language plpgsql immutable as $$
declare s text := upper(regexp_replace(coalesce(p, ''), '[^0-9A-Za-z]', '', 'g'));
        i int; v int; soma int; d1 int; d2 int;
        pesos1 int[] := array[5,4,3,2,9,8,7,6,5,4,3,2];
        pesos2 int[] := array[6,5,4,3,2,9,8,7,6,5,4,3,2];
begin
  if length(s) <> 14 or substr(s, 13, 2) !~ '^[0-9]{2}$' then return false; end if;
  soma := 0;
  for i in 1..12 loop
    v := ascii(substr(s, i, 1)) - 48;
    if v < 0 or v > 35 then return false; end if;
    soma := soma + v * pesos1[i];
  end loop;
  d1 := case when soma % 11 < 2 then 0 else 11 - soma % 11 end;
  if d1 <> substr(s, 13, 1)::int then return false; end if;
  soma := 0;
  for i in 1..13 loop
    soma := soma + (ascii(substr(s, i, 1)) - 48) * pesos2[i];
  end loop;
  d2 := case when soma % 11 < 2 then 0 else 11 - soma % 11 end;
  return d2 = substr(s, 14, 1)::int;
end $$;

create or replace function public._lojas_cnpj_chk() returns trigger
language plpgsql as $$
begin
  if not new.demo and not _cnpj_valido(new.cnpj) then
    raise exception 'CNPJ inválido. Confira os 14 caracteres e tente de novo.';
  end if;
  return new;
end $$;

drop trigger if exists lojas_cnpj_chk on public.lojas;
create trigger lojas_cnpj_chk before insert or update of cnpj on public.lojas
  for each row execute function public._lojas_cnpj_chk();

-- ---------- 2) limite de valor dos vales ----------
create or replace function public.loja_premio_add(p_token text, p_tipo text, p_valor numeric, p_descricao text, p_qtd int) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_ed bigint; v_nome text; v_valor numeric;
        v_limite_vale constant numeric := 500; v_limite_loja constant numeric := 5000;
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select id into v_ed from edicoes where atual;
  if p_qtd is null or p_qtd < 1 or p_qtd > 20 then raise exception 'A quantidade deve ficar entre 1 e 20.'; end if;
  if (select count(*) from premios where edicao = v_ed and loja = l.id) + p_qtd > 60 then raise exception 'Limite de 60 itens por loja. Fale com a administração.'; end if;
  if p_tipo = 'vale' then
    if p_valor is null or p_valor <= 0 then raise exception 'Informe o valor do vale-compras.'; end if;
    if p_valor > v_limite_vale then raise exception 'Cada vale-compras pode ter no máximo R$ 500,00. Para valor maior, fale com a administração.'; end if;
    v_valor := round(p_valor, 2);
    if (select coalesce(sum(valor), 0) from premios where edicao = v_ed and loja = l.id) + v_valor * p_qtd > v_limite_loja then
      raise exception 'Sua loja chegaria a mais de R$ 5.000,00 em vales-compras nesta edição. Reduza a quantidade ou o valor.';
    end if;
    v_nome := 'Vale-compras de R$ ' || replace(to_char(v_valor, 'FM999999990.00'), '.', ',');
  elsif p_tipo = 'brinde' then
    v_nome := trim(coalesce(p_descricao, ''));
    if length(v_nome) < 3 then raise exception 'Descreva o brinde.'; end if;
    if length(v_nome) > 80 then raise exception 'Descreva o brinde em até 80 caracteres.'; end if;
  else
    raise exception 'Escolha brinde ou vale-compras.';
  end if;
  insert into premios (edicao, nome, loja, valor, situacao) select v_ed, v_nome, l.id, v_valor, 'pendente' from generate_series(1, p_qtd);
end $$;

-- ---------- 3) entrega não pode ser registrada duas vezes ----------
create or replace function public.registrar_entrega(p_token text, p_premio bigint, p_entregue boolean) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_ja timestamptz;
begin
  if not exists (select 1 from premios p join sorteios s on s.id = p.sorteio where p.id = p_premio and p.loja = l.id and s.cupom is not null) then
    raise exception 'Vale-compras não encontrado ou ainda não sorteado.';
  end if;
  select entregue_em into v_ja from premios where id = p_premio;
  if coalesce(p_entregue, true) then
    if v_ja is not null then
      raise exception 'Esta entrega já foi registrada em %.', to_char(v_ja at time zone 'America/Sao_Paulo', 'DD/MM "às" HH24:MI');
    end if;
    update premios set entregue_em = now() where id = p_premio;
  else
    update premios set entregue_em = null where id = p_premio;
  end if;
end $$;

-- ---------- 4) alertas para a administração ----------
create or replace function public.adm_alertas() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint; r jsonb := '[]'::jsonb;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  -- loja com 20 ou mais compras carimbadas na mesma hora
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'alto', 'titulo', 'Muitas compras em uma hora',
          'detalhe', l.nome || ': ' || x.n || ' compras entre ' || to_char(x.h at time zone 'America/Sao_Paulo', 'DD/MM HH24:MI') || ' e ' || to_char((x.h + interval '1 hour') at time zone 'America/Sao_Paulo', 'HH24:MI') || '.') order by x.n desc)
        from (select k.loja, date_trunc('hour', k.criado_em) h, count(*) n from carimbos k
              where k.edicao = v_ed and k.tipo = 'compra' group by 1, 2 having count(*) >= 20) x
        join lojas l on l.id = x.loja), '[]'::jsonb);
  -- cliente com 5 carimbos em menos de 10 minutos
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'alto', 'titulo', 'Carimbos em rajada',
          'detalhe', c.nome || ' (' || c.whatsapp || '): ' || x.n || ' carimbos em ' || extract(minute from x.dur)::int || ' min.') order by x.n desc)
        from (select k.cliente, count(*) n, max(k.criado_em) - min(k.criado_em) dur from carimbos k
              where k.edicao = v_ed group by k.cliente having count(*) >= 5 and max(k.criado_em) - min(k.criado_em) < interval '10 minutes') x
        join clientes c on c.id = x.cliente), '[]'::jsonb);
  -- ganhador de prêmio que nunca fez compra
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'medio', 'titulo', 'Ganhador sem nenhuma compra carimbada',
          'detalhe', s.ordem || 'º prêmio: cupom ' || lpad(q.numero::text, 4, '0') || ', ' || c.nome || ' (' || c.whatsapp || ').') order by s.ordem)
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
        join lojas l on l.id = x.loja), '[]'::jsonb);
  return r;
end $$;

revoke execute on function public._cnpj_valido(text), public.loja_premio_add(text, text, numeric, text, int), public.registrar_entrega(text, bigint, boolean), public.adm_alertas()
  from public, anon, authenticated;
grant execute on function public.loja_premio_add(text, text, numeric, text, int), public.registrar_entrega(text, bigint, boolean) to anon, authenticated;
grant execute on function public.adm_alertas() to authenticated;


-- >>>>>>>>>> 16-cpf-unico.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · CPF único por passaporte
-- Rode no SQL Editor DEPOIS do 15-protecoes-antifraude.sql (uma única vez).
--  * Cadastro do cliente exige CPF válido (dígitos verificadores).
--  * Um CPF = um passaporte. O CPF NÃO é guardado em texto: só um código
--    (hash com um segredo interno) que serve para comparar, sem permitir ler o número.
--  * Clientes já cadastrados continuam entrando normalmente (sem CPF).
-- =====================================================================

-- ---------- 1) segredo interno (ninguém acessa pelo site) ----------
create table if not exists public.segredos (
  chave text primary key,
  valor text not null
);
alter table public.segredos enable row level security;

insert into public.segredos (chave, valor)
values ('cpf_pepper', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''))
on conflict (chave) do nothing;

revoke all on public.segredos from public, anon, authenticated;

-- ---------- 2) coluna do código do CPF ----------
alter table public.clientes add column if not exists cpf_codigo text;

create unique index if not exists clientes_cpf_codigo_key
  on public.clientes (cpf_codigo) where cpf_codigo is not null;

-- ---------- 3) funções internas ----------
create or replace function public._cpf_valido(p text) returns boolean
language plpgsql immutable as $$
declare s text := regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g');
        i int; soma int; d1 int; d2 int;
begin
  if length(s) <> 11 then return false; end if;
  if s ~ '^(\d)\1{10}$' then return false; end if;   -- 00000000000, 11111111111...
  soma := 0;
  for i in 1..9 loop
    soma := soma + (substr(s, i, 1)::int) * (11 - i);
  end loop;
  d1 := (soma * 10) % 11 % 10;
  if d1 <> substr(s, 10, 1)::int then return false; end if;
  soma := 0;
  for i in 1..10 loop
    soma := soma + (substr(s, i, 1)::int) * (12 - i);
  end loop;
  d2 := (soma * 10) % 11 % 10;
  return d2 = substr(s, 11, 1)::int;
end $$;

create or replace function public._cpf_codigo(p text) returns text
language plpgsql stable security definer set search_path = public as $$
declare v_pepper text;
begin
  select valor into v_pepper from segredos where chave = 'cpf_pepper';
  return _hash(v_pepper || regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g'));
end $$;

-- ---------- 4) cadastro do cliente com CPF ----------
drop function if exists public.cadastrar_cliente(text, text, text, text);

create or replace function public.cadastrar_cliente(p_nome text, p_whatsapp text, p_senha text, p_termo text, p_cpf text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_fone text := _fone(p_whatsapp); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_id uuid;
        v_cpf text := regexp_replace(coalesce(p_cpf, ''), '[^0-9]', '', 'g');
        v_codigo text;
begin
  if length(trim(coalesce(p_nome, ''))) < 5 or position(' ' in trim(p_nome)) = 0 then raise exception 'Informe nome e sobrenome.'; end if;
  if v_fone !~ '^[0-9]{10,11}$' then raise exception 'Informe o WhatsApp com DDD.'; end if;
  if coalesce(p_senha, '') !~ '^[0-9]{6}$' then raise exception 'A senha precisa ter 6 números.'; end if;
  if coalesce(p_termo, '') = '' then raise exception 'É preciso aceitar o termo de adesão.'; end if;
  if not _cpf_valido(v_cpf) then raise exception 'CPF inválido. Confira os 11 números.'; end if;
  if exists (select 1 from clientes where whatsapp = v_fone) then raise exception 'Este WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.'; end if;

  v_codigo := _cpf_codigo(v_cpf);
  if exists (select 1 from clientes where cpf_codigo = v_codigo) then
    raise exception 'Este CPF já tem um passaporte. Toque em "Já tenho" para entrar.';
  end if;

  insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, cpf_codigo)
  values (trim(p_nome), v_fone, v_sal, _hash(v_sal || p_senha), p_termo, now(), v_codigo)
  returning id into v_id;
  return jsonb_build_object('token', _nova_sessao(v_id));
exception when unique_violation then
  raise exception 'Este CPF ou WhatsApp já tem passaporte. Toque em "Já tenho" para entrar.';
end $$;

-- ---------- 5) permissões ----------
revoke execute on function
  public._cpf_valido(text), public._cpf_codigo(text),
  public.cadastrar_cliente(text, text, text, text, text)
from public, anon, authenticated;
grant execute on function
  public.cadastrar_cliente(text, text, text, text, text)
to anon, authenticated;


-- >>>>>>>>>> 18-liquida-ofertas.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Liquida São Borja (vitrine de ofertas)
-- Rode no SQL Editor DEPOIS do 17-sorteio-lojas.sql (uma única vez).
-- Não mexe no Natal: carimbos, cupons e prêmios continuam iguais.
--  * A vitrine começa FECHADA ao público. Só a administração vê (prévia).
--  * Só lojas liberadas pela administração cadastram ofertas (para testes).
--    Depois, um botão libera para todas as lojas ativas.
--  * Toda oferta passa pela aprovação da administração.
-- =====================================================================

-- ---------- 1) tabelas ----------
create table if not exists public.liquida (
  id int primary key default 1 check (id = 1),
  nome text not null default 'Liquida São Borja 2027',
  d1 date not null default '2027-01-25',
  d2 date not null default '2027-01-30',
  publica boolean not null default false,       -- vitrine aberta ao público
  todas_lojas boolean not null default false,   -- todas as lojas ativas podem cadastrar
  min_ofertas int not null default 5
);
insert into public.liquida (id) values (1) on conflict (id) do nothing;
alter table public.liquida enable row level security;

alter table public.lojas add column if not exists liquida_teste boolean not null default false;

create table if not exists public.ofertas (
  id bigint generated always as identity primary key,
  loja uuid not null references public.lojas(id) on delete cascade,
  produto text not null,
  segmento text not null,
  preco_antes numeric(10,2) not null,
  preco numeric(10,2) not null,
  pagamento text,
  quantidade int,
  destaque boolean not null default false,
  relampago_inicio timestamptz,
  relampago_fim timestamptz,
  fotos text[] not null default '{}',
  miniatura text,
  situacao text not null default 'pendente' check (situacao in ('pendente','aprovada','recusada','retirada')),
  motivo text,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index if not exists ofertas_loja_idx on public.ofertas (loja);
create index if not exists ofertas_sit_idx on public.ofertas (situacao);
alter table public.ofertas enable row level security;

create table if not exists public.oferta_avisos (
  id bigint generated always as identity primary key,
  oferta bigint not null references public.ofertas(id) on delete cascade,
  texto text not null,
  criado_em timestamptz not null default now(),
  resolvido_em timestamptz
);
alter table public.oferta_avisos enable row level security;

create table if not exists public.oferta_contagem (
  oferta bigint not null references public.ofertas(id) on delete cascade,
  tipo text not null check (tipo in ('ver','whatsapp','rota')),
  n int not null default 0,
  primary key (oferta, tipo)
);
alter table public.oferta_contagem enable row level security;

-- ---------- 2) internas ----------
create or replace function public._liq_segmentos() returns text[]
language sql immutable as $$
  select array['Moda e calçados','Casa e decoração','Papelaria','Brinquedos','Gastronomia','Beleza e serviços','Outros']
$$;

create or replace function public._sem_acento(p text) returns text
language sql immutable as $$
  select lower(translate(coalesce(p, ''), 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ', 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC'))
$$;

create or replace function public._liq_pode_loja(l public.lojas) returns boolean
language sql stable security definer set search_path = public as $$
  select l.situacao = 'ativa' and (l.liquida_teste or (select todas_lojas from liquida where id = 1))
$$;

create or replace function public._liq_json(o public.ofertas, l public.lojas, p_fotos boolean) returns jsonb
language sql stable as $$
  select jsonb_build_object(
    'id', o.id, 'produto', o.produto, 'segmento', o.segmento,
    'preco_antes', o.preco_antes, 'preco', o.preco,
    'desconto', round((1 - o.preco / nullif(o.preco_antes, 0)) * 100),
    'pagamento', o.pagamento, 'quantidade', o.quantidade, 'destaque', o.destaque,
    'relampago_inicio', o.relampago_inicio, 'relampago_fim', o.relampago_fim,
    'relampago_agora', o.relampago_inicio is not null and now() between o.relampago_inicio and o.relampago_fim,
    'miniatura', o.miniatura,
    'fotos', case when p_fotos then to_jsonb(o.fotos) else null end,
    'loja', jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo, 'endereco', l.endereco,
                               'horario', l.horario, 'contato', l.contato, 'lat', l.lat, 'lng', l.lng))
$$;

-- ---------- 3) lojista ----------
create or replace function public.loja_liquida(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); c liquida%rowtype;
begin
  select * into c from liquida where id = 1;
  if not _liq_pode_loja(l) then return jsonb_build_object('liberada', false); end if;
  return jsonb_build_object(
    'liberada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'publica', c.publica, 'min_ofertas', c.min_ofertas,
    'segmentos', to_jsonb(_liq_segmentos()),
    'ofertas', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo,
                   'ver', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'ver'), 0),
                   'whatsapp', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'whatsapp'), 0))
                 order by o.criado_em) from ofertas o where o.loja = l.id), '[]'::jsonb));
end $$;

create or replace function public.loja_oferta_salvar(
  p_token text, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric,
  p_pagamento text, p_quantidade int, p_destaque boolean, p_relampago_inicio timestamptz, p_relampago_fim timestamptz,
  p_fotos text[]) returns bigint
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_id bigint; v_f text; v_fotos text[] := coalesce(p_fotos, '{}');
begin
  if not _liq_pode_loja(l) then raise exception 'O cadastro de ofertas ainda não está liberado para a sua loja.'; end if;
  if length(trim(coalesce(p_produto, ''))) < 3 then raise exception 'Informe o produto ou serviço.'; end if;
  if length(p_produto) > 80 then raise exception 'Nome do produto muito longo (até 80 letras).'; end if;
  if not (p_segmento = any(_liq_segmentos())) then raise exception 'Escolha o segmento.'; end if;
  if p_preco_antes is null or p_preco is null or p_preco <= 0 then raise exception 'Informe o preço de dezembro e o preço na Liquida.'; end if;
  if p_preco >= p_preco_antes then raise exception 'O preço na Liquida precisa ser menor que o preço de dezembro.'; end if;
  if p_preco_antes > 50000 then raise exception 'Valor acima do permitido. Fale com a administração.'; end if;
  if p_quantidade is not null and (p_quantidade < 1 or p_quantidade > 100000) then raise exception 'Quantidade inválida.'; end if;
  if length(coalesce(p_pagamento, '')) > 80 then raise exception 'Condições de pagamento muito longas (até 80 letras).'; end if;
  if (p_relampago_inicio is null) <> (p_relampago_fim is null) then raise exception 'Informe início e fim da oferta-relâmpago.'; end if;
  if p_relampago_inicio is not null and (p_relampago_fim <= p_relampago_inicio or p_relampago_fim - p_relampago_inicio > interval '24 hours') then
    raise exception 'A oferta-relâmpago dura no máximo 24 horas, com fim depois do início.';
  end if;
  if array_length(v_fotos, 1) > 3 then raise exception 'No máximo 3 fotos.'; end if;
  foreach v_f in array v_fotos loop
    if v_f !~ '^data:image/jpeg;base64,[A-Za-z0-9+/=]+$' or length(v_f) > 400000 then raise exception 'Foto inválida ou grande demais.'; end if;
  end loop;
  if coalesce(p_destaque, false) and exists (select 1 from ofertas where loja = l.id and destaque and id is distinct from p_id and situacao <> 'recusada') then
    raise exception 'Sua loja já tem uma oferta de destaque. Tire o destaque da outra antes.';
  end if;

  if p_id is null then
    if (select count(*) from ofertas where loja = l.id) >= 30 then raise exception 'Limite de 30 ofertas por loja.'; end if;
    insert into ofertas (loja, produto, segmento, preco_antes, preco, pagamento, quantidade, destaque, relampago_inicio, relampago_fim, fotos, miniatura)
    values (l.id, trim(p_produto), p_segmento, p_preco_antes, p_preco, nullif(trim(coalesce(p_pagamento, '')), ''), p_quantidade,
            coalesce(p_destaque, false), p_relampago_inicio, p_relampago_fim, v_fotos, v_fotos[1])
    returning id into v_id;
  else
    update ofertas set produto = trim(p_produto), segmento = p_segmento, preco_antes = p_preco_antes, preco = p_preco,
      pagamento = nullif(trim(coalesce(p_pagamento, '')), ''), quantidade = p_quantidade, destaque = coalesce(p_destaque, false),
      relampago_inicio = p_relampago_inicio, relampago_fim = p_relampago_fim, fotos = v_fotos, miniatura = v_fotos[1],
      situacao = 'pendente', motivo = null, atualizado_em = now()
    where id = p_id and loja = l.id and situacao <> 'retirada'
    returning id into v_id;
    if v_id is null then raise exception 'Oferta não encontrada ou retirada pela administração.'; end if;
  end if;
  return v_id;
end $$;

create or replace function public.loja_oferta_del(p_token text, p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  delete from ofertas where id = p_id and loja = l.id;
end $$;

-- ---------- 4) vitrine pública ----------
create or replace function public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina int) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; v_previa boolean := coalesce(_papel() = 'adm', false); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), '');
begin
  select * into c from liquida where id = 1;
  if not c.publica and not v_previa then
    return jsonb_build_object('fechada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2);
  end if;
  return jsonb_build_object(
    'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'previa', not c.publica, 'segmentos', to_jsonb(_liq_segmentos()),
    'total_ofertas', (select count(*) from ofertas o join lojas l on l.id = o.loja where o.situacao = 'aprovada' and l.situacao = 'ativa'),
    'total_lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja where o.situacao = 'aprovada' and l.situacao = 'ativa'),
    'relampago', coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.relampago_fim)
        from ofertas o join lojas l on l.id = o.loja
        where o.situacao = 'aprovada' and l.situacao = 'ativa' and now() between o.relampago_inicio and o.relampago_fim), '[]'::jsonb),
    'pagina', v_pag,
    'ofertas', coalesce((select jsonb_agg(x.j order by x.k1, x.k2, x.id) from (
        select _liq_json(o, l, false) j, o.id,
          case p_ordem when 'preco' then o.preco else -(1 - o.preco / o.preco_antes) end k1,
          case when o.destaque then 0 else 1 end k2
        from ofertas o join lojas l on l.id = o.loja
        where o.situacao = 'aprovada' and l.situacao = 'ativa'
          and (p_segmento is null or p_segmento = '' or o.segmento = p_segmento)
          and (v_busca is null or _sem_acento(o.produto || ' ' || l.nome || ' ' || o.segmento) like '%' || _sem_acento(v_busca) || '%')
        order by k1, k2, o.id
        offset (v_pag - 1) * v_tam limit v_tam + 1) x), '[]'::jsonb));
end $$;

create or replace function public.liquida_oferta(p_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; o ofertas%rowtype; l lojas%rowtype;
begin
  select * into c from liquida where id = 1;
  if not c.publica and _papel() is distinct from 'adm' then raise exception 'A vitrine ainda não está aberta.'; end if;
  select * into o from ofertas where id = p_id and situacao = 'aprovada';
  if not found then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  select * into l from lojas where id = o.loja and situacao = 'ativa';
  if not found then raise exception 'Oferta não encontrada ou encerrada.'; end if;
  return _liq_json(o, l, true) || jsonb_build_object('outras',
    (select count(*) from ofertas where loja = l.id and situacao = 'aprovada' and id <> o.id));
end $$;

create or replace function public.liquida_evento(p_id bigint, p_tipo text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_tipo not in ('ver','whatsapp','rota') then return; end if;
  if _papel() is not null then return; end if;                       -- prévia da administração não conta
  if not (select publica from liquida where id = 1) then return; end if;
  if not exists (select 1 from ofertas where id = p_id and situacao = 'aprovada') then return; end if;
  insert into oferta_contagem (oferta, tipo, n) values (p_id, p_tipo, 1)
  on conflict (oferta, tipo) do update set n = oferta_contagem.n + 1;
end $$;

create or replace function public.liquida_avisar(p_id bigint, p_texto text) returns void
language plpgsql security definer set search_path = public as $$
declare v text := trim(coalesce(p_texto, ''));
begin
  if length(v) < 5 then raise exception 'Conte em poucas palavras o que está errado.'; end if;
  if length(v) > 300 then raise exception 'Use até 300 letras.'; end if;
  if not exists (select 1 from ofertas where id = p_id and situacao = 'aprovada') then raise exception 'Oferta não encontrada.'; end if;
  if (select count(*) from oferta_avisos where oferta = p_id and resolvido_em is null) >= 30 then return; end if;
  insert into oferta_avisos (oferta, texto) values (p_id, v);
end $$;

-- ---------- 5) administração ----------
create or replace function public.adm_liquida() returns jsonb
language plpgsql security definer set search_path = public as $$
declare c liquida%rowtype;
begin
  perform _so_adm();
  select * into c from liquida where id = 1;
  return jsonb_build_object(
    'ajustes', to_jsonb(c),
    'segmentos', to_jsonb(_liq_segmentos()),
    'totais', jsonb_build_object(
      'aprovadas', (select count(*) from ofertas where situacao = 'aprovada'),
      'pendentes', (select count(*) from ofertas where situacao = 'pendente'),
      'lojas', (select count(distinct loja) from ofertas where situacao = 'aprovada'),
      'ver', coalesce((select sum(n) from oferta_contagem where tipo = 'ver'), 0),
      'whatsapp', coalesce((select sum(n) from oferta_contagem where tipo = 'whatsapp'), 0),
      'rota', coalesce((select sum(n) from oferta_contagem where tipo = 'rota'), 0)),
    'pendentes', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao) order by o.atualizado_em)
        from ofertas o join lojas l on l.id = o.loja where o.situacao = 'pendente'), '[]'::jsonb),
    'avisos', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'texto', a.texto, 'em', a.criado_em, 'oferta', o.id,
                   'produto', o.produto, 'loja', l.nome, 'preco_antes', o.preco_antes, 'preco', o.preco, 'situacao', o.situacao) order by a.criado_em)
        from oferta_avisos a join ofertas o on o.id = a.oferta join lojas l on l.id = o.loja where a.resolvido_em is null), '[]'::jsonb),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'teste', l.liquida_teste,
                   'aprovadas', (select count(*) from ofertas o where o.loja = l.id and o.situacao = 'aprovada'),
                   'pendentes', (select count(*) from ofertas o where o.loja = l.id and o.situacao = 'pendente'),
                   'ver', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'ver'), 0),
                   'whatsapp', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'whatsapp'), 0),
                   'rota', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'rota'), 0))
                 order by l.nome) from lojas l where l.situacao = 'ativa'), '[]'::jsonb),
    'aprovadas', coalesce((select jsonb_agg(_liq_json(o, l, false) || jsonb_build_object('situacao', o.situacao,
                   'ver', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'ver'), 0),
                   'whatsapp', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'whatsapp'), 0)) order by l.nome, o.id)
        from ofertas o join lojas l on l.id = o.loja where o.situacao = 'aprovada'), '[]'::jsonb));
end $$;

create or replace function public.adm_liquida_salvar(p_nome text, p_d1 date, p_d2 date, p_publica boolean, p_todas boolean, p_min int) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if length(trim(coalesce(p_nome, ''))) < 3 then raise exception 'Informe o nome da campanha.'; end if;
  if p_d1 is null or p_d2 is null or p_d2 < p_d1 then raise exception 'Confira as datas.'; end if;
  if p_min is null or p_min < 0 or p_min > 30 then raise exception 'Mínimo de ofertas entre 0 e 30.'; end if;
  update liquida set nome = trim(p_nome), d1 = p_d1, d2 = p_d2, publica = coalesce(p_publica, false),
    todas_lojas = coalesce(p_todas, false), min_ofertas = p_min where id = 1;
end $$;

create or replace function public.adm_loja_liquida(p_loja uuid, p_on boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update lojas set liquida_teste = coalesce(p_on, false) where id = p_loja;
end $$;

create or replace function public.adm_oferta_situacao(p_id bigint, p_situacao text, p_motivo text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if p_situacao not in ('aprovada','recusada','retirada','pendente') then raise exception 'Situação inválida.'; end if;
  if p_situacao in ('recusada','retirada') and length(trim(coalesce(p_motivo, ''))) < 3 then raise exception 'Informe o motivo para a loja.'; end if;
  update ofertas set situacao = p_situacao, motivo = case when p_situacao in ('recusada','retirada') then trim(p_motivo) else null end,
    atualizado_em = now() where id = p_id;
  if not found then raise exception 'Oferta não encontrada.'; end if;
  if p_situacao <> 'aprovada' then update oferta_avisos set resolvido_em = now() where oferta = p_id and resolvido_em is null; end if;
end $$;

create or replace function public.adm_aviso_resolver(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update oferta_avisos set resolvido_em = now() where id = p_id;
end $$;

-- Apaga TODAS as ofertas, avisos e contagens (para recomeçar depois dos testes).
create or replace function public.adm_liquida_zerar() returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  delete from ofertas;
end $$;

-- ---------- 6) permissões ----------
revoke execute on function
  public._liq_segmentos(), public._sem_acento(text), public._liq_pode_loja(public.lojas), public._liq_json(public.ofertas, public.lojas, boolean),
  public.loja_liquida(text),
  public.loja_oferta_salvar(text, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[]),
  public.loja_oferta_del(text, bigint),
  public.liquida_vitrine(text, text, text, int), public.liquida_oferta(bigint), public.liquida_evento(bigint, text), public.liquida_avisar(bigint, text),
  public.adm_liquida(), public.adm_liquida_salvar(text, date, date, boolean, boolean, int), public.adm_loja_liquida(uuid, boolean),
  public.adm_oferta_situacao(bigint, text, text), public.adm_aviso_resolver(bigint), public.adm_liquida_zerar()
from public, anon, authenticated;
grant execute on function
  public.loja_liquida(text),
  public.loja_oferta_salvar(text, bigint, text, text, numeric, numeric, text, int, boolean, timestamptz, timestamptz, text[]),
  public.loja_oferta_del(text, bigint),
  public.liquida_vitrine(text, text, text, int), public.liquida_oferta(bigint), public.liquida_evento(bigint, text), public.liquida_avisar(bigint, text)
to anon, authenticated;
grant execute on function
  public.adm_liquida(), public.adm_liquida_salvar(text, date, date, boolean, boolean, int), public.adm_loja_liquida(uuid, boolean),
  public.adm_oferta_situacao(bigint, text, text), public.adm_aviso_resolver(bigint), public.adm_liquida_zerar()
to authenticated;

