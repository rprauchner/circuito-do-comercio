# Cria as pastas das cidades no site (cópias das páginas de entrada; app.js, style.css e config.js são os mesmos da raiz).
import os, re, sys, json
SITE=sys.argv[1]
# uso: monta_site.py PASTA_DO_SITE slug=Nome [slug=Nome ...]; sem cidades, não cria nada (hoje só São Borja está no ar)
CIDADES=dict(x.split('=',1) for x in sys.argv[2:])
for slug,nome in CIDADES.items():
    for pasta in ('','loja','entidade','adm'):
        src=os.path.join(SITE,pasta,'index.html'); h=open(src,encoding='utf-8').read()
        assert 'Circuito do Comércio de São Borja' in h and 'src="/app.js"' in h, src
        h=h.replace('Circuito do Comércio de São Borja','Circuito do Comércio de '+nome).replace('<title>Circuito do Comércio · ','<title>Circuito do Comércio de %s · '%nome)
        d=os.path.join(SITE,slug,pasta); os.makedirs(d,exist_ok=True)
        mf=os.path.join(SITE,pasta,'manifest.json')
        if os.path.exists(mf):   # o aplicativo de cada cidade abre na pasta dela
            base='/'+(pasta+'/' if pasta else ''); nova='/'+slug+base
            assert 'href="%smanifest.json"'%base in h, src
            h=h.replace('href="%smanifest.json"'%base,'href="%smanifest.json"'%nova).replace('apple-mobile-web-app-title" content="Circuito','apple-mobile-web-app-title" content="Circuito '+nome)
            m=json.load(open(mf,encoding='utf-8')); m['id']=m['start_url']=m['scope']=nova
            m['name']=m['name'].replace('Circuito do Comércio','Circuito do Comércio de '+nome); m['short_name']=m['short_name'].replace('Circuito','Circuito '+nome); m['description']=m['description'].replace('São Borja',nome)
            json.dump(m,open(os.path.join(d,'manifest.json'),'w',encoding='utf-8'),ensure_ascii=False,indent=1)
        open(os.path.join(d,'index.html'),'w',encoding='utf-8',newline='\n').write(h)
# a vitrine de ofertas (Liquida) de cada cidade: /<cidade>/liquida/ e o endereço antigo /<cidade>/ofertas/
for slug,nome in CIDADES.items():
    for pasta in ('liquida','ofertas'):
        src=os.path.join(SITE,pasta,'index.html')
        if not os.path.exists(src): continue
        h=open(src,encoding='utf-8').read(); assert 'liquida' in h, src
        h=h.replace('São Borja',nome).replace("'/liquida/","'/%s/liquida/"%slug).replace('"/liquida/','"/%s/liquida/'%slug)
        d=os.path.join(SITE,slug,pasta); os.makedirs(d,exist_ok=True)
        open(os.path.join(d,'index.html'),'w',encoding='utf-8',newline='\n').write(h)
print('pastas:',', '.join(CIDADES))
