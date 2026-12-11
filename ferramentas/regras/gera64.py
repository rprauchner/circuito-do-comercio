# Gera banco/64-limpeza-da-liquida-so-em-testes.sql
import subprocess, re, json, hashlib, shutil, os, sys
DB = sys.argv[1] if len(sys.argv) > 1 else 't63'
P = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def run(db, *a):
    r = subprocess.run(P + ['-d', db] + list(a), capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout
AQUI = os.path.dirname(os.path.abspath(__file__)); BANCO = os.path.join(AQUI, '..', 'banco')
md5 = lambda s: hashlib.md5(s.replace('\r', '').encode()).hexdigest()
rows = json.loads(run(DB, '-c', "select json_agg(json_build_object('n',p.proname,'d',pg_get_functiondef(p.oid),'s',p.prosrc)) from pg_proc p where p.proname in ('adm_liquida_zerar','adm_vendas_zerar')"))
assert len(rows) == 2
g, corpo = [], []
for f in sorted(rows, key=lambda x: x['n']):
    a = "  perform _so_adm();\n"; assert f['d'].count(a) == 1
    d = f['d'].replace(a, "  perform _so_plataforma();      -- só a administração da plataforma\n  perform _so_testes();          -- e só no ambiente de testes\n")
    m = re.search(r'AS \$function\$(.*)\$function\$\s*$', d, flags=re.S)
    g.append((f['n'], md5(f['s']), md5(m.group(1)))); corpo.append(d.rstrip() + ';\n')
SQL = '''-- =====================================================================
-- 64 - LIMPEZA DA LIQUIDA SÓ NO AMBIENTE DE TESTES
-- Rode DEPOIS do 63.
-- O que faz: "apagar todas as ofertas" e "apagar os registros de venda"
--   da Liquida passam a ser recusados pelo banco, a não ser que o banco
--   esteja marcado como ambiente de testes, e só para a administração da
--   plataforma. Antes, qualquer pessoa com painel de uma cidade conseguia
--   apagar as ofertas de todas as cidades.
-- Não muda mais nada da Liquida: ofertas, vitrine, vendas e relatórios
--   seguem iguais.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public._so_testes()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 63-zerar-so-em-testes.sql.';
  end if;
  for r in select * from (values
%s
  ) t(nome, antes, depois) loop
    select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p where p.proname = r.nome;
    if v is null or v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%%. Avise antes de seguir.', ruins; end if;
end $conf$;

-- mensagem geral (serve para o Circuito e para a Liquida)
create or replace function _so_testes() returns void language plpgsql security definer set search_path = public as $f$
begin
  if not exists (select 1 from segredos where chave = 'ambiente' and valor = 'testes') then
    raise exception 'Esta limpeza só existe no ambiente de testes. No Circuito real, os dados não podem ser apagados em massa.';
  end if;
end $f$;
revoke all on function _so_testes() from public, anon, authenticated;

%s
commit;

select 'Pronto: as limpezas da Liquida agora só funcionam em banco marcado como ambiente de testes.' as resultado;
''' % (',\n'.join("    ('%s','%s','%s')" % x for x in g), '\n'.join(corpo))
dest = os.path.join(BANCO, '64-limpeza-da-liquida-so-em-testes.sql')
open(dest, 'w', encoding='utf-8', newline='\n').write(SQL); shutil.copy(dest, '/tmp/64.sql'); os.chmod('/tmp/64.sql', 0o644); print('ok')
