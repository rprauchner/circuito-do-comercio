# Gera banco/66-liquida-por-cidade.sql: a Liquida passa a ser por cidade (configuração, vitrine, painel) e obedece ao módulo contratado.
import subprocess, re, json, hashlib, shutil, os, sys
DB = sys.argv[1] if len(sys.argv) > 1 else 't65'
P = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def run(db, *a):
    r = subprocess.run(P + ['-d', db] + list(a), capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout
AQUI = os.path.dirname(os.path.abspath(__file__)); BANCO = os.path.join(AQUI, '..', 'banco')
ADM = ("  perform _so_adm();\n", "  perform _so_liquida();\n", 1)
CFG = "  select * into c from liquida where id = 1;\n"
JOIN = "from ofertas o join lojas l on l.id = o.loja"
ABERTA = "(_liq_cfg(_cidade())).publica and _modulo_ok(_cidade(), 'liquida')"
LOJA_DA_OFERTA = ("select * into l from lojas where id = o.loja and situacao = 'ativa' and (v_quem <> 'teste' or demo);",
                  "select * into l from lojas where id = o.loja and cidade = _cidade() and situacao = 'ativa' and (v_quem <> 'teste' or demo);", 1)
TROCAS = {
  # --- configuração por cidade + módulo
  '_liq_pode_loja': [("select l.situacao = 'ativa' and (l.demo or l.liquida_teste or (select todas_lojas from liquida where id = 1))",
                      "select _modulo_ok(l.cidade, 'liquida') and l.situacao = 'ativa' and (l.demo or l.liquida_teste or (_liq_cfg(l.cidade)).todas_lojas)", 1)],
  '_liq_quem': [("select case when (select publica from liquida where id = 1) then 'publico'", "select case when %s then 'publico'" % ABERTA, 1),
                ("when _cli_teste(p_token) then 'teste' end", "when _modulo_ok(_cidade(), 'liquida') and _cli_teste(p_token) then 'teste' end", 1)],
  'liquida_evento': [("if not (select publica from liquida where id = 1) then return; end if;", "if not coalesce(%s, false) then return; end if;" % ABERTA, 1)],
  'loja_liquida': [(CFG, "  c := _liq_cfg(l.cidade);\n", 1)],
  'adm_liquida': [ADM, (CFG, "  c := _liq_cfg(_cidade());\n", 1)],
  'adm_liquida_salvar': [ADM, ("todas_lojas = coalesce(p_todas, false), min_ofertas = p_min where id = 1;\n",
      "todas_lojas = coalesce(p_todas, false), min_ofertas = p_min where cidade = _cidade();\n"
      "  if not found then\n"
      "    insert into liquida (id, cidade, nome, d1, d2, publica, todas_lojas, min_ofertas)\n"
      "    values ((select coalesce(max(id), 0) + 1 from liquida), _cidade(), trim(p_nome), p_d1, p_d2, coalesce(p_publica, false), coalesce(p_todas, false), p_min);\n"
      "  end if;\n", 1)],
  # --- vitrine pública: só as lojas da cidade
  'liquida_vitrine': [(CFG, "  c := _liq_cfg(_cidade());\n", 1), (JOIN, JOIN + " and l.cidade = _cidade()", 6),
                      ("select nome into v_loja_nome from lojas where id = p_loja and situacao = 'ativa'", "select nome into v_loja_nome from lojas where id = p_loja and cidade = _cidade() and situacao = 'ativa'", 1)],
  'liquida_lojas': [("     where l.situacao = 'ativa' and (not v_so_teste or l.demo)), '[]'::jsonb));", "     where l.situacao = 'ativa' and l.cidade = _cidade() and (not v_so_teste or l.demo)), '[]'::jsonb));", 1)],
  'liquida_oferta': [LOJA_DA_OFERTA],
  'liquida_reservar': [LOJA_DA_OFERTA],
  'liquida_favoritas': [("and l.situacao = 'ativa' and (v_quem <> 'teste' or l.demo)), '[]'::jsonb);", "and l.situacao = 'ativa' and l.cidade = _cidade() and (v_quem <> 'teste' or l.demo)), '[]'::jsonb);", 1)],
  # --- painel: módulo contratado + só o que é da cidade
  'adm_loja_liquida': [ADM, ("where id = p_loja;", "where id = p_loja and cidade = _cidade();", 1)],
  'adm_loja_ofertas': [ADM], 'adm_oferta_salvar': [ADM], 'adm_reservas': [ADM], 'adm_reservas_arquivo': [ADM], 'adm_vendas': [ADM],
  'adm_oferta_situacao': [ADM, ("    atualizado_em = now() where id = p_id;", "    atualizado_em = now() where id = p_id and loja in (select zl.id from lojas zl where zl.cidade = _cidade());", 1)],
  'adm_aviso_resolver': [ADM, ("where id = p_id;", "where id = p_id and oferta in (select zo.id from ofertas zo join lojas zl on zl.id = zo.loja where zl.cidade = _cidade());", 1)],
  'adm_oferta_grade': [ADM, ("(select 1 from ofertas where id = p_oferta)", "(select 1 from ofertas zo join lojas zl on zl.id = zo.loja where zo.id = p_oferta and zl.cidade = _cidade())", 1)],
  'adm_oferta_historico': [ADM, ("(p_loja is null or h.loja = p_loja)", "(p_loja is null or h.loja = p_loja) and h.loja in (select zl.id from lojas zl where zl.cidade = _cidade())", 1)],
}
NOMES = tuple(sorted(TROCAS))
rows = json.loads(run(DB, '-c', "select json_agg(json_build_object('n',p.proname,'a',pg_get_function_identity_arguments(p.oid),'d',pg_get_functiondef(p.oid),'s',p.prosrc)) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in %s" % (NOMES,)))
assert sorted(r['n'] for r in rows) == list(NOMES), sorted(set(NOMES) ^ set(r['n'] for r in rows))
md5 = lambda s: hashlib.md5(s.replace('\r', '').encode()).hexdigest()
guard, corpo = [], []
for f in sorted(rows, key=lambda x: x['n']):
    d = f['d']
    for a, b, n in TROCAS[f['n']]:
        assert d.count(a) == n, (f['n'], a[:60], d.count(a)); d = d.replace(a, b)
    assert 'liquida where id = 1' not in d, f['n']
    m = re.search(r'AS \$function\$(.*)\$function\$\s*$', d, flags=re.S)
    guard.append((f['n'], f['a'], md5(f['s']), md5(m.group(1)))); corpo.append(d.rstrip() + ';\n')
resto = run(DB, '-c', "select string_agg(proname, ' ') from pg_proc p join pg_namespace n on n.oid=p.pronamespace where nspname='public' and prosrc ~ 'liquida where id = 1' and proname not in %s" % (NOMES,)).strip()
assert resto == '', resto

CAB = '''-- =====================================================================
-- 66 - LIQUIDA POR CIDADE
-- Rode DEPOIS do 65.
-- O que muda:
--   1. Cada cidade tem a sua própria Liquida: nome, datas, vitrine aberta
--      ou fechada, quais lojas entram. Antes havia uma configuração só.
--      A configuração atual fica sendo a de São Borja.
--   2. A vitrine pública de uma cidade mostra só as lojas e ofertas dela.
--   3. O painel da Liquida só mexe em ofertas, avisos e lojas da própria
--      cidade.
--   4. A Liquida obedece ao módulo contratado (script 65): na cidade sem
--      o módulo, a vitrine fica fechada, as lojas não veem a Liquida e a
--      entidade não abre o painel dela. A plataforma continua enxergando.
-- Em São Borja, com o módulo contratado, nada muda.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public._modulo_ok(text,text)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 65-modulos-por-cidade.sql.';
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

-- ---------- a configuração da Liquida passa a ter cidade ----------
alter table liquida add column if not exists cidade text references cidades(id);
alter table liquida drop constraint if exists liquida_id_check;
alter table liquida alter column id drop default;
update liquida set cidade = 'sao-borja' where cidade is null and id = 1;
create unique index if not exists liquida_uma_por_cidade on liquida (cidade);

-- a configuração de uma cidade; se ela ainda não tem, devolve uma fechada (nada é gravado)
create or replace function _liq_cfg(p_cidade text) returns liquida language plpgsql stable security definer set search_path = public as $f$
declare c liquida;
begin
  select * into c from liquida where cidade = p_cidade;
  if not found then
    c.id := 0; c.cidade := p_cidade;
    c.nome := 'Liquida ' || coalesce((select nome from cidades where id = p_cidade), '');
    c.d1 := _hoje_br() + 30; c.d2 := _hoje_br() + 35; c.publica := false; c.todas_lojas := false; c.min_ofertas := 5;
  end if;
  return c;
end $f$;

-- painel da Liquida: administração da cidade, e só com o módulo contratado (a plataforma sempre passa)
create or replace function _so_liquida() returns void language plpgsql security definer set search_path = public as $f$
begin
  perform _so_adm();
  if _papel() <> 'adm' and not _modulo_ok(_cidade(), 'liquida') then
    raise exception 'A Liquida não está contratada para esta cidade. Fale com a administração do Circuito.';
  end if;
end $f$;
revoke all on function _liq_cfg(text), _so_liquida() from public, anon, authenticated;

''' % ',\n'.join("    ('%s','%s','%s','%s')" % x for x in guard)
FIM = "\ncommit;\n\nselect 'Pronto: Liquida por cidade. Cidades com Liquida configurada: ' || coalesce((select string_agg(cidade, ', ') from liquida), 'nenhuma') as resultado;\n"
dest = os.path.join(BANCO, '66-liquida-por-cidade.sql')
open(dest, 'w', encoding='utf-8', newline='\n').write(CAB + '\n'.join(corpo) + FIM)
shutil.copy(dest, '/tmp/66.sql'); os.chmod('/tmp/66.sql', 0o644); print('ok', len(guard))
