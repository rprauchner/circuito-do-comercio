-- =====================================================================
-- CIRCUITO DO COMÉRCIO · proteções contra fraude
-- Rode no SQL Editor DEPOIS do 14-relatorios-crm.sql (uma única vez).
--  * CNPJ precisa ter dígitos verificadores válidos (também vale para o formato alfanumérico).
--  * Cada vale-compras: no máximo R$ 500,00. Total por loja na edição: no máximo R$ 5.000,00.
--  * Entrega já registrada não pode ser registrada de novo (só desfazer).
--  * Nova função adm_alertas: aba Alertas do painel da administração.
-- =====================================================================

-- ---------- 1) CNPJ com dígitos verificadores ----------
create or replace function public._cnpj_valido(p text) returns boolean
language plpgsql immutable as $$
declare s text := upper(regexp_replace(coalesce(p, ''), '[^0-9A-Za-z]', '', 'g'));
        i int; v int; soma int; d1 int; d2 int;
        pesos1 int[] := array[5,4,3,2,9,8,7,6,5,4,3,2];
        pesos2 int[] := array[6,5,4,3,2,9,8,7,6,5,4,3,2];
begin
  if length(s) <> 14 or substr(s, 13, 2) !~ '^[0-9]{2}$' then return false; end if;
  soma := 0;
  for i in 1..12 loop
    v := ascii(substr(s, i, 1)) - 48;
    if v < 0 or v > 35 then return false; end if;
    soma := soma + v * pesos1[i];
  end loop;
  d1 := case when soma % 11 < 2 then 0 else 11 - soma % 11 end;
  if d1 <> substr(s, 13, 1)::int then return false; end if;
  soma := 0;
  for i in 1..13 loop
    soma := soma + (ascii(substr(s, i, 1)) - 48) * pesos2[i];
  end loop;
  d2 := case when soma % 11 < 2 then 0 else 11 - soma % 11 end;
  return d2 = substr(s, 14, 1)::int;
end $$;

create or replace function public._lojas_cnpj_chk() returns trigger
language plpgsql as $$
begin
  if not new.demo and not _cnpj_valido(new.cnpj) then
    raise exception 'CNPJ inválido. Confira os 14 caracteres e tente de novo.';
  end if;
  return new;
end $$;

drop trigger if exists lojas_cnpj_chk on public.lojas;
create trigger lojas_cnpj_chk before insert or update of cnpj on public.lojas
  for each row execute function public._lojas_cnpj_chk();

-- ---------- 2) limite de valor dos vales ----------
create or replace function public.loja_premio_add(p_token text, p_tipo text, p_valor numeric, p_descricao text, p_qtd int) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_ed bigint; v_nome text; v_valor numeric;
        v_limite_vale constant numeric := 500; v_limite_loja constant numeric := 5000;
begin
  if l.situacao = 'desativada' then raise exception 'Loja desativada pela administração.'; end if;
  select id into v_ed from edicoes where atual;
  if p_qtd is null or p_qtd < 1 or p_qtd > 20 then raise exception 'A quantidade deve ficar entre 1 e 20.'; end if;
  if (select count(*) from premios where edicao = v_ed and loja = l.id) + p_qtd > 60 then raise exception 'Limite de 60 itens por loja. Fale com a administração.'; end if;
  if p_tipo = 'vale' then
    if p_valor is null or p_valor <= 0 then raise exception 'Informe o valor do vale-compras.'; end if;
    if p_valor > v_limite_vale then raise exception 'Cada vale-compras pode ter no máximo R$ 500,00. Para valor maior, fale com a administração.'; end if;
    v_valor := round(p_valor, 2);
    if (select coalesce(sum(valor), 0) from premios where edicao = v_ed and loja = l.id) + v_valor * p_qtd > v_limite_loja then
      raise exception 'Sua loja chegaria a mais de R$ 5.000,00 em vales-compras nesta edição. Reduza a quantidade ou o valor.';
    end if;
    v_nome := 'Vale-compras de R$ ' || replace(to_char(v_valor, 'FM999999990.00'), '.', ',');
  elsif p_tipo = 'brinde' then
    v_nome := trim(coalesce(p_descricao, ''));
    if length(v_nome) < 3 then raise exception 'Descreva o brinde.'; end if;
    if length(v_nome) > 80 then raise exception 'Descreva o brinde em até 80 caracteres.'; end if;
  else
    raise exception 'Escolha brinde ou vale-compras.';
  end if;
  insert into premios (edicao, nome, loja, valor, situacao) select v_ed, v_nome, l.id, v_valor, 'pendente' from generate_series(1, p_qtd);
end $$;

-- ---------- 3) entrega não pode ser registrada duas vezes ----------
create or replace function public.registrar_entrega(p_token text, p_premio bigint, p_entregue boolean) returns void
language plpgsql security definer set search_path = public as $$
declare l lojas%rowtype := _loj(p_token); v_ja timestamptz;
begin
  if not exists (select 1 from premios p join sorteios s on s.id = p.sorteio where p.id = p_premio and p.loja = l.id and s.cupom is not null) then
    raise exception 'Vale-compras não encontrado ou ainda não sorteado.';
  end if;
  select entregue_em into v_ja from premios where id = p_premio;
  if coalesce(p_entregue, true) then
    if v_ja is not null then
      raise exception 'Esta entrega já foi registrada em %.', to_char(v_ja at time zone 'America/Sao_Paulo', 'DD/MM "às" HH24:MI');
    end if;
    update premios set entregue_em = now() where id = p_premio;
  else
    update premios set entregue_em = null where id = p_premio;
  end if;
end $$;

-- ---------- 4) alertas para a administração ----------
create or replace function public.adm_alertas() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_ed bigint; r jsonb := '[]'::jsonb;
begin
  perform _so_adm();
  select id into v_ed from edicoes where atual;
  -- loja com 20 ou mais compras carimbadas na mesma hora
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'alto', 'titulo', 'Muitas compras em uma hora',
          'detalhe', l.nome || ': ' || x.n || ' compras entre ' || to_char(x.h at time zone 'America/Sao_Paulo', 'DD/MM HH24:MI') || ' e ' || to_char((x.h + interval '1 hour') at time zone 'America/Sao_Paulo', 'HH24:MI') || '.') order by x.n desc)
        from (select k.loja, date_trunc('hour', k.criado_em) h, count(*) n from carimbos k
              where k.edicao = v_ed and k.tipo = 'compra' group by 1, 2 having count(*) >= 20) x
        join lojas l on l.id = x.loja), '[]'::jsonb);
  -- cliente com 5 carimbos em menos de 10 minutos
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'alto', 'titulo', 'Carimbos em rajada',
          'detalhe', c.nome || ' (' || c.whatsapp || '): ' || x.n || ' carimbos em ' || extract(minute from x.dur)::int || ' min.') order by x.n desc)
        from (select k.cliente, count(*) n, max(k.criado_em) - min(k.criado_em) dur from carimbos k
              where k.edicao = v_ed group by k.cliente having count(*) >= 5 and max(k.criado_em) - min(k.criado_em) < interval '10 minutes') x
        join clientes c on c.id = x.cliente), '[]'::jsonb);
  -- ganhador de prêmio que nunca fez compra
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'medio', 'titulo', 'Ganhador sem nenhuma compra carimbada',
          'detalhe', s.ordem || 'º prêmio: cupom ' || lpad(q.numero::text, 4, '0') || ', ' || c.nome || ' (' || c.whatsapp || ').') order by s.ordem)
        from sorteios s join cupons q on q.id = s.cupom join clientes c on c.id = q.cliente
        where s.edicao = v_ed and not exists (select 1 from carimbos k where k.edicao = v_ed and k.cliente = c.id and k.tipo = 'compra')), '[]'::jsonb);
  -- nomes iguais com números diferentes
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'baixo', 'titulo', 'Nome repetido em passaportes diferentes',
          'detalhe', x.nome || ': ' || x.n || ' cadastros. Confira se é a mesma pessoa.') order by x.nome)
        from (select min(nome) nome, count(*) n from clientes where array_length(regexp_split_to_array(trim(nome), '\s+'), 1) >= 2
              group by lower(trim(nome)) having count(*) > 1) x), '[]'::jsonb);
  -- loja perto do limite de vales
  r := r || coalesce((select jsonb_agg(jsonb_build_object('nivel', 'baixo', 'titulo', 'Loja perto do limite de vales',
          'detalhe', l.nome || ': R$ ' || translate(to_char(x.total, 'FM999G999G990D00'), ',.', '.,') || ' de R$ 5.000,00.') order by x.total desc)
        from (select loja, sum(valor) total from premios where edicao = v_ed and valor is not null group by loja having sum(valor) >= 4000) x
        join lojas l on l.id = x.loja), '[]'::jsonb);
  return r;
end $$;

revoke execute on function public._cnpj_valido(text), public.loja_premio_add(text, text, numeric, text, int), public.registrar_entrega(text, bigint, boolean), public.adm_alertas()
  from public, anon, authenticated;
grant execute on function public.loja_premio_add(text, text, numeric, text, int), public.registrar_entrega(text, bigint, boolean) to anon, authenticated;
grant execute on function public.adm_alertas() to authenticated;
