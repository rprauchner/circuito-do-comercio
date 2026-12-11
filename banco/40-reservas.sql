-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Vitrine: "Reservar para retirar na loja"
-- Rode no SQL Editor, uma vez, DEPOIS do 39-ata-do-sorteio.sql.
--
-- O cliente reserva uma oferta da vitrine; a loja confirma (ou avisa que
-- não tem) e dá baixa quando ele retira. O PAGAMENTO É NA LOJA: aqui não
-- passa dinheiro.
-- Mexe SÓ na vitrine: uma tabela nova (reservas) e funções novas.
-- Nada do Natal é tocado.
--
-- Regras:
--   - a loja tem 24 horas para responder; sem resposta, a reserva vence;
--   - confirmada, o cliente tem 48 horas para retirar (ou até o fim da
--     validade da oferta, o que vier antes);
--   - por WhatsApp: no máximo 5 reservas em aberto e 1 por oferta;
--   - de 1 a 5 unidades por reserva.
-- =====================================================================

create table if not exists reservas (
  id bigint generated always as identity primary key,
  chave uuid not null default gen_random_uuid() unique,       -- fica só com o cliente: é o que abre "Minhas reservas"
  codigo text not null,                                        -- 4 algarismos, para o cliente dizer no balcão
  oferta bigint,                                               -- sem vínculo: a reserva fica mesmo se a oferta sair do ar
  loja uuid not null references lojas(id) on delete cascade,
  cliente uuid references clientes(id) on delete set null,     -- preenchido quando quem reservou estava com o passaporte aberto
  nome text not null,
  whatsapp text not null,
  produto text not null,                                       -- fotografia da oferta na hora da reserva
  preco numeric(10,2),
  quantidade int not null default 1 check (quantidade between 1 and 5),
  obs text,
  situacao text not null default 'pedida' check (situacao in ('pedida', 'confirmada', 'recusada', 'retirada', 'nao_veio', 'cancelada')),
  motivo text,
  criado_em timestamptz not null default now(),
  respondido_em timestamptz,
  encerrado_em timestamptz,
  expira_em timestamptz not null);
create index if not exists reservas_loja on reservas (loja, id);
create index if not exists reservas_whats on reservas (whatsapp);
alter table reservas enable row level security;
revoke all on reservas from anon, authenticated;

-- situação que vale agora: "vencida" quando passou do prazo sem ser encerrada
create or replace function public._reserva_situacao(r reservas) returns text language sql stable as $$
  select case when r.situacao in ('pedida', 'confirmada') and r.expira_em < now() then 'vencida' else r.situacao end
$$;

create or replace function public._reserva_json(r reservas, l lojas, p_loja boolean) returns jsonb language sql stable as $$
  select jsonb_build_object('id', r.id, 'codigo', r.codigo, 'oferta', r.oferta, 'produto', r.produto, 'preco', r.preco, 'quantidade', r.quantidade, 'obs', r.obs,
    'situacao', public._reserva_situacao(r), 'motivo', r.motivo, 'em', r.criado_em, 'expira_em', r.expira_em, 'respondido_em', r.respondido_em, 'encerrado_em', r.encerrado_em)
    || case when p_loja then jsonb_build_object('nome', r.nome, 'whatsapp', r.whatsapp)
            else jsonb_build_object('chave', r.chave, 'loja', jsonb_build_object('nome', l.nome, 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'lat', l.lat, 'lng', l.lng)) end
$$;

-- ---------- cliente ----------
create or replace function public.liquida_reservar(p_oferta bigint, p_nome text, p_whatsapp text, p_quantidade int default 1, p_obs text default null, p_token text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_quem text := _liq_quem(p_token); o ofertas%rowtype; l lojas%rowtype; r reservas%rowtype;
        v_nome text := trim(regexp_replace(coalesce(p_nome, ''), '\s+', ' ', 'g')); v_fone text := regexp_replace(coalesce(p_whatsapp, ''), '\D', '', 'g');
        v_qtd int := coalesce(p_quantidade, 1); v_obs text := nullif(trim(coalesce(p_obs, '')), ''); v_cli uuid;
begin
  if v_quem is null then raise exception 'A vitrine ainda não está aberta.'; end if;
  select * into o from ofertas where id = p_oferta;
  if not found or not _liq_vigente(o) then raise exception 'Esta oferta saiu do ar. Não dá mais para reservar.'; end if;
  select * into l from lojas where id = o.loja and situacao = 'ativa' and (v_quem <> 'teste' or demo);
  if not found then raise exception 'Esta oferta saiu do ar. Não dá mais para reservar.'; end if;
  if length(v_nome) < 3 or length(v_nome) > 80 then raise exception 'Informe o seu nome.'; end if;
  if length(v_fone) < 10 or length(v_fone) > 13 then raise exception 'Informe o seu WhatsApp com DDD.'; end if;
  if v_qtd < 1 or v_qtd > 5 then raise exception 'Reserve de 1 a 5 unidades.'; end if;
  if o.quantidade is not null and v_qtd > o.quantidade then raise exception 'A loja informou só % unidade(s) nesta oferta.', o.quantidade; end if;
  if length(v_obs) > 140 then raise exception 'Use até 140 letras na observação.'; end if;
  if exists (select 1 from reservas x where x.oferta = o.id and x.whatsapp = v_fone and _reserva_situacao(x) in ('pedida', 'confirmada')) then
    raise exception 'Você já tem uma reserva desta oferta. Veja em Minhas reservas.'; end if;
  if (select count(*) from reservas x where x.whatsapp = v_fone and _reserva_situacao(x) in ('pedida', 'confirmada')) >= 5 then
    raise exception 'Você já tem 5 reservas em aberto. Retire ou cancele alguma antes de reservar outra.'; end if;
  if (select count(*) from reservas x where x.whatsapp = v_fone and x.criado_em > now() - interval '1 hour') >= 8 then
    raise exception 'Muitas reservas em pouco tempo. Tente de novo mais tarde.'; end if;
  begin v_cli := (_cli(p_token)).id; exception when others then v_cli := null; end;

  insert into reservas (codigo, oferta, loja, cliente, nome, whatsapp, produto, preco, quantidade, obs, expira_em)
  values (lpad((floor(random() * 9000) + 1000)::int::text, 4, '0'), o.id, l.id, v_cli, v_nome, v_fone, o.produto, o.preco, v_qtd, v_obs, now() + interval '24 hours')
  returning * into r;
  return _reserva_json(r, l, false);
end $$;

create or replace function public.liquida_reservas(p_chaves uuid[]) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(_reserva_json(r, l, false) order by r.id desc), '[]'::jsonb)
  from reservas r join lojas l on l.id = r.loja
  where r.chave = any ((coalesce(p_chaves, '{}'::uuid[]))[1:30])
$$;

create or replace function public.liquida_reserva_cancelar(p_chave uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update reservas set situacao = 'cancelada', encerrado_em = now() where chave = p_chave and situacao in ('pedida', 'confirmada');
  if not found then raise exception 'Esta reserva já foi encerrada.'; end if;
end $$;

-- ---------- loja ----------
create or replace function public.loja_reservas(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object(
    'abertas', (select count(*) from reservas r where r.loja = l.id and _reserva_situacao(r) = 'pedida'),
    'reservas', coalesce((select jsonb_agg(_reserva_json(r, l, true) order by
          case _reserva_situacao(r) when 'pedida' then 0 when 'confirmada' then 1 else 2 end, r.id desc)
        from (select * from reservas where loja = l.id and criado_em > now() - interval '60 days' order by id desc limit 200) r), '[]'::jsonb));
end $$;

-- p_acao: confirmar (separei o produto) · recusar (não tenho) · retirada (o cliente comprou) · nao_veio
create or replace function public.loja_reserva_situacao(p_token text, p_id bigint, p_acao text, p_motivo text default null) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); r reservas%rowtype; v_fim timestamptz;
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select * into r from reservas where id = p_id and loja = l.id;
  if not found then raise exception 'Reserva não encontrada.'; end if;
  if p_acao = 'confirmar' then
    if _reserva_situacao(r) <> 'pedida' then raise exception 'Esta reserva não está mais aguardando resposta.'; end if;
    select (o.valida_ate + 1)::timestamp at time zone 'America/Sao_Paulo' into v_fim from ofertas o where o.id = r.oferta and o.valida_ate is not null;
    update reservas set situacao = 'confirmada', respondido_em = now(), expira_em = least(now() + interval '48 hours', coalesce(v_fim, now() + interval '48 hours')) where id = r.id;
  elsif p_acao = 'recusar' then
    if _reserva_situacao(r) not in ('pedida', 'confirmada') then raise exception 'Esta reserva já foi encerrada.'; end if;
    update reservas set situacao = 'recusada', motivo = nullif(left(trim(coalesce(p_motivo, '')), 140), ''), respondido_em = coalesce(respondido_em, now()), encerrado_em = now() where id = r.id;
  elsif p_acao = 'retirada' then
    if r.situacao not in ('pedida', 'confirmada') then raise exception 'Esta reserva já foi encerrada.'; end if;      -- vale mesmo com o prazo vencido: o cliente apareceu
    update reservas set situacao = 'retirada', respondido_em = coalesce(respondido_em, now()), encerrado_em = now() where id = r.id;
  elsif p_acao = 'nao_veio' then
    if r.situacao <> 'confirmada' then raise exception 'Só dá para marcar "não veio" em reserva confirmada.'; end if;
    update reservas set situacao = 'nao_veio', encerrado_em = now() where id = r.id;
  else
    raise exception 'Ação inválida.';
  end if;
end $$;

-- ---------- organização: números das reservas ----------
create or replace function public.adm_reservas() returns jsonb
language plpgsql security definer set search_path = public as $$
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
        from reservas r join lojas l on l.id = r.loja group by l.id, l.nome) t), '[]'::jsonb));
end $$;

revoke execute on function
  public._reserva_situacao(reservas), public._reserva_json(reservas, lojas, boolean),
  public.liquida_reservar(bigint, text, text, int, text, text), public.liquida_reservas(uuid[]), public.liquida_reserva_cancelar(uuid),
  public.loja_reservas(text), public.loja_reserva_situacao(text, bigint, text, text), public.adm_reservas()
from public, anon, authenticated;
grant execute on function public.liquida_reservar(bigint, text, text, int, text, text), public.liquida_reservas(uuid[]), public.liquida_reserva_cancelar(uuid),
  public.loja_reservas(text), public.loja_reserva_situacao(text, bigint, text, text) to anon, authenticated;
grant execute on function public.adm_reservas() to authenticated;
