# Gera banco/55-cidades-papeis.sql (etapa 3): parte das funções instaladas pelo 54.
import subprocess, re, json, hashlib
P=['runuser','-u','postgres','--','psql','-h','/tmp/pgt','-p','54329','-At','-v','ON_ERROR_STOP=1']
def run(db,*a):
    r=subprocess.run(P+['-d',db]+list(a),capture_output=True,text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout
run('postgres','-c','drop database if exists t54','-c','create database t54 template tprod'); run('t54','-f','../banco/54-cidades.sql')
rows=json.loads(run('t54','-c',"select json_agg(json_build_object('n',p.proname,'a',pg_get_function_identity_arguments(p.oid),'d',pg_get_functiondef(p.oid),'s',p.prosrc)) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in ('painel_adm','painel_entidade','painel_loja','entidades_do_sorteio')"))
def troca(d,a,b,n=1):
    assert d.count(a)>=1,(a[:60]); return d.replace(a,b,n)
out=[]; guard=[]
for f in rows:
    n,d=f['n'],f['d']
    if n=='painel_adm':
        d=troca(d,"return jsonb_build_object(\n    'edicao', _ed_json(e),","return jsonb_build_object(\n    'eu', jsonb_build_object('papel', _papel(), 'cidade', _cidade()),\n    'edicao', _ed_json(e),")
        d=troca(d,"from equipe q join auth.users u on u.id = q.usuario)","from equipe q join auth.users u on u.id = q.usuario where q.cidade = _cidade() or (q.cidade is null and _papel() = 'adm'))")
    if n=='painel_entidade':
        d=troca(d,"return jsonb_build_object(\n    'entidade',","return jsonb_build_object(\n    'cidade', _cidade(),\n    'entidade',")
    if n=='painel_loja':
        d=troca(d,"return jsonb_build_object(\n    'loja', jsonb_build_object(","return jsonb_build_object(\n    'cidade', l.cidade,\n    'loja', jsonb_build_object(")
    if n=='entidades_do_sorteio':
        d=troca(d,"from equipe where papel <> 'adm' and","from equipe where papel <> 'adm' and cidade = _cidade() and")
    m=re.search(r'AS \$function\$(.*)\$function\$\s*$', d, flags=re.S)
    guard.append((n,f['a'],hashlib.md5(f['s'].replace('\r','').encode()).hexdigest(),hashlib.md5(m.group(1).replace('\r','').encode()).hexdigest()))
    out.append(d.rstrip()+';\n')
novas=r'''
-- quem pode cadastrar um organizador: só a plataforma. O organizador cuida de UMA cidade e,
-- por ser também a entidade dela, abre o painel da entidade e faz o sorteio.
create or replace function public.adm_organizador_add(p_email text, p_cidade text, p_entidade text) returns void
language plpgsql security definer set search_path = public as $$
declare v uuid; v_c text := lower(trim(coalesce(p_cidade, '')));
begin
  perform _so_plataforma();
  if not exists (select 1 from cidades where id = v_c) then raise exception 'Cidade não encontrada.'; end if;
  select id into v from auth.users where lower(email) = lower(trim(coalesce(p_email, '')));
  if v is null then raise exception 'Usuário não encontrado. Crie-o antes no Supabase, em Authentication > Users.'; end if;
  if length(trim(coalesce(p_entidade, ''))) < 2 then raise exception 'Informe o nome da entidade organizadora.'; end if;
  if exists (select 1 from equipe where usuario = v and papel = 'adm') then raise exception 'Este usuário já é administrador da plataforma.'; end if;
  insert into equipe (usuario, papel, entidade, cidade) values (v, 'organizador', trim(p_entidade), v_c)
  on conflict (usuario) do update set papel = 'organizador', entidade = excluded.entidade, cidade = excluded.cidade;
end $$;
revoke execute on function public.adm_organizador_add(text, text, text) from public, anon;
grant execute on function public.adm_organizador_add(text, text, text) to authenticated;

-- lista das cidades para a plataforma, com um resumo de cada uma
create or replace function public.adm_cidades() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_plataforma();
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', c.id, 'nome', c.nome, 'uf', c.uf, 'entidades', c.entidades, 'ativa', c.ativa,
      'lojas', (select count(*) from lojas l where l.cidade = c.id and l.situacao = 'ativa' and not l.teste and not l.demo),
      'participantes', (select count(*) from cliente_cidades k join clientes x on x.id = k.cliente where k.cidade = c.id and not x.teste and not x.demo),
      'edicao', (select e.nome from edicoes e where e.cidade = c.id and e.atual),
      'organizadores', (select count(*) from equipe q where q.cidade = c.id and q.papel = 'organizador')) order by (c.id <> 'sao-borja'), c.nome)
    from cidades c), '[]'::jsonb);
end $$;
revoke execute on function public.adm_cidades() from public, anon;
grant execute on function public.adm_cidades() to authenticated;

-- liga ou desliga uma cidade (só marca; quem decide publicar a pasta do site é a plataforma)
create or replace function public.adm_cidade_ativa(p_id text, p_ativa boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_plataforma();
  if p_id = 'sao-borja' and not coalesce(p_ativa, false) then raise exception 'São Borja não pode ser desligada.'; end if;
  update cidades set ativa = coalesce(p_ativa, false) where id = p_id;
  if not found then raise exception 'Cidade não encontrada.'; end if;
end $$;
revoke execute on function public.adm_cidade_ativa(text, boolean) from public, anon;
grant execute on function public.adm_cidade_ativa(text, boolean) to authenticated;
'''
g='''-- =====================================================================
-- 55 - PAPÉIS POR CIDADE (organizador) E TELAS
-- Rode DEPOIS do 54. O que faz: cadastro de organizador de cidade, lista de
--   cidades para a plataforma, e os painéis passam a dizer de que cidade são
--   (o site usa isso para levar cada um ao endereço certo).
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regclass('public.cidades') is null or to_regclass('public.cliente_cidades') is null then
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
''' % ',\n'.join("    ('%s','%s','%s','%s')"%x for x in guard)
fim="\ncommit;\n\nselect 'Pronto: papéis por cidade instalados. Cidades: ' || (select string_agg(nome, ', ' order by (id <> 'sao-borja'), nome) from public.cidades) as resultado;\n"
open('../banco/55-cidades-papeis.sql','w',encoding='utf-8',newline='\n').write(g+novas+'\n'+'\n'.join(out)+fim)
print('ok',[x[0] for x in guard])
