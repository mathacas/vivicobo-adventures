# Vivicobô Adventures — lore e histórias dos contratos

Bíblia da história: o mundo, os clientes que voltam e o que muda a cada visita. Tudo aqui é proposta para o Matheus aprovar ou trocar.
Legenda das mecânicas: ✅ já existe no jogo · 🟡 existe em parte (só lógica, ou falta a fase) · ❌ não existe ainda (pedido para a coordenação).

---

## 1. O mundo em resumo

**Quem é o Vivico.** O Vivico é um robô aspirador: redondinho, com dois olhinhos de LED no visor, caprichoso e muito orgulhoso de um chão brilhando. Ele tem um serviço de faxina que funciona numa garagem, com estação de recarga, terminal de contratos e bancada. O anúncio no jornal diz: *"Vivicobô: faxina com capricho, sem fazer perguntas"*.
- **Origem (proposta):** um aspirador de loja que saiu da caixa com personalidade demais para uma casa só. Depois de limpar a casa do dono em dez minutos, foi limpar a do vizinho, e depois a do outro. O dono, sem saber o que fazer com ele, emprestou a garagem e mandou imprimir os cartões. Nada além disso: ele é um robô, e é isso que ele ama ser.
- Ele não fala. Ele **pensa alto** (balões das dicas do robô) e reage com o visor. Os clientes falam muito, por e-mail.

**A cidade: Arraial do Cisco** (nome provisório: "cisco" é aquele grãozinho de poeira, e "arraial" dá o ar de cidade pequena do interior; outras opções na seção 5). Uma cidadezinha de interior, com padaria, jornal (*Gazeta do Cisco*), mural do prédio e vizinho fofoqueiro: é por aí que chegam os contratos (as aberturas dos e-mails já usam isso). Os bairros dão cara às casas:

| Bairro | Clima | Quem mora | Estilos de casa |
|---|---|---|---|
| **Centro** | padaria, praça, delegacia, a garagem do Vivico | solteiros, casais, a Delegada Ivone | moderna, clássica |
| **Jardim das Hortênsias** | casas antigas com jardim, cheiro de bolo | avós, Dona Porcelana, Seu Orlando | portuguesa, clássica, barroca |
| **Vila das Tintas** | kitnets, muro grafitado, feirinha | o artista no começo, a república de estudantes | hippie, moderna |
| **Alto da Colina** | casarões com vista | o artista famoso, Seu Dominguinhos | moderna, barroca |
| **Porto Velho** | cais, neblina, cantinas italianas, luz de poste | a "família" Vittorio, os casos noir | gótica, clássica |
| **Rua das Corujas** | rua sem saída, árvores torcidas, um poste que pisca | a casa nº 13 (terror leve) | gótica |
| **Estrada Velha** | sítios, mato alto, casas fechadas | a casa abandonada do Seu Benjamim, o celeiro (futuro) | rústica |
| **Beira-Mar** | casas de praia, areia em tudo | famílias de férias | praia |

**Tom.** Aconchegante e engraçado em primeiro lugar. Cada cliente é um pouco exagerado e muito humano. O suspense entra em poucos arcos, sempre cartunesco:
- crime = noir de cinema (neblina, chapéu, frases secas), **nunca sangue nem gore**: as "manchas vermelhas" acabam sendo molho de tomate;
- terror = barulho, luz que apaga e porta que range, **nunca susto barato nem monstro**: o medo vira ternura no fim.
- As histórias se cruzam (o ladrão do caso noir rouba um vaso da Dona Porcelana; o Contador da máfia aparece na festa da república). Quem joga tudo percebe uma cidade viva.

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
| 8 | Delegada Ivone — "O Gato de Botas" | Porto Velho | `cena_crime` | 4 | noir |
| 9 | O Contador / Don Vittorio — "Antes da polícia" | Porto Velho | `antes_da_policia` | 4 | noir, lado B |
| 10 | Dona Eulália — Rua das Corujas, 13 | Rua das Corujas | `padrao` → evento | 4 | terror leve |
| 11 | Seu Benjamim — a casa da infância | Estrada Velha | `abandonada` + `achados` + `noite` | 4 | mistério, emoção |

Os arcos 8 e 9 se cruzam (mesmas casas, lados opostos). O arco 10 termina com o Vivico salvando outro robô.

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
Viúvo, educadíssimo, compra tapete como quem coleciona selo. Hoje os episódios são sorteados; a proposta é **ordená-los como história**: cada compra tem um motivo.

**Visita 1 — primeira** (já existe)
> Sou colecionador de tapetes. Talvez um pouco demais: já não sobra chão sem tapete aqui em casa. Lave TODOS, por favor. Cada um tem nome. O persa redondo se chama Gilberto.
- Tapetes variados; tarefa por tapete. Mecânicas: tapetes ✅, thinner estraga ✅.

**Visita 2 — mais**
> Lembra de mim? Fui a uma feira de artesanato "só pra olhar". Voltei com cinco tapetes novos e um gato emprestado da vizinha que se recusa a sair do felpudo.
- Mais 5-8 tapetes + `pelo` de gato no felpudo (o gato da vizinha). Mecânicas: ✅.

**Visita 3 — nova coleção**
> Minha neta Júlia veio passar as férias e decidiu que eu precisava de "tapetes para as bonecas". Agora tenho quatorze tapetinhos do tamanho de um biscoito. Ela fiscaliza a limpeza, então capricha.
- Muitos tapetinhos minúsculos; modificador `capricho` (Exigente) forçado — a neta dá a nota. Mecânicas: ✅.

**Visita 4 — exótica**
> Arrematei uma coleção num leilão. O leiloeiro disse que o tapete comprido "dá a volta na sala". Ele estava sendo modesto: deu a volta na sala, entrou na cozinha e saiu pela janela. Traz uma lupa pros outros.
- Passadeira serpente + minúsculos. Mecânicas: serpente/zigue-zague 🟡 (sessão tapete fazendo).

**Visita 5 — gigante** (finale)
> Fiz a compra da minha vida: um tapete GIGANTE que cobre a sala inteira. Doei todos os outros pra Júlia abrir uma loja de tapetinhos. Só ficou o Gilberto, claro. Vai ter festa de inauguração da loja aqui em casa, e você é convidado.
- Um tapete de 4,5 m + Gilberto. Na entrega: cena curta da festa (opcional). Mecânicas: ✅ + cena de festa ❌ (opcional).

---

### Arco 3 — Dona Porcelana: "Cada vaso tem uma história (e um preço)"
Senhora elegante, coleciona vasos há quarenta anos, cobra cada caco. É o arco de tensão leve: tudo balança.

**Visita 1 — a sala dos vasos**
> Coleciono vasos há quarenta anos. Cada um tem uma história, e cada um tem um preço. A sala está empoeirada porque eu não deixo ninguém entrar lá. Você vai ser o primeiro. Não me faça arrepender.
- Sujeira: `po_grosso`; mesas estáveis em maioria. Tarefa "Não quebrar nenhum vaso".
- Mecânicas: mesas/vasos/queda roteirizada ❌, dívida 🟡 (lógica pronta), cacos como sujeira ❌.

**Visita 2 — o vaso roubado** (cruza com o arco 8)
> Entraram aqui ontem à noite e levaram o meu vaso azul de 1890! A polícia já veio, revirou tudo e deixou pegadas de bota no meu tapete de entrada. Limpe, por favor. E se achar alguma pista, me conte.
- Sujeira: `pegadas_bota`, `po_digital` (a perícia passou aqui), um vaso caído e quebrado pelo ladrão (cacos já no chão).
- Twist: o tampo vazio onde ficava o vaso azul tem uma marca de pata de gato — a primeira pista do arco 8.
- Mecânicas: igual + cacos pré-quebrados ❌.

**Visita 3 — o terremotinho** (obra do vizinho)
> O vizinho está reformando a casa e a britadeira começa às nove. Os vasos dançam a cada batida. Preciso da sala limpa ANTES das nove. Rápido e com cuidado. As duas coisas.
- Tempo + as mesas balançam sozinhas de tempos em tempos (pulso de "britadeira").
- Mecânicas: tempo ✅, balanço periódico das mesas ❌ (mesmo sistema da batida, outra fonte).

**Visita 4 — a exposição** (finale)
> O vaso azul voltou! A delegada Ivone achou ele. Vou fazer uma exposição da coleção inteira aqui em casa no sábado. Se você estiver me devendo alguma coisa, esquecemos tudo se a sala ficar perfeita.
- Mesas no máximo de instabilidade, vasos novos (o vaso azul no centro, num pedestal).
- Recompensa: **perdão da dívida** com 5 estrelas. Se nunca deveu: um vasinho de presente pro hub.
- Mecânicas: perdão de dívida por nota ❌ (regra pequena na Economy), item de hub ❌.

---

### Arco 4 — Seu Dominguinhos: "O recorde"
Campeão aposentado de dominó, competitivo e dramático. A rival, **Dona Pedrita**, mora em frente.

**Visita 1 — o recorde na casa**
> Sou campeão de dominó e montei meu recorde pela casa inteira. Inteira mesmo. Só que eu fiz um bolo pra comemorar e a cozinha explodiu. Limpe a cozinha. Pra chegar lá, passe pelo dominó. Se derrubar UMA peça, cai tudo. Sem pressão!
- Sujeira: só a cozinha (`migalhas`, `louca`, farinha). Mecânicas: labirinto ❌, cascata ❌, esbarrão ❌, modo precisão ✅?.

**Visita 2 — o neto**
> Meu neto Pedrinho dormiu aqui e acordou cedo. Ele não derrubou o dominó (ainda bem!), mas fez um café da manhã de chocolate em pó no banheiro. Não me pergunte. O banheiro é no fim do corredor.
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
- `festa` (chiclete, confete → thinner), `salgadinho`, `louca`. Mecânicas: ✅.

**Visita 2 — semana de provas**
> Semana de provas. Ninguém dormiu, ninguém limpou. A casa é 30% papel e 70% copo de café. Por favor.
- Papéis no chão (aspirar, novo item leve), manchas de café (sabão). Mecânicas: papéis ❌ (como `roupas`).

**Visita 3 — a festa à fantasia** (cruza com o arco 9)
> Festa à fantasia. Um cara vestido de mafioso apareceu sem convite, pagou pizza pra todo mundo e foi embora sem falar nada. Deixou um cartão: "O Contador". Enfim. A pizza está no teto.
- `festa`, molho de tomate (`mancha_vermelha` da versão boa), purpurina. Mecânicas: ✅ (+ purpurina ❌ opcional).

**Visita 4 — a formatura** (finale)
> Nos formamos! (Todos. Inacreditável.) Vamos devolver a casa e o dono quer ver ela como no primeiro dia. Muito obrigado por esses anos, Vivicobô. Você foi o quinto morador.
- Tipo `mudanca`: casa vazia, caixas, fita no chão. Mecânicas: ✅.

---

### Arco 8 — Delegada Ivone: "O Gato de Botas" (noir, cena do crime)
Delegada cansada, de sobretudo, fala como narradora de filme antigo. Persegue um ladrão de objetos raros que deixa pegadas de bota… e marcas de pata. O "crime" de cada casa é um furto; não há vítimas, só coisas sumidas e bagunça da perícia.

**Visita 1 — o caso do castiçal**
> Aqui é da delegacia. Me disseram que você é o melhor do ramo… e eu preciso do melhor. Roubaram uma casa no Porto Velho ontem à noite. A perícia já foi. Deixe tudo brilhando e mantenha os olhos abertos: na entrega quero saber o que você viu.
- `cena_crime`: pegadas de bota, pó de digital, contorno de giz (do objeto roubado), fita. Minigame "qual foi a arma/objeto".
- Mecânicas: objetos voltam pro lugar ao limpar ❌, pergunta na entrega ❌, sujeiras novas ❌.

**Visita 2 — o vaso azul** (a casa da Dona Porcelana, arco 3)
> O mesmo sujeito. Desta vez levou um vaso de 1890 do Jardim das Hortênsias. Botas tamanho 38 e… pegadas de gato. Um gato de botas, Vivicobô. Não ria.
- Mesma casa da visita 2 do arco 3, outro ângulo: aqui o trabalho é o quarto e o corredor por onde o ladrão fugiu.
- Pergunta da entrega: "Por onde ele entrou?" (janela / porta / chaminé / porta do gato).
- Mecânicas: casa compartilhada entre arcos ❌ (mesma seed/estilo), pergunta variável ❌.

**Visita 3 — a cantina** (cruza com o arco 9)
> As pegadas levaram a uma cantina no cais. O dono jura que não sabe de nada e que o molho no chão é só molho. Limpe a cozinha. Se for molho mesmo, a gente pede desculpas e uma lasanha.
- **Se o jogador limpou bem a visita 2 do arco 9**: quase não há pistas, a delegada fica desconfiada ("Limpo demais. Ninguém limpa tão bem assim.").
- **Se deixou provas para trás**: a casa tem mais pistas e o minigame fica mais fácil.
- Mecânicas: bandeira de resultado entre arcos ❌.

**Visita 4 — o esconderijo** (finale)
> Achamos o esconderijo. O "Gato de Botas" era um gato mesmo: o Bigode, gato do porto, que roubava coisas brilhantes e levava pra um sótão. As botas eram do dono dele, que ia buscar o gato toda noite. Caso encerrado. O sótão tem quarenta anos de coisas roubadas e poeira. Vamos devolver tudo.
- Sótão `abandonada`, escuro (`noite`), cheio de objetos: um minigame de achados ao contrário — aspirar os objetos e levar à zona de entrega para devolver.
- O vaso azul volta para a Dona Porcelana (fecha o arco 3).
- Mecânicas: achados 🟡 (zona de entrega a fazer), lanterna ✅.

---

### Arco 9 — O Contador / Don Vittorio: "Antes da polícia" (o lado B)
O Contador fala pouco e paga bem. Don Vittorio é o dono de uma cantina no Porto Velho em guerra com a cantina rival, a **Famiglia Brusqueta**. O jogo nunca confirma um crime de verdade: as "provas" são de uma guerra de comida, mas tudo é falado como filme de máfia. O jogador só descobre no fim.

**Visita 1 — o jantar complicado**
> Não importa quem eu sou. Ouvi dizer que você limpa a sujeira dos outros sem fazer perguntas. Um cliente meu teve uma noite complicada. A polícia chega em poucos minutos. Manchas, cartuchos, marcas de mão, pegadas, vidro. Você sabe do que eu estou falando.
- `antes_da_policia`: tempo; só a PROVA conta. Manchas vermelhas, cartuchos (de rolha de champanhe, mas o jogador não sabe), vidro de taça.
- Mecânicas: pagamento só por prova ❌, contagem regressiva da polícia ❌, sujeiras novas ❌.

**Visita 2 — o armazém**
> Outra noite complicada, no armazém do cais. Ninguém se machucou, mas ninguém vai admitir que esteve lá. Sirenes em quatro minutos.
- Armazém com caixas (`mudanca`-like), farinha, mancha vermelha e marcas de pneu (de carrinho de mão).
- O resultado vira **bandeira** que muda o arco 8, visita 3.
- Mecânicas: marcas de pneu ❌ (talvez), bandeira entre arcos ❌.

**Visita 3 — a festa da república** (cruza com o arco 7)
> Um associado meu foi a uma festa de estudantes "à paisana". Ele deixou cair uma coisa lá. Uma caderneta preta. Ache antes que alguém leia.
- Achados no meio da bagunça da festa (arco 7, visita 3), com iscas: cadernos parecidos.
- Mecânicas: achados 🟡.

**Visita 4 — a verdade** (finale)
> Você foi leal. Merece saber. A Famiglia Brusqueta e nós brigamos há trinta anos por uma receita: o molho da Nonna. As manchas eram molho. Os cartuchos, rolhas. O "acerto de contas" de hoje é um concurso de culinária na praça, e a cozinha está um campo de batalha. Ajude a gente a ganhar.
- `relogio` na cozinha da cantina (molho, farinha, louça). Revelação cômica: nunca houve crime.
- Escolha opcional: na entrega, entregar a caderneta à Delegada Ivone (o arco 8 ganha uma cena) ou ao Don.
- Mecânicas: escolha na entrega ❌ (mesma UI da pergunta do crime).

---

### Arco 10 — Dona Eulália: "Rua das Corujas, 13" (terror leve)
Senhora gentil, voz baixinha, chá de camomila, um gato preto chamado Domingo. A casa é linda e velha. No fim do corredor há uma porta trancada. Cada visita fica um pouco mais estranha.

**Visita 1 — a casa velha**
> Boa noite. Moro sozinha com o Domingo numa casa grande demais pra nós dois. Só peço uma coisa: a porta no fim do corredor fica fechada. Sempre. Não é nada de mais. É só que ela fica fechada.
- `padrao` normal, estilo gótico. A porta existe e está trancada. Nenhum evento. Detalhes: arranhões do lado de dentro da porta (decoração).
- Mecânicas: porta trancada como objeto de cena ❌.

**Visita 2 — os barulhos**
> Eu ouvi um "vrummm" vindo do quarto trancado de noite. Deve ser o encanamento. A casa precisa de limpeza de novo, mesmo eu não tendo sujado nada. Poeira aparece. Sempre aparece.
- Poeira em **trilhas** que saem por baixo da porta trancada (como se algo andasse lá dentro). Sons ocasionais atrás da porta.
- Mecânicas: sons de ambiente por evento ❌ (áudio), trilha de poeira desenhada ❌ (house-gen).

**Visita 3 — o último quarto** (o evento)
> Eu perdi a chave daquele quarto há trinta anos. Hoje de manhã ela estava em cima da mesa da cozinha. Eu não coloquei ela ali. Limpe a casa, por favor. Eu vou dormir na casa da minha irmã.
- Ao limpar 100% da casa: a porta destranca e abre rangendo. Novo objetivo no topo: **"Limpe o último quarto."**
- O quarto tem décadas de poeira e um lençol sobre algo redondo e baixo no centro.
- Ao terminar: **a luz apaga**, barulhos, e o objetivo vira "Volte para a base". Só o visor e a lanterna (que pisca).
- Mecânicas: objetivo novo no meio da fase ❌, porta que abre ❌, evento de apagão ❌, lanterna ✅, piscar ❌, sons ❌.

**Visita 4 — o que estava no quarto** (finale)
> Obrigada por ter ficado. Debaixo do lençol estava o Robertinho, o aspirador que o meu marido montou na garagem há trinta anos. Quando ele se foi, eu tranquei o quarto com o Robertinho dentro. Eu não aguentava ver. O "vrummm" era ele, tentando ligar com o restinho da bateria pra limpar o quarto sozinho. Será que você consegue trazer ele de volta?
- A casa com a luz de volta, o quarto aberto. No centro, um robô aspirador antigo e quadrado, com um único olho de LED apagado e a bateria zerada.
- Tarefa: limpar o caminho até a base e **rebocar o Robertinho com a sucção** até a estação de recarga. Ao encostar, ele carrega devagar, o olho pisca, ele dá uma voltinha meio torta e limpa o primeiro quadrado de chão em trinta anos. Os dois robôs trocam uma piscadinha de visor.
- E-mail final (no extrato): *"Ele voltou a limpar a casa toda noite. O Domingo dorme em cima dele. Obrigada por não ter medo do escuro, Vivicobô."*
- Recompensa: o Robertinho às vezes aparece de visita na base (decoração viva do hub).
- Mecânicas: puxar com sucção 🟡 (decidido, ainda em aberto se vem com o robô), NPC robô que carrega e anda um pouco ❌, visita no hub ❌.

---

### Arco 11 — Seu Benjamim: "A casa da infância" (achados no escuro)
Senhor de oitenta anos que voltou à cidade. A casa da família, na Estrada Velha, está fechada há quarenta anos e **sem luz**. Ele quer recuperar objetos da infância. É o arco da **lanterna**: ela começa fraca e piscando e melhora a cada visita (e na Oficina).

**Visita 1 — a chave do sótão**
> Boa tarde. A casa onde eu cresci está fechada há quarenta anos e não tem luz. Eu já não consigo subir aquelas escadas. Deixei uma chave lá quando era menino, uma chave de ferro pequena, com um laço de fita vermelha. Se achar, deixe do lado da porta. Leve uma lanterna. Boa sorte, meu jovem.
- `abandonada` + `noite` + `achados`: teias, poeira grossa, 3-4 chaves parecidas (fita azul, sem fita, de cobre).
- Lanterna nível 1: fraca, cone curto, **pisca** de vez em quando (alguns décimos de segundo apagada).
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
| Pergunta/escolha na entrega (crime, por onde entrou, a quem entregar) | ❌ | 8, 9 | Mesma UI para as três |
| Pagamento só por prova + contagem da polícia | ❌ | 9 | Já em "Contratos novos" C |
| Mesas/vasos que balançam (por batida ou por pulso externo) | ❌ | 3 | Pulso de "britadeira" na visita 3 |
| Perdão de dívida por nota | ❌ | 3 | Regra pequena na Economy |
| Cacos já quebrados como sujeira inicial | ❌ | 3, 8 | |
| Labirinto de dominó, cascata, alvo variável, derrubar de propósito | ❌ | 4 | |
| Bolinhas de gude que rolam | ❌ | 4 | Opcional |
| Telas/obstáculos frágeis do ateliê, baldes que tombam | ❌ | 1 | Família "frágil" dos vasos |
| Zona proibida (cercadinho) | ❌ | 6 | |
| Zona de entrega dos achados | 🟡 | 8, 9, 11 | Lógica pronta, falta a área |
| Sujeiras novas: pólen, papéis, poças com espuma, pegadas coloridas, purpurina | ❌ | 1, 5, 6, 7 | Quase todas variações de tipos existentes |
| NPC robô (Robertinho) rebocado até a base, que carrega e anda um pouco | ❌ | 10 | Usa o puxar com sucção; olho com o shader do visor |
| Itens de história no hub (quadro, vasinho, pelúcia, foto) | ❌ | 1, 3, 6, 11 | Combina com "decorar o hub" |

---

## 4. Forma dos dados proposta (para o `ContractCatalog`, sem editar ainda)

Uma tabela `ARCS` que o código lê. O `past_client` ganha `arc` e `flags`; `visits` continua sendo o índice do episódio.

```gdscript
## Story arcs of returning clients: the visit index (past_client.visits) picks the episode, in order.
const ARCS := {
	&"orlando": {
		"household": &"colecionador", "client": "Seu Orlando", "district": &"hortensias", "style": &"classica",
		"unlock": {},                              # or {"arc": &"ivone", "visits": 2} / {"tool": &"thinner"}
		"episodes": [
			{"id": &"primeira", "type": &"colecao_tapetes", "size": "M",
			 "email": "...", "ps": "",               # pt-BR; ps optional
			 "dirt": [], "mods": [], "rooms": {},    # forced dirt/modifiers/rooms (merged over the household's)
			 "params": {"rug_episode": &"primeira"}, # type-specific knobs (stage, domino target, tables, lost items...)
			 "sets_flags": [], "needs": []},         # flags set on delivery; mechanics this episode needs (for gating)
			{"id": &"neta", "type": &"colecao_tapetes", "params": {"rug_episode": &"nova_colecao"}, "mods": [&"capricho"], "email": "..."},
		],
		"after_last": "repeat_random",             # once the arc ends: reroll random episodes, or "retire"
	},
	&"ivone": {
		"episodes": [
			{"id": &"cantina", "type": &"cena_crime",
			 "variants": [                          # first match wins; reads flags of ANY arc
				{"if": {"flag": &"vittorio_armazem_limpo"}, "email": "Limpo demais...", "params": {"clues": 1}},
				{"email": "...", "params": {"clues": 3}}]},
		],
	},
}
```

- **past_client:** `{"arc": &"orlando", "household", "client", "style", "visits", "flags": {}}`; o `next_past_client()` copia `arc` e soma as bandeiras novas.
- **Bandeiras globais do save:** `story_flags: Dictionary` (ex.: `vittorio_armazem_limpo`, `porcelana_divida_perdoada`, `benjamim_chave`), escritas na entrega a partir do resultado (estrelas, provas deixadas, vaso quebrado, item certo).
- **`house_ref`:** um episódio pode dizer `"house_ref": {"arc": &"porcelana", "episode": &"vaso_roubado"}` para usar a mesma seed e estilo da casa de outro arco.
- **`needs`:** lista de mecânicas (ids da tabela da seção 3). Enquanto uma não existir, o episódio não aparece no terminal (o arco espera, não quebra).
- **Contratos aleatórios continuam:** os arcos são a camada de história por cima; clientes genéricos seguem sorteados como hoje.

---

## 5. Em aberto para o Matheus
1. **Nome da cidade:** Arraial do Cisco (provisório, "cisco" = grãozinho de poeira) ou:
   - **Vila Poeirinha** (fofa e direta);
   - **Brilhópolis** (a cidade que quer brilhar);
   - **São Rodo** (padroeiro da faxina, com sotaque de interior);
   - **Ribeirão das Bolhas** (sabão + nome de cidade mineira);
   - **Monte Capricho** (o lema do Vivico virou cidade).
2. **Origem do Vivico:** a proposta "aspirador de loja com personalidade demais, ganhou a garagem do dono" serve, ou fica sem origem nenhuma?
3. **Ordem dos episódios do Seu Orlando:** fixa (sugestão, conta a história) ou continua sorteada depois da visita 1?
4. **Máfia sem crime:** gostou da revelação "era guerra de molho", ou prefere deixar ambíguo?
5. **Quando os arcos de suspense aparecem:** depois de N contratos / de ter a lanterna (sugestão: arco 11 libera ao comprar a lanterna nível 1; arco 10 depois de 10 contratos).
