-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Vitrine: equipe da loja (fase 1)
-- Rode no SQL Editor, uma vez, DEPOIS do 46-grade-de-tamanhos-e-cores.sql.
--
-- O responsável pela loja cadastra os funcionários. Cada um entra com o
-- CNPJ da loja e um código pessoal de 6 números. O sistema passa a
-- registrar quem publicou cada oferta e quem atendeu cada reserva, e
-- mostra os números de cada um para o responsável.
--
-- Só cria tabelas e funções novas. A única função existente que muda é
-- loja_reserva_situacao (das reservas da vitrine), que passa a anotar quem
-- atendeu. Login da loja, carimbos, cupons e sorteio não são tocados.
-- O acesso do funcionário usa a mesma sessão da loja; o que ele não pode
-- fazer é escondido no painel, e as funções da equipe recusam funcionário.
-- =====================================================================

create table if not exists funcionarios (
  id bigint generated always as identity primary key,
  loja uuid not null references lojas(id) on delete cascade,
  nome text not null, apelido text not null,
  sal text not null, codigo_hash text not null,
  ativo boolean not null default true,
  criado_em timestamptz not null default now(), ultimo_acesso timestamptz);
create index if not exists funcionarios_loja on funcionarios (loja);
alter table funcionarios enable row level security;
revoke all on funcionarios from anon, authenticated;

-- qual sessão da loja pertence a qual funcionário (as sessões em si continuam na tabela de sempre)
create table if not exists sessao_func (
  token_hash text primary key,
  funcionario bigint not null references funcionarios(id) on delete cascade);
alter table sessao_func enable row level security;
revoke all on sessao_func from anon, authenticated;

-- quem publicou cada oferta (sem linha = acesso principal da loja)
create table if not exists oferta_autoria (
  oferta bigint primary key references ofertas(id) on delete cascade,
  funcionario bigint not null references funcionarios(id) on delete cascade,
  em timestamptz not null default now());
alter table oferta_autoria enable row level security;
revoke all on oferta_autoria from anon, authenticated;

alter table reservas add column if not exists respondido_por bigint references funcionarios(id) on delete set null;
alter table reservas add column if not exists encerrado_por bigint references funcionarios(id) on delete set null;

-- registro de tentativas de acesso (a mesma tabela do script 45; criada aqui também para este script não depender dele)
create table if not exists senha_tentativas (
  id bigint generated always as identity primary key,
  tipo text not null, chave text not null, ok boolean not null default false, alvo uuid,
  criado_em timestamptz not null default now());
create index if not exists senha_tentativas_chave on senha_tentativas (tipo, chave, criado_em);
alter table senha_tentativas enable row level security;
revoke all on senha_tentativas from anon, authenticated;

-- funcionário dono desta sessão (nulo quando é o acesso principal da loja)
create or replace function public._func(p_token text) returns bigint
language sql stable security definer set search_path = public as $$
  select f.id from sessao_func s join sessoes_loja k on k.token_hash = s.token_hash join funcionarios f on f.id = s.funcionario and f.loja = k.loja
  where s.token_hash = _hash(coalesce(p_token, '')) and f.ativo
$$;

-- só o responsável (acesso principal) passa daqui
create or replace function public._dono(p_token text) returns lojas
language plpgsql stable security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if exists (select 1 from sessao_func where token_hash = _hash(coalesce(p_token, ''))) then raise exception 'Só o responsável pela loja faz isso. Entre com o CNPJ e a senha da loja.'; end if;
  return l;
end $$;

create or replace function public._func_codigo() returns text language sql volatile as $$
  select (100000 + ('x' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 7))::bit(28)::int % 900000)::text
$$;

create or replace function public._func_derruba(p_func bigint) returns void language sql security definer set search_path = public as $$
  delete from sessoes_loja where token_hash in (select token_hash from sessao_func where funcionario = p_func);
  delete from sessao_func where funcionario = p_func;
$$;

-- ---------- entrar como funcionário ----------
create or replace function public.entrar_funcionario(p_cnpj text, p_codigo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_cnpj text := _cnpj(p_cnpj); v_cod text := regexp_replace(coalesce(p_codigo, ''), '[^0-9]', '', 'g'); l lojas%rowtype; f funcionarios%rowtype; v_tok text;
begin
  if length(v_cnpj) <> 14 or length(v_cod) <> 6 then return jsonb_build_object('erro', 'CNPJ ou código não conferem.'); end if;
  if (select count(*) from senha_tentativas where tipo = 'func_login' and chave = v_cnpj and not ok and criado_em > now() - interval '15 minutes') >= 5 then
    return jsonb_build_object('erro', 'Muitas tentativas. Aguarde 15 minutos e tente de novo.');
  end if;
  select * into l from lojas where cnpj = v_cnpj and cnpj <> '' and situacao <> 'desativada';
  if found then select * into f from funcionarios x where x.loja = l.id and x.ativo and x.codigo_hash = _hash(x.sal || v_cod) limit 1; end if;
  insert into senha_tentativas (tipo, chave, ok) values ('func_login', v_cnpj, f.id is not null);
  if f.id is null then return jsonb_build_object('erro', 'CNPJ ou código não conferem.'); end if;
  v_tok := _nova_sessao_loja(l.id);
  insert into sessao_func (token_hash, funcionario) values (_hash(v_tok), f.id);
  delete from sessao_func s where not exists (select 1 from sessoes_loja k where k.token_hash = s.token_hash);      -- limpa sobras de sessões antigas
  update funcionarios set ultimo_acesso = now() where id = f.id;
  return jsonb_build_object('token', v_tok);
end $$;

-- números de um funcionário (ou do acesso principal, com p_func nulo) nos últimos p_dias
create or replace function public._func_numeros(p_loja uuid, p_func bigint, p_dias int) returns jsonb
language sql stable security definer set search_path = public as $$
  with o as (select x.id, x.fotos from ofertas x left join oferta_autoria a on a.oferta = x.id
             where x.loja = p_loja and a.funcionario is not distinct from p_func and coalesce(a.em, x.criado_em) > now() - make_interval(days => p_dias)),
       todas as (select x.id from ofertas x left join oferta_autoria a on a.oferta = x.id where x.loja = p_loja and a.funcionario is not distinct from p_func),
       r as (select * from reservas where loja = p_loja and criado_em > now() - make_interval(days => p_dias))
  select jsonb_build_object(
    'ofertas', (select count(*) from o), 'com_foto', (select count(*) from o where coalesce(array_length(fotos, 1), 0) > 0),
    'respondidas', (select count(*) from r where respondido_em is not null and respondido_por is not distinct from p_func),
    'minutos', (select round(avg(extract(epoch from (respondido_em - criado_em)) / 60)) from r where respondido_em is not null and respondido_por is not distinct from p_func),
    'retiradas', (select count(*) from r where situacao = 'retirada' and encerrado_por is not distinct from p_func),
    'valor', (select coalesce(sum(preco * quantidade), 0) from r where situacao = 'retirada' and encerrado_por is not distinct from p_func),
    -- conversão das ofertas que a pessoa cadastrou: de cada reserva recebida, quantas viraram retirada
    'reservas_das_ofertas', (select count(*) from r where oferta in (select id from todas)),
    'retiradas_das_ofertas', (select count(*) from r where situacao = 'retirada' and oferta in (select id from todas)))
$$;

-- ---------- quem sou eu (o painel usa para montar o menu) ----------
create or replace function public.loja_quem(p_token text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_f bigint := _func(p_token); f funcionarios%rowtype;
begin
  if v_f is null then
    if exists (select 1 from sessao_func where token_hash = _hash(coalesce(p_token, ''))) then raise exception 'Seu acesso foi desativado pelo responsável da loja.'; end if;
    return jsonb_build_object('funcionario', null, 'equipe', (select count(*) from funcionarios where loja = l.id and ativo));
  end if;
  select * into f from funcionarios where id = v_f;
  return jsonb_build_object('funcionario', jsonb_build_object('id', f.id, 'nome', f.nome, 'apelido', f.apelido),
    'semana', _func_numeros(l.id, f.id, 7), 'mes', _func_numeros(l.id, f.id, 30));
end $$;

-- ---------- responsável: equipe ----------
create or replace function public.loja_equipe(p_token text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare l lojas%rowtype := _dono(p_token);
begin
  return jsonb_build_object(
    'equipe', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'nome', f.nome, 'apelido', f.apelido, 'ativo', f.ativo, 'criado_em', f.criado_em, 'ultimo_acesso', f.ultimo_acesso,
        'semana', _func_numeros(l.id, f.id, 7), 'mes', _func_numeros(l.id, f.id, 30)) order by f.ativo desc, lower(f.apelido))
      from funcionarios f where f.loja = l.id), '[]'::jsonb),
    'principal', jsonb_build_object('semana', _func_numeros(l.id, null, 7), 'mes', _func_numeros(l.id, null, 30)));
end $$;

-- cria (p_id nulo) ou renomeia; ao criar devolve o código, que só aparece esta vez
create or replace function public.loja_func_salvar(p_token text, p_id bigint, p_nome text, p_apelido text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _dono(p_token); v_nome text := trim(regexp_replace(coalesce(p_nome, ''), '\s+', ' ', 'g')); v_ap text := trim(regexp_replace(coalesce(p_apelido, ''), '\s+', ' ', 'g'));
        v_sal text := replace(gen_random_uuid()::text, '-', ''); v_cod text; v_id bigint; i int := 0;
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  if length(v_nome) < 2 or length(v_nome) > 60 then raise exception 'Informe o nome do funcionário.'; end if;
  if v_ap = '' then v_ap := split_part(v_nome, ' ', 1); end if;
  if length(v_ap) > 20 then raise exception 'Use até 20 letras no apelido.'; end if;
  if exists (select 1 from funcionarios where loja = l.id and lower(apelido) = lower(v_ap) and id is distinct from p_id) then raise exception 'Já existe alguém na equipe com este apelido.'; end if;
  if p_id is not null then
    update funcionarios set nome = v_nome, apelido = v_ap where id = p_id and loja = l.id;
    if not found then raise exception 'Funcionário não encontrado.'; end if;
    return jsonb_build_object('id', p_id);
  end if;
  if (select count(*) from funcionarios where loja = l.id) >= 30 then raise exception 'A equipe pode ter até 30 pessoas.'; end if;
  loop      -- o código não pode repetir dentro da loja
    v_cod := _func_codigo(); i := i + 1;
    exit when not exists (select 1 from funcionarios x where x.loja = l.id and x.codigo_hash = _hash(x.sal || v_cod)) or i > 20;
  end loop;
  insert into funcionarios (loja, nome, apelido, sal, codigo_hash) values (l.id, v_nome, v_ap, v_sal, _hash(v_sal || v_cod)) returning id into v_id;
  return jsonb_build_object('id', v_id, 'codigo', v_cod);
end $$;

-- código novo: o antigo deixa de valer e a pessoa é desconectada
create or replace function public.loja_func_codigo(p_token text, p_id bigint) returns text
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _dono(p_token); v_sal text := replace(gen_random_uuid()::text, '-', ''); v_cod text; i int := 0;
begin
  if not exists (select 1 from funcionarios where id = p_id and loja = l.id) then raise exception 'Funcionário não encontrado.'; end if;
  loop
    v_cod := _func_codigo(); i := i + 1;
    exit when not exists (select 1 from funcionarios x where x.loja = l.id and x.id <> p_id and x.codigo_hash = _hash(x.sal || v_cod)) or i > 20;
  end loop;
  update funcionarios set sal = v_sal, codigo_hash = _hash(v_sal || v_cod) where id = p_id;
  perform _func_derruba(p_id);
  return v_cod;
end $$;

create or replace function public.loja_func_ativo(p_token text, p_id bigint, p_ativo boolean) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _dono(p_token);
begin
  update funcionarios set ativo = coalesce(p_ativo, false) where id = p_id and loja = l.id;
  if not found then raise exception 'Funcionário não encontrado.'; end if;
  if not coalesce(p_ativo, false) then perform _func_derruba(p_id); end if;
end $$;

-- ---------- autoria da oferta: o painel chama logo depois de publicar ----------
create or replace function public.loja_oferta_autor(p_token text, p_oferta bigint) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_f bigint := _func(p_token);
begin
  if v_f is null then return; end if;                                    -- acesso principal: fica sem autor
  insert into oferta_autoria (oferta, funcionario)
  select o.id, v_f from ofertas o where o.id = p_oferta and o.loja = l.id and o.criado_em > now() - interval '15 minutes'      -- só oferta recém-criada: ninguém "adota" oferta antiga
  on conflict (oferta) do nothing;
end $$;

-- ---------- reservas: anota quem atendeu ----------
-- igual à do script 40, agora anotando o funcionário que respondeu e o que encerrou
create or replace function public.loja_reserva_situacao(p_token text, p_id bigint, p_acao text, p_motivo text default null) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); r reservas%rowtype; v_fim timestamptz; v_f bigint := _func(p_token);      -- quem está atendendo (nulo = acesso principal da loja)
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select * into r from reservas where id = p_id and loja = l.id;
  if not found then raise exception 'Reserva não encontrada.'; end if;
  if p_acao = 'confirmar' then
    if _reserva_situacao(r) <> 'pedida' then raise exception 'Esta reserva não está mais aguardando resposta.'; end if;
    select (o.valida_ate + 1)::timestamp at time zone 'America/Sao_Paulo' into v_fim from ofertas o where o.id = r.oferta and o.valida_ate is not null;
    update reservas set situacao = 'confirmada', respondido_em = now(), respondido_por = v_f, expira_em = least(now() + interval '48 hours', coalesce(v_fim, now() + interval '48 hours')) where id = r.id;
  elsif p_acao = 'recusar' then
    if _reserva_situacao(r) not in ('pedida', 'confirmada') then raise exception 'Esta reserva já foi encerrada.'; end if;
    update reservas set situacao = 'recusada', motivo = nullif(left(trim(coalesce(p_motivo, '')), 140), ''), respondido_por = case when respondido_em is null then v_f else respondido_por end, respondido_em = coalesce(respondido_em, now()), encerrado_em = now(), encerrado_por = v_f where id = r.id;
  elsif p_acao = 'retirada' then
    if r.situacao not in ('pedida', 'confirmada') then raise exception 'Esta reserva já foi encerrada.'; end if;      -- vale mesmo com o prazo vencido: o cliente apareceu
    update reservas set situacao = 'retirada', respondido_por = case when respondido_em is null then v_f else respondido_por end, respondido_em = coalesce(respondido_em, now()), encerrado_em = now(), encerrado_por = v_f where id = r.id;
  elsif p_acao = 'nao_veio' then
    if r.situacao <> 'confirmada' then raise exception 'Só dá para marcar "não veio" em reserva confirmada.'; end if;
    update reservas set situacao = 'nao_veio', encerrado_em = now(), encerrado_por = v_f where id = r.id;
  else
    raise exception 'Ação inválida.';
  end if;
end $$;

revoke execute on function
  public._func(text), public._dono(text), public._func_codigo(), public._func_derruba(bigint), public._func_numeros(uuid, bigint, int),
  public.entrar_funcionario(text, text), public.loja_quem(text), public.loja_equipe(text), public.loja_func_salvar(text, bigint, text, text),
  public.loja_func_codigo(text, bigint), public.loja_func_ativo(text, bigint, boolean), public.loja_oferta_autor(text, bigint)
from public, anon, authenticated;
grant execute on function public.entrar_funcionario(text, text), public.loja_quem(text), public.loja_equipe(text), public.loja_func_salvar(text, bigint, text, text),
  public.loja_func_codigo(text, bigint), public.loja_func_ativo(text, bigint, boolean), public.loja_oferta_autor(text, bigint) to anon, authenticated;
