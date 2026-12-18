# Vivicobô Adventures — lore e histórias dos contratos

Bíblia da história: o mundo, os clientes que voltam e o que muda a cada visita. Tudo aqui é proposta para o Matheus aprovar ou trocar.
Legenda das mecânicas: ✅ já existe no jogo · 🟡 existe em parte (só lógica, ou falta a fase) · ❌ não existe ainda (pedido para a coordenação).

---

## 1. O mundo em resumo

**Quem é o Vivico.** O Vivico é um robô aspirador: redondinho, com dois olhinhos de LED no visor, caprichoso e muito orgulhoso de um chão brilhando. Ele tem um serviço de faxina que funciona numa garagem, com estação de recarga, terminal de contratos e bancada. O anúncio no jornal diz o lema dele: *"Vivicobô: faxina com capricho, sem fazer perguntas"*. Ele não tem história de origem: é um robozinho aspirador que pôs um anúncio no jornal, e pronto.
- Ele não fala. Ele **pensa alto** (balões das dicas do robô) e reage com o visor. Os clientes falam muito, por e-mail.

**A cidade: Ribeirão das Bolhas** (nome provisório, escolhido pelo Matheus). Uma cidadezinha de interior, com padaria, jornal (*Gazeta de Ribeirão das Bolhas*), mural do prédio e vizinho fofoqueiro: é por aí que chegam os contratos (as aberturas dos e-mails já usam isso). Os bairros dão cara às casas:

| Bairro | Clima | Quem mora | Estilos de casa |
|---|---|---|---|
| **Centro** | padaria, praça, delegacia, a garagem do Vivico | solteiros, casais, a Detetive Faro (e a mãe dela) | moderna, clássica |
| **Jardim das Hortênsias** | casas antigas com jardim, cheiro de bolo | avós, Dona Porcelana, Seu Orlando | portuguesa, clássica, barroca |
| **Vila das Tintas** | kitnets, muro grafitado, feirinha | o artista no começo, a república de estudantes | hippie, moderna |
| **Alto da Colina** | casarões com vista | o artista famoso, Seu Dominguinhos | moderna, barroca |
| **Porto Velho** | cais, neblina, armazéns, luz de poste | as "famílias" Vittorio e Brusqueta (dizem por aí) | gótica, clássica |
| **Rua das Corujas** | rua sem saída, árvores torcidas, um poste que pisca | a casa nº 13 (terror leve) | gótica |
| **Estrada Velha** | sítios, mato alto, casas fechadas | a casa abandonada do Seu Benjamim, o celeiro (futuro) | rústica |
| **Beira-Mar** | casas de praia, areia em tudo | famílias de férias | praia |

**Tom.** Aconchegante e engraçado em primeiro lugar. Cada cliente é um pouco exagerado e muito humano. O suspense entra em poucos arcos, sempre cartunesco:
- "crime" na linha principal = noir de mentirinha (neblina, chapéu, frases secas) que sempre acaba em piada: o ladrão era um gato, a máfia era uma briga de cozinha (as "manchas vermelhas" eram molho de tomate). Crimes de verdade só na linha opcional "Casos policiais" (`planos/lore_v2_crime.md`);
- terror = barulho, luz que apaga e porta que range, **nunca susto barato nem monstro**: o medo vira ternura no fim.
- As histórias se cruzam (o ladrão do caso noir rouba um vaso da Dona Porcelana; o Contador da "máfia" aparece na festa da república). Quem joga tudo percebe uma cidade viva.

**Regra de ouro dos contratos:** o pedido sempre sai da história. Se o cliente pede para lavar a cozinha, é porque alguma coisa aconteceu na cozinha, e o e-mail diz o quê.

---

## 2. Elenco (11 arcos)

| # | Cliente | Bairro | Tipo de contrato | Visitas | Tom |
|---|---|---|---|---|---|
| 1 | Caio Pincel (artista) | Vila das Tintas → Alto da Colina | `atelie` | 5 | comédia, carreira |
| 2 | Seu Orlando (tapetes) | Jardim das Hortênsias | `colecao_tapetes` | 5 | comédia |
| 3 | Dona Porcelana (vasos) | Jardim das Hortênsias | `colecao_vasos` | 4 | tensão leve |
| 4 | Seu Dominguinhos (dominó) | Alto da Colina | `labirinto_domino` | 4 | tensão leve, rivalidade |
| 5 | Seu Benedito Atchim (alérgico) | Centro | `padrao` + `alergico` | 4 | comédia, romance |
| 6 | Família Ribeiro e a Bolota | Beira-Mar | `familia_pet` | 4 | fofo |
| 7 | República Tô Nem Aí | Vila das Tintas | `estudantes` | 4 | comédia |
| 8 | Detetive Faro (uma menina de 10 anos) — "O Gato de Botas" | Centro → Porto Velho | `caso_detetive` (novo: limpar + pistas, sem pergunta) | 4 | noir de mentirinha |
| 9 | "As Famílias" (O Contador × A Sombra) | Porto Velho e arredores | contra o relógio: antes da polícia + serviços | 8 | filme de máfia (de mentira) |
| 10 | Dona Amélia Corujeira (um fantasma de 1936, mãe da Dona Porcelana) | Rua das Corujas | a mesma casa, um cômodo a mais por visita | 7 | terror leve |
| 11 | Seu Benjamim — a casa da infância | Estrada Velha | `abandonada` + `achados` + `noite` | 4 | mistério, emoção |

Os arcos 8 e 9 se cruzam (mesmas casas, lados opostos). O arco 10 é a linha do terror, com uma cliente que escreve de 1936.

---

### Arco 1 — Caio Pincel: "Da garagem dos pais à galeria"
Caio é um pintor cheio de entusiasmo e zero organização. A cada visita a carreira sobe um degrau (já em `ATELIE_STAGES`) e a bagunça cresce junto. Cada fase tem um motivo para a sujeira, e esse motivo decide o pedido.

**Visita 1 — o quarto na casa dos pais** (P, carpete)
> Oi! Achei seu cartão na padaria. Ainda moro com meus pais e pinto no meu quarto. Pinguei tinta no carpete TODO e minha mãe volta da feira em uma hora. Ela não pode ver!
> P.S.: o balde azul está na beirada da escrivaninha. Não esbarra nele, por favor.
- Sujeira: `tinta_carpete` (sabão, nunca thinner), pegadinhas de tinta no corredor. Cômodos: quarto + corredor.
- Twist: tempo ("a mãe chega") → usa `time` como o `relogio`.
- Mecânicas: tinta nas rodas ✅, thinner estraga carpete ✅, tempo ✅, baldes que tombam ❌.

**Visita 2 — a kitnet**
> Saí da casa dos meus pais! A kitnet virou estúdio e o chão virou paleta. Pintei um autorretrato gigante no chão da sala (sem querer) e o dono do prédio vem fazer vistoria amanhã.
- Sujeira: `tinta_molhada` + `tinta_seca` num só cômodo com cozinha americana; 2 baldes.
- Mecânicas: igual à 1, + thinner no piso ✅.

**Visita 3 — a casinha** (M)
> Vendi três quadros! (Um foi pra minha mãe, mas conta.) Aluguei uma casinha com quintal e pintei um mural lá fora. O problema é que o cachorro do vizinho passou pelo mural fresco e depois entrou aqui.
- Sujeira: tinta molhada no quintal + **pegadinhas de cachorro coloridas** pela casa (pegadas com cor de tinta).
- Twist: as pegadas mostram o caminho que o cachorro fez — limpar seguindo o rastro.
- Mecânicas: `pegadas` ✅ com cor de tinta ❌ (só mudar a cor da mancha), grama ✅.

**Visita 4 — o ateliê** (M)
> Agora tenho um ateliê de verdade! A exposição é sexta. Um crítico famoso vem visitar e, sinceramente, o chão está mais abstrato que os quadros.
> P.S.: perdi meu pincel da sorte! Cabo verde, todo mordido na ponta. Não pinto sem ele.
- **🔎 Achados:** o pincel verde mordido no meio de 3-4 pincéis parecidos (cabo azul, ponta lisa, cerdas brancas). Sem ele, o Caio avisa que a exposição "vai ser um desastre" (só humor).
- Sujeira: muita tinta seca, 4 baldes, 6 telas no chão (obstáculos frágeis, como os vasos: esbarrou, a tela cai).
- Extra: "Bônus: encerar a madeira (o crítico vai reparar)".
- Mecânicas: telas como obstáculo frágil ❌ (reaproveitar a família "frágil" dos vasos).

**Visita 5 — o grande ateliê** (G, finale)
> Quem diria: virei famoso! A vernissage foi ontem e foi um sucesso… até alguém tropeçar no balde vermelho e derrubar uma prateleira de tintas na galeria inteira. Pode vir? Te devo essa. Pendurei um quadro seu na entrada, aliás.
- Sujeira: tudo (molhada, seca, taças de vinho `vinho`, confete `festa`), 6 baldes.
- Recompensa de história: um quadro do Vivicobô pintado pelo Caio aparece na base (decoração do hub).
- Mecânicas: decoração do hub ❌ (já previsto em "para onde vai o dinheiro").

---

### Arco 2 — Seu Orlando: "Tapete demais nunca é demais"
Viúvo, educadíssimo, compra tapete como quem coleciona selo. Sem grande história: ele sempre arranja tapetes novos e chama o Vivicobô pra lavar. As visitas vêm **em ordem fixa**; depois da última, ele volta com episódios sorteados.

**Visita 1 — a coleção**
> Sou colecionador de tapetes. Talvez um pouco demais: já não sobra chão sem tapete aqui em casa. Lave TODOS, por favor. Cada um tem nome. O persa redondo se chama Gilberto.
- Tapetes variados na sala; uma tarefa por tapete. Mecânicas: tapetes ✅, thinner estraga ✅.

**Visita 2 — a feira**
> Lembra de mim? Fui a uma feira de artesanato "só pra olhar". Voltei com cinco tapetes novos. Um deles veio com um gato da vizinha dormindo em cima, e o gato não quer sair.
- Mais 5-8 tapetes + `pelo` de gato no felpudo. Mecânicas: ✅.

**Visita 3 — os tapetinhos**
> Comprei uma coleção de tapetinhos do tamanho de um biscoito. Catorze. Não sei onde estava com a cabeça. Estão espalhados pela sala toda; cuidado pra não aspirar nenhum.
- Muitos tapetinhos minúsculos espalhados. Mecânicas: ✅.

**Visita 4 — a passadeira sem fim**
> Arrematei num leilão uma passadeira persa. O leiloeiro disse que ela "dá a volta na sala". Ele foi modesto: ela dá a volta na sala, passa pelo corredor, entra na cozinha, faz uma curva no banheiro e volta. Boa sorte!
> P.S.: e a minha lupa sumiu. Era do meu pai, cabo de madrepérola. Deve ter rolado pra baixo da passadeira.
- **A passadeira:** uma só, **com uns 3 telas de comprimento**, **estreita** (1,5 a 2 larguras do robô), **serpenteando pela casa toda** (sala → corredor → cozinha → banheiro → volta). Uma tarefa: lavar a passadeira inteira. O desafio é seguir a curva sem sair do tapete nem deixar faixa sem lavar.
- **🔎 Achados:** a lupa de cabo de madrepérola, debaixo da passadeira; iscas: lupas de cabo de plástico e de madeira.
- Mecânicas: passadeira serpente longa e estreita, atravessando vários cômodos 🟡 (a sessão de tapetes está fazendo a serpente; falta ela passar de um cômodo para outro).

**Visita 5 — o gigante**
> Fiz a compra da minha vida: um tapete GIGANTE que cobre a sala inteira, de parede a parede. Os outros eu guardei. Menos o Gilberto, claro. O Gilberto fica por cima.
- Um tapete de 4,5 m + o Gilberto em cima dele. Mecânicas: ✅.

---

### Arco 3 — Dona Porcelana: "Cada vaso tem uma história (e um preço)"
Senhora elegante, coleciona vasos há quarenta anos, cobra cada caco. É o arco de tensão leve: tudo balança.

**Visita 1 — a sala dos vasos**
> Coleciono vasos há quarenta anos. Cada um tem uma história, e cada um tem um preço. A sala está empoeirada porque eu não deixo ninguém entrar lá. Você vai ser o primeiro. Não me faça arrepender.
> P.S.: o vaso azul do centro foi o primeiro de todos. Comprei num leilão, há muito tempo. Era da casa onde eu nasci.
> P.S.: a tampa da minha urna chinesa caiu e rolou pra algum canto. Azul, com um dragãozinho em cima. As outras tampas não servem.
- **🔎 Achados:** a tampa azul com dragão; iscas: tampas parecidas (com flor, com pássaro, branca). Perto das mesas que balançam: achar sem esbarrar.
- Sujeira: `po_grosso`; mesas estáveis em maioria. Tarefa "Não quebrar nenhum vaso".
- Mecânicas: mesas/vasos/queda roteirizada ❌, dívida 🟡 (lógica pronta), cacos como sujeira ❌.

**Visita 2 — o vaso roubado** (cruza com o arco 8)
> Entraram aqui ontem à noite e levaram o meu vaso azul de 1890! A polícia disse que "vaso não é prioridade". Uma detetive particular apareceu e disse que está no caso. Enquanto isso, o ladrão deixou pegadas de bota no meu tapete de entrada. Limpe, por favor. E se achar alguma pista, me conte.
- Sujeira: `pegadas_bota`, patinhas, um vaso caído e quebrado pelo ladrão (cacos já no chão).
- Twist: o tampo vazio onde ficava o vaso azul tem uma marca de pata de gato — a primeira pista do arco 8.
- Mecânicas: igual + cacos pré-quebrados ❌.

**Visita 3 — o terremotinho** (obra do vizinho)
> O vizinho está reformando a casa e a britadeira começa às nove. Os vasos dançam a cada batida. Preciso da sala limpa ANTES das nove. Rápido e com cuidado. As duas coisas.
- Tempo + as mesas balançam sozinhas de tempos em tempos (pulso de "britadeira").
- Mecânicas: tempo ✅, balanço periódico das mesas ❌ (mesmo sistema da batida, outra fonte).

**Visita 4 — a exposição** (finale)
> O vaso azul voltou! A detetive achou ele (ainda não sei como). Era da minha mãe, sabe. Eu não cheguei a conhecer ela. Vou fazer uma exposição da coleção inteira aqui em casa no sábado. Se você estiver me devendo alguma coisa, esquecemos tudo se a sala ficar perfeita.
- Mesas no máximo de instabilidade, vasos novos (o vaso azul no centro, num pedestal).
- Recompensa: **perdão da dívida** com 5 estrelas. Se nunca deveu: um vasinho de presente pro hub.
- **Só com a linha "Casos policiais" ligada:** um senhor de bigode encerado elogia a sala no extrato. É o **Inspetor Bastos**, primo da Dona Porcelana e inspetor da **Divisão Lupa**. Dias depois, a Lupa manda o primeiro contrato (ver `planos/lore_v2_crime.md`).
- Mecânicas: perdão de dívida por nota ❌ (regra pequena na Economy), item de hub ❌.

---

### Arco 4 — Seu Dominguinhos: "O recorde"
Campeão aposentado de dominó, competitivo e dramático. A rival, **Dona Pedrita**, mora em frente.

**Visita 1 — o recorde na casa**
> Sou campeão de dominó e montei meu recorde pela casa inteira. Inteira mesmo. Só que eu fiz um bolo pra comemorar e a cozinha explodiu. Limpe a cozinha. Pra chegar lá, passe pelo dominó. Se derrubar UMA peça, cai tudo. Sem pressão!
- Sujeira: só a cozinha (`migalhas`, `louca`, farinha). Mecânicas: labirinto ❌, cascata ❌, esbarrão ❌, modo precisão ✅?.

**Visita 2 — o neto**
> Meu neto Pedrinho dormiu aqui e acordou cedo. Ele não derrubou o dominó (ainda bem!), mas fez um café da manhã de chocolate em pó no banheiro. Não me pergunte. O banheiro é no fim do corredor.
> P.S.: falta UMA peça: a carroça (seis-seis). O Pedrinho jura que não pegou. Sem ela, nada de recorde.
- **🔎 Achados:** a peça seis-seis no meio de peças soltas (seis-cinco, cinco-cinco…). A carroça volta ao lugar na visita 4.
- Alvo muda para o **banheiro** (`target` = banheiro), corredor mais estreito.
- Mecânicas: alvo variável já é dado (`domino.target`) 🟡.

**Visita 3 — sabotagem**
> A Pedrita! Eu sei que foi ela! Alguém jogou bolinhas de gude no meu corredor durante a noite. Se uma rolar no dominó, adeus recorde. Recolhe as bolinhas, pelo amor de Deus, ANTES do fiscal do livro dos recordes chegar.
- Tarefa nova: aspirar 6-10 bolinhas no labirinto; bolinhas rolam se o robô bate nelas e podem acertar as peças.
- Mecânicas: bolinhas físicas que rolam ❌, tempo ✅.

**Visita 4 — o dia do recorde** (finale)
> Hoje é o dia. O fiscal está aqui. A Pedrita também (veio "torcer"). Limpe o caminho até a sala, onde está a primeira peça. E aí… você empurra. Você vai derrubar o meu recorde. De propósito. É uma honra.
- Twist inverso: o único momento em que derrubar é o objetivo. Limpa o caminho todo (poeira nas peças? não — só o chão) e no fim encosta na primeira peça: cascata pela casa inteira com câmera seguindo.
- Mecânicas: cascata longa com câmera ❌, tarefa "derrubar a primeira peça" ❌.

---

### Arco 5 — Seu Benedito Atchim: "O homem que espirrava"
Contador aposentado, alérgico a quase tudo, coração mole. Precisa do Sabão Plus (antialérgico) em todas as visitas.

**Visita 1 — a poeira**
> Sou alérgico a poeira, ácaro, pólen, perfume e, segundo meu médico, "à vida". Preciso da casa limpa, mas o sabão comum me deixa igual a um pimentão. Só Sabão Plus, por favor. Atchim.
- `padrao` + `alergico`; poeira grossa, tapetes. Mecânicas: Sabão Plus ✅, regra de alergia ✅.

**Visita 2 — o gato sem pelo**
> Fiz uma loucura: adotei um gato! Ele não tem pelo (é um sphynx), então pensei: perfeito. Ninguém me avisou que ele deixa pegadinhas gordurosas em TUDO. Ele se chama Careca.
- Sujeira: `pegadas` gordurosas (sabão), areia da caixinha (`areia`), nada de pelo. Mecânicas: ✅.

**Visita 3 — a florista**
> Conheci uma moça na feira. Ela é florista. Eu sou alérgico a flores. Estou apaixonado mesmo assim. Ela vem jantar sábado e eu encomendei flores de plástico pra casa toda. Pode limpar o pólen que ela deixou da última vez?
> P.S.: comprei um anel de noivado. E perdi. Dentro de casa. Prata, com uma florzinha de pedra amarela. Socorro.
- **🔎 Achados:** o anel de prata com flor amarela; iscas: anéis com flor azul, sem flor, dourado. Vira o anel da visita 4 (o pedido de casamento).
- Sujeira: pólen amarelo (pó que só sai com sabão, novo tipo leve), pétalas (`plantas` com o secador).
- Mecânicas: pólen ❌ (variação de `po_grosso` com cor amarela).

**Visita 4 — o casamento** (finale)
> Vamos casar! No quintal, entre as flores dela, com uma máscara bem bonita pra mim. Preciso da casa e do jardim prontos pra festa. O Careca vai levar as alianças.
- Casa + jardim (`cortador` como bônus), confete, migalhas de bolo.
- Mecânicas: ✅ (grama, festa).

---

### Arco 6 — Família Ribeiro e a Bolota: "Cachorro grande, casa pequena"
Família de praia com uma filhote que cresce a cada visita. Arco fofo, bom para o começo do jogo.

**Visita 1 — a filhote**
> Adotamos uma filhote! A Bolota tem três meses, as patas maiores que o corpo e descobriu a areia da praia hoje.
- `pelo`, `pegadas`, areia de praia. Mecânicas: ✅.

**Visita 2 — o quintal**
> A Bolota cresceu (muito) e aprendeu a cavar. O jardim virou um queijo suíço e a lama veio toda pra sala.
> P.S.: a Bolota escondeu a chave do carro e um pé do meu tênis. Sempre embaixo do sofá. Sempre.
- **🔎 Achados:** a chave do carro (chaveiro de osso) e o tênis esquerdo; iscas: chave de casa, tênis direito de outra cor, osso de borracha. Embaixo do sofá e na casinha dela.
- `lama` em quantidade, grama do quintal (`cortador` bônus). Mecânicas: ✅.

**Visita 3 — o banho**
> Tentamos dar banho na Bolota no banheiro. Ela ganhou. O banheiro, o corredor e o sofá perderam.
- Poças de água e espuma (secador, nunca vira tarefa de secar — entra na lavagem), pelo molhado.
- Mecânicas: poças/espuma ❌ (variação de mancha que já está molhada).

**Visita 4 — os filhotes** (finale)
> Surpresa: a Bolota não estava "gordinha". São seis filhotes! Estão todos bem, a casa nem tanto. Quer um? Brincadeira. (Ou não.)
- Muito `pelo`, `leite`, brinquedos. Os filhotes ficam num cercadinho (área a não atravessar).
- Recompensa: um filhote de pelúcia na base. Mecânicas: zona proibida ❌ (simples, como o dominó).

---

### Arco 7 — República Tô Nem Aí: "Do calouro ao diploma"
Quatro estudantes bagunceiros e simpáticos. Cada visita é um momento do ano letivo.

**Visita 1 — a festa**
> Teve uma festinha. "Inha" é modo de dizer. O contrato de aluguel não gostou. Os pais do Fred chegam domingo.
> P.S.: alguém viu o controle da TV? Preto, com o botão de volume quebrado. A gente vive sem tudo, menos sem ele.
- **🔎 Achados:** o controle preto com o volume quebrado; iscas: controle do ar-condicionado, do videogame, um celular velho. No meio do confete.
- `festa` (chiclete, confete → thinner), `salgadinho`, `louca`. Mecânicas: ✅.

**Visita 2 — semana de provas**
> Semana de provas. Ninguém dormiu, ninguém limpou. A casa é 30% papel e 70% copo de café. Por favor.
- Papéis no chão (aspirar, novo item leve), manchas de café (sabão). Mecânicas: papéis ❌ (como `roupas`).

**Visita 3 — a festa à fantasia** (cruza com o arco 9)
> Festa à fantasia. Um cara vestido de mafioso apareceu sem convite, pagou pizza pra todo mundo e foi embora sem falar nada. Deixou um cartão: "O Contador". Enfim. A pizza está no teto. (Era pizza da Brusqueta: ele estava espionando a concorrência.)
- `festa`, molho de tomate (`mancha_vermelha` da versão boa), purpurina. Mecânicas: ✅ (+ purpurina ❌ opcional).

**Visita 4 — a formatura** (finale)
> Nos formamos! (Todos. Inacreditável.) Vamos devolver a casa e o dono quer ver ela como no primeiro dia. Muito obrigado por esses anos, Vivicobô. Você foi o quinto morador.
- Tipo `mudanca`: casa vazia, caixas, fita no chão. Mecânicas: ✅.

---

### Arco 8 — Detetive Faro: "O Gato de Botas" (noir de mentirinha, furtos)
Os e-mails vêm da **Agência de Detetives Faro** ("fundada recentemente"), escritos como narração de filme noir: frases curtas, chuva na janela, "a cidade dorme, mas o crime não". A detetive contrata o Vivicobô como **parceiro**: ele limpa a cena e acha as pistas que ela não alcança. O caso é uma série de **furtos** de objetos brilhantes pela cidade, com pegadas de bota… e marcas de pata.
- **O segredo duplo (só no fim):** o ladrão era um **gato**, e a detetive era uma **criança**: a **Lulu Faro, 10 anos**, com lupa, sobretudo do pai dobrado na manga e uma carteirinha de detetive feita à mão. Os e-mails têm pistas pequenas disso (paga em figurinhas, "a vigília termina às nove porque é a hora de dormir"), mas são sérios demais para o jogador desconfiar logo.
- **Sem polícia neste arco** e **sem o minigame de culpado/arma**. Quem paga a faxina é a casa roubada; a Lulu só "contrata". O arco fecha devolvendo as coisas roubadas.
- **As "cenas do crime" são feitas pela Lulu:** contorno de giz de lousa em volta de onde estava o objeto, fita crepe escrita "NÃO ULTRAPASSE" e plaquinhas de papelão numeradas. Tudo isso é sujeira (o giz sai com água, a fita com thinner), mas o scanner precisa ler as pistas **antes** de limpar.
- **Pistas pelo scanner:** cada visita tem 2-3 pistas na sujeira (patinhas, pelo, pegada de bota); escanear antes de limpar manda a pista pra Lulu. No extrato, ela responde com a "dedução" dela, quase sempre errada e muito engraçada. Pista achada = bônus pequeno; não há pergunta na entrega.

**Visita 1 — o caso do castiçal** (o apartamento da Dona Zuleide, P)
> Detetive Faro falando. A cidade dorme, mas o crime não. Ontem levaram o castiçal de prata da Dona Zuleide, do 3º andar. A polícia não quis vir ("é só um castiçal"). Eu aceitei o caso. Preciso de um parceiro que limpe a cena sem deixar nenhuma pista escapar. A Dona Zuleide paga a faxina. Eu pago em figurinhas.
> P.S.: não apague meu contorno de giz antes de olhar ele direito.
- Sujeira: terra de um vaso derrubado, patinhas de lama, pegadas de bota nº 44, o contorno de giz e a fita crepe da Lulu.
- Pistas: patinhas que vão até a janela; pelo preto e branco no parapeito; a bota tem cheiro de peixe.
- Dedução da Lulu no extrato: *"Conclusão: o ladrão é um homem de pé 44 que tem um gato. Ou um gato de pé 44. Investigarei."*
- Mecânicas: pista na sujeira lida pelo scanner ❌ (scanner ✅), e-mail de resposta no extrato ❌, giz e fita crepe como sujeira ❌.

**Visita 2 — o vaso azul** (a casa da Dona Porcelana, arco 3)
> O mesmo sujeito atacou de novo. Desta vez, um vaso azul de 1890, no Jardim das Hortênsias. A dona é durona, mas está arrasada. Eu entrevistei ela por vinte minutos (ela me deu biscoito). Patas e botas outra vez. Um gato de botas, parceiro. Não ria.
- A mesma casa da visita 2 do arco 3, outro ângulo: o quarto e o corredor por onde o ladrão fugiu.
- Pistas: uma marca de pata no tampo vazio; um fio de lã azul de bota de inverno no batente da janela.
- Dedução: *"Ele entrou pela porta do gato. É um gato. Ou um homem muito pequeno. Minha mãe diz que é tarde e que eu preciso dormir."*
- Mecânicas: casa compartilhada entre arcos ❌.

**Visita 3 — o cais** (a peixaria do Porto Velho, M)
> A pista do peixe me trouxe ao cais. Eu fiquei de tocaia na peixaria das seis às oito e meia (depois tinha janta). Vi um gato preto e branco entrar pela janela do Seu Tadeu, o vigia, e um homem de botas sair atrás dele. A peixaria precisa de faxina. Você entra. Eu fico na esquina, disfarçada.
- Sujeira: escamas (aspirar), água e gelo derretido (pano), caixas de peixe, cheiro forte.
- Pistas: uma colher de prata no ralo (objeto roubado); uma coleira com sininho escrito **"BIGODE"** atrás das caixas; pegadas 44 de bota de borracha (do vigia).
- Dedução: *"BIGODE. Achamos o nome do bandido. Amanhã eu prendo ele. Preciso de uma algema do tamanho de um gato."*
- Mecânicas: escamas e gelo derretido ❌ (variações de aspirar e de mancha molhada).

**Visita 4 — o esconderijo** (o sótão do Seu Tadeu, finale)
> Caso resolvido, parceiro. O Gato de Botas é um gato de verdade: o Bigode, do Seu Tadeu, o vigia. Ele rouba coisas brilhantes e leva tudo pro sótão. As botas eram do Seu Tadeu, que saía de noite atrás dele. O Seu Tadeu pediu desculpas e chorou um pouco. O sótão está cheio de coisas roubadas e poeira. Vamos devolver tudo para os donos.
- Sótão escuro (`noite`), poeira e teias: **achados ao contrário**. Aspirar cada objeto roubado e levar até a zona de entrega (castiçal, vaso azul, colher, brincos, um chaveiro de patinho, uma lupa pequena e velha).
- Último e-mail, de outra pessoa: *"Oi, aqui é a mãe da Lulu. A 'Detetive Faro' tem dez anos. Ela me mostrou todos os e-mails. Obrigada por levar ela a sério. A lupa velha que você achou era a primeira dela; o Bigode roubou do nosso varal no ano passado."*
- E logo depois, da Lulu: *"Agência de Detetives Faro. Sócios: Lulu e Vivicobô. Caso encerrado. Fiz uma carteirinha pra você. P.S.: o Bigode agora mora com o Seu Tadeu E com coleira de sininho."*
- O vaso azul volta para a Dona Porcelana (fecha o arco 3). Recompensa: a carteirinha de detetive feita à mão, com um desenho do Vivico, na base.
- Mecânicas: achados 🟡 (zona de entrega a fazer), lanterna ✅, dois e-mails no extrato ❌, item de hub ❌.

---

### Arco 9 — "As Famílias": a guerra das cantinas (a linha contra o relógio)
O arco mais longo do jogo (8 visitas) e a **linha contra o relógio**. Contado **100% como filme de máfia**: duas "famílias" italianas em guerra, "sangue" pra todo lado, "acertos de contas", "ratos", limpezas antes da polícia, mercadoria roubada. **O jogador acredita que é tudo real até o fim.** Só na última visita descobre a verdade: era uma **pizzaria contra uma cantina de massa fresca**, o "sangue" sempre foi molho, e os dois dons são **irmãos**.

**As famílias (como o jogador as conhece):**
- **Os Vittorio:** quem escreve é **O Contador** (na verdade, o contador da cantina, que fala como capanga de cinema). O chefe é "o Don".
- **Os Brusqueta:** quem escreve é **A Sombra** (na verdade, o Tico, motoboy da pizzaria, que leu romance policial demais). O chefe é "o Patrão".
- **A verdade (visita 8):** Don Vittorio Bellini (Cantina Vittorio, massa fresca) e Enzo "Brusqueta" Bellini (Pizzaria Brusqueta) são irmãos, brigados há trinta anos pela receita do molho da Nonna Assunta.

**Regras do arco:**
- Toda visita é **contra o relógio**: sirenes ("os vizinhos chamaram a polícia"), um vigia voltando, um garçom saindo da pausa.
- Dois tipos de missão:
  - **"Antes da polícia"**: só a prova paga (manchas vermelhas, "cartuchos", marcas de mão, vidro, coisas fora do lugar);
  - **"Serviço"** (roubo ou sabotagem): o Vivicobô entra como faxineiro, limpa uma parte para não levantar suspeita (o disfarce), acha o alvo com o **scanner**, aspira (gruda no robô) e leva até a saída combinada.
- **Pistas escondidas para o jogador esperto** (nunca explicadas até o fim): folha de manjericão no "sangue", farinha nas marcas de mão, um canto de caixa de pizza debaixo de um móvel, "cartuchos" que o scanner chama de "cilindro de cortiça", cheiro de alho. O scanner sempre diz o fato **seco**, sem concluir ("Mancha vermelha. Cheiro: manjericão?").
- **Lugares:** quase só **casas e outros lugares** (casa dos dons, apartamento da Nonna, armazém do cais, adega, clube social, salão de festas), para não estragar a surpresa. Os restaurantes só aparecem no fim.

**Visita 1 — o jantar do Tio Beppe** (O Contador, para os Vittorio; antes da polícia, M, 4 min)
> Não importa quem eu sou. Ouvi dizer que você limpa a sujeira dos outros sem fazer perguntas. Ontem, na casa do Tio Beppe, uns rapazes da outra família apareceram no jantar sem convite. Houve uma discussão. Os vizinhos chamaram a polícia. Manchas, cartuchos, marcas de mão. Quatro minutos. Não me decepcione.
- **Cômodos:** sala de jantar (mesa virada, o "centro" da cena), cozinha, sala de estar, corredor, quintal (porta dos fundos, onde fica a base).
- Provas: manchas vermelhas, "cartuchos" (rolhas de espumante), marcas de mão (farinha), vidro de taça, cadeira tombada, uma faca grande fora do faqueiro.
- Pistas para o esperto: uma **folha de manjericão** colada numa mancha; as marcas de mão são **brancas**.
- Mecânicas: contagem regressiva com sirene 🟡 (tempo ✅, sirene ❌), pagamento só por prova ❌, devolver ao lugar ❌, fato do scanner ❌.

**Visita 2 — o rato** (A Sombra, para os Brusqueta; antes da polícia, P, 3 min 30)
> Me chamam de A Sombra. Um rato saiu da nossa família ontem à noite e correu para o outro lado. Deixou o apartamento dele num estado que a polícia não pode ver, porque tem coisa nossa lá. Recolha a mercadoria (três caixas com o nosso selo) e leve até a escada de serviço. Apague o resto. A polícia bate na porta em três minutos e meio.
- **Cômodos:** kitnet (sala-quarto), cozinha americana, banheiro, área de serviço com a escada de serviço (a saída).
- Provas: manchas vermelhas na cozinha, vidro, gaveta revirada. Mercadoria: 3 caixas com "o selo da família" no meio de caixas parecidas (o scanner lê os selos).
- O "rato" de verdade: um pizzaiolo que pediu demissão e foi trabalhar na cantina. E tem **um rato de verdade** fugindo pela cozinha (piada para quem presta atenção).
- Pistas para o esperto: **o canto de uma caixa de pizza** debaixo da cama; a mercadoria é pesada e "fria".
- Mecânicas: pegar e levar até a saída ❌ (carregar dos achados 🟡), scanner lê o selo ❌, rato que corre (só cenário) ❌.

**Visita 3 — o armazém do cais** (O Contador, para os Vittorio; serviço, M, 4 min)
> A outra família recebe mercadoria hoje no armazém 7, no cais. Você vai fazer a faxina do armazém. No meio das caixas há um lote com um número: 77. Esse lote vai mudar de dono hoje. O vigia faz a ronda a cada quatro minutos.
- **Cômodos:** galpão do armazém (corredores de caixas), escritório do armazém, câmara fria, banheiro, doca (a saída, com a "van").
- Disfarce: limpar 40% (serragem, lama de bota, poças). Alvo: a caixa do lote 77 no meio de 20 caixas (o scanner lê "Lote 77 — frágil — manter refrigerado").
- Pistas para o esperto: a câmara fria cheira a **queijo**; a nota fiscal no escritório tem um carimbo borrado, "…ZZARELLA".
- Mecânicas: igual à 2 + meta de disfarce (% limpo) ❌, vigia com ronda (só o tempo) ✅.

**Visita 4 — a adega da serra** (A Sombra, para os Brusqueta; serviço, M, 4 min)
> Os Vittorio guardam numa casa de campo uma garrafa que vale mais que a nossa frota de motos: Barolo, safra 1961, rótulo com uma velhinha. É a garrafa que eles usam nas "cerimônias". Traga ela até a garagem. O caseiro volta da missa em quatro minutos.
- **Cômodos:** adega (escura, prateleiras de garrafas), sala de degustação, cozinha rústica, sala, garagem (a saída).
- O scanner lê os rótulos ("Chianti 1998", "Barolo 1971", "Barolo 1961, rótulo azul"…): só uma bate com tudo (safra, uva e a velhinha). Esbarrar nas prateleiras faz as garrafas balançarem; uma quebrada vira mancha de vinho e o caseiro "escuta" (−30 s).
- Pistas para o esperto: a "cerimônia" no caderno da adega é "domingo: molho da Nonna, 1 copo do Barolo na panela".
- Mecânicas: scanner lê rótulo ❌, prateleira que balança ❌ (família dos vasos), tempo ✅.

**Visita 5 — o clube** (O Contador, para os Vittorio; antes da polícia, M, 4 min)
> Houve uma reunião de cúpula no Circolo Italiano. As duas famílias na mesma sala, pela primeira vez em trinta anos. Terminou mal. A polícia já está a caminho. Limpe o salão de jogos, o bar e a cozinha. E não toque nas fotos da parede.
- **Cômodos:** salão de jogos (mesas de baralho, a "cena"), bar, cozinha do clube, banheiros, pátio de bocha (área externa).
- Provas: manchas vermelhas na mesa de baralho e no chão, "cartuchos", vidro, cartas espalhadas, cadeiras viradas, um taco de bocha fora do lugar.
- Pistas para o esperto: nas fotos da parede (que o scanner lê: "Campeonato de bocha, 1989"), **dois meninos iguaizinhos** no colo de uma senhora; a "reunião" foi um **concurso de molho** (cartaz rasgado no bar: "…URSO DE MOL…").
- Mecânicas: igual à 1 + área externa ✅, scanner lê objetos de parede ❌.

**Visita 6 — o apartamento da Nonna** (A Sombra, para os Brusqueta; serviço, P, 5 min)
> O Patrão quer o cofre da família deles. Não é dinheiro. É um cartão. Está no apartamento da velha Nonna Assunta, fechado desde que ela se foi. Dentro de uma caixa de lata, no meio de outros papéis. Traga o original, com a letra dela. Ninguém mora lá. Mas o porteiro sobe a cada cinco minutos.
- **Cômodos:** sala com retratos e paninhos de crochê, cozinha de vó (panelas enormes), quarto, escritório pequeno (a escrivaninha e a caixa de lata), corredor, área de serviço (a saída).
- Poeira de anos (aspirar = o disfarce). O scanner lê os papéis ("Lista de compras", "Receita de tiramisù", "Molho, CÓPIA", "Molho, letra da Nonna").
- **O acidente:** ao limpar embaixo da escrivaninha, o robô aspira junto uma **foto antiga** caída ali; ela gruda no robô com o cartão e não sai (evento roteirizado). As duas coisas chegam à saída.
- No extrato, a Sombra: *"O Patrão viu a foto. Ficou calado a noite toda. Isso nunca aconteceu."*
- Mecânicas: item roteirizado que gruda junto ❌, scanner lê papel ❌.

**Visita 7 — o casamento** (O Contador, para os Vittorio; antes da polícia, G, 5 min)
> A filha do Don casou ontem. Lá pelas onze, o Patrão da outra família entrou no salão sem convite. Sozinho. Com uma foto na mão. Houve um silêncio, depois uma gritaria, depois uma coisa que eu não sei descrever. Os vizinhos chamaram a polícia por causa do barulho. Limpe o salão antes que eles cheguem. Eu preciso pensar.
- **Cômodos:** salão de festas (pista de dança, mesas redondas), cozinha do bufê, palco da banda, banheiros, jardim (área externa, arco de flores), estacionamento (a base).
- Provas: muito "sangue" (molho) na pista de dança, cacos de taça, confete, bolo no chão, "cartuchos" (rolhas), cadeiras viradas.
- Pistas para o esperto: duas **panelas grandes** no meio da pista, uma de molho e uma de massa, e **dois aventais** jogados juntos numa cadeira.
- Mecânicas: igual à 1 + área externa ✅.

**Visita 8 — a verdade** (os dois, finale, G, contra o relógio da inauguração)
> Aqui é o Vittorio. E o Enzo. Somos irmãos, e você foi a única pessoa que esteve dos dois lados da nossa guerra. Então você merece saber: nunca teve máfia. Eu tenho uma cantina de massa fresca, ele tem uma pizzaria. O "sangue" sempre foi molho. Os cartuchos, rolhas. A mercadoria, mozzarella. A garrafa e o cartão eram da Nonna. Brigamos trinta anos por uma receita que, no verso, dizia: "Para os meus dois meninos. Um faz a massa, o outro o molho. Sozinho, ninguém acerta." A foto que você levou sem querer fez o Enzo ir ao casamento, e lá a gente fez o molho junto, na frente de todo mundo. Agora abrimos a Trattoria Due Fratelli. A inauguração é hoje às oito, e a cozinha está um campo de batalha de tanto testar o molho. Pode vir, sem segredo?
> P.S.: o Contador e o Tico pedem desculpas pelo drama. Os dois disseram que foi o melhor ano da vida deles.
- **Cômodos (o primeiro restaurante que o jogador vê):** salão grande (mesas montadas), cozinha dupla (lado da massa, lado do molho), forno a lenha, adega, despensa, câmara fria, varanda (área externa), beco dos fundos.
- A última piada: o salão está igualzinho a uma "cena de máfia" (mesas viradas, manchas vermelhas, rolhas no chão), mas agora o jogador sabe que é molho.
- Recompensa: um prato com a receita da Nonna, e a foto dos dois meninos, pendurados na base.
- Mecânicas: tempo ✅, layout `restaurante` ❌, item de hub ❌.

---

### Arco 10 — A linha do terror: "A senhora da Rua das Corujas"
Terror leve, sem monstro e sem susto barato: passos, batidas na porta, madeira rangendo, porta batendo, luz piscando, apagão. O medo vira ternura no fim. Libera **depois de 10 contratos**. São **7 visitas à mesma casa**, espaçadas entre outros contratos (a próxima só libera depois de 2-3 contratos de outros clientes).

**A cliente: Dona Amélia Corujeira, Rua das Corujas, 13.** Os e-mails parecem de uma senhora comum, educada e exigente. **Ela é um fantasma, e o jogador não sabe.** Ela escreve sempre de **15 de março de 1936**, a noite do baile que ela ia dar e que nunca aconteceu (o jogo nunca diz como ela morreu; só que "a luz caiu e a música parou").
- **Pistas escondidas, cada vez mais fortes:** jeito de falar antigo ("Prezado senhor", "vossa mercê", "criado"); preços em **réis** ("20$000 réis"); o **gramofone**, o **geleiro** que passa às sete, o **bonde da linha 4** que "passa na porta" (essa linha não existe há décadas); **toda assinatura com a mesma data, 15 de março de 1936**; **pagamento "num envelope debaixo do capacho"** (é o que o cartão do contrato diz; na entrega, as moedas aparecem como réis antigos); calendários parados em março de 1936 e jornais amarelados pela casa.
- **Os e-mails ficam mais estranhos** ("o bonde não passou hoje"; "vossa mercê não come, não dorme e não fala; muito eficiente") e, nas visitas 5-7, viram **e-mails com falhas** (letras faltando, a data quebrada: "15 de m_rço de 19_6").
- **A ligação com a cidade: ela é a mãe da Dona Porcelana** (arco 3). A Dona Porcelana, de nome **Maria Amélia**, nasceu em 1935 e tinha um ano quando a mãe morreu; foi criada pelos avós em outra cidade. O **vaso azul de 1890** era da sala da casa 13; ela o comprou de volta num leilão, e foi por causa dele que começou a colecionar vasos. Pistas nos dois arcos (ver abaixo).

**A casa (a mesma nas 7 visitas):** um casarão antigo e rico, de móveis escuros e **assoalho de madeira que range**. Planta de labirinto:
- **térreo:** hall de entrada → sala de visitas (gramofone, poltronas, um **pedestal vazio** onde ficava um vaso) → corredorzinho → cozinha (geladeira de gelo, fogão a lenha) → outro corredor que **dá a volta e sai de novo no hall** → quarto de hóspedes, com banheiro e lavabo;
- **escada** para o **andar de cima:** corredor, quarto da menina (berço, móbile), banheiro de cima e, no fim, **o quarto dela**, sempre trancado;
- **portas que não fazem sentido:** uma que abre para uma parede; uma na cozinha que sai no hall; uma portinha embaixo da escada que nunca abre, em nenhuma visita.
- A base fica sempre no hall, ao lado da porta da rua.

**Como o arco funciona:**
- Cada visita pede **um cômodo novo**, mais para dentro da casa; as outras portas continuam **trancadas**. Uma porta nova destranca a cada visita.
- Os cômodos limpos antes **estão um pouco sujos de novo** (poeira, pegadinhas que ninguém deixou, uma xícara fora do lugar). Limpar de novo **dá bônus**; não limpar não tira nada.
- As estranhezas **crescem** de visita em visita: passos → batidas → madeira rangendo → porta batendo → luz piscando → apagão curto → rádio só com estática.

**Visita 1 — o hall**
> Prezado senhor. Disseram-me na confeitaria que vossa mercê presta serviços de limpeza com muito asseio. Por ora, peço apenas o hall de entrada: as visitas reparam primeiro nele. As outras portas ficam fechadas; a casa é grande e eu prefiro ir aos poucos. Pago 20$000 réis, num envelope debaixo do capacho.
> Atenciosamente, Amélia Corujeira. Rua das Corujas, 13. 15 de março de 1936.
- **Cômodos abertos:** só o hall (piso de tacos, um tapete persa, cabideiro, espelho grande, a escada com um cordão de veludo fechando a passagem).
- **Na saída:** passos no andar de cima. Três **batidas na porta da rua**. O robô vai até a porta: não há ninguém. Depois ele sai.
- Mecânicas: casa que guarda o estado entre visitas ❌, portas trancadas que destrancam por visita ❌, passos e batidas (áudio + gatilho) ❌, pagamento como envelope e réis ❌.

**Visita 2 — a sala de visitas**
> Prezado senhor. O hall ficou impecável. Agora a sala de visitas, onde fica o gramofone. Não mexa nos discos, por favor; são da minha pequena Maria Amélia, que ainda nem anda e já gosta de valsa. Reparei que o vaso azul da sala sumiu do pedestal. Que estranho. Era de 1890.
> Amélia Corujeira. 15 de março de 1936.
- **Cômodos:** sala de visitas (nova) + hall (sujinho de novo: bônus).
- Estranhezas: o assoalho **range** atrás do robô quando ele para; uma porta do corredor **bate** sozinha.
- Pista: o **pedestal vazio** com a marca redonda de um vaso; o scanner diz "marca de vaso, base de 20 cm".

**Visita 3 — a cozinha**
> Prezado senhor. Hoje, a cozinha. O geleiro deixou a barra de gelo às sete, como sempre, e o leiteiro não veio. O bonde da linha 4 também não passou. A cidade anda muito quieta. Vossa mercê é muito eficiente: não come, não dorme, não fala. Os criados de hoje em dia não são assim.
> Amélia Corujeira. 15 de março de 1936.
- **Cômodos:** corredorzinho + cozinha (novos), sala e hall (sujinhos: bônus).
- Estranhezas: a **luz pisca** na cozinha; a geladeira tem uma barra de gelo que não derrete; a porta da cozinha que "sai no hall" está aberta pela primeira vez.

**Visita 4 — o corredor da volta e o lavabo**
> Prezado senhor. Desta vez o corredor dos fundos e o lavabo. Peço desculpas se a casa parecer maior do que da última vez. Às vezes ela parece. Se a luz cair, não se assuste: ela sempre volta.
> Amélia Corujeira. 15 de março de 1936.
- **Cômodos:** o corredor que dá a volta até o hall + quarto de hóspedes (só de passagem, trancado o banheiro) + lavabo (novos); os anteriores sujinhos.
- Estranhezas: um **apagão curto** (dois segundos de preto, a luz volta); passos no andar de cima, correndo; a porta que abre para uma parede.
- Mecânicas: apagão curto roteirizado ❌, luz piscando ❌.

**Visita 5 — o banheiro de hóspedes** (os e-mails começam a falhar)
> Prez_do senh_r. O banh_iro do quarto de hósp_des. Ouvi dizer que o rádio não pega mais nesta rua. Eu não tenho rádio, tenho gramofone.
> Amélia Corujeira. 15 de m_rço de 1936.
- **Cômodos:** banheiro de hóspedes (novo); os anteriores sujinhos.
- Estranhezas: o **rádio do robô chia e morre**; trocar de estação não adianta, só estática; bem baixinho, no meio da estática, uma valsa antiga. Volta ao normal quando o robô sai da casa.
- Mecânicas: evento de estática no rádio ❌.

**Visita 6 — o andar de cima** (a revelação)
> pr_zado s_nhor. a esc_da. o quarto da m_nina. o banh_iro de cima.
> a porta do f_m ainda n_o. q_ase.
> 15 de m_rço de 19_6
- **Cômodos:** o cordão de veludo da escada sumiu: escada + corredor de cima + quarto da menina + banheiro de cima (novos); os de baixo sujinhos. A porta do fim do corredor de cima, **o quarto dela**, continua trancada.
- Estranhezas: **portas batendo em sequência** pelo corredor; passos que vêm de dentro do quarto trancado; o móbile do berço gira sozinho.
- Pista: no quarto da menina, uma foto de um bebê com um vaso azul ao fundo e escrito atrás: "Maria Amélia, 1 aninho".
- **Na entrega, um segundo e-mail, de hoje:** *"Olá! Dulce Sobrado, da Imobiliária Lar Doce Lar. A vizinhança diz que alguém anda entrando na casa 13 da Rua das Corujas. Essa casa está fechada desde 1936! A dona morreu na noite de um baile, e nunca ninguém conseguiu vender. Foi você?"*
- Mecânicas: escada e segundo andar + animação de subir degrau ❌, e-mail com falhas ❌, dois e-mails no mesmo contrato ❌.

**Visita 7 — o quarto dela** (finale)
> Prezado senhor Vivicobô. Agora eu sei o que vossa mercê é, e sei o que eu sou. Hoje a casa toda fica aberta, menos a última porta. Quando tudo estiver limpo, ela abre. É só o meu quarto que eu quero pronto. O resto, a casa desfaz sozinha. Sempre desfez.
> Amélia Corujeira. 15 de março de 1936.
1. **A casa toda aberta**, todos os cômodos um pouco sujos de novo; a faxina é longa, com madeira rangendo e passos o tempo todo.
2. **Com tudo limpo**, ouve-se a fechadura do fim do corredor de cima **destrancar** e a porta **ranger** devagar. Objetivo no topo: **"Limpe o último quarto."**
3. **O quarto dela:** penteadeira, cama com dossel, o vestido do baile no cabide, um porta-retrato virado para baixo. Limpar. O robô aspira, junto com a poeira, uma **carta** caída atrás da penteadeira (gruda no robô, evento roteirizado): *"Para a minha Maria Amélia, quando ela for grande."*
4. **O apagão:** ao cruzar a porta para sair, **BAM**: tudo preto. Acende a **luz de emergência do visor** (vermelha, fraca); depois a **lanterna**. Objetivo: "Volte para a base."
5. **A volta no labirinto:** a casa está como está **hoje**: **abandonada há noventa anos**, imunda, teias, lençóis nos móveis. A mesma planta, só que no escuro, com as portas que não fazem sentido todas abertas (inclusive a portinha embaixo da escada, que agora dá no hall).
6. **Sem penalidade:** a casa suja na volta não conta. Na entrega, o extrato mostra só o que ela pediu: **"O quarto dela: ✓"**, pago inteiro, com o bônus de todos os cômodos limpos antes do apagão.
- Último e-mail, sem nenhuma falha e **sem data**: *"Obrigada. O meu quarto está pronto, e eu também. Entregue a carta, por favor. Vossa mercê sabe para quem. — A."*
- **A carta vai para a Dona Porcelana** sozinha (ela vira um achado entregue automaticamente na base, e o próximo e-mail é dela): *"Recebi uma carta da minha mãe. Escrita em 1936, para mim, 'quando eu fosse grande'. Eu tenho noventa e um anos e chorei como uma menina. Disseram que foi você quem achou. Obrigada. Vou levar o vaso azul de volta para a casa 13. É lá que ele mora."*
- Recompensa: o **gramofone** na base, que toca a valsa; o envelope debaixo do capacho com réis (colecionável).
- Mecânicas: porta que destranca e range ao fim da faxina ❌, objetivo novo no meio da fase ❌, apagão roteirizado na porta ❌, luz de emergência do visor ❌ (visor ✅), troca para a "casa de hoje" (mesma planta, conjunto abandonado) no meio da fase ❌, **extrato que conta só o cômodo pedido depois do apagão (sem penalidade)** ❌, item roteirizado que gruda (a carta) ❌, e-mail de outro cliente disparado pelo fim do arco ❌.

**Outras missões no escuro** (não são da Dona Amélia): "A bola do Theo" (abaixo) e o Seu Benjamim (arco 11) usam a lanterna e o achado no escuro. O **fusível + quadro de luz** (base desligada até religar, luzes acendendo cômodo a cômodo) fica para o Seu Benjamim (a casa dele está sem luz há quarenta anos) e para outros contratos de casa abandonada.

### Missão no escuro avulsa — "A bola do Theo" (cliente: um menino de 8 anos)
Uma missão curta e independente da Dona Amélia, na mesma linha do escuro (pode vir antes da visita 1 dela, como primeiro contato com a lanterna, ou entre as visitas 2 e 3).

> Oi Vivicobô!!! Meu nome é Theo, tenho 8 anos e meio. Eu ganhei uma bola nova do meu pai ontem, de couro, branca com estrela azul. Aí eu chutei ela e ela foi parar na casa abandonada do lado da minha e quebrou o vidro da janela de cima. Meu pai vai ficar MUITO bravo se eu perder ela no primeiro dia. Eu não posso entrar lá porque é escuro e tem barulho. Você pode pegar? Eu te pago com o meu cofrinho (tem 14 moedas e um botão).
> P.S.: não conta pro meu pai.
- **Cômodos:** casa abandonada de **dois andares**: térreo (hall, sala, cozinha, despensa) e, pela **escada**, o andar de cima (corredor, 2 quartos, banheiro, o quarto com a janela quebrada). A base fica do lado de fora, junto ao buraco no muro do Theo.
- Escuro, teias e poeira grossa; só a lanterna. A bola **não** está onde a janela quebrou: rolou pelo corredor e desceu metade da escada.
- **Sustos roteirizados (inofensivos):** baratas ou ratinhos que **cruzam o cone da lanterna** de um cômodo para outro e somem fora da luz; um ratinho que corre na frente do robô na escada; uma cortina que balança com o vento da janela quebrada. Ninguém ataca; o visor do robô faz cara de susto e depois de alívio.
- **Achar:** a bola entre outras bolas velhas da casa (uma murcha, uma de tênis, uma de borracha de cachorro); o scanner lê "bola de couro, branca, estrela azul, nova".
- **Levar:** rebocar a bola com a sucção (ela rola atrás do robô), descer a escada com ela e deixar na zona de entrega, no buraco do muro. Vidro quebrado no chão do quarto de cima conta como bônus de limpeza ("pra ninguém se cortar").
- **Pagamento:** o cofrinho do Theo (14 moedas e um botão) aparece no extrato; o valor real é normal. E-mail final: *"VOCÊ É O MELHOR ROBÔ DO MUNDO. Meu pai nem percebeu. P.S.: o vidro eu contei. Fiquei de castigo, mas foi justo."*
- **Volta (opcional):** o Theo pode reaparecer em outra visita com outro objeto que caiu na mesma casa (a pipa no telhado do sótão, o tênis do irmão), sempre com um susto novo.
- Mecânicas: **escada e segundo andar + animação do robô subindo e descendo degrau** ❌; **bichinhos roteirizados que cruzam o cone da lanterna** ❌ (gatilho por posição + animação curta, somem fora da luz); **rebocar a bola com a sucção** 🟡 (puxar com sucção decidido); lanterna ✅; cortina que balança ❌ (cenário); cofrinho no extrato ❌ (só texto).

---

### Arco 11 — Seu Benjamim: "A casa da infância" (achados no escuro)
Senhor de oitenta anos que voltou à cidade. A casa da família, na Estrada Velha, está fechada há quarenta anos e **sem luz**. Ele quer recuperar objetos da infância. É o arco da **lanterna**: libera **quando o jogador compra a lanterna**, que começa fraca e piscando e melhora a cada visita (e na Oficina).
- **Esquecido de propósito:** além do objeto da infância, todo e-mail dele tem um P.S. de algo que ele perdeu hoje, sempre engraçado: *"P.S.: perdi meus óculos. Ah, não. Estão na minha cabeça."* / *"P.S.: perdi a dentadura. Achei. Não pergunte onde."* Às vezes vira um segundo achado (a bengala, a carteira); às vezes é só piada.

**Visita 1 — a chave do sótão**
> Boa tarde. A casa onde eu cresci está fechada há quarenta anos e não tem luz. Eu já não consigo subir aquelas escadas. Deixei uma chave lá quando era menino, uma chave de ferro pequena, com um laço de fita vermelha. Se achar, deixe do lado da porta. Leve uma lanterna. Boa sorte, meu jovem.
- `abandonada` + `noite` + `achados`: teias, poeira grossa, 3-4 chaves parecidas (fita azul, sem fita, de cobre).
- Lanterna nível 1: fraca, cone curto, **pisca** de vez em quando (alguns décimos de segundo apagada).
- Antes de procurar: o **fusível** bom está numa caixa na garagem e o **quadro de luz** na cozinha; até religar, a base fica desligada (sem ferramentas, só aspirador e lanterna).
- Mecânicas: lanterna ✅, níveis/piscar ❌, achados 🟡, teias ✅ (secador).

**Visita 2 — a medalha do pai**
> A chave abriu o sótão. Lá em cima tem o baú do meu pai. A medalha dele não estava no baú: ele vivia tirando ela e esquecendo em algum lugar. Dourada, com uma fita verde e amarela.
- Sótão novo (abre com a chave) + casa. Iscas: medalhas com fitas de outras cores, moedas.
- Lanterna nível 2 (se comprada): cone maior, quase não pisca.
- Mecânicas: cômodo que abre por item da visita anterior ❌ (bandeira do arco).

**Visita 3 — a caixa de música**
> Minha irmã Rosa tinha uma caixa de música que tocava uma valsa. Ela diz que escondeu num lugar "que só criança acha". Rosa tem 84 anos e não lembra onde. Talvez você escute.
- A caixa toca baixinho de algum lugar: achar **pelo som** (fica mais alto perto). Iscas: caixas parecidas, mudas.
- Mecânicas: som posicional como pista ❌ (áudio).

**Visita 4 — a luz volta** (finale)
> Consegui religar a luz! A família vai se reunir na casa pela primeira vez em quarenta anos, no domingo. Rosa, os netos, os bisnetos. Preciso dela limpa como no tempo da minha mãe. E, se puder, tem uma última coisa: a foto da família, a de moldura oval. Ela nunca foi achada.
- Casa inteira, com luz (primeira vez visível de verdade), tapetes, encerar como bônus.
- A foto oval é achada atrás de um móvel, só visível de um ângulo. Na entrega, a foto aparece numa cena curta da família.
- Mecânicas: achados 🟡, cena de fim de arco ❌ (opcional).

---

## Achados e perdidos espalhados pela cidade
O modificador `achados` deixa de ser só sorteio: estas visitas têm um achado **fixo, que sai da história** (P.S. do e-mail + iscas parecidas). O Seu Benjamim continua sendo o arco principal de achados (no escuro, com a lanterna).

| Arco | Visita | O que se perdeu | Iscas |
|---|---|---|---|
| 1 Caio Pincel | 4 — o ateliê | pincel da sorte, cabo verde mordido | pincéis de outras cores |
| 2 Seu Orlando | 4 — a passadeira sem fim | lupa de madrepérola do pai | lupas de plástico e madeira |
| 3 Dona Porcelana | 1 — a sala dos vasos | tampa azul com dragão | tampas com flor, pássaro, branca |
| 4 Seu Dominguinhos | 2 — o neto | peça seis-seis (a carroça) | outras peças soltas |
| 5 Seu Benedito | 3 — a florista | anel de noivado de prata com flor amarela | anéis parecidos |
| 6 Família Ribeiro | 2 — o quintal | chave do carro e um tênis (a Bolota escondeu) | chave de casa, tênis de outra cor |
| 7 República | 1 — a festa | controle da TV com o volume quebrado | outros controles, celular velho |
| 9 As Famílias | 2, 3, 4, 6 — os "serviços" | caixas com selo, lote 77, Barolo 1961, cartão da receita | selos, caixas, rótulos e papéis parecidos (o scanner lê) |
| 8 Detetive Faro | 3 e 4 — o cais e o esconderijo | a coleira do Bigode; os objetos roubados para devolver | colheres, coleiras, bijuterias |
| 11 Seu Benjamim | todas | objetos da infância + o que perdeu hoje | por visita |

Mecânica: o modificador `achados` ✅ (lógica) aceita um item FORÇADO pelo episódio (`"lost": {"kind": &"pincel", ...}`) ❌; tipos novos de item ❌ (hoje `LOST_KINDS` tem anel, chave, brinco, botão): pincel, lupa, tampa, peça de dominó, controle, tênis, caderneta, chave de carro; zona de entrega 🟡.

## 3. Mecânicas que as histórias pedem (para a coordenação)

| Mecânica | Status | Arcos | Observação |
|---|---|---|---|
| Ordem fixa de episódios por visita (em vez de sorteio) | ❌ | 2, todos | Só dados: ver forma abaixo |
| Bandeiras de resultado por cliente e entre arcos | ❌ | 3, 8, 9, 10, 11 | Guardar no save junto do `past_client` |
| Casa compartilhada entre arcos (mesma seed/estilo) | ❌ | 3↔8, 7↔9 | `house_ref` no episódio |
| Lanterna com níveis e piscar | 🟡 lanterna ✅, níveis ❌ | 10, 11, `noite` | Oficina já lista "níveis da lanterna" |
| Porta trancada que abre + objetivo novo no meio da fase | ❌ | 10 | Precisa da arquitetura (evento de fase) |
| Apagão (luz da casa some) + volta pra base | ❌ | 10 | Reaproveita o modo `noite` ligado no meio |
| Sons de evento e som posicional como pista | ❌ | 10, 11 | Áudio |
| Pergunta na entrega estilo detetive (arma / cômodo / suspeito) | ❌ | só a linha "Casos policiais" (Divisão Lupa) | Fora dessa linha nenhum arco tem pergunta de culpado |
| Pagamento só por prova + contagem da polícia | ❌ | 9 | Já em "Contratos novos" C |
| Mesas/vasos que balançam (por batida ou por pulso externo) | ❌ | 3 | Pulso de "britadeira" na visita 3 |
| Perdão de dívida por nota | ❌ | 3 | Regra pequena na Economy |
| Cacos já quebrados como sujeira inicial | ❌ | 3, 8 | |
| Labirinto de dominó, cascata, alvo variável, derrubar de propósito | ❌ | 4 | |
| Bolinhas de gude que rolam | ❌ | 4 | Opcional |
| Telas/obstáculos frágeis do ateliê, baldes que tombam | ❌ | 1 | Família "frágil" dos vasos |
| Zona proibida (cercadinho) | ❌ | 6 | |
| Zona de entrega dos achados | 🟡 | 1-9, 11 | Lógica pronta, falta a área |
| Achado fixo por episódio + tipos novos de item perdido | ❌ | 1-7, 9, 11 | Ver "Achados e perdidos espalhados" |
| Sujeiras novas: pólen, papéis, poças com espuma, pegadas coloridas, purpurina | ❌ | 1, 5, 6, 7 | Quase todas variações de tipos existentes |
| Carta que gruda no robô no quarto dela e vira e-mail de outro cliente (a Dona Porcelana) | ❌ | 10, 3 | Item roteirizado + gatilho de e-mail |
| E-mail com falhas (letras faltando, data quebrada, remetente "???"), dois e-mails no mesmo contrato, pagamento "envelope debaixo do capacho" em réis | ❌ | 10 | UI do cartão do contrato e do extrato |
| Terror roteirizado: passos, batidas na porta, madeira rangendo, porta batendo, luz piscando, apagão curto, estática no rádio, móbile girando, porta que destranca e range | ❌ (rádio e visor ✅) | 10 | Eventos por visita, crescendo; áudio + gatilhos |
| Casa que guarda o estado entre visitas: mesma planta, portas trancadas que destrancam uma por visita, cômodos já limpos que voltam um pouco sujos (limpar de novo = bônus) | ❌ | 10 | |
| Apagão final + troca para a "casa de hoje" (mesma planta, abandonada) e **extrato sem penalidade**: conta só o cômodo pedido | ❌ | 10 | |
| Fusível + quadro de luz; base desligada até religar; luzes acendendo cômodo a cômodo | ❌ (carregar dos achados 🟡) | 11 | Missão no escuro do Seu Benjamim e de casas abandonadas |
| Planta de labirinto com portas sem sentido (porta para a parede, corredor que dá a volta) | ❌ | 10 | HouseGen ou fase feita à mão |
| Escada e segundo andar + animação do robô subindo/descendo degrau | ❌ | 10 (a bola do Theo) | Também serve para sobrados e casarões |
| Bichinhos roteirizados (baratas, ratinhos) que cruzam o cone da lanterna e somem fora da luz | ❌ | 10 | Sustos inofensivos; gatilho por posição |
| Scanner lê o nome de um item (rótulo, pote, cartão) | ❌ (scanner ✅) | 9 | Uma frase por item no cartão do scan |
| Pegar um item e levar até uma saída; trocar item (soltar um, pegar outro) | ❌ (carregar dos achados 🟡) | 9 | Mesma lógica dos achados, outro destino |
| Meta de disfarce (limpar X% antes de sair) + tempo | ❌ (tempo ✅) | 9 | |
| Item roteirizado que gruda junto (a foto) | ❌ | 9 | |
| Tipo novo `caso_detetive`: limpar + pistas lidas pelo scanner + resposta da detetive no extrato, **sem pergunta na entrega** | ❌ | 8 | O `cena_crime` atual (minigame da arma, `WEAPONS`) passa a ser só da linha "Casos policiais" |
| Layouts novos no HouseGen: armazém do cais, clube social, salão de festas, casa de campo com adega e, só no fim, `restaurante` (salão, cozinha dupla, forno, adega, despensa, câmara fria, beco) | ❌ | 9 (e o restaurante do Chef na v2) | Lista de cômodos por visita no arco 9 |
| **Opção de novo jogo "Casos policiais"** (liga/desliga a sequência da Divisão Lupa) + flag `adulto` no contrato | ❌ | Lupa | Desligada: esses contratos nunca aparecem; o resto do jogo é completo sem eles |
| Itens de história no hub (quadro, vasinho, pelúcia, foto) | ❌ | 1, 3, 6, 11 | Combina com "decorar o hub" |

---

## 4. Forma dos dados proposta (para o `ContractCatalog`, sem editar ainda)

Uma tabela `ARCS` que o código lê. O `past_client` ganha `arc` e `flags`; `visits` continua sendo o índice do episódio.

```gdscript
## Story arcs of returning clients: the visit index (past_client.visits) picks the episode, in order.
const ARCS := {
	&"orlando": {
		"household": &"colecionador", "client": "Seu Orlando", "district": &"hortensias", "style": &"classica",
		"unlock": {},                              # or {"arc": &"faro", "visits": 2} / {"tool": &"thinner"}
		"episodes": [
			{"id": &"primeira", "type": &"colecao_tapetes", "size": "M",
			 "email": "...", "ps": "",               # pt-BR; ps optional
			 "dirt": [], "mods": [], "rooms": {},    # forced dirt/modifiers/rooms (merged over the household's)
			 "params": {"rug_episode": &"primeira"}, # type-specific knobs (stage, domino target, tables, lost items...)
			 "sets_flags": [], "needs": []},         # flags set on delivery; mechanics this episode needs (for gating)
			{"id": &"passadeira", "type": &"colecao_tapetes", "params": {"rug_episode": &"exotica", "runner": {"screens": 3, "width_robots": [1.5, 2.0], "rooms": [&"sala", &"corredor", &"cozinha", &"banheiro"]}}, "email": "..."},
		],
		"after_last": "repeat_random",             # once the arc ends: reroll random episodes, or "retire"
	},
	&"faro": {
		"episodes": [
			{"id": &"vaso_azul", "type": &"caso_detetive", "house_ref": {"arc": &"porcelana", "episode": &"vaso_roubado"},
			 "clues": [{"id": &"pata_tampo", "note": "Marca de pata no tampo vazio"}],
			 "replies": [                            # the kid's 'deduction' in the statement; first match wins
				{"if": {"clues_found": 0}, "email": "Nenhuma pista? O bandido é bom. Ou você estava com sono."},
				{"email": "Ele entrou pela porta do gato..."}]},
		],
	},
	# a flag may also gate a whole episode: {"if": {"setting": &"casos_policiais"}} for the optional adult line
}
```

- **past_client:** `{"arc": &"orlando", "household", "client", "style", "visits", "flags": {}}`; o `next_past_client()` copia `arc` e soma as bandeiras novas.
- **Bandeiras globais do save:** `story_flags: Dictionary` (ex.: `vittorio_armazem_limpo`, `porcelana_divida_perdoada`, `benjamim_chave`), escritas na entrega a partir do resultado (estrelas, provas deixadas, vaso quebrado, item certo).
- **`house_ref`:** um episódio pode dizer `"house_ref": {"arc": &"porcelana", "episode": &"vaso_roubado"}` para usar a mesma seed e estilo da casa de outro arco.
- **`needs`:** lista de mecânicas (ids da tabela da seção 3). Enquanto uma não existir, o episódio não aparece no terminal (o arco espera, não quebra).
- **Contratos aleatórios continuam:** os arcos são a camada de história por cima; clientes genéricos seguem sorteados como hoje.

---

## 5. Em aberto para o Matheus
Nada em aberto por enquanto.
