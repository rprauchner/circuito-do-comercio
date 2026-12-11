# Gera banco/60-historico-do-adm.sql: registro permanente do que a administração altera.
import subprocess, re, json, hashlib, shutil, os, sys
DB = sys.argv[1] if len(sys.argv) > 1 else 't59'
P = ['runuser', '-u', 'postgres', '--', 'psql', '-h', '/tmp/pgt', '-p', '54329', '-At', '-v', 'ON_ERROR_STOP=1']
def run(db, *a):
    r = subprocess.run(P + ['-d', db] + list(a), capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr)
    return r.stdout
AQUI = os.path.dirname(os.path.abspath(__file__)); BANCO = os.path.join(AQUI, '..', 'banco')
md5 = lambda s: hashlib.md5(s.replace('\r', '').encode()).hexdigest()
f = json.loads(run(DB, '-c', "select json_build_object('a',pg_get_function_identity_arguments(p.oid),'d',pg_get_functiondef(p.oid),'s',p.prosrc) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='_papel'"))
a = "  if not found then return null; end if;\n"
assert f['d'].count(a) == 1
d = f['d'].replace(a, a + "  perform set_config('circuito.ator', q.usuario::text, true);          -- quem está agindo (para o histórico)\n"
                          "  perform set_config('circuito.ator_papel', q.papel, true);\n")
m = re.search(r'AS \$function\$(.*)\$function\$\s*$', d, flags=re.S)
G = (md5(f['s']), md5(m.group(1)))
# freio do 59 precisa estar lá (o 60 vem depois)
g59 = md5(json.loads(run(DB, '-c', "select to_json(prosrc) from pg_proc where proname='_freio'")))

SQL = '''-- =====================================================================
-- 60 - HISTÓRICO DE AÇÕES DA ADMINISTRAÇÃO
-- Rode DEPOIS do 59.
-- O que faz: tudo o que alguém da administração (adm, organizador ou
--   entidade) altera passa a ficar registrado: quem, quando, onde e o
--   que mudou (antes e depois). Vale para edições, regras, lojas,
--   prêmios, sorteio e ata, equipe, cidades e recados. Em carimbos, cupons
--   e participantes fica só a quantidade (sem dados pessoais).
-- O registro não pode ser alterado nem apagado pelo site. No painel:
--   Configuração > Histórico.
-- Senhas, logotipos e listas do sorteio não são copiados para o histórico.
-- Seguro: confere a função antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  select md5(replace(prosrc, E'\\r', '')) into v from pg_proc where proname = '_freio';
  if v is null then raise exception 'NADA FOI ALTERADO. Rode antes o script 59-freio-por-conexao.sql.'; end if;
  select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '_papel' and pg_get_function_identity_arguments(p.oid) = '';
  if v is null or v not in ('%(antes)s', '%(depois)s') then
    raise exception 'NADA FOI ALTERADO. A função _papel está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

%(papel)s;

create table if not exists historico (
  id bigint generated always as identity primary key,
  em timestamptz not null default now(),
  usuario uuid,
  email text,
  papel text,
  cidade text,
  funcao text,                 -- o que foi chamado no painel (quando se sabe)
  tabela text not null,
  operacao text not null,      -- criou / alterou / apagou
  registro text,               -- código ou nome do que mudou
  dados jsonb                  -- antes e depois (alteração) ou a linha (criou/apagou) ou a quantidade
);
create index if not exists historico_cidade_id on historico (cidade, id desc);
alter table historico enable row level security;
revoke all on historico from anon, authenticated;

-- ninguém altera nem apaga o histórico
create or replace function _historico_fixo() returns trigger language plpgsql as $f$
begin
  raise exception 'O histórico não pode ser alterado nem apagado.';
end $f$;
drop trigger if exists historico_fixo on historico;
create trigger historico_fixo before update or delete on historico for each row execute function _historico_fixo();
drop trigger if exists historico_fixo_trunc on historico;
create trigger historico_fixo_trunc before truncate on historico for each statement execute function _historico_fixo();

-- campos que nunca vão para o histórico (senhas, imagens, listas grandes)
create or replace function _historico_limpa(j jsonb) returns jsonb language sql immutable as $f$
  select j - array['sal','senha_hash','tentativas','bloqueado_ate','codigo_hash','lista','digital_lista','digital_anterior','digital_ata']
           || case when j ? 'logo' then jsonb_build_object('logo', case when j->>'logo' is null then null else '(imagem)' end) else '{}'::jsonb end
$f$;

create or replace function _historico_grava(p_tabela text, p_op text, p_registro text, p_dados jsonb)
returns void language plpgsql security definer set search_path = public as $f$
declare v_u uuid := nullif(current_setting('circuito.ator', true), '')::uuid; v_mail text; v_fn text; v_cid text;
begin
  begin select email into v_mail from auth.users where id = v_u; exception when others then v_mail := null; end;
  begin v_fn := nullif(regexp_replace(coalesce(current_setting('request.path', true), ''), '^.*/', ''), '');
  exception when others then v_fn := null; end;
  begin v_cid := _cidade(); exception when others then v_cid := null; end;
  insert into historico (usuario, email, papel, cidade, funcao, tabela, operacao, registro, dados)
  values (v_u, v_mail, nullif(current_setting('circuito.ator_papel', true), ''), v_cid, v_fn, p_tabela, p_op, p_registro, p_dados);
end $f$;

-- uma linha por item alterado
create or replace function _historico_linha() returns trigger language plpgsql security definer set search_path = public as $f$
declare v_new jsonb; v_old jsonb; v_dif jsonb := '{}'::jsonb; k text; v_reg text; v_op text;
begin
  if nullif(current_setting('circuito.ator', true), '') is null then return null; end if;   -- só ações da administração
  if TG_OP <> 'DELETE' then v_new := _historico_limpa(to_jsonb(NEW)); end if;
  if TG_OP <> 'INSERT' then v_old := _historico_limpa(to_jsonb(OLD)); end if;
  if TG_OP = 'UPDATE' then
    for k in select jsonb_object_keys(v_new) loop
      if (v_new->k) is distinct from (v_old->k) then v_dif := v_dif || jsonb_build_object(k, jsonb_build_array(v_old->k, v_new->k)); end if;
    end loop;
    if (to_jsonb(NEW)->'senha_hash') is distinct from (to_jsonb(OLD)->'senha_hash') then v_dif := v_dif || '{"senha": ["(anterior)", "(trocada)"]}'::jsonb; end if;
    if (to_jsonb(NEW)->'logo') is distinct from (to_jsonb(OLD)->'logo') then v_dif := v_dif || '{"logo": ["(imagem anterior)", "(nova imagem)"]}'::jsonb; end if;
    if v_dif = '{}'::jsonb then return null; end if;
  end if;
  v_reg := coalesce(v_new, v_old)->>'nome';
  v_reg := coalesce(nullif(concat_ws(' · ', coalesce(v_new, v_old)->>'codigo', v_reg), ''),
                    coalesce(v_new, v_old)->>'titulo', coalesce(v_new, v_old)->>'id', coalesce(v_new, v_old)->>'usuario',
                    coalesce(v_new, v_old)->>'loja');
  if TG_TABLE_NAME = 'equipe' then
    begin select email into v_reg from auth.users where id = (coalesce(v_new, v_old)->>'usuario')::uuid; exception when others then null; end;
  elsif TG_TABLE_NAME in ('sorteios', 'sorteio_atas') and coalesce(v_new, v_old) ? 'ordem' then
    v_reg := (coalesce(v_new, v_old)->>'ordem') || 'º prêmio';
  end if;
  v_op := case TG_OP when 'INSERT' then 'criou' when 'UPDATE' then 'alterou' else 'apagou' end;
  perform _historico_grava(TG_TABLE_NAME, v_op, v_reg, case TG_OP when 'UPDATE' then v_dif when 'INSERT' then v_new else v_old end);
  return null;
end $f$;

-- carimbos, cupons e participantes: só a quantidade, sem dados pessoais
create or replace function _historico_lote() returns trigger language plpgsql security definer set search_path = public as $f$
declare n bigint;
begin
  if nullif(current_setting('circuito.ator', true), '') is null then return null; end if;
  if TG_OP = 'DELETE' then select count(*) into n from velhos; else select count(*) into n from novos; end if;
  if n = 0 then return null; end if;
  perform _historico_grava(TG_TABLE_NAME, case TG_OP when 'INSERT' then 'criou' when 'UPDATE' then 'alterou' else 'apagou' end,
                           n || ' ' || TG_TABLE_NAME, jsonb_build_object('quantidade', n));
  return null;
end $f$;

do $t$
declare t text;
begin
  foreach t in array array['edicoes','lojas','premios','sorteios','sorteio_atas','equipe','cidades','recados','loja_alteracoes'] loop
    if to_regclass('public.' || t) is not null then
      execute format('drop trigger if exists historico on %%I', t);
      execute format('create trigger historico after insert or update or delete on %%I for each row execute function _historico_linha()', t);
    end if;
  end loop;
  foreach t in array array['carimbos','cupons','clientes'] loop
    execute format('drop trigger if exists historico_i on %%I', t);
    execute format('drop trigger if exists historico_u on %%I', t);
    execute format('drop trigger if exists historico_d on %%I', t);
    execute format('create trigger historico_i after insert on %%I referencing new table as novos for each statement execute function _historico_lote()', t);
    execute format('create trigger historico_u after update on %%I referencing new table as novos for each statement execute function _historico_lote()', t);
    execute format('create trigger historico_d after delete on %%I referencing old table as velhos for each statement execute function _historico_lote()', t);
  end loop;
end $t$;

-- leitura no painel: a cidade do painel (o adm da plataforma vê também o que não tem cidade)
create or replace function adm_historico(p_antes bigint default null, p_limite int default 100)
returns jsonb language plpgsql security definer set search_path = public as $f$
declare v_cid text;
begin
  perform _so_adm();
  v_cid := _cidade();
  return jsonb_build_object('itens', coalesce((
    select jsonb_agg(jsonb_build_object('id', h.id, 'em', h.em, 'email', h.email, 'papel', h.papel, 'funcao', h.funcao,
                                        'tabela', h.tabela, 'operacao', h.operacao, 'registro', h.registro, 'dados', h.dados) order by h.id desc)
      from (select * from historico x
             where (x.cidade = v_cid or (x.cidade is null and _papel() = 'adm'))
               and (p_antes is null or x.id < p_antes)
             order by x.id desc limit least(greatest(coalesce(p_limite, 100), 1), 200)) h), '[]'::jsonb));
end $f$;

revoke all on function _historico_limpa(jsonb), _historico_grava(text, text, text, jsonb) from public, anon, authenticated;
revoke all on function _historico_linha(), _historico_lote(), _historico_fixo() from public, anon, authenticated;
revoke all on function adm_historico(bigint, int) from public, anon;
grant execute on function adm_historico(bigint, int) to authenticated;

commit;

select 'Pronto: histórico de ações da administração ativo.' as resultado;
''' % {'antes': G[0], 'depois': G[1], 'papel': d.rstrip()}
dest = os.path.join(BANCO, '60-historico-do-adm.sql')
open(dest, 'w', encoding='utf-8', newline='\n').write(SQL)
shutil.copy(dest, '/tmp/60.sql'); os.chmod('/tmp/60.sql', 0o644)
print('ok')
