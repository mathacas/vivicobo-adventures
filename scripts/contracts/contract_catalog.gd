class_name ContractCatalog
extends RefCounted
## Cleaning contracts for the Serviços mode (planos/casas_procedurais.md): WHO hires you (household), WHAT
## kind of job (type), twists (modifiers), the house style, and the client's "email" in pt-BR. Pure data
## and one generator; no nodes, no economy calls. The contract terminal / level select reads
##   ContractCatalog.generate(seed, opts) -> Dictionary
## and the house generator (HouseGen) builds the level from the same dictionary. Same seed = same contract.
##
## Contract dictionary:
##   seed, size ("PP" kitnet / "P" / "M" / "G" / "GG" huge), household (id), type (id), modifiers (Array[StringName]), style (id),
##   client (name), title, email (pt-BR paragraph), dirt (Array[StringName] tags for the generator),
##   tasks (Array of {id, text, tool, required, pay}), base_pay, time_limit (s, 0 = none), dark (bool),
##   rooms (Dictionary: bedrooms, kids (Array of {age, gender}), open_kitchen, office)
## Player-facing text is pt-BR.

## Tools a task may ask for (Robot.items keys); a task whose tool the player lacks is still listed,
## so the card can show the padlock (human: optional tasks never block the contract).
const TOOLS := [&"aspirador", &"agua", &"desengordurante", &"cera", &"thinner", &"cortador", &"secador"]

## Households: who lives there. rooms: bedrooms (min, max); kids: how many (min, max); dirt tags they leave;
## styles they like (weights); names to sign the email.
const HOUSEHOLDS := {
	&"solteiro": {"label": "Mora sozinho", "bedrooms": [1, 1], "kids": [0, 0], "dirt": [&"migalhas", &"louca", &"roupas"],
		"styles": {&"moderna": 3, &"hippie": 2, &"gotica": 1}, "names": ["Rafael", "Bia", "Léo", "Carol", "Diego"]},
	&"casal": {"label": "Casal", "bedrooms": [1, 2], "kids": [0, 0], "dirt": [&"vinho", &"migalhas"],
		"styles": {&"moderna": 3, &"classica": 2, &"praia": 1}, "names": ["Ana e Paulo", "Ju e Marcos", "Lia e Tom"]},
	&"familia_bebe": {"label": "Família com bebê", "bedrooms": [2, 2], "kids": [1, 1], "baby": true,
		"dirt": [&"papinha", &"brinquedos", &"leite"], "styles": {&"moderna": 2, &"classica": 2},
		"names": ["Família Souza", "Família Lima", "Família Rocha"]},
	&"familia": {"label": "Família", "bedrooms": [2, 3], "kids": [1, 2], "dirt": [&"brinquedos", &"giz_parede", &"lama", &"migalhas"],
		"styles": {&"classica": 2, &"portuguesa": 2, &"moderna": 1, &"rustica": 1}, "names": ["Família Oliveira", "Família Costa", "Família Pereira"]},
	&"familia_pet": {"label": "Família com cachorro", "bedrooms": [2, 3], "kids": [0, 2], "pet": &"cachorro",
		"dirt": [&"pelo", &"pegadas", &"lama", &"brinquedos"], "styles": {&"rustica": 2, &"classica": 1, &"praia": 1},
		"names": ["Família Ribeiro", "Família Alves", "Família Martins"]},
	&"gateira": {"label": "Mora com gatos", "bedrooms": [1, 2], "kids": [0, 0], "pet": &"gato",
		"dirt": [&"pelo", &"areia", &"vasos"], "styles": {&"hippie": 2, &"gotica": 2, &"classica": 1}, "names": ["Dona Lurdes", "Teca", "Seu Arlindo"]},
	&"avos": {"label": "Avós", "bedrooms": [2, 2], "kids": [0, 0], "dirt": [&"plantas", &"migalhas", &"tapetes"],
		"styles": {&"portuguesa": 3, &"classica": 2, &"barroca": 1}, "names": ["Vó Cida e Vô Zé", "Dona Neide", "Seu Antônio"]},
	&"estudantes": {"label": "Estudantes dividindo", "bedrooms": [2, 3], "kids": [0, 0], "dirt": [&"louca", &"salgadinho", &"festa", &"roupas"],
		"styles": {&"hippie": 2, &"moderna": 1}, "names": ["República Tô Nem Aí", "Galera do 302", "Os Calouros"]},
	# the rug collector (human): lives alone with a huge sala carpeted in odd rugs; only ever books "colecao_tapetes"
	&"colecionador": {"label": "Colecionador de tapetes", "bedrooms": [1, 1], "kids": [0, 0], "dirt": [], "only_type": &"colecao_tapetes",
		"styles": {&"classica": 2, &"barroca": 2, &"hippie": 1}, "names": ["Seu Orlando", "Dona Zuleica", "Sr. Abdias"]},
	# the police (human): clean up a crime scene after forensics. Cozy, never gory: a burglary, the mess the
	# thieves and the forensics team left (boot prints, fingerprint powder, a chalk outline of the stolen vase, tape).
	# the vase collector (human): little tables of every size and shape crowded with vases; bump a table and the
	# vases wobble, maybe fall and break (a loss per vase, the pay can go negative: a debt). Only books "colecao_vasos".
	&"colecionador_vasos": {"label": "Colecionadora de vasos", "bedrooms": [1, 1], "kids": [0, 0], "dirt": [&"po_grosso"], "only_type": &"colecao_vasos",
		"styles": {&"classica": 2, &"barroca": 2, &"portuguesa": 1}, "names": ["Dona Porcelana", "Seu Cerâmico", "Madame Vasconcelos"]},
	# the painter (human): a career told through returning visits, from a bedroom at his parents' to a grand studio.
	# Wet paint sticks to the wheels and spreads (plan a path back), dried paint needs thinner, buckets tip over.
	&"artista": {"label": "Artista", "bedrooms": [1, 1], "kids": [0, 0], "dirt": [], "only_type": &"atelie",
		"styles": {&"hippie": 3, &"moderna": 1}, "names": ["Caio Pincel", "Lua Aquarela", "Beto Guache"]},
	# the domino master (human): a championship layout snakes through the house like a maze; the job is in a far room
	# (the kitchen), so the robot threads the maze there and back, best in precision mode. Touch one: chain fall.
	&"domino": {"label": "Mestre do dominó", "bedrooms": [1, 1], "kids": [0, 0], "dirt": [&"migalhas", &"louca"], "only_type": &"labirinto_domino",
		"styles": {&"moderna": 2, &"classica": 1}, "names": ["Seu Dominguinhos", "Dona Pedrita", "Mestre Carreira"]},
	&"policia": {"label": "Polícia", "bedrooms": [1, 2], "kids": [0, 0], "dirt": [], "only_type": &"cena_crime",
		"styles": {&"classica": 2, &"moderna": 2, &"gotica": 1}, "names": ["Delegado Moraes", "Delegada Ivone", "Inspetor Bastos"]},
	# the mafia (human: internal categories "policia" and "mafia"; noir film talk, "you clean up other people's mess")
	&"mafia": {"label": "A máfia", "bedrooms": [1, 2], "kids": [0, 0], "dirt": [], "only_type": &"antes_da_policia",
		"styles": {&"gotica": 2, &"classica": 1, &"barroca": 1}, "names": ["Don Vittorio", "Dona Carmela", "O Contador"]},
}

## Job types. pay: base multiplier; furniture: "full" / "fixed" (moving out: only fixed pieces and boxes) /
## "dusty" (abandoned: sheets on the furniture); dirt_extra: added tags; focus: what the 100% counts.
const TYPES := {
	&"padrao": {"title": "Faxina completa", "pay": 1.0, "furniture": "full", "dirt_extra": [], "weight": 6},
	&"mudanca": {"title": "Entrega de mudança", "pay": 0.9, "furniture": "fixed", "dirt_extra": [&"caixas", &"fita"],
		"weight": 2, "focus": "chao"},
	&"abandonada": {"title": "Casa fechada há anos", "pay": 1.4, "furniture": "dusty", "dirt_extra": [&"teia", &"po_grosso"],
		"weight": 1, "min_size": "M"},
	&"tapete": {"title": "Lavagem de tapete", "pay": 0.7, "furniture": "full", "dirt_extra": [&"tapete_persa"],
		"weight": 2, "focus": "tapete", "one_room": true},
	&"relogio": {"title": "Visita chegando", "pay": 1.3, "furniture": "full", "dirt_extra": [], "weight": 2, "time": [240, 420]},
	&"retorno": {"title": "Cliente de volta", "pay": 1.1, "furniture": "full", "dirt_extra": [], "weight": 0},  # only from a past client
	# the rug collector's job: a big sala full of rugs of every shape and pattern; each rug is one task. Returning visits
	# roll an episode: "nova_colecao" (many tiny rugs) or "gigante" (one huge rug). rugs: see _rug_set().
	&"colecao_tapetes": {"title": "Coleção de tapetes", "pay": 1.25, "furniture": "full", "dirt_extra": [], "weight": 0, "focus": "tapete"},
	# the vase collector's job: clean a sala full of wobbly tables and vases without breaking them (contract.tables)
	&"colecao_vasos": {"title": "Sala dos vasos", "pay": 1.4, "furniture": "full", "dirt_extra": [], "weight": 0, "fragile": true},
	# the painter's job; contract.stage picks the place (ATELIE_STAGES), growing with each return visit
	&"atelie": {"title": "Ateliê", "pay": 1.2, "furniture": "full", "dirt_extra": [&"tinta_molhada", &"tinta_seca"], "weight": 0},
	# the domino job: only the target room is dirty; the way there and back is a domino maze (contract.domino)
	&"labirinto_domino": {"title": "Labirinto de dominó", "pay": 1.3, "furniture": "full", "dirt_extra": [], "weight": 0, "fragile": true},
	# the police job: a house after a burglary and the forensics visit
	&"cena_crime": {"title": "Cena do crime", "pay": 1.35, "furniture": "full", "dirt_extra": [&"pegadas_bota", &"po_digital", &"giz_contorno", &"fita_policial"], "weight": 0},
	# the other side (human): a shady client pays you to clean a scene BEFORE the police arrive. Timed; the house is a
	# mess, but only the EVIDENCE counts: the player judges what matters (stains, casings, prints) and skips the rest.
	&"antes_da_policia": {"title": "Antes da polícia chegar", "pay": 1.6, "furniture": "full", "dirt_extra": [&"mancha_vermelha", &"cartuchos", &"pegadas_bota", &"digitais", &"vidro"],
		"weight": 0, "time": [180, 300], "evidence": true},
}

## Twists, each with the chance it rolls and its pay multiplier.
const MODIFIERS := {
	&"noite": {"label": "Sem luz", "hint": "A luz caiu: leve a lanterna.", "chance": 0.12, "pay": 1.25},   # the dark variant: visor, flashlight, LED
	&"alergico": {"label": "Alérgico", "hint": "Precisa do Sabão Plus (antialérgico). O sabão comum dá alergia.", "chance": 0.1, "pay": 1.1},
	&"frageis": {"label": "Frágil", "hint": "Não derrube nada.", "chance": 0.12, "pay": 1.15},
	&"capricho": {"label": "Exigente", "hint": "5 estrelas pagam 30% a mais (em vez de 20%).", "chance": 0.1, "pay": 1.0},
	# lost and found (human): the client lost things; look-alike decoys lie around the house. Suck the right ones up
	# (they stick to the robot), drop them in the delivery zone by the dock; the result reveals right / partial / wrong.
	&"achados": {"label": "Perdeu coisas", "hint": "O cliente perdeu algumas coisas. Ache as certas e deixe na zona de entrega.", "chance": 0.15, "pay": 1.0},
}

## House styles (the sets: floors, walls, palette, decor) live in HouseStyles; this only lists the ids.
const STYLES := [&"moderna", &"portuguesa", &"hippie", &"classica", &"barroca", &"gotica", &"rustica", &"praia"]

## What each dirt tag asks for: [task text, tool, required]. Required ones count for 100%.
const DIRT_TASKS := {
	&"migalhas": ["Aspirar as migalhas", &"aspirador", true],
	&"louca": ["Limpar a bagunça da cozinha", &"agua", true],
	&"roupas": ["Recolher as roupas do chão", &"aspirador", false],
	&"vinho": ["Tirar as manchas de vinho", &"desengordurante", true],
	&"papinha": ["Limpar a papinha do chão", &"agua", true],
	&"leite": ["Secar o leite derramado", &"secador", false],
	&"brinquedos": ["Arrumar os brinquedos", &"aspirador", false],
	&"giz_parede": ["Tirar o rabisco da parede (sai com o chão limpo)", &"agua", false],
	&"lama": ["Lavar a lama", &"agua", true],
	&"pelo": ["Aspirar os pelos", &"aspirador", true],
	&"pegadas": ["Lavar as pegadinhas", &"agua", true],
	&"areia": ["Varrer a areia da caixinha", &"aspirador", true],
	&"vasos": ["Recolher a terra dos vasos", &"aspirador", true],
	&"plantas": ["Recolher as folhas", &"secador", false],
	&"tapetes": ["Lavar os tapetes", &"agua", true],
	&"salgadinho": ["Aspirar o salgadinho", &"aspirador", true],
	&"festa": ["Raspar os chicletes e o confete grudado", &"thinner", true],
	&"caixas": ["Limpar em volta das caixas", &"aspirador", true],
	&"fita": ["Raspar a fita do chão", &"thinner", true],
	&"teia": ["Tirar as teias", &"secador", true],
	&"po_grosso": ["Tirar o pó grosso", &"aspirador", true],
	&"tapete_persa": ["Lavar o tapete persa (2 passadas, com cuidado)", &"agua", true],
	&"tinta_molhada": ["Limpar a tinta molhada (sem espalhar!)", &"agua", true],
	&"tinta_seca": ["Raspar a tinta seca", &"thinner", true],
	&"tinta_carpete": ["Lavar a tinta do carpete com sabão", &"desengordurante", true],  # carpet paint: soap, never thinner (human)
	&"pegadas_bota": ["Lavar as pegadas de bota", &"agua", true],
	&"po_digital": ["Aspirar o pó de digital da perícia", &"aspirador", true],
	&"giz_contorno": ["Apagar o contorno de giz", &"agua", true],
	&"fita_policial": ["Raspar a fita da polícia", &"thinner", false],
	&"mancha_vermelha": ["Sumir com as manchas vermelhas", &"desengordurante", true],
	&"cartuchos": ["Aspirar os cartuchos do chão", &"aspirador", true],
	&"digitais": ["Limpar as marcas de mão", &"agua", true],  # handprints on the floor: readable from the camera (human)
	&"vidro": ["Aspirar o vidro quebrado", &"aspirador", true],
}
## Bonus tasks any contract may add (never required). Drying is never a task: it is part of washing (human).
const EXTRAS := [
	["Bônus: encerar a madeira", &"cera", 0.25],
	["Bônus: aparar a grama", &"cortador", 0.15],
]

const SIZE_PAY := {"PP": 70, "P": 120, "M": 220, "G": 360, "GG": 520}  ## base Vivico Tokens before multipliers (~by floor area: kitnet ~23 m², GG 128-166 m²)
const SIZE_TIME := {"PP": 0.6, "P": 1.0, "M": 1.5, "G": 2.2, "GG": 3.0}  ## time limit multiplier (timed jobs)
const SIZE_MORE := {"PP": 0, "P": 0, "M": 2, "G": 4, "GG": 6}  ## extra rugs / vase tables by size
const SIZE_ROLL := {"PP": 3, "P": 4, "M": 4, "G": 2, "GG": 1}  ## roll weights; GG only once progress >= GG_FROM (opts "progress")
const GG_FROM := 0.4

## Email pieces: [opening], {household: situation}, {type: request}, [closing]. {name} = signature.
const OPEN := ["Oi! Vi seu anúncio no jornal.", "Olá, um vizinho indicou o seu robozinho.", "Boa tarde! Achei seu cartão na padaria.",
	"Oi, tudo bem? Vi seu anúncio no mural do prédio."]
const SITUATION := {
	&"solteiro": "Moro sozinho e a semana foi corrida demais. A casa ficou do jeito que você imagina.",
	&"casal": "Somos um casal e tivemos um jantar com amigos ontem. Sobrou bastante coisa pra limpar.",
	&"familia_bebe": "Temos um bebê em casa e, sinceramente, a papinha está em todo lugar.",
	&"familia": "Somos uma família com criança pequena, e o chão virou parque de diversões.",
	&"familia_pet": "Nosso cachorro descobriu a lama do quintal e trouxe ela pra dentro de casa.",
	&"gateira": "Moro com meus gatos, que soltam pelo como se não houvesse amanhã.",
	&"avos": "Os netos passaram as férias aqui. A casa está cheia de lembranças... e de sujeira.",
	&"estudantes": "Somos estudantes dividindo a casa e teve uma festinha. O contrato de aluguel não gostou.",
	&"colecionador": "Sou colecionador de tapetes. Talvez um pouco demais: já não sobra chão sem tapete aqui em casa.",
	&"colecionador_vasos": "Coleciono vasos há quarenta anos. Cada um tem uma história, e cada um tem um preço.",
	&"artista": "Sou artista! Bom, tentando ser. A inspiração vem e a tinta vai... pra todo lado.",
	&"domino": "Sou campeão de dominó e montei meu recorde pela casa inteira. Inteira mesmo.",
	&"policia": "Aqui é da delegacia. Me disseram que você é o melhor do ramo... e eu preciso do melhor. Teve um crime numa casa ontem à noite e a perícia já foi embora.",
	&"mafia": "Não importa quem eu sou. Ouvi dizer que você é quem limpa a sujeira dos outros sem fazer perguntas. Um cliente meu teve uma noite... complicada.",
}
const REQUEST := {
	&"padrao": "Preciso da casa inteira brilhando.",
	&"mudanca": "Estamos de mudança e o próximo morador chega amanhã. Só ficaram os móveis fixos e umas caixas: o chão precisa ficar impecável.",
	&"abandonada": "Herdei uma casa que ficou fechada por anos. Tem pó e teia de aranha por todo lado. Não precisa reformar nada, só deixar habitável.",
	&"tapete": "Preciso de um cuidado especial com o nosso tapete persa, que está bem encardido. A gente adora esse tapete: lave com carinho, duas vezes se precisar.",
	&"relogio": "Tenho visita chegando daqui a pouco! Por favor, seja rápido.",
	&"retorno": "Você fez um trabalho ótimo da última vez. Aconteceu de novo, pode voltar?",
	&"colecao_tapetes": "Preciso que você lave TODOS os meus tapetes. Cada um é especial, então cuidado com eles!",
	&"colecao_vasos": "Preciso da sala limpinha, com todo o cuidado do mundo. Se quebrar algum vaso... bem, a gente acerta as contas depois.",
	&"atelie": "Preciso de alguém que limpe tinta sem fazer mais lambança. Boa sorte!",
	&"labirinto_domino": "Preciso que você limpe a cozinha. Só que... pra chegar lá, vai ter que passar pelo meu dominó. Se derrubar UMA peça, cai tudo. Sem pressão!",
	&"cena_crime": "O lugar ficou cheio de pegadas, pó de digital e fita. Deixe tudo brilhando. Ah, e mantenha os olhos abertos: na entrega eu vou querer saber o que você viu por lá.",
	&"antes_da_policia": "A polícia chega em poucos minutos. Não precisa deixar a casa bonita: precisa sumir com o que importa. Manchas, cartuchos, marcas de mão, pegadas, vidro. Você sabe do que eu estou falando.",
}
## Returning-collector episodes: the email request for each (replaces REQUEST).
const EPISODE_TEXT := {
	&"primeira": "Preciso que você lave TODOS os meus tapetes. Cada um é especial, então cuidado com eles!",
	&"mais": "Lembra de mim? Os tapetes sujaram de novo... e eu comprei mais alguns. Pode vir?",
	&"nova_colecao": "Comprei uma coleção nova: um monte de tapetinhos pequenininhos! Estão espalhados pela sala toda.",
	&"gigante": "Fiz a compra da minha vida: um tapete GIGANTE. Ocupa a sala inteira. Preciso dele limpinho!",
	# comedy (human): a collection of absurd rugs: a runner so long it snakes through the room, and some minuscule ones
	&"exotica": "Arrematei uma coleção EXÓTICA num leilão. Um dos tapetes é tão comprido que dá a volta na sala. Os outros... bom, você vai ver. Traz uma lupa.",
}
## The crime-scene minigame (human): one of these was the weapon. It lies out in the open at the scene, with clues
## near it; cleaning the room puts every object back home (drawer, knife block, rack), so a player who cleans
## without looking cannot check any more. On delivery the client asks which it was. Cozy: never any blood.
## [id, label, home (where cleaning puts it back), clue (what marks the floor near it)].
const WEAPONS := [
	[&"faca", "Faca", "faqueiro", "migalhas de bolo"], [&"taco", "Taco de beisebol", "suporte do taco", "marca de bola na parede"],
	[&"frigideira", "Frigideira", "gaveta de panelas", "gordura no chão"], [&"castical", "Castiçal", "aparador", "pingos de cera"],
	[&"guarda_chuva", "Guarda-chuva", "cabideiro", "poça d'água"], [&"vaso", "Vaso de planta", "janela", "terra espalhada"],
]

## Lost things (achados): [id, base noun, {trait: [values]}]. The wanted one gets one value per trait; decoys differ in
## at least one trait (same noun), so the player must read the description.
const LOST_KINDS := [
	[&"anel", "o anel", {"joia": ["verde", "azul", "vermelha", "branca"], "forma": ["redonda", "quadrada", "de coração"]}],
	[&"chave", "a chave", {"cor": ["dourada", "prateada", "de cobre"], "chaveiro": ["de patinho", "de estrela", "sem chaveiro"]}],
	[&"brinco", "o brinco", {"metal": ["dourado", "prateado"], "forma": ["de argola", "de pérola", "de gota"]}],
	[&"botao", "o botão do casaco", {"cor": ["marrom", "preto", "vermelho"], "furos": ["de 2 furos", "de 4 furos"]}],
]

## The painter's career, one stage per visit (past_client.visits): [id, place, size, carpet?, buckets, canvases, email].
const ATELIE_STAGES := [
	[&"quarto_pais", "o quarto na casa dos pais", "P", true, 1, 1, "Ainda moro com meus pais e pinto no meu quarto. Pinguei tinta no carpete todo e minha mãe não pode ver!"],
	[&"kitnet", "a kitnet", "P", false, 2, 2, "Saí da casa dos meus pais! Minha kitnet virou estúdio, e o chão virou paleta."],
	[&"casinha", "a casinha", "M", false, 3, 4, "Vendi uns quadros e aluguei uma casinha. Mais espaço, mais tinta, mais bagunça."],
	[&"atelie", "o ateliê", "M", false, 4, 6, "Agora tenho um ateliê de verdade! Tem exposição semana que vem e o chão está um desastre."],
	[&"atelie_grande", "o grande ateliê", "G", false, 6, 10, "Quem diria: virei um artista famoso. Meu ateliê é enorme e, sinceramente, minha bagunça também."],
]

## Rug kinds for the collector: [id, name, pile] (pile: "fino" flat-weave, "alto" shaggy, "fofo" plush).
const RUG_KINDS := [
	[&"persa", "persa", "fino"], [&"indiano", "indiano", "fino"], [&"ingles", "inglês", "fino"], [&"patinho", "de patinho", "fofo"],
	[&"banheiro", "de banheiro", "fofo"], [&"felpudo", "felpudo", "alto"], [&"pano", "de pano", "fino"], [&"kilim", "kilim", "fino"],
]
## Rug shapes (HouseGen / the rug system draw them): rect, square, round, oval, s (an S curve), cloud, star.
const RUG_SHAPES := [&"retangular", &"quadrado", &"redondo", &"oval", &"s", &"nuvem", &"estrela"]
const SHAPE_WORD := {&"s": "em S", &"nuvem": "de nuvem", &"estrela": "de estrela", &"serpente": "quilométrico", &"zigue_zague": "em zigue-zague"}
## Organic runners (human): "serpente" = a long spline runner (size = length along the curve), "zigue_zague". Not in
## RUG_SHAPES yet: rolled only by episodes until the tapete session ships Rug support for them.
const CLOSE := ["Obrigado desde já!", "Conto com você!", "Pago bem pelo capricho.", "Abraço!"]


## A contract from `seed`. opts: size (rolled by _roll_size: progress 0..1 makes GG possible), progress, type (force one), owned_tools (Array: marks the
## tasks you can do now; the card shows a padlock on the rest), past_client (Dictionary from an earlier
## contract: makes a "retorno").
static func generate(seed: int, opts := {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var size: String = opts.get("size", _roll_size(rng, float(opts.get("progress", 0.0))))
	var past: Dictionary = opts.get("past_client", {})
	var hh_id: StringName = past.get("household", _pick_weighted(rng, _uniform(HOUSEHOLDS.keys())))
	var hh: Dictionary = HOUSEHOLDS[hh_id]
	var type_id: StringName = opts.get("type", &"retorno" if not past.is_empty() else _pick_type(rng, size))
	if hh.has("only_type") and not opts.has("type"):
		type_id = hh.only_type  # the collector always books his rugs, returning or not
	var tp: Dictionary = TYPES[type_id]
	var style: StringName = past.get("style", _pick_weighted(rng, hh.styles))
	var client: String = past.get("client", hh.names[rng.randi() % hh.names.size()])
	# rooms
	var bedrooms := rng.randi_range(hh.bedrooms[0], hh.bedrooms[1])
	if size in ["PP", "P"]:
		bedrooms = mini(bedrooms, 1 if hh.kids[1] == 0 else 2)
	var kids: Array = []
	for i in rng.randi_range(hh.kids[0], hh.kids[1]):
		kids.append({"age": 1 if hh.get("baby", false) else rng.randi_range(4, 15), "gender": [&"menino", &"menina"][rng.randi() % 2]})
	var rooms := {"bedrooms": bedrooms, "kids": kids, "open_kitchen": style in [&"moderna", &"hippie", &"praia"] or rng.randf() < 0.3,
		"office": hh_id in [&"casal", &"solteiro"] and not size in ["PP", "P"] and rng.randf() < 0.5, "pet": hh.get("pet", &""),
		"pets": 0 if hh.get("pet", &"") == &"" else 1 + int(rng.randf() < 0.45)}
	# modifiers
	var mods: Array[StringName] = []
	var pay_mul: float = tp.pay
	for m: StringName in MODIFIERS:
		if m == &"alergico" and type_id in [&"tapete", &"colecao_tapetes"]:
			continue  # rug washing needs soap
		if rng.randf() < float(MODIFIERS[m].chance):
			mods.append(m)
			pay_mul *= float(MODIFIERS[m].pay)
	# dirt and tasks
	var dirt: Array[StringName] = []
	for d: StringName in hh.dirt:
		if type_id == &"abandonada":
			break  # years closed: dust and cobwebs only
		if type_id != &"mudanca" or d in [&"lama", &"pegadas", &"pelo"]:  # moving out: the stuff left, not the mess
			dirt.append(d)
	for d: StringName in tp.dirt_extra:
		if not d in dirt:
			dirt.append(d)
	if type_id == &"tapete":
		dirt = [&"tapete_persa"]
	var owned: Array = opts.get("owned_tools", TOOLS)
	var rugs: Array = []
	var episode := &""
	var lost := _lost_items(rng) if &"achados" in mods else {}
	var stage := {}
	if type_id == &"atelie":
		var st: Array = ATELIE_STAGES[clampi(int(past.get("visits", 0)), 0, ATELIE_STAGES.size() - 1)]
		stage = {"id": st[0], "place": st[1], "size": st[2], "carpet": st[3], "buckets": st[4], "canvases": st[5]}
		size = st[2]
		if st[3]:  # the carpeted bedroom: paint on the carpet is a soap job
			dirt = dirt.filter(func(d): return d != &"tinta_seca")
			dirt.append(&"tinta_carpete")
	var domino := {}
	if type_id == &"labirinto_domino":
		domino = {"target": &"cozinha", "corridor": snappedf(rng.randf_range(0.5, 0.75), 0.05), "turns": rng.randi_range(3, 6), "chains": rng.randi_range(1, 3)}
	var tables: Array = _vase_tables(rng, size) if type_id == &"colecao_vasos" else []
	var mystery := {}
	if type_id == &"cena_crime":
		mystery = _mystery(rng)
	if type_id == &"colecao_tapetes":
		episode = &"primeira" if past.is_empty() else [&"nova_colecao", &"gigante", &"mais", &"exotica"][rng.randi() % 4]
		rugs = _rug_set(rng, size, episode)
	var tasks: Array = _rug_tasks(rugs, owned) if not rugs.is_empty() else _room_tasks(type_id, dirt, rooms, hh_id, owned)
	if tp.get("evidence", false):  # only the evidence counts: one task per kind, the rest of the mess is noise
		tasks = []
		for d: StringName in tp.dirt_extra:
			var t: Array = DIRT_TASKS[d]
			tasks.append({"id": d, "text": t[0], "tool": t[1], "tools": [t[1]], "required": true, "pay": 0.0, "locked": not t[1] in owned, "evidence": true})
	for e: Array in EXTRAS:
		if not type_id in [&"tapete", &"mudanca", &"colecao_tapetes", &"cena_crime", &"antes_da_policia"] and rng.randf() < 0.45:
			tasks.append({"id": StringName("extra_" + str(e[1])), "text": e[0], "tool": e[1], "required": false, "pay": e[2], "locked": not e[1] in owned})
	if not domino.is_empty():
		tasks = tasks.filter(func(t): return str(t.id) == "comodo_cozinha")
		tasks.append({"id": &"sem_derrubar", "text": "Não derrubar o dominó", "tool": &"", "required": true, "pay": 0.0, "locked": false, "penalty": true})
	if not tables.is_empty():
		tasks.append({"id": &"sem_quebrar", "text": "Não quebrar nenhum vaso", "tool": &"", "required": true, "pay": 0.0, "locked": false, "penalty": true})
	if &"alergico" in mods:
		tasks.append({"id": &"sem_sabao", "text": "Precisa do Sabão Plus", "tool": &"", "required": true, "pay": 0.0, "locked": false, "penalty": true})
	var time_limit := 0
	if tp.has("time"):
		time_limit = rng.randi_range(tp.time[0], tp.time[1]) * float(SIZE_TIME.get(size, 1.0))
	# an abandoned house has no life in it: its story replaces the household's
	var situation: String = "" if type_id == &"abandonada" else SITUATION[hh_id] + " "
	var request: String = EPISODE_TEXT[episode] if EPISODE_TEXT.has(episode) else REQUEST.get(type_id, "")
	if not stage.is_empty():
		request = ATELIE_STAGES[clampi(int(past.get("visits", 0)), 0, ATELIE_STAGES.size() - 1)][6]
	var noir := type_id in [&"cena_crime", &"antes_da_policia"]  # film-noir talk: no friendly opening, a dry sign-off
	var opening: String = "" if noir else OPEN[rng.randi() % OPEN.size()] + " "
	var closing: String = "Não me decepcione." if noir else CLOSE[rng.randi() % CLOSE.size()]
	var email := "%s%s%s %s\n— %s" % [opening, situation, request, closing, client]
	if not lost.is_empty():
		email += "\n\nP.S.: perdi %s. Se achar, deixa do lado da base?" % _lost_phrase(lost.wanted)
	if &"noite" in mods:
		email += "\n\nP.S.: a luz da casa caiu. Leve sua lanterna!"
	return {
		"seed": seed, "size": size, "household": hh_id, "household_label": _who(hh_id, kids, rooms), "modifier_hints": mods.map(func(m): return MODIFIERS[m].hint), "tags": _tags(type_id, mods, not past.is_empty()), "type": type_id, "title": tp.title,
		"modifiers": mods, "modifier_labels": mods.map(func(m): return MODIFIERS[m].label), "style": style, "client": client,
		"email": email, "dirt": dirt, "tasks": tasks, "base_pay": int(round(SIZE_PAY.get(size, SIZE_PAY["P"]) * pay_mul)),
		"time_limit": time_limit, "dark": &"noite" in mods, "rooms": rooms, "furniture": tp.furniture,
		"rugs": rugs, "episode": episode, "mystery": mystery, "lost": lost, "tables": tables, "stage": stage, "visits": int(past.get("visits", 0)), "domino": domino,
	}


## Results pay (human: a ledger per ROOM, gains first). Each room that started dirty holds a share
## S = base_pay x its floor area / the dirty rooms' area (the shares add up to base_pay). f = 0..1 of
## the room's starting dirt gone (every kind, CleanRewards.measure):
##   f >= DONE_F "Cozinha · completa" +S (gain); 0.3 <= f < DONE_F "Sala · 60%" +S x room_credit(f)
##   (partial); f < 0.3 "Banheiro · não limpou" -LEFT_PENALTY x S (loss).
## So delivering at once or cleaning 12 % of the house pays 0 (the total is floored at 0).
## Heavier dirt cleaned pays a bonus on top: base_pay x rate x (cleaned share)^1.5.
const DONE_F := 0.95
const LEFT_PENALTY := 0.25
const LOST_ALL := 0.25    ## every lost item the client asked for, on the pad
const LOST_PART := 0.12   ## x the share found, when only some are
const LOST_WRONG := 0.05  ## each look-alike decoy left on the pad
const SOAP_WRONG := 0.2  ## the regular soap used at an allergic client (only the antiallergic one is accepted)
const HEAVY := {&"oleo": 0.10, &"tinta_seca": 0.10, &"patinha": 0.06, &"tapete": 0.10, &"cera": 0.10}
const KIND_WORDS := {
	&"poeira": "poeira", &"mancha": "manchas", &"oleo": "óleo", &"tinta": "tinta fresca", &"tinta_seca": "tinta seca",
	&"pelo": "pelos", &"bolinha": "bolinhas de pelo", &"patinha": "patinhas de lama", &"tapete": "tapete", &"cera": "cera",
}
const BONUS_WORDS := {&"oleo": "óleo", &"tinta_seca": "tinta seca", &"patinha": "lama das patinhas", &"tapete": "tapete lavado", &"cera": "cera na madeira"}


## A room's share of the pay: 0 up to 30 % of its dirt gone, then a steep curve to 1 at 100 %.
static func room_credit(f: float) -> float:
	if f >= 0.999:
		return 1.0
	return pow(maxf(0.0, (f - 0.3) / 0.7), 1.5)


## Stars 0..5 from the result. clean: 0..1 credit of the required work (mean room_credit); extras: 0..1
## of the bonus tasks done; time_left: s (relogio) or -1; penalties: count (a broken vase, soap at an
## allergic client). Nothing earned (delivered at once, a few % done) = 0 stars (human).
static func stars(clean: float, extras: float, time_left: float, penalties: int) -> int:
	if clean < 0.005:
		return 0
	var s := 1.0 + clean * 3.0 + extras * 1.0
	if time_left == 0.0:
		s -= 1.0
	s -= penalties
	if clean < 0.999:
		s = minf(s, 4.0)  # 5 stars only at 100%
	return clampi(int(floor(s + 0.001)), 1, 5)


## The payout for the end screen. measure: CleanRewards.measure() ({rooms: [{name, task, f, kinds, area}],
## heavy: {kind: 0..1}}) or a plain 0..1 (the whole house as one room). vases: [{label, amount}] broken vases
## (the only losses that may take it below 0: "debt"); dropped: item ids on the LostDrop pad (achados rows). named_losses:
## [{label, amount}] other named losses (CleanRewards: the regular soap at an allergic client).
## Returns {rows, lines, total, stars, clean, credit}:
##   rows: ordered [{label, amount, kind, room?, f?, note?}]: kind "gain" / "partial" (rooms, best first),
##         "loss" (rooms left, time over, ônus), "bonus" (heavy dirt, extras, early finish, 5 stars),
##         "total" (last, floored at 0). Room rows carry room (name), f and note (a short sub-line:
##         the dirt kinds left, "" when none);
##   lines: the same rows minus the total as [label, amount] (older screens); clean: mean room f
##   (the "Serviço N%"); credit: the share of the contract the rooms earned (what the stars read);
##   debt: what the vases took below 0 (ContractFlow.settle adds it to Economy.debts for this client).
##   CleanRewards.result adds "debt" rows ("Dívida com <cliente>", before the Total) and debt_cut.
static func payout(c: Dictionary, measure: Variant, extras_done: Array, time_left: float, penalties: int, vases: Array = [], dropped: Array = [], named_losses: Array = []) -> Dictionary:
	var m: Dictionary = measure if measure is Dictionary else {"rooms": [{"name": "Casa", "task": &"", "f": float(measure), "kinds": {}, "area": 1.0}], "heavy": {}}
	var base: int = c.base_pay
	var rooms: Array = (m.get("rooms", []) as Array).duplicate()
	rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.f) > float(b.f))
	var area_sum := 0.0
	for r: Dictionary in rooms:
		area_sum += float(r.get("area", 1.0))
	var gains: Array = []
	var losses: Array = []
	var f_sum := 0.0
	var earned := 0.0
	var acc := 0.0
	for r: Dictionary in rooms:
		var w := float(r.get("area", 1.0)) / area_sum
		var share := int(round(base * (acc + w))) - int(round(base * acc))  # the shares add up to base
		acc += w
		var f := float(r.f)
		f_sum += f
		var row := {"room": str(r.name), "f": f, "note": _left_note(r.get("kinds", {}))}
		if f >= DONE_F:
			row.merge({"label": "%s · completa" % r.name, "amount": share, "kind": "gain"})
			earned += share
			gains.append(row)
		elif f >= 0.3:
			var amt := int(round(share * room_credit(f)))
			row.merge({"label": "%s · %d%%" % [r.name, int(floor(f * 100.0))], "amount": amt, "kind": "partial"})
			earned += amt
			gains.append(row)
		else:
			row.merge({"label": "%s · não limpou" % r.name, "amount": -int(round(share * LEFT_PENALTY)), "kind": "loss"})
			losses.append(row)
	var rows: Array = gains + losses
	var n := rooms.size()
	var clean := f_sum / n if n > 0 else 1.0
	var credit := earned / base if n > 0 and base > 0 else 1.0
	var heavy: Dictionary = m.get("heavy", {})
	for k: StringName in HEAVY:
		if heavy.has(k):
			var amt := int(round(base * float(HEAVY[k]) * pow(float(heavy[k]), 1.5)))
			if amt > 0:
				rows.append({"label": "Bônus: %s" % BONUS_WORDS[k], "amount": amt, "kind": "bonus"})
	for t: Dictionary in c.tasks:
		if not t.required and t.pay > 0.0 and t.id in extras_done:
			rows.append({"label": "Extra: %s" % t.text, "amount": int(round(base * t.pay)), "kind": "bonus"})
	if time_left > 0.0 and credit >= 0.005:  # an early finish only counts when work was done
		rows.append({"label": "Terminou antes do tempo", "amount": int(round(base * 0.15)), "kind": "bonus"})
	elif time_left == 0.0:
		rows.append({"label": "Passou do tempo", "amount": -int(round(base * 0.2)), "kind": "loss"})
	if penalties > 0:
		rows.append({"label": "Ônus: %d deslize(s)" % penalties, "amount": -int(round(base * 0.1)) * penalties, "kind": "loss"})
	# lost and found (modifier "achados"): what lies on the LostDrop pad at delivery (item ids)
	var lost: Dictionary = c.get("lost", {})
	if not lost.is_empty():
		var wanted: Array = (lost.get("wanted", []) as Array).map(func(w: Dictionary) -> StringName: return StringName(w.id))
		var got := wanted.filter(func(id: StringName) -> bool: return id in dropped).size()
		if got == wanted.size() and got > 0:
			rows.append({"label": "Achados: tudo certo", "amount": int(round(base * LOST_ALL)), "kind": "bonus"})
		elif got > 0:
			rows.append({"label": "Achados: %d de %d" % [got, wanted.size()], "amount": int(round(base * LOST_PART * got / wanted.size())), "kind": "bonus"})
		for d: Dictionary in lost.get("decoys", []):
			if StringName(d.id) in dropped:
				rows.append({"label": "Não era esse: %s" % d.desc, "amount": -int(round(base * LOST_WRONG)), "kind": "loss"})
	# other named losses (the regular soap at an allergic client): they count as slips for the stars too
	for l: Dictionary in named_losses:
		rows.append({"label": str(l.label), "amount": -int(l.amount), "kind": "loss"})
	# broken vases (colecao_vasos): the only losses that may take the total below 0 (a debt to the client)
	var vase_sum := 0
	for v: Dictionary in vases:
		vase_sum += int(v.amount)
		rows.append({"label": str(v.get("label", "Vaso quebrado")), "amount": -int(v.amount), "kind": "loss", "vase": true})
	var n_extra := 0
	for t: Dictionary in c.tasks:
		if not t.required and t.pay > 0.0:
			n_extra += 1
	var st := stars(credit, float(extras_done.size()) / maxf(n_extra, 1.0), time_left, penalties + named_losses.size())
	if st == 5:
		rows.append({"label": "5 estrelas!", "amount": int(round(base * (0.3 if &"capricho" in c.modifiers else 0.2))), "kind": "bonus"})  # exigente: +30% instead of +20% (human: double was too much)
	rows = ordered_rows(rows)
	var total := 0
	var lines: Array = []
	for r: Dictionary in rows:
		if not r.get("vase", false):
			total += int(r.amount)
		lines.append([r.label, r.amount])
	total = maxi(total, 0) - vase_sum  # floored at 0 before the vases: only they can go below
	var debt := maxi(-total, 0)
	total = maxi(total, 0)
	rows.append({"label": "Total", "amount": total, "kind": "total"})
	return {"rows": rows, "lines": lines, "total": total, "stars": st, "clean": clean, "credit": credit, "debt": debt}


## The ledger order (human): room gains (complete, partial), then losses, then bonuses, then debt lines,
## then the Total; stable inside each group.
static func ordered_rows(rows: Array) -> Array:
	var out: Array = []
	for group: Array in [["gain", "partial"], ["loss"], ["bonus"], ["debt"], ["total"]]:
		out.append_array(rows.filter(func(r: Dictionary) -> bool: return str(r.kind) in group))
	return out


## A room row's sub-line: the two dirt kinds most left, "faltou: manchas, óleo" ("" when clean).
static func _left_note(kinds: Dictionary) -> String:
	var left: Array = kinds.keys().filter(func(k: StringName) -> bool: return float(kinds[k]) < 0.95)
	if left.is_empty():
		return ""
	left.sort_custom(func(a: StringName, b: StringName) -> bool: return float(kinds[a]) < float(kinds[b]))
	return "faltou: " + ", ".join(left.slice(0, 2).map(func(k: StringName) -> String: return KIND_WORDS.get(k, str(k))))


## A random house size: kitnets (PP) common early, P / M most often, G less, GG rare and only later
## (progress 0..1, e.g. Economy.done_pct() / 100; PP gets rarer as progress grows).
static func _roll_size(rng: RandomNumberGenerator, progress: float) -> String:
	var w := SIZE_ROLL.duplicate()
	w["PP"] = maxf(float(w.PP) * (1.0 - progress), 0.5)
	if progress < GG_FROM:
		w.erase("GG")
	var total := 0.0
	for k: String in w:
		total += float(w[k])
	var r := rng.randf() * total
	for k: String in w:
		r -= float(w[k])
		if r <= 0.0:
			return k
	return "P"


static func _pick_type(rng: RandomNumberGenerator, size: String) -> StringName:
	var w := {}
	for t: StringName in TYPES:
		var d: Dictionary = TYPES[t]
		if d.weight > 0 and not (d.get("min_size", "P") == "M" and size in ["PP", "P"]):
			w[t] = d.weight
	return _pick_weighted(rng, w)


static func _pick_weighted(rng: RandomNumberGenerator, w: Dictionary) -> StringName:
	var total := 0.0
	for k in w:
		total += float(w[k])
	var r := rng.randf() * total
	for k in w:
		r -= float(w[k])
		if r <= 0.0:
			return k
	return w.keys()[0]


static func _uniform(keys: Array) -> Dictionary:
	var d := {}
	for k in keys:
		d[k] = 1
	return d


## The client line after the name (human: "Família Pereira · Família" said nothing): who lives there, from
## the household and the rolled rooms, never repeating the family name.
static func _who(hh_id: StringName, kids: Array, rooms: Dictionary) -> String:
	var n := kids.size()
	var filhos := "1 filho" if n == 1 else "%d filhos" % n
	var pets: int = rooms.get("pets", 0)
	match hh_id:
		&"solteiro": return "mora sozinho"
		&"casal": return "casal"
		&"familia_bebe": return "casal e um bebê"
		&"familia": return "casal e %s" % filhos
		&"familia_pet":
			var dog := "um cachorro" if pets <= 1 else "%d cachorros" % pets
			return "casal e %s" % dog if n == 0 else "casal, %s e %s" % [filhos, dog]
		&"gateira": return "mora com um gato" if pets <= 1 else "mora com %d gatos" % pets
		&"avos": return "casal de avós"
		&"estudantes": return "estudantes dividindo a casa"
		&"colecionador": return "coleciona tapetes"
		&"policia": return "pela delegacia"
		&"domino": return "campeão de dominó"
		&"artista": return "artista"
		&"colecionador_vasos": return "coleciona vasos"
		&"mafia": return "um amigo da família"
	return str(HOUSEHOLDS[hh_id].label)


## The job as the player reads it (human): one task per room to clean ("Limpar a sala"), the verb from what
## the dirt needs ("Aspirar" when the vacuum is all it takes), no per-dirt chores (the scanner tells what
## each stain needs) and no drying step (it is part of washing). A rug job is one task: the rug, dry.
## Each task lists every tool the job needs (`tools`); `tool` is the first one the player lacks (the lock
## names it), else the main one.
static func _room_tasks(type_id: StringName, dirt: Array, rooms: Dictionary, hh_id: StringName, owned: Array) -> Array:
	var tools: Array = []
	var required_only_vacuum := true
	for d: StringName in dirt:
		var t: Array = DIRT_TASKS[d]
		if not t[2]:
			continue
		if t[1] == &"secador":
			continue  # the dryer never gates a room (human: no drying step); cobwebs are a bonus-level chore
		if t[1] != &"aspirador":
			required_only_vacuum = false
		if not t[1] in tools:
			tools.append(t[1])
	if tools.is_empty():
		tools.append(&"aspirador")
	if type_id == &"tapete":
		tools = [&"desengordurante", &"agua", &"secador"]  # soap, rinse, dry: delivered dry
	else:  # the liquid that defines the job leads (its icon on the rows); the vacuum is always on anyway
		tools.sort_custom(func(a, b): return a != &"aspirador" and b == &"aspirador")
	var lacking: Array = tools.filter(func(t): return not t in owned)
	var tool: StringName = lacking[0] if not lacking.is_empty() else tools[0]
	var mk := func(id: String, text: String) -> Dictionary:
		return {"id": StringName(id), "text": text, "tool": tool, "tools": tools, "required": true, "pay": 0.0, "locked": not lacking.is_empty()}
	if type_id == &"tapete":
		return [mk.call("tapete", "Lavar o tapete persa")]
	var verb := "Limpar"  # "Limpar" = the whole room, every dirt in it (human: "Aspirar" promised vacuum-only while the house had stains). "Aspirar" returns only with a vacuum-only job type whose house has no stains.
	if type_id == &"mudanca":
		verb = "Limpar o chão:"
	var names: Array[String] = ["a sala", "a cozinha", "o banheiro"]
	var beds: int = rooms.get("bedrooms", 1)
	var kids: Array = rooms.get("kids", [])
	for i in beds:
		if i == 0:
			names.append("o quarto do casal" if hh_id in [&"casal", &"familia", &"familia_bebe", &"familia_pet", &"avos"] else "o quarto")
		elif i == 1 and not kids.is_empty():
			names.append("o quarto do bebê" if hh_id == &"familia_bebe" else ("o quarto das crianças" if kids.size() > 1 else "o quarto do filho"))
		else:
			names.append("o quarto de hóspedes" if i == 1 or kids.is_empty() else "o quarto %d" % (i + 1))
	if rooms.get("office", false):
		names.append("o escritório")
	var out: Array = []
	for nm: String in names:
		var text := "%s %s" % [verb, nm]
		if type_id == &"mudanca":
			text = "%s %s" % [verb, nm.substr(nm.find(" ") + 1)]
		out.append(mk.call("comodo_" + nm.substr(nm.find(" ") + 1).replace(" ", "_"), text))
	return out


## The chips under the contract title, each with a tooltip hint (human): new or returning client first,
## then the twists. [{id, label, hint}].
## One-word tags shown UNDER the client name (human: "Caio Pincel" then Novo · Exigente · Alérgico); the hint explains.
static func _tags(type_id: StringName, mods: Array, returning := false) -> Array:
	var out: Array = []
	if returning or type_id == &"retorno":
		out.append({"id": &"retorno", "label": "Voltou", "hint": "Já trabalhou com você e chamou de novo."})
	else:
		out.append({"id": &"novo", "label": "Novo", "hint": "Primeira vez que chama o Vivicobô."})
	for m: StringName in mods:
		out.append({"id": m, "label": MODIFIERS[m].label, "hint": MODIFIERS[m].hint})
	return out


## The collector's rugs for one visit: [{id, kind, name, shape, pile, size (m, the long side)}]. "primeira" and
## "mais" = 5-8 mixed rugs; "nova_colecao" = 10-14 tiny ones; "gigante" = one huge rug (and 1-2 small ones).
static func _rug_set(rng: RandomNumberGenerator, size: String, episode: StringName) -> Array:
	var n: int = rng.randi_range(5, 8) + int(SIZE_MORE.get(size, 0))
	var lo := 0.9
	var hi := 2.2
	match episode:
		&"nova_colecao":
			n = rng.randi_range(10, 14)
			lo = 0.45
			hi = 0.8
		&"gigante":
			n = 1 + rng.randi_range(1, 2)
		&"exotica":
			n = rng.randi_range(4, 6)
	var out: Array = []
	for i in n:
		var k: Array = RUG_KINDS[rng.randi() % RUG_KINDS.size()]
		var shape: StringName = RUG_SHAPES[rng.randi() % RUG_SHAPES.size()]
		var sz := rng.randf_range(lo, hi)
		if episode == &"gigante":
			sz = 4.5 if i == 0 else rng.randf_range(0.5, 0.8)
			if i == 0:
				shape = &"retangular"
		if episode == &"exotica":  # one absurdly long snaking runner (m along its curve), the rest tiny (a doll's rug)
			sz = rng.randf_range(9.0, 14.0) if i == 0 else rng.randf_range(0.18, 0.3)
			if i == 0:
				shape = &"serpente"
		out.append({"id": StringName("tapete_%d" % i), "kind": k[0], "name": k[1], "shape": shape, "pile": k[2], "size": snappedf(sz, 0.05)})
	return out


## One required task per rug ("Lavar o tapete persa redondo"); the giant one says so.
static func _rug_tasks(rugs: Array, owned: Array) -> Array:
	var tools := [&"desengordurante", &"agua", &"secador"]
	var lacking: Array = tools.filter(func(t): return not t in owned)
	var out: Array = []
	for r: Dictionary in rugs:
		var text := "Lavar o tapete %s %s" % [r.name, SHAPE_WORD.get(r.shape, str(r.shape))]
		if float(r.size) >= 4.0 and r.shape != &"serpente":
			text = "Lavar o tapete gigante"
		elif float(r.size) < 0.35:  # the doll-size ones (comedy)
			text = "Lavar o tapetinho %s minúsculo" % r.name
		out.append({"id": r.id, "text": text, "tool": lacking[0] if not lacking.is_empty() else &"agua", "tools": tools,
			"required": true, "pay": 0.0, "locked": not lacking.is_empty()})
	return out


## The crime-scene mystery: {answer, options: [{id, label, home, clue}] (4, shuffled, answer among them)}.
## The level puts every option somewhere visible (each with its clue nearby, the answer's clue the
## strongest); cleaning a room sends its objects home. Delivery asks "Qual foi a arma do crime?".
static func _mystery(rng: RandomNumberGenerator) -> Dictionary:
	var pool := WEAPONS.duplicate()
	var opts: Array = []
	for i in 4:
		var w: Array = pool.pop_at(rng.randi() % pool.size())
		opts.append({"id": w[0], "label": w[1], "home": w[2], "clue": w[3]})
	return {"answer": opts[rng.randi() % opts.size()].id, "options": opts}


## {wanted: [{id, kind, desc, traits}], decoys: [same shape]}: 1-2 wanted items, 2-4 look-alike decoys each.
static func _lost_items(rng: RandomNumberGenerator) -> Dictionary:
	var kinds := LOST_KINDS.duplicate()
	var wanted: Array = []
	var decoys: Array = []
	for i in rng.randi_range(1, 2):
		var k: Array = kinds.pop_at(rng.randi() % kinds.size())
		var traits := {}
		for t: String in k[2]:
			traits[t] = k[2][t][rng.randi() % k[2][t].size()]
		wanted.append({"id": StringName("%s_certo" % k[0]), "kind": k[0], "desc": _lost_desc(k, traits), "traits": traits})
		for j in rng.randi_range(2, 4):
			var dt := traits.duplicate()
			var keys: Array = (k[2] as Dictionary).keys()
			var t: String = keys[rng.randi() % keys.size()]
			var others: Array = (k[2][t] as Array).filter(func(v): return v != traits[t])
			dt[t] = others[rng.randi() % others.size()]
			var desc := _lost_desc(k, dt)
			if decoys.any(func(o): return o.desc == desc):
				continue  # no twin decoys
			decoys.append({"id": StringName("%s_falso_%d" % [k[0], j]), "kind": k[0], "desc": desc, "traits": dt})
	return {"wanted": wanted, "decoys": decoys}


static func _lost_desc(k: Array, traits: Dictionary) -> String:
	var parts := PackedStringArray()
	for t: String in traits:
		parts.append(str(traits[t]) if t in ["cor", "metal", "furos"] or str(traits[t]).begins_with("de ") or str(traits[t]).begins_with("sem ") else "%s %s" % [t, traits[t]])
	if k[0] == &"anel":
		var forma: String = "em forma de coração" if traits.forma == "de coração" else str(traits.forma)
		return "o anel de joia %s %s" % [traits.joia, forma]
	return "%s %s" % [k[1], " ".join(parts)]


static func _lost_phrase(wanted: Array) -> String:
	var d := PackedStringArray()
	for w: Dictionary in wanted:
		d.append(w.desc)
	return " e ".join(d)


## The vase collector's tables: [{id, shape, top (m, diameter or side), height, legs (3/4), stability 0..1,
## vases: [{id, kind, h (m), value (tokens lost if it breaks)}]}]. Kinds: "baixinho" slides toward the edge when
## bumped (falls by physics past it); "alto" wobbles a lot (scripted, random lean that may tip or settle back);
## "bojudo" heavy, wobbles little; "fino" tall and thin, the most fragile. Tall/3-leg/small-top tables wobble more.
static func _vase_tables(rng: RandomNumberGenerator, size: String) -> Array:
	var kinds := [["baixinho", 0.08, 0.14, 8], ["alto", 0.3, 0.45, 25], ["bojudo", 0.18, 0.26, 18], ["fino", 0.28, 0.4, 35]]
	var out: Array = []
	for i in rng.randi_range(4, 6) + int(SIZE_MORE.get(size, 0)):
		var legs := 3 if rng.randf() < 0.35 else 4
		var height := rng.randf_range(0.35, 0.8)
		var top := rng.randf_range(0.35, 0.7)
		var stab := clampf(1.0 - (height - 0.35) * 0.9 - (0.25 if legs == 3 else 0.0) + (top - 0.35) * 0.6, 0.1, 1.0)
		var vases: Array = []
		for j in rng.randi_range(1, 3 if top > 0.5 else 2):
			var k: Array = kinds[rng.randi() % kinds.size()]
			vases.append({"id": StringName("vaso_%d_%d" % [i, j]), "kind": StringName(k[0]), "h": snappedf(rng.randf_range(k[1], k[2]), 0.01),
				"value": int(k[3]) * rng.randi_range(1, 3)})
		out.append({"id": StringName("mesa_%d" % i), "shape": [&"redonda", &"quadrada", &"oval"][rng.randi() % 3],
			"top": snappedf(top, 0.01), "height": snappedf(height, 0.01), "legs": legs, "stability": snappedf(stab, 0.01), "vases": vases})
	return out


## The past_client for the NEXT visit of the client of finished contract `c` (opts "past_client" of generate):
## same household, client and style, one more visit (the painter's career and the collectors' episodes read it).
## Whoever keeps the client book (Economy / the contract board) stores this when a contract is delivered.
static func past_from(c: Dictionary) -> Dictionary:
	return {"household": c.household, "client": c.client, "style": c.style, "visits": int(c.get("visits", 0)) + 1}
