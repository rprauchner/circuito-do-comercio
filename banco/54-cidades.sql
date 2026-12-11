-- =====================================================================
-- 54 - VÁRIAS CIDADES NO MESMO BANCO (base + funções)
-- O que faz: cria o cadastro de cidades (São Borja ativa, Itaqui preparada e
--   desligada), liga lojas, edições, equipe e recados a uma cidade e faz as
--   funções respeitarem a cidade. Para São Borja nada muda.
-- Seguro: confere antes se as funções instaladas são as esperadas. Se alguma
--   estiver diferente, para com um aviso e NÃO altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

-- ---------- CONFERÊNCIA: só segue se as funções instaladas forem as versões esperadas ----------
do $conf$
declare r record; v text; ruins text := '';
begin
  for r in select * from (values
    ('_loj','p_token text','231863a896076d2a4b12ea19203f8ad8','f2cace902317d92d3f585074dc4c39e4',false),
    ('_so_adm','','1669c1b877c2568ea23688ef6d2cd512','89930a0faa497e8f1490b661b28180a1',false),
    ('_papel','','dd7bb051087f8d8f3efc786d0fdca428','53978c7d6bc78e1cb7f2f2598a7e452d',false),
    ('adm_modo','p_modo text','e4d98b951979ede3c6f97df2f2451498','b3add8855345b8f12d6425517cbd6b39',false),
    ('adm_equipe_del','p_usuario uuid','e11c4f5e737c1ac25bb9c7ba48cb32c6','697995971b82a90eec0ccf0fa742e570',false),
    ('adm_zerar_edicao','','4888a762959c41b85270eeee3f494817','189a9114006e35b851b2b6579c62b786',false),
    ('adm_nova_edicao','p_nome text, p_d1 date, p_d2 date','b576f95dd16bdafefbb535179f143d18','3000810a9571f0fa4bd7ec61bb96c9b5',false),
    ('adm_equipe_add','p_email text, p_entidade text','366ecde32283ff10a4a86a03c9697252','9b8823a32aaa53ae0ac3d08afb8bf14f',false),
    ('passaporte','p_token text','fdbcddcf223b8d4a4f9b83083f8db928','56f560f3761bcdbad8a77ea965214a78',false),
    ('pedir_carimbo','p_token text, p_codigo text','03697eaec3fea014155ae84c43ba7ef8','d1dea57a72884d09ce99d4ec5b4f0d3f',false),
    ('adm_loja_senha','p_id uuid, p_senha text','0454633373ac6c9f048f0454509c48e6','280190372591174a9d1226c725b9cc84',false),
    ('adm_vale_add','p_loja uuid, p_valor numeric, p_qtd integer','95efa9373a20600b1e4ad1f119059968','ca128f674cd30e390c35835af672d5d1',false),
    ('confirmar_leitura','p_token text, p_id bigint, p_tipo text','89f0a1b561603f0e917fe34e52f40586','b48e86c660dad132b5787ba3e11d597a',false),
    ('painel_loja','p_token text','3ebed5fcf4c0c808bb9fbfdc8889c964','aba31d3cab2d648cd9607749df083dab',false),
    ('adm_sorteio_add','p_qtd integer','320115e1d0a603fe3e3de049b4bc30d5','1ffe517d9ae5598f670d699a07d561da',false),
    ('adm_sorteio_redistribuir','','bcd4f81c99edf8ba175bf3f42063715a','9984779cfa1f7d1bf65e9ebd40e4ecf3',false),
    ('adm_carimbos','p_loja uuid, p_tipo text, p_de date, p_ate date, p_busca text','4ba57361aa7a03cfd70fa9d7feb9af1c','500257f7eff51cd8d497a02e9597a7cc',false),
    ('lojas_publicas','','6b8fae3fa897afc98cd2b367db08efae','68949e9d8d51b43fa883035a43595836',false),
    ('sortear','p_sorteio bigint','3b5335c44150ca3f7a7e97337044b800','64f39f187ea86aadd845e9b8d9d81115',false),
    ('adm_premio_aceitar','p_id bigint','d62b78b316dbefa47e007a9872000122','a89582f5d02c276e81a7617d3c07a933',false),
    ('adm_recado_enviar','p_titulo text, p_texto text, p_loja uuid, p_importante boolean','057ec9be5344de3609da00d3de615f6e','cad91fe471c25848e62758fe3b054ceb',false),
    ('adm_sorteio_salvar','p_id bigint, p_vales bigint[]','ca541ed17ed94ec195d928019907677a','9ccae0846fffb63cd01dabb696387e84',false),
    ('loja_premio_add','p_token text, p_tipo text, p_valor numeric, p_descricao text, p_qtd integer','de997401158cc6ca8d29719310f52349','022d2eee9d07dcd64b3b9c47cc6b1da3',false),
    ('adm_crm','p_busca text, p_segmento text, p_loja uuid, p_min integer','f9ee2292021863c8fb8e5b0caab586d9','34e484d690c8ea4c2d0170de4c2f377b',false),
    ('_adm_alertas_base','','fd4b595ca57fb91dcfd9c96a15aa7eac','a5a6a47eda48632bf08d3f41ee0a2275',false),
    ('adm_experiencias','','ec1282c879c7e8e3c730f67797a29efe','f48531bb7f658ad0fd84c6f263468afd',false),
    ('adm_liquida','','1007054eab1aa3895e00feabfd759cdc','50e22b690bd703e42be625d1567eca99',false),
    ('adm_teste_lista','','09056f62b11191542a42e965e45c530e','4d972b7d7447aa24a522b2133ee83a19',false),
    ('adm_teste_criar','p_lojas integer, p_clientes integer','f4d9d78a51044e94dcd80060212dfe79','7b9d982a271dea229336a67019c24dc8',false),
    ('adm_responder','p_loja uuid, p_texto text','180cdbf670186dc451996c4756dbbfea','4b9c8a939ba40cc022baec4afd701d93',false),
    ('anonimizar_vencidos','p_dias integer','bc910857ca1599e54b81d9ad8cb0317e','d18722153db7b79a0a17dc90b5c85805',false),
    ('adm_oferta_salvar','p_loja uuid, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric, p_pagamento text, p_quantidade integer, p_destaque boolean, p_relampago_inicio timestamp with time zone, p_relampago_fim timestamp with time zone, p_fotos text[], p_tipo text, p_valida_ate date, p_pix_desconto integer','8c767fcbec0bf39da5360cfa440a58fa','99bc9f0ee920958f41b2e20d3191b659',false),
    ('adm_loja_ofertas','p_loja uuid','701896ad31fc3281c4fd694817d00aa4','6e140ab6bd1e07acd386598ee7447182',false),
    ('painel_entidade','','2c5bd410d7a8a723b04b5f3fb7d016f9','28aeac57f3424030ca4614256fdf61d4',false),
    ('adm_apagar_demo','p_tudo boolean','7ec41b557e3910ba86f08f61e6a7c49d','15081e97ab7d45450912c5a9f55824e2',false),
    ('premios_resumo','','26c4706a2999625a8f38472736ebff2e','5ecdf03d8bff42d1e7b1e4fd887809cf',false),
    ('adm_recados','','902d2ab84c53a3bbfdbb450d6907f674','74c4d205b8cebea32d1befccf0b3e049',false),
    ('loja_recados','p_token text','f3f31e92850e853b8d5861b448368ec0','33f46ea1ad5de600a160c404140f084d',false),
    ('adm_datas','p_d1 date, p_d2 date, p_abre time without time zone, p_fecha time without time zone','31fcfa8298bae5265c01d2fe5de6cbed','ab99337518a92b179ace2161f5d7d2ac',false),
    ('cliente_dados','p_token text','b94ff5dd79e8a040f8d1af9a0ffdce14','893ae2df334ec044a388b1c0095111c0',false),
    ('painel_adm','','7663a6e7ca2e89c6a74142d1a11a18a6','6ec859a48d590d1508772a5d48f14242',false),
    ('loja_premio_editar','p_token text, p_id bigint, p_valor numeric, p_descricao text','082201bfcb6493de5aa37063c2bb3c98','06d552ecadcf9387953817f526431429',false),
    ('adm_reservas','','12348208fe83e20d9a208060521bccf6','5e3700511d90af56df9d35ab99dac085',false),
    ('adm_dados_pedidos','','5fa2773641e5af41c673bd6d7fbb4474','50a6b1a63c05f134fb800eb37029209e',false),
    ('adm_dados_pedido','p_loja uuid, p_aceitar boolean','d6e58d5469d71cfc888ad49153d15bb2','4441644277c09bdeeba957318601839f',false),
    ('adm_loja_senha_provisoria','p_loja uuid','83698e1f579065dea1398eb8a33fba82','a310c52b09125cf20c1302c42ae26321',false),
    ('adm_alertas','','e0d2bf53df7fa21ef8fcf2c169cec3bf','da57b5ef99cfab28d244b307862d96dc',false),
    ('adm_resultados','','7056957746043f588bcf7aa127c9fd43','4c073d29b8ca0441d9a338ebabc230a8',false),
    ('adm_senha_pedidos','','f57b7a69c8bcdebe0f2fe457376a7eef','718d052f0e7429e6b35cdbabbc9f5bfb',false),
    ('adm_entidade_senha','p_usuario uuid, p_senha text','243cfbb0d9e002085aff3f1d7e20ac06','2334c3142c29cb0d5ce5efbe2309c4b6',false),
    ('adm_contatos_autorizados','','6c57da72a942d8e98ff09f7a3e1aaf21','a92d8cefc02857824b73bd406025a92f',true),
    ('adm_vendas','','c3073d50501d414df0367ff6ed3b71c0','fb6d83aeb8d89cbf94b522d274a18560',false),
    ('adm_reservas_arquivo','','205b358d179e7876e66916d0295379db','3b084bbc8d35e97b7e0c143360de7920',false),
    ('loja_boletim','p_token text','0117b66f920d61dce46543581eee2082','558af62ed7baf1960bc96b11c13588fd',true)
  ) t(nome, args, antes, depois, pode_faltar) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then
      if not r.pode_faltar then ruins := ruins || ' ' || r.nome || '(não existe)'; end if;
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome;
    end if;
  end loop;
  if ruins <> '' then
    raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins;
  end if;
end $conf$;


-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Várias cidades · ETAPA 1 de 4: a base
--
-- Faz o banco conhecer "cidade", SEM mudar nada do que funciona hoje:
--   * cria a tabela de cidades (São Borja ativa; Itaqui cadastrada e
--     ainda desligada);
--   * marca cada loja, cada edição e cada pessoa da equipe com a sua
--     cidade. Tudo o que já existe fica em São Borja;
--   * cria o papel "organizador" (quem organiza UMA cidade), ao lado
--     de "adm" (a plataforma, todas as cidades) e "entidade".
--
-- Nenhuma função existente é alterada nesta etapa: o site continua
-- exatamente como está. Pode rodar mais de uma vez.
-- =====================================================================

create table if not exists public.cidades (
  id         text primary key check (id ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and length(id) between 2 and 40),
  nome       text not null,
  uf         text not null default 'RS' check (uf ~ '^[A-Z]{2}$'),
  entidades  text,                               -- quem apoia ou organiza, para os textos da cidade
  organizador_ve_contatos boolean not null default false,  -- o organizador da cidade vê nome e WhatsApp dos participantes dela?
  ativa      boolean not null default false,     -- desligada: a cidade ainda não aparece para o público
  criado_em  timestamptz not null default now()
);
alter table public.cidades enable row level security;   -- como as outras tabelas: só as funções leem

insert into public.cidades (id, nome, uf, entidades, organizador_ve_contatos, ativa)
values ('sao-borja', 'São Borja', 'RS', 'ACISB e Sindilojas', true, true)
on conflict (id) do nothing;
insert into public.cidades (id, nome, uf, entidades, organizador_ve_contatos, ativa)
values ('itaqui', 'Itaqui', 'RS', null, true, false)
on conflict (id) do nothing;

-- cada loja e cada edição pertencem a uma cidade; o que já existe é de São Borja
alter table public.lojas   add column if not exists cidade text not null default 'sao-borja' references public.cidades(id);
alter table public.edicoes add column if not exists cidade text not null default 'sao-borja' references public.cidades(id);
create index if not exists lojas_cidade_idx   on public.lojas(cidade);
create index if not exists edicoes_cidade_idx on public.edicoes(cidade);

-- equipe: cidade vazia = plataforma (vê todas); preenchida = só aquela cidade
alter table public.equipe add column if not exists cidade text references public.cidades(id);
alter table public.equipe drop constraint if exists equipe_papel_check;
alter table public.equipe add constraint equipe_papel_check check (papel in ('adm', 'organizador', 'entidade'));
alter table public.equipe drop constraint if exists equipe_cidade_do_papel;
alter table public.equipe add constraint equipe_cidade_do_papel
  check (papel <> 'organizador' or cidade is not null);    -- organizador sempre tem cidade
update public.equipe set cidade = 'sao-borja' where papel = 'entidade' and cidade is null;   -- as entidades de hoje são de São Borja

-- Qual cidade este pedido está vendo? O site manda o cabeçalho x-cidade (a pasta do endereço: /itaqui).
-- Sem cabeçalho, ou com cidade desconhecida, vale São Borja: é o que mantém o site atual funcionando igual.
create or replace function public._cidade() returns text
language plpgsql stable security definer set search_path = public as $$
declare h text;
begin
  begin
    h := lower(nullif(current_setting('request.headers', true), '')::json ->> 'x-cidade');
  exception when others then h := null;
  end;
  if h is not null and exists (select 1 from cidades where id = h) then return h; end if;
  return 'sao-borja';
end $$;
revoke execute on function public._cidade() from public, anon, authenticated;

select 'Etapa 1 instalada: ' || (select count(*) from public.cidades) || ' cidades, ' ||
       (select count(*) from public.lojas where cidade = 'sao-borja') || ' lojas em São Borja.' as resultado;


-- ---------- ETAPA 2, parte A: estrutura e funções centrais ----------

-- participação do cliente em cada cidade (o cadastro é um só; cada cidade vê só quem entrou nela)
create table if not exists public.cliente_cidades (
  cliente uuid not null references public.clientes(id) on delete cascade,
  cidade  text not null references public.cidades(id),
  desde   timestamptz not null default now(),
  primary key (cliente, cidade)
);
alter table public.cliente_cidades enable row level security;
create index if not exists cliente_cidades_cidade_idx on public.cliente_cidades(cidade);
insert into public.cliente_cidades (cliente, cidade, desde)
select id, 'sao-borja', criado_em from public.clientes on conflict do nothing;   -- quem já existe é de São Borja

-- recados da administração para as lojas: cada recado é de uma cidade
alter table public.recados add column if not exists cidade text not null default 'sao-borja' references public.cidades(id);

-- Qual cidade vale neste pedido, por ordem:
--   1) a que o próprio banco fixou (a cidade da loja que entrou, ou a do organizador);
--   2) a que o site pediu no cabeçalho x-cidade (a pasta do endereço);
--   3) São Borja.
create or replace function public._cidade() returns text
language plpgsql stable security definer set search_path = public as $$
declare h text;
begin
  h := nullif(current_setting('circuito.cidade', true), '');
  if h is not null then return h; end if;
  begin
    h := lower(nullif(current_setting('request.headers', true), '')::json ->> 'x-cidade');
  exception when others then h := null;
  end;
  if h is not null and exists (select 1 from cidades where id = h) then return h; end if;
  return 'sao-borja';
end $$;
revoke execute on function public._cidade() from public, anon, authenticated;

-- loja e edição novas nascem na cidade do pedido
alter table public.lojas   alter column cidade set default public._cidade();
alter table public.edicoes alter column cidade set default public._cidade();
alter table public.recados alter column cidade set default public._cidade();

-- uma edição atual POR CIDADE (antes: uma só no sistema)
drop index if exists public.edicoes_uma_atual;
create unique index if not exists edicoes_uma_atual_por_cidade on public.edicoes(cidade) where atual;

-- a loja que entra fixa a cidade dela: nada do que ela faz enxerga outra cidade
create or replace function public._loj(p_token text) returns lojas
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype;
begin
  select k.* into l from sessoes_loja s join lojas k on k.id = s.loja where s.token_hash = _hash(coalesce(p_token, ''));
  if not found then raise exception 'Sessão expirada. Entre de novo com CNPJ e senha.'; end if;
  perform set_config('circuito.cidade', l.cidade, true);
  return l;
end $$;

-- papel de quem entrou; quem pertence a uma cidade (organizador, entidade) fica preso a ela
create or replace function public._papel() returns text
language plpgsql security definer set search_path = public as $$
declare q equipe%rowtype;
begin
  select * into q from equipe where usuario = auth.uid();
  if not found then return null; end if;
  if q.cidade is not null then perform set_config('circuito.cidade', q.cidade, true); end if;
  return q.papel;
end $$;

-- administração: "adm" é a plataforma (vê a cidade que escolher); "organizador" só vê a cidade dele
create or replace function public._so_adm() returns void
language plpgsql security definer set search_path = public as $$
begin
  if _papel() not in ('adm', 'organizador') or _papel() is null then raise exception 'Acesso restrito à administração.'; end if;
end $$;

-- o que é só da plataforma (equipe, edições, dados de teste)
create or replace function public._so_plataforma() returns void
language plpgsql security definer set search_path = public as $$
begin
  if _papel() is distinct from 'adm' then raise exception 'Acesso restrito à administração da plataforma.'; end if;
end $$;
revoke execute on function public._so_plataforma() from public, anon, authenticated;


-- ---------- ETAPA 2, parte B: funções reescritas para respeitar a cidade ----------

CREATE OR REPLACE FUNCTION public.adm_modo(p_modo text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  if p_modo not in ('fechado', 'auto', 'aberto') then raise exception 'Modo inválido.'; end if;
  update edicoes set modo = p_modo where atual and cidade = _cidade();
end $function$;

CREATE OR REPLACE FUNCTION public.adm_equipe_del(p_usuario uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_plataforma();
  if p_usuario = auth.uid() then raise exception 'Você não pode remover o seu próprio acesso.'; end if;
  delete from equipe where usuario = p_usuario;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_zerar_edicao()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v bigint;
begin
  perform _so_plataforma();
  select id into v from edicoes where atual and cidade = _cidade();
  update sorteios set cupom = null, sorteado_em = null where edicao = v;
  update premios set cupom = null, sorteado_em = null, entregue_em = null where edicao = v;
  delete from cupons where edicao = v;
  delete from carimbos where edicao = v;
  delete from leituras where edicao = v;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_nova_edicao(p_nome text, p_d1 date, p_d2 date)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_plataforma();
  if length(trim(coalesce(p_nome, ''))) < 3 then raise exception 'Informe o nome da nova edição.'; end if;
  if p_d1 is null or p_d2 is null or p_d1 > p_d2 then raise exception 'Confira as datas: o primeiro dia vem antes do último.'; end if;
  delete from leituras where edicao in (select id from edicoes where atual and cidade = _cidade());
  update edicoes set atual = false, encerrada_em = now() where atual and cidade = _cidade();
  insert into edicoes (nome, d1, d2, modo, atual) values (trim(p_nome), p_d1, p_d2, 'fechado', true);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_equipe_add(p_email text, p_entidade text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v uuid;
begin
  perform _so_plataforma();
  select id into v from auth.users where lower(email) = lower(trim(coalesce(p_email, '')));
  if v is null then raise exception 'Usuário não encontrado. Crie-o antes no Supabase, em Authentication > Users.'; end if;
  if length(trim(coalesce(p_entidade, ''))) < 2 then raise exception 'Informe o nome da entidade.'; end if;
  if exists (select 1 from equipe where usuario = v and papel = 'adm') then raise exception 'Este usuário já é administrador.'; end if;
  insert into equipe (usuario, papel, entidade, cidade) values (v, 'entidade', trim(p_entidade), _cidade())
  on conflict (usuario) do update set entidade = excluded.entidade, cidade = excluded.cidade;
end $function$;

CREATE OR REPLACE FUNCTION public.passaporte(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual and cidade = _cidade();
  insert into cliente_cidades (cliente, cidade) values (c.id, _cidade()) on conflict do nothing;
  delete from leituras where cliente = c.id and criado_em < now() - interval '10 minutes';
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
end $function$;

CREATE OR REPLACE FUNCTION public.pedir_carimbo(p_token text, p_codigo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype; l lojas%rowtype; n int; v_ult timestamptz; v_falta int;
begin
  if c.teste then raise exception 'Este passaporte é de teste: ele não carimba no Circuito.'; end if;
  perform set_config('circuito.cidade', coalesce((select cidade from lojas where codigo = upper(trim(coalesce(p_codigo, '')))), _cidade()), true);
  select * into e from edicoes where atual and cidade = _cidade();
  if not _aberta(e) then raise exception 'Os carimbos só são liberados nos dias do Circuito.'; end if;
  select * into l from lojas where codigo = upper(trim(coalesce(p_codigo, '')));
  if not found then raise exception 'QR Code ou código de loja não reconhecido.'; end if;
  if l.teste then raise exception 'Esta é uma loja de teste: ela não carimba o passaporte.'; end if;
  if l.situacao <> 'ativa' then raise exception 'Esta loja não está participando desta edição.'; end if;
  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id;
  if n >= 2 then raise exception 'Você já tem os dois carimbos desta loja.'; end if;

  perform pg_advisory_xact_lock(hashtext('pedir:' || c.id::text));      -- dois pedidos ao mesmo tempo entram em fila
  -- pedir de novo na MESMA loja (o cliente releu o QR) não conta para o freio
  select max(criado_em) into v_ult from leitura_log where cliente = c.id and edicao = e.id and loja <> l.id;
  if v_ult is not null and v_ult > now() - interval '60 seconds'
     and not exists (select 1 from leitura_log where cliente = c.id and edicao = e.id and loja = l.id and criado_em > now() - interval '5 minutes') then
    v_falta := greatest(1, ceil(extract(epoch from (v_ult + interval '60 seconds' - now())))::int);
    raise exception 'Aguarde % segundos para pedir carimbo em outra loja.', v_falta;
  end if;
  if (select count(distinct loja) from leitura_log where cliente = c.id and edicao = e.id and criado_em > now() - interval '1 hour' and loja <> l.id) >= 20 then
    raise exception 'Muitos pedidos de carimbo em pouco tempo. Tente de novo mais tarde.';
  end if;

  insert into leitura_log (edicao, cliente, loja) values (e.id, c.id, l.id);
  insert into leituras (edicao, cliente, loja) values (e.id, c.id, l.id)
  on conflict (edicao, cliente, loja) do update set criado_em = now();
  return jsonb_build_object('loja', l.nome);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_loja_senha(p_id uuid, p_senha text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_sal text := replace(gen_random_uuid()::text, '-', '');
begin
  perform _so_adm();
  if length(coalesce(p_senha, '')) < 6 then raise exception 'A senha precisa ter pelo menos 6 caracteres.'; end if;
  if not exists (select 1 from lojas where cidade = _cidade() and id = p_id and coalesce(cnpj, '') <> '') then raise exception 'Esta loja não tem CNPJ cadastrado.'; end if;
  update lojas set sal = v_sal, senha_hash = _hash(v_sal || p_senha), tentativas = 0, bloqueado_ate = null where id = p_id;
  delete from sessoes_loja where loja = p_id;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_vale_add(p_loja uuid, p_valor numeric, p_qtd integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint; v_nome text;
begin
  perform _so_adm();
  if not exists (select 1 from lojas where cidade = _cidade() and id = p_loja) then raise exception 'Loja não encontrada.'; end if;
  if p_valor is null or p_valor <= 0 or p_valor > 99999 then raise exception 'Informe o valor do vale-compras.'; end if;
  if p_qtd is null or p_qtd < 1 or p_qtd > 50 then raise exception 'A quantidade deve ficar entre 1 e 50.'; end if;
  select id into v_ed from edicoes where atual and cidade = _cidade();
  v_nome := 'Vale-compras de R$ ' || replace(to_char(round(p_valor, 2), 'FM999999990.00'), '.', ',');
  insert into premios (edicao, nome, loja, valor) select v_ed, v_nome, p_loja, round(p_valor, 2) from generate_series(1, p_qtd);
end $function$;

CREATE OR REPLACE FUNCTION public.confirmar_leitura(p_token text, p_id bigint, p_tipo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype; r leituras%rowtype; v_vis boolean; v_com boolean; v_n int := 0;
begin
  if l.situacao <> 'ativa' then raise exception 'Sua loja não está ativa nesta edição.'; end if;
  select * into e from edicoes where atual and cidade = _cidade();
  if not _aberta_confirma(e) then raise exception 'Carimbos bloqueados. A administração libera nos dias e horários do Circuito.'; end if;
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

CREATE OR REPLACE FUNCTION public.adm_sorteio_add(p_qtd integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint; v_livres int;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual and cidade = _cidade();
  if p_qtd is null or p_qtd < 1 or p_qtd > 200 then raise exception 'Informe quantos vale-compras tem o prêmio.'; end if;
  select count(*) into v_livres from premios where edicao = v_ed and sorteio is null;
  if v_livres < p_qtd then raise exception 'Só há % vale-compras fora dos prêmios. Cadastre mais vales nas lojas ou diminua a quantidade.', v_livres; end if;
  insert into sorteios (edicao, ordem, qtd) values (v_ed, (select coalesce(max(ordem), 0) + 1 from sorteios where edicao = v_ed), p_qtd);
  perform _distribuir(v_ed);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_sorteio_redistribuir()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual and cidade = _cidade();
  update premios set sorteio = null where edicao = v_ed and sorteio in (select id from sorteios where edicao = v_ed and cupom is null);
  perform _distribuir(v_ed);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_carimbos(p_loja uuid, p_tipo text, p_de date, p_ate date, p_busca text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual and cidade = _cidade();
  return coalesce((select jsonb_agg(x.j) from (
    select jsonb_build_object('em', k.criado_em, 'cliente', c.nome, 'whatsapp', c.whatsapp, 'loja', l.nome, 'tipo', k.tipo) j
    from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja and l.cidade = _cidade()
    where k.edicao = v_ed and not c.teste and not l.teste
      and (p_loja is null or k.loja = p_loja)
      and (coalesce(p_tipo, '') = '' or k.tipo = p_tipo)
      and (p_de is null or (k.criado_em at time zone 'America/Sao_Paulo')::date >= p_de)
      and (p_ate is null or (k.criado_em at time zone 'America/Sao_Paulo')::date <= p_ate)
      and (coalesce(p_busca, '') = '' or c.nome ilike '%' || p_busca || '%')
    order by k.criado_em desc, k.id desc
    limit 5000) x), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.lojas_publicas()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
           'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato,
           'experiencia', case when l.experiencia_ok then l.experiencia end, 'experiencia_es', case when l.experiencia_ok then l.experiencia_es end,
           'lat', l.lat, 'lng', l.lng) order by l.nome), '[]'::jsonb)
  from lojas l where l.cidade = _cidade() and l.situacao = 'ativa' and not l.teste
$function$;

CREATE OR REPLACE FUNCTION public.sortear(p_sorteio bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare e edicoes%rowtype; s sorteios%rowtype; v_c bigint; v_lista jsonb; v_txt text; v_n int;
        v_tot int; v_ja int; v_teste int; v_dig text; v_ant text; v_num int; v_nome text; v_em timestamptz := clock_timestamp();
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual and cidade = _cidade();
  perform pg_advisory_xact_lock(e.id);
  select * into s from sorteios where id = p_sorteio and edicao = e.id;
  if not found then raise exception 'Prêmio não encontrado.'; end if;
  if s.cupom is not null then raise exception 'Este prêmio já foi sorteado.'; end if;
  if not exists (select 1 from premios where sorteio = s.id) then raise exception 'Este prêmio ainda não tem vale-compras.'; end if;

  -- lista de quem concorre e escolha do ganhador na MESMA consulta (mesma fotografia dos dados)
  with concorre as materialized (
    select q.id, q.numero, c.nome
    from cupons q join clientes c on c.id = q.cliente
    where q.edicao = e.id
      and not c.teste
      and q.cliente not in (select q2.cliente from sorteios s2 join cupons q2 on q2.id = s2.cupom where s2.edicao = e.id)
  ), escolhido as (
    select id from concorre order by gen_random_uuid() limit 1
  )
  select coalesce(jsonb_agg(jsonb_build_object('numero', k.numero, 'nome', k.nome) order by k.numero), '[]'::jsonb),
         string_agg(k.numero || ';' || k.nome, E'\n' order by k.numero), count(*), (select id from escolhido)
    into v_lista, v_txt, v_n, v_c
  from concorre k;
  if v_c is null then raise exception 'Não há cupons disponíveis para sortear.'; end if;

  select q.numero, c.nome into v_num, v_nome from cupons q join clientes c on c.id = q.cliente where q.id = v_c;
  select count(*) into v_tot from cupons where edicao = e.id;
  select count(*) into v_teste from cupons q join clientes c on c.id = q.cliente where q.edicao = e.id and c.teste;
  v_ja := v_tot - v_teste - v_n;
  v_dig := encode(sha256(convert_to(v_txt, 'UTF8')), 'hex');
  select digital_ata into v_ant from sorteio_atas order by id desc limit 1;

  update sorteios set cupom = v_c, sorteado_em = v_em where id = s.id;
  insert into sorteio_atas (edicao, edicao_nome, sorteio, ordem, em, por, por_email, por_papel, cupons_total, fora_ja_ganhou, fora_teste, participantes,
                            lista, digital_lista, cupom_numero, ganhador, premios, digital_anterior, digital_ata)
  values (e.id, e.nome, s.id, s.ordem, v_em, auth.uid(), (select email from auth.users where id = auth.uid()), _papel(), v_tot, v_ja, v_teste, v_n,
          v_lista, v_dig, v_num, v_nome,
          (select coalesce(jsonb_agg(jsonb_build_object('nome', p.nome, 'valor', p.valor, 'loja', coalesce(l.nome, p.oferecido_por)) order by p.valor desc nulls last, p.id), '[]'::jsonb)
             from premios p left join lojas l on l.id = p.loja where p.sorteio = s.id),
          v_ant,
          encode(sha256(convert_to(coalesce(v_ant, '') || '|' || e.id || '|' || s.ordem || '|' || to_char(v_em at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' || v_dig || '|' || v_num, 'UTF8')), 'hex'));
  return jsonb_build_object('numero', v_num, 'nome', v_nome, 'ordem', s.ordem);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_premio_aceitar(p_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  update premios set situacao = 'aceito'
  where situacao = 'pendente' and edicao = (select id from edicoes where atual and cidade = _cidade()) and (p_id is null or id = p_id);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_recado_enviar(p_titulo text, p_texto text, p_loja uuid DEFAULT NULL::uuid, p_importante boolean DEFAULT false)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_id bigint; v_t text := trim(coalesce(p_titulo, '')); v_x text := trim(coalesce(p_texto, ''));
begin
  perform _so_adm();
  if length(v_t) < 3 or length(v_t) > 80 then raise exception 'O título precisa ter de 3 a 80 letras.'; end if;
  if length(v_x) < 3 or length(v_x) > 1000 then raise exception 'O recado precisa ter de 3 a 1000 letras.'; end if;
  if p_loja is not null and not exists (select 1 from lojas where cidade = _cidade() and id = p_loja) then raise exception 'Loja não encontrada.'; end if;
  insert into recados (autor, loja, titulo, texto, importante) values (auth.uid(), p_loja, v_t, v_x, coalesce(p_importante, false)) returning id into v_id;
  return v_id;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_sorteio_salvar(p_id bigint, p_vales bigint[])
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint; s sorteios%rowtype; v_id bigint; v_n int;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual and cidade = _cidade();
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
end $function$;

CREATE OR REPLACE FUNCTION public.loja_premio_add(p_token text, p_tipo text, p_valor numeric, p_descricao text, p_qtd integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); v_ed bigint; v_nome text; v_valor numeric;
        v_limite_vale constant numeric := 500; v_limite_loja constant numeric := 5000;
begin
  if l.teste then raise exception 'Esta é uma loja de teste: ela não oferece brindes nem vales no Circuito.'; end if;
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select id into v_ed from edicoes where atual and cidade = _cidade();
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
  select id into v_ed from edicoes where atual and cidade = _cidade();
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
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja and l.cidade = _cidade() where k.edicao = v_ed and k.cliente = c.id) lojas,
        (select string_agg(distinct l.nome, ' · ' order by l.nome) from carimbos k join lojas l on l.id = k.loja and l.cidade = _cidade() where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra') lojas_compra,
        (select min(s.ordem) from sorteios s join cupons q on q.id = s.cupom where s.edicao = v_ed and q.cliente = c.id) premio
      from clientes c where not c.teste and c.id in (select cliente from cliente_cidades where cidade = _cidade())
        and (coalesce(p_busca, '') = ''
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
end $function$;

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
        join lojas l on l.id = x.loja and l.cidade = _cidade()), '[]'::jsonb);
  return r;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_experiencias()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'experiencia', experiencia, 'experiencia_es', experiencia_es, 'ok', experiencia_ok) order by experiencia_ok, nome)
    from lojas where cidade = _cidade() and situacao <> 'desativada' and not teste and nullif(trim(coalesce(experiencia, '')), '') is not null), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_liquida()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
    'pendentes', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo) order by o.atualizado_em)
        from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where o.situacao = 'pendente'), '[]'::jsonb),
    'avisos', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'texto', a.texto, 'em', a.criado_em, 'oferta', o.id,
                   'produto', o.produto, 'loja', l.nome, 'preco_antes', o.preco_antes, 'preco', o.preco, 'situacao', o.situacao) order by a.criado_em)
        from oferta_avisos a join ofertas o on o.id = a.oferta join lojas l on l.id = o.loja and l.cidade = _cidade() where a.resolvido_em is null), '[]'::jsonb),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'teste', l.liquida_teste,
                   'compromisso', l.teste or l.liquida_termo_em is not null, 'compromisso_em', l.liquida_termo_em,
                   'aprovadas', (select count(*) from ofertas o where o.loja = l.id and o.situacao = 'aprovada'),
                   'pendentes', (select count(*) from ofertas o where o.loja = l.id and o.situacao = 'pendente'),
                   'ver', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'ver'), 0),
                   'whatsapp', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'whatsapp'), 0),
                   'rota', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta where o.loja = l.id and k.tipo = 'rota'), 0))
                 order by l.nome) from lojas l where l.cidade = _cidade() and l.situacao = 'ativa'), '[]'::jsonb),
    'aprovadas', coalesce((select jsonb_agg(_liq_json(o, l, false) || jsonb_build_object('situacao', o.situacao,
                   'ver', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'ver'), 0),
                   'whatsapp', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'whatsapp'), 0)) order by l.nome, o.id)
        from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade() where o.situacao = 'aprovada'), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_teste_lista()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_plataforma();
  return jsonb_build_object(
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('nome', nome, 'codigo', codigo, 'cnpj', cnpj,
                 'ofertas', (select count(*) from ofertas o where o.loja = l.id)) order by codigo)
               from lojas l where demo and sal is not null and senha_hash is not null), '[]'::jsonb),
    'clientes', coalesce((select jsonb_agg(jsonb_build_object('nome', nome, 'whatsapp', whatsapp) order by whatsapp)
               from clientes where demo and whatsapp ~ '^0090000[0-9]{4}$'), '[]'::jsonb),
    'outros', jsonb_build_object('lojas', (select count(*) from lojas where demo), 'clientes', (select count(*) from clientes where demo)));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_teste_criar(p_lojas integer, p_clientes integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare i int; n int; v_cod text; v_sal text; v_lojas int := 0; v_cli int := 0;
        lojas_n text[] := array['Loja Teste Moda','Loja Teste Calçados','Loja Teste Casa','Loja Teste Papelaria','Loja Teste Brinquedos',
                                'Loja Teste Café','Loja Teste Beleza','Loja Teste Ótica','Loja Teste Pet','Loja Teste Esportes'];
        nomes text[] := array['Ana Teste','Bruno Teste','Carla Teste','Diego Teste','Elisa Teste','Fábio Teste','Gabi Teste','Hugo Teste',
                              'Iara Teste','João Teste','Kátia Teste','Luís Teste','Marta Teste','Nico Teste','Olga Teste','Pedro Teste',
                              'Rita Teste','Saulo Teste','Tânia Teste','Vera Teste'];
begin
  perform _so_plataforma();
  if coalesce(p_lojas, 0) not between 0 and 10 or coalesce(p_clientes, 0) not between 0 and 20 then raise exception 'Até 10 lojas e 20 clientes de teste.'; end if;
  for i in 1..coalesce(p_lojas, 0) loop
    n := coalesce((select max(substr(codigo, 6)::int) from lojas where codigo ~ '^TESTE[0-9]{2}$'), 0) + 1;
    exit when n > 99;
    v_cod := 'TESTE' || lpad(n::text, 2, '0'); v_sal := 'teste' || v_cod;
    insert into lojas (codigo, nome, sigla, cnpj, responsavel, email, situacao, demo, teste, sal, senha_hash, termo_versao, termo_em,
                       endereco, horario, contato, lat, lng, experiencia, liquida_teste)
    values (v_cod, lojas_n[1 + (n - 1) % 10] || ' ' || n, 'T' || n, '000000000002' || lpad(n::text, 2, '0'), 'Responsável de teste', null, 'ativa', true, true,
            v_sal, _hash(v_sal || 'demo2026'), 'teste', now(),
            'Rua de Teste, ' || (100 + n), 'seg a sex 8h30 às 18h30, sáb 8h30 às 12h', '(55) 99999-00' || lpad(n::text, 2, '0'),
            -28.6578 + (random() - 0.5) * 0.01, -56.0045 + (random() - 0.5) * 0.01, 'Experiência de teste', true);
    v_lojas := v_lojas + 1;
  end loop;
  for i in 1..coalesce(p_clientes, 0) loop
    n := coalesce((select max(substr(whatsapp, 8)::int) from clientes where demo and whatsapp ~ '^0090000[0-9]{4}$'), 0) + 1;
    exit when n > 9999;
    v_sal := replace(gen_random_uuid()::text, '-', '');
    insert into clientes (nome, whatsapp, sal, senha_hash, termo_versao, termo_em, demo, teste)
    values (nomes[1 + (n - 1) % 20] || ' ' || n, '0090000' || lpad(n::text, 4, '0'), v_sal, _hash(v_sal || '123456'), 'teste', now(), true, true);
    v_cli := v_cli + 1;
  end loop;
  return jsonb_build_object('lojas', v_lojas, 'clientes', v_cli);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_responder(p_loja uuid, p_texto text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_x text := trim(coalesce(p_texto, ''));
begin
  perform _so_adm();
  if not exists (select 1 from lojas where cidade = _cidade() and id = p_loja) then raise exception 'Loja não encontrada.'; end if;
  if length(v_x) < 2 or length(v_x) > 1000 then raise exception 'A mensagem precisa ter de 2 a 1000 letras.'; end if;
  insert into loja_mensagens (loja, de, autor, texto) values (p_loja, 'adm', auth.uid(), v_x);
  return _conversa_json(p_loja);
end $function$;

CREATE OR REPLACE FUNCTION public.anonimizar_vencidos(p_dias integer DEFAULT 90)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_corte timestamptz := now() - (greatest(coalesce(p_dias, 90), 1) || ' days')::interval;
        v_n int;
begin
  perform _so_plataforma();
  with alvo as (
    select c.id from clientes c
     where not c.demo and not c.teste
       and c.nome <> 'Participante anonimizado'
       and not exists (
         select 1 from carimbos k join edicoes e on e.id = k.edicao
          where k.cliente = c.id and (e.atual or e.encerrada_em is null or e.encerrada_em > v_corte))
       and c.criado_em < v_corte)
  update clientes c
     set nome = 'Participante anonimizado',
         whatsapp = 'anon' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 12),
         cpf_codigo = null,
         senha_hash = _hash(gen_random_uuid()::text),
         sal = replace(gen_random_uuid()::text, '-', ''),
         publicidade = false,
         publicidade_em = null
    from alvo a where a.id = c.id;
  get diagnostics v_n = row_count;
  delete from sessoes_cliente s
   where s.cliente in (select id from clientes where nome = 'Participante anonimizado');
  return jsonb_build_object('anonimizados', v_n, 'corte', v_corte::date);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_oferta_salvar(p_loja uuid, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric, p_pagamento text, p_quantidade integer, p_destaque boolean, p_relampago_inicio timestamp with time zone, p_relampago_fim timestamp with time zone, p_fotos text[], p_tipo text DEFAULT 'oferta'::text, p_valida_ate date DEFAULT NULL::date, p_pix_desconto integer DEFAULT NULL::integer)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype;
begin
  perform _so_adm();
  select * into l from lojas where cidade = _cidade() and id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
  return _oferta_salvar(l, false, p_id, p_produto, p_segmento, p_preco_antes, p_preco, p_pagamento, p_quantidade,
                        p_destaque, p_relampago_inicio, p_relampago_fim, p_fotos, p_tipo, p_valida_ate, p_pix_desconto);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_loja_ofertas(p_loja uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype;
begin
  perform _so_adm();
  select * into l from lojas where cidade = _cidade() and id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
  return jsonb_build_object('loja', jsonb_build_object('id', l.id, 'nome', l.nome),
    'segmentos', to_jsonb(_liq_segmentos()),
    'ofertas', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo) order by o.criado_em)
                         from ofertas o where o.loja = l.id), '[]'::jsonb));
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

CREATE OR REPLACE FUNCTION public.adm_apagar_demo(p_tudo boolean DEFAULT false)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_plataforma();
  if coalesce(p_tudo, false) then
    delete from premios where demo;
    delete from clientes where demo;
    delete from lojas where demo;
  else
    delete from premios p where p.demo and not exists (select 1 from lojas l where l.id = p.loja and l.teste);
    delete from clientes where demo and not teste;
    delete from lojas where demo and not teste;
  end if;
end $function$;

CREATE OR REPLACE FUNCTION public.premios_resumo()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select jsonb_build_object(
    'total', coalesce(sum(p.valor), 0),
    'vales', count(*) filter (where p.valor is not null),
    'brindes', count(*) filter (where p.valor is null),
    'lojas', count(distinct coalesce(p.loja::text, p.oferecido_por)),
    'premios', count(distinct p.sorteio))
  from premios p join sorteios s on s.id = p.sorteio
  where p.edicao = (select id from edicoes where atual and cidade = _cidade())
$function$;

CREATE OR REPLACE FUNCTION public.adm_recados()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return jsonb_build_object(
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome) order by l.nome) from lojas l where l.cidade = _cidade() and l.situacao <> 'desativada' and not l.teste), '[]'::jsonb),
    'recados', coalesce((select jsonb_agg(x order by x_id desc) from (
        select r.id x_id, jsonb_build_object('id', r.id, 'em', r.criado_em, 'titulo', r.titulo, 'texto', r.texto, 'importante', r.importante,
                 'loja', (select nome from lojas where cidade = _cidade() and id = r.loja),
                 'alvo', (select count(*) from lojas l where l.cidade = _cidade() and l.situacao = 'ativa' and not l.teste and (r.loja is null or l.id = r.loja)),
                 'lidos', (select count(*) from recado_leituras k join lojas l on l.id = k.loja and l.cidade = _cidade() where k.recado = r.id and l.situacao = 'ativa' and not l.teste),
                 'faltam', coalesce((select jsonb_agg(l.nome order by l.nome) from lojas l where l.cidade = _cidade() and l.situacao = 'ativa' and not l.teste and (r.loja is null or l.id = r.loja)
                                      and not exists (select 1 from recado_leituras k where k.recado = r.id and k.loja = l.id)), '[]'::jsonb)) x
        from recados r where r.cidade = _cidade() and r.arquivado_em is null order by r.id desc limit 30) t), '[]'::jsonb),
    'conversas', coalesce((select jsonb_agg(jsonb_build_object('loja', l.id, 'nome', l.nome, 'ultima', u.texto, 'ultima_em', u.criado_em, 'de', u.de,
                 'nao_lidas', (select count(*) from loja_mensagens m where m.loja = l.id and m.de = 'loja' and m.lida_em is null)) order by u.criado_em desc)
        from lojas l join lateral (select * from loja_mensagens m where m.loja = l.id order by m.id desc limit 1) u on true), '[]'::jsonb),
    'novas', (select count(*) from loja_mensagens where de = 'loja' and lida_em is null));
end $function$;

CREATE OR REPLACE FUNCTION public.loja_recados(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object(
    'recados', coalesce((select jsonb_agg(x order by x_id desc) from (
        select r.id x_id, jsonb_build_object('id', r.id, 'em', r.criado_em, 'titulo', r.titulo, 'texto', r.texto, 'importante', r.importante,
                 'so_voce', r.loja is not null, 'lido', exists (select 1 from recado_leituras k where k.recado = r.id and k.loja = l.id)) x
        from recados r where r.cidade = l.cidade and r.arquivado_em is null and (r.loja is null or r.loja = l.id) order by r.id desc limit 20) t), '[]'::jsonb),
    'respostas_novas', (select count(*) from loja_mensagens where loja = l.id and de = 'adm' and lida_em is null),
    'tem_conversa', exists (select 1 from loja_mensagens where loja = l.id));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_datas(p_d1 date, p_d2 date, p_abre time without time zone DEFAULT NULL::time without time zone, p_fecha time without time zone DEFAULT NULL::time without time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  if p_d1 is null or p_d2 is null or p_d1 > p_d2 then raise exception 'Confira as datas: o primeiro dia vem antes do último.'; end if;
  if (p_abre is null) <> (p_fecha is null) then raise exception 'Preencha os dois horários, ou deixe os dois em branco para valer o dia inteiro.'; end if;
  if p_abre is not null and p_abre >= p_fecha then raise exception 'O horário de abertura precisa ser antes do fechamento.'; end if;
  update edicoes set d1 = p_d1, d2 = p_d2, hora_abre = p_abre, hora_fecha = p_fecha where atual and cidade = _cidade();
end $function$;

CREATE OR REPLACE FUNCTION public.cliente_dados(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c clientes%rowtype := _cli(p_token); v_ed bigint;
begin
  select id into v_ed from edicoes where atual and cidade = _cidade();
  return jsonb_build_object(
    'nome', c.nome, 'whatsapp', c.whatsapp, 'pais', coalesce(c.pais, 'BR'), 'cpf_informado', c.cpf_codigo is not null,
    'cadastro_em', c.criado_em, 'termo_versao', c.termo_versao, 'termo_em', c.termo_em,
    'publicidade', coalesce(c.publicidade, false), 'publicidade_em', c.publicidade_em,
    'carimbos', (select count(*) from carimbos where edicao = v_ed and cliente = c.id),
    'cupons', (select count(*) from cupons where edicao = v_ed and cliente = c.id));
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
                 from equipe q join auth.users u on u.id = q.usuario), '[]'::jsonb),
    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,
                 'pessoas', (select count(distinct cliente) from carimbos where edicao = x.id),
                 'carimbos', (select count(*) from carimbos where edicao = x.id),
                 'compras', (select count(*) from carimbos where edicao = x.id and tipo = 'compra'),
                 'cupons', (select count(*) from cupons where edicao = x.id)) order by x.id desc) from edicoes x where not x.atual and x.cidade = _cidade()), '[]'::jsonb),
    'aceites', jsonb_build_object('clientes', (select count(*) from clientes where termo_em is not null and not teste and id in (select cliente from cliente_cidades where cidade = _cidade())),
                                  'lojas', (select count(*) from lojas where cidade = _cidade() and termo_em is not null and not teste)));
end $function$;

CREATE OR REPLACE FUNCTION public.loja_premio_editar(p_token text, p_id bigint, p_valor numeric, p_descricao text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); p premios%rowtype; v_nome text; v_valor numeric;
        v_limite_vale constant numeric := 500; v_limite_loja constant numeric := 5000;
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select * into p from premios where id = p_id and loja = l.id and edicao = (select id from edicoes where atual and cidade = _cidade());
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
end $function$;

CREATE OR REPLACE FUNCTION public.adm_reservas()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return jsonb_build_object(
    'total', (select count(*) from reservas),
    'retiradas', (select count(*) from reservas where situacao = 'retirada'),
    'valor_retirado', (select coalesce(sum(preco * quantidade), 0) from reservas where situacao = 'retirada'),
    'aguardando', (select count(*) from reservas r where _reserva_situacao(r) = 'pedida'),
    'confirmadas', (select count(*) from reservas r where _reserva_situacao(r) = 'confirmada'),
    'sem_resposta', (select count(*) from reservas r where r.situacao = 'pedida' and r.expira_em < now()),
    'lojas', coalesce((select jsonb_agg(x order by (x ->> 'total')::int desc, x ->> 'nome') from (
        select jsonb_build_object('nome', l.nome, 'total', count(*), 'retiradas', count(*) filter (where r.situacao = 'retirada'),
                 'valor', coalesce(sum(r.preco * r.quantidade) filter (where r.situacao = 'retirada'), 0),
                 'recusadas', count(*) filter (where r.situacao = 'recusada'),
                 'sem_resposta', count(*) filter (where r.situacao = 'pedida' and r.expira_em < now()),
                 'nao_veio', count(*) filter (where r.situacao = 'nao_veio')) x
        from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() group by l.id, l.nome) t), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_dados_pedidos()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('loja', l.id, 'codigo', l.codigo, 'em', a.pedido_em,
      'atual', jsonb_build_object('nome', l.nome, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email),
      'novo', jsonb_build_object('nome', a.nome, 'cnpj', a.cnpj, 'responsavel', a.responsavel, 'email', a.email)) order by a.pedido_em)
    from loja_alteracoes a join lojas l on l.id = a.loja and l.cidade = _cidade() where a.recusado_em is null), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_dados_pedido(p_loja uuid, p_aceitar boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare a loja_alteracoes%rowtype;
begin
  perform _so_adm();
  select * into a from loja_alteracoes where loja = p_loja and recusado_em is null;
  if not found then raise exception 'Este pedido não está mais em aberto.'; end if;
  if not p_aceitar then update loja_alteracoes set recusado_em = now() where loja = p_loja; return; end if;
  if exists (select 1 from lojas where cidade = _cidade() and cnpj = a.cnpj and id <> p_loja) then raise exception 'Este CNPJ já está em outra loja do Circuito.'; end if;
  update lojas set cnpj = a.cnpj where id = p_loja and cnpj is distinct from a.cnpj;
  update lojas set nome = a.nome, responsavel = a.responsavel, email = a.email,
    sigla = upper(case when position(' ' in a.nome) > 0 then left(a.nome, 1) || substr(a.nome, position(' ' in a.nome) + 1, 1) else left(a.nome, 2) end)
  where id = p_loja;
  delete from loja_alteracoes where loja = p_loja;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_loja_senha_provisoria(p_loja uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_sal text := replace(gen_random_uuid()::text, '-', ''); v_senha text;
begin
  perform _so_adm();
  if not exists (select 1 from lojas where cidade = _cidade() and id = p_loja and coalesce(cnpj, '') <> '') then raise exception 'Esta loja não tem CNPJ cadastrado.'; end if;
  v_senha := (100000 + ('x' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 7))::bit(28)::int % 900000)::text;      -- 6 números, sem zero na frente
  update lojas set sal = v_sal, senha_hash = _hash(v_sal || v_senha), tentativas = 0, bloqueado_ate = null where id = p_loja;
  delete from sessoes_loja where loja = p_loja;
  delete from loja_senha_pedidos where loja = p_loja;
  return v_senha;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_alertas()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual and cidade = _cidade();
  return _alertas_pedidos(v_ed) || _alertas_senhas() || _adm_alertas_base();
end $function$;

CREATE OR REPLACE FUNCTION public.adm_resultados()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_ed bigint; r jsonb;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual and cidade = _cidade();

  with base as (            -- carimbos da edição, sem testes, no horário de Brasília
    select k.cliente, k.loja, k.tipo, (k.criado_em at time zone 'America/Sao_Paulo') as t, coalesce(c.pais, 'BR') as pais
    from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja and l.cidade = _cidade()
    where k.edicao = v_ed and not c.teste and not l.teste),
  cli as (select * from clientes where not teste and id in (select cliente from cliente_cidades where cidade = _cidade())),
  por_cli as (select cliente, count(distinct loja) as lojas, count(distinct t::date) as dias from base group by cliente),
  por_loja as (
    select l.id, l.nome,
      count(*) filter (where b.tipo = 'visita') as visitas, count(*) filter (where b.tipo = 'compra') as compras, count(distinct b.cliente) as clientes,
      exists (select 1 from premios p where p.loja = l.id and p.edicao = v_ed) as tem_item,
      (l.experiencia is not null and l.experiencia_ok) as tem_exp
    from lojas l left join base b on b.loja = l.id
    where l.situacao = 'ativa' and not l.teste group by l.id)
  select jsonb_build_object(
    'edicao', (select jsonb_build_object('nome', nome, 'd1', d1, 'd2', d2) from edicoes where id = v_ed),
    'funil', jsonb_build_object(
      'cadastrados', (select count(*) from cli),
      'carimbaram', (select count(*) from por_cli),
      'compraram', (select count(distinct cliente) from base where tipo = 'compra'),
      'com_cupom', (select count(distinct u.cliente) from cupons u join cli c on c.id = u.cliente where u.edicao = v_ed),
      'cupons', (select count(*) from cupons u join cli c on c.id = u.cliente where u.edicao = v_ed)),
    'totais', jsonb_build_object(
      'visitas', (select count(*) from base where tipo = 'visita'), 'compras', (select count(*) from base where tipo = 'compra'),
      'lojas_ativas', (select count(*) from por_loja), 'lojas_com_carimbo', (select count(*) from por_loja where clientes > 0),
      'media_lojas', (select round(avg(lojas), 1) from por_cli), 'voltaram', (select count(*) from por_cli where dias > 1),
      'publicidade', (select count(*) from cli where publicidade)),
    'dias', coalesce((select jsonb_agg(x order by x ->> 'dia') from (
        select jsonb_build_object('dia', t::date, 'clientes', count(distinct cliente), 'lojas', count(distinct loja),
          'visitas', count(*) filter (where tipo = 'visita'), 'compras', count(*) filter (where tipo = 'compra')) x from base group by t::date) q), '[]'::jsonb),
    'horas', coalesce((select jsonb_agg(x order by x ->> 'dia', (x ->> 'hora')::int) from (
        select jsonb_build_object('dia', t::date, 'hora', extract(hour from t)::int,
          'visitas', count(*) filter (where tipo = 'visita'), 'compras', count(*) filter (where tipo = 'compra')) x from base group by t::date, extract(hour from t)) q), '[]'::jsonb),
    'lojas_por_cliente', coalesce((select jsonb_agg(jsonb_build_object('faixa', f, 'clientes', n) order by o) from (
        select case when lojas >= 10 then '10 ou mais' when lojas >= 5 then '5 a 9' else lojas::text end as f, min(lojas) as o, count(*) as n from por_cli group by 1) q), '[]'::jsonb),
    'origem', coalesce((select jsonb_agg(x order by x ->> 'pais' desc) from (
        select jsonb_build_object('pais', g.pais, 'cadastrados', g.n, 'participaram', g.part,
          'visitas', (select count(*) from base b where b.pais = g.pais and b.tipo = 'visita'),
          'compras', (select count(*) from base b where b.pais = g.pais and b.tipo = 'compra')) x
        from (select coalesce(c.pais, 'BR') as pais, count(*) as n, count(*) filter (where exists (select 1 from por_cli p where p.cliente = c.id)) as part
              from cli c group by 1) g) q), '[]'::jsonb),
    'cadastros', coalesce((select jsonb_agg(jsonb_build_object('dia', d, 'n', n) order by d) from (
        select (criado_em at time zone 'America/Sao_Paulo')::date as d, count(*) as n from cli group by 1) q), '[]'::jsonb),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'visitas', visitas, 'compras', compras, 'clientes', clientes, 'tem_item', tem_item, 'tem_exp', tem_exp)
        order by clientes desc, nome) from por_loja), '[]'::jsonb),
    'pares', coalesce((select jsonb_agg(jsonb_build_object('a', a, 'b', b, 'clientes', n) order by n desc, a, b) from (
        select la.nome as a, lb.nome as b, count(*) as n
        from (select distinct cliente, loja from base) x join (select distinct cliente, loja from base) y on y.cliente = x.cliente and y.loja > x.loja
          join lojas la on la.id = x.loja and la.cidade = _cidade() join lojas lb on lb.id = y.loja and lb.cidade = _cidade()
        group by la.nome, lb.nome having count(*) >= 2 order by n desc, la.nome, lb.nome limit 12) q), '[]'::jsonb)
  ) into r;
  return r;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_senha_pedidos()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('loja', l.id, 'nome', l.nome, 'codigo', l.codigo, 'responsavel', l.responsavel, 'contato', l.contato, 'em', p.pedido_em) order by p.pedido_em)
    from loja_senha_pedidos p join lojas l on l.id = p.loja and l.cidade = _cidade()), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_entidade_senha(p_usuario uuid, p_senha text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
begin
  perform _so_plataforma();
  if length(coalesce(p_senha, '')) < 8 or length(p_senha) > 72 then raise exception 'A senha precisa ter de 8 a 72 caracteres.'; end if;
  if not exists (select 1 from equipe where usuario = p_usuario and papel <> 'adm') then raise exception 'Este usuário não é um acesso de entidade.'; end if;
  update auth.users set encrypted_password = crypt(p_senha, gen_salt('bf')) where id = p_usuario;
  if not found then raise exception 'Usuário não encontrado.'; end if;
end $function$;

CREATE OR REPLACE FUNCTION public.adm_contatos_autorizados()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(c.whatsapp) from clientes c where c.publicidade and not c.teste and c.id in (select cliente from cliente_cidades where cidade = _cidade())), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.adm_vendas()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return jsonb_build_object(
    'registros', (select count(*) from oferta_vendas),
    'unidades', (select coalesce(sum(quantidade), 0) from oferta_vendas),
    'valor', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas),
    'hoje', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas where (criado_em at time zone 'America/Sao_Paulo')::date = _hoje_br()),
    'semana', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas where criado_em > now() - interval '7 days'),
    'reservas', (select coalesce(sum(preco * quantidade), 0) from reservas where situacao = 'retirada'),
    'lojas', coalesce((select jsonb_agg(jsonb_build_object('nome', t.nome, 'registros', t.registros, 'unidades', t.unidades, 'valor', t.valor,
                   'reservas', t.reservas, 'total', t.valor + t.reservas) order by t.valor + t.reservas desc, t.nome)
        from (select l.nome,
                (select count(*) from oferta_vendas v where v.loja = l.id) registros,
                (select coalesce(sum(v.quantidade), 0) from oferta_vendas v where v.loja = l.id) unidades,
                (select coalesce(sum(v.preco * v.quantidade), 0) from oferta_vendas v where v.loja = l.id) valor,
                (select coalesce(sum(r.preco * r.quantidade), 0) from reservas r where r.loja = l.id and r.situacao = 'retirada') reservas
              from lojas l
              where exists (select 1 from oferta_vendas v where v.loja = l.id)
                 or exists (select 1 from reservas r where r.loja = l.id and r.situacao = 'retirada')) t), '[]'::jsonb),
    'recentes', coalesce((select jsonb_agg(jsonb_build_object('loja', l.nome, 'produto', v.produto, 'quantidade', v.quantidade, 'valor', v.preco * v.quantidade, 'em', v.criado_em)
                   order by v.criado_em desc, v.id desc)
        from (select * from oferta_vendas order by criado_em desc, id desc limit 15) v join lojas l on l.id = v.loja and l.cidade = _cidade()), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.adm_reservas_arquivo()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_adm();
  return (
    with r as (
      select x.id, x.codigo, x.loja, x.produto, x.quantidade, x.preco, coalesce(x.preco, 0) * x.quantidade as valor, x.criado_em,
             -- quando encerrou: a data registrada ou, se venceu sem ninguém encerrar, o fim do prazo
             coalesce(x.encerrado_em, case when x.situacao in ('pedida', 'confirmada') and x.expira_em < now() then x.expira_em end) as fim,
             case when x.situacao = 'retirada' then 'comprada'
                  when x.situacao = 'cancelada' then 'cancelada'
                  when x.situacao = 'nao_veio' or (x.situacao = 'confirmada' and x.expira_em < now()) then 'nao_retirada'
                  when x.situacao = 'recusada' then 'recusada'
                  when x.situacao = 'pedida' and x.expira_em < now() then 'sem_resposta'
                  else 'aberta' end as desfecho
      from reservas x)
    select jsonb_build_object(
      'desfechos', (select coalesce(jsonb_object_agg(d.desfecho, jsonb_build_object('n', d.n, 'unidades', d.u, 'valor', d.v)), '{}'::jsonb)
                    from (select desfecho, count(*) n, sum(quantidade) u, sum(valor) v from r group by desfecho) d),
      'reservas', coalesce((select jsonb_agg(jsonb_build_object('codigo', t.codigo, 'loja', l.nome, 'produto', t.produto, 'quantidade', t.quantidade,
                     'preco', t.preco, 'valor', t.valor, 'em', t.criado_em, 'fim', t.fim, 'desfecho', t.desfecho) order by coalesce(t.fim, t.criado_em) desc, t.id desc)
                   from (select * from r where desfecho <> 'aberta' order by coalesce(fim, criado_em) desc, id desc limit 3000) t
                   join lojas l on l.id = t.loja and l.cidade = _cidade()), '[]'::jsonb)));
end $function$;

CREATE OR REPLACE FUNCTION public.loja_boletim(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); v_ed bigint; r jsonb;
begin
  select id into v_ed from edicoes where atual and cidade = _cidade();

  with base as (            -- carimbos da edição, sem cadastros nem lojas de teste (a mesma conta da aba Resultados)
    select k.cliente, k.loja, k.tipo
    from carimbos k join clientes c on c.id = k.cliente join lojas j on j.id = k.loja and j.cidade = _cidade()
    where k.edicao = v_ed and not c.teste and not j.teste),
  por_loja as (
    select j.id,
      count(*) filter (where b.tipo = 'visita') as visitas, count(*) filter (where b.tipo = 'compra') as compras, count(distinct b.cliente) as clientes
    from lojas j left join base b on b.loja = j.id
    where j.situacao = 'ativa' and not j.teste group by j.id),
  op as (select * from por_loja where clientes > 0),
  eu as (select coalesce((select clientes from por_loja where id = l.id), 0) as clientes,
                coalesce((select visitas from por_loja where id = l.id), 0) as visitas,
                coalesce((select compras from por_loja where id = l.id), 0) as compras)
  select jsonb_build_object(
    'edicao', (select nome from edicoes where id = v_ed),
    'clientes', eu.clientes, 'visitas', eu.visitas, 'compras', eu.compras,
    'posicao', (select count(*) + 1 from op where op.clientes > eu.clientes),
    'operaram', (select count(*) from op),
    'media_clientes', (select round(avg(clientes), 1) from op),
    'visitas_geral', (select coalesce(sum(visitas), 0) from op),
    'compras_geral', (select coalesce(sum(compras), 0) from op),
    'tem_item', exists (select 1 from premios p where p.loja = l.id and p.edicao = v_ed),
    'tem_exp', (l.experiencia is not null and l.experiencia_ok))
  into r from eu;
  return r;
end $function$;

update public.cidades set entidades = 'ACII' where id = 'itaqui' and coalesce(entidades, '') = '';

commit;

select 'Pronto: ' || (select count(*) from public.cidades) || ' cidades, '
    || (select count(*) from public.lojas where cidade = 'sao-borja') || ' lojas e '
    || (select count(*) from public.cliente_cidades where cidade = 'sao-borja') || ' participantes em São Borja.' as resultado;
