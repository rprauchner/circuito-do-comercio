# Gera banco/79-freios-automaticos.sql a partir da base no estado 78 (banco tbase).
import subprocess, hashlib, sys
PG=['psql','-h','/tmp/pgt','-p','54329','-U','postgres','-qAt']
def q(db,sql): return subprocess.run(PG+[db,'-c',sql],capture_output=True,text=True,check=True).stdout
d=q('tbase',"select pg_get_functiondef('public.confirmar_leitura(text,bigint,text)'::regprocedure)").rstrip('\n')
antes=q('tbase',"select md5(replace(prosrc, E'\\r','')) from pg_proc where proname='confirmar_leitura'").strip()
assert antes=='b0800018734d0a5337e2f512ed4a0782', antes
a="v_vis boolean; v_com boolean; v_n int := 0;"; assert d.count(a)==1
d=d.replace(a,a+"\n        v_q int; v_ini timestamptz; v_esp int; v_fr text;")
b="  if not v_vis then\n    insert into carimbos"; assert d.count(b)==1
freio='''  -- freios automáticos: a loja espera alguns segundos; nada é bloqueado e ninguém precisa decidir
  select count(distinct k.cliente), min(k.criado_em) into v_q, v_ini from carimbos k
   where k.loja = l.id and k.edicao = e.id and k.criado_em > now() - interval '60 seconds' and k.cliente <> r.cliente;
  if v_q >= 6 then
    v_fr := 'rajada'; v_esp := greatest(1, ceil(extract(epoch from (v_ini + interval '60 seconds' - now())))::int);
  elsif p_tipo = 'compra' and (select count(*) from carimbos k where k.loja = l.id and k.edicao = e.id and k.tipo = 'compra' and k.criado_em > now() - interval '1 hour') >= 20 then
    select max(k.criado_em) into v_ini from carimbos k where k.loja = l.id and k.edicao = e.id and k.tipo = 'compra';
    if v_ini > now() - interval '30 seconds' then
      v_fr := 'compras_hora'; v_esp := greatest(1, ceil(extract(epoch from (v_ini + interval '30 seconds' - now())))::int);
    end if;
  end if;
  if v_fr is not null then
    insert into freio_log (loja, tipo) values (l.id, v_fr);
    return jsonb_build_object('espera', 'Muitos carimbos seguidos. O próximo libera em ' || v_esp || case when v_esp = 1 then ' segundo.' else ' segundos.' end, 'segundos', v_esp);
  end if;
'''
d=d.replace(b,freio+b)
corpo=d[d.index('AS $function$')+len('AS $function$'):d.rindex('$function$')]
depois=hashlib.md5(corpo.replace('\r','').encode()).hexdigest()
sql=f'''-- =====================================================================
-- 79 - FREIOS AUTOMÁTICOS NA CONFIRMAÇÃO DE CARIMBOS
-- Rode DEPOIS do 78.
-- O que faz:
--   Em vez de avisar o organizador depois, o sistema freia na hora.
--   1. Carimbos em rajada: se a loja confirmou 6 clientes diferentes em
--      um minuto, o próximo espera alguns segundos.
--   2. Muitas compras em uma hora: com 20 compras da loja na última
--      hora, cada nova compra espera 30 segundos da anterior.
--   A loja vê o aviso de espera e confirma de novo; o pedido do cliente
--   continua na tela. Nada é bloqueado e nenhum carimbo é apagado.
--   Cada vez que um freio atua fica registrado (tabela freio_log), e só
--   a administração da plataforma consulta, pela função adm_freios().
-- Já existiam e continuam iguais: 60 segundos entre lojas para o
-- cliente, limite de pedidos por hora e pausa nas tentativas de senha.
-- Seguro: confere a função antes; se estiver diferente do esperado, não
-- altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
  select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'confirmar_leitura' and pg_get_function_identity_arguments(p.oid) = 'p_token text, p_id bigint, p_tipo text';
  if v is null then raise exception 'NADA FOI ALTERADO. A função confirmar_leitura não existe.'; end if;
  if v not in ('{antes}', '{depois}') then
    raise exception 'NADA FOI ALTERADO. A função confirmar_leitura está diferente do esperado. Avise antes de seguir.';
  end if;
end $conf$;

create table if not exists public.freio_log (
  id bigint generated always as identity primary key,
  loja uuid not null references public.lojas(id) on delete cascade,
  tipo text not null,
  criado_em timestamptz not null default now()
);
create index if not exists freio_log_loja_em on public.freio_log (loja, criado_em);
alter table public.freio_log enable row level security;   -- sem política: só as funções leem e gravam
revoke all on table public.freio_log from anon, authenticated;

{d};

-- quantas vezes cada freio atuou nos últimos 30 dias, por loja da cidade (só a plataforma)
create or replace function public.adm_freios()
 returns jsonb
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
begin
  perform _so_plataforma();
  return coalesce((select jsonb_agg(to_jsonb(x)) from (
    select l.nome as loja, f.tipo, count(*)::int as vezes, max(f.criado_em) as ultimo
      from freio_log f join lojas l on l.id = f.loja
     where l.cidade = _cidade() and f.criado_em > now() - interval '30 days'
     group by l.nome, f.tipo order by count(*) desc, l.nome limit 50) x), '[]'::jsonb);
end $function$;
revoke all on function public.adm_freios() from public, anon;
grant execute on function public.adm_freios() to authenticated;

commit;

select 'Pronto: os freios automáticos estão ligados na confirmação de carimbos.' as resultado;
'''
open('/home/claude/circuito-do-comercio/banco/79-freios-automaticos.sql','w',encoding='utf-8').write(sql)
print('antes',antes,'depois',depois)
