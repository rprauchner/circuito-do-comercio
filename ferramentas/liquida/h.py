# Ferramentas de teste local: banco (psql), servidor do site com supabase-js de mentira e chamadas de função pelo banco.
import subprocess, json, threading, os, re, http.server, socketserver, mimetypes, asyncio
RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))      # pasta do repositório
SITE = os.path.join(RAIZ, 'site'); FOTOS = os.environ.get('LIQ_FOTOS', '/tmp/liq-fotos'); os.makedirs(FOTOS, exist_ok=True)
def site_duas_cidades(destino='/tmp/site-duas-cidades'):
    '''Cópia do site com uma segunda cidade de teste (Itaqui), só para os testes de várias cidades. O site real tem só São Borja.'''
    import shutil, subprocess, sys
    shutil.rmtree(destino, ignore_errors=True); shutil.copytree(SITE, destino)
    p = os.path.join(destino, 'app.js'); t = open(p, encoding='utf-8').read(); a = "  'exemplo': { nome: 'Cidade Exemplo'"
    assert t.count(a) == 1; t = t.replace(a, "  'itaqui': { nome: 'Itaqui', uf: 'RS', centro: [-29.1253, -56.5531], ent: 'ACII' },\n" + a)
    open(p, 'w', encoding='utf-8', newline='\n').write(t)
    subprocess.run([sys.executable, os.path.join(RAIZ, 'ferramentas', 'cidades', 'monta_site.py'), destino, 'itaqui=Itaqui'], check=True, capture_output=True)
    return destino
def ler(rel): return open(os.path.join(RAIZ, rel), encoding='utf-8').read()
PS = ['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-qAt']
def sq(db, s):
    r = subprocess.run(PS + ['-d', db], input=s, capture_output=True, text=True); return r.stdout.strip(), r.stderr
def um(db, s): return sq(db, s)[0]
TROCA = dict(x.split('=') for x in os.environ.get('BASES', '').split(',') if '=' in x)      # BASES="tbase=tbase87,tprod=tprod87": roda os mesmos testes sobre outra base (ex.: já com o script 87)
def clone(db, base):
    base = TROCA.get(base, base)
    sq('postgres', 'drop database if exists %s with (force)' % db); o, e = sq('postgres', 'create database %s template %s' % (db, base)); assert 'ERROR' not in e, e
_ASS = {}
def assinaturas(db, fn):
    k = (db, fn)
    if k not in _ASS:
        o = um(db, """select coalesce(json_agg(json_build_object('nomes', coalesce(p.proargnames, '{}'), 'n', p.pronargs, 'ndef', p.pronargdefaults, 'ret', pg_get_function_result(p.oid), 'set', p.proretset,
              'tipos', (select coalesce(json_agg(format_type(o.tid, null) order by o.ord), '[]') from unnest(p.proargtypes::oid[]) with ordinality o(tid, ord)))), '[]')
            from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname = '%s'""" % fn.replace("'", ""))
        _ASS[k] = json.loads(o or '[]')
    return _ASS[k]
def chamada(db, fn, args):
    cands = assinaturas(db, fn)
    if not cands: return None, 'Could not find the function public.%s in the schema cache' % fn
    args = args or {}; esc = None
    for c in cands:
        nomes = c['nomes'][:c['n']]
        if set(args) <= set(nomes) and len(nomes) - len(args) <= c['ndef'] and all(n in args for n in nomes[:len(nomes) - c['ndef']]): esc = (c, nomes); break
    if not esc: return None, 'Could not find the function public.%s(%s) in the schema cache' % (fn, ', '.join(sorted(args)))
    c, nomes = esc; J = "$hx7q$" + json.dumps(args, ensure_ascii=False) + "$hx7q$::jsonb"; partes = []
    for n, t in zip(nomes, c['tipos']):
        if n not in args: continue
        if t in ('json', 'jsonb'): e = "(%s -> '%s')::%s" % (J, n, t)
        elif t.endswith('[]'): e = "(case when jsonb_typeof(%s -> '%s') = 'array' then (select coalesce(array_agg(x::%s), '{}') from jsonb_array_elements_text(%s -> '%s') x) end)::%s" % (J, n, t[:-2], J, n, t)
        else: e = "(%s ->> '%s')::%s" % (J, n, t)
        partes.append('"%s" => %s' % (n, e))
    f = 'public."%s"(%s)' % (fn, ', '.join(partes))
    if c['set'] or c['ret'].upper().startswith(('TABLE', 'SETOF')): return "select coalesce(jsonb_agg(to_jsonb(t)), '[]'::jsonb) from %s t;" % f, None
    if c['ret'] == 'void': return "select %s; select 'null';" % f, None
    return "select coalesce(to_jsonb(%s), 'null'::jsonb);" % f, None
def rpc(db, fn, args=None, uid=None, cid=None):
    s, err = chamada(db, fn, args)
    if err: return {'data': None, 'error': {'message': err}}
    pre = "set role %s;\nselect set_config('t.uid', '%s', false) \\gset a_\n" % ('authenticated' if uid else 'anon', uid or '')
    if cid: pre += "select set_config('request.headers', '%s', false) \\gset b_\n" % json.dumps({'x-cidade': cid})
    o, e = sq(db, pre + s)
    if 'ERROR' in e:
        m = re.search(r'ERROR:\s+(.*)', e); return {'data': None, 'error': {'message': m.group(1).strip() if m else e.strip()}}
    linhas = [l for l in o.split('\n') if l.strip() != '']
    try: return {'data': json.loads(linhas[-1]) if linhas else None, 'error': None}
    except Exception: return {'data': None, 'error': {'message': 'saida inesperada: ' + o[:200]}}
MOCK = r"""(function(){function mk(url,key,opts){var cid=(opts&&opts.global&&opts.global.headers&&opts.global.headers['x-cidade'])||null,uid=null,mail='t@t';
try{uid=localStorage.getItem('__uid')||null;mail=localStorage.getItem('__email')||mail;}catch(e){}
var sess=uid?{user:{id:uid,email:mail},access_token:'t'}:null;window.__rpcs=window.__rpcs||[];
return{auth:{getSession:function(){return Promise.resolve({data:{session:sess},error:null});},onAuthStateChange:function(cb){return{data:{subscription:{unsubscribe:function(){}}}};},
signInWithPassword:function(){return Promise.resolve({data:{session:null},error:{message:'Invalid login credentials'}});},signOut:function(){sess=null;try{localStorage.removeItem('__uid');}catch(e){}return Promise.resolve({error:null});},
signUp:function(){return Promise.resolve({data:{},error:{message:'mock'}});},updateUser:function(){return Promise.resolve({data:{},error:null});}},
rpc:function(fn,args){window.__rpcs.push(fn);return fetch('/__rpc',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({fn:fn,args:args||{},uid:sess?sess.user.id:null,cid:cid})}).then(function(r){return r.json();});},
storage:{from:function(){return{upload:function(){return Promise.resolve({data:{},error:null});},getPublicUrl:function(p){return{data:{publicUrl:'/x/'+p}};},remove:function(){return Promise.resolve({error:null});}};}}};}
window.supabase={createClient:mk};})();"""
def servidor(site, porta, db, ambiente='testes'):
    class H(http.server.BaseHTTPRequestHandler):
        def log_message(self, *a): pass
        def _manda(self, cod, corpo, tipo):
            self.send_response(cod); self.send_header('Content-Type', tipo); self.send_header('Content-Length', str(len(corpo))); self.send_header('Cache-Control', 'no-store'); self.end_headers(); self.wfile.write(corpo)
        def do_POST(self):
            n = int(self.headers.get('Content-Length') or 0); b = json.loads(self.rfile.read(n) or b'{}')
            if self.path == '/__rpc': return self._manda(200, json.dumps(rpc(db, b.get('fn'), b.get('args'), b.get('uid'), b.get('cid'))).encode(), 'application/json')
            self._manda(404, b'{}', 'application/json')
        def do_GET(self):
            p = self.path.split('?')[0].split('#')[0]
            if p == '/config.js': return self._manda(200, ("window.CIRCUITO={url:'http://banco.local',key:'k',site:''%s};" % (",ambiente:'testes'" if ambiente else '')).encode(), 'application/javascript')
            if p == '/__sb.js': return self._manda(200, MOCK.encode(), 'application/javascript')
            f = os.path.normpath(os.path.join(site, p.lstrip('/')))
            if not f.startswith(os.path.normpath(site)): return self._manda(403, b'', 'text/plain')
            if os.path.isdir(f): f = os.path.join(f, 'index.html')
            if not os.path.isfile(f): return self._manda(404, b'nao achei', 'text/plain')
            self._manda(200, open(f, 'rb').read(), (mimetypes.guess_type(f)[0] or 'application/octet-stream') + ('; charset=utf-8' if f.endswith(('.html', '.js', '.css', '.json', '.txt', '.xml', '.svg')) else ''))
    class S(socketserver.ThreadingMixIn, http.server.HTTPServer): daemon_threads = True; allow_reuse_address = True
    s = S(('127.0.0.1', porta), H); threading.Thread(target=s.serve_forever, daemon=True).start(); return s
async def rotas(ctx, base):
    async def r(route):
        u = route.request.url
        if u.startswith(base): return await route.continue_()
        if 'supabase-js' in u: return await route.fulfill(status=200, content_type='application/javascript', body=MOCK)
        await route.abort()
    await ctx.route('**/*', r)
async def abre(br, base, caminho, uid=None, w=1280, h=900, espera=900, email='dono@teste.com'):
    ctx = await br.new_context(viewport={'width': w, 'height': h}, device_scale_factor=1)
    await rotas(ctx, base)
    if uid: await ctx.add_init_script("try{localStorage.setItem('__uid','%s');localStorage.setItem('__email','%s');}catch(e){}" % (uid, email))
    pg = await ctx.new_page(); erros = []
    pg.on('pageerror', lambda e: erros.append('pageerror: ' + str(e)[:300]))
    pg.on('console', lambda m: erros.append('console: ' + m.text[:300]) if m.type == 'error' and 'ERR_FAILED' not in m.text and 'Failed to load resource' not in m.text else None)
    await pg.goto(base + caminho); await pg.wait_for_timeout(espera)
    return pg, erros
