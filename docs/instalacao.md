# Circuito do Comércio · como colocar o site no ar

Este pacote tem tudo o que o site precisa:

- `site/` — as páginas (cliente, loja, entidade e adm). É esta pasta que vai para a hospedagem.
- `banco/1-banco.sql` — cria o banco de dados e as regras.
- `banco/2-dados-ficticios.sql`, `banco/demo-50-participantes.sql` e `banco/demo-20-empresas-vales.sql` — dados de exemplo para apresentações.

Tempo estimado: 40 a 60 minutos na primeira vez. Faça na ordem. Os nomes dos menus do Supabase e do Cloudflare podem mudar um pouco; se algum não bater, me mande um print.

---

## Parte 1 · Banco de dados (Supabase)

1. Entre em **supabase.com**, crie uma conta e clique em **New project**.
   - Nome: `circuito-do-comercio`
   - Região: **South America (São Paulo)**
   - Anote a senha do banco em lugar seguro.
2. **Desligue a confirmação por e-mail.** No menu lateral: **Authentication → Sign In / Providers → Email**. Desligue **Confirm email** e salve.
   - O login por e-mail fica só para o adm e as entidades; o provedor **Email** precisa continuar ligado.
3. **Crie o seu usuário de administrador.** **Authentication → Users → Add user → Create new user**. Informe seu e-mail e uma senha forte e marque **Auto Confirm User**.
   - Faça isso antes de divulgar o site.
4. **Crie o banco.** Menu **SQL Editor → New query**. Abra `banco/1-banco.sql` no Bloco de Notas, copie tudo, cole e clique em **Run**. Deve aparecer "Success".
   - Em seguida, do mesmo jeito e nesta ordem, rode o `banco/3-correcao-login-cliente.sql`, o `banco/4-login-loja-cnpj.sql`, o `banco/5-vale-compras.sql`, o `banco/6-premios-e-entrega.sql`, o `banco/7-entidade-minima.sql`, o `banco/8-mapa-lojas.sql`, o `banco/9-premios-lojas-e-compras.sql` e o `banco/10-experiencia.sql`. Eles fazem o cliente entrar com WhatsApp e senha, a loja com CNPJ e senha, e os prêmios virarem conjuntos de vale-compras das lojas, com registro de entrega.
5. **Torne-se administrador.** Nova query, trocando pelo seu e-mail:
   ```sql
   select tornar_adm('seu-email@exemplo.com');
   ```
   Deve responder "Pronto: ... agora é administrador."
6. **Dados fictícios para a apresentação.** Nova query, cole todo o `banco/2-dados-ficticios.sql` e clique em **Run**.
   - Esse arquivo também deixa os carimbos em "Liberado agora", para a demonstração funcionar.
7. **Copie os dois dados de conexão.** Em **Project Settings → API Keys** (ou no botão **Connect**, no topo):
   - **Project URL** (algo como `https://abcdefgh.supabase.co`)
   - **Publishable key** (começa com `sb_publishable_`)
   - Nunca use a chave **secret** no site.
8. Abra `site/config.js` no Bloco de Notas, cole os dois valores no lugar de `COLE_AQUI_...` e salve.

## Parte 2 · Hospedagem (Cloudflare Pages)

1. Crie uma conta em **cloudflare.com**.
2. No painel: **Workers & Pages → Create application → Get started → Drag and drop your files**.
3. Nome do projeto: `circuitodocomercio`. Arraste a pasta **`site`** inteira e clique em **Deploy**.
4. O Cloudflare mostra um endereço parecido com `circuitodocomercio.pages.dev`. **Esse endereço já funciona e serve para a apresentação de amanhã.**

Os quatro acessos:

| Quem | Endereço |
|---|---|
| Cliente | `https://SEU-ENDERECO/` |
| Loja | `https://SEU-ENDERECO/loja/` |
| Entidade | `https://SEU-ENDERECO/entidade/` |
| Adm | `https://SEU-ENDERECO/adm/` |

Para atualizar o site depois: abra o projeto no Cloudflare, **Create new deployment**, e arraste a pasta `site` de novo.

## Parte 3 · Domínio circuitodocomercio.com.br (pode ficar para depois da reunião)

1. No projeto do Cloudflare Pages: **Custom domains → Set up a custom domain** e informe `circuitodocomercio.com.br`.
2. O Cloudflare vai pedir para adicionar o domínio à sua conta e mostrar dois **nameservers** (servidores DNS).
3. No site onde você registrou o domínio (por exemplo, Registro.br), abra o domínio, vá em **DNS → Alterar servidores DNS** e informe os dois nameservers do Cloudflare.
4. A troca pode levar de algumas horas a um ou dois dias. Enquanto isso, o endereço `.pages.dev` continua funcionando.

**Importante sobre os cartazes:** o QR Code de cada loja aponta para o endereço em que o painel da loja está aberto. Só imprima os cartazes definitivos depois que o domínio estiver funcionando, com o painel aberto em `circuitodocomercio.com.br/loja/`.

---

## Parte 4 · Teste rápido (faça hoje)

1. Abra `/adm/` e entre com seu e-mail e senha. Devem aparecer 12 lojas e 16 clientes de exemplo.
2. Em outra aba, abra `/loja/`, clique em **Cadastrar loja**, aceite o termo e cadastre uma loja com logotipo.
3. Volte ao adm, recarregue e clique em **Aprovar** na loja nova.
4. No painel da loja aparece o QR Code. **Leia com a câmera do seu celular.**
5. No celular: aceite o termo, crie o passaporte (nome, WhatsApp, senha de 6 números). Aparece "Aguardando a loja".
6. No painel da loja, em poucos segundos aparece o seu nome. Clique em **Visita + compra**. O celular mostra 2 carimbos.

Se algum passo der erro, copie a mensagem e me mande.

## Parte 5 · Roteiro da apresentação

1. Deixe o painel da loja projetado na tela, com o QR Code visível.
2. Peça para duas ou três pessoas lerem o QR com o próprio celular e criarem o passaporte.
3. Confirme os carimbos no painel, uma como "Visita" e outra como "Visita + compra".
4. Abra `/entidade/` (crie antes o acesso, ver Parte 6) e sorteie um prêmio.
5. Abra `/adm/`, mostre os relatórios e mude a liberação para **Bloqueado**: o celular dos participantes passa a mostrar "Carimbos liberados de 04/12 a 05/12".

## Parte 6 · Acessos da ACISB e do Sindilojas

1. No Supabase: **Authentication → Users → Add user → Create new user**, com o e-mail e uma senha para cada entidade, marcando **Auto Confirm User**.
2. No `/adm/`, cartão **Acessos de entidade**: informe o e-mail e o nome da entidade e clique em **Dar acesso**.

## Parte 7 · Antes do evento (04 e 05/12)

No `/adm/`:

- [ ] **Apagar dados fictícios** (cartão "Limpeza antes do evento").
- [ ] **Zerar carimbos, cupons e sorteios** dos testes.
- [ ] Liberação dos carimbos em **Automático nas datas** (04/12 a 05/12).
- [ ] Cadastrar os **vale-compras** de cada loja (coluna Vale-compras, na tabela de lojas) e montar os **prêmios** (1º, 2º, 3º…) no cartão Prêmios do sorteio.
- [ ] **Aprovar** cada loja que se cadastrar.

Fora do site:

- [ ] Termos de adesão revisados por um advogado e com os dados entre colchetes preenchidos (o texto fica em `site/app.js`; me avise e eu troco).
- [ ] Cartazes impressos a partir do painel de cada loja (botão **Imprimir cartaz**), já no domínio definitivo.
- [ ] No Supabase, conferir em **Authentication → Rate Limits** se o limite de cadastros e logins comporta o movimento do evento, e conferir os limites do plano contratado.
- [ ] Ensaio com duas ou três lojas reais.

---

## O que mudou em relação ao protótipo

- **Senha do cliente tem 6 números** (eram 4). Depois de 5 senhas erradas, o número fica bloqueado por 15 minutos.
- **Os prêmios são conjuntos de vale-compras das lojas.** O adm cadastra os vales em cada loja e monta os prêmios (1º com 10 vales, 2º com 5…). O cliente vê a lista de prêmios; o ganhador recebe um comprovante com os vales; cada loja registra a entrega do seu.
- **A entidade só vê o necessário para sortear:** prêmios, quantidade de cupons concorrendo, e número do cupom e nome de cada ganhador. Não recebe lista de participantes, WhatsApp, movimento das lojas nem entregas.
- **Mapa das lojas participantes:** a loja informa endereço, horário e contato e marca o ponto no mapa. Qualquer pessoa vê o mapa em `circuitodocomercio.com.br/#lojas`, sem cadastro.
- **A loja entra com CNPJ e senha.** O e-mail é pedido no cadastro só para contato.
- **Loja nova precisa de aprovação do adm** antes de carimbar. Sem isso, qualquer pessoa poderia cadastrar uma "loja" e carimbar o próprio passaporte.
- **Leitura não confirmada expira em 20 minutos.**
- **Relatórios baixam como planilha** (.csv), em vez de copiar e colar.
- Além do QR, cada loja tem um **código curto** que o cliente pode digitar se a câmera falhar.

## Limitações conhecidas

- **Esqueci a senha (loja):** o adm define uma senha nova pelo botão **Nova senha**, na tabela de lojas.
- **Esqueci a senha (cliente):** ainda não há recuperação.
- O painel da loja consulta o banco a cada 3 segundos; precisa de internet estável na loja.
- O sorteio escolhe um cupom ao acaso entre quem ainda não ganhou na edição.
