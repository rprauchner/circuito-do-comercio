# Monta banco/85-vantagem-da-vitrine.sql.
# As três funções que mudam (_liq_json, _reserva_json, loja_liquida) saem do banco de teste (tbase) com uma troca cada;
# o script confere o md5 de cada uma antes de substituir.
import os, subprocess, hashlib
R = os.path.dirname(os.path.abspath(__file__))
VANTAGENS = ['Brinde na retirada', 'Embrulho para presente', 'Entrega grátis na cidade', 'Parcelamento sem juros', 'Ajuste ou montagem grátis', 'Troca facilitada']
assert len(set(VANTAGENS)) == len(VANTAGENS) and not any("'" in v or len(v) > 30 for v in VANTAGENS)
def psql(q): return subprocess.run(['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-qAt', 'tbase', '-c', q], capture_output=True, text=True, check=True).stdout
def md5(s): return hashlib.md5(s.replace('\r', '').encode()).hexdigest()
TROCAS = [
  ('_liq_json', 'o ofertas, l lojas, p_fotos boolean', '54e4349ca63325e4a88c0621dc2404f3',
   "'entrega', l.faz_entrega,", "'entrega', l.faz_entrega, 'vantagem', l.vantagem,"),
  ('_reserva_json', 'r reservas, l lojas, p_loja boolean', '90df37e72848d2cfef29cd36e2c79c99',
   "'encerrado_em', r.encerrado_em)", "'encerrado_em', r.encerrado_em, 'vantagem', r.vantagem)"),
  ('loja_liquida', 'p_token text', 'c47e481bd29d56ebff719ba5fbea2683',
   "'segmentos', to_jsonb(_liq_segmentos()),", "'segmentos', to_jsonb(_liq_segmentos()),\n    'vantagem', l.vantagem, 'vantagens', to_jsonb(_liq_vantagens()),      -- a vantagem que a loja oferece a quem reserva e as opções da lista"),
]
conf = ''; corpo = ''
for nome, args, antes, de, para in TROCAS:
    src = psql("select prosrc from pg_proc where proname='%s'" % nome); assert src.endswith('\n'); src = src[:-1]      # o psql põe uma quebra de linha no fim: tira só ela
    assert md5(src) == antes, (nome, md5(src)); assert src.count(de) == 1, (nome, src.count(de))
    novo = src.replace(de, para)
    cab = psql("select pg_get_functiondef(oid) from pg_proc where proname='%s'" % nome); cab = cab[:cab.index('AS $function$')]
    conf += '''  select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '%s' and pg_get_function_identity_arguments(p.oid) = '%s';
  if v is null or v not in ('%s', '%s') then
    raise exception 'NADA FOI ALTERADO. A função %s está diferente do esperado. Avise antes de seguir.';
  end if;
''' % (nome, args, antes, md5(novo), nome)
    corpo += '%sAS $function$%s$function$;\n\n' % (cab, novo)
lista = ', '.join("'%s'" % v for v in VANTAGENS)
s = '''-- =====================================================================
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
%send $conf$;

-- 1. onde a vantagem fica guardada
alter table public.lojas add column if not exists vantagem text;
alter table public.reservas add column if not exists vantagem text;

-- 2. as opções da lista (só estas são aceitas)
create or replace function public._liq_vantagens() returns text[] language sql immutable as $f$
  select array[%s]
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
declare l lojas%%rowtype := _loj(p_token); v text := nullif(trim(coalesce(p_vantagem, '')), '');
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
%s
commit;
select 'Pronto: as lojas já podem escolher a vantagem de quem reserva.' as resultado,
       array_to_string(public._liq_vantagens(), ' | ') as opcoes;
''' % (conf, lista, corpo.rstrip('\n') + '\n')
open(os.path.join(R, '..', '..', 'banco', '85-vantagem-da-vitrine.sql'), 'w', encoding='utf-8', newline='\n').write(s)
print('ok', len(s))
