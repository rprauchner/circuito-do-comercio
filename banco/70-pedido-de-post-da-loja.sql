-- =====================================================================
-- 70 - PEDIDO DE POST DA LOJA
-- Rode DEPOIS do 69.
-- O que faz: a loja pede, no painel dela, que uma oferta seja publicada
--   no Instagram do Circuito. O pedido não publica nada: entra numa fila
--   que só a administração da plataforma vê, e ela publica ou recusa.
--   - Só oferta que está na vitrine e tem foto pode ser pedida.
--   - Um pedido por oferta. Recusado, a loja pode pedir de novo.
--   - A loja informa o @ dela, que fica no cadastro.
-- Seguro: confere as funções antes; se algo estiver diferente, não altera nada.
-- Pode rodar mais de uma vez.
-- =====================================================================
begin;

do $conf$
declare r record; v text; ruins text := '';
begin
  if to_regclass('public.instagram_posts') is null or to_regprocedure('public._ig_usuario(text)') is null then
    raise exception 'NADA FOI ALTERADO. Rode antes o script 69-publicar-no-instagram.sql.';
  end if;
  if to_regclass('public.instagram_pedidos') is null then      -- primeira vez: as funções do 69 precisam estar como foram entregues
    for r in select * from (values
      ('adm_instagram', '664b12e57565e8772b2ae1b7863f24eb'),
      ('adm_instagram_publicar', 'cd536c43f11160d3d17078d4a0a2e414')
    ) t(nome, antes) loop
      select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname = r.nome;
      if v is distinct from r.antes then ruins := ruins || ' ' || r.nome; end if;
    end loop;
    if ruins <> '' then raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins; end if;
  end if;
end $conf$;

create table if not exists public.instagram_pedidos (
  id bigint generated always as identity primary key,
  oferta bigint not null unique references public.ofertas(id) on delete cascade,
  loja uuid not null references public.lojas(id) on delete cascade,
  situacao text not null default 'pedido' check (situacao in ('pedido', 'publicado', 'recusado')),
  motivo text,
  post bigint references public.instagram_posts(id) on delete set null,
  pedido_em timestamptz not null default now(),
  resolvido_em timestamptz
);
alter table public.instagram_pedidos enable row level security;
revoke all on public.instagram_pedidos from public, anon, authenticated;
create index if not exists instagram_pedidos_loja on public.instagram_pedidos (loja);

-- o Instagram conectado atende uma cidade (a do perfil). Sem registro, é São Borja.
create or replace function public._ig_cidade() returns text
language sql stable security definer set search_path = public as $f$
  select coalesce((select nullif(valor, '') from segredos where chave = 'instagram_cidade'), 'sao-borja')
$f$;
revoke all on function public._ig_cidade() from public, anon, authenticated;

-- painel da loja: o pedido está disponível? qual o @ guardado? como estão os pedidos das minhas ofertas?
create or replace function public.loja_instagram(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare l lojas%rowtype := _loj(p_token);
begin
  return jsonb_build_object(
    'disponivel', exists (select 1 from segredos where chave = 'instagram_conta') and l.cidade = _ig_cidade() and _liq_pode_loja(l),
    'perfil', (select nullif(valor, '') from segredos where chave = 'instagram_usuario'),
    'instagram', l.instagram,
    'sem_foto', coalesce((select jsonb_agg(o.id) from ofertas o where o.loja = l.id and coalesce(cardinality(o.fotos), 0) = 0), '[]'::jsonb),
    'pedidos', coalesce((select jsonb_object_agg(q.oferta::text, jsonb_build_object('situacao', q.situacao, 'motivo', q.motivo, 'em', q.pedido_em,
                    'permalink', (select p.permalink from instagram_posts p where p.id = q.post)))
                 from instagram_pedidos q where q.loja = l.id), '{}'::jsonb));
end $f$;

-- a loja pede o post de uma oferta
create or replace function public.loja_instagram_pedir(p_token text, p_oferta bigint, p_instagram text default null) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare l lojas%rowtype := _loj(p_token); o ofertas%rowtype; v_col text; q instagram_pedidos%rowtype;
begin
  if not exists (select 1 from segredos where chave = 'instagram_conta') or l.cidade <> _ig_cidade() or not _liq_pode_loja(l) then
    raise exception 'O pedido de post ainda não está disponível para a sua loja.';
  end if;
  select * into o from ofertas where id = p_oferta and loja = l.id;
  if not found then raise exception 'Oferta não encontrada.'; end if;
  if o.situacao <> 'aprovada' then raise exception 'Só dá para pedir o post de uma oferta que está na vitrine.'; end if;
  if o.valida_ate is not null and o.valida_ate < (now() at time zone 'America/Sao_Paulo')::date then raise exception 'Esta oferta está vencida. Renove antes de pedir o post.'; end if;
  if coalesce(cardinality(o.fotos), 0) = 0 then raise exception 'Coloque uma foto na oferta antes de pedir o post.'; end if;
  v_col := _ig_usuario(coalesce(nullif(trim(p_instagram), ''), l.instagram));
  if v_col is null then raise exception 'Informe o @ da sua loja no Instagram, só o nome, como lojaexemplo.'; end if;
  update lojas set instagram = v_col where id = l.id and instagram is distinct from v_col;
  select * into q from instagram_pedidos where oferta = o.id;
  if found then
    if q.situacao = 'pedido' then raise exception 'O post desta oferta já foi pedido. Aguarde a organização.'; end if;
    if q.situacao = 'publicado' then raise exception 'Esta oferta já foi publicada no Instagram.'; end if;
    update instagram_pedidos set situacao = 'pedido', motivo = null, post = null, pedido_em = now(), resolvido_em = null where id = q.id;
  else
    if (select count(*) from instagram_pedidos where loja = l.id and situacao = 'pedido') >= 10 then
      raise exception 'Sua loja já tem 10 pedidos aguardando. Espere a organização publicar antes de pedir mais.';
    end if;
    insert into instagram_pedidos (oferta, loja) values (o.id, l.id);
  end if;
  return jsonb_build_object('situacao', 'pedido', 'instagram', v_col);
end $f$;

-- a administração recusa um pedido, com o motivo que a loja vai ler
create or replace function public.adm_instagram_recusar(p_pedido bigint, p_motivo text) returns void
language plpgsql security definer set search_path = public as $f$
begin
  perform _so_plataforma();
  if length(trim(coalesce(p_motivo, ''))) < 3 then raise exception 'Escreva o motivo, para a loja saber o que ajustar.'; end if;
  update instagram_pedidos set situacao = 'recusado', motivo = left(trim(p_motivo), 300), resolvido_em = now() where id = p_pedido and situacao = 'pedido';
  if not found then raise exception 'Pedido não encontrado ou já resolvido.'; end if;
end $f$;

-- do 69, agora com a fila de pedidos
CREATE OR REPLACE FUNCTION public.adm_instagram()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform _so_plataforma();
  return jsonb_build_object(
    'conectado', exists (select 1 from segredos where chave = 'instagram_conta'),
    'usuario', (select nullif(valor, '') from segredos where chave = 'instagram_usuario'),
    'pagina', (select nullif(valor, '') from segredos where chave = 'instagram_pagina'),
    'token_ate', (select valor from segredos where chave = 'instagram_token_ate'),
    'pedidos', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'oferta', o.id, 'produto', o.produto, 'miniatura', o.miniatura, 'preco', o.preco, 'preco_antes', o.preco_antes,
                 'loja', l.nome, 'instagram', l.instagram, 'em', q.pedido_em, 'na_vitrine', o.situacao = 'aprovada') order by q.pedido_em)
               from instagram_pedidos q join ofertas o on o.id = q.oferta join lojas l on l.id = q.loja where q.situacao = 'pedido'), '[]'::jsonb),
    'posts', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'oferta', p.oferta, 'produto', p.produto, 'loja', l.nome, 'colaborador', p.colaborador,
                 'situacao', p.situacao, 'erro', p.erro, 'permalink', p.permalink, 'em', p.criado_em) order by p.id desc)
               from (select * from instagram_posts order by id desc limit 30) p left join lojas l on l.id = p.loja), '[]'::jsonb));
end $function$;

-- do 69, agora marcando o pedido da loja como atendido
CREATE OR REPLACE FUNCTION public.adm_instagram_publicar(p_post bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
  update instagram_pedidos set situacao = 'publicado', post = p.id, resolvido_em = now() where oferta = p.oferta and situacao = 'pedido';   -- o pedido da loja fica atendido
  return jsonb_build_object('situacao', 'publicado', 'permalink', null);
end $function$;

revoke all on function public.loja_instagram(text) from public;
revoke all on function public.loja_instagram_pedir(text, bigint, text) from public;
grant execute on function public.loja_instagram(text) to anon, authenticated;
grant execute on function public.loja_instagram_pedir(text, bigint, text) to anon, authenticated;
revoke all on function public.adm_instagram_recusar(bigint, text) from public, anon;
grant execute on function public.adm_instagram_recusar(bigint, text) to authenticated;
revoke all on function public.adm_instagram() from public, anon;
revoke all on function public.adm_instagram_publicar(bigint) from public, anon;
grant execute on function public.adm_instagram() to authenticated;
grant execute on function public.adm_instagram_publicar(bigint) to authenticated;

commit;

select 'Pronto: as lojas já podem pedir post no Instagram. Pedidos aguardando: '
       || (select count(*) from instagram_pedidos where situacao = 'pedido') || '.' as resultado;
