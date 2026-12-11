# Gera banco/59-freio-por-conexao.sql: limite de tentativas por conexão (endereço de internet)
# nas entradas, cadastros e pedidos de senha. Soma-se aos limites por conta que já existem.
import subprocess, re, json, hashlib, shutil, os, sys
DB = sys.argv[1] if len(sys.argv) > 1 else 't58'
P = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def run(db, *a):
    r = subprocess.run(P + ['-d', db] + list(a), capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout
AQUI = os.path.dirname(os.path.abspath(__file__)); BANCO = os.path.join(AQUI, '..', 'banco')
M15 = "Muitas tentativas. Aguarde 15 minutos e tente de novo."
M60 = "Muitas tentativas. Tente de novo em uma hora."
RET = "  if not _freio('%s', %d, interval '%s') then return jsonb_build_object('erro', '%s'); end if;\n"
EXC = "  if not _freio('%s', %d, interval '%s') then raise exception '%s'; end if;\n"
FREIOS = {  # nome: linha inserida logo depois do primeiro "begin"
  'entrar_cliente':          RET % ('entrar_cliente', 30, '15 minutes', M15),
  'entrar_loja':             RET % ('entrar_loja', 20, '15 minutes', M15),
  'entrar_funcionario':      RET % ('entrar_funcionario', 20, '15 minutes', M15),
  'cliente_redefinir_senha': RET % ('cliente_redefinir_senha', 10, '1 hour', M60),
  'loja_pedir_senha':        RET % ('loja_pedir_senha', 10, '1 hour', M60),
  'cadastrar_cliente':       EXC % ('cadastrar_cliente', 40, '1 hour', M60),
  'cadastrar_loja':          EXC % ('cadastrar_loja', 10, '1 hour', M60),
}
NOMES = tuple(sorted(FREIOS))
rows = json.loads(run(DB, '-c', "select json_agg(json_build_object('n',p.proname,'a',pg_get_function_identity_arguments(p.oid),'d',pg_get_functiondef(p.oid),'s',p.prosrc)) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in %s" % (NOMES,)))
assert sorted(r['n'] for r in rows) == list(NOMES), [r['n'] for r in rows]
md5 = lambda s: hashlib.md5(s.replace('\r', '').encode()).hexdigest()
guard, corpo = [], []
for f in sorted(rows, key=lambda x: x['n']):
    d = f['d']; a = "\nbegin\n"
    assert d.count(a) == 1, f['n']
    d = d.replace(a, a + FREIOS[f['n']])
    m = re.search(r'AS \$function\$(.*)\$function\$\s*$', d, flags=re.S)
    guard.append((f['n'], f['a'], md5(f['s']), md5(m.group(1)))); corpo.append(d.rstrip() + ';\n')

CAB = '''-- =====================================================================
-- 59 - FREIO POR CONEXÃO (proteção contra abuso)
-- Rode DEPOIS do 58.
-- O que faz: limita quantas vezes a mesma conexão de internet pode tentar
--   entrar, se cadastrar ou pedir senha num intervalo de tempo. Soma-se aos
--   limites por conta que já existiam (5 erros de senha = 15 min de espera).
--     entrar como cliente ........ 30 em 15 min
--     entrar como loja ........... 20 em 15 min
--     entrar como funcionário .... 20 em 15 min
--     cliente esqueci a senha .... 10 por hora
--     loja pede nova senha ....... 10 por hora
--     cadastro de cliente ........ 40 por hora
--     cadastro de loja ........... 10 por hora
-- Os limites são folgados de propósito: várias pessoas podem sair pela
--   mesma conexão (rede do celular, wi-fi da loja).
-- Não guarda o endereço de internet: só um resumo cifrado, apagado em 1 dia.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public.adm_edicao(bigint,text,jsonb)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 58-edicoes-anteriores.sql.';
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

create table if not exists freio_conexao (
  id bigint generated always as identity primary key,
  acao text not null,
  conexao text not null,           -- resumo cifrado do endereço, nunca o endereço
  fonte text not null,             -- de qual cabeçalho veio (para conferência)
  criado_em timestamptz not null default now()
);
create index if not exists freio_conexao_busca on freio_conexao (acao, conexao, criado_em);
alter table freio_conexao enable row level security;
revoke all on freio_conexao from anon, authenticated;

-- Resumo da conexão de quem chamou. Sem cabeçalho (SQL Editor, testes): devolve nulo e não freia.
create or replace function _conexao(out conexao text, out fonte text)
language plpgsql stable security definer set search_path = public as $f$
declare h json; v text; x text[];
begin
  begin h := nullif(current_setting('request.headers', true), '')::json;
  exception when others then h := null; end;
  if h is null then return; end if;
  if nullif(trim(h->>'cf-connecting-ip'), '') is not null then v := trim(h->>'cf-connecting-ip'); fonte := 'cf';
  elsif nullif(trim(h->>'x-real-ip'), '') is not null then v := trim(h->>'x-real-ip'); fonte := 'real';
  elsif nullif(trim(h->>'x-forwarded-for'), '') is not null then
    x := regexp_split_to_array(h->>'x-forwarded-for', '\\s*,\\s*');
    v := x[array_length(x, 1)]; fonte := 'xff';          -- o último foi posto pelo servidor, não pelo navegador
  end if;
  if v is null then fonte := null; return; end if;
  conexao := _hash(coalesce((select valor from segredos where chave = 'cpf_pepper'), '') || '|conexao|' || v);
end $f$;

-- true = pode seguir (e conta a tentativa); false = passou do limite.
create or replace function _freio(p_acao text, p_max int, p_janela interval)
returns boolean language plpgsql security definer set search_path = public as $f$
declare k record;
begin
  select * into k from _conexao();
  if k.conexao is null then return true; end if;
  perform pg_advisory_xact_lock(hashtext('freio:' || p_acao || k.conexao));
  if (select count(*) from freio_conexao where acao = p_acao and conexao = k.conexao and criado_em > now() - p_janela) >= p_max then
    return false;
  end if;
  insert into freio_conexao (acao, conexao, fonte) values (p_acao, k.conexao, k.fonte);
  if random() < 0.02 then delete from freio_conexao where criado_em < now() - interval '1 day'; end if;
  return true;
end $f$;
revoke all on function _conexao(), _freio(text, int, interval) from public, anon, authenticated;

''' % ',\n'.join("    ('%s','%s','%s','%s')" % x for x in guard)
FIM = "\ncommit;\n\nselect 'Pronto: freio por conexão ativo em %d pontos de entrada.' as resultado;\n" % len(guard)
dest = os.path.join(BANCO, '59-freio-por-conexao.sql')
open(dest, 'w', encoding='utf-8', newline='\n').write(CAB + '\n'.join(corpo) + FIM)
shutil.copy(dest, '/tmp/59.sql'); os.chmod('/tmp/59.sql', 0o644)
print('ok', len(guard))
