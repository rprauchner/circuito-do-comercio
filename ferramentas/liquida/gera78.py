# Gera o banco/78-liquida-totais-por-cidade.sql a partir das funções como estão na base local (no script 77).
# Troca só o que faltava de filtro por cidade e calcula as marcas (md5) do antes e do depois para o guarda do script.
import hashlib, os, re, h
FNS = ('adm_liquida', 'adm_reservas', 'adm_vendas', 'adm_reservas_arquivo')
s = '\n\n'.join(h.um('tbase', "select pg_get_functiondef('public.%s()'::regprocedure) || ';'" % f) for f in FNS) + '\n'
def corpo(txt, f):
    m = re.search(r"CREATE OR REPLACE FUNCTION public\.%s\(\).*?AS \$function\$(.*?)\$function\$" % f, txt, re.S); return m.group(1)
def md5(x): return hashlib.md5(x.replace('\r', '').encode('utf-8')).hexdigest()
antes = {f: md5(corpo(s, f)) for f in FNS}
def troca(s, a, b, n=1):
    assert s.count(a) == n, (s.count(a), a[:100]); return s.replace(a, b)
J = "join lojas l on l.id = o.loja and l.cidade = _cidade()"
# adm_liquida: os seis totais
s = troca(s, "'aprovadas', (select count(*) from ofertas where situacao = 'aprovada'),", "'aprovadas', (select count(*) from ofertas o %s where o.situacao = 'aprovada')," % J)
s = troca(s, "'pendentes', (select count(*) from ofertas where situacao = 'pendente'),", "'pendentes', (select count(*) from ofertas o %s where o.situacao = 'pendente')," % J)
s = troca(s, "'lojas', (select count(distinct loja) from ofertas where situacao = 'aprovada'),", "'lojas', (select count(distinct o.loja) from ofertas o %s where o.situacao = 'aprovada')," % J)
for t in ('ver', 'whatsapp', 'rota'):
    s = troca(s, "'%s', coalesce((select sum(n) from oferta_contagem where tipo = '%s'), 0)" % (t, t),
                 "'%s', coalesce((select sum(k.n) from oferta_contagem k join ofertas o on o.id = k.oferta %s where k.tipo = '%s'), 0)" % (t, J, t))
# adm_reservas: os seis números do alto
JR = "join lojas l on l.id = r.loja and l.cidade = _cidade()"
s = troca(s, "'total', (select count(*) from reservas),", "'total', (select count(*) from reservas r %s)," % JR)
s = troca(s, "'retiradas', (select count(*) from reservas where situacao = 'retirada'),", "'retiradas', (select count(*) from reservas r %s where r.situacao = 'retirada')," % JR)
s = troca(s, "'valor_retirado', (select coalesce(sum(preco * quantidade), 0) from reservas where situacao = 'retirada'),", "'valor_retirado', (select coalesce(sum(r.preco * r.quantidade), 0) from reservas r %s where r.situacao = 'retirada')," % JR)
s = troca(s, "'aguardando', (select count(*) from reservas r where _reserva_situacao(r) = 'pedida'),", "'aguardando', (select count(*) from reservas r %s where _reserva_situacao(r) = 'pedida')," % JR)
s = troca(s, "'confirmadas', (select count(*) from reservas r where _reserva_situacao(r) = 'confirmada'),", "'confirmadas', (select count(*) from reservas r %s where _reserva_situacao(r) = 'confirmada')," % JR)
s = troca(s, "'sem_resposta', (select count(*) from reservas r where r.situacao = 'pedida' and r.expira_em < now()),", "'sem_resposta', (select count(*) from reservas r %s where r.situacao = 'pedida' and r.expira_em < now())," % JR)
# adm_vendas: os números do alto, a lista por loja e os últimos registros
JV = "join lojas l on l.id = v.loja and l.cidade = _cidade()"
s = troca(s, "'registros', (select count(*) from oferta_vendas),", "'registros', (select count(*) from oferta_vendas v %s)," % JV)
s = troca(s, "'unidades', (select coalesce(sum(quantidade), 0) from oferta_vendas),", "'unidades', (select coalesce(sum(v.quantidade), 0) from oferta_vendas v %s)," % JV)
s = troca(s, "'valor', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas),", "'valor', (select coalesce(sum(v.preco * v.quantidade), 0) from oferta_vendas v %s)," % JV)
s = troca(s, "'hoje', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas where (criado_em at time zone 'America/Sao_Paulo')::date = _hoje_br()),",
             "'hoje', (select coalesce(sum(v.preco * v.quantidade), 0) from oferta_vendas v %s where (v.criado_em at time zone 'America/Sao_Paulo')::date = _hoje_br())," % JV)
s = troca(s, "'semana', (select coalesce(sum(preco * quantidade), 0) from oferta_vendas where criado_em > now() - interval '7 days'),",
             "'semana', (select coalesce(sum(v.preco * v.quantidade), 0) from oferta_vendas v %s where v.criado_em > now() - interval '7 days')," % JV)
s = troca(s, "'reservas', (select coalesce(sum(preco * quantidade), 0) from reservas where situacao = 'retirada'),", "'reservas', (select coalesce(sum(r.preco * r.quantidade), 0) from reservas r %s where r.situacao = 'retirada')," % JR)
s = troca(s, "              from lojas l\n              where exists (select 1 from oferta_vendas v where v.loja = l.id)\n                 or exists (select 1 from reservas r where r.loja = l.id and r.situacao = 'retirada')) t), '[]'::jsonb),",
             "              from lojas l\n              where l.cidade = _cidade()\n                and (exists (select 1 from oferta_vendas v where v.loja = l.id)\n                  or exists (select 1 from reservas r where r.loja = l.id and r.situacao = 'retirada'))) t), '[]'::jsonb),")
s = troca(s, "        from (select * from oferta_vendas order by criado_em desc, id desc limit 15) v join lojas l on l.id = v.loja and l.cidade = _cidade()), '[]'::jsonb));",
             "        from (select zv.* from oferta_vendas zv join lojas zl on zl.id = zv.loja and zl.cidade = _cidade() order by zv.criado_em desc, zv.id desc limit 15) v\n        join lojas l on l.id = v.loja), '[]'::jsonb));")
# adm_reservas_arquivo: os desfechos e a lista saem só das reservas da cidade
s = troca(s, "                  else 'aberta' end as desfecho\n      from reservas x)", "                  else 'aberta' end as desfecho\n      from reservas x join lojas zl on zl.id = x.loja and zl.cidade = _cidade())")
s = re.sub(r"\n;\n", ";\n", s).rstrip() + "\n"
depois = {f: md5(corpo(s, f)) for f in FNS}
cab = """-- =====================================================================
-- 78 - LIQUIDA: OS TOTAIS DO PAINEL SÃO SÓ DA CIDADE
-- Rode DEPOIS do 77.
-- O que corrige:
--   No painel da Liquida, as listas (lojas, ofertas, avisos) já eram só
--   da cidade do painel. Os números somados, não: ofertas na vitrine,
--   visualizações, cliques, reservas, vendas informadas e o movimento
--   por loja somavam todas as cidades do banco.
--   Com uma cidade só usando a Liquida, a soma dava o mesmo número.
--   Com duas, a entidade de uma veria os totais das duas somados e, no
--   quadro "Movimento da vitrine", as lojas da outra cidade.
--   Agora cada painel soma só a própria cidade.
-- Não cria tabela, não apaga nada e não muda o formato do que as funções
-- devolvem: muda só o que entra na soma.
-- Seguro: confere as quatro funções antes; se alguma estiver diferente
-- do esperado, não altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regprocedure('public.adm_origens()') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 77-origem-das-visitas.sql.';
  end if;
  for r in select * from (values
""" + ',\n'.join("    ('%s','','%s','%s')" % (f, antes[f], depois[f]) for f in sorted(FNS)) + """
  ) t(nome, args, antes, depois) loop
    select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then ruins := ruins || ' ' || r.nome || '(não existe)';
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome; end if;
  end loop;
  if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
end $conf$;

"""
fim = """
commit;

select 'Pronto: o painel da Liquida soma só a cidade do painel. Cidades com ofertas cadastradas: '
       || coalesce((select string_agg(x.cidade, ', ' order by x.cidade) from (select distinct l.cidade from ofertas o join lojas l on l.id = o.loja) x), 'nenhuma') as resultado;
"""
notas = {'public.adm_liquida()': '-- painel da Liquida: os seis totais passam a contar só as ofertas das lojas da cidade',
         'public.adm_reservas()': '-- reservas: os números do alto passam a contar só as reservas das lojas da cidade',
         'public.adm_vendas()': '-- movimento da vitrine: totais, lista por loja e últimos registros só da cidade',
         'public.adm_reservas_arquivo()': '-- arquivo de reservas: os desfechos passam a somar só as reservas das lojas da cidade'}
partes = s.split('CREATE OR REPLACE FUNCTION '); assert len(partes) == 5 and partes[0].strip() == ''
txt = cab + ''.join(notas[p.split('\n', 1)[0].strip()] + '\nCREATE OR REPLACE FUNCTION ' + p.rstrip() + '\n\n' for p in partes[1:]).rstrip() + '\n' + fim
dest = os.path.join(h.RAIZ, 'banco', '78-liquida-totais-por-cidade.sql')
igual = os.path.exists(dest) and open(dest, encoding='utf-8').read() == txt
open(dest, 'w', encoding='utf-8').write(txt)
print('78 gerado (%d caracteres)%s' % (len(txt), ' · igual ao que já estava' if igual else ' · MUDOU em relação ao arquivo anterior'))
