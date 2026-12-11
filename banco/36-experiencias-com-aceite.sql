-- =====================================================================
-- CIRCUITO DO COMÉRCIO · Experiências: a organização aceita e edita
-- Rode no SQL Editor, uma vez, DEPOIS do 35-resumo-dos-premios.sql.
--
-- - A experiência que a loja escreve (ou altera) fica "aguardando a
--   organização" e só aparece no mapa e no passaporte depois de aceita.
-- - A organização pode corrigir o texto (português e espanhol), aceitar
--   ou remover.
-- - As experiências que já estão no ar hoje continuam no ar (entram como
--   aceitas); a organização pode editá-las ou removê-las quando quiser.
-- =====================================================================

alter table lojas add column if not exists experiencia_ok boolean not null default false;
-- só na primeira vez: o que já estava publicado continua publicado
do $$ begin
  if not exists (select 1 from lojas where experiencia_ok) then
    update lojas set experiencia_ok = true where nullif(trim(coalesce(experiencia, '')), '') is not null;
  end if;
end $$;

-- público: só experiência aceita
create or replace function public.lojas_publicas() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'nome', l.nome, 'sigla', l.sigla, 'logo', l.logo,
           'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato,
           'experiencia', case when l.experiencia_ok then l.experiencia end, 'experiencia_es', case when l.experiencia_ok then l.experiencia_es end,
           'lat', l.lat, 'lng', l.lng) order by l.nome), '[]'::jsonb)
  from lojas l where l.situacao = 'ativa' and not l.teste
$$;

-- loja: ao mudar o texto, volta para a organização
CREATE OR REPLACE FUNCTION public.loja_dados_salvar(p_token text, p_endereco text, p_horario text, p_contato text, p_lat double precision, p_lng double precision, p_experiencia text, p_experiencia_es text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare l lojas%rowtype := _loj(p_token); v_exp text := nullif(trim(coalesce(p_experiencia, '')), ''); v_es text := nullif(trim(coalesce(p_experiencia_es, '')), '');
begin
  if length(trim(coalesce(p_endereco, ''))) < 5 then raise exception 'Informe o endereço da loja.'; end if;
  if length(trim(coalesce(p_horario, ''))) < 3 then raise exception 'Informe o horário de funcionamento.'; end if;
  if length(regexp_replace(coalesce(p_contato, ''), '[^0-9]', '', 'g')) < 8 then raise exception 'Informe um telefone de contato da loja.'; end if;
  if not _pos_ok(p_lat, p_lng) then raise exception 'Posição no mapa inválida.'; end if;
  if length(v_exp) > 300 or length(v_es) > 300 then raise exception 'Descreva a experiência em até 300 caracteres.'; end if;
  update lojas set endereco = trim(p_endereco), horario = trim(p_horario), contato = trim(p_contato), lat = p_lat, lng = p_lng,
    experiencia = v_exp, experiencia_es = case when p_experiencia_es is null then experiencia_es else v_es end,
    experiencia_ok = case when v_exp is not distinct from l.experiencia then experiencia_ok else false end   -- texto novo ou alterado volta para a organização
  where id = l.id;
end $$;

-- painel da loja: informa se a experiência já foi aceita
CREATE OR REPLACE FUNCTION public.painel_loja(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare l lojas%rowtype := _loj(p_token); e edicoes%rowtype;
begin
  select * into e from edicoes where atual;
  delete from leituras where loja = l.id and criado_em < now() - interval '20 minutes';
  return jsonb_build_object(
    'loja', jsonb_build_object('nome', l.nome, 'sigla', l.sigla, 'codigo', l.codigo, 'logo', l.logo, 'situacao', l.situacao,
                               'endereco', l.endereco, 'horario', l.horario, 'contato', l.contato, 'experiencia', l.experiencia, 'experiencia_ok', l.experiencia_ok, 'lat', l.lat, 'lng', l.lng),
    'edicao', _ed_json(e),
    'leituras', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', c.nome, 'em', r.criado_em,
                   'tem_visita', exists (select 1 from carimbos k where k.edicao = e.id and k.cliente = r.cliente and k.loja = l.id and k.tipo = 'visita')) order by r.criado_em)
                 from leituras r join clientes c on c.id = r.cliente where r.edicao = e.id and r.loja = l.id), '[]'::jsonb),
    'visitas', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'visita'),
    'compras', (select count(*) from carimbos where edicao = e.id and loja = l.id and tipo = 'compra'),
    'ultimos', coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('nome', c.nome, 'tipo', k.tipo, 'em', k.criado_em) j
                 from carimbos k join clientes c on c.id = k.cliente where k.edicao = e.id and k.loja = l.id order by k.criado_em desc, k.id desc limit 8) x), '[]'::jsonb),
    'entregas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'valor', p.valor, 'premio', p.nome, 'ordem', s.ordem, 'numero', q.numero, 'nome', c.nome, 'entregue_em', p.entregue_em)
                   order by (p.entregue_em is not null), s.ordem, p.id)
                 from premios p join sorteios s on s.id = p.sorteio join cupons q on q.id = s.cupom join clientes c on c.id = q.cliente
                 where p.loja = l.id and s.edicao = e.id), '[]'::jsonb),
    'ofertas', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'valor', p.valor, 'situacao', p.situacao,
                   'ordem', (select s.ordem from sorteios s where s.id = p.sorteio)) order by p.id)
                 from premios p where p.edicao = e.id and p.loja = l.id), '[]'::jsonb));
end $$;

-- organização: lista (pendentes primeiro), editar, aceitar, remover
create or replace function public.adm_experiencias() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'experiencia', experiencia, 'experiencia_es', experiencia_es, 'ok', experiencia_ok) order by experiencia_ok, nome)
    from lojas where situacao <> 'desativada' and not teste and nullif(trim(coalesce(experiencia, '')), '') is not null), '[]'::jsonb);
end $$;

create or replace function public.adm_experiencia_salvar(p_loja uuid, p_texto text, p_texto_es text default null) returns void
language plpgsql security definer set search_path = public as $$
declare v text := nullif(trim(coalesce(p_texto, '')), ''); v_es text := nullif(trim(coalesce(p_texto_es, '')), '');
begin
  perform _so_adm();
  if v is null then raise exception 'Escreva a experiência, ou use Remover.'; end if;
  if length(v) > 300 or length(v_es) > 300 then raise exception 'Use até 300 caracteres.'; end if;
  update lojas set experiencia = v, experiencia_es = v_es, experiencia_ok = true where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
end $$;

create or replace function public.adm_experiencia_remover(p_loja uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _so_adm();
  update lojas set experiencia = null, experiencia_es = null, experiencia_ok = false where id = p_loja;
  if not found then raise exception 'Loja não encontrada.'; end if;
end $$;

revoke execute on function public.adm_experiencia_salvar(uuid, text, text), public.adm_experiencia_remover(uuid) from public, anon, authenticated;
grant execute on function public.adm_experiencia_salvar(uuid, text, text), public.adm_experiencia_remover(uuid) to authenticated;
