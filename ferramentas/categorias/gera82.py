# Monta banco/82-mais-categorias.sql a partir das listas abaixo e da função liquida_vitrine do banco de teste (tbase).
import os, subprocess, hashlib
R=os.path.dirname(os.path.abspath(__file__))
RAMOS=['Moda e calçados','Moda íntima e praia','Bolsas, malas e acessórios','Infantil e brinquedos','Tecidos, aviamentos e armarinho','Ótica, joias e relógios',
 'Perfumaria e cosméticos','Beleza e estética','Farmácia e saúde','Produtos naturais e suplementos','Supermercado e alimentos','Padaria e confeitaria',
 'Açougue, hortifrúti e mercearia','Bebidas e conveniência','Doces, chocolates e sorvetes','Bares, restaurantes e cafés','Casa e decoração','Cama, mesa e banho',
 'Utilidades domésticas e presentes','Móveis e eletrodomésticos','Informática e celulares','Games, eletrônicos e som','Instrumentos musicais','Papelaria e livraria',
 'Festas e embalagens','Artesanato e artigos regionais','Floricultura e jardinagem','Materiais de construção','Ferragens e ferramentas','Tintas e acabamentos',
 'Elétrica e iluminação','Veículos e autopeças','Bicicletas e motos','Postos de combustível','Esporte e lazer','Caça, pesca e camping','Pet e agropecuária',
 'Uniformes e EPIs','Bazar e variedades','Serviços','Outros']
PRODUTOS=['Moda e calçados','Moda íntima e praia','Bolsas e acessórios','Joias, relógios e óculos','Bebês e infantil','Brinquedos','Papelaria','Livros',
 'Casa e decoração','Cama, mesa e banho','Utilidades domésticas','Presentes','Móveis e colchões','Eletrodomésticos','Eletrônicos e celulares','Informática e games',
 'Perfumaria e cosméticos','Beleza e serviços','Saúde e bem-estar','Esporte e fitness','Bicicletas, camping e pesca','Pet','Jardim e flores','Ferramentas e construção',
 'Automotivo','Alimentos e bebidas','Doces e chocolates','Gastronomia','Festas','Artesanato e regionais','Instrumentos musicais','Outros']
ANT_R=['Moda e calçados','Infantil e brinquedos','Casa e decoração','Móveis e eletrodomésticos','Supermercado e alimentos','Bares, restaurantes e cafés','Farmácia e saúde','Beleza e estética','Papelaria e livraria','Ótica, joias e relógios','Informática e celulares','Materiais de construção','Veículos e autopeças','Esporte e lazer','Pet e agropecuária','Serviços','Outros']
ANT_P=['Moda e calçados','Casa e decoração','Papelaria','Brinquedos','Gastronomia','Beleza e serviços','Outros']
assert all(x in RAMOS for x in ANT_R) and all(x in PRODUTOS for x in ANT_P) and len(set(RAMOS))==len(RAMOS) and len(set(PRODUTOS))==len(PRODUTOS)
assert RAMOS[-1]=='Outros' and PRODUTOS[-1]=='Outros' and not any("'" in x for x in RAMOS+PRODUTOS)
def psql(db,q): return subprocess.run(['psql','-h','/tmp/pgt','-p','54329','-U','postgres','-qAt',db,'-c',q],capture_output=True,text=True,check=True).stdout
def md5(s): return hashlib.md5(s.replace('\r','').encode()).hexdigest()
def arr(l,ind):
    out=[]; lin=''
    for x in l:
        p="'%s', "%x
        if len(lin)+len(p)>110: out.append(lin.rstrip()); lin=''
        lin+=p
    out.append(lin.rstrip().rstrip(','))
    return ('\n'+' '*ind).join(out)
corpo_r="\n  select array[%s]\n"%arr(RAMOS,15)
corpo_p="\n  select array[%s]\n"%arr(PRODUTOS,15)
viv=psql('tbase',"select prosrc from pg_proc where proname='liquida_vitrine'").rstrip('\n')
ant_v=md5(viv); assert ant_v=='8f9c8382d534c1051eed57ba3d97adfc', ant_v
a="'segmentos', to_jsonb(_liq_segmentos()),"; assert viv.count(a)==1
novo=viv.replace(a,"""'segmentos', coalesce((select jsonb_agg(u.s order by u.n) from unnest(_liq_segmentos()) with ordinality u(s, n)      -- só as categorias que têm oferta no ar
        where exists (select 1 from ofertas o join lojas l on l.id = o.loja and l.cidade = _cidade()
                      where _liq_vigente(o) and l.situacao = 'ativa' and (not v_so_teste or l.demo) and o.segmento = u.s)), '[]'::jsonb),""")
cab=psql('tbase',"select pg_get_functiondef(oid) from pg_proc where proname='liquida_vitrine'")
cab=cab[:cab.index('AS $function$')]
G=[('_loja_segmentos','','3651b52205c903068f6b980c6d859e2b',md5(corpo_r)),('_liq_segmentos','','f00118cc4143b64eeca3cfa4e224d1d9',md5(corpo_p)),
   ('liquida_vitrine','p_segmento text, p_busca text, p_ordem text, p_pagina integer, p_token text, p_loja uuid, p_entrega boolean',ant_v,md5(novo))]
s='''-- =====================================================================
-- 82 - MAIS RAMOS DE LOJA E MAIS CATEGORIAS DE PRODUTO NA LIQUIDA
-- Rode depois do 81.
-- O que faz:
--   * Ramo da loja: de 17 para %d opções (todas as antigas continuam).
--   * Categoria de produto da Liquida: de 7 para %d opções (todas as
--     antigas continuam).
--   * Na vitrine, o cliente só vê como filtro as categorias que têm
--     oferta no ar, para a tela não encher de botões vazios.
-- Não altera nenhuma loja nem nenhuma oferta já cadastrada.
-- Seguro: confere as funções antes; se alguma estiver diferente do
-- esperado, não altera nada. Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare v text;
begin
'''%(len(RAMOS),len(PRODUTOS))
for n,args,antes,depois in G:
    s+='''  select md5(replace(p.prosrc, E'\\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = '%s' and pg_get_function_identity_arguments(p.oid) = '%s';
  if v is null or v not in ('%s', '%s') then
    raise exception 'NADA FOI ALTERADO. A função %s está diferente do esperado. Avise antes de seguir.';
  end if;
'''%(n,args,antes,depois,n)
s+='''end $conf$;

-- 1. ramos de loja
create or replace function public._loja_segmentos() returns text[] language sql immutable as $function$%s$function$;

-- 2. categorias de produto da Liquida
create or replace function public._liq_segmentos() returns text[] language sql immutable as $function$%s$function$;

-- 3. vitrine: filtros só das categorias com oferta no ar (o resto da função é igual)
%sAS $function$%s$function$;

commit;
select 'Pronto: ' || cardinality(public._loja_segmentos()) || ' ramos de loja e ' || cardinality(public._liq_segmentos()) || ' categorias de produto.' as resultado;
'''%(corpo_r,corpo_p,cab,novo)
open(os.path.join(R,'..','..','banco','82-mais-categorias.sql'),'w',encoding='utf-8',newline='\n').write(s)
print(len(RAMOS),len(PRODUTOS))
