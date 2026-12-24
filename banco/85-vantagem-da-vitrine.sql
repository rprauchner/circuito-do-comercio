-- =====================================================================
-- 85 - VANTAGEM DA VITRINE: "RESERVE E GANHE"
-- Não depende dos scripts 82, 83 e 84 (pode rodar em qualquer ordem).
-- O que faz:
--   * A loja escolhe UMA vantagem para quem reserva pela vitrine e
--     retira na loja, entre opções prontas (brinde, embrulho, entrega
--     grátis, parcelamento sem juros, ajuste ou montagem, troca
--     facilitada). Vale para todas as ofertas dela.
--   * A oferta passa a levar a vantagem da loja, para o site mostrar o
--     selo "Reserve e ganhe".
--   * Cada reserva guarda a vantagem que estava valendo na hora em que
--     foi feita. Se a loja mudar depois, a reserva antiga não muda.
--   * O organizador ganha um resumo: quantas lojas oferecem vantagem e
--     quantas reservas vieram com ela.
-- Nenhuma loja começa com vantagem: nada muda até alguém escolher.
-- Seguro: confere as funções antes; se alguma estiver diferente do
-- esperado, não altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '_liq_json' and pg_get_function_identity_arguments(p.oid) = 'o ofertas, l lojas, p_fotos boolean';
  if v is null or v not in ('54e4349ca63325e4a88c0621dc2404f3', 'ad2696f647e830ec98153cf8680fb4d5') then
    raise exception 'NADA FOI ALTERADO. A função _liq_json está diferente do esperado. Avise antes de seguir.';
  end if;
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '_reserva_json' and pg_get_function_identity_arguments(p.oid) = 'r reservas, l lojas, p_loja boolean';
  if v is null or v not in ('90df37e72848d2cfef29cd36e2c79c99', '5fa0aad21205352667edd3fa769683b7') then
    raise exception 'NADA FOI ALTERADO. A função _reserva_json está diferente do esperado. Avise antes de seguir.';
  end if;
  select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'loja_liquida' and pg_get_function_identity_arguments(p.oid) = 'p_token text';
  if v is null or v not in ('c47e481bd29d56ebff719ba5fbea2683', '56a720f08547e0083c057c8697c855e6') then
    raise exception 'NADA FOI ALTERADO. A função loja_liquida está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

-- 1. onde a vantagem fica guardada
alter table public.lojas add column if not exists vantagem text;
alter table public.reservas add column if not exists vantagem text;

-- 2. as opções da lista (só estas são aceitas)
create or replace function public._liq_vantagens() returns text[] language sql immutable as $f$
  select array['Brinde na retirada', 'Embrulho para presente', 'Entrega grátis na cidade', 'Parcelamento sem juros', 'Ajuste ou montagem grátis', 'Troca facilitada']
$f$;
revoke all on function public._liq_vantagens() from public, anon, authenticated;

-- 3. a reserva guarda a vantagem que a loja oferecia naquele momento
create or replace function public._reserva_vantagem() returns trigger language plpgsql set search_path = public as $f$
begin
  if new.vantagem is null then
    select l.vantagem into new.vantagem from lojas l where l.id = new.loja;
  end if;
  return new;
end $f$;
revoke all on function public._reserva_vantagem() from public, anon, authenticated;
drop trigger if exists reserva_vantagem on public.reservas;
create trigger reserva_vantagem before insert on public.reservas for each row execute function public._reserva_vantagem();

-- 4. a loja escolhe (ou tira) a vantagem, do mesmo jeito que marca "faz entrega"
create or replace function public.loja_vantagem(p_token text, p_vantagem text) returns void
language plpgsql security definer set search_path = public as $f$
declare l lojas%rowtype := _loj(p_token); v text := nullif(trim(coalesce(p_vantagem, '')), '');
begin
  if not _liq_pode_loja(l) then raise exception 'O cadastro de ofertas ainda não está liberado para a sua loja.'; end if;
  if v is not null and not (v = any (_liq_vantagens())) then raise exception 'Escolha uma das vantagens da lista.'; end if;
  update lojas set vantagem = v where id = l.id;
end $f$;
revoke all on function public.loja_vantagem(text, text) from public;
grant execute on function public.loja_vantagem(text, text) to anon, authenticated;

-- 5. resumo para o organizador (só da cidade dele)
create or replace function public.adm_vantagens() returns jsonb
language plpgsql security definer set search_path = public as $f$
begin
  perform _so_liquida();
  return jsonb_build_object(
    'lojas', (select count(*) from lojas l where l.cidade = _cidade() and l.situacao = 'ativa' and l.vantagem is not null
                and exists (select 1 from ofertas o where o.loja = l.id and _liq_vigente(o))),
    'reservas', (select count(*) from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() where r.vantagem is not null),
    'retiradas', (select count(*) from reservas r join lojas l on l.id = r.loja and l.cidade = _cidade() where r.vantagem is not null and r.situacao = 'retirada'));
end $f$;
revoke all on function public.adm_vantagens() from public, anon;
grant execute on function public.adm_vantagens() to authenticated;

-- 6. a oferta, a reserva e o painel da loja passam a levar a vantagem (o resto de cada função é igual)
CREATE OR REPLACE FUNCTION public._liq_json(o ofertas, l lojas, p_fotos boolean)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $function$
  select jsonb_build_object(
    'id', o.id, 'tipo', o.tipo, 'produto', o.produto, 'segmento', o.segmento,
    'preco_antes', o.preco_antes, 'preco', o.preco,
    'desconto', case when o.preco_antes is not null and o.preco is not null then round((1 - o.preco / nullif(o.preco_antes, 0)) * 100) end,
    'pix_desconto', o.pix_desconto, 'valida_ate', o.valida_ate,
    'vencida', o.valida_ate is not null and o.valida_ate < _hoje_br(),
    'pagamento', o.pagamento, 'quantidade', o.quantidade, 'destaque', o.destaque,
    'relampago_inicio', o.relampago_inicio, 'relampago_fim', o.relampago_fim,
    'relampago_agora', o.relampago_inicio is not null and now() between o.relampago_inicio and o.relampago_fim,
    'miniatura', o.miniatura,
    'fotos', case when p_fotos then to_jsonb(o.fotos) else null end,
    'loja', jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo, 'endereco', l.endereco,
                               'horario', l.horario, 'contato', l.contato, 'lat', l.lat, 'lng', l.lng, 'entrega', l.faz_entrega, 'vantagem', l.vantagem,
                               'cnpj', case when p_fotos then l.cnpj end))
$function$;

CREATE OR REPLACE FUNCTION public._reserva_json(r reservas, l lojas, p_loja boolean)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $function$
  select jsonb_build_object('id', r.id, 'codigo', r.codigo, 'oferta', r.oferta, 'produto', r.produto, 'preco', r.preco, 'quantidade', r.quantidade, 'obs', r.obs,
    'situacao', public._reserva_situacao(r), 'motivo', r.motivo, 'em', r.criado_em, 'expira_em', r.expira_em, 'respondido_em', r.respondido_em, 'encerrado_em', r.encerrado_em, 'vantagem', r.vantagem)
    || case when p_loja then jsonb_build_object('nome', r.nome, 'whatsapp', r.whatsapp)
            else jsonb_build_object('chave', r.chave, 'loja', jsonb_build_object('nome', l.nome, 'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'lat', l.lat, 'lng', l.lng)) end
$function$;

CREATE OR REPLACE FUNCTION public.loja_liquida(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare l lojas%rowtype := _loj(p_token); c liquida%rowtype;
begin
  c := _liq_cfg(l.cidade);
  if not _liq_pode_loja(l) then return jsonb_build_object('liberada', false); end if;
  return jsonb_build_object(
    'liberada', true, 'nome', c.nome, 'd1', c.d1, 'd2', c.d2, 'publica', c.publica, 'min_ofertas', c.min_ofertas,
    'campanha_ativa', _hoje_br() between c.d1 and c.d2, 'entrega', l.faz_entrega, 'horario', l.horario,
    'compromisso', l.teste or l.liquida_termo_em is not null, 'compromisso_em', l.liquida_termo_em,
    'segmentos', to_jsonb(_liq_segmentos()),
    'vantagem', l.vantagem, 'vantagens', to_jsonb(_liq_vantagens()),      -- a vantagem que a loja oferece a quem reserva e as opções da lista
    'ofertas', coalesce((select jsonb_agg(_liq_json(o, l, true) || jsonb_build_object('situacao', o.situacao, 'motivo', o.motivo,
                   'ver', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'ver'), 0),
                   'whatsapp', coalesce((select n from oferta_contagem where oferta = o.id and tipo = 'whatsapp'), 0))
                 order by o.criado_em) from ofertas o where o.loja = l.id), '[]'::jsonb));
end $function$;

commit;
select 'Pronto: as lojas já podem escolher a vantagem de quem reserva.' as resultado,
       array_to_string(public._liq_vantagens(), ' | ') as opcoes;
