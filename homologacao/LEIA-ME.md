# Ambiente de testes (homologação)

Uma cópia do Circuito separada do site real, para testar cada mudança antes de ela chegar aos clientes e lojas. O banco é outro, o site é outro e os dados são fictícios.

A regra daqui para frente:

1. Todo script novo roda **primeiro na homologação**. Você confere no site de testes.
2. Só depois roda no banco real.
3. O mesmo vale para o site: o zip novo sobe primeiro no projeto de testes.

O site de testes mostra uma faixa vermelha no topo, **AMBIENTE DE TESTES**, para não haver confusão.

---

## Montar uma vez (cerca de 30 minutos)

### 1. Banco de testes (Supabase)

1. No Supabase, clique em **New project** (pode ser na mesma organização).
   - Nome: `circuito-homologacao`
   - Região: South America (São Paulo)
   - O plano gratuito serve. Ele pausa depois de uma semana sem uso; para voltar, é só clicar em **Restore** no painel.
2. **Authentication → Sign In / Providers → Email**: desligue **Confirm email** e salve.
3. **SQL Editor → New query**: abra `parte-1.sql`, copie tudo, cole e clique em **Run**. Repita com `parte-2.sql`, `parte-3.sql` e `parte-4.sql`, **nesta ordem**.
   - A última linha da parte 4 deve dizer "Pronto: histórico de ações da administração ativo."
   - A parte 1 se recusa a rodar num banco que já tem o Circuito. É a trava que impede rodar no projeto real por engano.
4. **Authentication → Users → Add user → Create new user**: um e-mail e uma senha de teste, marque **Auto Confirm User**.
5. **SQL Editor**, trocando pelo e-mail criado:
   ```sql
   select tornar_adm('email-de-teste@exemplo.com');
   ```
6. **Project Settings → API Keys**: copie a **Project URL** e a **Publishable key** deste projeto de testes. Nunca a secret.

### 2. Site de testes (Cloudflare Pages)

1. Abra `site-homologacao.zip`, abra o `config.js` no Bloco de Notas e cole a URL e a Publishable key **do projeto de testes**. Não mexa na linha `ambiente: 'testes'`. Salve e feche o zip.
2. Cloudflare: **Workers & Pages → Create application → Get started → Drag and drop your files**. Nome do projeto: `circuito-homologacao`. Envie o zip.
3. O endereço fica parecido com `circuito-homologacao.pages.dev`. Os painéis são os mesmos: `/loja/`, `/entidade/`, `/adm/`.

Depois de montar, me mande a **URL** e a **Publishable key** do projeto de testes (as duas são públicas, não são segredo). Assim, nas próximas entregas eu mando o zip de testes já pronto, junto com o de produção.

---

## O que vem nas partes

As partes 1 a 4 são os mesmos scripts do banco real (do 1 ao 60), na ordem em que foram testados, com os dados fictícios de demonstração. A única diferença: no script 30 fica de fora a limpeza que foi feita para o Natal real.

Se no banco real você rodou o `51-desfazer-voltar-para-5-minutos.sql`, rode-o também na homologação, para os dois ficarem iguais.

---

## Scripts que são só da homologação

Nunca rodam no banco real. Cada um confere isso antes e para sozinho se estiver no lugar errado.

| Arquivo | Para que serve |
|---|---|
| `marcar-ambiente-de-testes.sql` | Marca este banco como de testes: é o que deixa as limpezas funcionarem aqui. |
| `teste-entidade-ficticia.sql` | Cria uma entidade fictícia para testar o painel da entidade. |
| `demonstracao-lab-fecomercio.sql` | Cria a "Cidade Exemplo" (`/exemplo/`), usada na demonstração para o Lab Fecomércio. |
| `demonstracao-liquida.sql` | Enche a Liquida de São Borja com ofertas, visitas, reservas e vendas de exemplo, para ver a tela de Resultados com números. Rode depois do script 78. |
