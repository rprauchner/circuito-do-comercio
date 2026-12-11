# Gera banco/56-regras-da-edicao.sql (etapa 4: regras por edição).
# Parte das funções como ficam depois do 54 e do 55 (banco t55g, montado a partir do tprod).
import subprocess, re, json, hashlib, shutil, os

P = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def run(db, *a):
    r = subprocess.run(P + ['-d', db] + list(a), capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout

AQUI = os.path.dirname(os.path.abspath(__file__))
BANCO = os.path.join(AQUI, '..', 'banco')
for f in ('54-cidades.sql', '55-cidades-papeis.sql'):
    shutil.copy(os.path.join(BANCO, f), '/tmp/' + f); os.chmod('/tmp/' + f, 0o644)
run('postgres', '-c', 'drop database if exists t55g', '-c', 'create database t55g template tprod')
run('t55g', '-f', '/tmp/54-cidades.sql'); run('t55g', '-f', '/tmp/55-cidades-papeis.sql')

NOMES = ('_cupom', '_ed_json', 'pedir_carimbo', 'confirmar_leitura', 'painel_loja', 'painel_adm', 'adm_nova_edicao')
rows = json.loads(run('t55g', '-c', "select json_agg(json_build_object('n',p.proname,'a',pg_get_function_identity_arguments(p.oid),'d',pg_get_functiondef(p.oid),'s',p.prosrc)) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in %s" % (NOMES,)))
assert sorted(r['n'] for r in rows) == sorted(NOMES), [r['n'] for r in rows]
por = {r['n']: r for r in rows}
md5 = lambda s: hashlib.md5(s.replace('\r', '').encode()).hexdigest()

def troca(d, a, b):
    assert d.count(a) == 1, ('esperava 1 ocorrência', d.count(a), a[:70])
    return d.replace(a, b)

# ---------- funções pequenas, escritas inteiras ----------
CUPOM = '''
declare e edicoes%rowtype; n int; q int;
begin
  select * into e from edicoes where id = p_edicao;
  -- carimbos que contam: todos, ou só os de compra quando a visita não vale carimbo
  select count(*) into n from carimbos where edicao = p_edicao and cliente = p_cliente and (e.visita_vale or tipo = 'compra');
  select count(*) into q from cupons where edicao = p_edicao and cliente = p_cliente;
  if n / e.carimbos_por_cupom > q then
    insert into cupons (edicao, numero, cliente)
    values (p_edicao, (select coalesce(max(numero), 0) + 1 from cupons where edicao = p_edicao), p_cliente);
  end if;
end '''
EDJSON = '''
  select jsonb_build_object('id', e.id, 'nome', e.nome, 'd1', e.d1, 'd2', e.d2, 'modo', e.modo, 'aberta', public._aberta(e),
    'hora_abre', to_char(e.hora_abre, 'HH24:MI'), 'hora_fecha', to_char(e.hora_fecha, 'HH24:MI'),
    'por_cupom', e.carimbos_por_cupom, 'visita_vale', e.visita_vale, 'limite_dia', e.limite_por_dia)
'''
escritas = [
    ('_cupom', "create or replace function public._cupom(p_edicao bigint, p_cliente uuid) returns void\nlanguage plpgsql security definer set search_path = public as $$%s$$;\n", CUPOM,
     "-- A cada N carimbos que contam (N é a regra da edição), gera um cupom numerado."),
    ('_ed_json', "create or replace function public._ed_json(e edicoes) returns jsonb\nlanguage sql stable set search_path = public as $$%s$$;\n", EDJSON,
     "-- a edição que vai para o site, agora com as regras (o passaporte, a loja e o adm leem daqui)"),
]

# ---------- funções grandes: o texto instalado, com as trocas exatas ----------
d = por['pedir_carimbo']['d']
d = troca(d,
  "  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id;\n  if n >= 2 then raise exception 'Você já tem os dois carimbos desta loja.'; end if;",
  "  -- limite por loja: na edição inteira ou, se a regra da edição disser, por dia\n"
  "  select count(*) into n from carimbos where edicao = e.id and cliente = c.id and loja = l.id and periodo = _periodo(e);\n"
  "  if n >= 2 then\n"
  "    raise exception '%', case when e.visita_vale then 'Você já tem os dois carimbos desta loja' else 'Você já tem o carimbo desta loja' end\n"
  "                      || case when e.limite_por_dia then ' hoje.' else '.' end;\n"
  "  end if;")
por['pedir_carimbo']['novo'] = d

d = por['confirmar_leitura']['d']
d = troca(d, "and loja = l.id and tipo = 'visita');", "and loja = l.id and tipo = 'visita' and periodo = _periodo(e));")
d = troca(d, "and loja = l.id and tipo = 'compra');", "and loja = l.id and tipo = 'compra' and periodo = _periodo(e));")
d = troca(d,
  "    insert into carimbos (edicao, cliente, loja, tipo) values (e.id, r.cliente, l.id, 'visita');\n    perform _cupom(e.id, r.cliente); v_n := v_n + 1;",
  "    insert into carimbos (edicao, cliente, loja, tipo, periodo) values (e.id, r.cliente, l.id, 'visita', _periodo(e));\n"
  "    perform _cupom(e.id, r.cliente);\n"
  "    if e.visita_vale then v_n := v_n + 1; end if;   -- visita que não vale carimbo fica só registrada")
d = troca(d,
  "    insert into carimbos (edicao, cliente, loja, tipo) values (e.id, r.cliente, l.id, 'compra');\n    perform _cupom(e.id, r.cliente); v_n := v_n + 1;",
  "    insert into carimbos (edicao, cliente, loja, tipo, periodo) values (e.id, r.cliente, l.id, 'compra', _periodo(e));\n"
  "    perform _cupom(e.id, r.cliente); v_n := v_n + 1;")
por['confirmar_leitura']['novo'] = d

d = por['painel_loja']['d']
d = troca(d, "and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)", "and k.loja = l.id and k.tipo = 'visita' and k.periodo = _periodo(e))) order by r.criado_em)")
por['painel_loja']['novo'] = d

d = por['painel_adm']['d']
d = troca(d, "'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id),",
             "'carimbos', (select count(*) from carimbos k where k.edicao = e.id and k.cliente = c.id and (coalesce(e.visita_vale, true) or k.tipo = 'compra')),")
por['painel_adm']['novo'] = d

d = por['adm_nova_edicao']['d']
d = troca(d, "AS $function$\nbegin\n  perform _so_plataforma();", "AS $function$\ndeclare v edicoes%rowtype;\nbegin\n  perform _so_plataforma();")
d = troca(d, "  delete from leituras where edicao in (select id from edicoes where atual and cidade = _cidade());",
             "  select * into v from edicoes where atual and cidade = _cidade();   -- a nova edição herda as regras da anterior\n"
             "  delete from leituras where edicao in (select id from edicoes where atual and cidade = _cidade());")
d = troca(d, "  insert into edicoes (nome, d1, d2, modo, atual) values (trim(p_nome), p_d1, p_d2, 'fechado', true);",
             "  insert into edicoes (nome, d1, d2, modo, atual, carimbos_por_cupom, visita_vale, limite_por_dia)\n"
             "  values (trim(p_nome), p_d1, p_d2, 'fechado', true, coalesce(v.carimbos_por_cupom, 5), coalesce(v.visita_vale, true), coalesce(v.limite_por_dia, false));")
por['adm_nova_edicao']['novo'] = d

guard, corpo = [], []
for nome, molde, body, coment in escritas:
    guard.append((nome, por[nome]['a'], md5(por[nome]['s']), md5(body)))
    corpo.append(coment + '\n' + (molde % body))
for nome in ('pedir_carimbo', 'confirmar_leitura', 'painel_loja', 'painel_adm', 'adm_nova_edicao'):
    novo = por[nome]['novo']
    m = re.search(r'AS \$function\$(.*)\$function\$\s*$', novo, flags=re.S)
    guard.append((nome, por[nome]['a'], md5(por[nome]['s']), md5(m.group(1))))
    corpo.append(novo.rstrip() + ';\n')

CAB = '''-- =====================================================================
-- 56 - REGRAS DA EDIÇÃO (ajustáveis pelo painel de administração)
-- Rode DEPOIS do 55. O que faz: cada edição passa a guardar as suas regras:
--   quantos carimbos formam um cupom, se a visita sem compra vale carimbo
--   e se o limite por loja é por edição ou por dia.
-- O padrão é a regra de hoje (5 carimbos, visita vale, limite por edição):
--   nada muda em São Borja enquanto você não alterar na tela
--   "Regras da edição" do painel. As regras travam no primeiro carimbo.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regclass('public.cidades') is null or to_regprocedure('public.adm_cidades()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes os scripts 54-cidades.sql e 55-cidades-papeis.sql.';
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

-- ---------- as regras ficam na edição (cada cidade tem a sua edição, logo as suas regras) ----------
alter table public.edicoes add column if not exists carimbos_por_cupom integer not null default 5;
alter table public.edicoes add column if not exists visita_vale boolean not null default true;
alter table public.edicoes add column if not exists limite_por_dia boolean not null default false;
do $ck$
begin
  if not exists (select 1 from pg_constraint where conrelid = 'public.edicoes'::regclass and conname = 'edicoes_carimbos_por_cupom_ck') then
    alter table public.edicoes add constraint edicoes_carimbos_por_cupom_ck check (carimbos_por_cupom between 3 and 10);
  end if;
end $ck$;

-- ---------- carimbo: "período" vazio = vale para a edição inteira; com data = vale para aquele dia ----------
-- A trava contra carimbo repetido continua no banco: um de cada tipo por cliente, loja e período.
alter table public.carimbos add column if not exists periodo text not null default '';
do $ix$
declare c text;
begin
  if to_regclass('public.carimbos_um_por_periodo') is null then
    create unique index carimbos_um_por_periodo on public.carimbos (edicao, cliente, loja, tipo, periodo);
  end if;
  for c in
    select k.conname from pg_constraint k
     where k.conrelid = 'public.carimbos'::regclass and k.contype = 'u'
       and (select array_agg(a.attname::text order by a.attname::text) from unnest(k.conkey) x
              join pg_attribute a on a.attrelid = k.conrelid and a.attnum = x) = array['cliente', 'edicao', 'loja', 'tipo']
  loop
    execute format('alter table public.carimbos drop constraint %%I', c);
  end loop;
end $ix$;

-- o período em que o limite por loja se aplica agora, conforme a regra da edição
create or replace function public._periodo(e public.edicoes) returns text
language sql stable set search_path = public as $$
  select case when e.limite_por_dia then to_char(now() at time zone 'America/Sao_Paulo', 'YYYY-MM-DD') else '' end
$$;
revoke execute on function public._periodo(public.edicoes) from public, anon, authenticated;

-- ---------- o adm da plataforma define as regras; depois do primeiro carimbo, ficam travadas ----------
create or replace function public.adm_regras(p_por_cupom integer, p_visita_vale boolean, p_limite_dia boolean) returns void
language plpgsql security definer set search_path = public as $$
declare e edicoes%%rowtype;
begin
  perform _so_plataforma();
  select * into e from edicoes where atual and cidade = _cidade();
  if not found then raise exception 'Esta cidade ainda não tem edição. Crie a edição antes de definir as regras.'; end if;
  if p_por_cupom is null or p_por_cupom < 3 or p_por_cupom > 10 then raise exception 'Os carimbos para um cupom ficam entre 3 e 10.'; end if;
  if p_visita_vale is null or p_limite_dia is null then raise exception 'Informe todas as regras.'; end if;
  if exists (select 1 from carimbos where edicao = e.id) then
    raise exception 'Esta edição já tem carimbos. As regras só mudam antes do primeiro carimbo.';
  end if;
  update edicoes set carimbos_por_cupom = p_por_cupom, visita_vale = p_visita_vale, limite_por_dia = p_limite_dia where id = e.id;
end $$;
revoke execute on function public.adm_regras(integer, boolean, boolean) from public, anon;
grant execute on function public.adm_regras(integer, boolean, boolean) to authenticated;

''' % ',\n'.join("    ('%s','%s','%s','%s')" % x for x in guard)

FIM = '''
commit;

select 'Pronto: regras por edição instaladas. ' || coalesce((select string_agg(c.nome || ': ' || e.carimbos_por_cupom || ' carimbos por cupom, visita '
         || case when e.visita_vale then 'vale carimbo' else 'não vale carimbo' end || ', limite por ' || case when e.limite_por_dia then 'dia' else 'edição' end,
         ' · ' order by (c.id <> 'sao-borja'), c.nome)
       from public.edicoes e join public.cidades c on c.id = e.cidade where e.atual), 'Nenhuma cidade tem edição atual.') as resultado;
'''
dest = os.path.join(BANCO, '56-regras-da-edicao.sql')
open(dest, 'w', encoding='utf-8', newline='\n').write(CAB + '\n'.join(corpo) + FIM)
shutil.copy(dest, '/tmp/56-regras-da-edicao.sql'); os.chmod('/tmp/56-regras-da-edicao.sql', 0o644)
json.dump(guard, open(os.path.join(AQUI, 'guard56.json'), 'w'))
print('ok', [g[0] for g in guard])
