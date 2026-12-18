# Vivicobô Adventures — decisões

## Fila e status (atualizado 18/12 23:00)
Tudo até 18/12 ~19h está commitado e no GitHub. Depois disso (Plus, caixas 3D, cartão do contrato, janelas, tapetes) ainda sem commit. Ideias novas vão para o backlog (seção "Contratos novos" e afins), não para a fila, a menos que você diga "agora".

### ✅ Pronto (no jogo, sem commit)
- Ferramentas Plus (Sabão Plus = antialérgico, Cera, Cortador, Politriz Plus), dinheiro só na entrega do contrato, aviso de ferramentas que faltam em todo cartão, abertura 3D das caixas com "1/3", L3 abre o contrato.
- Menu principal, 3 saves, hub, loja (Oficina + Caixinha / Caixinha Plus / Caixinha Pro Max), contratos, tela de resultado.
- Pagamento por cômodo (✓ completo, ◐ parcial, ✗ não limpou), bônus, total; entregar sem limpar = 0; aviso antes de entregar incompleto.
- Clientes que voltam, achados e perdidos (carregar + área de entrega), dívida dos vasos (só lógica; faltam fases).
- Carteira única no canto direito em todas as telas; anel de foco; ícone do robô nos contratos; contrato igual em todas as telas (✓ / % / círculo vazio).
- Pausa com o contrato ativo ao lado e "Selecionar fase"; painel de objetivo único à esquerda (direcional ↓ abre/fecha); ferramenta num círculo embaixo à esquerda; rádio embaixo à direita.
- Paredes novas: as viradas pra câmera ficam baixas com topo sólido, as do fundo altas; só abaixa o pedaço que esconde o robô; emendas sem cintilação.
- Base redonda (DockPad) em todas as fases.
- Sujeira de pet conta na barra e no fim do cômodo; Encerar/Polir corrigidos (paravam em 50%).
- Rastro molhado some suave no fim do tanque; chão claro mostra o molhado; o robô seca chão que já está secando (só água).
- Tapetes do colecionador (7 formatos, 8 estampas, 3 alturas de pelo); thinner estraga tapete/carpete.
- Sons: esfregar continua no chão molhado; um aviso único de tanque vazio + vibração.
- Robô empina nos discos de esfregar; robô que cai volta pra base; botões que se multiplicavam no aviso de item corrigidos; moeda Vivico Token refeita.
- Nome no jardim fica abaixo do robô (pedido de ontem).

### 🔨 Em andamento
- **Tapetes v3:** tapetes em camadas com texturas livres (fundo + moldura + filetes + cantos, cada um opcional); variações dos antigos de que você gostou; ondas simétricas com ponta reta. Folha: planos/prints/tapetes/tapetes_v3.png.
- **Lore:** reorganizando a Casa do Fantasma (Dona Amélia) na estrutura nova; arcos em planos/lore.md e planos/lore_v2_crime.md.

### ✅ Pronto hoje (sem commit)
- Bateria da lanterna + selo no HUD + "Lanterna melhor" / "Bateria maior" na Oficina.
- Pisos de foto CC0 (taco, cimento queimado, terracota, mármore, vinil) e epóxi da oficina com ralo.
- Casas: tamanhos Kitnet e Enorme (também nos contratos), oficina de lavar tapetes com mosaico.
- Planos: tutorial e clareza (planos/ux.md), lore (planos/lore.md + lore_v2_crime.md), kit de móveis 3D e paredes curvas (planos/kit_props.md).

### 📋 Fila (ordem de prioridade)
1. Pendentes antigos da Fase 1: tela cinza ao trocar de fase pelo pause, nomes longos nas passagens, metade escura da garagem, origem de cada sujeira.
2. Começo do jogo (UX top 1): Contrato 1 "Primeiro dia" na kitnet, loja toda aberta com preço dando o ritmo, contratos chegando de 3 em 3 com "Novo" de e-mail não lido.
3. Dicas do robô (balão que mostra o botão) — arquitetura primeiro.
4. Blender (sessão nova, cartão esperando você): caixas v3, frigobares, mesas redondas, beliche; depois o kit de móveis por ordem do kit_props.md.
5. Contratos com história (dados do lore no catálogo): achados e perdidos espalhados → colecionador de tapetes → vasos → Famílias (máfia de mentira, contra o relógio) → fantasma → polícia (opcional).
6. Mecânicas novas que o lore pede (arquitetura primeiro): escada/2º andar, apagão e luz de emergência, fusível e disjuntor, rádio com chiado, eventos de susto (passos, porta, bichinhos na lanterna), casa que muda, cômodos que abrem por visita, scanner lendo rótulos, perguntas na entrega (quem/arma/cômodo), luz de sirene, opção "casos policiais" no início.
7. Plantas novas no gerador: restaurante; casa-labirinto do fantasma. Arcos sobre portas e cantos arredondados.

### ❓ Esperando você
- (decidido) Cidade: Ribeirão das Bolhas, provisório.
- (feito) Sessão nova do Blender aberta.
- Commit do que está pronto hoje.

---


## Decidido (2026-12-16)
- Nome: **Vivicobô Adventures** (o Vivico virou um robô aspirador). Pasta `vivicobo/`.
- Foco do 1º protótipo: a sensação de limpar. Aspirar sempre ligado, segurar botão = pano (gasta água), molhado seca sozinho, estação de água, HUD com reservatório e % limpo.
- Robô começa como cilindro, sem olhos. Depois: olhos parecidos com os do Vivico, modelo no Blender.
- Chãos PBR de bibliotecas CC0 (ambientCG, Poly Haven) para escolher o estilo: taco, tábua, pedra, concreto, asfalto, azulejo, grama, carpete.
- Sem roguelike; melhorias permanentes estilo Metroidvania.

## Em aberto
1. **Estilo artístico:** quais chãos da galeria têm a cara do jogo? (mais realista x mais estilizado)
2. **Câmera:** perspectiva de FOV baixo (atual) ou ortográfica pura (tecla C)?
3. **Estrutura do mundo:** casa fechada abrindo cômodo por cômodo (sugestão) x linear x sandbox infinito.
4. **Bateria:** entra? Sugestão: sem punição (acabou, volta devagar pra base); raio de sol recarrega.
5. **Pano:** segurar botão (atual) ou liga/desliga?
6. **Grama:** cortador de grama como ferramenta (grama alta que você corta).
7. **Repositório no GitHub** (GPC-Guild/vivicobo?) e commit inicial.

## Ideias (backlog)
- Manchas como "portas" do Metroidvania: óleo (desengordurante), mofo, lama, etc.
- Potes/reservatórios estilo Zelda: água, sabão, desengordurante.
- Rodinhas de borracha: anda no carpete/terreno difícil sem penalidade.
- Limpo = mais rápido (já no protótipo); molhado = derrapa (já no protótipo).
- Cômodo 100% limpo "acende" (luz, móveis, bichinho) — referência Hozy.
- Referências: PowerWash Simulator, Hozy, Roombo: First Blood, Viscera Cleanup Detail, House Flipper, Unpacking, A Little to the Left, Untitled Goose Game, Hollow Knight, Metroid Dread, Splatoon.

## Estilo de arte (refs do Matheus, 2026-12-16)
Refs: `planos/refs/vivicobo_render.webp`, `planos/refs/vivico_render.webp`.
- Cara de **brinquedo de vinil / designer toy**: plástico fosco, cantos bem arredondados, poucas cores (pêssego/salmão monocromático + acentos), fundo roxo, luz suave de estúdio.
- Vivicobô já tem design: olhos de lente de câmera em órbitas redondas, antena, fones laterais, **bateria no peito** (vira o medidor de bateria!), placas no rosto.
- Props da ref viram upgrades: **chave de dar corda** (bateria/recarga), joystick (controle), ferramenta martelo/chave.
- Consequência: chãos fotorrealistas destoam. Caminho sugerido: PBR "de brinquedo" (texturas simplificadas, normal suave, cores quentes) + câmera com cara de diorama/miniatura.

## Direção de arte e visão (2026-12-16)
- **Objetivo: Metroidvania cozy**, com puzzles de limpar e ORGANIZAR. Ex.: upgrade de cesto pra levar roupas do chão até o cesto de roupa suja / máquina de lavar; tábua de passar que tomba e vira rampa; suspensão pra subir no tapete; tapetinho de pontinha levantada que enrola (segredo opcional).
- Base recarrega tudo; poças/mangueira recarregam água no caminho (e outros líquidos depois). Pano que suja: depois.
- **Claude é a diretora de arte.** Linha: wholesome, fofinho, gostosinho.
  - Personagem e props: vinil fosco, cantos arredondados, pastéis (pêssego, salmão, manteiga, menta, lavanda).
  - Mundo: materiais realistas (PBR), mas com cor puxada pro quente e relevo suavizado.
  - **Luz é o principal:** sol dourado de fim de tarde entrando pelas janelas (raios de luz no ar), sombras lavanda (a cor da marca), luz rebatida quente (GI), reflexos do cômodo no chão molhado.
  - Molhado muda o MATERIAL: escurece conforme a porosidade (carpete e concreto muito; azulejo quase nada), vira espelho onde tem filme d'água, e seca primeiro nos pontos altos.
  - A casa é um diorama em cima do "palco roxo" dos renders.
  - Grama: folhinhas da grama do golfe com a normal apontando pro céu (o truque do vídeo), gradiente de cortada a alta, o robô corta.
- **Controles:** controle (gamepad) é o principal, mas mouse+teclado tem que ser igualmente bom; toda dica de botão na UI segue o último dispositivo usado. Remapeamento: backlog.

## Rodada 2 (2026-12-16)
- Scanner (F / X): pulso de luz com grade, verde = você tem tudo, coral = falta item; cartão estilo Zelda Notes com "?" pros itens que faltam. Demo: óleo no Asfalto e no Concreto sujo pede Desengordurante (ainda não existe no jogo).
- Robô: roxo brilhante + preto difuso, cantos arredondados, visor verde (1/5 do círculo) dobrando por cima da quina, medidor de água fininho atrás (1/3 do círculo). Skin branca (V / R3).
- Molhado seca em ~9 s com gradiente visível no rastro. Grama em geometria (folhas finas na base, gordas no meio, pontudas). MSAA 4x + SMAA.
- HUD no estilo do Vivicos Golf (sessão de UI). Nomes dos chãos deitados na quina de cada chão.
- Packs PBR: ver `planos/pesquisa_materiais_pbr.md`. Decisão pendente: comprar? (1 mês de Substance R$189 ou bundle estilizado US$140)
- Ideias pro backlog: lanterna (frente + luz em volta da saia) pra cômodos escuros; skins e acessórios (bubble head, anteninha, lacinho, chapéu) como recompensa.
- **Regra de arte: cada sujeira tem que ser reconhecível A OLHO** (o scanner só confirma). Óleo = molhado "diferente", escuro com arco-íris forte que muda com o ângulo; encardido = fosco, acinzentado, entranhado nas frestas; cola = brilhante, translúcida, meio grossa com bordas em relevo; lama = marrom com relevo e pegadas. Pendente: o arco-íris do óleo atual está fraco demais.
- Referências de fofura, interação e menus: **Pokémon Pokopia** e **Animal Crossing**. Ideias pra prototipar: menu radial de produtos (detergente, desengordurante...) pra escolher o que borrifar ou usar ao passar por cima segurando um botão; upgrade de disquinhos de limpeza que saem pra frente.
- Scanner: o resultado aparece num balão de fala com "poim" apontando pra sujeira.
- **Em aberto:** como mostrar os equipamentos. Opção A: L1 abre um menu radial com todos (escolher o produto ativo). Opção B: lista vertical no canto inferior esquerdo. Talvez as duas: lista pequena sempre visível + radial pra trocar. **Não** fazer tooltip de power-ups em cima do robô.
- Ícones: desengordurante ok; cortador = ventiladorzinho/lâminas ou shuriken; aspirador = o próprio robozinho visto de cima; pano mais ondulado.

## Rodada 3 (16/12/2026): controles, scanner, feedback

- **Feito:** scan segurado (o cone fica aberto e acompanha o robô); corrida (B / Shift, 1,8×, não limpa, poeirinha atrás, inclina na curva só correndo); pano no R1/R2/A; zoom no direcional; câmera isométrica sem corte; derrapagem no molhado bem menor; restinho de sujeira abaixo de 8% some ao passar, e a área com 98,5% conta como limpa.
- **Ideia do humano: dois scans.** *Sonar* = pulso de 360° em volta do robô que destaca em amarelo, por alguns segundos, toda sujeira próxima (até restinhos). *Scanner* = o cone segurado, que diz o que é e o que precisa. Em aberto: o cone trava o robô no lugar (só gira) ou deixa andar?
- **Proposta de controles (aguardando o humano):** R2 limpar, L2 (segurar) scanner em cone, X/□ sonar, B/○ correr, A interagir, L1 menu radial de produtos, R1 usar produto/discos, Y câmera/mapa, direcional zoom e atalhos.
- **Água:** o tanque dura ~11 s de pano. Proposta: ~20 s no início, gastar só com o pano no chão, upgrades de tanque. O humano quer mais manchas só de água em algumas partes (água mais importante) e poder carregar bastante água.
- **Pendentes de feedback:** partícula de sucesso ao deixar uma área 100% limpa; poeira mais visível em pisos claros como o concreto (ajustar a cor/contraste da poeira por piso); action lines (do Vivicos Tennis) em momentos intensos.

### Rodada 4 (16/12/2026): ferramentas e celebração
- **Feito:** cada quadrado de piso comemora sozinho ao chegar a 100%: zera o resto, um brilho passa em diagonal e faíscas estouram (FloorPatch._complete, CleanSparkles).
- **Ideia aprovada pelo humano (a fazer):** enceradeira, só para pisos enceráveis (madeiras). Liga, encera o piso inteiro, e a madeira fica bem brilhante. Etapa de capricho depois de limpar.
- **Ideia (a fazer):** espanador, que limpa em arco na frente e alcança embaixo das cadeiras. Se entrar, a sujeira nesses lugares volta só para quem tem o espanador.
- **Menu radial (a fazer):** escolher entre pano d'água, enceradeira e espanador. Precisa da arquitetura de ferramentas antes da UI.
- **Controles pedidos na chamada (a fazer):** correr no R1, limpar na bolinha, radar (cone) no L1, pulso na setinha para cima.

## Próxima sessão (18/12/2026): brainstorm de features
- **PRIMEIRA COISA amanhã (pedido do Matheus):** corrigir o nome no jardim/deck, que tem que ficar acima da grama e abaixo do robô (item mais abaixo). Só depois o resto.
- **A fazer amanhã (pedido do Matheus):** sessão de brainstorm para listar as features essenciais do jogo. Pontos já citados: menu principal com continuar, saves, skins para o robozinho, acessórios para ele e trocar o rastro (trail).
- **Pendentes da Fase 1** (detalhes em `.gpc/internal/handoff/fase1.md`): tela cinza ao trocar de fase pelo menu de pausa (não reproduzida), marcas de pneu com largura e caminho de carro de verdade, revisão para cada sujeira ter uma origem que faça sentido, metade escura da garagem.
- **Nomes nas passagens:** nomes longos (ex.: "Cantinho da cera") não cabem na abertura e ficam ilegíveis. Ajustar o tamanho do texto à largura da passagem.
- **Nome no jardim/deck:** o nome sobre a grama é desenhado por cima de tudo (`no_depth_test`) e aparece por cima do robô. Ele tem que ficar acima da grama e abaixo do robô. Ideia: deixar a grama aparada sob a área do nome, como um capacho, e voltar a usar o teste de profundidade.

## Rodada 18/12/2026: modelagem e tapetes (ideias do Matheus)
- **Robô no Blender:** remodelar com mais detalhe e linhas de painel (seams, para parecer feito de peças), materiais pintados ou assados no Blender e usados no material padrão do Godot, rig com squash & stretch cartunesco no estilo Disney, exportado em glTF.
- **Base:** está parecendo um forninho. Fazer mais alta, com cara de dock de robô aspirador, e o piso redondo para mostrar onde parar.
- **Props redondinhos e fofos** (refs Animal Crossing e Pokopia), no lugar dos chibi low-poly de faces duras: cama, criado-mudo, abajur aceso, sofá, rack com TV, caixas de mudança, tapetes (redondo, retangular e passadeira de corredor).
- **Tapete como portão:** o robô bate no tapete e não sobe até comprar o upgrade de suspensão.
- **Ciclo de limpeza de tapete** (proposta): sabão no tapete -> esfregar faz espuma branca -> água tira a espuma -> secador seca. O tapete molhado deixa rastro e atrasa o robô até secar.
- **Texturas:** procurar pacotes CC0 de máscaras preto e branco (noise, voronoi, grunge) para sujeira e materiais. Melhorar os materiais e o visual das sujeiras atuais. Nada é baixado sem OK.
- **Esfregão forte no quadrado (para testar):** o botão de usar (bolinha/R2) aplica a ferramenta selecionada. Segurar o QUADRADO abre dois disquinhos brancos que saem um pouco para fora da frente do robô, como as escovas laterais de um Roomba, e esfregam forte. O robô anda um pouco mais devagar. Servem para:
  - sujeira teimosa;
  - os cantos e a beira das paredes, onde o corpo redondo não alcança;
  - fazer espuma no tapete.
  Com o sabão equipado, a esfregada já solta um pouco de sabão e gasta mais que aplicar direto.
- **Ciclo do tapete (para testar):**
  1. sabão no tapete (molhado de detergente);
  2. esfregar no quadrado faz a espuma branca, que leva a sujeira;
  3. a água tira a espuma e deixa o tapete encharcado;
  4. o SECADOR (ferramenta nova, a 6ª da roda) seca.
  Tapete molhado: o robô deixa rastro e anda mais devagar. O secador também seca chão molhado rápido e sopra folhas. Primeiro um protótipo de tapete na casa de teste para sentir como fica.

## Rodada 18/12/2026 (tarde): quadrado = segunda ação de cada ferramenta

- Cada ferramenta tem 2 ações: bolinha/R2 = ação principal; quadrado = segunda ação. O menu radial mostra as duas de cada ferramenta (ícones bolinha + quadrado).
  - **Água + aspirador:** o quadrado aspira forte, num círculo maior em volta do robô, e a poeirinha vai sendo puxada para dentro dele.
  - **Sabão + escova (esfregar):** tira manchas difíceis mais rápido; no tapete/carpete é obrigatório (só sabão não basta).
  - **Cera + politriz/enceradeira:** 2 etapas com 2 barras juntas: encerar (cera leitosa com pinceladas) → polir com o quadrado (só onde tem cera, fica espelhado).
  - **Thinner + raspador:** tira o que gruda e não dissolve (chiclete, adesivo, fita crepe, pôster/papel colado, crosta de tinta seca). Combo: o thinner amolece e o raspador tira. Ainda em aberto.
  - **Cortador + soprador:** soprador radial em volta do robô empurra folhas de outono/papéis para um ralo ou lixeira (mini puzzle). Por enquanto NÃO empurra poeira.
- X = botão de ação/interagir. Sem nada para interagir, dá um pulinho fofo. O pulinho é um upgrade que se libera; com ele, o robô sobe no tapete sozinho ao chegar na borda.
- Balões de fala do robô (balão de rádio tortinho, rabinho em raio, saindo da caixinha de som): ferramenta não instalada, sem pulo, upgrade instalado, tanque vazio.
- Som do cortador: sempre faz o tique-tique quando corta grama de verdade, mesmo restinhos.
- Acessórios do robô (aprovado): slot de antena atrás em cima (antena simples, bola 8, patinho de borracha, estrela; balança de mola) e slot de chapéu em cima (boné, cartola, chapéu de festa, gorro de Natal, patinho sentado). Pode cobrir o ícone de LED.

- **Tapete muito sujo (lavagem em etapas):** alguns tapetes precisam de 2 ou 3 lavagens. Ciclo: sabão + esfregar (a espuma sai marrom, cada vez mais clara) → enxaguar com água → repetir até a espuma sair branca → enxaguar → secar. Depois de 1 lavagem e secar, ainda marca sujo (ex.: 50%). A barra de sujeira do tapete tem marquinhas (2 lavagens = 1 marca no meio; 3 = 2 marcas). O tapete muito sujo é escuro a ponto de esconder o desenho. O robô dá dicas por balão ("Etapa completa!", "Ainda encardido… mais uma esfregada?").
- **Recompensa de cômodo limpo:** o tapete do corredor começa tortinho. Quando o corredor fica 100% limpo, ele se endireita com um "pum" (antecipação, overshoot e settle). É a primeira "arrumação" ligada a cômodo completo. Pode virar um padrão: outros objetos se arrumam quando o cômodo termina.
- **Móveis modulares e variados:** sofá de 1 lugar (poltrona), 2 e 3 lugares e em L; cama de solteiro, de casal e beliche; a cama fica mais alta para o robô passar por baixo. As cores são aleatórias e configuráveis por fase (paleta), para ter fases diferentes. O encosto do sofá usa almofadas quadradinhas, não ovais. A TV fica sem antena.
- **Antena bandeirinha:** uma bandeirinha que balança quando o robô anda (com a mola ou com pano). Tem todas as cores e também bandeiras de países, Brasil incluso.
- **Tela de customização do robô:** abre na base apertando Triângulo / Y (teclado: T). O robô gira no centro da tela e o menu fica do lado: esquerda e direita trocam de categoria (skin, antena, chapéu), cima e baixo escolhem a opção. Reaproveita a tela de seleção do Vivicos Tennis (`character_select.gd`), com o ok do humano.
- **Mais acessórios:** óculos sobre o visor (escuros, redondos, de natação), boné com a aba para a frente, aerofólio atrás, asinhas dos lados, e 3 balões (amarelo, vermelho e azul) presos no topo como chapéu, que vão sendo puxados atrás do robô com física de corda. **Nenhum acessório tem colisão** com o cenário: eles atravessam paredes, só a base cilíndrica colide.
- **Capacidade dos tanques:** o menu radial mostra quanto tem e quanto cabe ("300 / 500 ml"). Começa com 500 ml de água e sabão, 250 g de cera e 250 ml de thinner. Os upgrades de tanque somam +250 de cada vez (estilo Zelda).
- **Skin = cor + acabamento + estampa:** a customização separa a **cor** do corpo, o **acabamento** (fosco, plástico, metal) e a **estampa** (lisa, bolinhas, listras, camuflado, galáxia…). A galáxia usa textura fixa no espaço da tela/mundo: o robô anda e a textura "fica parada", como uma janela para o espaço. O robô não gira sozinho na tela de customização; só gira quando o jogador gira.
- **Estampas especiais ("super materiais"):** além das estampas comuns (lisa, bolinhas, listras, xadrez…), existem versões animadas: listras que andam, galáxia com nébula, fogo, cores que mudam (arco-íris), etc. Pede uma UV do corpo bem aberta para brincar com os materiais.
- **Ajuste fino de acessório:** na customização, com um chapéu ou antena selecionado, o Triângulo entra no modo de edição. As setas movem o acessório em X/Y sobre o topo do robô. Segurando L1, esquerda e direita giram e cima e baixo mudam a escala. A tela mostra os valores (X, Y, giro, escala), com um botão para voltar a 0,0. Cada acessório guarda o seu ajuste.
- **Acabamentos especiais:** vidro, água (deforma o que está atrás nas bordas), holográfico com Fresnel, geleia, espelho, neon… Cada um com nome divertido.

## Em aberto: economia, caixas e oficina (18/12/2026)
Proposta completa: `planos/economia_desbloqueio.md`.
- Limpar dá moedas: moedinhas por quadrado, grudado e lavagem de tapete, e um prêmio grande por cômodo, tapete e fase. Um cômodo paga ~1 caixa comum, e a Fase 1 inteira ~800.
- As moedas compram:
  - **caixas** de visual, sorteadas, com animação de abrir;
  - na **Oficina**, por preço fixo: ferramentas (Thinner), tanques maiores e as versões plus (Água plus, Sabão plus, Cortador plus, Secador turbo).

Para o Matheus escolher:
1. **Nome da moeda:** Brilhos ✨ (sugestão), Parafusos 🔩 ou Vivicoins.
2. **Repetir a fase paga?** 0 (sugestão: cada coisa paga uma vez por save) ou ~20%.
3. **Item repetido na caixa:** sempre item novo (sugestão) ou a repetida vira moedas.
4. **Onde compra:** abas Visual / Caixas / Oficina na tela da base (sugestão, para começar) ou caixinha de correio + bancada ao lado da base.
5. **Ferramentas compradas:** o Thinner é comprado. E o **Cortador**, é comprado ou achado? E a **Cera plus**: só tanques (sugestão) ou encerar mais largo?
6. **Item trancado:** dá para experimentar na prévia da customização (sugestão) ou só ver o cadeado?

Também validar a tabela de raridade de cada item e os preços (caixas 100 / 250 / 600; oficina na seção 4 da proposta).

## Em aberto: puxar com sucção (18/12/2026)
O robô **puxa** coisas para perto com a sucção, o contrário do soprador: tira folhas do canto e reboca objetos empurráveis (almofada, patinho, chinelo) para limpar atrás deles. Enquanto segura, o objeto vem atrás preso numa mola macia, com atraso, para parecer rebocado e não colado. Ao soltar a sucção, o objeto fica exatamente onde está naquele momento: sem arremesso e sem voltar. Nas folhas é a mesma força do soprador com o sinal trocado, num cone curto.

**Decidido:** Quadrado com a Água selecionada (a sucção forte que já existe também puxa folhas e objetos).

Para o Matheus escolher:
1. **Já vem com o robô** ou é uma ferramenta/upgrade comprado na Oficina?

## Ideias grandes (18/12/2026, ainda não decididas)
1. **Base como hub:** customização da skin, **loja** (upgrades de ferramenta, melhorias do robô, caixas "gacha"), **seleção de fase** e talvez **seleção de modo**. A loja é para onde o dinheiro vai.
2. **Modo "Serviços":**
   - Aceitar trabalhos de faxina em casas P / M / G, talvez procedurais. Casa grande paga um bônus maior, mas várias pequenas podem ser mais divertidas.
   - Os pedidos crescem com as ferramentas que você já tem: mais ferramentas, mais tarefas e mais pagamento.
   - **Extras opcionais** pagam bônus (ex.: "só o chão, mas encerar a madeira é bônus"). Alguns clientes exigem cera.
   - Sua estação fica em algum lugar da casa, com "Entregar casa / Finalizar serviço", que avalia o trabalho:
     - casa toda = bônus;
     - parcial = porcentagem;
     - nota do cliente de 1 a 5 estrelas;
     - serviço extra não pedido = bônus.
   - **Decidido (18/12):** o refil básico de sabão e cera é **de graça** na estação. Os **produtos premium** (ex.: cera premium que paga bônus) são comprados, e o refil deles é pago.
3. **Outros lugares além de casas:** escola, fábrica, oficina, garagem, hospital.
   - Uma casa "cena do crime" de brincadeira: manchas de sangue, contorno de giz, cones, plaquinhas amarelas de evidência, faca e arma no chão.
   - **Decidido (18/12):** tom noir e aconchegante, cartunesco, nunca gore (manchas vermelhas estilizadas).
4. **Escalada estranha / paranormal** (começa aconchegante e vai ficando esquisito):
   - **Casa com porta trancada no fim do corredor.** Ao limpar tudo, ela destranca e abre rangendo, e surge o objetivo no centro do topo: "Limpe o último quarto". Ao limpar, a luz apaga, começam barulhos estranhos e você volta à estação só com uma lanterna.
   - **Hospital:** o gerador cai e entram as luzes vermelhas de emergência pulsando. É preciso achar o gerador e religar.
5. **HUD:** repensar o painel de tarefas da esquerda para mostrar **todas** as tarefas da fase (ver como outros jogos de limpeza listam). O objetivo fica no **canto superior direito**. O rádio vai para o **canto inferior direito**; o contador de Vivico Tokens fica no canto superior direito, acima do objetivo. **[DECIDIDO 18/12/2026]** (prints em `planos/prints/telas/hud_cantos_*.png`).

## Em aberto: Quadrado do Secador (18/12/2026)
Toda ferramenta agora tem uma versão **plus** (Água, Sabão, Cera, Cortador, Thinner, Secador). O Secador é a única sem segunda ação no Quadrado. Opções:
1. **Vapor** (sugestão): amolece chiclete e adesivo, que saem numa passada só.
2. **Rajada quente:** seca um círculo grande de uma vez, com tempo de recarga.
3. **Jato frio:** empurra poças e poeira.

## [PROVISÓRIO] Economia: padrões usados para construir à noite (18/12/2026)
Construído com as sugestões da proposta, para o Matheus confirmar ou trocar:
- Moeda: **Vivico Tokens** (por enquanto; ícone = moeda com os olhinhos do visor do robô).
- Limpar de novo / repetir fase: **paga 0**.
- Caixa: **sempre item novo**.
- **Thinner é comprado** na Oficina.
- Hub: uma **base pequena onde se anda** (garagem/estação de recarga), em vez de menu:
  - **terminal** = contratos e seleção de fase;
  - **bancada** = loja/Oficina;
  - **espelho/armário** = skins;
  - **máquina de gacha** = caixas.
- Para onde vai o dinheiro, além das caixas e da Oficina:
  - decorar o hub;
  - níveis da lanterna e da bateria;
  - cores do LED;
  - produtos premium;
  - tanques maiores.

## Loop do jogo (Matheus, 18/12/2026)
1. **Menu principal:** Começar / Continuar, depois a escolha do **slot de save**.
2. **Hub, primeiro como menu:**
   - **Loja** (gastar Vivico Tokens, upgrades);
   - **Contratos** (seleção de fase).
   - Os dois também abrem na estação da base dentro da fase, e dá para comprar um produto que falta no meio da fase.
3. **Fim de contrato:** "Finalizar contrato" na estação abre uma tela de resultado:
   - o que você fez, linha a linha;
   - pagamento;
   - bônus e ônus;
   - nota de 1 a 5 estrelas.
   - Depois volta para os contratos, com os novos liberados em destaque.
4. **Cartão do contrato:**
   - quem contrata (família ou pessoa) e um parágrafo na voz dela, como um e-mail ("Vi seu anúncio no jornal…");
   - as ferramentas pedidas;
   - aceita mesmo faltando ferramenta: algumas tarefas são opcionais (ex.: encerar e polir dá bônus). Sem ela não chega a 100%, e o cartão diz qual falta.
5. **Ferramenta trancada:** aparece no menu radial com cadeado até ser comprada.
6. **Tipos de contrato** (módulo de dados da sessão do Blender):
   - normal;
   - mudança (casa vazia);
   - casa abandonada (teias e poeira pesada);
   - tapete persa;
   - cliente que volta;
   - contra o relógio ("o dono chega em N min").

## Dicas do robô (ideia do humano, 18/12) — PRÓXIMA na fila
O robô "pensa alto" quando você tenta algo que não funciona. Ex.: encerar madeira suja → "Acho que eu deveria limpar todo o chão antes de encerar."
- Balão de pensamento acima do robô (pop com overshoot) + visor com cara de "pensando".
- Encerar chão que não leva cera (azulejo da cozinha etc.) → "Esse chão não parece precisar de cera."
- Gatilhos: encerar chão sujo, óleo sem desengordurante, tanque vazio segurando Água, cortar grama sem cortador, empurrar portão bloqueado, escanear sujeira sem a ferramenta.
- Sem encher o saco: cada dica tem cooldown (1x por cômodo ou depois de N tentativas).
- Depois o mesmo sistema serve para o tutorial.
- Sistema novo: passa pela arquitetura antes; entra quando a fila atual de UI/paredes/pagamento terminar.

## Cliente alérgico — DECIDIDO (18/12)
**Atualizado (18/12, noite):** substituído: o Sabão Plus é o antialérgico (ver "Melhorias de ferramenta").
**Decisão:** o sabão comum é de graça e vem com o robô; o **sabão antialérgico (premium)** é comprado na loja. O cliente alérgico só aceita o premium ("Só aceita o sabão antialérgico (premium). O sabão comum dá alergia.").
Precisa de uma ESCOLHA de equipamento: qual sabão vai no robô. Dá para trocar no menu da base, antes de começar o contrato (passo de "equipar") e no meio do serviço, na base. Bem claro na interface: regra no cartão do contrato, no equipar e no HUD.
Histórico da discussão:
Na partida nada avisa "sem sabão". Mínimo agora: um cartãozinho de regras embaixo do objetivo ("🚫 Sabão: cliente alérgico").
Opções do humano para depois:
- A) Só as regras na partida (cartão de regras do contrato).
- B) Tipos de sabão: o cliente pede "sabão neutro" ou "sabão com cheirinho"; o de cheirinho faz florzinhas brotarem depois de lavar.
"A gente só tem que ver como é que faz isso."

## Mais tags de contrato — DECIDIDO (18/12)
**Decisão:** ficam as tags curtas de uma palavra do cliente (Novo, Voltou, Exigente, Alérgico, Sem luz, Frágil, Perdeu coisas), com a explicação no balão. As tags de serviço abaixo ficam como ideia no backlog.
Além dos traços do cliente, tags de serviço/casa: Urgente, Pós-festa, Pós-obra, Mudança, Pets, Área externa, Piso delicado, Noturno. Ideia: categorias (Cliente / Serviço) com chips curtos e dica no balão. Nada decidido.
Também em aberto: um tipo de serviço só "Aspirar" (casa sem manchas). Hoje toda tarefa é "Limpar <cômodo>".

## Contratos novos (dados prontos no ContractCatalog, 18/12)
### A) Colecionador de tapetes (`colecao_tapetes`)
Pedido extra: formatos ORGÂNICOS (passadeira serpenteando como spline, 2-4 curvas; passadeira em zigue-zague; outros formatos malucos). A sala do colecionador arruma os tapetes em MOSAICO com espaços iguais e bonitos (house-gen).Uma tarefa por tapete ("Lavar o tapete persa redondo"). Tipos persa/indiano/inglês/patinho/banheiro/felpudo/pano/kilim; formatos retangular/quadrado/redondo/oval/S/nuvem/estrela; pelo fino/alto/fofo.
Visitas de volta sorteiam: "mais" (5-8), "nova coleção" (10-14 pequenininhos), "gigante" (um de 4,5 m + 1-2 pequenos).
Falta: tapetes com formatos/estampas/pelo novos (tapete), layout numa sala grande (house-gen).
### B) Cena do crime (`cena_crime`) — tom noir, aconchegante, nunca sangue
Sujeira: pegadas de bota, pó de digital, contorno de giz, fita policial.
Minigame: 4 objetos suspeitos na cena (faca, taco, frigideira, castiçal, guarda-chuva, vaso), cada um com uma pista (a da arma certa é a mais forte). Limpar o cômodo guarda os objetos no lugar → quem limpa sem olhar perde as provas. Na entrega: "Qual foi a arma do crime?" (4 opções). Acertou = bônus; errou = pequeno ônus.
Falta: arquitetura ("objetos voltam pro lugar ao limpar"), house-gen (cena + objetos), UI (pergunta na entrega), sujeiras novas.
## Progressão e "novo" (decidido 18/12)
- Loja: tudo à venda desde o começo, preços calibrados; dá para comprar qualquer ferramenta a qualquer hora. A progressão vem do preço (o que queremos ensinar depois custa mais).
- Contratos liberados aos poucos: começa com UM; ao terminar, aparecem mais 3, e assim por diante. Contratos podem pedir ferramentas que você ainda não tem (o cartão avisa).
- "Novo" como e-mail não lido: o contrato fica com a tag "Novo" até você abrir; depois deixa de ser novo. O hub mostra quantos não lidos ("2 novos"). A loja ganha selo quando tem novidade.

## Lore: linhas de história (decidido 18/12)
- O Vivico É um robô aspirador (nunca foi gente).
- Caso do ladrão: quem te contrata é um "detetive" que no fim é uma CRIANÇA (ou a zeladora); o ladrão era um gato. Sem minigame de culpado aqui.
- Polícia é polícia de verdade (Divisão Lupa, linha opcional). Minigame: o scanner na pista mostra um fato (sapato 44, salto alto, marca de pneu); o e-mail conta quem esteve lá no dia anterior; você cruza de cabeça (sem caderno). Na entrega: quem foi, qual a arma (lista com armas que nem estavam na cena ou já guardadas) e em qual cômodo.
- Cantinas: os dois restaurantes rivais te contratam (sabotagens com tempo, achar e "roubar" um vinho pelo scanner); parece máfia; no fim eram irmãos, fazem as pazes e abrem um restaurante juntos.
- Máfia de verdade SAIU. A "máfia" é só a briga das cantinas: arco longo (6-8 visitas), é a linha de time attack, parece máfia e sangue o tempo todo; no fim era pizzaria x cantina de massa, molho, irmãos que fazem as pazes. Cenários: casas, armazém, adega, clube; restaurantes só perto da revelação.
- Polícia (Lupa): sequência de crimes sem "escolher lado"; missões de noite, casa bem iluminada, luz de sirene vermelha/azul piscando pelas janelas (só o reflexo).
- Achados e perdidos espalhados por vários clientes; Seu Benjamim é o esquecido.
- Versões salvas: planos/lore_v1_sem_crime.md, planos/lore_v2_crime.md.

## Melhorias: dois tipos por ferramenta (decidido 18/12)
Cada ferramenta tem o Plus (qualidade, compra única) e um segundo eixo (capacidade ou alcance).
- Água: capacidade + raio do aspirador (começa colado, ~5-10%, sobe até ~15%).
- Sabão: Plus gasta menos (antialérgico) + capacidade. A esfregada não melhora.
- Cera: um Plus só (gasta menos) + capacidade. Politriz: disco maior.
- Cortador: Plus corta sem falhas + lâmina com alcance maior; assopra mais longe.
- Secador: Plus seca mais rápido + alcance; parado esquenta em volta com fade, andando deixa um gradiente quente.
- Thinner: capacidade + Plus tira tinta seca numa passada e já inclui a espátula melhor (raspa bem menos).
- Lanterna: melhor + bateria maior.
- Suspense: Seu Benjamim libera ao comprar a lanterna; Dona Amélia depois de 10 contratos.
- Vivico sem origem; lema "faxina com capricho, sem fazer perguntas". Seu Orlando em ordem fixa, lore leve, com a passadeira gigante.

## Lanterna com bateria e melhorias (decidido 18/12)
A lanterna tem bateria: gasta enquanto está ligada e recarrega na base. Ícone de bateria no canto inferior esquerdo do HUD, que aparece quando liga e vai diminuindo. Começa ruinzinha (fraca, ilumina pouco, pisca um pouco). Melhorias na loja: lanterna melhor (mais forte, sem piscar) e bateria maior (dura mais).

## Agentes novos (18/12)
- 🧭 UX (`.claude/agents/ux.md`): tutorial, ensinar a jogar, progressão aos poucos, revisão de clareza/coerência de painéis, textos, menus e mecânicas. Entrega em `planos/ux.md`.
- 📖 Lore (`.claude/agents/lore.md`): mundo, clientes, histórias dos contratos, arcos que evoluem a cada visita (o pedido segue a história). Tom: aconchegante e engraçado, com suspense (polícia, terror, casa escura com lanterna). Entrega em `planos/lore.md`.

## Dinheiro só na entrega (decidido 18/12)
Durante um contrato a carteira NÃO mexe enquanto você limpa. O "+N" de cada pedaço limpo pode aparecer como prévia, mas vai para uma conta pendente; a carteira só muda em "Finalizar contrato", pelo extrato.

## Melhorias de ferramenta (design do humano, 18/12) — APROVADO
Simplificação: NÃO existe sabão antialérgico separado. O SABÃO PLUS já é antialérgico. Cliente alérgico EXIGE Sabão Plus ("Precisa do Sabão Plus"; na loja o item diz "antialérgico"; mesmo texto no cartão de regras). O robô usa sempre o melhor sabão que tem.
- Nada de consumível: melhorias PERMANENTES. Cada ferramenta tem versão normal e PLUS (compra uma vez) + aumentos de tanque nas que têm tanque.
- Sabão Plus: mais econômico e manchas simples (óleo, sabão que pedia 2ª passada) saem em UMA passada.
- Cera Plus: mais econômica.
- Cortador Plus: corte mais limpo (sem tufos sobrando) e ~10% mais alcance; o mesmo para a politriz.
- Antialérgico: desbloqueio único, automático na casa do alérgico, soma com o Plus. Não precisa voltar à loja.

### C) Antes da polícia chegar (`antes_da_policia`, cliente "anônimo") — o lado criminoso
Cliente suspeito paga para limpar a cena ANTES da polícia. Com tempo (180-300 s × tamanho), paga ×1,6.
A casa toda está bagunçada, mas só a PROVA conta (tarefas por tipo, "evidence": true): manchas vermelhas (cartunescas, nunca gore; desengordurante), cartuchos no chão (aspirar, tipo os pelos do pet), digitais nos móveis, pegadas de bota. O jogador decide o que importa e pula o resto. E-mail noir, sem simpatia.
Provas (atualizado): mancha vermelha, cartuchos, pegadas de bota, marcas de mão no chão ("Limpar as marcas de mão"; digitais de verdade não apareceriam na câmera), vidro quebrado (aspirar). Marca de pneu: talvez, ainda não entrou.
Falta: house-gen (provas no meio da bagunça), sujeiras novas (mancha_vermelha, cartuchos, marcas de mão, vidro), pagamento só por prova, UI com contagem regressiva da polícia.

### D) Achados e perdidos (modificador "achados", 15%) — aprovado
O P.S. do e-mail descreve 1-2 itens perdidos (anel, chave, brinco, botão; ex. "anel de joia verde em forma de coração"); na casa há 2-4 iscas parecidas por item, diferentes em um detalhe.
O robô aspira o item e ele gruda com brilho; uma área de entrega ao LADO da base solta o que ele carrega; aspirar de volta tira de lá.
Na entrega, revelação com suspense: cada item ✓ certo / ✗ não pedido. Completo = bônus, parcial = bônus menor, item não pedido = penalidade.
Falta: área de entrega (blender-robo-2, dono do DockPad), carregar/soltar (mower-tool, sucção), revelação (UI), itens e iscas na casa (house-gen).

### E) Colecionador de vasos (`colecao_vasos`, "Sala dos vasos")
Mesas variadas (alta/baixa, 3 ou 4 pés, tampo grande/pequeno, estável/instável) com vasos: baixinho (escorrega pra borda e cai por física), alto (balança muito), bojudo (pesado, balança pouco), fino (alto e o mais frágil).
Bater na mesa faz os vasos balançarem (força × instabilidade). Animação roteirizada com suspense: "tum tum tum", inclina devagar, cai e quebra ou volta. Vaso quebrado deixa cacos (aspirar, contam como sujeira) e desconta o valor dele.
DÍVIDA: quebrar muito pode deixar o contrato NEGATIVO; aí você fica devendo ao cliente e 10-20% de cada pagamento seguinte vai para a dívida até quitar ("Dívida com Dona Porcelana: −120 🪙", na carteira e no extrato). Exceção à regra "total nunca abaixo de 0": só os vasos quebrados geram dívida.
Falta: Economy com dívida (mower-tool), mecânica das mesas/vasos, layout (house-gen), modelos de mesas e vasos (blender-robo).
Plano dos vasos: modelados no BLENDER como família paramétrica (silhuetas + estampas) e PRÉ-FRATURADOS no Blender (Cell Fracture, 6-10 pedaços) num segundo glb. Ao quebrar: troca o vaso inteiro pelos cacos (corpos rígidos com um empurrãozinho) + poeira + som de quebra; os cacos assentam e viram sujeira de aspirar. O balanço/queda continua roteirizado.

### F) Celeiro ("limpar o celeiro") — só ideia, fora da fila
Celeiro com baias e coxos, muito feno no chão. Verbo novo: EMPURRAR o feno para um monte no canto (onda de empurrão, como os tufos do pet mas em volume), em vez de aspirar. Mais lama e ração/milho derramados.
Ideias descartadas pelo humano: aquário, plantas, tênis, pets. Ainda abertas: artista, confeiteira, vinil, dominó, Lego, gatil.

### G) Artista (`atelie`, Caio Pincel / Lua Aquarela / Beto Guache) — o humano adorou
A carreira cresce a cada visita de volta (precisa de past_client.visits): quarto na casa dos pais (tinta pingada no CARPETE) → kitnet → casinha → ateliê → grande ateliê (famoso, muitas telas). Um e-mail por fase.
Sujeira: tinta molhada (Água; gruda nas rodas e espalha, então o jogador planeja a volta) e tinta seca (Thinner).
Perigo: baldes de tinta. Esbarrou, o balde pula, gira, cai e faz uma poça nova (animação, não física).
A tinta nas rodas JÁ EXISTE (Robot._paint_trail / FloorPatch.fresh_paint): reaproveitar, sem sistema novo. Falta: baldes, tinta no carpete (tapete), as fases da carreira (house-gen).

### H) Labirinto de dominó (`labirinto_domino`, Seu Dominguinhos)
Um dominó de campeonato serpenteia pela casa como um LABIRINTO (corredor 0,5-0,75 m, 3-6 curvas, 1-3 correntes). O robô passa pelos corredores até a cozinha suja e volta; o modo precisão ajuda.
Encostou numa peça: a corrente cai (cascata com "clac clac"), o cliente fica furioso, ônus grande. Tarefas: "Limpar a cozinha" + "Não derrubar o dominó".
Falta: labirinto da base até o alvo (house-gen), peças em MultiMesh com cascata, detectar o esbarrão do robô.

### Regra aprovada: THINNER ESTRAGA CARPETE E TAPETE
Thinner em carpete ou tapete deixa uma mancha desbotada permanente (não sai). Penalidade proporcional à área estragada, na linha do cômodo no extrato. Combina com o colecionador de tapetes e o carpete do artista (lá tinta é serviço de sabão). Dica do robô opcional: "Hmm, thinner não combina com carpete".

Ordem sugerida: depois das paredes, do resultado e das dicas do robô.
