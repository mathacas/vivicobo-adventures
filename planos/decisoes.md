# Vivicobô Adventures — decisões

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
