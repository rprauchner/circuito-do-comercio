# Circuito do Comércio

Passaporte digital do comércio de rua: o cliente carimba nas lojas, junta cupons e concorre a prêmios. Idealizado por Renato e Lenise Prauchner (São Borja/RS).

Repositório privado. Guarda todas as versões do site e do banco: qualquer mudança pode ser vista, comparada e desfeita.

## Pastas

| Pasta | O que tem |
|---|---|
| `site/` | O site inteiro (cliente, loja, entidade, administração, Liquida). É o que vai para o Cloudflare. |
| `banco/` | Os scripts do banco (Supabase), numerados na ordem em que rodam. |
| `homologacao/` | O banco de testes em 4 partes e o passo a passo para montar o ambiente de testes. |
| `ferramentas/` | Geradores e testes dos scripts recentes, e a montagem das pastas de cada cidade. |
| `docs/` | Instalação e termos de uso. |

## O que fica fora

- `config.js`: tem os dados de conexão de cada ambiente (real e testes). Use `site/config.exemplo.js` como modelo.
- Nenhuma chave secreta do Supabase entra aqui, nem dados de participantes.

## Rotina de cada mudança

1. O script novo roda primeiro na **homologação** (`homologacao/LEIA-ME.md`). Confira no site de testes.
2. Depois roda no banco **real**.
3. O site sobe primeiro no projeto de testes e depois no real.
4. A mudança entra aqui no repositório, com uma descrição do que mudou.

## Scripts de segurança

- `59-freio-por-conexao.sql`: limita tentativas de entrada, cadastro e pedido de senha vindas da mesma conexão.
- `60-historico-do-adm.sql`: registra tudo o que a administração altera (quem, quando, antes e depois). O registro não pode ser alterado nem apagado. No painel, fica em Configuração > Histórico.
