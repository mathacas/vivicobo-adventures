# Casas montadas por regras (proposta, 18/12/2026)

Objetivo: muitos contratos de faxina sem montar cada casa à mão.

## 1. Minha opinião primeiro

- **Fases à mão e fases geradas, cada uma no seu lugar.** A campanha (Fase 1, mercadinho, hospital, casa paranormal) continua feita à mão, porque é onde mora a história e os sustos. O modo **Serviços** usa as casas geradas: contratos quase infinitos e baratos de produzir.
- **Gerador "por receitas", não aleatório puro.** Aleatório puro gera casa sem sentido. A gente escreve receitas curtas ("quarto de criança: beliche ou duas camas de solteiro"), e o gerador sorteia entre elas, sempre seguindo regras.
- **É barato pro nosso código.** Uma fase hoje já é só uma lista de dados: cômodos, paredes com portas, móveis, tapetes, sujeiras e onde fica a base. Por isso, o gerador só precisa *escrever essa lista*, e a parte que constrói a casa já existe.
- **A casa conta uma história pela sujeira.** Essa é a ideia que deixa o modo legal:
  - quem mora lá decide os cômodos, a decoração e o tipo de sujeira;
  - família com cachorro deixa pelos e pegadas de barro;
  - depois de uma festa de aniversário tem confete e copos;
  - um adolescente gamer deixa salgadinho no quarto;
  - um pintor deixa tinta.

## 2. Como funciona

**Passo 1, quem mora lá:**

| Morador | Cômodos |
|---|---|
| Solteiro | kitnet, ou 1 quarto |
| Casal | 1 quarto, às vezes um escritório |
| Família com 1 filho | 2 quartos |
| Família com 2 filhos | 3 quartos, ou 2 com o quarto das crianças dividido |
| Avós | 2 quartos, com muitas plantas e tapetes |
| Estudantes dividindo | vários quartos de solteiro e bagunça na cozinha |

Os filhos têm idade e gosto:
- criança pequena: brinquedos, robozinho, bola;
- adolescente: videogame, pôster.

Se forem um menino e uma menina, o quarto pode ser **dividido no meio**, com uma metade de cada cor.

**Passo 2, estilo da casa:**

| Estilo | Chão | Móveis | Detalhes |
|---|---|---|---|
| **Moderna** | porcelanato e cimento queimado | sofá grande e TV grande | sala com cozinha americana |
| **Antiga** | taco de madeira e ladrilho hidráulico | poltrona do papai e TV pequena | cozinha separada |
| **Praia** | cerâmica clara | móveis de vime | areia no chão como sujeira extra |
| **Rústica** | lajota de barro e madeira | — | — |

**Passo 3, planta.** Uma grade de 0,5 m, em três tamanhos:

| Tamanho | Área | Cômodos |
|---|---|---|
| P | ~6×5 m | 3 a 4 |
| M | ~9×7 m | 5 a 6 |
| G | ~12×9 m | 7 a 8 |

- O gerador encaixa retângulos de cômodos com algumas regras:
  - a sala dá pra entrada;
  - o banheiro fica perto dos quartos;
  - a cozinha encosta na sala, ou se junta a ela quando é americana.
- Portas sempre com 0,9 m.
- Uma checagem garante que o robô alcança todos os cômodos.

**Passo 4, mobília por receitas.** Cada cômodo tem de 3 a 6 arranjos prontos, e o gerador escolhe um:

| Cômodo | Arranjos |
|---|---|
| **Quarto de casal** | cama embaixo da janela; cama no canto; com ou sem cômoda |
| **Quarto de criança** | beliche; duas camas de solteiro; cama e tapete de brincar |
| **Sala** | sofá L; sofá de 3 lugares com poltrona; sofá reclinável; puff; com ou sem mesinha de centro; TV grande ou pequena |
| **Cozinha** | balcão em L; balcão reto; ilha (só na moderna) |
| **Banheiro** | banheira ou box |

Regras automáticas: móvel encostado na parede, ou com espaço pro robô passar (≥ 0,36 m), e nada na frente das portas.

**Passo 5, sujeira e contrato.**
- A história do morador escolhe as sujeiras.
- O tamanho da casa e as ferramentas que você já tem escolhem os pedidos e os extras: "encerar a madeira paga bônus".
- Modificadores de contrato:
  - **à noite**, com a luz apagada (usa a lanterna que já fizemos);
  - **cliente alérgico**, sem sabão perfumado;
  - **gato à solta**, que bagunça o que você limpou;
  - **com pressa**, com tempo limite.
- Cada casa sai de uma "semente": a mesma semente gera a mesma casa. Isso permite um **contrato do dia** igual pra todo mundo.

## 3. Chãos e materiais que faltam

Temos 15 pisos: madeiras, parquet, concreto, grama, asfalto, pedra de calçada, carpete, azulejo de cozinha e azulejo de banheiro. Pros estilos de casa, faltam:

| Piso | Onde | Como fazer |
|---|---|---|
| **Porcelanato** (grande, polido, claro e escuro) | casa moderna | gerar no nosso gerador de azulejo (`tools/gen/gen_clean_tiles.gd`): fica limpo e com reflexo |
| **Ladrilho hidráulico** (estampado, bem brasileiro) | cozinha e área antigas | gerar com estampas próprias, que também vira identidade visual do jogo |
| **Taco de madeira** | casa antiga | ambientCG (CC0) |
| **Cimento queimado** | moderna e garagem | ambientCG (CC0) |
| **Cerâmica bege** | casa comum e praia | gerador de azulejo |
| **Lajota de barro / terracota** | rústica e área externa | ambientCG ou Poly Haven (CC0) |
| **Mármore / granito** | banheiro chique | ambientCG (CC0) |
| **Vinílico** | escola e hospital | ambientCG (CC0) |
| **Borracha de academia** | escola e fábrica | ambientCG (CC0) |
| **Pedra portuguesa** | calçada brasileira | gerar, com o padrão de ondas de Copacabana |
| **Tatame / EVA** | quarto de criança | gerar (as placas coloridas de encaixar) |

A minha sugestão é baixar os de foto de bancos CC0 (como a gente já faz) e **gerar por código** os de padrão. Modelar cada piso no Blender daria mais trabalho sem ganho.

## 4. Os modelos 3D

**O que usamos hoje:**
- **Móveis grandes** (camas, sofás, rack, criado-mudo, abajur): são **nossos**, feitos no Blender, com paletas de cor.
- **Objetos pequenos** (pia, fogão, privada, banheira, patinho, plantas, canecas): são do **Tiny Treats**, de Isa Lousberg, na versão gratuita dos packs "Bubbly Bathroom" e "Charming Kitchen".
  - Licença **CC0**: dá pra usar em jogo comercial sem pagar e sem dar crédito. Mesmo assim a gente dá crédito, porque é de bom tom e já está em `assets/models/tiny_treats/CREDITS.md`.

**Minha opinião:**
- **Continuar com Tiny Treats pros objetos pequenos.** O estilo pastel e arredondado combina com o nosso robô e com os móveis de brinquedo. Os pisos realistas (PBR) dão o contraste "maquete de brinquedo em casa de verdade", que é o nosso visual.
- **Comprar a coleção.** A [Tiny Treats Collection 1](https://tinytreats.itch.io/collection-1) tem 12 packs por **US$ 19,95** (uns US$ 60 separados), também CC0. A lista de packs no [itch da Tiny Treats](https://tinytreats.itch.io) mostra conjuntos que caem bem pra nós:
  - quarto infantil (Playful Bedroom);
  - casa (Homely House);
  - padaria (Bakery Interior), que serve pro mercadinho;
  - parquinho.
  Preciso confirmar quais 12 vêm na coleção. Comprar é com você.
- **Continuar modelando os móveis grandes nós mesmos.** São eles que precisam de colisão certa pro robô (passar por baixo do sofá, pés grossos), de variações e de paletas por estilo de casa. Num pack isso não vem pronto.
- **Ajustar o material dos objetos comprados.** Já fazemos isso: cada objeto recebe o nosso material com a cor do modelo. Dá pra puxar pro realista com um brilho ou um detalhe de textura por tipo de material (cerâmica brilha, madeira tem veio, tecido é fosco), sem mexer no modelo.

## 5. Ordem que eu proporia

1. **Gerador de planta** (casa P) usando o construtor que já existe, mais a checagem de alcance do robô. Mostrar umas 5 casas geradas em prints.
2. **Receitas de mobília** de quarto, sala, cozinha e banheiro, com os móveis que já temos.
3. **Moradores e sujeira com história**, mais o contrato no terminal da Base.
4. **Pisos novos**: porcelanato, hidráulico, taco, cimento queimado e cerâmica.
5. Comprar a coleção da Tiny Treats e encaixar os objetos dela nas receitas.

## Para decidir

1. Fazer o gerador agora ou depois do menu e da economia?
2. Comprar a coleção da Tiny Treats (US$ 19,95)?
3. Quais estilos de casa entram primeiro?

## 6. Sujeira fora do chão e rampinhas (Matheus, 18/12)

- **O foco é o chão.** Parede suja (marca de mão, rabisco de criança) é só visual: limpa sozinha quando o chão do cômodo fica 100%. É um "bônus de capricho" que mostra a casa toda ficando nova.
- **Em cima dos móveis só com acesso.** Sujeira em cima do sofá, da cama ou de uma mesa baixa só aparece quando a receita do cômodo coloca uma **rampinha** pra subir, por exemplo:
  - uma almofada caída, presa no lugar e sem física, que serve de rampa;
  - um livro grosso no chão encostado no sofá;
  - um puff do lado da cama;
  - uma tábua apoiada.
- Isso vira um **mini puzzle de caminho**: "como eu chego lá em cima?".
  - Numa casa gerada, a rampa e a sujeira de cima vêm juntas na mesma receita, então nunca aparece sujeira sem acesso.
  - Exemplo de receita: "sofá com almofada caída: rampa na ponta esquerda, migalhas no assento".
- No começo vale ter uma rampa por casa, no máximo. Nas casas maiores podem ser 2 ou 3, como segredo pra achar a última porcentagem.

## 7. Móveis parametrizados (Matheus, 18/12)

Todo móvel novo nasce com variações, pra as casas geradas não se repetirem:
- **Cor:** a cor vem da paleta do estilo, nunca fixa no modelo. Hoje já funciona assim por "papéis" de material: estofado, almofada, madeira, pés.
- **Material:** o mesmo modelo com acabamentos diferentes, por exemplo sofá de **tecido** (fosco, com trama) ou de **couro** (brilho suave, com costuras).
- **Forma:** variantes do mesmo móvel, por exemplo pia do banheiro **redonda** ou **quadrada**, TV pequena, média ou grande, cama de casal ou de solteiro.

Pra quem modela no Blender: separar as partes por papel de material, prever variantes de forma no mesmo arquivo e nunca pintar a cor direto na malha.

**Os exemplos são só o começo** (Matheus): a regra vale pra **todo** móvel e objeto da casa. Cada peça nasce com:
- todas as variantes de forma que fizerem sentido (cama, mesa, cadeira, armário, geladeira, fogão, privada, box, chuveiro, luminária, prateleira, tapete...);
- todos os acabamentos que fizerem sentido (madeira clara ou escura, metal, vidro, plástico, tecido, couro, vime, mármore);
- cor pela paleta do estilo.

Quem modela propõe a lista de variantes de cada peça antes de modelar.

## 8. Pelos e patinhas (protótipo pronto, 18/12 madrugada)

Feito sem mexer no FloorPatch: `PetMess` (`scripts/floor/pet_mess.gd`) fica por cima do chão e lê o robô.

- **Pelo solto:** o aspirador normal come ao passar por cima (sobe, gira e entra na boca). Mais denso perto da caminha do pet e encostado nas paredes.
- **Bolinha de pelo:** o ar do para-choque empurra ela pra frente (ela rola e foge). Pega com **Aspirar** (Água + quadrado) ou prensando contra a parede.
- **Patinha de lama:** o aspirador não tira. Passa o **pano com Água ou Sabão** e ela some aos poucos.
- Gato: patinha pequena. Cachorro: maior, com marquinha das unhas.
- Contrato: as tags `pelo` e `pegadas` do `ContractCatalog` viram `PetMess.attach(...)` no gerador de casas.
- Prints: `planos/prints/pet_visao.png`, `pet_perto.png`, `pet_depois.png`.

**Para decidir:** pelo e patinha contam na % do cômodo no HUD? (hoje só contam no próprio PetMess). E a bolinha de pelo fugindo é divertida ou irrita?

## 9. Casa e cliente separados (Matheus, 18/12)

**Ideia:** a CASA e o CLIENTE são duas sementes diferentes.

- **Semente da casa:** só a planta. Tamanho, cômodos, paredes, portas e lugar da base. A mesma semente dá sempre a mesma planta, more quem morar.
- **Cliente (o contrato):** quem mora, estilo, tipo de serviço e sujeira. Ele mobilia e suja a planta escolhida, sem nunca mexer numa parede.
- **Para testar:** `-- seed=<casa> cliente=<contrato>` abre a casa X com o cliente Y. Só `seed=` continua como antes (casa e cliente com o mesmo número).

**Quarto flexível:** a planta tem 1 ou 2 quartos, e o cliente decide o que cada um vira.

- **Quarto maior:** é sempre o principal, de casal ou de solteiro.
- **Segundo quarto:** quarto da criança (1 cama), das crianças (2 camas, beliche ou dividido em duas cores), do bebê (berço), de hóspedes ou escritório.
- **Bebê:** ganha berço. O berço vai no quarto das crianças se couber; se não, no quarto dos pais.
- **Casa de 1 quarto com filhos:** as camas e os berços das crianças entram no quarto dos pais, onde couberem.
- **Depois dos móveis:** a caminha do pet, os brinquedos, a lama e a bagunça de festa vão no espaço que sobrar.

**Sorteios separados:** planta, móveis, sujeira e variantes têm cada um o seu sorteio. Cada cômodo também tem o seu, então refazer a sala não mexe no quarto. Mudar a sujeira não muda a casa.

**Clientes que voltam (história):** o cliente tem uma lista de eventos, aplicada em ordem antes de mobiliar a mesma planta.

| Evento | O que muda |
|---|---|
| `bebe` | nasce um bebê: o escritório ou o quarto de hóspedes vira quarto do bebê |
| `pet` | adotaram um bicho: caminha, pelos e patinhas |
| `cresceu` | as crianças cresceram 3 anos: o berço vira cama |
| `festa` | migalhas, salgadinho e vinho no chão |
| `papel` | um quarto muda de função (ex.: escritório vira quarto) |
| `refazer` | os móveis de um cômodo são sorteados de novo: outro arranjo, mesmas paredes |

Exemplo: a família volta, teve um bebê e mudou a sala → `-- seed=9 cliente=17 eventos=bebe,refazer:sala`.

**Ainda falta:**
- uma tela que guarde a história de cada cliente (hoje os eventos são só dados);
- modelo de berço e de escrivaninha (hoje são blocos com etiqueta).
