# Economia e desbloqueio de skins/acessórios (proposta)

Autor: 🏛️ Arquitetura (Max), 18/12/2026. Ainda não tem código. O desenho técnico está em `docs/arquitetura.md`, seção "Economy / unlocks (proposal)".
As decisões que faltam estão marcadas com **[DECIDIR]** e também em `planos/decisoes.md`.

Princípio: a moeda é só do jogo, **sem dinheiro de verdade**. A loja mostra as chances de cada caixa.

---

## 1. Moeda

**Nome [DECIDIR]:**
- **Brilhos ✨** (recomendo): o chão limpo já brilha e solta faíscas, então a moeda é o próprio brilho que o robô junta.
- **Parafusos 🔩**: o dinheiro de um robô.
- **Vivicoins**: direto, com o nome do jogo.

**Como ganha (2 escalas):**

| Evento | Gancho no código | Escala | Valor |
|---|---|---|---|
| Cada 25% de um quadrado de piso (2×2 m) | `FloorPatch` (sinal novo, ao cruzar 25/50/75%) | moedinha | 1 |
| Quadrado de piso 100% | `FloorPatch.completed` | moedinha | 5 |
| Grudado raspado (chiclete, adesivo, fita) | `StuckSpot.scraped_off` | moedinha | 3 |
| Etapa de lavagem do tapete | `Rug.pass_completed` | moedinha | 8 |
| Piso encerado/polido (madeira) | `FloorPatch.waxed_done` | moedinha | 4 |
| **Tapete inteiro limpo** | `Rug.completed` | grande | 10 × nº de lavagens |
| **Cômodo 100%** | `PropTidy` (já detecta o cômodo completo) | grande | 30 + 4 por quadrado |
| **Fase 100%** (todas as áreas) | soma do HUD (`CleanHud`) | grande | 150 |

Na prática, um cômodo de 6 quadrados com 1 tapete de 2 lavagens e 2 grudados paga uns **48 (pisos) + 6 (grudados) + 16 (lavagens) + 20 (tapete) + 54 (cômodo) ≈ 145 Brilhos**, o preço de uma caixa comum.
A Fase 1 inteira (~5 cômodos) paga **~800**.

**Como aparece:** cada moedinha sobe do chão como "+1 ✨" e voa até o contador do HUD (com antecipação e overshoot).
O prêmio grande toca um "plim" e mostra o valor grande no meio do cômodo.

**Contra farm (sujar de novo para ganhar de novo):**
1. **Cada peça paga uma vez por save.** O jogo guarda a chave de cada coisa já paga (fase + quadrado/tapete/cômodo). Recarregar a fase suja tudo de novo, mas o que já foi pago dá 0. **[DECIDIR]** Na segunda vez paga 0 ou ~20% (faxina de manutenção)?
2. **Só paga a sujeira do começo.** Os 25/50/75% contam sobre a sujeira inicial e usam a marca mais alta já alcançada. Rastro molhado, lama espalhada e tinta que você mesmo espalha nunca pagam de novo.
3. **A galeria de pisos e as cenas de teste não pagam.** Só fases que estão em `Levels.LIST` pagam.
4. Depois, se quiser uma fonte que se renova, ela vem de propósito, como "sujeira nova do dia" ou um desafio, e não do exploit.

### Pagamento do contrato (Serviços)

O resultado é um **extrato por cômodo**: ganhos primeiro, depois perdas, bônus e Total (`ContractCatalog.payout`, medido por `CleanRewards.measure()`).

**O dinheiro só entra na entrega (contratos):** enquanto limpa, cada peça mostra o "+N" como prévia (`Economy.previewed`), mas nada vai para a carteira. A carteira só muda em "Finalizar contrato", pelo Total do extrato (`ContractFlow.settle`). O `earned_cleaning` é só a soma das prévias e nunca é pago à parte. Fora de contrato (fases da lista), o jogo livre segue pagando na hora, como antes.

- **Medido desde o começo:** a fase tira uma "foto" da sujeira 0,5 s depois de carregar. Só conta o que sumiu depois disso, então piso que já começa limpo não paga. Entram todos os tipos: poeira, manchas, óleo, tinta, pelos, bolinhas e patinhas do pet, e tapetes. A grama fica de fora (aparar é bônus). `f` = fração da sujeira inicial do cômodo que sumiu (média dos tipos).
- **Parte de cada cômodo:** `S = contrato × área do cômodo / área dos cômodos sujos`. As partes somam o contrato.
- **Linhas de cômodo:**
  - "Cozinha · completa": com `f ≥ 95%`, **+S** (ganho);
  - "Sala · 60%": com `30% ≤ f < 95%`, **+S × ((f − 0,3)/0,7)^1,5** (parcial; 65% → ~35%, 90% → ~78%);
  - "Banheiro · não limpou": com `f < 30%`, **−25% de S** (multa por deixar).
  - Cada linha de cômodo tem uma sublinha curta: "faltou: manchas, óleo".
- **Ordem:** completos e parciais (do mais limpo para o menos), depois os não limpos, depois os bônus e o **Total**, que nunca fica negativo. Entregar na hora ou limpar 12% da casa paga **0**.
- **Bônus:** sujeira pesada limpa ("Bônus: óleo / tinta seca / lama das patinhas / tapete lavado / cera na madeira") vale contrato × 6–10% × (parte limpa)^1,5. Também contam os extras, terminar antes do tempo e as 5 estrelas (+20%, ou +30% com cliente exigente). Passar do tempo e os ônus entram como perdas.
- **Estrelas:** pela parte do contrato que os cômodos ganharam (0 se nada; 5 só com 100%).
- **Clientes de volta:** cada entrega guarda o cliente num livro no save (`Economy.clients`, via `ContractCatalog.past_from`). Com alguém no livro, o quadro de Contratos às vezes (~50%) troca a 2ª vaga por esse cliente de volta, com uma visita a mais. Isso alimenta a carreira da artista e os episódios dos colecionadores.
- **Achados e perdidos:** aspirar um item faz ele grudar no robô, com brilho. Com o centro do robô na zona ao lado da base, ele solta. Aspirar na zona pega o item de volta, e ele só é solto de novo depois de sair e voltar. No extrato:
  - "Achados: tudo certo" +25% do contrato;
  - "Achados: k de n" +12% × k/n;
  - "Não era esse: …" −5% por isca deixada na zona.
- **Dívida (vasos):** só os vasos quebrados podem deixar o contrato abaixo de 0. Aí o total fica 0 e a diferença vira dívida com o cliente (`Economy.debts`; a carteira mostra `Economy.debt_total()`). Nos pagamentos seguintes, 15% vai para a dívida, até quitar: linha "Dívida com <cliente>: −N" (`kind: debt`), logo antes do Total.
- **Sabão Plus = antialérgico (cliente alérgico):** não existe sabão antialérgico separado. O **Sabão Plus** (Loja, compra única) é o antialérgico, e o robô sempre usa o melhor sabão que tem (`Economy.best_soap()` → `Robot.soap_kind`), sem equipar. `contract_requires(c)` devolve `{upgrade: sabao_plus, label: "Precisa do Sabão Plus", owned}` para o alérgico. Sem o Plus, gastar sabão ali dá uma vez a perda "Sabão comum (cliente alérgico)" de −20% do contrato, que também conta como deslize nas estrelas.
- **Formato para a tela:** `result().rows` = `[{label, amount, kind, room?, f?, note?, vase?, client?}]`, com `kind` = `gain`, `partial`, `loss`, `bonus`, `debt` ou `total` (a última linha). O "Serviço N%" é `result().clean`, a média dos `f`.

---

## 2. Raridades

| Tier | Marca | Cor do selo |
|---|---|---|
| Grátis | — | — |
| Comum | — | cinza-claro |
| Raro | ✦ | azul |
| Épico | ✦✦ | lilás |
| Lendário | ★ | dourado |

**Cores do corpo (13), Cor 2 e "Nenhum":** grátis, sempre. A cor é a identidade do jogador.

### Acabamentos
| Item | Tier |
|---|---|
| Fosco, Plástico | Grátis |
| Metal | Comum |
| Desenho, Brinquedo, Gelinho, Gotinha, Neon | Raro |
| Vidro, Geleia, Espelho, Holo, Holo prisma, Holo noturno | Épico |
| Líquido, Raios, Espelhinhos | Lendário |

### Estampas
| Item | Tier |
|---|---|
| Lisa | Grátis |
| Bolinhas, Listras, Xadrez, Camuflado, Salpicado | Comum |
| Listras que andam | Raro |
| Galáxia estrelada, Fogo, Arco-íris | Épico |
| Galáxia nébula, Lava | Lendário |

### Antena
| Item | Tier |
|---|---|
| Bolinha, Bandeira do Brasil | Grátis |
| Bola 1 a Bola 15 (coleção de sinuca) | Comum |
| Bandeiras do Japão, Portugal, Itália, França, Alemanha e Argentina, vermelha, azul e amarela | Comum |
| Patinho, Estrela, Bandeira quadriculada, Bandeira arco-íris | Raro |

### Chapéu, frente, traseira e asas
| Item | Tier |
|---|---|
| Boné | Grátis |
| Boné aba reta, Chapéu de festa | Comum |
| Cartola, Gorro de Natal, Gravata-borboleta, Asas de avião | Raro |
| Pato de borracha (chapéu), Aerofólio, Asas de anjo | Épico |
| Balões | Lendário |

Total na roleta: **32 comuns, 14 raros, 12 épicos e 6 lendários.**
Os itens fora dos menus (óculos, bigode, asas de morcego) ficam fora da roleta até voltarem.

---

## 3. Caixas (o pacote "da Amazon")

| Caixa | Preço | Itens | Comum | Raro | Épico | Lendário |
|---|---|---|---|---|---|---|
| **Caixinha** (papelão) | 100 | 3 | 70% | 22% | 7% | 1% |
| **Caixa Premium** (fita colorida) | 250 | 1 | — | 60% | 32% | 8% |
| **Caixa Dourada** (aparece depois de terminar a Fase 1) | 600 | 1 | — | — | 75% | 25% |

- **Duplicatas [DECIDIR]:**
  - **A (recomendo): sempre item novo.** Primeiro sorteia o tier e depois só entre os itens que você ainda não tem. Se o tier já está completo, sobe para o próximo. Se não falta nada, devolve os Brilhos. Ninguém fica frustrado, e combina com um jogo cozy.
  - **B: a repetida vira Brilhos.** Comum 10, Raro 30, Épico 80, Lendário 200.
- **Garantia:** a cada 10 caixas sem Lendário, a próxima Premium ou Dourada dá Lendário. Opcional; com a opção A quase nem precisa.
- O sorteio acontece e é salvo **antes** da animação. Fechar o jogo no meio não perde o item.

**Animação de abrir (Disney):**
1. A caixa cai e amassa (squash).
2. Ela balança 2 ou 3 vezes (antecipação) e vaza luz pelas frestas, na cor do tier: o suspense.
3. As abas estouram com overshoot e o item sobe girando.
4. Aparece o card "Você ganhou **Cartola**!" com o selo do tier, "NOVO" e confete proporcional ao tier.
5. Botões: **Equipar** (abre a customização com o item escolhido) e **OK**.

Na Caixinha, os 3 itens saem um de cada vez; confirmar pula a animação.


---

## 4. Loja: caixas (visual) x oficina (ferramentas)

Ficam separadas de propósito:
- **Caixas** são só visual e sorteadas. Nunca dão vantagem de jogo.
- **Oficina** vende ferramentas e upgrades por **preço fixo**, sem sorte.

### Tabela de preços

| Oficina | Efeito | Preço |
|---|---|---|
| Tanque de Água +250 ml (3×) | 500 → 750 → 1000 → 1250 ml | 150 / 300 / 500 |
| Tanque de Sabão +250 ml (3×) | igual | 150 / 300 / 500 |
| Tanque de Cera +250 g (2×) | 250 → 500 → 750 g | 120 / 250 |
| Tanque de Thinner +250 ml (2×) | 250 → 500 → 750 ml | 150 / 300 |
| **Thinner** (ferramenta) | libera Dissolver + Raspar | 300 |
| **Cortador** (ferramenta, **[DECIDIR]** se é comprado) | libera Cortar + Soprar | 200 |
| **Água Plus** — compra única | mancha encardida comum sai em **1 passada** do pano molhado | 400 |
| **Bocal mais largo** (2 níveis) | o aspirador (sempre ligado) pega **7%** além do corpo; nível 1: **11%**, nível 2: **15%** | 150 / 300 |
| **Sabão Plus (antialérgico)** — compra única | é o antialérgico (o cliente alérgico **precisa** dele); gasta **40% menos** e tira óleo em **1 passada**. O esfregar em si não tem upgrade | 450 |
| **Cera Plus** — compra única (a cera só tem 1 Plus) | gasta **40% menos** cera | 400 |
| **Politriz maior** (2 níveis) | a boina pole **+10%** / **+20%** mais larga | 150 / 300 |
| **Cortador Plus** — compra única | corte **limpo**: uma passada derruba a grama, sem tufos embaixo do robô (o alcance agora é o outro eixo) | 400 |
| **Lâminas e sopro mais longe** (2 níveis) | lâmina 1,15 → **1,27** → **1,4** × o corpo; o Soprar empurra **+25%** / **+50%** mais longe | 150 / 300 |
| **Secador Plus** — compra única | seca **1,8×** mais rápido, e a área quente parada cresce **1,8×** mais rápido | 450 |
| **Secador mais largo** (2 níveis) | parado, a área quente (com o degradê suave) chega a 2× o corpo; nível 1: **2,5×**, nível 2: **3×** | 150 / 300 |
| **Thinner Plus** — compra única (inclui a espátula melhor) | tinta seca sai em **1 passada** (3× mais forte) e a espátula raspa chiclete/fita/tinta **2,5×** mais rápido. Não existe upgrade separado de espátula | 500 |
| **Lanterna melhor** — compra única | a lanterna começa fraca: 55% do brilho, 60% do alcance, cone 75% e uma "engasgada" de vez em quando (cai e volta com mola, a cada 2,5–6 s; com bateria abaixo de 20%, bem mais vezes). Com ela: brilho, alcance e cone cheios, sem piscar | 450 |
| **Bateria maior** — compra única | a bateria da lanterna dura **45 s** acesa; com ela, **120 s**. Recarrega na base (cheia em 4 s, grátis). Vazia: apaga com o som de "vazio" | 250 |
| **Saia de LED** | anel de luz em volta da base, só visual (`RobotLights.set_led`) | (150) |

### Melhorias por ferramenta (decisão do Matheus, números chutados)

Toda ferramenta tem **dois** upgrades: o **Plus** (qualidade, compra única, faixa 3: 400–500) e um **segundo eixo** (capacidade ou alcance) em **2–3 níveis** baratos (faixas 1–2: 120–150, depois 250–300; os tanques de Água/Sabão têm um 3º nível de 500). Os níveis mudam pouco por vez para o jogador sentir sem quebrar o jogo; o Plus muda o jeito de usar.

| Ferramenta | Plus (compra única) | Segundo eixo (níveis) |
|---|---|---|
| Água | Água Plus 400 | Tanque 150/300/500 · Bocal mais largo 150/300 |
| Sabão | Sabão Plus (antialérgico) 450 | Tanque 150/300/500 |
| Cera | Cera Plus 400 | Tanque 120/250 · Politriz maior 150/300 |
| Cortador | Cortador Plus 400 | Lâminas e sopro mais longe 150/300 |
| Secador | Secador Plus 450 | Secador mais largo 150/300 |
| Thinner (300) | Thinner Plus 500 | Tanque 150/300 |
| Lanterna | Lanterna melhor 450 | Bateria maior 250 |

Código: `Economy.SHOP` (ids com `"lv": true` gravam o nível em `Robot.levels`), `Robot.upgrade_lv()`, `vacuum_reach()`, `mow_reach()`, `blow_reach()`, `polish_reach()`, `dryer_k()`, `scrape_k()`; teste `contract_extras_check.gd`.

#### Caixas

| Caixas | Preço |
|---|---|
| Caixinha (3 itens) | 100 |
| Premium (1 item) | 250 |
| Dourada (1 item) | 600 |

A Fase 1 paga ~800, então o jogador escolhe: um upgrade ou algumas caixas. É uma escolha boa, nunca uma armadilha, por causa da regra abaixo.

### Ferramentas compradas x portões do Metroidvania
Hoje `Robot.items` liga tudo de cara. Proposta:
- O **portão continua sendo a sujeira** (`DirtKinds`): tinta seca pede Thinner, grama pede Cortador.
- O que muda é **como você consegue o item**. Alguns você **acha** (o Módulo de pulo e o Desengordurante, como progresso da história) e outros você **compra** (Thinner, talvez o Cortador).
- **Regra de segurança:** a ferramenta comprada aparece na Oficina assim que você escaneia pela primeira vez a sujeira que pede ela (o "?" do scanner vira "Tem na Oficina!").
  - O preço tem que ser menor que o que a área de antes paga, para ninguém ficar preso sem moeda.
  - Se faltar dinheiro, o resto da casa ainda dá para limpar.
- Upgrades "plus" só aparecem depois de ter a ferramenta base.

### Secador turbo (design; o código fica com a sessão do tapete/secador)
1. Quanto mais tempo ligado, mais esquenta. O calor sobe com ease-in em ~3 s e cai em ~1 s ao soltar. A luz âmbar e as grades (`DryerHeat`) já mostram esse calor.
2. Quente, ele seca **embaixo do robô e um pouco em volta**, com um gradiente radial suave (forte no centro, some na borda). O raio cresce de 1× até ~1,8× o robô.
3. O centro da secagem anda um pouco **para a frente** com o calor (até ~0,6× o raio), então no tapete ele já vai secando o caminho à frente.
4. Sem o turbo fica como hoje: só embaixo, e o círculo cresce quando o robô está parado.

---

## 5. Onde compra **[DECIDIR]**
- **A (recomendo para começar): na base.** O Triângulo na base abre a tela que já existe, agora com 3 abas: **Visual** (a customização atual), **Caixas** e **Oficina**. Não precisa de prop novo nem de outro botão.
- **B (depois, mais charmoso): uma caixinha de correio ao lado da base.** X abre as Caixas, e as compras "chegam" no capacho. A Oficina pode virar uma bancada de ferramentas. Dá para fazer depois de A, reaproveitando as mesmas telas.

A estação de água não vende nada: ela só recarrega. Assim cada coisa tem uma função clara.

---

## 6. O que já vem liberado
- **Visual:**
  - as 13 cores e a Cor 2;
  - acabamentos Fosco e Plástico;
  - estampa Lisa;
  - antena Bolinha e Bandeira do Brasil;
  - chapéu Boné;
  - "Nenhum" em todo slot.
- **Ferramentas:**
  - Aspirador, Pano, Água e Secador básico;
  - tanques de 500 ml (água, sabão) e 250 (cera, thinner).
  - O resto vem achado ou comprado, conforme a lista acima.

O save de quem já jogava ganha o que estiver equipado hoje, para ninguém perder o visual. Durante o desenvolvimento, uma opção de debug libera tudo.

---

## 7. Save
Arquivo novo **`user://progress.cfg`** (ConfigFile), separado do `robot_look.cfg`, porque um é o visual e o outro é o progresso.
Quando entrarem os saves com slots (menu principal), ele vira parte do slot.

```
[wallet]
coins=345
earned_total=1210
[unlocks]
owned=["finish:metal", "pattern:bolinhas", "antena:pato", "chapeu:pato", "tool:thinner", ...]
unseen=["antena:pato"]        ; selo NOVO até ver na customização
[upgrades]
tank_agua=2
tank_desengordurante=1
sabao_plus=1
secador_turbo=1
[paid]
"res://scenes/levels/fase1.tscn"=["patch:Sala/P3", "patch:Sala/P3#2", "rug:Corredor#1", "room:Sala", ...]
[boxes]
opened=12
since_legendary=4
```

Cada item tem uma chave `tipo:id`, porque "pato" existe na antena e no chapéu.
Ao carregar, o `RobotLook` troca qualquer item equipado que não está liberado pelo padrão.

---

## 8. Pacotes de trabalho (ordem)
1. **💻 Código: dados.** O tier de cada item no `RobotModel` e a lista de itens desbloqueáveis.
2. **💻 Código: `Economy`.** Carteira, itens liberados, upgrades, registro do que já foi pago, sorteio e save, com teste headless: pagar 2× a mesma chave dá 0, sorteio com seed, regra de duplicata e ida e volta do save. Depende de 1.
3. **💻 Código: `CleanRewards`.** Liga os sinais da limpeza à carteira, mais o sinal novo de 25% no `FloorPatch` e o sinal de cômodo completo no `PropTidy`. Depende de 2.
4. **💻 Código: o robô lê o progresso.** `Robot.items` e o tamanho de cada tanque vêm da `Economy`, mais Sabão plus e Cortador plus. Depende de 2.
5. **💻 Código (sessão do tapete/secador): Secador turbo.** Depende de 4.
6. **✨ UI:** contador de Brilhos no HUD, "+1" voando e prêmio grande. Depende de 3.
7. **✨ UI + 🎨 Arte + 🔮 VFX:** tela de abrir caixa e modelo de caixa no Blender (papelão, premium, dourada). Depende de 2.
8. **✨ UI:** abas Caixas e Oficina na tela da base, mais itens trancados com cadeado e selo de tier. Depende de 2 e 7.
9. **🐞 QA:** teste de farm (recarregar a fase não paga de novo), de save antigo e de "nunca fica preso sem dinheiro antes de um portão". Depende de 3, 4 e 8.
