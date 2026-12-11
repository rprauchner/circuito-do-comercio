# Gera banco/57-isolamento-entre-cidades.sql: funções do adm que recebem um id passam a conferir a cidade.
import subprocess, re, json, hashlib, shutil, os
P = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def run(db, *a):
    r = subprocess.run(P + ['-d', db] + list(a), capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout
AQUI = os.path.dirname(os.path.abspath(__file__)); BANCO = os.path.join(AQUI, '..', 'banco')
LOJA = "  if not exists (select 1 from lojas where id = %s and cidade = _cidade()) then raise exception 'Loja não encontrada.'; end if;\n"
PREMIO = "  if not exists (select 1 from premios zp join edicoes ze on ze.id = zp.edicao where zp.id = p_id and ze.cidade = _cidade()) then raise exception 'Item não encontrado.'; end if;\n"
SORT = "  if not exists (select 1 from sorteios zs join edicoes ze on ze.id = zs.edicao where zs.id = %s and ze.cidade = _cidade()) then return%s; end if;\n"
APOS = {  # linha de conferência logo depois de "perform _so_adm();"
  'adm_conversa': LOJA % 'p_loja', 'adm_experiencia_es_salvar': LOJA % 'p_loja', 'adm_experiencia_remover': LOJA % 'p_loja', 'adm_experiencia_salvar': LOJA % 'p_loja',
  'adm_loja_situacao': LOJA % 'p_id', 'adm_dados_pedido': LOJA % 'p_loja', 'adm_senha_pedido_ignorar': LOJA % 'p_loja',
  'adm_premio_alteracao': PREMIO, 'adm_premio_del': PREMIO,
  'adm_recado_arquivar': "  if not exists (select 1 from recados where id = p_id and cidade = _cidade()) then raise exception 'Recado não encontrado.'; end if;\n",
  'adm_sorteio_ata': SORT % ('p_sorteio', ' null'), 'adm_sorteio_del': SORT % ('p_id', ''),
}
TROCAS = {
  'adm_resultados': [("where l.situacao = 'ativa' and not l.teste group by l.id)", "where l.cidade = _cidade() and l.situacao = 'ativa' and not l.teste group by l.id)")],
  'adm_recados': [("from lojas l join lateral (select * from loja_mensagens m where m.loja = l.id order by m.id desc limit 1) u on true), '[]'::jsonb),",
                   "from lojas l join lateral (select * from loja_mensagens m where m.loja = l.id order by m.id desc limit 1) u on true where l.cidade = _cidade()), '[]'::jsonb),"),
                  ("'novas', (select count(*) from loja_mensagens where de = 'loja' and lida_em is null)",
                   "'novas', (select count(*) from loja_mensagens m join lojas l on l.id = m.loja and l.cidade = _cidade() where m.de = 'loja' and m.lida_em is null)")],
  'adm_recados_novas': [("return (select count(*) from loja_mensagens where de = 'loja' and lida_em is null);",
                         "return (select count(*) from loja_mensagens m join lojas l on l.id = m.loja and l.cidade = _cidade() where m.de = 'loja' and m.lida_em is null);")],
}
NOMES = tuple(sorted(set(APOS) | set(TROCAS)))
rows = json.loads(run('t56', '-c', "select json_agg(json_build_object('n',p.proname,'a',pg_get_function_identity_arguments(p.oid),'d',pg_get_functiondef(p.oid),'s',p.prosrc)) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in %s" % (NOMES,)))
assert sorted(r['n'] for r in rows) == list(NOMES), [r['n'] for r in rows]
md5 = lambda s: hashlib.md5(s.replace('\r', '').encode()).hexdigest()
guard, corpo = [], []
for f in sorted(rows, key=lambda x: x['n']):
    d = f['d']
    if f['n'] in APOS:
        a = "  perform _so_adm();\n"; assert d.count(a) == 1, f['n']; d = d.replace(a, a + APOS[f['n']])
    for a, b in TROCAS.get(f['n'], []):
        assert d.count(a) == 1, (f['n'], a[:50]); d = d.replace(a, b)
    m = re.search(r'AS \$function\$(.*)\$function\$\s*$', d, flags=re.S)
    guard.append((f['n'], f['a'], md5(f['s']), md5(m.group(1)))); corpo.append(d.rstrip() + ';\n')
CAB = '''-- =====================================================================
-- 57 - ISOLAMENTO ENTRE CIDADES (reforço)
-- Rode DEPOIS do 54. Corrige pontos que o 54 deixou passar: funções do
--   painel de administração que recebem o código de uma loja, item, recado
--   ou prêmio passam a conferir se ele é da cidade do painel; a aba
--   Resultados lista só as lojas da cidade; Recados mostra só as conversas
--   das lojas da cidade.
-- Para São Borja, com um único administrador, nada muda na prática.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regclass('public.cidades') is null or to_regprocedure('public._so_plataforma()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 54-cidades.sql.';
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

''' % ',\n'.join("    ('%s','%s','%s','%s')" % x for x in guard)
FIM = "\ncommit;\n\nselect 'Pronto: %d funções do painel agora conferem a cidade.' as resultado;\n" % len(guard)
dest = os.path.join(BANCO, '57-isolamento-entre-cidades.sql')
open(dest, 'w', encoding='utf-8', newline='\n').write(CAB + '\n'.join(corpo) + FIM)
shutil.copy(dest, '/tmp/57.sql'); os.chmod('/tmp/57.sql', 0o644)
print('ok', len(guard))
