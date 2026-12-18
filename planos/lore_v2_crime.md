# Vivicobô Adventures — lore v2: casos policiais de verdade (a Divisão Lupa)

Acréscimo ao `planos/lore.md`. Na linha principal não existe crime de verdade: o arco 8 é a Detetive Faro (uma menina de 10 anos) atrás de um gato ladrão, e o arco 9 ("As Famílias") é um filme de máfia que no fim era briga de cozinha. **A polícia de verdade e os crimes de verdade ficam só aqui**, numa linha opcional.

## A linha opcional "Casos policiais"
- Antes de começar o jogo (opção do novo jogo), o jogador escolhe se liga a linha **"Casos policiais"**. Ligada, a sequência da Divisão Lupa aparece: assassinatos de verdade e, talvez, manchas de sangue **estilizadas** para limpar. Todo contrato daqui leva a flag `adulto`.
- Desligada, esses casos nunca aparecem e **o jogo é completo sem eles**: nada na linha principal depende deles.
- **O minigame do culpado existe só aqui.** A piada do molho de tomate é só do arco 9.

## A agência
**Nome provisório: Divisão Lupa** ("a Lupa"): uma divisão de polícia de investigação que pega os casos que a delegacia da cidade não consegue resolver. A sede é uma casa antiga no Centro, com uma lupa de bronze na porta. Outras opções de nome:
- **DECIFRA** (Departamento Central de Investigação de Fatos Raros e Assombrosos): sigla engraçada, tom oficial;
- **Agência Ômega**: mais séria, de filme de espionagem;
- **Bureau Nacional de Casos Graves (BNCG)**: burocrático de propósito, rende piada com carimbo.

**Os agentes** (se revezam nos casos, todos assinam com uma lupa carimbada):
- **Inspetor Bastos**: baixinho, bigode encerado, obcecado por ordem ("Uma casa limpa, monsieur Vivicobô, é uma mente limpa").
- **Sargento Ramires**: capa amarrotada, sempre "só mais uma coisinha", fala da esposa que ninguém nunca viu.
- **Agente Leda Vargas**: sobretudo, voz cansada, narra tudo como filme antigo, toma café frio sem reclamar.

**Como a Lupa acha o Vivico:** o Inspetor Bastos é primo da Dona Porcelana. Na exposição dos vasos (arco 3, visita 4), ele vê a sala impecável e pergunta quem limpou. Dias depois chega o primeiro e-mail da Lupa.

## Regras do tom
- Os crimes acontecem de verdade, assassinato inclusive, mas **nada é mostrado**: contorno de giz, fita amarela, plaquinhas numeradas de evidência, cadeira tombada, xícara de chá derramada, porta-retrato virado. Sem corpo e sem gore; sangue só em manchas estilizadas (cartunescas, como o resto do jogo).
- Clima de livro de mistério e filme noir: o chá das cinco da Agatha Christie e o detetive de capa que "só tem mais uma perguntinha". Aconchegante e espirituoso; os detetives são engraçados, os suspeitos são exagerados.
- **O jogo é limpar.** O Vivicobô chega DEPOIS da perícia.
- **Toda missão da Lupa é à noite:** a casa bem iluminada por dentro e, pelas janelas, a luz **vermelha e azul** da sirene piscando (só os reflexos no chão e nas paredes; as viaturas nunca aparecem).

## Como funciona o minigame (design do Matheus)
1. **O e-mail do caso conta uma historinha** de quem esteve na cena no dia, com detalhes de cada pessoa: como chegou (a pé, de carro, de van, de bicicleta), o que calçava, o que fez, quanto tempo ficou, por onde andou. Ex.: *"o carteiro chegou com a van dos Correios e ficou uns 20 minutos fazendo uma entrega"*.
2. **Limpando, o scanner mostra um fato curto** quando passa por uma pista: *"sapato tamanho 44"*, *"salto alto"*, *"marca de pneu largo"*, *"cinza de charuto"*, *"objeto fora do lugar"*. **Sem caderninho e sem riscar opções na tela:** o jogador deduz de cabeça. Limpar a pista sem escanear apaga o fato.
3. **O jogador cruza os fatos com o e-mail:** marca de pneu largo + sapato 44 → foi o carteiro. Todo caso se resolve cruzando **pelo menos 2 pistas** com a história, e sempre há uma pista que aponta para outra pessoa (pista falsa).
4. **Na entrega, três perguntas**, cada uma com uma lista: **Quem foi?** (as pessoas do e-mail), **Qual a arma?** (inclui armas que **nunca estiveram na cena** e armas que estavam lá mas **já foram guardadas no lugar**), **Em qual cômodo?** (nem sempre onde está o contorno de giz).
5. **Pontuação por acerto, com carinho:** cada resposta certa paga um bônus. Errar não tira nada: o agente responde com gentileza ("Quase! Eu também apostei nele no começo") e conta a solução. O pagamento da limpeza nunca muda.
- No caso de várias visitas (o Quarto 204), as perguntas vêm na visita final; nas outras, o agente só comenta as pistas no extrato.

---

## O fio da meada: "O Enxadrista"
A Lupa é **uma sequência só**, de 12 contratos. Parece uma série de crimes soltos, cada um com o seu culpado. Mas há um padrão, e o jogador atento vê antes dos agentes:
- **Em toda cena há uma peça de xadrez fora do lugar** (o scanner: "peça de xadrez: peão branco, longe de qualquer tabuleiro"). Os agentes acham que é coincidência até a metade.
- **Em todo e-mail aparece o Sr. Válter Moura, o farmacêutico do cais**, num papel comum: entregou um remédio, ficou pro chá, passou para "medir a pressão". Ele nunca é o culpado dos primeiros casos.
- **A verdade:** o Válter é **o Enxadrista**. Ele entrega remédio na casa de meia cidade, sabe de tudo (quem deve, quem odeia, quem ia mudar o testamento) e **vende "jogadas"**: o plano pronto para quem quer alguém fora do caminho. Os culpados dos primeiros casos são as **mãos**; a peça de xadrez é o recibo dele. Quando a Lupa começa a chegar perto, ele passa a agir sozinho, para apagar quem sabia demais.

**A sequência:**
| # | Caso | Agente | Culpado (a mão) | Peça na cena |
|---|---|---|---|---|
| 1 | O chá das cinco | Bastos | Dr. Albano | peão branco no pires |
| 2 | O piano mudo | Bastos | o mordomo Ernesto | cavalo branco na estante de partituras |
| 3 | O jardim de inverno | Bastos | o carteiro | bispo branco num vaso de orquídea |
| 4 | O relojoeiro | Bastos | Dona Mafalda | torre branca dentro de um relógio |
| 5-8 | Quarto 204 (4 visitas) | Ramires | o gerente Pimpão | rainha branca no balde de gelo |
| 9 | O chef | Leda | **Válter** (ele mesmo) | peão preto no fogão |
| 10 | A bibliotecária | Leda | **Válter** | bispo preto no tapete |
| 11 | O clube de xadrez | Leda | **Válter** | torre preta na mão da vítima |
| 12 | Xeque na Lupa | os três | **Válter** | rei branco deitado |
- As peças **brancas** (casos 1-8) são os "clientes"; as **pretas** (9-11) são o próprio Válter. No caso 12, o rei deitado é a jogada final dele.
- O fio aparece aos poucos nos extratos: depois do caso 2, o Bastos: *"Outra peça de xadrez. Coincidência, sem dúvida. Mas eu detesto coincidências."* Depois do caso 4, ele manda as quatro peças para a Leda. Depois do Quarto 204, o Ramires: *"O gerente jura que comprou 'um conselho' de alguém. Não quis dizer de quem. Só disse: 'ele sabe do remédio de todo mundo'."*

---

## Casos 1-4 — Inspetor Bastos: "Os casos do Jardim das Hortênsias"

### Caso 1 — O chá das cinco (a casa da Madame Leme, M)
> Bonjour. Inspetor Bastos, Divisão Lupa. Vi o seu trabalho na casa da minha prima Porcelana. Agora preciso de você num caso sério. A Madame Leme morreu hoje, depois do chá. Quem passou por lá: a sobrinha **Beatriz** chegou de táxi, de salto alto, e ficou na sala o tempo todo. O jardineiro **Seu Jacinto** entrou de botas sujas pela cozinha, pediu o pagamento e saiu. O **Dr. Albano**, o médico, veio de carro, subiu ao quarto dela "pra conferir o remédio" e ficou lá uns 15 minutos. A amiga **Dona Glória** trouxe bolo e foi embora a pé. E o **Sr. Válter**, da farmácia, deixou um pacote na porta, como toda terça. Limpe. E olhe.
- **Cômodos:** sala de chá (contorno de giz junto à poltrona, xícara derramada no tapete persa), cozinha, quarto, hall.
- Pistas: quarto: **"sapato social masculino nº 42"** (homem que não estava de botas: o médico); quarto: **"vidro de remédio com o rótulo trocado"**; sala: **"farelo de bolo em todos os pratos"** (o bolo não matou ninguém); cozinha: **"terra de bota, só até a porta da cozinha"** (o jardineiro não passou dali); pires: **"peão branco"**.
- Perguntas: **Quem?** Beatriz / Seu Jacinto / Dr. Albano / Dona Glória / Sr. Válter → **Dr. Albano**. **Arma?** bolo / chá / remédio trocado / faca de bolo (guardada no faqueiro) / veneno de rato (nunca esteve lá) → **remédio trocado**. **Cômodo?** sala de chá / cozinha / quarto / jardim → **quarto**.
- No extrato: "Ela ia mudar o testamento e cortar a doação para o hospital dele. Bravo, monsieur. Só não entendo o peão no pires."

### Caso 2 — O piano mudo (a casa do Maestro Otávio, M)
> O Maestro Otávio foi encontrado hoje na sala de música, ao lado do piano. Antes do jantar estiveram lá: a afinadora **Dona Clara**, baixinha, de salto, que afinou o piano por uma hora; o mordomo **Ernesto**, de luvas brancas, que serviu o jantar e, dizem, fuma charuto escondido na biblioteca; o violinista rival **Sr. Lino**, que veio de bicicleta, discutiu com o maestro no jardim e foi embora; e o **Sr. Válter**, que trouxe as gotas para a garganta do maestro e saiu em cinco minutos.
- **Cômodos:** sala de música (contorno de giz junto ao piano), biblioteca, sala de jantar, jardim.
- Pistas: biblioteca: **"cinza de charuto"**; biblioteca: **"tapete arrastado em direção à sala de música"** (aconteceu na biblioteca); aparador da sala de jantar: **"castiçal no lugar, com marca de luva branca"** (guardado de volta); jardim: **"marca de pneu fino de bicicleta"** e sala de música: **"salto alto"** (pistas falsas); estante de partituras: **"cavalo branco"**.
- Perguntas: **Quem?** Dona Clara / Ernesto / Sr. Lino / Sr. Válter → **Ernesto**. **Arma?** castiçal / estante de partitura / batuta / atiçador da lareira (nunca esteve lá) → **castiçal**. **Cômodo?** sala de música / biblioteca / sala de jantar / jardim → **biblioteca**.

### Caso 3 — O jardim de inverno (a casa do Sr. Hugo, colecionador de orquídeas, M)
> O Sr. Hugo foi encontrado no jardim de inverno, entre as orquídeas. Hoje passaram por lá: o **carteiro**, que chegou com a van dos Correios e ficou uns 20 minutos fazendo uma entrega grande; a vizinha **Dona Íris**, de salto alto, que veio reclamar do muro e ficou só na sala; o sobrinho **Tiago**, de tênis, que passou a tarde jogando videogame no quarto; e o **Sr. Válter**, que mediu a pressão do Sr. Hugo na varanda.
- **Cômodos:** jardim de inverno (vaso quebrado, terra, contorno de giz), sala, quarto, cozinha, varanda, garagem.
- Pistas: grama na porta do jardim de inverno: **"marca de pneu largo"** (uma van); terra: **"sapato de trabalho nº 44"**; **"vaso pesado fora do lugar, com a base lascada"**; sala: **"salto alto"** (pista falsa); vaso de orquídea: **"bispo branco"**.
- Perguntas: **Quem?** carteiro / Dona Íris / Tiago / Sr. Válter → **o carteiro**. **Arma?** tesoura de poda (guardada na garagem) / vaso de cerâmica / regador / pá (nunca esteve lá) → **vaso de cerâmica**. **Cômodo?** jardim de inverno / sala / garagem / varanda → **jardim de inverno**.
- No extrato: "Ele desviava as encomendas de orquídeas raras. O Sr. Hugo descobriu. Outra peça, monsieur. Um bispo."

### Caso 4 — O relojoeiro (a relojoaria do Seu Anselmo, com a casa em cima, M)
> O Seu Anselmo, relojoeiro, foi encontrado às 22h na loja. Estiveram lá: a **Dona Mafalda**, de bengala, que veio às 21h30 buscar o relógio do falecido marido; o sócio **Sr. Rubens**, que parou o carro na porta, deixou uma caixa e nem desceu; o aprendiz **Davi**, de tênis, que trabalhou na oficina até as 20h; e o **Sr. Válter**, que deixou um remédio com a filha do relojoeiro, no andar de cima.
- **Cômodos:** loja (contorno de giz no balcão), oficina dos fundos, escada, sala do andar de cima.
- Pistas: oficina: **"furinhos redondos no tapete, a cada passo"** (uma bengala); oficina: **"relógio parado às 21h40"** (depois que o aprendiz saiu); balcão: **"lasca de verniz escuro"**, igual ao cabo de uma bengala; rua: **"marca de pneu de carro parado poucos minutos"** (pista falsa); dentro de um relógio: **"torre branca"**.
- Perguntas: **Quem?** Dona Mafalda / Sr. Rubens / Davi / Sr. Válter → **Dona Mafalda**. **Arma?** martelinho de relojoeiro (guardado na gaveta) / bengala / relógio de pêndulo / abridor de cartas (nunca esteve lá) → **bengala**. **Cômodo?** loja / oficina / escada / sala de cima → **oficina**.
- No extrato: "Quatro casos, quatro culpados, quatro peças brancas. Vou mandar tudo para a Leda. Ela entende de xadrez; eu entendo de bigode."

---

## Casos 5-8 — Sargento Ramires: "Quarto 204" (mistério invertido, 4 visitas)
No estilo do detetive de capa amarrotada: **o jogador sabe quem foi desde o começo**, e a graça é juntar as pistas que o Ramires precisa. Um crime só, no Hotel Miramar (Beira-Mar); **as três perguntas vêm na visita 4**.
**O crime:** o gerente, **Sr. Fausto Pimpão** (sapato social 43, fuma charuto), matou o sócio no quarto 204 com o abajur de bronze e fez parecer que ele escorregou no box. O plano ele "comprou" do Enxadrista (a rainha branca no balde de gelo). O primeiro contrato vem do próprio gerente.

**Visita 1 — a "bagunça de festa"** (contratado pelo gerente, P, com tempo)
> Boa noite. Hotel Miramar, gerência. Um hóspede deu uma festa no 204 e deixou uma bagunça terrível. Preciso do quarto limpo antes das seis da manhã. Só o quarto. Não precisa olhar o banheiro; o banheiro está ótimo.
- **Cômodos:** quarto 204 (cama, frigobar, varanda), banheiro (fechado), corredor do andar.
- O jogador **não sabe** que é crime (é a única missão da Lupa sem sirene: a polícia ainda não sabe). O scanner mostra fatos estranhos: **"cinza de charuto"**; **"sapato social nº 43, arrastado"**; **"relógio parado às 23h10"**; **"abajur de bronze com a base amassada"**; **"rainha branca no balde de gelo"**.
- Escolha silenciosa: limpar tudo (paga normal) ou deixar algumas coisas "sem querer" (paga menos, guarda pistas para depois).

**Visita 2 — o sargento chega**
> Sargento Ramires, Divisão Lupa. Desculpe a hora. Um homem morreu no 204, no banheiro, uma queda feia. O gerente diz que foi acidente. Eu acredito nele, claro. É só que… Quem esteve no andar ontem: o **gerente**, que "subiu um minutinho às onze" pra falar com o sócio; o **hóspede da festa**, de tênis, que saiu às dez pra praia; a **camareira**, de sapatilha, que trocou as toalhas às nove; e o **Sr. Válter**, que trouxe um remédio para enjoo do hóspede às oito. O senhor limpou o quarto ontem, não foi? Pode limpar de novo?
- **Cômodos:** os mesmos, agora com fita, plaquinhas e o contorno no chão do banheiro.
- O que o jogador NÃO limpou na visita 1 ainda está aqui. Novos fatos: **"chão do box seco"** e **"tapete do banheiro seco"** (ninguém tomou banho); **"abajur novo, sem poeira"** (o velho sumiu).

**Visita 3 — "só mais uma coisinha"** (a sala do gerente e a lavanderia do hotel, M)
> Eu de novo. Minha esposa diz que eu sou insistente. A lavanderia perdeu um tapete, e o gerente pediu pra limparem a sala dele porque "derramou café". Ele pediu pra você, inclusive. Engraçado, né?
- **Cômodos:** lavanderia (máquinas, espuma, lençóis), sala do gerente (carpete, mesa, cofre), corredor de serviço.
- Fatos: **"tapete do 204 com sapato 43 arrastado do quarto até a porta do banheiro"**; **"cinza de charuto"** no cinzeiro, igual à do 204; o contrato de sociedade ("em caso de morte, a parte fica pro sócio"); um bilhete na gaveta: *"Jogada pronta. Pague como combinado. — E."*

**Visita 4 — o saguão** (o hotel inteiro, G)
> Última vez, prometo. O hotel reabre amanhã e o Sr. Pimpão quer o saguão brilhando para a festa. Eu também vou. Vou fazer uma única perguntinha a ele. Se o senhor tiver achado o relógio do 204 e o abajur velho, traga.
- **Cômodos:** saguão, recepção, bar, corredores, depósito, piscina (área externa).
- Achados: o relógio do quarto (parado às 23h10) entre relógios parecidos, e o abajur de bronze amassado, escondido no depósito. Levar à zona de entrega.
- Perguntas: **Quem?** gerente / hóspede da festa / camareira / Sr. Válter → **o gerente** (charuto + sapato 43 + "subiu às onze"). **Arma?** escorregão no box / abajur de bronze / garrafa de champanhe / cinzeiro / ferro de passar (nunca esteve lá) → **abajur de bronze**. **Cômodo?** banheiro / quarto / varanda / corredor → **quarto** (o tapete foi arrastado do quarto até o banheiro).
- Final: o Ramires já vai saindo e volta na porta: "Ah, só mais uma coisinha…". O gerente é preso no meio da festa. No extrato: *"Ele jura que comprou 'um conselho' de alguém. Só disse: 'ele sabe do remédio de todo mundo'. E assinou 'E'. E de Enxadrista, eu aposto."*

---

## Casos 9-11 — Agente Leda Vargas: "O Enxadrista se mexe"
Com a Lupa no rastro, o Enxadrista para de vender jogadas e passa a **jogar sozinho**: apaga quem pode ligar o nome dele às peças. Agora as peças são **pretas**, e as pistas dele se repetem: **"cheiro de cânfora"** (farmácia) e **"sapato social nº 41"**.

### Caso 9 — O chef (restaurante do Chef Aurélio, M)
> Agente Vargas, Divisão Lupa. O Bastos disse que você enxerga o que a perícia deixa passar. O Chef Aurélio, que fornecia os jantares de metade das vítimas, foi encontrado no salão do restaurante, com um peão preto no fogão. Hoje passaram por lá: o **fornecedor de peixe**, de botas de borracha, que descarregou o caminhão na despensa; a crítica **Madame Ruth**, de salto alto, que jantou no salão; o sous-chef **Júlio**, de tamanco, que passou a noite na cozinha; e o **Sr. Válter**, que trouxe o remédio de pressão do chef e "deu uma provadinha na sopa" na cozinha.
- **Cômodos:** salão (contorno de giz), cozinha, despensa, escritório, beco dos fundos.
- Pistas: saleiro da cozinha: **"pó branco com cheiro de cânfora"**; cozinha: **"sapato social nº 41"** (o sous-chef usa tamanco); despensa: **"bota de borracha"** (pista falsa); salão: **"salto alto"** (a crítica só esteve no salão).
- Perguntas: **Quem?** fornecedor / Madame Ruth / Júlio / Sr. Válter → **Sr. Válter**. **Arma?** faca (guardada no faqueiro) / frigideira / sal envenenado / cutelo (nunca esteve lá) → **sal envenenado**. **Cômodo?** cozinha / salão / despensa / escritório → **cozinha** (o contorno no salão é onde ele caiu).
- Acertou: *"O farmacêutico? Ele tem cara de quem empresta guarda-chuva. Mas vou ficar de olho."*

### Caso 10 — A bibliotecária (o apartamento da Dona Celeste, M, luz do prédio caída)
> Dona Celeste, bibliotecária aposentada, na sala de leitura, com um bispo preto no tapete. Ela tinha emprestado um manual de xadrez a alguém e anotou o nome na ficha. A ficha sumiu. A luz do prédio caiu: leve a lanterna. Hoje: o **neto**, de tênis, veio de bicicleta e ficou meia hora; a **vizinha do 2º andar**, de chinelo, deixou bolo na porta; o **eletricista**, de botas, mexeu no quadro de luz do corredor; e o **Sr. Válter** entregou o remédio dela às oito e ficou pro chá.
- **Cômodos:** sala de leitura (estantes, contorno de giz junto à poltrona), cozinha, corredor, quarto, varanda. (Aqui a casa está escura por dentro; só a sirene pisca nas janelas.)
- Pistas: sala: **"duas xícaras; uma lavada"**; xícara dela: **"cheiro de cânfora"**; **"cera de vela"** da cozinha até a sala (brilha na luz da lanterna); corredor: **"luva de borracha no quadro de luz"** (pista falsa).
- Perguntas: **Quem?** neto / vizinha / eletricista / Sr. Válter → **Sr. Válter**. **Arma?** castiçal (guardado no aparador) / chá envenenado / livro pesado / tesoura (nunca esteve lá) → **chá envenenado**. **Cômodo?** sala de leitura / cozinha / corredor / varanda → **cozinha**.

### Caso 11 — O clube de xadrez (Clube do cais, M)
> O presidente do Clube de Xadrez, Seu Moacir, na sala de troféus, com uma torre preta na mão. Ele guardava as fichas de quem comprava peças avulsas no clube. Hoje: o campeão **Rui** brigou com ele, ameaçou "tirar ele do tabuleiro" e saiu de moto às sete; a sócia **Dona Lia**, de salto, levou café pro salão; o **zelador**, de galocha, lavou o banheiro; e o **Sr. Válter** veio pra partida semanal e esquentou o café dele na copa. Eu já tenho um nome. O Rui.
- **Cômodos:** salão de tabuleiros, sala de troféus (contorno de giz), copa, banheiro, depósito.
- Pistas: rua: **"marca de pneu de moto, lama já seca"** (o Rui saiu cedo); copa: **"café com cheiro de cânfora"**; copa: **"sapato social nº 41"**; sala de troféus: **"troféu no lugar, sem nenhuma marca"**; depósito: **"caixa de peças brancas, faltando peão, cavalo, bispo, torre e rainha"**.
- Perguntas: **Quem?** Rui / Dona Lia / zelador / Sr. Válter → **Sr. Válter**. **Arma?** troféu (guardado na estante) / tabuleiro de mármore / café envenenado / taco de sinuca (nunca esteve lá) → **café envenenado**. **Cômodo?** salão / sala de troféus / copa / banheiro → **copa**.
- No extrato: "O Rui está limpo. As peças brancas dos casos do Bastos saíram desta caixa. E o farmacêutico de novo… três vezes. Amanhã eu chamo os outros."

---

## Caso 12 — Xeque na Lupa (a sede da Divisão Lupa, G, finale com os três agentes)
> Aqui é a Leda. O Bastos e o Ramires estão comigo. Ontem à noite alguém tentou me tirar do tabuleiro, aqui dentro da Lupa. Errou: eu tomo café frio, e o veneno não dissolveu. Deixaram um rei branco deitado no meu arquivo. Estiveram aqui: o **carteiro**, com a van, uns 10 minutos na recepção; a **Dona Neusa**, da faxina noturna, de tamanco; o **Bastos**, que voltou para buscar o guarda-chuva; e o **Sr. Válter**, que veio "trazer o meu remédio de dor de cabeça" e me esperou na copa. Limpe a sede. E diga o que nós três já sabemos.
- Ninguém morreu. A sede ficou revirada (arquivos, papéis, xícaras, o quadro de cortiça com os 11 casos e as 11 peças).
- **Cômodos:** recepção, corredor, copa, sala da Leda, arquivo, sala de reunião (o quadro de cortiça).
- Pistas: copa: **"açucareiro com cheiro de cânfora"**; copa e corredor: **"sapato social nº 41"** até a sala da Leda; recepção: **"marca de pneu largo"** (pista falsa); sala da Leda: **"rei branco com etiqueta de preço da farmácia"**; arquivo: **"ficha da biblioteca da Dona Celeste: 'Manual de aberturas — emprestado a V. Moura'"**.
- Perguntas: **Quem?** carteiro / Dona Neusa / Bastos / Sr. Válter → **Sr. Válter**. **Arma?** abridor de cartas (guardado na gaveta) / açúcar envenenado / peso de papel / bengala (nunca esteve lá) → **açúcar envenenado**. **Cômodo?** recepção / copa / sala da Leda / arquivo → **copa**.
- **O fim:** o Válter é preso no ponto de ônibus, de sapato limpíssimo, com uma lista no bolso: os clientes que compraram jogadas. Os culpados dos casos 1-8 já estão presos; a lista prende mais três que ainda não tinham agido. Cada agente manda uma lembrança para a base: o peão branco do primeiro caso (Bastos), o charuto apagado (Ramires) e o rei deitado (Leda, com um bilhete: *"Pra você lembrar que peão também chega no fim do tabuleiro."*).

---

## Mecânicas que a linha "Casos policiais" pede (para a coordenação)
| Mecânica | Status | Casos | Observação |
|---|---|---|---|
| Opção de novo jogo "Casos policiais" + flag `adulto` no contrato | ❌ | todos | Desligada: estes casos nunca aparecem |
| **Missão noturna da polícia:** casa bem iluminada por dentro, luz vermelha e azul de sirene piscando pelas janelas (só reflexos; as viaturas não aparecem) | ❌ (modo `noite` e luzes do robô ✅) | todos menos 5 | Luzes coloridas animadas atrás das janelas + reflexo no chão (SSR já existe) |
| Fato curto do scanner numa pista ("sapato tamanho 44", "marca de pneu largo", "cinza de charuto", "fora do lugar") | ❌ (scanner ✅) | todos | Limpar sem escanear apaga o fato. Sem caderninho |
| Três perguntas na entrega (Quem / Arma / Cômodo), listas do episódio, bônus por acerto, erro gentil | ❌ | todos | Substitui o minigame só da arma (`cena_crime`, `WEAPONS`) |
| Objetos que voltam ao lugar ao limpar (e entram na lista de armas) | ❌ | todos | Já pedido para a `cena_crime` |
| Sujeiras de cena: contorno de giz, fita, pó de digital, plaquinhas, mancha de sangue estilizada | ❌ | todos | Plaquinhas: obstáculo leve que não se aspira |
| Peça de xadrez como pista recorrente (uma por cena) | ❌ | todos | Um objeto pequeno com o fato do scanner |
| Pista visível só sob a lanterna | ❌ (lanterna ✅) | 10 | Cera |
| Casa que lembra o que você deixou na visita anterior + bandeira "pistas deixadas" | ❌ | 5-8 | |
| Itens de lembrança no hub (peão, charuto, rei) | ❌ | 12 | Combina com "decorar o hub" |

## Forma dos dados (acréscimo ao `ARCS` do `lore.md`)
Cada caso tem o e-mail com as pessoas, as pistas (fato do scanner) e as três perguntas com a resposta.

```gdscript
{"id": &"jardim_inverno", "type": &"cena_crime", "size": "M", "adult": true, "night_sirens": true,
 "email": "...",                       # the story: who came, how, what they wore, where they went
 "people": [&"carteiro", &"iris", &"tiago", &"valter"],
 "rooms": [&"jardim_inverno", &"sala", &"quarto", &"cozinha", &"varanda", &"garagem"],
 "clues": [                            # placed by HouseGen; the scanner shows `fact`; cleaning before scanning erases it
	{"id": &"pneu_van", "where": &"jardim_inverno", "kind": &"marca_pneu", "fact": "Marca de pneu largo"},
	{"id": &"sapato_44", "where": &"jardim_inverno", "kind": &"pegadas_sapato", "fact": "Sapato de trabalho nº 44"},
	{"id": &"vaso", "where": &"jardim_inverno", "kind": &"objeto", "fact": "Vaso pesado fora do lugar, base lascada"},
	{"id": &"salto", "where": &"sala", "kind": &"pegadas_salto", "fact": "Salto alto", "red_herring": true},
	{"id": &"bispo", "where": &"jardim_inverno", "kind": &"peca_xadrez", "fact": "Bispo branco, longe de qualquer tabuleiro"}],
 "questions": {
	"quem": {"options": &"people", "answer": &"carteiro"},
	"arma": {"options": [&"tesoura_poda", &"vaso", &"regador", &"pa"], "answer": &"vaso"},
	"comodo": {"options": [&"jardim_inverno", &"sala", &"garagem", &"varanda"], "answer": &"jardim_inverno"}},
 "bonus_per_answer": 0.15}
```

## Em aberto para o Matheus
1. **Nome da agência:** Divisão Lupa (sugestão), DECIFRA, Agência Ômega ou BNCG?
2. **Tamanho da sequência:** os 12 contratos, ou cortar (ex.: 2 casos do Bastos em vez de 4)?
3. **Mistério invertido (Quarto 204):** limpar para o assassino sem saber, na visita 1, está no tom ou pesa demais?
4. **Sangue estilizado:** entra nos casos policiais (manchas cartunescas), ou nem lá?
