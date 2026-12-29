# Trocar a logo da loja em "Minha loja" (script 86): o dono troca e vale na hora; a equipe não troca; imagem ruim é recusada;
# em banco sem o script, o painel avisa em vez de quebrar.
import sys, asyncio, subprocess, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import h, seed
from playwright.async_api import async_playwright
from PIL import Image
BASE = os.environ.get('BASE', 'tprod'); P = 8881; ok = 0; bad = 0
def c(n, cond, x=''):
    global ok, bad
    if cond: ok += 1
    else: bad += 1; print('FALHOU', n, str(x)[:500])
def sql86(D):
    r = subprocess.run(['psql', '-h', '/tmp/pgt', '-p', '54329', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-qAt', D, '-f', h.RAIZ + '/banco/86-trocar-logo-da-loja.sql'], capture_output=True, text=True); assert 'Pronto' in r.stdout, r.stderr
    return r
async def loja(br, base, tok):
    ctx = await br.new_context(viewport={'width': 400, 'height': 850}); await h.rotas(ctx, base)
    await ctx.add_init_script("try{localStorage.setItem('cc-token-loja','%s');localStorage.setItem('cc-app-nao','1')}catch(e){}" % tok)
    pg = await ctx.new_page(); err = []; pg.on('pageerror', lambda e: err.append(str(e)))
    await pg.goto(base + '/loja/'); await pg.wait_for_timeout(3500); return pg, err
async def main():
    Image.new('RGB', (900, 500), '#e6007e').save('/tmp/logo-nova.png'); open('/tmp/nao-imagem.txt', 'w').write('oi')
    D = 'tlg'; h.clone(D, BASE); seed.usuarios(D); seed.liquida(D, itaqui=False); sql86(D); sql86(D)      # duas vezes: pode rodar de novo
    L = h.um(D, "select id from lojas where cidade='sao-borja' and situacao='ativa' order by nome limit 1"); L2 = h.um(D, "select id from lojas where cidade='sao-borja' and situacao='ativa' order by nome offset 1 limit 1")
    h.sq(D, "insert into sessoes_loja(token_hash,loja) values (_hash('tokdono'),'%s')" % L)
    r = h.rpc(D, 'loja_func_salvar', {'p_token': 'tokdono', 'p_id': None, 'p_nome': 'Ana Teste', 'p_apelido': 'Ana'}, None, 'sao-borja'); assert not r['error'], r
    F = h.um(D, "select id from funcionarios where loja='%s' order by id desc limit 1" % L)
    h.sq(D, "insert into sessoes_loja(token_hash,loja) values (_hash('tokfunc'),'%s'); insert into sessao_func(token_hash,funcionario) values (_hash('tokfunc'),%s)" % (L, F))
    antes = h.um(D, "select md5(coalesce(logo,'')) from lojas where id='%s'" % L); outra = h.um(D, "select md5(coalesce(logo,'')) from lojas where id='%s'" % L2)
    px = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='
    # banco: quem pode e o que passa
    for nome, logo in (('svg', 'data:image/svg+xml;base64,PHN2Zy8+'), ('texto solto', 'data:image/png;base64,AAAA"onerror="x'), ('endereço de fora', 'https://exemplo.com/a.png'), ('vazia', ''), ('grande demais', 'data:image/png;base64,' + 'A' * 80000)):
        r = h.rpc(D, 'loja_logo_salvar', {'p_token': 'tokdono', 'p_logo': logo}, None, 'sao-borja'); c('banco recusa logo ' + nome, r['error'] and 'imagem' in str(r['error']), r)
    r = h.rpc(D, 'loja_logo_salvar', {'p_token': 'tokfunc', 'p_logo': px}, None, 'sao-borja'); c('banco: funcionário não troca a logo', bool(r['error']), r)
    r = h.rpc(D, 'loja_logo_salvar', {'p_token': 'inventado', 'p_logo': px}, None, 'sao-borja'); c('banco: sem acesso não troca', bool(r['error']), r)
    c('banco: nada mudou até aqui', h.um(D, "select md5(coalesce(logo,'')) from lojas where id='%s'" % L) == antes)
    B = 'http://127.0.0.1:%d' % P; s = h.servidor(h.SITE, P, D)
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--no-sandbox'])
        pg, err = await loja(br, B, 'tokdono')
        await pg.evaluate("document.querySelector('#admNav [data-ir=\"loja\"]').click()"); await pg.wait_for_timeout(900)
        t = await pg.evaluate("(function(){var c=document.getElementById('lLogoCard');return c&&c.offsetParent?c.innerText.replace(/\\s+/g,' ').trim():null})()")
        c('painel: cartão da logo em Minha loja', t is not None and 'Logo da loja' in t and 'Trocar logo' in t, t)
        await pg.screenshot(path=h.FOTOS + '/lg-minha-loja.png')
        await pg.set_input_files('#lLogoNova', '/tmp/nao-imagem.txt'); await pg.wait_for_timeout(700)
        c('painel: arquivo que não é imagem só avisa', 'Não foi possível ler a imagem' in await pg.evaluate("document.getElementById('toast').innerText") and not await pg.evaluate("document.getElementById('sheetBg').classList.contains('on')"))
        await pg.set_input_files('#lLogoNova', '/tmp/logo-nova.png'); await pg.wait_for_timeout(1200)
        t = await pg.evaluate("document.getElementById('sheet').innerText.replace(/\\s+/g,' ')")
        c('painel: mostra a logo nova antes de trocar', 'Trocar logo' in t and 'Assim a logo aparece para o cliente.' in t and 'Usar esta logo' in t and await pg.evaluate("document.querySelector('#sheet img.sig').src.indexOf('data:image/jpeg;base64,')===0"), t)
        c('painel: só olhar não troca nada', h.um(D, "select md5(coalesce(logo,'')) from lojas where id='%s'" % L) == antes)
        await pg.screenshot(path=h.FOTOS + '/lg-conferir.png')
        await pg.click('#lgSalvar'); await pg.wait_for_timeout(2500)
        nova = h.um(D, "select left(logo,23)||'|'||length(logo) from lojas where id='%s'" % L)
        c('banco: logo trocada, reduzida pelo site', nova.startswith('data:image/jpeg;base64,|') and int(nova.split('|')[1]) < 80000 and h.um(D, "select md5(logo) from lojas where id='%s'" % L) != antes, nova)
        c('banco: a outra loja não mudou', h.um(D, "select md5(coalesce(logo,'')) from lojas where id='%s'" % L2) == outra)
        c('painel: avisa e já mostra a nova', 'Logo trocada.' in await pg.evaluate("document.getElementById('toast').innerText") and await pg.evaluate("(function(){var a=document.querySelector('#lLogoCard img.sig'),b=document.querySelector('#lRaiz .headrow img.sig');return !!a&&!!b&&a.src===b.src&&a.src.indexOf('data:image/jpeg')===0})()"))
        c('painel do dono: sem erros na tela', not err, err); await pg.context.close()
        # quem vê a loja de fora recebe a logo nova
        r = h.rpc(D, 'lojas_publicas', {}, None, 'sao-borja'); pub = [x for x in (r['data'] or []) if x['id'] == L]
        c('mapa público: logo nova', pub and pub[0]['logo'] == h.um(D, "select logo from lojas where id='%s'" % L), r['error'])
        # equipe: não chega em Minha loja
        pg, err = await loja(br, B, 'tokfunc')
        c('equipe: sem Minha loja e sem o botão à vista', await pg.evaluate("!document.querySelector('#admNav [data-ir=\"loja\"]') && !(document.getElementById('lLogoCard')||{}).offsetParent") and not err, err); await pg.context.close(); s.shutdown()
        # banco sem o script 86: o painel avisa
        D0 = 'tlg0'; h.clone(D0, BASE); seed.usuarios(D0); seed.liquida(D0, itaqui=False)
        L0 = h.um(D0, "select id from lojas where cidade='sao-borja' and situacao='ativa' order by nome limit 1"); h.sq(D0, "insert into sessoes_loja(token_hash,loja) values (_hash('tokdono'),'%s')" % L0)
        s = h.servidor(h.SITE, P + 1, D0); pg, err = await loja(br, 'http://127.0.0.1:%d' % (P + 1), 'tokdono')
        await pg.evaluate("document.querySelector('#admNav [data-ir=\"loja\"]').click()"); await pg.wait_for_timeout(900)
        await pg.set_input_files('#lLogoNova', '/tmp/logo-nova.png'); await pg.wait_for_timeout(1200); await pg.click('#lgSalvar'); await pg.wait_for_timeout(1500)
        t = await pg.evaluate("document.getElementById('lgErr').innerText")
        c('sem o script 86: aviso claro, sem quebrar', t == 'A troca de logo ainda não está ligada. Fale com a organização.' and not err, (t, err)); await pg.context.close(); s.shutdown(); await br.close()
    print('trocar logo:', ok, 'ok,', bad, 'com problema')
asyncio.run(main())
