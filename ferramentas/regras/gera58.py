# Gera banco/58-edicoes-anteriores.sql: consultar edições encerradas pelo painel (somente leitura).
import subprocess, re, json, hashlib, shutil, os
P = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def run(db, *a):
    r = subprocess.run(P + ['-d', db] + list(a), capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout
AQUI = os.path.dirname(os.path.abspath(__file__)); BANCO = os.path.join(AQUI, '..', 'banco')
NOMES = ('painel_adm', 'adm_resultados', 'adm_crm', 'adm_carimbos')
rows = json.loads(run('t57', '-c', "select json_agg(json_build_object('n',p.proname,'a',pg_get_function_identity_arguments(p.oid),'d',pg_get_functiondef(p.oid),'s',p.prosrc)) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in %s" % (NOMES,)))
assert sorted(r['n'] for r in rows) == sorted(NOMES)
md5 = lambda s: hashlib.md5(s.replace('\r', '').encode()).hexdigest()
def troca(d, a, b):
    assert d.count(a) == 1, (d.count(a), a[:60]); return d.replace(a, b)
guard, corpo = [], []
for f in sorted(rows, key=lambda x: x['n']):
    d = f['d']
    if f['n'] == 'painel_adm':
        d = troca(d, "  select * into e from edicoes where atual and cidade = _cidade();", "  e := _ed_vista();   -- a edição atual ou, em consulta, uma encerrada")
        d = troca(d, "    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'd1', x.d1, 'd2', x.d2,", "    'anteriores', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'nome', x.nome, 'd1', x.d1, 'd2', x.d2,")
        d = troca(d, "    'aceites', jsonb_build_object(", "    'consulta', coalesce(not e.atual, false),\n    'aceites', jsonb_build_object(")
    else:
        d = troca(d, "  select id into v_ed from edicoes where atual and cidade = _cidade();", "  v_ed := (_ed_vista()).id;   -- a edição atual ou, em consulta, uma encerrada")
    m = re.search(r'AS \$function\$(.*)\$function\$\s*$', d, flags=re.S)
    guard.append((f['n'], f['a'], md5(f['s']), md5(m.group(1)))); corpo.append(d.rstrip() + ';\n')
CAB = '''-- =====================================================================
-- 58 - EDIÇÕES ANTERIORES (consulta pelo painel)
-- Rode DEPOIS do 56 e do 57. O que faz: o painel de administração passa a
--   abrir uma edição encerrada para consulta: resultados, participantes,
--   relatórios, sorteio e ata. É somente leitura: nada da edição encerrada
--   pode ser alterado, e a edição atual não muda.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public.adm_regras(integer, boolean, boolean)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 56-regras-da-edicao.sql.';
  end if;
  for r in select * from (values
%s
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%%. Confira se o 56 e o 57 já foram rodados e avise antes de seguir.', ruins; end if;
end $conf$;

-- a edição que o painel mostra: a atual da cidade ou, durante uma consulta, a encerrada escolhida
create or replace function public._ed_vista() returns public.edicoes
language plpgsql stable security definer set search_path = public as $$
declare e edicoes%%rowtype; v text := nullif(current_setting('circuito.edicao_vista', true), '');
begin
  if v is not null then
    select * into e from edicoes where id = v::bigint and cidade = _cidade();
    if found then return e; end if;
  end if;
  select * into e from edicoes where atual and cidade = _cidade();
  return e;
end $$;
revoke execute on function public._ed_vista() from public, anon, authenticated;

-- porta única da consulta: confere quem chama e a cidade, e devolve a leitura pedida daquela edição
create or replace function public.adm_edicao(p_edicao bigint, p_o_que text, p_args jsonb default '{}'::jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  if not exists (select 1 from edicoes where id = p_edicao and cidade = _cidade()) then raise exception 'Edição não encontrada.'; end if;
  if p_o_que is null or p_o_que not in ('painel', 'resultados', 'crm', 'carimbos') then raise exception 'Consulta desconhecida.'; end if;
  perform set_config('circuito.edicao_vista', p_edicao::text, true);
  p_args := coalesce(p_args, '{}'::jsonb);
  return case p_o_que
    when 'painel' then painel_adm()
    when 'resultados' then adm_resultados()
    when 'crm' then adm_crm(p_args->>'p_busca', p_args->>'p_segmento', (p_args->>'p_loja')::uuid, (p_args->>'p_min')::integer)
    when 'carimbos' then adm_carimbos((p_args->>'p_loja')::uuid, p_args->>'p_tipo', (p_args->>'p_de')::date, (p_args->>'p_ate')::date, p_args->>'p_busca')
  end;
end $$;
revoke execute on function public.adm_edicao(bigint, text, jsonb) from public, anon;
grant execute on function public.adm_edicao(bigint, text, jsonb) to authenticated;

''' % ',\n'.join("    ('%s','%s','%s','%s')" % x for x in guard)
FIM = "\ncommit;\n\nselect 'Pronto: ' || (select count(*) from public.edicoes where not atual) || ' edições encerradas disponíveis para consulta no painel.' as resultado;\n"
dest = os.path.join(BANCO, '58-edicoes-anteriores.sql')
open(dest, 'w', encoding='utf-8', newline='\n').write(CAB + '\n'.join(corpo) + FIM)
shutil.copy(dest, '/tmp/58.sql'); os.chmod('/tmp/58.sql', 0o644); os.chmod(dest, 0o644)
print('ok', [g[0] for g in guard])
