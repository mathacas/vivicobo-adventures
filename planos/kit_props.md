# Kit de props 3D e arquitetura curva (plano, 18/12)

Para o humano decidir. Nada foi implementado. Escrito pela sessão do gerador de casas (HouseGen).

## Resumo

- **Kit de props:** cerca de 30 peças, cada uma com 2 a 4 formatos (quadrado, arredondado, afunilado, retrô). Cada peça usa **um material com "slots" de cor**, que o estilo da casa pinta (como já acontece com sofá, cama e rack). Sem textura própria; só cor, para casar com o visual Tiny Treats.
- **O que já existe** (✅ na tabela): sofás (1, 2 e 3 lugares, L), camas (solteiro, casal, beliche, com e sem edredom), criado-mudo, abajur, racks (5), TVs (4), frigobar (2), fogão 2 bocas, caixas.
  - Do pacote Tiny Treats vêm a cozinha toda (bancadas, pia, fogão, geladeira, mesas, cadeira, armário de parede, coifa) e o banheiro (privada, banheira, chuveiro, armário, espelho, prateleiras).
  - As peças Tiny Treats **não recolorem** (textura de paleta única). São as primeiras candidatas a ganhar versão nossa.
- **Prioridade 1** (o que mais repete e mais muda a cara da casa): mesa de jantar, cadeira, guarda-roupa, estante, armário de cozinha recolorível, privada, pia de banheiro, planta, porta, batente, rodapé.
- **Conjuntos da lore** (seção 3): italiano, adega, galpão, salão de festas, terror. Saem de 4 bases reaproveitadas (caixa, cilindro, mesa, pano). O **restaurante** é uma receita nova do HouseGen, como a oficina; o **casarão em labirinto** é um terceiro tipo de planta (seção 4).
- **Arquitetura curva:** **viável, mas cara.**
  - O barato e de efeito: **cantos arredondados** e **arcos nas portas**. São só peças visuais; a planta continua de retângulos.
  - O médio: **janela bay** (um nicho na parede externa).
  - O caro: **parede curva de verdade** e **cômodo redondo**. Mexem no sistema de paredes da fase1, no piso que limpa e no gerador. Precisam passar antes pela **arquitetura**.

---

## 1. Kit de props comuns

**Regras do kit:**

- Escala da casa: as peças entram a 0,8 do tamanho real. O robô tem 0,34 m.
- Toda peça grande tem um vão de pelo menos 0,36 m embaixo **ou** fica encostada sem vão (regra "sem vãos mortos").
  - Camas e sofás já são elevados, com o robô passando por baixo.
  - Armários e estantes vão até o chão.
- **Formatos (variantes):** a mesma peça em formatos diferentes, que o estilo escolhe. Exemplo: moderna = quadrado; hippie e praia = arredondado; clássica e barroca = afunilado (pés torneados); gótica = pontudo.
- **Slots de cor:** nomes de material que o jogo troca pela paleta da casa. Já existem estes papéis (`Furniture.ROLES`):

  | Papel | Para quê |
  |---|---|
  | estofado | tecido do sofá, da poltrona |
  | almofada | almofadas |
  | madeira | corpo do móvel |
  | pes | pés, detalhes escuros |
  | coberta, coberta_clara | cobertas da cama |
  | travesseiro | travesseiros |
  | colchao | colchão |
  | puxador | puxadores |
  | eletro, eletro_tampo | eletrodomésticos (ainda sem cor na paleta: a fase pinta) |

  Papéis novos propostos: **louça** (privada, pia, banheira), **metal** (torneira, pés de metal), **vaso** (planta), **folha**, **vidro** (opaco, tom fixo), **porta**.

**Legenda:** ✅ existe nosso (recolorível) · 🟨 existe Tiny Treats (não recolore) · ⬜ falta.
**Polígonos:** orçamento em triângulos por variante. A casa inteira deve ficar abaixo de ~150 mil triângulos.

### Sala

| Peça | Estado | Prior. | Variantes | Tris | Slots |
|---|---|---|---|---|---|
| Sofá 1/2/3 lugares, L | ✅ | — | + braço reto / rolado / sem braço (3) | 1,5–3k | estofado, almofada, pes |
| Poltrona | ✅ (sofa_1) | 2 | + concha (moderna), bergère (clássica) | 1,5k | estofado, almofada, pes |
| Mesa de centro | ⬜ (caixa cinza hoje) | 1 | retangular, redonda, oval, baú | 400 | madeira, pes |
| Mesa lateral | ⬜ (caixa) | 2 | redonda de pé único, quadrada | 300 | madeira, pes |
| Rack de TV | ✅ (5) | — | — | 1k | madeira, pes, puxador |
| TV | ✅ (4) | — | — | 500 | (fixa) |
| Estante | ⬜ (caixa) | 1 | reta, escada (afunilada), arco no topo | 800 | madeira, pes |
| Luminária de chão | ⬜ | 2 | haste reta, arco, tripé | 400 | metal, cúpula (almofada) |
| Planta grande | 🟨 (plant, pequena) | 1 | costela-de-adão, palmeira, cacto; vaso cilíndrico, cônico, cesto | 600 | vaso, folha |
| Quadro, espelho de parede | ⬜ | 3 | retangular, redondo, oval | 100 | madeira (moldura), cor fixa |

### Quarto

| Peça | Estado | Prior. | Variantes | Tris | Slots |
|---|---|---|---|---|---|
| Cama solteiro, casal, beliche | ✅ | — | + cabeceira reta / arredondada / capitonê (3) | 2k | madeira, coberta, travesseiro, colchao |
| Berço | ⬜ (caixa) | 1 | grade reta, grade redonda | 1k | madeira, coberta |
| Criado-mudo | ✅ (criado) | 2 | + redondo, com pés palito | 300 | madeira, pes, puxador |
| Abajur | ✅ | — | + cúpula cônica, globo | 300 | cúpula, pes |
| Guarda-roupa | ⬜ (caixa) | 1 | 2 portas, 3 portas, correr; topo reto ou arqueado | 600 | madeira, pes, puxador |
| Cômoda | ⬜ | 2 | 3 gavetas, 6 gavetas; quinas retas ou arredondadas | 500 | madeira, pes, puxador |
| Escrivaninha + cadeira | ⬜ | 2 | reta, em L; cadeira de rodinha ou de madeira | 800 | madeira, estofado, metal |
| Baú de brinquedos | ⬜ (caixa) | 3 | baú de tampa curva, caixote | 300 | madeira |

### Cozinha

| Peça | Estado | Prior. | Variantes | Tris | Slots |
|---|---|---|---|---|---|
| Bancada (reta, canto, pia) | 🟨 | 1 | porta lisa, almofadada (clássica), ripada | 400 | madeira (frente), tampo, puxador |
| Armário de parede | 🟨 | 2 | liso, com vidro | 300 | madeira, puxador |
| Geladeira | 🟨 | 1 | retrô arredondada, reta inox, duplex | 600 | eletro, eletro_tampo, metal |
| Frigobar | ✅ (2; Blender refazendo em 3) | — | retrô, quadrado, bancada | 400 | eletro, eletro_tampo |
| Fogão 4 bocas | 🟨 | 1 | piso, cooktop na bancada | 600 | eletro, metal |
| Fogão 2 bocas com forno | ✅ (refazendo) | — | — | 400 | eletro, metal |
| Mesa de jantar | 🟨 (3 TT) | 1 | retangular, redonda, oval; pés retos, torneados ou palito | 500 | madeira, pes |
| Cadeira | 🟨 | 1 | reta, espaldar redondo, banqueta | 400 | madeira, estofado (assento) |
| Banqueta de ilha | ⬜ (caixa) | 2 | alta reta, alta redonda | 300 | madeira, metal |
| Coifa | 🟨 | 3 | — | 200 | metal |

### Banheiro

| Peça | Estado | Prior. | Variantes | Tris | Slots |
|---|---|---|---|---|---|
| Privada | 🟨 | 1 | redonda, quadrada (moderna) | 600 | louça, tampa (cor) |
| Pia com gabinete | 🟨 (armário TT) | 1 | gabinete reto, coluna (clássica), cuba sobre bancada | 500 | louça, madeira, metal |
| Banheira | 🟨 | 2 | retangular, vitoriana com pés, canto | 800 | louça, pes |
| Box de chuveiro | 🟨 | 2 | quadrado, canto redondo | 400 | vidro, metal |
| Espelho | 🟨 | 3 | retangular, redondo, arco | 100 | moldura |
| Tapete de banheiro | ✅ (Rug) | — | — | — | — |

### Arquitetura (peças da casa)

| Peça | Estado | Prior. | Variantes | Tris | Slots |
|---|---|---|---|---|---|
| Porta interna + batente | 🟨 (door_modular); a porta de entrada é feita em código | 1 | lisa, almofadada, com vidro; batente reto ou arco | 300 | porta, batente (trim), puxador |
| Porta de enrolar (oficina) | ⬜ (marcador Prop_RollDoor) | 2 | — | 300 | metal |
| Janela | ✅ em código (5 formatos, 3 divisões, 5 molduras) | — | — | — | moldura |
| Rodapé | ✅ em código (WallLayout) | — | + perfil reto / boleado (só no código) | — | trim |
| Escada | ⬜ | — | **não agora**: as casas são térreas e o robô não sobe degrau | — | — |

### Oficina de tapetes (pedido do coordenador)

Marcadores já colocados na fase (`Prop_*`): porta de enrolar, mangueira enrolada na parede, suporte de rodos e trilho de pendurar tapete. Prioridade 2, um formato de cada, até 500 tris, slots metal + cor fixa.

### Ordem sugerida para o Blender

1. Mesa de centro, estante, guarda-roupa, berço. Hoje são caixas cinzas: é o que mais aparece errado nos prints.
2. Privada, pia, geladeira, fogão e bancada **recoloríveis**, para cada estilo ter cozinha e banheiro com a sua cor.
3. Mesa de jantar + cadeira em 3 formatos.
4. Planta grande em 3 + 3 vasos.
5. Porta interna com batente.
6. O resto (prioridades 2 e 3).

---

## 2. Arquitetura curva

**Pergunta:** dá para ter paredes arredondadas, cantos curvos, janela bay, cômodo redondo e arcos?

**Resposta curta:** dá em degraus. O que é só **enfeite visual** sobre a planta retangular é barato. O que muda a **forma da planta** é caro: tudo hoje supõe retângulos e paredes em X ou Z.

### O que hoje supõe retângulo

- **HouseGen:** cômodos são `Rect2` em faixas; mobília e vãos são retângulos alinhados.
- **WallLayout:** linhas só horizontais ou verticais, juntas em T e em L, rodapé pela união de retângulos.
- **WallOcclusion:** cada segmento tem um lado (n/s/l/o) e uma normal fixa. As paredes de fora baixam pelo lado virado para a câmera; o "raio" decide quem está na frente do robô.
- **FloorPatch:** o piso que se limpa é um retângulo com uma máscara de pixels.
- **Robô e física:** paredes viram caixas de colisão.

### Degraus, do mais barato ao mais caro

| # | O quê | Como | Custo | Risco |
|---|---|---|---|---|
| A | **Arco nas portas** | O batente vira um arco (peça visual sobre a abertura). A parede acima da porta é cortada em arco no mesh. | Baixo (1–2 dias) | Baixo. A colisão continua retangular. |
| B | **Canto arredondado** (dentro de um cômodo) | Uma peça de canto curva (um quarto de cilindro, raio 0,3–0,6 m) cobre a junta em L. A colisão vira um polígono convexo. A mobília respeita um quadrado de exclusão no canto. | Médio (3–4 dias) | Médio: é preciso combinar com a regra de juntas e com o corte de altura da fase1. |
| C | **Janela bay** | Um nicho na parede externa: 3 segmentos retos em ângulo (45°) saindo da fachada, com janela, e o piso do nicho como um patch extra. | Médio (4–5 dias) | Médio. Segmentos em 45° são novos para WallLayout e WallOcclusion (normal diagonal). |
| D | **Parede curva / cômodo redondo** | A parede é um arco feito de N segmentos curtos (polígono de 8 a 16 lados) e o piso tem uma máscara de formato. | Alto (2–3 semanas) | Alto: mexe em tudo da lista acima. |

### Proposta técnica (para quando for aprovado)

- **Arcos de parede como polígonos:** um arco vira 8–16 segmentos retos curtos (cada um com 15–25 cm de corda). WallOcclusion já trabalha segmento a segmento; o que falta é aceitar **normal em qualquer ângulo**, não só n/s/l/o. A regra "lado virado para a câmera baixa" vira `dot(normal, câmera) > 0`, com a mesma histerese.
- **Peças de canto:** mesh de um quarto de cilindro com o shader `wall_cut` (o corte de altura funciona igual, é por altura no mundo). Colisão em polígono convexo. O rodapé segue o arco (WallLayout gera os pedaços).
- **Piso que segue a curva:** o FloorPatch continua retângulo, mas ganha uma **máscara de formato** (pixels fora do cômodo = "não é piso"). O shader de limpeza já tem máscara por pixel; a contagem de % limpo ignora os pixels fora. O `Rug` já faz isso para tapetes redondos, estrela e nuvem, então dá para reaproveitar a ideia.
- **HouseGen:** o cômodo ganha um "formato" além do retângulo: cantos arredondados (raio por canto), bay (lado, largura) ou redondo. A mobília usa o retângulo **inscrito**, e o canto curvo vira área proibida.

### O que precisa passar antes pela arquitetura

- **Segmentos de parede em ângulo** (C e D): muda o contrato entre WallLayout, WallOcclusion e house.gd. É da **fase1**, e a arquitetura decide antes.
- **Máscara de formato no FloorPatch** (D): muda o sistema de limpeza e a contagem de % do cômodo.
- **Formato de cômodo no HouseGen** (B, C, D): novo campo nos dados da casa que vão para o nível.
- O **A** pode entrar direto: só batente visual e um corte no mesh acima da porta.

### Recomendação

Fazer **A** (arcos) e **B** (cantos arredondados) primeiro: dão a sensação de "cada casa é diferente" com pouco risco. **C** (bay) entra depois, como janela especial do estilo praia ou clássica. **D** (cômodo redondo) fica para depois do kit de props, como uma "casa especial" (um farol, um ateliê redondo).

---

## 3. Conjuntos da lore (pedido de 18/12)

Mesmas regras do kit: recolorível por slots, formatos variados, rápido de modelar. A maioria das peças sai de **3 ou 4 bases** reaproveitadas:

| Base | Peças que saem dela |
|---|---|
| Caixa de madeira | caixote, caixa de pizza, baú, caixa de fusíveis |
| Cilindro | barril, lata, garrafa, vela, saco (cilindro amassado) |
| Mesa | cantina, banquete, mesa do bolo |
| Pano | toalha xadrez, lençol cobrindo móvel, saco de farinha |

### Italiano (cantina)

| Peça | Prior. | Variantes | Tris | Slots |
|---|---|---|---|---|
| Mesa de cantina | 1 | quadrada 2 lugares, retangular 4 lugares, redonda | 400 | madeira, pes |
| Toalha xadrez (cobre a mesa) | 1 | quadrada, retangular, redonda (caimento curto) | 300 | tecido + xadrez **via shader** (2 cores: tecido e tecido_2) |
| Cadeira de cantina | 1 | palhinha, espaldar curvo, banco | 400 | madeira, assento |
| Vela na garrafa (com cera escorrida) | 2 | garrafa reta, garrafa de palha (fiasco) | 300 | vidro, cera; uma luz pequena |
| Panela, caçarola, frigideira | 1 | 3 tamanhos cada; com ou sem tampa | 200–300 | metal, cabo |
| Varal de massa | 2 | de chão, de bancada | 300 | madeira, massa (cor fixa) |
| Forno de pizza | 1 | abóbada de tijolo (meia esfera), quadrado de inox | 1k | tijolo (cor), metal, boca escura |
| Saco de farinha | 2 | em pé, deitado, pilha de 3 | 300 | pano, estampa (cor) |
| Lata de tomate | 3 | alta, baixa; pilha | 100 | metal, rótulo (cor) |
| Caixa de pizza | 2 | 1, pilha de 3, pilha torta de 6 | 50–200 | papelão, estampa (cor) |

### Adega

| Peça | Prior. | Variantes | Tris | Slots |
|---|---|---|---|---|
| Barril | 1 | P, M, G; em pé ou deitado; **empilháveis** (os deitados num berço de madeira; encaixe em pirâmide de 3 ou 6) | 400 | madeira, aro (metal) |
| Berço de barril | 2 | 1 barril, 3 barris lado a lado | 200 | madeira |
| Prateleira de vinhos | 1 | colmeia (losangos), reta, em X de canto | 800 | madeira |
| Garrafa de vinho | 1 | bordeaux, borgonha, espumante | 150 | vidro (cor), **rótulo** (slot de cor recolorível + um número ou símbolo por textura atlas, para o scanner reconhecer qual é) |

O **rótulo escaneável** é a peça importante. Cada garrafa tem um id e uma cor de rótulo. O scanner (`RobotScanner`) lê esse id e o HUD mostra, por exemplo, "Rosso 1987". Tecnicamente é um slot de cor mais um índice num atlas de 4×4 desenhos de rótulo.

### Galpão e cais

| Peça | Prior. | Variantes | Tris | Slots |
|---|---|---|---|---|
| Caixote | 1 | P, M, G; ripado ou liso; aberto (com palha) | 200 | madeira, carimbo (cor) |
| Pallet | 1 | normal, quebrado; empilhado (3, 5) | 200 | madeira |
| Saco de estopa | 2 | em pé, deitado, pilha | 300 | pano |
| Corda enrolada, bobina | 3 | — | 300 | corda |

### Clube social e salão de festas

| Peça | Prior. | Variantes | Tris | Slots |
|---|---|---|---|---|
| Mesa comprida de banquete | 1 | com toalha até o chão (o robô não passa por baixo: é bloco), com pés à mostra | 300 | toalha, madeira |
| Cadeira de festa | 1 | tiffany, dobrável, com capa e laço | 400 | cadeira, capa, laço |
| Mesa do bolo | 2 | redonda com saia; bolo de 1, 3 ou 5 andares | 600 | toalha, bolo (2 cores) |
| Arco de flores, balões | 3 | — | 500 | flor (2 cores) |

### Terror e abandonado

| Peça | Prior. | Variantes | Tris | Slots |
|---|---|---|---|---|
| Teia de aranha | 1 | **cartão com textura alfa** (quad): canto, entre móveis, no teto; 3 desenhos | 2 | — (cinza fixo); some quando aspirada? (decisão do humano) |
| Lençol cobrindo móvel | 1 | sobre sofá, sobre poltrona, sobre mesa e cadeiras, sobre quadro | 400–800 | pano (bege sujo) |
| Cadeira quebrada | 2 | sem perna (caída de lado), sem encosto | 300 | madeira |
| Rádio antigo | 2 | capela, caixote | 400 | madeira, tela, botões; interativo opcional (liga e toca) |
| **Caixa de fusíveis / disjuntores** | 1 | caixa de parede com tampa; alavancas | 300 | metal, alavanca (cor) |
| Toco de vela | 2 | 1, trio, castiçal | 100 | cera, castiçal; luz pequena tremeluzindo |

A **caixa de fusíveis interativa** precisa de sistema antes: o robô religa a luz da casa escura (`dark`). Ver "o que precisa da arquitetura" abaixo.

---

## 4. Novos layouts no HouseGen

### Restaurante

Hoje o HouseGen monta **casas**: duas faixas de cômodos, sala na frente, cozinha encostada na sala. O restaurante usa o **mesmo motor** com outra receita (como a oficina de tapetes já é uma receita à parte):

- **Cômodos e regras:**
  - **Salão** (o maior, na frente, porta da rua): mesas de cantina em grade com vão de robô (≥ 0,4 m) entre cadeiras, balcão ou caixa perto da porta.
  - **Cozinha** (atrás do salão, encostada nele, porta dupla): bancadas em U ou em linha, fogões, forno de pizza, varal de massa, panelas.
  - **Adega** (encostada na cozinha ou com escada para baixo; **térrea por enquanto**): barris empilhados nas paredes, prateleiras de vinho, corredor central livre.
  - **Despensa** (pequena, ao lado da cozinha): prateleiras, sacos de farinha, latas.
  - **Câmara fria** (pequena, ao lado da cozinha, porta pesada): prateleiras de metal; piso frio (azulejo); talvez um "ar gelado" visual.
  - **Beco** (fora, nos fundos ou na lateral, no lugar do quintal): caçambas, caixotes, pallets, caixas de pizza; piso de calçada.
- **Tamanhos:** P (salão, cozinha, despensa, beco) até G (com adega e câmara fria).
- **Custo:** médio (3–5 dias), igual à oficina: receita própria, regras de vizinhança, mobília por cômodo, checagens no `house_gen_check`. Depende das peças da seção 3 (antes disso, caixas cinzas com nome).

### Casarão escuro em labirinto (terror)

- **Planta:** sai do esquema de "duas faixas". Vira uma **grade de cômodos ligados por corredores compridos** (0,9–1,2 m de largura, em L e em T), feita com um gerador de labirinto (árvore geradora sobre uma grade de células de 3×3 m, mais 10–20% de ligações extras para ter voltas).
- **Tamanho:** enorme, 150–250 m².
- **Escuro:** a casa começa sem luz (o `dark` dos contratos). A caixa de fusíveis fica longe da entrada e religa a luz por ala.
- **Visual:** lençóis sobre os móveis, teias, cadeira quebrada, velas.
- **O que muda no motor:**
  - Corredores como cômodos estreitos. Hoje já existem cômodos, mas não com 0,9 m de largura; as regras de porta e de vão precisam aceitar isso.
  - Portas em qualquer parede entre células.
  - A câmera iso precisa de um teste: corredores compridos, longe da câmera, com as paredes da frente baixando. É assunto da fase1 (WallOcclusion).
- **Custo:** alto (1–2 semanas). Risco médio: o sistema de paredes já é por segmento, mas nunca teve tantos segmentos nem corredores tão estreitos (desempenho e legibilidade).

### O que precisa da arquitetura primeiro

- **Objetos interativos** (caixa de fusíveis religando a luz, rádio tocando): um padrão novo de "objeto que o robô aciona" ligando nível, luz e HUD.
- **Rótulo escaneável:** o scanner hoje lê sujeira; ler um objeto (id da garrafa) é uma interação nova entre sistemas.
- **Labirinto:** um terceiro tipo de planta no HouseGen, e paredes em grande quantidade (desempenho do WallOcclusion). Combinar com a fase1.
- **Teia que some ao aspirar:** se for sujeira, entra no sistema de sujeira (`DirtKinds`); se for só decoração, não precisa.

O restaurante, sem objetos interativos, **não** precisa: é uma receita nova do HouseGen como a oficina.

---

## Technical section (for Blender)

**Units and orientation:**

- Model in metres at real size; the game scales furniture by 0.8 (`HouseGen.FURN_S`).
- Origin at the floor centre of the piece's footprint.
- Back faces -Z in Godot, which is Blender +Y (glTF export converts Y-up). Headboards and backrests at the back.
- Apply all transforms before export.

**Materials:**

- One material per colour slot, named exactly after a role (`Furn_wood`, `Furn_mint`, `Furn_handle`…, see `Furniture.ROLES`).
  - New slots for the kit: `Furn_ceramic` (louça), `Furn_metal`, `Furn_pot` (vaso), `Furn_leaf`, `Furn_glass`, `Furn_door`, `Furn_trim`.
- Base colour only: white or a neutral mid value, roughness 0.6–0.8, no textures. The game multiplies the slot by the house palette colour.
- Vertex colour is optional, for baked AO. Keep it white if unused.

**Variants:**

- One `.glb` per variant: `<piece>_<shape>.glb` (`mesa_centro_redonda.glb`, `guarda_roupa_arco.glb`).
- Same footprint family per piece, so HouseGen's `PIECES` rects stay valid. List each variant's real footprint (x0, z0, x1, z1 at 0.8 scale) in the hand-off note.

**Budgets:**

- Triangle counts as in the tables (300–3k per piece).
- Bevel 1 segment, 0.5–1 cm, on visible edges (the Tiny Treats soft look).
- No hidden interior faces.

**Robot rules:**

- Furniture the robot drives under: clear ≥ 0.17 m at game scale (`Furniture.BED_LIFT`).
- Furniture that stands on the floor: either flush to the floor or legs with ≥ 0.36 m between them. Never a 5–30 cm gap the robot gets stuck in.

**Collision:**

- Simple: a box, or up to 3 boxes per piece. HouseGen and `Furniture.shapes()` build them from the footprint.
- If the piece needs a special shape, add an empty mesh named `COL_*`.

**Architecture pieces (later, after architecture approval):**

- Door arch frame: an arch trim mesh for a 0.9 × 2.0 m opening, plus a wall infill above the opening with an arch cut-out (the `wall_cut` shader material).
- Rounded corner: a quarter-cylinder wall piece, radius 0.3 / 0.45 / 0.6 m, height 2.2 m, wall thickness 0.12 m, UV-less (plain colour). Plus a matching skirting quarter-ring.
- Bay window: 3 wall panels at 45° (centre panel 1.2–1.6 m, sides 0.6 m) with window openings sized to `WallLayout.WINDOW_SHAPES`.

**Lore sets (section 3):**

- Share bases: one crate box, one cylinder (barrel, can, bottle, candle), one table top, one cloth drape. Shapes are modifiers on those bases, not new models.
- Checkered tablecloth: plain cloth mesh with UVs laid flat on the top (0–1 across the table). The game draws the check in a shader from two slot colours (`Furn_cloth`, `Furn_cloth_2`), so don't paint it.
- Wine bottle label: a separate material `Furn_label` on a UV island 0–1. The game puts a 4×4 label-atlas cell on it (the scanner id) and tints it.
- Stackable barrels: lying barrels share one radius per size (P 0.25, M 0.32, G 0.4 m before the 0.8 scale), so a pyramid stacks on exact centres. A cradle mesh holds 1 or 3.
- Cobwebs: quads with an alpha texture (3 designs in one 512² atlas), double-sided, no collision.
- Dust sheets: one cloth sim per furniture silhouette (sofa, armchair, table + chairs, picture), applied. 400–800 tris; collision = the furniture's own boxes.
- Fuse box: the lid and each lever as separate objects with their pivots set, named `Lid`, `Lever_1`…, so the game can animate them.
- New material slots: `Furn_cloth`, `Furn_cloth_2`, `Furn_label`, `Furn_wax`, `Furn_brick`, `Furn_cardboard`, `Furn_rope`.
