-- =====================================================================
-- HOMOLOGAÇÃO · PARTE 3 de 4
-- Monta o banco de TESTES (um projeto Supabase separado do real).
-- NUNCA rode no projeto real. Rode as partes em ordem: 1, 2, 3, 4.
-- Contém, nesta ordem: 39-ata-do-sorteio.sql, 40-reservas.sql, 41-meus-dados-com-aprovacao.sql, 42-resultados.sql, 43-protecao-dos-carimbos.sql, 44-entidades-no-comprovante.sql, 45-senhas.sql, 46-grade-de-tamanhos-e-cores.sql, 47-equipe-da-loja.sql, 48-rodizio-entre-lojas.sql, 49-vendas-da-vitrine.sql, 50-arquivo-de-reservas.sql, 51-pedido-de-carimbo-espera-10-minutos.sql, 52-contatos-autorizados.sql, 53-boletim-da-loja.sql, 54-cidades.sql
-- =====================================================================


-- >>>>>>>>>> 39-ata-do-sorteio.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Ata do sorteio (registro para conferência)
-- Rode no SQL Editor, uma vez, DEPOIS do 38-busca-da-vitrine.sql.
--
-- O sorteio continua igual para quem usa: mesmo botão, mesma regra
-- (todo cupom tem a mesma chance; cliente de teste e quem já ganhou
-- nesta edição ficam de fora). A diferença é que cada sorteio passa a
-- gravar uma ata com:
--   - a lista completa dos cupons que concorreram (número e nome);
--   - a impressão digital (SHA-256) dessa lista;
--   - quem sorteou, quando, e o cupom ganhador;
--   - os itens do prêmio naquele momento;
--   - um elo com a ata anterior, para que apagar ou mexer em uma ata
--     apareça na conferência das seguintes.
-- A lista e o ganhador saem da mesma consulta, então o cupom sorteado
-- está sempre dentro da lista gravada.
-- Nenhuma tela ou função do site altera ou apaga uma ata.
-- =====================================================================

create table if not exists sorteio_atas (
  id bigint generated always as identity primary key,
  edicao bigint not null,
  edicao_nome text not null,
  sorteio bigint not null,
  ordem int not null,
  em timestamptz not null default now(),
  por uuid,
  por_email text,
  por_papel text,
  cupons_total int not null,          -- todos os cupons da edição
  fora_ja_ganhou int not null,        -- cupons de quem já tinha ganhado outro prêmio
  fora_teste int not null,            -- cupons de clientes de teste
  participantes int not null,         -- cupons que concorreram
  lista jsonb not null,               -- [{numero, nome}], em ordem de número
  digital_lista text not null,        -- SHA-256 do texto "numero;nome" de cada cupom, um por linha, em ordem de número
  cupom_numero int not null,
  ganhador text not null,
  premios jsonb not null,             -- itens do prêmio na hora do sorteio
  digital_anterior text,              -- digital_ata da ata anterior
  digital_ata text not null);         -- SHA-256 de: anterior|edição|ordem|data e hora|digital_lista|cupom
create index if not exists sorteio_atas_sorteio on sorteio_atas (sorteio);
alter table sorteio_atas enable row level security;
revoke all on sorteio_atas from anon, authenticated;

create or replace function public.sortear(p_sorteio bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e edicoes%rowtype; s sorteios%rowtype; v_c bigint; v_lista jsonb; v_txt text; v_n int;
        v_tot int; v_ja int; v_teste int; v_dig text; v_ant text; v_num int; v_nome text; v_em timestamptz := clock_timestamp();
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  select * into e from edicoes where atual;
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
end $$;

-- a ata de um prêmio (só o administrador; a entidade continua vendo apenas prêmios, total de cupons e ganhador)
create or replace function public.adm_sorteio_ata(p_sorteio bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a sorteio_atas%rowtype;
begin
  perform _so_adm();
  select * into a from sorteio_atas where sorteio = p_sorteio order by id desc limit 1;
  if not found then return null; end if;
  return to_jsonb(a) - 'por' || jsonb_build_object(
    'em_utc', to_char(a.em at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
    'atas_do_premio', (select count(*) from sorteio_atas where sorteio = p_sorteio),
    'vigente', exists (select 1 from sorteios s join cupons q on q.id = s.cupom where s.id = a.sorteio and q.numero = a.cupom_numero));
end $$;

revoke execute on function public.adm_sorteio_ata(bigint) from public, anon, authenticated;
grant execute on function public.adm_sorteio_ata(bigint) to authenticated;


-- >>>>>>>>>> 40-reservas.sql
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


-- >>>>>>>>>> 41-meus-dados-com-aprovacao.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · "Meus dados" da loja: editável, com aprovação
-- Rode no SQL Editor, uma vez, DEPOIS do 40-reservas.sql.
--
-- A loja pede para mudar nome, CNPJ, responsável ou e-mail. Nada muda
-- na hora: o pedido fica guardado e só vale depois que a organização
-- aceitar. Enquanto isso a loja continua funcionando com os dados atuais
-- (inclusive o CNPJ de acesso).
-- Cria uma tabela nova e funções novas; a única função que já existia e
-- muda é loja_meus_dados, que passa a informar também o pedido em aberto.
-- Carimbos, sorteio e passaporte não são tocados.
-- =====================================================================

create table if not exists loja_alteracoes (
  loja uuid primary key references lojas(id) on delete cascade,     -- um pedido por loja; pedir de novo substitui
  nome text not null, cnpj text not null, responsavel text not null, email text not null,
  pedido_em timestamptz not null default now(),
  recusado_em timestamptz);                                          -- preenchido quando a organização não aceita
alter table loja_alteracoes enable row level security;
revoke all on loja_alteracoes from anon, authenticated;

create or replace function public.loja_meus_dados(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object(
    'nome', l.nome, 'codigo', l.codigo, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email,
    'contato', l.contato, 'endereco', l.endereco, 'horario', l.horario, 'no_mapa', l.lat is not null, 'situacao', l.situacao,
    'cadastro_em', l.criado_em, 'termo_versao', l.termo_versao, 'termo_em', l.termo_em,
    'liquida_termo_versao', l.liquida_termo_versao, 'liquida_termo_em', l.liquida_termo_em,
    'pedido', (select jsonb_build_object('nome', a.nome, 'cnpj', a.cnpj, 'responsavel', a.responsavel, 'email', a.email, 'em', a.pedido_em, 'recusado_em', a.recusado_em)
               from loja_alteracoes a where a.loja = l.id));
end $$;

create or replace function public.loja_dados_pedir(p_token text, p_nome text, p_cnpj text, p_responsavel text, p_email text) returns text
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
        v_nome text := trim(regexp_replace(coalesce(p_nome, ''), '\s+', ' ', 'g')); v_cnpj text := _cnpj(p_cnpj);
        v_resp text := trim(regexp_replace(coalesce(p_responsavel, ''), '\s+', ' ', 'g')); v_mail text := lower(trim(coalesce(p_email, '')));
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  if length(v_nome) < 3 or length(v_nome) > 80 then raise exception 'Informe o nome da loja (até 80 letras).'; end if;
  if length(v_cnpj) <> 14 then raise exception 'O CNPJ precisa ter 14 caracteres.'; end if;
  if v_cnpj <> coalesce(l.cnpj, '') and not l.demo and not _cnpj_valido(v_cnpj) then raise exception 'CNPJ inválido. Confira os 14 caracteres e tente de novo.'; end if;
  if length(v_resp) < 3 or length(v_resp) > 80 then raise exception 'Informe o responsável.'; end if;
  if v_mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' or length(v_mail) > 120 then raise exception 'Informe um e-mail de contato válido.'; end if;
  if exists (select 1 from lojas where cnpj = v_cnpj and id <> l.id) then raise exception 'Este CNPJ já está em outra loja do Circuito.'; end if;
  if v_nome = l.nome and v_cnpj = coalesce(l.cnpj, '') and v_resp = coalesce(l.responsavel, '') and v_mail = coalesce(l.email, '') then
    delete from loja_alteracoes where loja = l.id;
    raise exception 'Nada foi alterado.';
  end if;
  insert into loja_alteracoes (loja, nome, cnpj, responsavel, email) values (l.id, v_nome, v_cnpj, v_resp, v_mail)
  on conflict (loja) do update set nome = excluded.nome, cnpj = excluded.cnpj, responsavel = excluded.responsavel, email = excluded.email, pedido_em = now(), recusado_em = null;
  return 'pedido';
end $$;

create or replace function public.loja_dados_pedido_cancelar(p_token text) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  delete from loja_alteracoes where loja = l.id;
end $$;

-- ---------- organização ----------
create or replace function public.adm_dados_pedidos() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('loja', l.id, 'codigo', l.codigo, 'em', a.pedido_em,
      'atual', jsonb_build_object('nome', l.nome, 'cnpj', l.cnpj, 'responsavel', l.responsavel, 'email', l.email),
      'novo', jsonb_build_object('nome', a.nome, 'cnpj', a.cnpj, 'responsavel', a.responsavel, 'email', a.email)) order by a.pedido_em)
    from loja_alteracoes a join lojas l on l.id = a.loja where a.recusado_em is null), '[]'::jsonb);
end $$;

create or replace function public.adm_dados_pedido(p_loja uuid, p_aceitar boolean) returns void
language plpgsql security definer set search_path = public as $$
declare a loja_alteracoes%rowtype;
begin
  perform _so_adm();
  select * into a from loja_alteracoes where loja = p_loja and recusado_em is null;
  if not found then raise exception 'Este pedido não está mais em aberto.'; end if;
  if not p_aceitar then update loja_alteracoes set recusado_em = now() where loja = p_loja; return; end if;
  if exists (select 1 from lojas where cnpj = a.cnpj and id <> p_loja) then raise exception 'Este CNPJ já está em outra loja do Circuito.'; end if;
  update lojas set cnpj = a.cnpj where id = p_loja and cnpj is distinct from a.cnpj;
  update lojas set nome = a.nome, responsavel = a.responsavel, email = a.email,
    sigla = upper(case when position(' ' in a.nome) > 0 then left(a.nome, 1) || substr(a.nome, position(' ' in a.nome) + 1, 1) else left(a.nome, 2) end)
  where id = p_loja;
  delete from loja_alteracoes where loja = p_loja;
end $$;

revoke execute on function public.loja_meus_dados(text), public.loja_dados_pedir(text, text, text, text, text), public.loja_dados_pedido_cancelar(text),
  public.adm_dados_pedidos(), public.adm_dados_pedido(uuid, boolean) from public, anon, authenticated;
grant execute on function public.loja_meus_dados(text), public.loja_dados_pedir(text, text, text, text, text), public.loja_dados_pedido_cancelar(text) to anon, authenticated;
grant execute on function public.adm_dados_pedidos(), public.adm_dados_pedido(uuid, boolean) to authenticated;


-- >>>>>>>>>> 42-resultados.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Resultados da edição (análises para a organização)
-- Rode no SQL Editor, uma vez, DEPOIS do 41-meus-dados-com-aprovacao.sql.
--
-- Uma função nova, só de leitura, que resume a edição atual com o que o
-- sistema já guarda: carimbos, cadastros, cupons e lojas. Não cria tabela,
-- não muda nenhuma função existente e não pede nada novo no balcão.
-- Cadastros e lojas de teste ficam fora da conta. Só a organização acessa.
-- =====================================================================

create or replace function public.adm_resultados() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint; r jsonb;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;

  with base as (            -- carimbos da edição, sem testes, no horário de Brasília
    select k.cliente, k.loja, k.tipo, (k.criado_em at time zone 'America/Sao_Paulo') as t, coalesce(c.pais, 'BR') as pais
    from carimbos k join clientes c on c.id = k.cliente join lojas l on l.id = k.loja
    where k.edicao = v_ed and not c.teste and not l.teste),
  cli as (select * from clientes where not teste),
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
          join lojas la on la.id = x.loja join lojas lb on lb.id = y.loja
        group by la.nome, lb.nome having count(*) >= 2 order by n desc, la.nome, lb.nome limit 12) q), '[]'::jsonb)
  ) into r;
  return r;
end $$;

revoke execute on function public.adm_resultados() from public, anon, authenticated;
grant execute on function public.adm_resultados() to authenticated;


-- >>>>>>>>>> 43-protecao-dos-carimbos.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Proteção contra pedido de carimbo sem ir à loja
-- Rode no SQL Editor, uma vez, DEPOIS do 42-resultados.sql.
--
-- Um teste mostrou que, com o código do cartaz, alguém podia pedir carimbo
-- em todas as lojas em menos de um segundo, sem sair de casa, e ficar 20
-- minutos na tela de cada lojista esperando uma confirmação distraída.
-- Este script:
--   A) põe um freio no pedido: 60 segundos entre lojas diferentes e no
--      máximo 20 lojas por hora, por passaporte;
--   B) faz o pedido valer 5 minutos (eram 20): pedido velho some sozinho;
--   C) cria dois alertas para a organização: quem pede carimbo em muitas
--      lojas em pouco tempo e quem pede em várias lojas sem ser confirmado.
-- Quem está de fato na loja não percebe diferença. Nada muda na confirmação
-- pelo lojista, nos cupons nem no sorteio.
-- =====================================================================

-- registro dos pedidos (as "leituras" somem ao confirmar; este registro fica para o freio e para os alertas)
create table if not exists leitura_log (
  id bigint generated always as identity primary key,
  edicao bigint not null, cliente uuid not null references clientes(id) on delete cascade, loja uuid not null references lojas(id) on delete cascade,
  criado_em timestamptz not null default now());
create index if not exists leitura_log_cliente on leitura_log (cliente, criado_em);
alter table leitura_log enable row level security;
revoke all on leitura_log from anon, authenticated;

-- ---------- A) freio no pedido ----------
create or replace function public.pedir_carimbo(p_token text, p_codigo text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype; l lojas%rowtype; n int; v_ult timestamptz; v_falta int;
begin
  if c.teste then raise exception 'Este passaporte é de teste: ele não carimba no Circuito.'; end if;
  select * into e from edicoes where atual;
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
end $$;
revoke execute on function public.pedir_carimbo(text, text) from public, anon, authenticated;
grant execute on function public.pedir_carimbo(text, text) to anon, authenticated;

-- ---------- B) o pedido vale 5 minutos ----------
-- Troca só o prazo dentro das funções que já existem (painel da loja e passaporte), sem reescrevê-las.
do $do$
declare f record; v text;
begin
  for f in select p.oid, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname in ('painel_loja', 'passaporte') and p.prosrc like '%interval ''20 minutes''%' loop
    v := replace(pg_get_functiondef(f.oid), 'interval ''20 minutes''', 'interval ''5 minutes''');
    execute v;
    raise notice 'Prazo do pedido ajustado para 5 minutos em %', f.proname;
  end loop;
end $do$;

-- ---------- C) alertas novos ----------
-- Função separada; adm_alertas passa a somar o resultado dela ao que já mostrava.
create or replace function public._alertas_pedidos(p_edicao bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select
    -- pediu carimbo em 5 ou mais lojas diferentes dentro de 10 minutos
    coalesce((select jsonb_agg(jsonb_build_object('nivel', 'alto', 'titulo', 'Pedidos de carimbo em muitas lojas em pouco tempo',
        'detalhe', c.nome || ' (' || c.whatsapp || '): ' || x.n || ' lojas em 10 minutos, por volta de ' || to_char(x.t at time zone 'America/Sao_Paulo', 'DD/MM HH24:MI') || '.') order by x.n desc)
      from (select a.cliente, max(a.criado_em) t, max(a.n) n from (
              select g.cliente, g.criado_em, (select count(distinct h.loja) from leitura_log h where h.cliente = g.cliente and h.edicao = p_edicao
                      and h.criado_em between g.criado_em - interval '10 minutes' and g.criado_em) n
              from leitura_log g where g.edicao = p_edicao) a where a.n >= 5 group by a.cliente) x
      join clientes c on c.id = x.cliente), '[]'::jsonb)
    ||
    -- pediu em 4 ou mais lojas que nunca confirmaram (sinal de pedido feito de longe)
    coalesce((select jsonb_agg(jsonb_build_object('nivel', 'medio', 'titulo', 'Pediu carimbo em várias lojas sem ser confirmado',
        'detalhe', c.nome || ' (' || c.whatsapp || '): ' || x.n || ' lojas pedidas e não confirmadas.') order by x.n desc)
      from (select g.cliente, count(distinct g.loja) n from leitura_log g
            where g.edicao = p_edicao and g.criado_em < now() - interval '5 minutes'
              and not exists (select 1 from carimbos k where k.edicao = p_edicao and k.cliente = g.cliente and k.loja = g.loja)
            group by g.cliente having count(distinct g.loja) >= 4) x
      join clientes c on c.id = x.cliente), '[]'::jsonb)
$$;
revoke execute on function public._alertas_pedidos(bigint) from public, anon, authenticated;

-- adm_alertas continua como está, só muda de nome para _adm_alertas_base; a nova adm_alertas soma os dois resultados.
-- (Não reescreve o texto da função antiga, então funciona qualquer que seja a versão instalada.)
do $do$
begin
  if to_regprocedure('public._adm_alertas_base()') is null then
    alter function public.adm_alertas() rename to _adm_alertas_base;
    raise notice 'adm_alertas antiga guardada como _adm_alertas_base.';
  else
    raise notice '_adm_alertas_base já existia: nada a renomear.';
  end if;
end $do$;

create or replace function public.adm_alertas() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  return _alertas_pedidos(v_ed) || _adm_alertas_base();
end $$;

revoke execute on function public._adm_alertas_base(), public.adm_alertas() from public, anon, authenticated;
grant execute on function public.adm_alertas() to authenticated;


-- >>>>>>>>>> 44-entidades-no-comprovante.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Nomes das entidades no comprovante do sorteio
-- Rode no SQL Editor, uma vez, DEPOIS do 43-protecao-dos-carimbos.sql.
--
-- O comprovante que a entidade imprime ganha uma linha de assinatura para
-- cada entidade com acesso ao painel (ACISB, Sindilojas...), já com o nome
-- impresso. Para isso o painel precisa saber só os NOMES das entidades.
-- Função nova, só de leitura; não mostra e-mail nem qualquer outro dado.
-- =====================================================================

create or replace function public.entidades_do_sorteio() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if _papel() is null then raise exception 'Esta conta não tem acesso a este painel.'; end if;
  return coalesce((select jsonb_agg(n order by lower(n)) from (
    select distinct trim(entidade) as n from equipe where papel <> 'adm' and coalesce(trim(entidade), '') <> '') x), '[]'::jsonb);
end $$;

revoke execute on function public.entidades_do_sorteio() from public, anon, authenticated;
grant execute on function public.entidades_do_sorteio() to authenticated;


-- >>>>>>>>>> 45-senhas.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Senhas: cada um resolve a sua
-- Rode no SQL Editor, uma vez, DEPOIS do 44-entidades-no-comprovante.sql.
--
--   CLIENTE  esqueceu: redefine sozinho com WhatsApp + CPF (ou DNI).
--            logado:   troca a senha em "Meus dados".
--   LOJA     esqueceu: pede pelo CNPJ; a organização gera uma senha
--                      provisória com um clique e manda para o telefone
--                      cadastrado da loja.
--            logada:   troca a senha em "Meus dados".
--   ENTIDADE a organização troca a senha pelo painel (sem SQL).
--
-- Proteções: 3 tentativas por hora; a resposta não revela se o cadastro
-- existe; trocar a senha encerra as sessões antigas; quem já foi sorteado
-- só redefine com a organização; tudo fica registrado e vira alerta.
-- Só cria tabelas e funções novas; o login e os carimbos não mudam.
-- =====================================================================

create table if not exists senha_tentativas (
  id bigint generated always as identity primary key,
  tipo text not null,                 -- cliente_esqueci · loja_pedido
  chave text not null,                -- WhatsApp ou CNPJ digitado (só números)
  ok boolean not null default false,
  alvo uuid,
  criado_em timestamptz not null default now());
create index if not exists senha_tentativas_chave on senha_tentativas (tipo, chave, criado_em);
alter table senha_tentativas enable row level security;
revoke all on senha_tentativas from anon, authenticated;

create table if not exists loja_senha_pedidos (
  loja uuid primary key references lojas(id) on delete cascade,
  pedido_em timestamptz not null default now());
alter table loja_senha_pedidos enable row level security;
revoke all on loja_senha_pedidos from anon, authenticated;

-- ---------- CLIENTE: esqueci a senha ----------
-- Devolve {token} quando dá certo ou {erro}. Não usa "raise" para que a tentativa fique registrada mesmo quando falha.
create or replace function public.cliente_redefinir_senha(p_whatsapp text, p_doc text, p_senha text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_fone text := _fone(p_whatsapp); v_doc text := regexp_replace(coalesce(p_doc, ''), '[^0-9]', '', 'g');
        c clientes%rowtype; v_sal text := replace(gen_random_uuid()::text, '-', ''); v_ok boolean := false;
begin
  if length(v_fone) < 10 or length(v_doc) < 7 then return jsonb_build_object('erro', 'WhatsApp ou documento não conferem.'); end if;
  if coalesce(p_senha, '') !~ '^[0-9]{6}$' then return jsonb_build_object('erro', 'A senha precisa ter 6 números.'); end if;
  if (select count(*) from senha_tentativas where tipo = 'cliente_esqueci' and chave = v_fone and criado_em > now() - interval '1 hour') >= 3 then
    return jsonb_build_object('erro', 'Muitas tentativas. Tente de novo em uma hora.');
  end if;
  select * into c from clientes where whatsapp = v_fone;
  if found and c.cpf_codigo is not null and not c.teste then
    v_ok := c.cpf_codigo = case when c.pais = 'AR' then _dni_codigo(v_doc) else _cpf_codigo(v_doc) end;
  end if;
  insert into senha_tentativas (tipo, chave, ok, alvo) values ('cliente_esqueci', v_fone, v_ok, case when v_ok then c.id end);
  if not v_ok then return jsonb_build_object('erro', 'WhatsApp ou documento não conferem.'); end if;
  if exists (select 1 from sorteios s join cupons q on q.id = s.cupom where q.cliente = c.id) then
    return jsonb_build_object('erro', 'Por segurança, quem já foi sorteado redefine a senha com a organização do Circuito.');
  end if;
  update clientes set sal = v_sal, senha_hash = _hash(v_sal || p_senha), tentativas = 0, bloqueado_ate = null where id = c.id;
  delete from sessoes_cliente where cliente = c.id;
  return jsonb_build_object('token', _nova_sessao(c.id));
end $$;

-- ---------- CLIENTE e LOJA: trocar a senha estando logado ----------
create or replace function public.cliente_trocar_senha(p_token text, p_atual text, p_nova text) returns void
language plpgsql security definer set search_path = public as $$
declare c clientes%rowtype := _cli(p_token); v_sal text := replace(gen_random_uuid()::text, '-', '');
begin
  if c.senha_hash is distinct from _hash(c.sal || coalesce(p_atual, '')) then raise exception 'A senha atual não confere.'; end if;
  if coalesce(p_nova, '') !~ '^[0-9]{6}$' then raise exception 'A senha nova precisa ter 6 números.'; end if;
  if p_nova = p_atual then raise exception 'A senha nova é igual à atual.'; end if;
  update clientes set sal = v_sal, senha_hash = _hash(v_sal || p_nova), tentativas = 0, bloqueado_ate = null where id = c.id;
  delete from sessoes_cliente where cliente = c.id and token_hash <> _hash(p_token);      -- os outros aparelhos saem; este continua
end $$;

create or replace function public.loja_trocar_senha(p_token text, p_atual text, p_nova text) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_sal text := replace(gen_random_uuid()::text, '-', '');
begin
  if l.senha_hash is distinct from _hash(l.sal || coalesce(p_atual, '')) then raise exception 'A senha atual não confere.'; end if;
  if length(coalesce(p_nova, '')) < 6 or length(p_nova) > 72 then raise exception 'A senha nova precisa ter pelo menos 6 caracteres.'; end if;
  if p_nova = p_atual then raise exception 'A senha nova é igual à atual.'; end if;
  update lojas set sal = v_sal, senha_hash = _hash(v_sal || p_nova), tentativas = 0, bloqueado_ate = null where id = l.id;
  delete from sessoes_loja where loja = l.id and token_hash <> _hash(p_token);
  delete from loja_senha_pedidos where loja = l.id;
end $$;

-- ---------- LOJA: esqueci a senha (pede à organização) ----------
create or replace function public.loja_pedir_senha(p_cnpj text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_cnpj text := _cnpj(p_cnpj); v_id uuid;
begin
  if length(v_cnpj) <> 14 then return jsonb_build_object('erro', 'O CNPJ precisa ter 14 caracteres.'); end if;
  if (select count(*) from senha_tentativas where tipo = 'loja_pedido' and chave = v_cnpj and criado_em > now() - interval '1 hour') >= 3 then
    return jsonb_build_object('erro', 'Pedido já registrado. Aguarde o contato da organização.');
  end if;
  select id into v_id from lojas where cnpj = v_cnpj and cnpj <> '' and situacao <> 'desativada';
  insert into senha_tentativas (tipo, chave, ok, alvo) values ('loja_pedido', v_cnpj, v_id is not null, v_id);
  if v_id is not null then
    insert into loja_senha_pedidos (loja) values (v_id) on conflict (loja) do update set pedido_em = now();
  end if;
  return jsonb_build_object('ok', true);          -- a mesma resposta, exista a loja ou não
end $$;

-- ---------- ORGANIZAÇÃO ----------
create or replace function public.adm_senha_pedidos() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('loja', l.id, 'nome', l.nome, 'codigo', l.codigo, 'responsavel', l.responsavel, 'contato', l.contato, 'em', p.pedido_em) order by p.pedido_em)
    from loja_senha_pedidos p join lojas l on l.id = p.loja), '[]'::jsonb);
end $$;

-- Gera uma senha provisória de 6 números, encerra as sessões da loja e devolve a senha para a organização repassar.
create or replace function public.adm_loja_senha_provisoria(p_loja uuid) returns text
language plpgsql security definer set search_path = public as $$
declare v_sal text := replace(gen_random_uuid()::text, '-', ''); v_senha text;
begin
  perform _so_adm();
  if not exists (select 1 from lojas where id = p_loja and coalesce(cnpj, '') <> '') then raise exception 'Esta loja não tem CNPJ cadastrado.'; end if;
  v_senha := (100000 + ('x' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 7))::bit(28)::int % 900000)::text;      -- 6 números, sem zero na frente
  update lojas set sal = v_sal, senha_hash = _hash(v_sal || v_senha), tentativas = 0, bloqueado_ate = null where id = p_loja;
  delete from sessoes_loja where loja = p_loja;
  delete from loja_senha_pedidos where loja = p_loja;
  return v_senha;
end $$;

create or replace function public.adm_senha_pedido_ignorar(p_loja uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  delete from loja_senha_pedidos where loja = p_loja;
end $$;

-- Troca a senha de um acesso de entidade (usuário de e-mail e senha do Supabase).
create or replace function public.adm_entidade_senha(p_usuario uuid, p_senha text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  perform _so_adm();
  if length(coalesce(p_senha, '')) < 8 or length(p_senha) > 72 then raise exception 'A senha precisa ter de 8 a 72 caracteres.'; end if;
  if not exists (select 1 from equipe where usuario = p_usuario and papel <> 'adm') then raise exception 'Este usuário não é um acesso de entidade.'; end if;
  update auth.users set encrypted_password = crypt(p_senha, gen_salt('bf')) where id = p_usuario;
  if not found then raise exception 'Usuário não encontrado.'; end if;
end $$;

-- ---------- alertas ----------
create or replace function public._alertas_senhas() returns jsonb
language sql stable security definer set search_path = public as $$
  select
    coalesce((select jsonb_agg(jsonb_build_object('nivel', 'medio', 'titulo', 'Tentativas de redefinir senha sem sucesso',
        'detalhe', case when x.tipo = 'cliente_esqueci' then 'WhatsApp ' else 'CNPJ ' end || x.chave || ': ' || x.n || ' tentativas erradas nas últimas 24 horas.') order by x.n desc)
      from (select tipo, chave, count(*) n from senha_tentativas where not ok and tipo = 'cliente_esqueci' and criado_em > now() - interval '24 hours' group by tipo, chave having count(*) >= 3) x), '[]'::jsonb)
    ||
    coalesce((select jsonb_agg(jsonb_build_object('nivel', 'medio', 'titulo', 'Senha redefinida mais de uma vez',
        'detalhe', c.nome || ' (' || c.whatsapp || '): ' || x.n || ' redefinições nas últimas 24 horas.') order by x.n desc)
      from (select alvo, count(*) n from senha_tentativas where ok and tipo = 'cliente_esqueci' and criado_em > now() - interval '24 hours' group by alvo having count(*) >= 2) x
      join clientes c on c.id = x.alvo), '[]'::jsonb)
$$;

create or replace function public.adm_alertas() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  return _alertas_pedidos(v_ed) || _alertas_senhas() || _adm_alertas_base();
end $$;

revoke execute on function
  public.cliente_redefinir_senha(text, text, text), public.cliente_trocar_senha(text, text, text), public.loja_trocar_senha(text, text, text), public.loja_pedir_senha(text),
  public.adm_senha_pedidos(), public.adm_loja_senha_provisoria(uuid), public.adm_senha_pedido_ignorar(uuid), public.adm_entidade_senha(uuid, text),
  public._alertas_senhas(), public.adm_alertas()
from public, anon, authenticated;
grant execute on function public.cliente_redefinir_senha(text, text, text), public.cliente_trocar_senha(text, text, text), public.loja_trocar_senha(text, text, text), public.loja_pedir_senha(text) to anon, authenticated;
grant execute on function public.adm_senha_pedidos(), public.adm_loja_senha_provisoria(uuid), public.adm_senha_pedido_ignorar(uuid), public.adm_entidade_senha(uuid, text), public.adm_alertas() to authenticated;


-- >>>>>>>>>> 46-grade-de-tamanhos-e-cores.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Vitrine: grade de tamanhos e cores da oferta
-- Rode no SQL Editor, uma vez, DEPOIS do 45-senhas.sql.
--
-- A loja informa os tamanhos e as cores disponíveis de cada oferta
-- (roupas e calçados, principalmente). O cliente vê a grade na oferta e
-- escolhe tamanho e cor ao reservar.
-- Mexe SÓ na vitrine: uma tabela nova e três funções novas. Nenhuma
-- função existente é alterada; nada do Natal é tocado.
-- =====================================================================

create table if not exists oferta_grade (
  oferta bigint primary key references ofertas(id) on delete cascade,
  tamanhos text[] not null default '{}',
  cores text[] not null default '{}');
alter table oferta_grade enable row level security;
revoke all on oferta_grade from anon, authenticated;

-- limpa a lista: tira espaços e repetidos, no máximo 30 itens de até 20 letras, só letras, números e . / - +
create or replace function public._grade_limpa(p text[], p_o_que text) returns text[] language plpgsql immutable as $$
declare v text; r text[] := '{}';
begin
  foreach v in array coalesce(p, '{}') loop
    v := trim(regexp_replace(coalesce(v, ''), '\s+', ' ', 'g'));
    if v = '' or lower(v) = any (select lower(x) from unnest(r) x) then continue; end if;
    if length(v) > 20 then raise exception 'Cada % pode ter até 20 letras: "%".', p_o_que, left(v, 30); end if;
    if v !~ '^[[:alnum:] ./+-]+$' then raise exception 'Use só letras e números em "%".', v; end if;
    r := r || v;
  end loop;
  if coalesce(array_length(r, 1), 0) > 30 then raise exception 'Informe no máximo 30 opções de %.', p_o_que; end if;
  return r;
end $$;

create or replace function public._grade_gravar(p_oferta bigint, p_tamanhos text[], p_cores text[]) returns void language plpgsql as $$
declare t text[] := public._grade_limpa(p_tamanhos, 'tamanho'); c text[] := public._grade_limpa(p_cores, 'cor');
begin
  if t = '{}' and c = '{}' then delete from public.oferta_grade where oferta = p_oferta; return; end if;
  insert into public.oferta_grade (oferta, tamanhos, cores) values (p_oferta, t, c)
  on conflict (oferta) do update set tamanhos = excluded.tamanhos, cores = excluded.cores;
end $$;

create or replace function public.loja_oferta_grade(p_token text, p_oferta bigint, p_tamanhos text[], p_cores text[]) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if not exists (select 1 from ofertas where id = p_oferta and loja = l.id) then raise exception 'Oferta não encontrada.'; end if;
  perform _grade_gravar(p_oferta, p_tamanhos, p_cores);
end $$;

create or replace function public.adm_oferta_grade(p_oferta bigint, p_tamanhos text[], p_cores text[]) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if not exists (select 1 from ofertas where id = p_oferta) then raise exception 'Oferta não encontrada.'; end if;
  perform _grade_gravar(p_oferta, p_tamanhos, p_cores);
end $$;

-- leitura pública: a grade das ofertas pedidas, no formato { "<id>": { tamanhos: [...], cores: [...] } }
create or replace function public.ofertas_grade(p_ids bigint[]) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(g.oferta::text, jsonb_build_object('tamanhos', g.tamanhos, 'cores', g.cores)), '{}'::jsonb)
  from oferta_grade g where g.oferta = any ((coalesce(p_ids, '{}'::bigint[]))[1:60])
$$;

revoke execute on function public._grade_limpa(text[], text), public._grade_gravar(bigint, text[], text[]),
  public.loja_oferta_grade(text, bigint, text[], text[]), public.adm_oferta_grade(bigint, text[], text[]), public.ofertas_grade(bigint[])
from public, anon, authenticated;
grant execute on function public.loja_oferta_grade(text, bigint, text[], text[]), public.ofertas_grade(bigint[]) to anon, authenticated;
grant execute on function public.adm_oferta_grade(bigint, text[], text[]) to authenticated;


-- >>>>>>>>>> 47-equipe-da-loja.sql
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


-- >>>>>>>>>> 48-rodizio-entre-lojas.sql
-- 48 · Rodízio entre lojas na vitrine de ofertas
--
-- O que muda: a ordem padrão da vitrine (sem busca) deixa de ser "maior desconto" e passa a ser um rodízio:
--   1. a lista sai em rodadas, com UMA oferta de cada loja por rodada;
--   2. a ordem das lojas é sorteada a cada visita (o site manda uma semente por visita, e o "Ver mais" continua na mesma ordem);
--   3. dentro da loja, primeiro a oferta de destaque (uma por loja), depois as de maior desconto.
-- O cliente continua podendo escolher maior desconto, menor preço, mais recentes e termina primeiro. Na busca vale a relevância.
-- As ofertas-relâmpago continuam na seção própria, no topo.
--
-- Só mexe na vitrine: nada do Circuito de Natal usa esta função.
-- Pode rodar mais de uma vez. Precisa do script 38 (busca da vitrine) já rodado.
-- Enquanto o site novo não for publicado, nada muda: o site antigo não pede o rodízio e continua vendo "maior desconto".

do $$ begin
  if to_regprocedure('public._liq_pontos(text[], text, text, text)') is null
     or to_regprocedure('public.liquida_vitrine(text, text, text, integer, text, uuid, boolean)') is null then
    raise exception 'Rode antes o script 38-busca-da-vitrine.sql. Nada foi alterado.';
  end if;
end $$;

create or replace function public.liquida_vitrine(p_segmento text, p_busca text, p_ordem text, p_pagina integer, p_token text default null, p_loja uuid default null, p_entrega boolean default false) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c liquida%rowtype; v_quem text := _liq_quem(p_token); v_tam int := 24; v_pag int := greatest(coalesce(p_pagina, 1), 1);
        v_busca text := nullif(trim(coalesce(p_busca, '')), ''); v_so_teste boolean := v_quem = 'teste';
        v_q text[]; v_nq int := 0; v_loja_nome text; v_ofertas jsonb; v_parcial boolean := false; v_sug jsonb := '[]'::jsonb;
        v_ordem text := coalesce(nullif(p_ordem, ''), '');
        v_sem text;                                                    -- semente do sorteio da ordem das lojas (uma por visita)
begin
  select * into c from liquida where id = 1;
  if v_quem is null then
    return jsonb_build_object('fechada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'campanha_ativa', _hoje_br() between c.d1 and c.d2);
  end if;
  if p_loja is not null then
    select nome into v_loja_nome from lojas where id = p_loja and situacao = 'ativa' and (not v_so_teste or demo);
    if v_loja_nome is null then raise exception 'Loja não encontrada na vitrine.'; end if;
  end if;
  if v_busca is not null then v_q := _liq_busca(left(v_busca, 80)); v_nq := cardinality(v_q); if v_nq = 0 then v_busca := null; end if; end if;
  -- Rodízio entre lojas: o site pede 'rodizio:<semente da visita>'. A semente só aceita letras e números.
  if v_ordem like 'rodizio%' then
    v_sem := nullif(left(regexp_replace(substr(v_ordem, 9), '[^0-9A-Za-z]', '', 'g'), 24), '');
    v_ordem := 'rodizio';
  end if;
  if v_ordem not in ('preco', 'recentes', 'termina', 'desconto', 'rodizio') then v_ordem := case when v_busca is null then 'desconto' else 'relevancia' end; end if;
  if v_ordem = 'rodizio' and v_busca is not null then v_ordem := 'relevancia'; end if;           -- na busca vale o que o cliente digitou
  if v_ordem = 'rodizio' and v_sem is null then v_sem := to_char(_hoje_br(), 'YYYYMMDD'); end if;   -- sem semente, o sorteio muda uma vez por dia

  with base as materialized (
    select o as o, l as l, case when v_busca is null then 1000 else _liq_pontos(v_q, o.produto, l.nome, o.segmento) end k
    from ofertas o join lojas l on l.id = o.loja
    where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
      and (p_loja is null or o.loja = p_loja)
      and (p_segmento is null or p_segmento = '' or (p_segmento = '__servicos' and o.tipo = 'servico') or o.segmento = p_segmento)
      and (not coalesce(p_entrega, false) or l.faz_entrega)
  ), achou as (
    select b.*, max(floor(b.k / 1000)) over () mx from base b where b.k >= 1000
  ), vez as (
    -- A vez de cada oferta dentro da sua loja (1ª = a de destaque, depois as de maior desconto) e o lugar da loja no sorteio desta visita.
    select a.*,
        row_number() over (partition by (a.o).loja order by case when (a.o).destaque then 0 else 1 end,
                                                             -(1 - (a.o).preco / nullif((a.o).preco_antes, 0)) nulls last, (a.o).id) vez,
        md5(coalesce(v_sem, '') || (a.o).loja::text) sorte
    from achou a
    where v_busca is null or a.mx < v_nq or floor(a.k / 1000) = v_nq      -- se alguma oferta tem todas as palavras, só elas; senão, as que têm parte
  ), fila as (
    select a.*, row_number() over (order by
        case when v_ordem = 'relevancia' then -a.k end,
        case when v_ordem = 'rodizio' then a.vez end,                     -- rodada: uma oferta de cada loja por vez
        case when v_ordem = 'rodizio' then a.sorte end,                   -- dentro da rodada, as lojas na ordem sorteada
        case v_ordem when 'preco' then (a.o).preco
                     when 'recentes' then -extract(epoch from (a.o).criado_em)
                     when 'termina' then ((a.o).valida_ate - date '2000-01-01')::numeric
                     else -(1 - (a.o).preco / nullif((a.o).preco_antes, 0)) end nulls last,
        case when (a.o).destaque then 0 else 1 end, (a.o).id) rn
    from vez a
  )
  select coalesce(jsonb_agg(_liq_json(f.o, f.l, false) order by f.rn), '[]'::jsonb), coalesce(bool_or(v_busca is not null and f.mx < v_nq), false)
    into v_ofertas, v_parcial
  from (select * from fila order by rn offset (v_pag - 1) * v_tam limit v_tam + 1) f;

  if v_busca is not null and v_pag = 1 and jsonb_array_length(v_ofertas) = 0 then       -- nada encontrado: sugere as de maior desconto
    select coalesce(jsonb_agg(x.j order by x.d, x.id), '[]'::jsonb) into v_sug from (
      select _liq_json(o, l, false) j, o.id, -(1 - o.preco / nullif(o.preco_antes, 0)) d
      from ofertas o join lojas l on l.id = o.loja
      where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
      order by d nulls last, o.id limit 8) x;
  end if;

  return jsonb_build_object(
    'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'previa', not c.publica, 'teste', v_so_teste, 'segmentos', to_jsonb(_liq_segmentos()),
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'campanha_futura', _hoje_br() < c.d1,
    'loja_nome', v_loja_nome,
    'total_ofertas', (select count(*) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'total_lojas', (select count(distinct o.loja) from ofertas o join lojas l on l.id = o.loja where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)),
    'relampago', coalesce((select jsonb_agg(_liq_json(o, l, false) order by o.relampago_fim)
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo) and now() between o.relampago_inicio and o.relampago_fim), '[]'::jsonb),
    -- exemplos para o campo de busca: as primeiras palavras mais comuns nos nomes das ofertas no ar
    'exemplos', coalesce((select jsonb_agg(w order by n desc, w) from (
        select lower(split_part(trim(o.produto), ' ', 1)) w, count(*) n
        from ofertas o join lojas l on l.id = o.loja
        where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo)
        group by 1 having length(lower(split_part(trim(o.produto), ' ', 1))) >= 4 order by n desc, w limit 3) e), '[]'::jsonb),
    'pagina', v_pag, 'ordem', v_ordem, 'busca_parcial', v_parcial, 'sugestoes', v_sug,
    'ofertas', v_ofertas);
end $$;

revoke execute on function public.liquida_vitrine(text, text, text, integer, text, uuid, boolean) from public;
grant execute on function public.liquida_vitrine(text, text, text, integer, text, uuid, boolean) to anon, authenticated;


-- >>>>>>>>>> 49-vendas-da-vitrine.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Vitrine: botão "Vendi" e movimento da vitrine
-- Rode no SQL Editor DEPOIS do 48-rodizio-entre-lojas.sql.
--
-- O que muda:
--   1. a loja registra, em cada oferta, quantas unidades vendeu (botão
--      "Vendi"). O valor é unidades x preço da oferta naquele momento;
--   2. se a oferta tem quantidade informada, ela baixa a cada venda.
--      Ao chegar a zero, a oferta fica "Esgotada" e sai da vitrine até
--      a loja informar a nova quantidade;
--   3. o painel do adm soma o que a vitrine movimentou: vendas
--      informadas pelas lojas + reservas retiradas.
--
-- Mexe SÓ na vitrine. Nada do Circuito de Natal é tocado.
--   - novo: tabela oferta_vendas e as funções loja_vendi,
--     loja_venda_desfazer, loja_vendas, adm_vendas e adm_vendas_zerar;
--   - alterado: só a função _liq_vigente, que ganha uma condição
--     (quantidade zero = fora da vitrine). Oferta sem quantidade
--     informada continua igual.
--
-- Pode rodar mais de uma vez. Precisa dos scripts 40 (reservas) e
-- 47 (equipe da loja) já rodados. Se faltar algo, nada é alterado.
-- Enquanto o site novo não for publicado, nada muda para ninguém.
-- =====================================================================

do $$
declare v_src text;
begin
  if to_regclass('public.reservas') is null or to_regclass('public.funcionarios') is null
     or to_regprocedure('public._func(text)') is null or to_regprocedure('public._loj(text)') is null
     or to_regprocedure('public._liq_pode_loja(public.lojas)') is null or to_regprocedure('public._so_adm()') is null
     or to_regprocedure('public._hoje_br()') is null or to_regprocedure('public._liq_vigente(public.ofertas)') is null then
    raise exception 'Rode antes os scripts 40-reservas.sql e 47-equipe-da-loja.sql. Nada foi alterado.';
  end if;
  -- a única função existente que este script troca: confere se ela está como o esperado antes de mexer
  select prosrc into v_src from pg_proc where oid = to_regprocedure('public._liq_vigente(public.ofertas)');
  if v_src !~ 'o\.situacao\s*=\s*''aprovada''\s+and\s+\(o\.valida_ate is null or o\.valida_ate >= _hoje_br\(\)\)' then
    raise exception 'A função _liq_vigente está diferente do esperado. Nada foi alterado: avise antes de continuar.';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 1. Registro das vendas informadas pela loja
--    Guarda o nome e o preço da oferta no momento: a soma não muda se a
--    oferta for editada ou removida depois.
-- ---------------------------------------------------------------------
create table if not exists public.oferta_vendas (
  id bigint generated always as identity primary key,
  oferta bigint references public.ofertas(id) on delete set null,
  loja uuid not null references public.lojas(id) on delete cascade,
  produto text not null,
  preco numeric(10,2) not null check (preco >= 0),                        -- preço unitário da oferta na hora do registro
  quantidade integer not null check (quantidade between 1 and 999),
  baixou integer not null default 0,                                      -- unidades que saíram da quantidade da oferta (para desfazer)
  funcionario bigint references public.funcionarios(id) on delete set null,   -- quem registrou (nulo = acesso principal da loja)
  criado_em timestamptz not null default now());
create index if not exists oferta_vendas_loja on public.oferta_vendas (loja, criado_em desc);
create index if not exists oferta_vendas_oferta on public.oferta_vendas (oferta);
alter table public.oferta_vendas enable row level security;
revoke all on public.oferta_vendas from anon, authenticated;

-- ---------------------------------------------------------------------
-- 2. Oferta vigente: aprovada, dentro da validade e com estoque.
--    Só entra a última condição. Oferta sem quantidade informada
--    ("enquanto durar") continua vigente como antes.
-- ---------------------------------------------------------------------
create or replace function public._liq_vigente(o public.ofertas) returns boolean
language sql stable as $$ select o.situacao = 'aprovada' and (o.valida_ate is null or o.valida_ate >= _hoje_br()) and (o.quantidade is null or o.quantidade > 0) $$;

-- ---------------------------------------------------------------------
-- 3. A loja registra uma venda
-- ---------------------------------------------------------------------
create or replace function public.loja_vendi(p_token text, p_oferta bigint, p_quantidade integer default 1) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_f bigint := _func(p_token); o ofertas%rowtype;
        v_q int := coalesce(p_quantidade, 1); v_baixou int := 0; v_resta int; v_id bigint;
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  if not _liq_pode_loja(l) then raise exception 'A vitrine ainda não está liberada para a sua loja.'; end if;
  if v_q < 1 or v_q > 999 then raise exception 'Informe de 1 a 999 unidades.'; end if;
  select * into o from ofertas where id = p_oferta and loja = l.id for update;
  if not found then raise exception 'Oferta não encontrada.'; end if;
  if o.situacao <> 'aprovada' then raise exception 'Só dá para registrar venda de oferta que está na vitrine.'; end if;
  if o.preco is null then raise exception 'Esta oferta não tem preço informado: não dá para somar a venda.'; end if;
  if o.quantidade is not null then
    if o.quantidade < 1 then raise exception 'Esta oferta está esgotada. Informe a nova quantidade na oferta antes de registrar outra venda.'; end if;
    if v_q > o.quantidade then
      raise exception 'A oferta tem só % na quantidade informada. Corrija a quantidade da oferta se chegou mais.', o.quantidade || case when o.quantidade = 1 then ' unidade' else ' unidades' end;
    end if;
    v_resta := o.quantidade - v_q; v_baixou := v_q;
    update ofertas set quantidade = v_resta where id = o.id;
  end if;
  insert into oferta_vendas (oferta, loja, produto, preco, quantidade, baixou, funcionario)
  values (o.id, l.id, o.produto, o.preco, v_q, v_baixou, v_f) returning id into v_id;
  return jsonb_build_object('id', v_id, 'quantidade', v_q, 'valor', o.preco * v_q, 'resta', v_resta, 'esgotou', coalesce(v_resta = 0, false));
end $$;

-- A loja desfaz um registro feito por engano (até 7 dias). Devolve as unidades à oferta, se ela ainda existir e tiver quantidade.
create or replace function public.loja_venda_desfazer(p_token text, p_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v oferta_vendas%rowtype; v_q int;
begin
  select * into v from oferta_vendas where id = p_id and loja = l.id for update;
  if not found then raise exception 'Registro de venda não encontrado.'; end if;
  if v.criado_em < now() - interval '7 days' then raise exception 'Só dá para desfazer registro dos últimos 7 dias.'; end if;
  if v.baixou > 0 and v.oferta is not null then
    update ofertas set quantidade = quantidade + v.baixou where id = v.oferta and loja = l.id and quantidade is not null returning quantidade into v_q;
  end if;
  delete from oferta_vendas where id = v.id;
  return jsonb_build_object('quantidade', v_q);                           -- nova quantidade da oferta, quando as unidades foram devolvidas
end $$;

-- O que a loja já registrou: total, soma por oferta e os registros dos últimos 7 dias (para desfazer).
create or replace function public.loja_vendas(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token);
begin
  if not _liq_pode_loja(l) then return jsonb_build_object('liberada', false); end if;
  return jsonb_build_object(
    'liberada', true,
    'total', (select jsonb_build_object('registros', count(*), 'unidades', coalesce(sum(quantidade), 0), 'valor', coalesce(sum(preco * quantidade), 0))
              from oferta_vendas where loja = l.id),
    'ofertas', coalesce((select jsonb_object_agg(x.oferta::text, jsonb_build_object('unidades', x.u, 'valor', x.v))
                 from (select oferta, sum(quantidade) u, sum(preco * quantidade) v from oferta_vendas where loja = l.id and oferta is not null group by oferta) x), '{}'::jsonb),
    'recentes', coalesce((select jsonb_agg(jsonb_build_object('id', v.id, 'oferta', v.oferta, 'produto', v.produto, 'quantidade', v.quantidade,
                   'valor', v.preco * v.quantidade, 'em', v.criado_em, 'por', (select f.apelido from funcionarios f where f.id = v.funcionario)) order by v.criado_em desc, v.id desc)
                 from (select * from oferta_vendas where loja = l.id and criado_em > now() - interval '7 days' order by criado_em desc, id desc limit 40) v), '[]'::jsonb));
end $$;

-- ---------------------------------------------------------------------
-- 4. Painel do adm: quanto a vitrine movimentou
--    vendas informadas pelas lojas (botão "Vendi") + reservas retiradas
-- ---------------------------------------------------------------------
create or replace function public.adm_vendas() returns jsonb
language plpgsql security definer set search_path = public as $$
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
        from (select * from oferta_vendas order by criado_em desc, id desc limit 15) v join lojas l on l.id = v.loja), '[]'::jsonb));
end $$;

-- Apaga os registros de venda (para limpar os testes antes de abrir a vitrine). Não mexe em ofertas nem em reservas.
create or replace function public.adm_vendas_zerar() returns integer
language plpgsql security definer set search_path = public as $$
declare v_n int;
begin
  perform _so_adm();
  with d as (delete from oferta_vendas returning 1) select count(*) into v_n from d;
  return v_n;
end $$;

revoke execute on function
  public.loja_vendi(text, bigint, integer), public.loja_venda_desfazer(text, bigint), public.loja_vendas(text),
  public.adm_vendas(), public.adm_vendas_zerar()
from public, anon, authenticated;
grant execute on function public.loja_vendi(text, bigint, integer), public.loja_venda_desfazer(text, bigint), public.loja_vendas(text) to anon, authenticated;
grant execute on function public.adm_vendas(), public.adm_vendas_zerar() to authenticated;


-- >>>>>>>>>> 50-arquivo-de-reservas.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Vitrine: arquivo de reservas no painel do adm
-- Rode no SQL Editor DEPOIS do 40-reservas.sql (antes ou depois do 49).
--
-- Toda reserva já fica guardada no banco, com o desfecho: nada é
-- apagado. Este script só cria a consulta que o painel do adm usa para
-- mostrar o arquivo das reservas encerradas:
--   - compradas (a loja marcou "o cliente retirou");
--   - canceladas pelo cliente;
--   - não retiradas (a loja marcou "não veio" ou o prazo venceu);
--   - a loja não tinha o produto;
--   - sem resposta da loja no prazo.
-- O arquivo NÃO traz nome nem WhatsApp do cliente: só loja, produto,
-- quantidade, valor, datas e desfecho.
--
-- Mexe SÓ na vitrine: uma função nova (adm_reservas_arquivo). Nenhuma
-- tabela e nenhuma função existente é alterada. Nada do Natal é tocado.
-- Pode rodar mais de uma vez.
-- =====================================================================

do $$ begin
  if to_regclass('public.reservas') is null or to_regprocedure('public._so_adm()') is null then
    raise exception 'Rode antes o script 40-reservas.sql. Nada foi alterado.';
  end if;
end $$;

create or replace function public.adm_reservas_arquivo() returns jsonb
language plpgsql security definer set search_path = public as $$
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
                   join lojas l on l.id = t.loja), '[]'::jsonb)));
end $$;

revoke execute on function public.adm_reservas_arquivo() from public, anon, authenticated;
grant execute on function public.adm_reservas_arquivo() to authenticated;


-- >>>>>>>>>> 51-pedido-de-carimbo-espera-10-minutos.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Pedido de carimbo espera 10 minutos
--
-- O pedido de carimbo que a loja ainda não confirmou passa a esperar
-- 10 minutos (antes: 5) antes de sumir do painel da loja e do
-- passaporte do cliente.
--
-- Troca só esse prazo, dentro das funções passaporte e painel_loja.
-- Antes de mexer, o script confere se as duas funções do banco são
-- exatamente as esperadas. Se alguma estiver diferente, ele para com um
-- aviso e NADA é alterado. Pode rodar mais de uma vez.
-- (Aceita as funções com quebra de linha do Windows ou do Linux: o
-- conteúdo é o mesmo.)
-- Para desfazer, rode o 51-desfazer-voltar-para-5-minutos.sql.
-- =====================================================================

do $$
declare h1 text := md5((select prosrc from pg_proc where oid = to_regprocedure('public.passaporte(text)')));
        h2 text := md5((select prosrc from pg_proc where oid = to_regprocedure('public.painel_loja(text)')));
begin
  if h1 is null or h2 is null
     or h1 not in ('8d91cbdb7a33517763faf24bf745f336', '2cc982148d21152d9e60d01f5046a051', 'fdbcddcf223b8d4a4f9b83083f8db928', '1600f5f86b237eb55e24f5bb15472b30')
     or h2 not in ('e0ee20930a09d07717b7557605cf4136', '6ea4e17905ebb70999b7596f6719dc01', '3ebed5fcf4c0c808bb9fbfdc8889c964', 'eb4e11c4e95cde14301a83ba2dfbdd4f') then
    raise exception 'As funções do banco estão diferentes do esperado (passaporte: %, painel_loja: %). Nada foi alterado: envie esta mensagem antes de continuar.', h1, h2;
  end if;
end $$;

CREATE OR REPLACE FUNCTION public.passaporte(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c clientes%rowtype := _cli(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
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

CREATE OR REPLACE FUNCTION public.painel_loja(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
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



-- >>>>>>>>>> 52-contatos-autorizados.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Lembrete pelo WhatsApp só para quem autorizou
--
-- Cria uma consulta nova para o painel do adm: a lista dos WhatsApp dos
-- clientes que marcaram, no cadastro ou no passaporte, que aceitam
-- receber novidades (cláusula 9 do termo). Com ela, a aba
-- "Participantes" mostra o botão de WhatsApp só ao lado de quem autorizou.
--
-- Só o adm consegue chamar. Não altera nenhuma tabela nem função
-- existente. Pode rodar mais de uma vez.
-- =====================================================================

do $$ begin
  if to_regprocedure('public._so_adm()') is null
     or not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'clientes' and column_name = 'publicidade') then
    raise exception 'Falta a coluna de autorização de novidades ou a função _so_adm. Nada foi alterado.';
  end if;
end $$;

create or replace function public.adm_contatos_autorizados() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(c.whatsapp) from clientes c where c.publicidade and not c.teste), '[]'::jsonb);
end $$;

revoke execute on function public.adm_contatos_autorizados() from public, anon, authenticated;
grant execute on function public.adm_contatos_autorizados() to authenticated;


-- >>>>>>>>>> 53-boletim-da-loja.sql
-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Boletim de participação no painel da loja
--
-- Cria uma consulta nova para o painel da loja: depois que a edição
-- termina, cada loja vê o seu boletim de participação (clientes,
-- visitas, compras, posição) ao lado das médias gerais.
--
-- A loja só recebe os números DELA e médias do Circuito. Não recebe
-- nome nem número de nenhuma outra loja, nem dado de cliente.
--
-- Não altera nenhuma tabela nem função existente. Pode rodar mais de
-- uma vez. Sem este script o painel continua funcionando e mostra só
-- as visitas e as compras da loja.
-- =====================================================================

create or replace function public.loja_boletim(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_ed bigint; r jsonb;
begin
  select id into v_ed from edicoes where atual;

  with base as (            -- carimbos da edição, sem cadastros nem lojas de teste (a mesma conta da aba Resultados)
    select k.cliente, k.loja, k.tipo
    from carimbos k join clientes c on c.id = k.cliente join lojas j on j.id = k.loja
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
end $$;

revoke execute on function public.loja_boletim(text) from public, anon, authenticated;
grant execute on function public.loja_boletim(text) to anon, authenticated;

select 'Boletim da loja instalado.' as resultado;


-- >>>>>>>>>> 54-cidades.sql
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

