# Referências de UI para as "Ideias grandes" (Bruno, 18/12/2026)

Pesquisa **de memória**, sem abrir nenhum jogo agora: antes de copiar um detalhe, vale conferir em vídeo. Contexto:
`planos/decisoes.md`, "Ideias grandes". Moldes = `docs/design-system.md`, seção 4. Nenhum código foi escrito.

## 1. Loja da base (upgrades de ferramenta, melhorias do robô, caixas)

| Referência | O que levar |
|---|---|
| **Stardew Valley** (loja da Pierre, ferreiro Clint) | Grade de itens com ícone grande, preço sempre no mesmo canto, item sem dinheiro fica apagado (não some); o upgrade de ferramenta é **um item só que sobe de nível** ("Regador → Cobre"), mostrando o que muda. |
| **Animal Crossing** (loja do Nook, Nook Miles) | Loja em **cartões grandes e poucos itens por tela**, contador de dinheiro sempre visível no canto, confirmação curta ("Comprar?"), tudo com som e salto de personagem. |
| **House Flipper** (loja de ferramentas) | Abas por categoria (ferramentas / melhorias), um **painel de detalhe** à direita com antes/depois da stat; ferramenta comprada vira "Equipado". |

Ideias para o Vivicobô: abas (Ferramentas, Robô, Caixas) com o molde de abas que já existe; cada item é um cartão com ícone, nome, preço e estado (à venda / sem dinheiro / comprado / equipado); comprar mantendo apertado (o "segurar" que já temos) evita compra sem querer.
**Moldes:** existentes: cartão, faixa de abas, linha de lista com ✓, indicador de segurar, barra de dicas. **Novos:** `ShopCard` (ícone, nome, preço, 4 estados), `PriceTag` (ícone de moeda + valor), `CurrencyCounter` (canto da HUD), **grade de cartões** (generalizar a `swatch_grid`), `ConfirmModal` (pausa via `TimeFlow`). Novo token: cor "moeda" (amarelo quente).

## 2. Revelação da caixa (gacha)

| Referência | O que levar |
|---|---|
| **Hearthstone** (abrir pacote) | O jogador **vira cada item** (ação por item, não tudo de uma vez); a raridade aparece no verso/brilho **antes** da revelação: antecipação. |
| **Overwatch** (caixas de loot) | A caixa abre e os itens **saltam em arco** para posições fixas; a raridade é cor + brilho; itens repetidos viram moeda na hora, com feedback claro. |
| **Genshin Impact** (desejo) | A cor da estrela do item (cena antes do resultado) **antecipa** a raridade; botão de **pular** sempre disponível; resultado em grade com marca de "novo". |

Ideias: cena de tela cheia sobre o escrim `NIGHT`, a caixa balança (anticipation), abre com overshoot, o item surge em cartão com anel da cor da raridade; toque curto = revelar, segurar/botão = pular. Marca "NOVO" e, se repetido, "vira X moedas".
**Moldes:** **novos:** `RevealCard` (cartão do item + anel de raridade), tokens de raridade (comum / raro / épico / especial; o ✦ do customizer já é o "especial"), `NewBadge`, `SkipHint` (na barra de dicas). Existentes: escrim, barra de dicas, indicador de segurar.

## 3. Seleção de serviço / fase (casas P / M / G, nota em estrelas)

| Referência | O que levar |
|---|---|
| **PowerWash Simulator** (lista de trabalhos da carreira) | Cada trabalho é um **cartão com nome, local, tamanho e % concluída**; os não liberados ficam trancados com o motivo ("precisa de cera"). |
| **Angry Birds / Cut the Rope** (mapa de fases) | **1 a 3 estrelas por fase, sempre visíveis no cartão** (estrela vazia = ainda dá para melhorar); a grade é a navegação principal. |
| **Mario Odyssey / Mario 3D World** (contador de estrelas) | Total de estrelas no canto e **portas que pedem N estrelas**: serve de gancho para liberar casas G. |

Ideias: grade de cartões de casa (P/M/G como chip de tamanho), pagamento e nota máxima no cartão, estrelas de 1 a 5 como no cliente; ao abrir, painel de detalhe com extras opcionais (bônus), exigências do cliente (cera) e o botão "Aceitar" com segurar. Tela de "Entregar casa" mostra a conta linha a linha (casa toda, parcial %, extras) e as estrelas aparecendo uma a uma com salto.
**Moldes:** **novos:** `JobCard` (nome, chip P/M/G, pagamento, estrelas, trancado), `StarRating` (precisa do ícone `star` da Phosphor: **pede o ok do humano para baixar**), `ReceiptRow` (linha da conta com valor à direita; é um `param_row` sem seleção), `SizeChip`. Existentes: grade, linha de resumo, painel de detalhe (cartão), segurar para confirmar.

## 4. Painel de tarefas e objetivo (HUD)

| Referência | O que levar |
|---|---|
| **PowerWash Simulator** (lista de tarefas por área) | Todas as áreas listadas com **% e marca de concluída**; só a área atual expande os detalhes (é o que já fizemos: resumo na base, detalhe na sala). |
| **House Flipper** (lista de afazeres no canto) | Lista com **caixinha marcada** por tarefa e agrupamento por cômodo; tarefas opcionais separadas das obrigatórias. |
| **Viscera Cleanup Detail** (prancheta de limpeza) | Lista **única e fixa** das tarefas, riscando o que acabou: serve de modelo para a "nota" do cliente. |

Ideias: painel esquerdo = todas as tarefas da fase (agrupadas por cômodo, opcionais em seção à parte com selo ✦/bônus), linhas de resumo com ✓; **objetivo** em cartão próprio no canto **superior direito**, com título curto e a tarefa atual.

### Rádio: onde ele fica (mock em `planos/prints/hud_mock_radio_a.png` e `_b.png`, 1920x1080 reduzido)
O cartão do rádio é transitório (aparece ~4 s a cada troca) e mede cerca de 392 x 69 px.
- **A) Logo abaixo do objetivo (canto superior direito).** Não colide com nada (barra de dicas, roda de ferramentas, objetivo): testado com teclado e com controle. Mantém tudo que o jogador lê no mesmo canto.
- **B) Canto inferior direito, colado na margem.** **Colide com a barra de dicas**, tanto no teclado quanto no controle (a barra passa de x≈1700 e o cartão começa em x≈1496). A roda de ferramentas (círculo de 600 px no centro, só aparece segurando L1) **não** colide.
- **B') Canto inferior direito, mas acima da barra de dicas** (cerca de 70 px mais alto, y≈915–984): resolve a colisão e continua longe da roda. É a variante a escolher se o humano ainda preferir embaixo. Cuidado só com resoluções de 16:10, onde a barra de dicas fica mais alta.
Recomendação: **A** (zero risco); **B'** se o humano insistir no canto inferior.
**Moldes:** **novos:** `ObjectiveCard` (rótulo pequeno + título curto, com um toque de "nova tarefa" ao trocar), `TaskPanel` (cartão + `SummaryRow` + opcionais), `Checkbox` (usa o `check` grosso). Existentes: cartão, linha de resumo, `NowPlaying`.

## Resumo dos moldes novos (para a ordem de trabalho)
1. Primeiro (barato, destrava tudo): `ObjectiveCard`, `TaskPanel`, grade de cartões genérica.
2. Depois: `ShopCard` + `PriceTag` + `CurrencyCounter` + `ConfirmModal`.
3. Depois: `JobCard` + `StarRating` (ícone `star`: ok do humano) + `ReceiptRow`.
4. Por último: `RevealCard` + tokens de raridade + `NewBadge`.
Cada molde entra no `design_system.tscn` e no `ui_check` no mesmo pacote.
