-- Dá CNPJ fictício e senha às empresas de exemplo, para entrar no painel delas na apresentação.
-- CNPJ: 00.000.000/0001-01 (DEMO01) até 00.000.000/0001-20 (DEMO20). Senha: a que estiver abaixo.
update public.lojas
set cnpj = '000000000001' || substr(codigo, 5),
    sal = 'demo' || codigo,
    senha_hash = public._hash('demo' || codigo || 'demo2026'),   -- troque demo2026 pela senha que quiser (mínimo 6 caracteres)
    tentativas = 0, bloqueado_ate = null
where demo and codigo like 'DEMO%';

select nome, '00.000.000/0001-' || substr(codigo, 5) as cnpj_para_login from public.lojas where demo and codigo like 'DEMO%' order by codigo;
