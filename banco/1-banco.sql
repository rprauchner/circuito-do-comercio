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
