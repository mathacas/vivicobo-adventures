# Vivicobô — UX: tutorial e revisão de clareza

Autor: 🧭 UX, 18/12/2026. Base: prints `planos/prints/telas/folha/depois_*_1280.png`, `docs/design-system.md`, código das telas (`scripts/ui/**`, `DirtKinds`, `Economy`, `ContractCatalog`).
Cada achado tem **conserto** e **dono** (ui / level / codigo / lore / arquitetura). Nada aqui foi implementado.

---

## 0. Top 5 (em ordem de prioridade)

1. **Não existe começo nem ritmo.** Um jogo novo cai na Base com 6 contratos sorteados (P, P, M, M, G, G), e o robô já tem todas as ferramentas (`Robot.items` liga tudo; só o Thinner é comprado). → **Contrato 1 "Primeiro dia" roteirizado; depois, contratos que chegam de 3 em 3 como e-mails, com NOVO até serem lidos e o contador "2 novos" na Base; Loja toda aberta desde o começo, com o PREÇO dando o ritmo** (seções 1.2, 1.3 e 1.3b). *economia (desbloqueio e estado de lido) + level + lore, depois ui (chips e contadores).* O Top 3 continua: o conflito "Novo" (não lido x cliente de 1ª vez) ficou mais urgente.
2. **As dicas do robô só reagem e não ensinam.** Hoje o balão diz "Tanque vazio!", "Falta ferramenta!", "Sem módulo de pulo!", mas não diz *o que fazer*. → **Dica = frase curta + o botão vivo** ("Tanque vazio! Volte pra base pra encher [△]"), mais uma linha **"Próximo passo"** no painel de objetivo durante o tutorial (seção 1.4). *arquitetura → codigo, ui.*
3. **A mesma coisa tem vários nomes.** Exemplos: Sabão / desengordurante; Cera / Enceradeira / Politriz; o scanner pede "Aspirador" e "Pano", que não aparecem em lugar nenhum; "Novo" quer dizer duas coisas; "fase" x "contrato". → **Tabela única de nomes** (seção 2.1). *ui + codigo (strings em `DirtKinds`/`Economy`).*
4. **O HUD tem atalhos demais e eles se sobrepõem.** A barra de atalhos tem 8 itens e, em 1280, o "Contrato" encosta no card do rádio. O texto do painel de objetivo é minúsculo, e o "???" não é explicado. → **Barra de atalhos contextual (no máximo 5 itens)**, legenda maior e "??? = escaneie" (seção 2.2). *ui.*
5. **Entregar esconde a multa.** O "Finalizar contrato?" diz "pagamento proporcional", mas o cômodo não limpo **desconta 25%**, e isso só aparece no extrato. O extrato mostra "Escolher/Voltar" com um botão só. → **Avisar a multa antes, mostrar a prévia do total e corrigir a barra de atalhos** (seção 2.4). *ui + codigo.*

---

## 1. Tutorial e onboarding

### 1.1 Princípios
- **Mostrar, deixar fazer, comemorar.** Nunca uma parede de texto. Cada mecânica: (a) o mundo cria a necessidade, (b) o robô pensa alto com o botão vivo, (c) o jogador faz, (d) um "plim" e o balão "Isso!".
- **Uma coisa nova por vez.** Uma mecânica é ensinada quando aparece **a primeira sujeira que precisa dela**, nunca antes.
- **A voz é a do robô** (balão de pensamento, visor "pensando"). Nada de narrador ou pop-up modal. O único modal é o resultado.
- **Nunca trava e nunca pune no tutorial.** No Contrato 1 a casa não tem multa, o tanque não acaba de surpresa (a estação fica no caminho) e a entrega incompleta é permitida.
- **Pular dá para sempre.** Em Opções: "Dicas do robô: Ligadas / Só novidades / Desligadas". **Decidido (Matheus):** um save novo só pergunta "Pular o primeiro dia?" **se o tutorial já foi completado em outro save**; também há uma opção nas Opções ("Primeiro dia: Jogar / Pular"). Pular entrega o C1 como feito e já mostra os 3 contratos seguintes.
- **Ensinar o controle do aparelho que está em uso** (glifo vivo do `HintBar`, teclado / Xbox / PS).

### 1.2 Primeiros minutos: Contrato 1 "Primeiro dia" (Kitnet)
Usa a `Kitnet` (1 cômodo + banheiro), que já existe. Cliente fixo, com e-mail curto (*lore*): "Oi! Acabei de me mudar e a kitnet tá um pó só. É seu primeiro serviço? Sem pressa! — Teca". Só Água liberada.

| # | O que acontece | Fala do robô (balão) | Termina quando | Dono |
|---|---|---|---|---|
| 0 | Menu → Começar → slot vazio → **cutscene de 10 s**: o Vivicobô liga pela primeira vez na base, o visor acende e ele pisca | — | botão | lore, ui |
| 1 | Na Base (hub-menu), o foco começa em **Contratos · 1 novo**. A Loja está aberta, mas com 0 tokens nada cabe no bolso | — | aceitou o Contrato 1 | ui |
| 2 | Chega na kitnet ao lado da base. Poeira na frente | "Bip! Quanta poeira… [stick] pra andar" | andou 1 m | codigo |
| 3 | A poeira some ao passar (aspirar sempre ligado) | "Eu aspiro sozinho, é só passar por cima!" | 1 quadrado 100% (faíscas) | codigo |
| 4 | O painel de objetivo pulsa uma vez | "Ali em cima: quanto falta da casa" | 3 s | ui |
| 5 | Mancha de café na pia | "Mancha não sai só aspirando… Segura [○] pra passar o pano molhado" | mancha 100% | codigo |
| 6 | O chão fica molhado e brilha; o robô derrapa um pouco | "Molhado escorrega! Ele seca sozinho em uns segundos" | chão seco | codigo |
| 7 | O tanque chega a 25% (forçado no roteiro) | "Tô ficando sem água… A base enche o tanque [ícone da base no mapa]" | parou na base | level, codigo |
| 8 | Na base: o tanque enche com som | "Cheinho!" + 1 vez: "Na base também dá pra entregar o serviço" | — | codigo |
| 9 | Banheiro com poeira grossa nos cantos | "Tem cantinho difícil… Segura [□] pra aspirar forte" | canto limpo | codigo |
| 10 | Casa ≥ 95% | "Acho que tá tudo limpo! Volta pra base e entrega [ação]" | entregou | codigo |
| 11 | **Resultado** com 1 linha por cômodo, total, estrelas | (no extrato) "Seu primeiro pagamento!" | Continuar | ui |
| 12 | Cartão "**3 contratos novos chegaram!**" → Base com "Contratos · 3 novos" e "Loja · Dá pra comprar" (Sabão e Cortador cabem no pagamento do C1) + **1 Caixinha de presente** | "Ganhei Vivico Tokens! Um cliente quer tirar óleo… o Sabão tá na Oficina" | abriu a caixa de presente | ui, economia |

Não entram no Contrato 1: scanner, correr, troca de ferramenta, roda de produtos, rádio. A barra de atalhos mostra só **Andar, Limpar e (depois do passo 9) Aspirar forte**.

### 1.3 Progressão: a Loja está toda aberta, o PREÇO dá o ritmo, os contratos chegam aos poucos
(Atualizado pelo pedido do Matheus: substitui a ideia anterior, em que cada contrato de história liberava uma ferramenta.)

**Regras:**
1. **A Loja abre completa desde o começo.** Toda ferramenta, tanque, Plus e caixa está à venda e pode ser comprado a qualquer hora. O que segura o ritmo é o **preço**: o que queremos ensinar mais tarde custa mais.
2. **O robô começa só com a Água** (pano + aspirar forte; o aspirar normal é sempre ligado), o scanner e a base. O resto vem da Oficina. Hoje `Robot.items` liga tudo e só o Thinner está em `BUYABLE_TOOLS`. *economia/codigo: todas as ferramentas, menos a Água, passam a ser compradas.*
3. **Os contratos chegam aos poucos, como e-mails.** O jogador começa com **1** (o C1, tutorial). Entregar um contrato libera **3 novos**, e assim por diante. Os que não foram feitos ficam no quadro (máximo ~8; o mais antigo sai). *economia (`ContractCatalog` + `Economy`).*
4. **Alguns contratos novos pedem uma ferramenta que você ainda não tem.** O cartão avisa ("Precisa do Sabão · 150 [token] na Oficina") e isso puxa para a Loja. Sem a ferramenta, o contrato ainda pode ser aceito (paga parcial).
5. **Regra anti-trava:** entre os contratos abertos, **sempre existe pelo menos 1 que dá para fazer 100% só com o que você tem**, e a próxima ferramenta-chave custa ≤ o que esse contrato paga. *economia.*
6. **Ensinar no uso, não na compra:** a dica da ferramenta aparece (a) logo depois de comprar ("Comprei o Sabão! Escolha na roda [L1]") e (b) na primeira sujeira que pede ela. Como a compra é livre, a ordem do ensino segue o jogador, não um roteiro.

**Faixas de preço:** **Decidido:** a curva inteira de preços é da sessão de economia (pagamento generoso, ferramentas caras, a sobra vai para skins). A tabela abaixo é só a **ordem de ensino** que a UX pede; os números são da economia.

| Faixa | Preço (tokens) | O que entra | Dá para comprar (média) |
|---|---|---|---|
| 0 · vem com o robô | grátis | Água (pano), aspirar forte, scanner, base | início |
| 1 · básicas | 100–150 | **Sabão**, **Cortador**, Tanque de Água +250 | depois do C1 |
| 2 · capricho | 250–350 | **Cera** (encerar/polir), **Secador**, **Módulo de pulo**, tanques nível 2 | depois de ~3 contratos |
| 3 · especialista | 400–600 | **Thinner**, Lanterna nível 2, as melhorias **Plus** (Sabão Plus = antialérgico) | depois de ~6 contratos |
| caixas (visual) | 100 / 250 / 600 | Caixinha / Plus / Pro Max: **à venda desde o começo**, sem trava | livre: "ferramenta ou caixa" é escolha do jogador |

**Árvore dos primeiros contratos** (cada lote puxa a próxima faixa):

| Lote | Contratos que chegam | Pedem | Ensina |
|---|---|---|---|
| Início | **C1 Primeiro dia** (kitnet P) | só Água | tudo da 1.2 |
| Depois do C1 (3 novos) | a) P só Água (para juntar tokens) · b) P com mancha de óleo (**Sabão**) · c) M com quintal (**Cortador**, a grama é bônus) | faixa 1 | Sabão + esfregar [□], roda [L1], scanner [△] na 1ª mancha que a Água não tira; Cortar e Soprar |
| Depois da 2ª entrega (3 novos) | a) sala de madeira, tag **Exigente** (**Cera** é bônus) · b) **lavagem de tapete** (Pulo + Secador) · c) M só com a faixa 1 | faixa 2 | Encerar → Polir; ciclo do tapete; tag Exigente |
| Depois da 3ª (3 novos) | a) **Ateliê** (tinta seca → **Thinner**) · b) **Sem luz** (lanterna) · c) o primeiro **G** | faixa 3 | "Thinner não combina com carpete"; lanterna e bateria |
| Depois | Alérgico (Sabão Plus), Frágil, Achados e perdidos, Visita chegando (relógio), clientes que voltam | — | cada tag nova: 1 balão na 1ª vez que aparece |

**Ritmo:** o C1 leva uns 5 min, e os outros 6–10 min cada. Com essas faixas, sai uma compra de ferramenta a cada 1–2 contratos na primeira hora.

### 1.3b "Novo" como e-mail não lido (contratos e Loja)

**Contratos** (*economia: estado de lido; ui: chip e contadores*)
- Um contrato liberado nasce **não lido**, com o chip **NOVO** (MINT) na linha da lista.
- **Lido = o jogador abriu:** o foco ficou ≥ 1 s na linha (o e-mail aparece no painel da direita) ou ele clicou/entrou no detalhe. Nesse momento o NOVO sai com um "pop" (antecipação, encolhe e some), como um e-mail marcado como lido. Passar o foco rápido por uma linha **não** conta.
- O estado é por save: `Economy.contracts_read` (seed → true), salvo do mesmo jeito que o `unseen` da Loja, que já existe (`Economy.unseen` / `mark_seen`). Hoje o `contratos.gd` recebe `new_seeds` do host; passa a ler do `Economy`.
- **Ordem da lista:** não lidos primeiro (os mais novos no topo), depois os lidos.
- O "Novo" do **cliente** de primeira vez vira a tag **"1ª vez"** (ver 2.1), para não confundir com "não lido".

**Contadores, como uma caixa de entrada** (*ui*)
- **Base / hub:** a linha "Contratos" mostra um chip **"2 novos"** (MINT) à direita, que some no 0. A linha "Loja" mostra **"1 novo"** pela mesma regra.
- **Menu da estação (doca) e pausa:** o mesmo chip ao lado de "Contratos" e "Loja".
- **Escolha de save:** o slot mostra "3 contratos novos" na linha de info.
- Depois de uma entrega, o resultado termina com o cartão **"3 contratos novos chegaram!"** antes de voltar à Base.

**Loja** (*economia: estado; ui: selos*)
- **NOVO** num item = ainda não teve foco (o `unseen` que já existe). Com a Loja toda aberta, isso só vale no **primeiro acesso** de cada aba, para não ficar tudo verde no começo.
- **Selo "Dá pra comprar"** (moedinha + ponto MINT) quando a carteira passa do preço **pela primeira vez** desde a última visita; some quando o item recebe foco. É o "novo" que importa na Loja.
- **Pedido de contrato:** se um contrato aberto pede a ferramenta, a linha dela na Oficina mostra o ícone do robô + "Pedido em 1 contrato".
- As **abas** (Ferramentas, Tanques, Melhorias, Caixas) mostram um ponto quando têm algo novo ou que dá para comprar; o chip da Base soma tudo.
- **Do cartão para a Loja:** no detalhe do contrato, a ferramenta que falta tem o atalho "[□] Ver na Oficina", que abre a Oficina com o foco nela; Voltar retorna ao contrato.

### 1.4 Formato da dica (spec para a arquitetura e a UI)
- **Dados (`TutorialHints`, novo, passa pela arquitetura):** `id, gatilho (sinal), texto pt-BR com {glifo:ação}, quando some (condição), repetição (1x por save / 1x por cômodo / cooldown N s), prioridade`.
- **Balão:** o `RobotSpeech` atual, com o **glifo vivo do aparelho** dentro do texto e no máximo ~60 caracteres. Fica até a condição de fim acontecer ou por 6 s; depois disso, encolhe para um "!" no robô até a condição ser cumprida.
- **Linha "Próximo passo"** (só no tutorial e nos contratos de história): no painel de objetivo, embaixo do título, com o glifo e o mesmo verbo da barra de atalhos.
- **Destaque no mundo:** um anel pulsando (mesmo shader do sonar) no alvo do passo (a mancha, a base).
- **Lista de gatilhos reativos** (além do roteiro), todos 1x por cômodo:

| Gatilho | Texto | Dono |
|---|---|---|
| Segura Limpar com tanque vazio | "Tanque vazio! A base enche [△ perto da base]" | codigo |
| 3ª vez com o tanque vazio no mesmo contrato | "Queria um tanque maior… Tem na Oficina" | codigo |
| Ferramenta errada na sujeira | "Água não tira óleo. Tenta o Sabão [L1]" | codigo |
| Encerar chão sujo | "Acho que devia limpar o chão antes de encerar" | codigo |
| Encerar chão que não leva cera | "Esse chão não parece precisar de cera" | codigo |
| Borda de tapete sem o pulo | "Não consigo subir… preciso de um pulo" | codigo |
| Ferramenta trancada na roda | "Thinner trancado. Tem na Oficina!" (já existe) | — |
| Cômodo 100% | "Prontinho!" + faíscas (já existe a comemoração) | — |
| Casa ≥ 95% | "Tudo limpo! Bora entregar na base" | codigo |
| Thinner no tapete | "Hmm, thinner não combina com carpete" | codigo |
| 20 s parado sem fazer nada no tutorial | repete a dica do passo atual | codigo |

---

## 2. Revisão de clareza e coerência

### 2.1 Nomes: uma palavra para cada coisa (aplicar em todas as telas)

| Coisa | Hoje aparece como | Proposta | Onde mudar | Dono |
|---|---|---|---|---|
| Sabão (id `desengordurante`) | "Sabão" na roda; "Mancha de óleo" pede "Pano + Sabão" | **Sabão** em todo lugar; o scanner lista só **ferramentas da roda** | `DirtKinds.KINDS.needs` → ids da roda | codigo |
| Aspirador / Pano | o scanner pede "Aspirador" e "Pano", que não existem na roda | sumir: aspirar é do corpo; pano = **Água** | `DirtKinds.ITEMS`, `scan_card` | codigo, ui |
| Cera | "Cera" (roda), "Enceradeira" (item), "Politriz Plus" (Oficina), "Polir" (ação) | ferramenta **Cera** (Encerar / Polir). **Decidido:** toda ferramenta tem **um Plus** (qualidade) + **um 2º eixo** (capacidade ou alcance), ver "Melhorias: dois tipos por ferramenta" em `decisoes.md`. Nomes na Oficina: "**Cera Plus**" + "**Tanque de Cera +250 g**" / "**Disco maior**"; o mesmo padrão "<Ferramenta> Plus" + "<eixo>" para todas. Some "Politriz Plus", "Secador turbo" e "Enceradeira" | `DirtKinds.ITEMS`, `Economy.SHOP` | codigo |
| Upgrades Plus | "Água plus", "Thinner plus", "Sabão Plus", "Secador turbo" | sempre **"<Ferramenta> Plus"** com P maiúsculo; o turbo vira "Secador Plus" (o efeito "turbo" fica na descrição) | `Economy.SHOP` | codigo |
| Ação principal da Água | "Limpar"; o □ é "Aspirar", mas o aspirador já está sempre ligado | ○ **"Passar pano"**, □ **"Aspirar forte"** (o R2 fica livre, C3) | `DirtKinds.ACTIONS` | codigo |
| Tag de cliente x contrato novo | "NOVO" (contrato recém-liberado) e "Novo" (cliente de primeira vez), lado a lado | contrato: chip **NOVO** = **não lido** (1.3b); cliente: tag **"1ª vez"** | `ContractCatalog._tags`, `contratos.gd:269` | codigo, ui |
| Fase x contrato | pausa: "Selecionar fase", "Reiniciar fase"; caixa: "Termine a Fase 1" | no modo contratos: **"Recomeçar a casa"**, **"Desistir do contrato"**; trava da caixa: sai (Loja toda aberta); "Selecionar fase" só no modo debug | `pause_menu.gd`, `box_card` | ui |
| Personalizar | "Customizar" (doca), "Personalizar" (título) | **Personalizar** | `dock_menu.gd:38` | ui |
| Nome do cômodo | cartão: "Limpar o quarto do casal"; pausa: "Limpar o quarto" | mesmo texto do cartão em todas as telas (uma fonte só: `task.text`) | `pause_menu.gd` | ui |
| Botão de escanear | CLAUDE.md: "F / pad X"; barra de atalhos: △ / Y | conferir o `GameInput` e atualizar o CLAUDE.md; △ na base vira "Base" (ok, mas avisar com a dica) | doc | codigo |

### 2.2 HUD (`depois_hud_1280`)
- **A barra de atalhos colide com o rádio em 1280** (o "Contrato" encosta no card "Rádio cozy"). Conserto: no máximo 5 itens, sempre centralizada entre o círculo da ferramenta e o rádio; o `ui_check` mede a distância. *ui*
- **8 atalhos ao mesmo tempo** é muito para quem começa. Conserto: **contextual**. Fixos: Andar, ação principal e □ da ferramenta. O resto só quando serve: Escanear perto de sujeira desconhecida, Ação perto de algo interativo, Produtos quando há mais de 1 ferramenta liberada, Contrato quando há contrato. Correr vai para "Controles" nas Opções. *ui*
- **O painel de objetivo é ilegível**: a legenda tem ~10 px em 1280, e o "falta: poeira, ???" é cinza-claro sobre branco. Conserto: legenda ≥ 20 px a 1080p (`body` caption), `INK_SOFT` → `INK`, e o "???" vira um chip "? escanear [△]". *ui*
- **O tanque** só aparece como anel no círculo da ferramenta. Sem número, o jogador não sabe quanto resta. Conserto: o anel ganha um alerta (pulsa `PEACH` abaixo de 20%) + "300 ml" pequeno ao lado do nome; o mesmo dado aparece na roda. *ui*
- **Os nomes de cômodo no chão** ("Cozinha", "Sala") são ótimos, manter. Por coerência, o painel diz "Cozinha 0%", e esse é o mesmo nome. ✔
- **Correr ("R1") e Limpar** quando o tutorial não ensinou: escondidos até serem ensinados (seção 1.3). *ui + codigo*

### 2.3 Contratos: lista e detalhe (`depois_contratos_1280`)
- **Títulos cortados** ("Faxina co…", "Casa fechad…") porque os chips roubam a largura. Conserto: o título usa a linha toda; tamanho, NOVO e preço vão para a 2ª linha junto do cliente. *ui*
- **Ícone de maleta + "2"** não se explica. Conserto: cadeado + os **ícones das ferramentas que faltam** (até 2) no lugar do número. *ui*
- **"Você não tem: Cortador, Sabão Plus (loja)"** é contraditório: o robô tem o Cortador na roda. Conserto: a lista vem do mesmo `owned` da roda; listar só o que **dá para comprar**, com "Tem na Oficina". *codigo*
- **"obrigatória" em todas as tarefas** é ruído. Conserto: marcar só a exceção, com o chip **"bônus"** (+N tokens) nas opcionais; obrigatória = sem chip. *ui*
- **O preço aparece duas vezes** (linha e rodapé). Conserto: no rodapé, "Paga até 554 [token]" à esquerda do botão (deixa claro que é o máximo). *ui*
- **"mais tarefas abaixo (analógico direito)"**: texto no lugar de glifo. Conserto: seta + glifo do stick direito, ou rolagem pelo foco. *ui*
- **O balão da tag cobre a tag vizinha.** Conserto: balão embaixo da fileira de tags. *ui*
- **Um contrato G no primeiro dia** (ver Top 1 e a árvore da 1.3). *economia*
- **"Você não tem: X"** vira "Precisa do X · N [token] na Oficina" + o atalho "[□] Ver na Oficina" (1.3b). *ui*

### 2.4 Finalizar e resultado (`depois_finalizar_1280`, `depois_resultado_1280`)
- **Finalizar:** "O pagamento é proporcional" esconde a multa de −25% por cômodo não limpo. Conserto: listar os cômodos com o status (✓ / ◐ / ✗) e uma **prévia do total** ("Se entregar agora: ~124 [token], Banheiro desconta 30"). Primeira vez: dica "Cômodo sem limpar desconta um pouquinho". *ui + codigo*
- **"segure" com o anel vazio** ao lado de "Entregar" está certo pelo DS. O foco padrão em "Voltar a limpar" está certo. ✔
- **Resultado:** a barra de atalhos mostra "Escolher" e "Voltar" com um botão só, e o Voltar não tem para onde ir. Conserto: só "[✕] Continuar" (e "[✕] Pular" enquanto a animação roda). *ui*
- **Linha "Banheiro · não limpou · faltou: manchas"**: se não limpou nada, o "faltou" é óbvio. Conserto: a sublinha diz "cliente descontou 25%" (explica o −30). Tom cozy: o título continua "Contrato concluído". *ui*
- **Bônus e ônus** ainda não aparecem no print. Conferir com um contrato que tenha bônus; o grande espaço vazio fica bom quando eles entrarem. *ui*
- **Novidade liberada** depois do extrato (ex.: "Loja liberada!", "Cortador na roda!"): um cartão-prêmio antes de voltar aos Contratos. *ui*

### 2.5 Base / hub, Loja, Caixas
- **Base (`depois_base`):** "Personalizar" não está no menu (só aparece com △ dentro da base). Conserto: 3ª linha **Personalizar**, ou explicar com uma dica. "Voltar" na barra de atalhos: definir que volta ao Menu principal ou tirar. *ui*
- **Oficina (`depois_loja_oficina`):** duas fileiras de abas (Oficina/Caixas + Ferramentas/Tanques/Melhorias) e o título "Oficina" repete a aba (o DS §3 proíbe). Conserto: tirar o título do card e usar abas no topo. A aba Ferramentas tem 1 linha num card enorme. Conserto: listar também as ferramentas **que você já tem** (estado "owned" ✓). Isso preenche a aba e ensina o que cada uma faz. *ui*
- **Melhorias Plus:** a descrição diz o efeito, mas não o ganho. Conserto: "gasta 40% menos" / "1 passada em vez de 2" em todas (padrão: verbo + número). *ui + codigo (texto)*
- **Caixas (`depois_loja_caixas`):** a Pro Max trancada está **cinza e sem cadeado**, contra o DS §4a-2. Conserto: com a Loja toda aberta (1.3), a Pro Max **não tem trava**, só é cara; sem dinheiro, aparece fraca pelo `price_tag`, nunca cinza nem com "Termine a Fase 1". O título "Caixas" repete a aba: tirar. No card focado (roxo), o swatch "Épico" (roxo) some. Conserto: um contorno branco no swatch quando o card está focado. *ui*
- **Comprar e abrir (segure)** é bom e coerente com o Entregar. ✔

### 2.6 Menu principal, saves, pausa
- **A carteira no menu principal** (640, ou 0) aparece antes de escolher o save, e é o valor de qual jogo? Conserto: sem carteira no menu principal nem na escolha de save (o slot já mostra os Tokens). *ui*
- **"Voltar" na barra de atalhos do menu raiz** não faz nada. Tirar. *ui*
- **Estilo do foco não é igual:** menu principal e Base = fundo **roxo**, pausa = fundo **lavanda**. Conserto: um só (`menu_button` focado = roxo). *ui*
- **A pausa não tem Opções nem Controles**, e o jogador não consegue rever os botões no meio do jogo. Conserto: "Opções" e "Controles" (uma tela com o mapa do controle e os verbos da tabela 2.1). *ui*
- **"Selecionar fase" no meio de um contrato** sai sem avisar. Conserto: "Desistir do contrato" com segurar e o aviso "Você perde o pagamento deste serviço". *ui + codigo*
- **"Sair do jogo"** na pausa: no console, prefira "Menu principal". *ui*
- **O painel "Contrato ativo" da pausa** está ótimo (✓ / % / círculo, igual ao cartão). ✔

### 2.7 Customização, scanner e prompts
- **Customização:** não há print na `folha/`. Pedir à UI um print `depois_personalizar_1280` para revisar. Pelo código: o título "Personalizar" ✔; as categorias Cor/Acabamento/Estampa/Antena/Chapéu ✔; o modo de ajuste ("Posição X/Y/Z, Giro, Escala") é avançado e deve ficar atrás do △, com dica na 1ª vez. *ui*
- **Cartão do scanner:** "Nada a limpar aqui ✨" usa um glifo de texto (o DS proíbe). Conserto: ícone `estrela4`. "Como limpar" + a lista de ferramentas: mostrar o **glifo da ação** ao lado ("Sabão · [□] Esfregar"). *ui*
- **Placas de passagem** com nome longo ("Cantinho da cera") ainda não cabem (pendente na Fila). *level*

---

## 4. Tooltips e dicas: o importante está lá, é curto e é coerente?

**Molde único proposto para todo balão de dica** (tag, item da loja, regra, scanner): **o que é / o que muda → o que fazer → quanto vale**, no máximo 2 linhas e ~90 caracteres. Exemplo: "Sem luz · A casa está escura. Use a lanterna [R3]. Paga +25%."

| Onde | Hoje | Problema | Conserto | Dono |
|---|---|---|---|---|
| Tag "Sem luz" | "A luz caiu: leve a lanterna." | lanterna não se "leva"; o botão não aparece; o +25% não aparece | "A casa está escura. Acenda a lanterna [R3]. Paga +25%." | codigo (texto `MODIFIERS`) |
| Tag "Frágil" | "Não derrube nada." | não diz a consequência (ônus? dívida dos vasos?) nem o +15% | "Tem coisa que quebra. Cada quebra desconta. Paga +15%." | codigo |
| Tag "Alérgico" | "Precisa do Sabão Plus (antialérgico). O sabão comum dá alergia." | bom, mas não diz o que acontece sem ele | "Só aceita Sabão Plus. Sem ele, o pagamento cai. Tem na Oficina." | codigo |
| Tag "Exigente" | "5 estrelas pagam 30% a mais (em vez de 20%)." | ✔ é o melhor; serve de padrão | — | — |
| Tag "Perdeu coisas" | texto longo | não diz onde fica a zona de entrega | "Ache os itens certos e solte na área ao lado da base. Item errado desconta." | codigo |
| Tag "Novo" / "Voltou" | "Primeira vez que chama o Vivicobô." | "Novo" colide com o chip NOVO (ver 2.1) | tag "1ª vez" | codigo, ui |
| Regra do contrato: 3 textos | tag ("Precisa do Sabão Plus (antialérgico)…"), regra do HUD (`RULE_TEXT`) e tarefa-ônus "Precisa do Sabão Plus" | a mesma regra escrita 3 vezes de jeitos diferentes | **uma fonte**: `MODIFIERS[m].rule` (curta, para o HUD e a tarefa) + `.hint` (o balão) | codigo |
| Multiplicadores de pagamento | não aparecem em lugar nenhum | o jogador não sabe por que um contrato paga mais | o balão termina com "Paga +N%"; o cartão mostra o total já somado | ui, codigo |
| Oficina: trancado | note "Bloqueado" (genérico) | o DS §4a-2 pede o motivo e o que destrava | sempre "Precisa de X" / "Depois do contrato N" | codigo (`oficina.gd:122`) |
| Oficina: Secador turbo | "Esquenta com o uso e seca em volta e à frente" | sem número; os outros têm | "Seca 1,8× mais largo, e à frente" | codigo |
| Oficina: Sabão Plus | nome "(antialérgico)" + detalhe "…antialérgico" | repetido | nome "Sabão Plus" + detalhe "Antialérgico · gasta 40% menos · óleo em 1 passada" | codigo |
| Roda: legenda da Água | "tira manchas e poeira" | a poeira sai sozinha (aspirar é sempre ligado) | "tira manchas" / □ "puxa poeira de longe" ✔ | codigo |
| Barra de atalhos: "Produtos" | abre a roda de ferramentas | a roda tem ferramentas, não produtos | **"Ferramentas"** | ui |
| Barra de atalhos: "Ação" | verbo genérico | o jogador não sabe o que vai acontecer | verbo do contexto: "Pular", "Pegar", "Soltar", "Entregar" (sem alvo: "Pular") | ui, codigo |
| Scanner "???" / "?" | "?" para o item que falta | não diz se é coisa a comprar ou a descobrir | à venda: "Tem na Oficina"; ainda não liberado: "? Descubra mais tarde" (cadeado) | ui, codigo |
| Carteira | só a moeda, sem nome | o termo "Vivico Tokens" nunca aparece na tela | o 1º "+N" mostra o balão "Vivico Tokens! Gaste na Loja"; o foco na carteira (menus) mostra o nome | ui |
| Balão da tag no controle | só com a tag focada (→ entra nas tags) | ninguém descobre que dá para ir à direita | o foco mostra "[→] Ver tags" na barra de atalhos do Contratos | ui |

---

## 5. Usabilidade no controle

**Mapa atual (`GameInput._add`):** ✕/A = Ação (pulo) · ○/B + R2 = Limpar · □/X = 2ª ação · △/Y = Escanear (na base: Personalizar) · L1 = roda · R1 = correr · L2 = precisão (+ câmera no experimento do stick direito) · L3 = contrato · R3 = lanterna · ↑ = sonar · ↓ = cômodos · ←/→ = rádio · Start = pausa · **Select = recarregar a fase**.

| # | Achado | Conserto | Dono |
|---|---|---|---|
| C1 | **Select recarrega a fase com um toque**, sem confirmar: o jogador perde todo o serviço | tirar do jogo; recomeçar só pela pausa, com segurar ("Recomeçar a casa") | codigo |
| C2 | **○ = Limpar no jogo e Voltar nos menus.** No meio da faxina, o jogador segura ○ e, se um menu abre (estação, aviso), ele fecha na hora | o menu que abre sozinho ignora o botão que já estava segurado até ele ser solto (input "armado" só no 1º release) | codigo |
| C3 | Limpar está em **dois botões** (○ e R2) e ○ é o "voltar" universal | **Decidido:** Limpar fica no **○** (○ e □ são os botões de ação); ○ é Voltar **só nos menus**. O **R2 sai do Limpar** e fica livre para uma ação futura. Aplicar o C2 (o menu ignora o ○ que já estava segurado) | codigo |
| C4 | **L2 faz duas coisas** (precisão e, no experimento, modificador da câmera) | escolher um: precisão no L2, câmera no stick direito sem modificador | codigo |
| C5 | **L3 para o contrato** é desconfortável e dispara sem querer ao andar (o L3 é o clique do stick que move o robô) | **Decidido:** Contrato no **Select** (PS: Create/Touchpad, Xbox: View, Switch: −). **O L3 sai**: é o stick de andar, então dispararia sem querer. O Select fica livre porque o recarregar sai do jogo (C1) | codigo |
| C6 | **Atalhos sem rótulo nenhum:** precisão (L2), sonar (↑), lanterna (R3), rádio (←/→), cômodos (↓) não aparecem em lugar nenhum | tela **"Controles"** na pausa e nas Opções, com o desenho do controle e os verbos da tabela 2.1 | ui |
| C7 | **Resultado e menu raiz** mostram "Voltar", que não faz nada (beco sem saída visual) | a barra de atalhos só lista o que funciona; o ○ no menu raiz pergunta "Sair do jogo?" | ui |
| C8 | **Duas fileiras de abas na Loja:** as de fora usam L1/R1 (Q/E) e as de dentro só ←/→ | uma fileira só (Ferramentas · Tanques · Melhorias · Caixas) com L1/R1; ←/→ fica livre para os cards | ui |
| C9 | **Ordem do foco no Contratos:** lista → (→) tags → tarefas → Aceitar, mas a barra de atalhos só diz "Escolher/Confirmar/Voltar" | a barra mostra "[→] Detalhes" e "[R-stick] Rolar tarefas"; o ○ no detalhe volta para a lista, não sai da tela | ui |
| C10 | **Desistir do contrato** é um toque ("Selecionar fase") e Aceitar é um toque | Aceitar continua toque (dá para desistir); **Desistir = segurar** | ui, codigo |
| C11 | **Roda de ferramentas:** segurar L1 + stick + soltar ✔, mas sem stick (soltar logo) não troca | toque rápido no L1 = volta para a ferramenta anterior (como troca de arma) | codigo |
| C12 | O foco inicial de cada tela nem sempre é o mais seguro | regra: foco inicial = a ação **segura e mais provável** (Finalizar: "Voltar a limpar" ✔; Resultado: Continuar ✔; Caixas: a caixa mais barata que dá para comprar; Contratos: o contrato de história) | ui |
| C13 | O hold Triângulo / L3+R3 (apagar o visual) não tem anel visível fora da customização | todo segurar mostra o `hold_gauge`, sem exceção | ui |

---

## 6. Usabilidade no teclado (e mouse)

**Mapa atual:** WASD/setas andar · Espaço limpar (e confirmar nos menus) · X esfregar · **J** ação · F escanear · G sonar · Shift correr · Ctrl precisão · Tab roda (1–6 escolhe direto) · Q/E câmera (abas nos menus) · K contrato · B lanterna · C/V rádio · T personalizar · **R recarrega a fase** · **L próxima fase** · **H / N** chapéu/antena (debug) · Esc pausa/voltar · Backspace voltar · +/- e roda do mouse zoom.

| # | Achado | Conserto | Dono |
|---|---|---|---|
| K1 | **Teclas de dev no jogo final:** R recarrega a fase, L pula de fase, H/N trocam o chapéu. Um toque sem querer apaga o serviço | só com `OS.is_debug_build()` ou atrás do DebugKit | codigo |
| K2 | **Cômodos (↓ no controle) não tem tecla** | tecla **Z** (perto do WASD) | codigo |
| K3 | **J** para Ação fica longe da mão do WASD | **F** = Ação (padrão de PC) e **R** = Escanear (livre depois do K1), G = sonar logo ao lado: F/R/G formam um grupo | codigo [DECIDIR] |
| K4 | **X muda de sentido:** no jogo é esfregar; na customização, segurar X apaga o visual inteiro | apagar visual = segurar **Delete**; o X fica só como 2ª ação | codigo |
| K5 | **R** = recarregar fase no jogo e resetar acessório na customização | resetar acessório = **Backspace**/Delete; o R vai para o Escanear (K3) | codigo |
| K6 | Lanterna no **B** não tem lógica | **L** (de Lanterna; livre depois do K1) | codigo |
| K7 | **A roda escolhe com 1–6**, mas nada mostra os números | no teclado, cada fatia da roda mostra a tecla (1–6); a barra de atalhos diz "[Tab] ou [1–6] Ferramentas" | ui |
| K8 | **Os glifos mostram a letra QWERTY**, mas as teclas são físicas (`physical_keycode`): no AZERTY aparece "W" e a tecla é "Z" | o glifo usa `DisplayServer.keyboard_get_label_from_physical()`; sem arte, cai no keycap genérico que já existe ✔ | ui |
| K9 | **Mouse nos menus é parcial:** funciona em Menu, Base, Contratos, Finalizar, Oficina, Gacha e Personalizar; **não funciona** em Resultado, abas da Loja, Caixas, menu da estação/doca, terminal, cartão do contrato (L3) e roda | mouse em todos: hover = foco, clique = confirmar, botão direito = voltar, roda = rolar; segurar o clique = hold; a lista sai no `ui_check` | ui |
| K10 | **Rolar tarefas no Contratos:** o texto diz "analógico direito"; no teclado é PageUp/PageDown, e ninguém sabe | glifo do aparelho em uso ("[PgDn]", "[roda]") | ui |
| K11 | **Limpar sem mouse no jogo:** só o teclado funciona | opcional: clique esquerdo = Limpar, direito = 2ª ação (quem joga de mouse na mão direita) | codigo [DECIDIR] |
| K12 | Espaço = Limpar no jogo e Confirmar no menu | ok (mesma ideia de "ação principal"), mas aplicar a regra do C2: o menu que abre sozinho ignora o Espaço segurado | codigo |

**Mapa de teclado DECIDIDO** (Matheus deixou com a UX; sem conflito depois do K1): WASD andar · Espaço limpar · X 2ª ação · **F ação** · **R escanear** · G sonar · Shift correr · Ctrl precisão · Tab/1–6 ferramentas · Q/E câmera · K contrato · **Z cômodos** · **L lanterna** · C/V rádio · T personalizar · Esc pausa. Na customização: **Delete** = zerar o acessório (modo de ajuste) e **segurar Delete** = apagar o visual inteiro (fora do modo de ajuste). Z, L, K e Delete não têm glifo Kenney: usam o keycap genérico que já existe (nada para baixar). Pacote para o codigo: `input-package.md` na pasta de notas da coordenação.

---

## 7. Pedido de print: customização (para a UI)
Para revisar a Personalizar, gerar em `planos/prints/telas/folha/` (1280 e 1920):
1. `depois_personalizar_cor_*.png`: aba Cor com o cursor na grade, item usado com ✓.
2. `depois_personalizar_chapeu_*.png`: aba Chapéu com um item **trancado** focado (cadeado + motivo) e um usado.
3. `depois_personalizar_ajuste_*.png`: modo de ajuste (△) com os valores X/Y/giro/escala e o anel de segurar do "voltar a 0".
4. `depois_personalizar_teclado_*.png`: o mesmo do 1, mas com a barra de atalhos em modo teclado (para conferir glifos e o X/Delete do K4).

---

## 8. Quem faz o quê (resumo para a coordenação)
- **Progressão (1.3 / 1.3b):** economia: todas as ferramentas compradas (só a Água vem com o robô), faixas de preço, contratos que chegam de 3 em 3 com a regra anti-trava, `contracts_read`, selo "Dá pra comprar". ui: chip NOVO que some ao ler, contadores "N novos" na Base, estação, pausa e slot, cartão "contratos novos chegaram", atalho "Ver na Oficina".
- **Novos (seções 4–7):** codigo: tirar R/L/H/N/Select do jogo final, textos dos `MODIFIERS` e da Oficina no molde do balão, input "armado" nos menus que abrem sozinhos, mapa de teclado depois do ok. ui: mouse em todas as telas, tela Controles, glifos pelo layout do teclado, uma fileira de abas na Loja, os prints da customização.
- **arquitetura:** `TutorialHints` (dados, gatilhos, persistência por save), o C1 fixo e os lotes de 3 contratos no `ContractCatalog` (com a regra anti-trava), o estado de lido no `Economy`.
- **codigo:** o roteiro do C1 e as dicas reativas (tabela 1.4), os nomes da tabela 2.1 em `DirtKinds` e `Economy`, a prévia do total no Finalizar e a lista "Você não tem" a partir do `owned` da roda.
- **level:** a kitnet do C1 (base no caminho, café na pia, poeira nos cantos do banheiro) e os cenários dos contratos 2–7.
- **lore:** o e-mail da Teca (C1), a cutscene do Vivicobô ligando pela primeira vez (ele é robô, nunca uma pessoa transformada), os e-mails dos primeiros lotes de contratos e as falas do robô (revisar o tom).
- **ui:** barra de atalhos contextual, legibilidade do painel de objetivo, linha "Próximo passo", contratos (títulos, chips, bônus), Finalizar/resultado, Oficina/Caixas (abas, trancado), menu/pausa (foco, Opções, Desistir) e o print da customização.

**Decidido (Matheus, 18/12):** Cera com um Plus só (padrão Plus + 2º eixo em toda ferramenta); "pular o primeiro dia" só aparece se outro save completou o tutorial, mais a opção nas Opções; preços com a sessão de economia; Limpar fica no ○ e o R2 fica livre.

**Decidido também:** C5 (contrato no Select, sem L3) e o mapa de teclado da seção 6. Nada mais em aberto nesta revisão.
