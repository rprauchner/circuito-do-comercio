# Gera a parte B da etapa 2: reescreve as funções que precisam respeitar a cidade, a partir das versões instaladas.
import subprocess, re, sys, json
DB=sys.argv[1]
PS=['runuser','-u','postgres','--','psql','-h','/tmp/pgt','-p','54329','-At','-d',DB,'-v','ON_ERROR_STOP=1']
def sq(q):
    r=subprocess.run(PS+['-c',q],capture_output=True,text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout
rows=json.loads(sq("select coalesce(json_agg(json_build_object('n',p.proname,'a',pg_get_function_identity_arguments(p.oid),'d',pg_get_functiondef(p.oid),'s',p.prosrc)),'[]') from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.prokind='f'"))
CC="(select cliente from cliente_cidades where cidade = _cidade())"
PLAT={'adm_equipe_add','adm_equipe_del','adm_nova_edicao','adm_zerar_edicao','adm_teste_criar','adm_teste_lista','adm_apagar_demo','adm_entidade_senha','anonimizar_vencidos'}
SEM_LOJA={'adm_apagar_demo','adm_teste_criar','adm_teste_lista'}
import hashlib
out=[]; rel=[]; guard=[]
for f in rows:
    n,d=f['n'],f['d']; o=d
    if n in ('_cidade','_loj','_so_adm','_so_plataforma','_papel'): continue
    # 1) edição atual -> a da cidade
    d=re.sub(r'\bwhere atual\b(?! and cidade)', 'where atual and cidade = _cidade()', d)
    d=d.replace('from edicoes x where not x.atual','from edicoes x where not x.atual and x.cidade = _cidade()')
    adm = n.startswith('adm_') or n.startswith('_adm') or n in ('painel_adm','painel_entidade')
    # 2) listas de lojas
    if n not in SEM_LOJA and (adm or n in ('lojas_publicas','liquida_lojas','loja_boletim')):
        d=re.sub(r'\bfrom lojas where (?!cidade)', 'from lojas where cidade = _cidade() and ', d)
        d=re.sub(r'\bfrom lojas (l|j) where (?!\1\.cidade)', lambda m:'from lojas %s where %s.cidade = _cidade() and '%(m.group(1),m.group(1)), d)
        d=re.sub(r'(?<!left )\bjoin lojas (\w+) on \1\.id = ([\w.]+)(?! and \1\.cidade)', lambda m:'join lojas %s on %s.id = %s and %s.cidade = _cidade()'%(m.group(1),m.group(1),m.group(2),m.group(1)), d)
        d=d.replace("from lojas l left join base b on b.loja = l.id where l.situacao = 'ativa'","from lojas l left join base b on b.loja = l.id where l.cidade = _cidade() and l.situacao = 'ativa'")
        d=d.replace("from lojas j left join base b on b.loja = j.id where j.situacao = 'ativa'","from lojas j left join base b on b.loja = j.id where j.cidade = _cidade() and j.situacao = 'ativa'")
    # 3) listas de clientes: só quem entrou nesta cidade
    if n in ('painel_adm','adm_crm','adm_contatos_autorizados','adm_resultados'):
        d=re.sub(r'\bfrom clientes where not teste\b(?! and id in)', 'from clientes where not teste and id in '+CC, d)
        d=re.sub(r'\bfrom clientes where termo_em is not null and not teste\b(?! and id in)', 'from clientes where termo_em is not null and not teste and id in '+CC, d)
        d=re.sub(r'\bfrom clientes c\s+where not c\.teste\b(?! and c\.id in)', 'from clientes c where not c.teste and c.id in '+CC, d)
        d=re.sub(r'\bfrom clientes c where c\.publicidade and not c\.teste\b(?! and c\.id in)', 'from clientes c where c.publicidade and not c.teste and c.id in '+CC, d)
    # 4) recados por cidade
    if n=='loja_recados': d=d.replace('from recados r where r.arquivado_em is null and','from recados r where r.cidade = l.cidade and r.arquivado_em is null and')
    if n=='adm_recados': d=re.sub(r'\bfrom recados r\b(?! where r\.cidade)(\s+where\s+)', r'from recados r\1r.cidade = _cidade() and ', d)
    # 5) o cliente que lê o QR carimba na edição da cidade DA LOJA; o passaporte registra a participação na cidade
    if n=='pedir_carimbo':
        d=d.replace("select * into e from edicoes where atual and cidade = _cidade();","perform set_config('circuito.cidade', coalesce((select cidade from lojas where codigo = upper(trim(coalesce(p_codigo, '')))), _cidade()), true);\n  select * into e from edicoes where atual and cidade = _cidade();",1)
    if n=='passaporte':
        d=d.replace("select * into e from edicoes where atual and cidade = _cidade();","select * into e from edicoes where atual and cidade = _cidade();\n  insert into cliente_cidades (cliente, cidade) values (c.id, _cidade()) on conflict do nothing;",1)
    if n=='adm_nova_edicao': d=d.replace('delete from leituras;','delete from leituras where edicao in (select id from edicoes where atual and cidade = _cidade());')
    if n=='adm_equipe_add':
        d=d.replace("insert into equipe (usuario, papel, entidade) values (v, 'entidade', trim(p_entidade))","insert into equipe (usuario, papel, entidade, cidade) values (v, 'entidade', trim(p_entidade), _cidade())")
        d=d.replace("on conflict (usuario) do update set entidade = excluded.entidade;","on conflict (usuario) do update set entidade = excluded.entidade, cidade = excluded.cidade;")
    # 6) o que é só da plataforma
    if n in PLAT: d=d.replace('perform _so_adm();','perform _so_plataforma();')
    if d!=o:
        out.append(d.rstrip()+';\n'); rel.append(n)
        m=re.search(r'AS \$function\$(.*)\$function\$\s*$', d, flags=re.S); assert m, n
        guard.append((n, f['a'], hashlib.md5(f['s'].replace('\r','').encode()).hexdigest(), hashlib.md5(m.group(1).replace('\r','').encode()).hexdigest()))
open('55b.sql','w',encoding='utf-8').write('-- ---------- ETAPA 2, parte B: funções reescritas para respeitar a cidade ----------\n\n'+'\n'.join(out))
print(len(rel),'funcoes reescritas:',' '.join(sorted(rel)))

CENTRAIS=[r for r in rows if r['n'] in ('_loj','_so_adm','_papel')]
g="""-- ---------- CONFERÊNCIA: só segue se as funções instaladas forem as versões esperadas ----------
do $conf$
declare r record; v text; ruins text := '';
begin
  for r in select * from (values
%s
  ) t(nome, args, antes, depois, pode_faltar) loop
    select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then
      if not r.pode_faltar then ruins := ruins || ' ' || r.nome || '(não existe)'; end if;
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome;
    end if;
  end loop;
  if ruins <> '' then
    raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%%. Avise antes de seguir.', ruins;
  end if;
end $conf$;
""" % ',\n'.join("    ('%s','%s','%s','%s',%s)"%(n,a,x,y,'true' if n in ('loja_boletim','adm_contatos_autorizados') else 'false') for n,a,x,y in guard)
open('55g.sql','w',encoding='utf-8').write(g)
