# Testes da Liquida no painel

Ferramentas para testar, nesta máquina, a tela da Liquida do painel (Resultados e Gestão), o cartão do Início e o script 78.
Nada aqui fala com o banco real nem com o de homologação: tudo roda num Postgres local.

## Preparar

```
./monta_base.sh          # monta a base local "tbase": partes 1 a 4 da homologação + scripts 61 a 77
```

Precisa de PostgreSQL 16, Python com Playwright e o Chrome do Playwright.

## Rodar

| Arquivo | O que confere |
|---|---|
| `t78.py` | Script 78 no banco: números de São Borja iguais antes e depois, cada cidade vê só o seu, guarda, CRLF, quem pode chamar. |
| `liq.py` | A tela no navegador: cartão do Início, Resultados, Gestão, ações, celular, plataforma, `/adm/?liquida`, outra cidade, momentos da campanha. |
| `liq_antigo.py` | A tela nova em banco sem o 78 e sem as consultas de vendas, arquivo e origens. |
| `fluxo.py` | Do começo ao fim com as funções de verdade: visita, clique, reserva antiga (feita direto no banco), retirada e "Vendi"; depois o que o painel mostra. |
| `sr.py` | Vitrine sem reserva: oferta com um botão só (WhatsApp, telefone ou caminho), vantagem "Chame e ganhe", painel da loja, equipe e Resultados, em banco sem reservas, com reservas antigas e sem o script 85. |
| `lg.py` | Trocar a logo em "Minha loja" (script 86): o dono troca e vale na hora, a equipe não, imagem ruim é recusada, e sem o script o painel só avisa. |
| `es.py` | Vitrine em espanhol: a bandeira troca o idioma, os textos do site saem em espanhol, nomes de loja e produto e a mensagem do WhatsApp ficam em português. |
| `ec.py` | "Você economiza R$ X" na oferta aberta e o aviso de que a entrega grátis vale só dentro da cidade, em português e espanhol. |
| `reg.py` | As outras telas do painel, a plataforma e as páginas públicas continuam abrindo sem erro. |
| `tdemo.py` | `homologacao/demonstracao-liquida.sql`: só roda em banco marcado como testes; números na tela. |
| `real.py <pasta>` | O pacote do site real depois de aberto: sem a marca de testes, sem limpeza, sem `/exemplo/`, com a campanha ainda por começar. |

Cada teste cria a sua cópia da base, sobe o site da pasta `site/` num endereço local e troca o Supabase por uma ponte para o banco local (`h.py`).
As fotos de tela vão para `/tmp/liq-fotos`.

`gera78.py` refaz o `banco/78-liquida-totais-por-cidade.sql` a partir das funções da base local (que fica no script 77) e avisa se o resultado mudou.
