# Gera banco/63-zerar-so-em-testes.sql: zerar a edição passa a existir só no ambiente de testes.
import subprocess, re, json, hashlib, shutil, os, sys
DB = sys.argv[1] if len(sys.argv) > 1 else 't62'
P = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def run(db, *a):
    r = subprocess.run(P + ['-d', db] + list(a), capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout
AQUI = os.path.dirname(os.path.abspath(__file__)); BANCO = os.path.join(AQUI, '..', 'banco')
md5 = lambda s: hashlib.md5(s.replace('\r', '').encode()).hexdigest()
f = json.loads(run(DB, '-c', "select json_build_object('d',pg_get_functiondef(p.oid),'s',p.prosrc) from pg_proc p where p.proname='adm_zerar_edicao'"))
a = "  perform _so_plataforma();\n"; assert f['d'].count(a) == 1
d = f['d'].replace(a, a + "  perform _so_testes();          -- no banco real, zerar a edição não existe\n")
m = re.search(r'AS \$function\$(.*)\$function\$\s*$', d, flags=re.S)
SQL = '''-- =====================================================================
-- 63 - ZERAR A EDIÇÃO SÓ NO AMBIENTE DE TESTES
-- Rode DEPOIS do 62.
-- O que faz: a ação "zerar carimbos, cupons e sorteios da edição" passa a
--   ser recusada pelo banco, a não ser que o banco esteja marcado como
--   ambiente de testes. No banco real ela deixa de existir: nem o painel
--   nem alguém com a senha do administrador consegue zerar uma edição.
-- O banco real NÃO deve ser marcado. A marca é feita só na homologação,
--   pelo arquivo homologacao/marcar-ambiente-de-testes.sql.
-- Seguro: confere a função antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  if to_regprocedure('public.adm_plataforma()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 62-visao-geral-da-plataforma.sql.';
  end if;
  select md5(replace(prosrc, E'\\r', '')) into v from pg_proc where proname = 'adm_zerar_edicao';
  if v is null or v not in ('%s', '%s') then
    raise exception 'NADA FOI ALTERADO. A função adm_zerar_edicao está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

create or replace function _so_testes() returns void language plpgsql security definer set search_path = public as $f$
begin
  if not exists (select 1 from segredos where chave = 'ambiente' and valor = 'testes') then
    raise exception 'Esta ação só existe no ambiente de testes. No Circuito real, uma edição não pode ser zerada.';
  end if;
end $f$;
revoke all on function _so_testes() from public, anon, authenticated;

%s;

commit;

select 'Pronto: zerar a edição agora só funciona em banco marcado como ambiente de testes. Este banco está marcado como: '
       || coalesce((select valor from segredos where chave = 'ambiente'), 'REAL (não marcado)') as resultado;
''' % (md5(f['s']), md5(m.group(1)), d.rstrip())
dest = os.path.join(BANCO, '63-zerar-so-em-testes.sql')
open(dest, 'w', encoding='utf-8', newline='\n').write(SQL)
shutil.copy(dest, '/tmp/63.sql'); os.chmod('/tmp/63.sql', 0o644); print('ok')
