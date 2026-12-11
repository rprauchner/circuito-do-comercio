# Gera banco/61-entidade-organizadora.sql: a entidade passa a ser a organizadora da cidade (painel completo
# da cidade + sorteio), com cadastro formal, licença e suspensão; e os dados pessoais de quem aceitou o
# termo antigo ficam reservados à plataforma.
import subprocess, re, json, hashlib, shutil, os, sys
DB = sys.argv[1] if len(sys.argv) > 1 else 't60'
P = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def run(db, *a):
    r = subprocess.run(P + ['-d', db] + list(a), capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout
AQUI = os.path.dirname(os.path.abspath(__file__)); BANCO = os.path.join(AQUI, '..', 'banco')
N = "_v_nome(c.nome, c.termo_versao)"; F = "_v_fone(c.whatsapp, c.termo_versao)"
TROCAS = {  # nome: [(antes, depois, quantas vezes)]
  '_papel': [("  if not found then return null; end if;\n",
              "  if not found then return null; end if;\n"
              "  if q.papel <> 'adm' and exists (select 1 from entidades z where z.cidade = q.cidade and z.situacao = 'suspensa') then\n"
              "    raise exception 'O acesso desta entidade está suspenso. Fale com a administração do Circuito.';\n"
              "  end if;\n", 1)],
  'adm_nova_edicao': [("  perform _so_plataforma();\n", "  perform _so_adm();          -- a entidade organizadora cria as edições da sua cidade\n", 1)],
  'adm_regras': [("  perform _so_plataforma();\n", "  perform _so_adm();          -- a entidade organizadora define as regras da sua cidade\n", 1)],
  'painel_adm': [("jsonb_build_object('nome', c.nome, 'whatsapp', c.whatsapp, 'termo_em', c.termo_em,", "jsonb_build_object('nome', %s, 'whatsapp', %s, 'termo_em', c.termo_em," % (N, F), 1),
                 ("jsonb_build_object('numero', q.numero, 'nome', c.nome, 'whatsapp', c.whatsapp, 'em', q.criado_em)", "jsonb_build_object('numero', q.numero, 'nome', %s, 'whatsapp', %s, 'em', q.criado_em)" % (N, F), 1)],
  '_sorteios_json': [("'nome', c.nome, 'whatsapp', c.whatsapp,", "'nome', c.nome, 'whatsapp', %s," % F, 1)],     # o nome do contemplado segue visível
  'adm_crm': [("      select c.id, c.nome, c.whatsapp, c.criado_em, c.termo_em,", "      select c.id, %s nome, %s whatsapp, c.criado_em, c.termo_em," % (N, F), 1),
              ("             or c.nome ilike '%' || p_busca || '%'\n", "             or (_pessoa_ok(c.termo_versao) and c.nome ilike '%' || p_busca || '%')\n", 1),
              (">= 3 and c.whatsapp like", ">= 3 and _pessoa_ok(c.termo_versao) and c.whatsapp like", 1)],
  'adm_carimbos': [("'cliente', c.nome, 'whatsapp', c.whatsapp,", "'cliente', %s, 'whatsapp', %s," % (N, F), 1),
                   ("or c.nome ilike '%' || p_busca || '%')", "or (_pessoa_ok(c.termo_versao) and c.nome ilike '%' || p_busca || '%'))", 1)],
  'adm_contatos_autorizados': [("where c.publicidade and not c.teste", "where c.publicidade and _pessoa_ok(c.termo_versao) and not c.teste", 1)],
  '_adm_alertas_base': [("c.nome || ' (' || c.whatsapp || ')", "%s || ' (' || coalesce(%s, 'contato reservado') || ')" % (N, F), 2)],
}
NOMES = tuple(sorted(TROCAS))
rows = json.loads(run(DB, '-c', "select json_agg(json_build_object('n',p.proname,'a',pg_get_function_identity_arguments(p.oid),'d',pg_get_functiondef(p.oid),'s',p.prosrc)) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in %s" % (NOMES,)))
assert sorted(r['n'] for r in rows) == list(NOMES), [r['n'] for r in rows]
md5 = lambda s: hashlib.md5(s.replace('\r', '').encode()).hexdigest()
guard, corpo = [], []
for f in sorted(rows, key=lambda x: x['n']):
    d = f['d']
    for a, b, n in TROCAS[f['n']]:
        assert d.count(a) == n, (f['n'], a[:50], d.count(a)); d = d.replace(a, b)
    m = re.search(r'AS \$function\$(.*)\$function\$\s*$', d, flags=re.S)
    guard.append((f['n'], f['a'], md5(f['s']), md5(m.group(1)))); corpo.append(d.rstrip() + ';\n')

CAB = '''-- =====================================================================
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
%s
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%%. Avise antes de seguir.', ruins; end if;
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

''' % ',\n'.join("    ('%s','%s','%s','%s')" % x for x in guard)

FUN = '''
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
  if v_mail !~ '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$' then raise exception 'Informe o e-mail institucional.'; end if;
  if length(v_rn) < 5 or position(' ' in v_rn) = 0 then raise exception 'Informe o nome completo do representante legal.'; end if;
  if length(v_rc) < 3 then raise exception 'Informe o cargo do representante legal.'; end if;
  if length(v_rw) < 10 then raise exception 'Informe o WhatsApp do representante legal, com DDD.'; end if;
  if v_rm !~ '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$' then raise exception 'Informe o e-mail do representante legal.'; end if;
  if v_logo is not null and (v_logo not like 'data:image/%%' or length(v_logo) > 80000) then raise exception 'Logotipo inválido ou grande demais.'; end if;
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
'''.replace('%%', '%')
FIM = "\ncommit;\n\nselect 'Pronto: entidade organizadora por cidade, com cadastro, licença e suspensão.' as resultado;\n"
dest = os.path.join(BANCO, '61-entidade-organizadora.sql')
open(dest, 'w', encoding='utf-8', newline='\n').write(CAB + '\n'.join(corpo) + FUN + FIM)
shutil.copy(dest, '/tmp/61.sql'); os.chmod('/tmp/61.sql', 0o644)
print('ok', len(guard))
