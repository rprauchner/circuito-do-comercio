-- =====================================================================
-- 69 - PUBLICAR OFERTA NO INSTAGRAM
-- Rode DEPOIS do 68.
-- O que faz: a administração da plataforma publica uma oferta da vitrine
--   no Instagram do Circuito, com a loja convidada como colaboradora.
--   - Só a administração da plataforma publica. Entidades e lojas não.
--   - As chaves do Instagram ficam guardadas no banco (tabela segredos),
--     fora do alcance do site. Nenhuma função devolve a chave.
--   - Cada publicação fica registrada (tabela instagram_posts).
-- Não muda nada do que já existe: só cria coisas novas.
-- Depois de rodar, conecte o Instagram uma vez (instruções à parte).
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
begin
  if to_regprocedure('public._so_plataforma()') is null or to_regclass('public.ofertas') is null or to_regclass('public.segredos') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes os scripts até o 68.';
  end if;
end $conf$;

-- o banco precisa conseguir chamar a Meta
do $ext$
begin
  create extension if not exists http with schema extensions;
exception when others then
  raise notice 'Não consegui ativar a extensão http sozinho (%). Ative em Database > Extensions > http.', sqlerrm;
end $ext$;

alter table public.lojas add column if not exists instagram text;

create table if not exists public.instagram_posts (
  id bigint generated always as identity primary key,
  oferta bigint references public.ofertas(id) on delete set null,
  loja uuid references public.lojas(id) on delete set null,
  produto text not null,
  imagem_url text not null,
  legenda text not null,
  colaborador text,
  container_id text,
  media_id text,
  permalink text,
  situacao text not null default 'preparando' check (situacao in ('preparando', 'publicado', 'erro')),
  erro text,
  criado_por uuid,
  criado_em timestamptz not null default now(),
  publicado_em timestamptz
);
alter table public.instagram_posts enable row level security;
revoke all on public.instagram_posts from public, anon, authenticated;
create index if not exists instagram_posts_oferta on public.instagram_posts (oferta);

-- texto para dentro de um endereço (acentos e símbolos viram %XX)
create or replace function public._urlenc(t text) returns text
language sql immutable as $f$
  select coalesce(string_agg(case when x.ch ~ '^[A-Za-z0-9_.~-]$' then x.ch
                                  else upper(regexp_replace(encode(convert_to(x.ch, 'UTF8'), 'hex'), '(..)', '%\1', 'g')) end, '' order by x.i), '')
    from regexp_split_to_table(coalesce(t, ''), '') with ordinality as x(ch, i)
$f$;

-- uma chamada de rede. Fica separada para o resto não depender da extensão.
-- A extensão http tem funções com o mesmo nome e parâmetros diferentes, então a busca é pelo catálogo e a chamada diz o tipo de cada parâmetro.
create or replace function public._ig_http(p_metodo text, p_url text, p_corpo text default null) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare v_esq text; v_status integer; v_txt text;
begin
  select n.nspname into v_esq from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where p.proname = 'http_post' and n.nspname in ('extensions', 'public')
     and exists (select 1 from pg_proc g where g.proname = 'http_get' and g.pronamespace = p.pronamespace)
   order by (n.nspname = 'extensions') desc limit 1;
  if v_esq is null then
    raise exception 'O banco ainda não consegue chamar o Instagram: ative a extensão http em Database > Extensions.';
  end if;
  begin execute format('select %I.http_set_curlopt(%L::varchar, %L::varchar)', v_esq, 'CURLOPT_TIMEOUT_MS', '6500'); exception when others then null; end;
  if p_metodo = 'GET' then
    execute format('select status, content::text from %I.http_get($1::varchar)', v_esq) into v_status, v_txt using p_url;
  else
    execute format('select status, content::text from %I.http_post($1::varchar, $2::varchar, $3::varchar)', v_esq) into v_status, v_txt
      using p_url, coalesce(p_corpo, ''), 'application/x-www-form-urlencoded';
  end if;
  return jsonb_build_object('status', v_status, 'corpo', case when v_txt ~ '^\s*[\{\[]' then v_txt::jsonb else to_jsonb(v_txt) end);
exception when others then
  if sqlerrm like 'O banco ainda não consegue%' then raise; end if;
  raise exception 'Não consegui falar com o Instagram agora (%). Tente de novo em instantes.', left(regexp_replace(sqlerrm, '(access_token|client_secret|fb_exchange_token)=[^& ]+', '\1=…', 'g'), 160);
end $f$;

-- chamada à Meta com a chave guardada. Tenta a chave da Página e, se ela for recusada, a do usuário.
create or replace function public._ig_api(p_metodo text, p_caminho text, p_params jsonb default '{}'::jsonb) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare v_base constant text := 'https://graph.facebook.com/v27.0/';
        q text; tk text; ch text; r jsonb; e jsonb; tentou boolean := false;
begin
  select string_agg(_urlenc(k) || '=' || _urlenc(v), '&') into q from jsonb_each_text(coalesce(p_params, '{}'::jsonb)) as t(k, v);
  foreach ch in array array['instagram_token_pagina', 'instagram_token_usuario'] loop
    select valor into tk from segredos where chave = ch;
    if tk is null then continue; end if;
    tentou := true;
    if p_metodo = 'GET' then r := _ig_http('GET', v_base || p_caminho || '?' || concat_ws('&', q, 'access_token=' || _urlenc(tk)));
    else r := _ig_http('POST', v_base || p_caminho, concat_ws('&', q, 'access_token=' || _urlenc(tk))); end if;
    e := case when jsonb_typeof(r->'corpo') = 'object' then r->'corpo'->'error' end;
    if e is null then
      if coalesce((r->>'status')::integer, 0) >= 400 then raise exception 'O Instagram respondeu com erro %.', r->>'status'; end if;
      return r->'corpo';
    end if;
    exit when coalesce(e->>'code', '') not in ('190', '10', '200');   -- só troca de chave quando a chave foi recusada
  end loop;
  if not tentou then raise exception 'O Instagram ainda não está conectado a este banco.'; end if;
  raise exception 'O Instagram recusou: % (código %)', coalesce(e->>'error_user_msg', e->>'message', 'sem detalhes'), coalesce(e->>'code', '?');
end $f$;

revoke all on function public._urlenc(text) from public, anon, authenticated;
revoke all on function public._ig_http(text, text, text) from public, anon, authenticated;
revoke all on function public._ig_api(text, text, jsonb) from public, anon, authenticated;

-- Conexão: roda UMA vez, pelo SQL Editor. Troca a chave curta do Explorador por chaves de longa duração e guarda no banco.
-- A chave secreta do app é usada só nesta troca e NÃO fica guardada.
create or replace function public.instagram_conectar(p_app_id text, p_app_secret text, p_token text) returns text
language plpgsql security definer set search_path = public as $f$
declare v_base constant text := 'https://graph.facebook.com/v27.0/';
        r jsonb; longo text; expira timestamptz; pg jsonb; v_ig text; v_user text; v_pagina text; v_tp text;
begin
  if coalesce(trim(p_app_id), '') = '' or coalesce(trim(p_app_secret), '') = '' or coalesce(trim(p_token), '') = '' then
    raise exception 'Informe o ID do app, a chave secreta do app e o token do Explorador.';
  end if;
  r := _ig_http('GET', v_base || 'oauth/access_token?grant_type=fb_exchange_token&client_id=' || _urlenc(trim(p_app_id)) ||
                '&client_secret=' || _urlenc(trim(p_app_secret)) || '&fb_exchange_token=' || _urlenc(trim(p_token)))->'corpo';
  if jsonb_typeof(r) <> 'object' or r ? 'error' or r->>'access_token' is null then
    raise exception 'A Meta recusou a troca do token: %. Gere um token novo no Explorador e tente de novo.', coalesce(r->'error'->>'message', 'resposta inesperada');
  end if;
  longo := r->>'access_token';
  expira := now() + make_interval(secs => coalesce((r->>'expires_in')::bigint, 5184000));
  r := _ig_http('GET', v_base || 'me/accounts?fields=id,name,access_token,instagram_business_account&access_token=' || _urlenc(longo))->'corpo';
  if jsonb_typeof(r) <> 'object' or r ? 'error' then raise exception 'A Meta recusou a leitura das Páginas: %', coalesce(r->'error'->>'message', 'resposta inesperada'); end if;
  select p into pg from jsonb_array_elements(coalesce(r->'data', '[]'::jsonb)) p where p->'instagram_business_account'->>'id' is not null limit 1;
  if pg is null then raise exception 'Nenhuma Página deste usuário tem um Instagram profissional ligado. Confira o vínculo da Página com o Instagram.'; end if;
  v_ig := pg->'instagram_business_account'->>'id'; v_pagina := pg->>'name'; v_tp := pg->>'access_token';
  r := _ig_http('GET', v_base || v_ig || '?fields=username&access_token=' || _urlenc(longo))->'corpo';
  v_user := case when jsonb_typeof(r) = 'object' then r->>'username' end;
  delete from segredos where chave like 'instagram\_%';
  insert into segredos (chave, valor) values
    ('instagram_conta', v_ig), ('instagram_usuario', coalesce(v_user, '')), ('instagram_pagina', coalesce(v_pagina, '')),
    ('instagram_token_usuario', longo), ('instagram_token_ate', to_char(expira at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'));
  if v_tp is not null then insert into segredos (chave, valor) values ('instagram_token_pagina', v_tp); end if;
  return 'Pronto: Instagram ' || coalesce('@' || nullif(v_user, ''), v_ig) || ' conectado pela Página "' || coalesce(v_pagina, '?') ||
         '". A chave do usuário vale até ' || to_char(expira at time zone 'America/Sao_Paulo', 'DD/MM/YYYY') || '.';
end $f$;
revoke all on function public.instagram_conectar(text, text, text) from public, anon, authenticated;

-- @ do Instagram, sem o arroba; nulo se não parecer um usuário válido
create or replace function public._ig_usuario(t text) returns text
language sql immutable as $f$
  select case when x ~ '^[a-z0-9._]{1,30}$' then x end
    from (select lower(regexp_replace(regexp_replace(trim(coalesce(t, '')), '^(https?://)?(www\.)?instagram\.com/', '', 'i'), '^@|[/?].*$', '', 'g')) as x) s
$f$;
revoke all on function public._ig_usuario(text) from public, anon, authenticated;

-- situação da conexão e as últimas publicações (nunca devolve chave)
create or replace function public.adm_instagram() returns jsonb
language plpgsql security definer set search_path = public as $f$
begin
  perform _so_plataforma();
  return jsonb_build_object(
    'conectado', exists (select 1 from segredos where chave = 'instagram_conta'),
    'usuario', (select nullif(valor, '') from segredos where chave = 'instagram_usuario'),
    'pagina', (select nullif(valor, '') from segredos where chave = 'instagram_pagina'),
    'token_ate', (select valor from segredos where chave = 'instagram_token_ate'),
    'posts', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'oferta', p.oferta, 'produto', p.produto, 'loja', l.nome, 'colaborador', p.colaborador,
                 'situacao', p.situacao, 'erro', p.erro, 'permalink', p.permalink, 'em', p.criado_em) order by p.id desc)
               from (select * from instagram_posts order by id desc limit 30) p left join lojas l on l.id = p.loja), '[]'::jsonb));
end $f$;

-- o que o painel precisa para montar a arte e a legenda de uma oferta
create or replace function public.adm_instagram_oferta(p_oferta bigint) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare o ofertas%rowtype; l lojas%rowtype;
begin
  perform _so_plataforma();
  select * into o from ofertas where id = p_oferta;
  if not found then raise exception 'Oferta não encontrada.'; end if;
  select * into l from lojas where id = o.loja;
  return jsonb_build_object(
    'id', o.id, 'produto', o.produto, 'segmento', o.segmento, 'tipo', o.tipo, 'preco', o.preco, 'preco_antes', o.preco_antes,
    'pix_desconto', o.pix_desconto, 'pagamento', o.pagamento, 'valida_ate', o.valida_ate, 'situacao', o.situacao,
    'foto', (o.fotos)[1], 'fotos', coalesce(cardinality(o.fotos), 0),
    'loja', jsonb_build_object('id', l.id, 'nome', l.nome, 'instagram', l.instagram, 'cidade', l.cidade, 'logo', l.logo),
    'conectado', exists (select 1 from segredos where chave = 'instagram_conta'),
    'usuario', (select nullif(valor, '') from segredos where chave = 'instagram_usuario'),
    'ja', (select jsonb_build_object('em', p.criado_em, 'permalink', p.permalink) from instagram_posts p
            where p.oferta = o.id and p.situacao = 'publicado' order by p.id desc limit 1));
end $f$;

-- passo 1: entrega a imagem e a legenda ao Instagram (ainda não publica)
create or replace function public.adm_instagram_preparar(p_oferta bigint, p_imagem_url text, p_legenda text, p_colaborador text default null, p_convidar boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare o ofertas%rowtype; v_ig text; v_col text; v_leg text := trim(coalesce(p_legenda, '')); par jsonb; r jsonb; v_id bigint; v_conv boolean := false;
begin
  perform _so_plataforma();
  select valor into v_ig from segredos where chave = 'instagram_conta';
  if v_ig is null then raise exception 'O Instagram ainda não está conectado a este banco.'; end if;
  select * into o from ofertas where id = p_oferta;
  if not found then raise exception 'Oferta não encontrada.'; end if;
  if o.situacao <> 'aprovada' then raise exception 'Só dá para publicar oferta que está na vitrine.'; end if;
  if coalesce(p_imagem_url, '') !~ '^https://[a-z0-9.-]+/storage/v1/object/public/instagram/[A-Za-z0-9._/-]+\.jpe?g$' then
    raise exception 'A imagem precisa estar guardada na pasta do Instagram do Circuito.';
  end if;
  if length(v_leg) < 3 then raise exception 'Escreva a legenda do post.'; end if;
  if length(v_leg) > 2200 then raise exception 'A legenda passou de 2.200 letras.'; end if;
  if coalesce(trim(p_colaborador), '') <> '' then
    v_col := _ig_usuario(p_colaborador);
    if v_col is null then raise exception 'O @ da loja não parece um usuário do Instagram. Use só o nome, como lojaexemplo.'; end if;
    update lojas set instagram = v_col where id = o.loja and instagram is distinct from v_col;
  end if;
  if exists (select 1 from instagram_posts where oferta = o.id and situacao = 'preparando' and criado_em > now() - interval '2 minutes') then
    raise exception 'Esta oferta já está sendo publicada. Aguarde um instante.';
  end if;
  par := jsonb_build_object('image_url', p_imagem_url, 'caption', v_leg);
  if v_col is not null and coalesce(p_convidar, true) then
    v_conv := true;
    begin
      r := _ig_api('POST', v_ig || '/media', par || jsonb_build_object('collaborators', jsonb_build_array(v_col)::text));
    exception when others then
      if sqlerrm not like '%(código 100)%' then raise; end if;
      r := _ig_api('POST', v_ig || '/media', par || jsonb_build_object('collaborators', v_col));   -- formato alternativo do convite
    end;
  else
    r := _ig_api('POST', v_ig || '/media', par);
  end if;
  if r->>'id' is null then raise exception 'O Instagram não devolveu o código da publicação.'; end if;
  insert into instagram_posts (oferta, loja, produto, imagem_url, legenda, colaborador, container_id, criado_por)
  values (o.id, o.loja, o.produto, p_imagem_url, v_leg, case when v_conv then v_col end, r->>'id', auth.uid())
  returning id into v_id;
  return jsonb_build_object('post', v_id, 'situacao', 'preparando');
end $f$;

-- passo 2: publica quando o Instagram terminou de processar a imagem; chamado de novo, busca o link do post
create or replace function public.adm_instagram_publicar(p_post bigint) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare p instagram_posts%rowtype; v_ig text; r jsonb; st text; v_err text;
begin
  perform _so_plataforma();
  select * into p from instagram_posts where id = p_post for update;
  if not found then raise exception 'Publicação não encontrada.'; end if;
  select valor into v_ig from segredos where chave = 'instagram_conta';
  if p.situacao = 'erro' then return jsonb_build_object('situacao', 'erro', 'erro', p.erro); end if;
  if p.situacao = 'publicado' then
    if p.permalink is null then
      begin
        r := _ig_api('GET', p.media_id, jsonb_build_object('fields', 'permalink'));
        update instagram_posts set permalink = r->>'permalink' where id = p.id returning permalink into p.permalink;
      exception when others then null; end;
    end if;
    return jsonb_build_object('situacao', 'publicado', 'permalink', p.permalink);
  end if;
  begin
    r := _ig_api('GET', p.container_id, jsonb_build_object('fields', 'status_code,status'));
    st := coalesce(r->>'status_code', 'FINISHED');
    if st = 'IN_PROGRESS' then return jsonb_build_object('situacao', 'preparando'); end if;
    if st <> 'FINISHED' then
      v_err := 'O Instagram não aceitou a imagem (' || st || coalesce(': ' || nullif(r->>'status', ''), '') || ').';
    else
      r := _ig_api('POST', v_ig || '/media_publish', jsonb_build_object('creation_id', p.container_id));
      if r->>'id' is null then v_err := 'O Instagram não confirmou a publicação.'; end if;
    end if;
  exception when others then
    v_err := sqlerrm;
  end;
  if v_err is not null then
    update instagram_posts set situacao = 'erro', erro = left(v_err, 400) where id = p.id;
    return jsonb_build_object('situacao', 'erro', 'erro', left(v_err, 400));
  end if;
  update instagram_posts set situacao = 'publicado', media_id = r->>'id', publicado_em = now() where id = p.id;
  return jsonb_build_object('situacao', 'publicado', 'permalink', null);
end $f$;

revoke all on function public.adm_instagram() from public, anon;
revoke all on function public.adm_instagram_oferta(bigint) from public, anon;
revoke all on function public.adm_instagram_preparar(bigint, text, text, text, boolean) from public, anon;
revoke all on function public.adm_instagram_publicar(bigint) from public, anon;
grant execute on function public.adm_instagram() to authenticated;
grant execute on function public.adm_instagram_oferta(bigint) to authenticated;
grant execute on function public.adm_instagram_preparar(bigint, text, text, text, boolean) to authenticated;
grant execute on function public.adm_instagram_publicar(bigint) to authenticated;

-- quem pode enviar imagem para a pasta do Instagram: só a administração da plataforma
create or replace function public._ig_pode() returns boolean
language sql stable security definer set search_path = public as $f$
  select exists (select 1 from equipe where usuario = auth.uid() and papel = 'adm')
$f$;
revoke all on function public._ig_pode() from public, anon;
grant execute on function public._ig_pode() to authenticated;

-- pasta pública das artes (o Instagram precisa buscar a imagem por um endereço aberto)
do $st$
begin
  if to_regclass('storage.buckets') is null then
    raise notice 'Este banco não tem o Storage do Supabase: a pasta das artes não foi criada.';
    return;
  end if;
  insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('instagram', 'instagram', true, 8388608, array['image/jpeg'])
  on conflict (id) do update set public = true, file_size_limit = 8388608, allowed_mime_types = array['image/jpeg'];
  drop policy if exists "instagram_plataforma_envia" on storage.objects;
  create policy "instagram_plataforma_envia" on storage.objects for insert to authenticated
    with check (bucket_id = 'instagram' and public._ig_pode());
end $st$;

commit;

select 'Pronto: publicação no Instagram instalada. Extensão http: '
       || case when exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where p.proname = 'http_post' and n.nspname in ('extensions', 'public')) then 'ativa' else 'NÃO ativa (ative em Database > Extensions)' end
       || '. Pasta das artes: ' || case when to_regclass('storage.buckets') is null then 'não criada' else 'criada' end
       || '. Falta conectar o Instagram (uma vez).' as resultado;
