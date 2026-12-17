@tool
extends RefCounted
## GPC Check: confere as regras do projeto (CLAUDE.md) nas SUAS mudanças, antes de mandar.
## Olha só as linhas que você adicionou/mudou (git diff) e os arquivos novos, para não
## reclamar de código antigo. Rápido: um "git diff" e um "git status" só.
##
## Cada problema: {sev: "error"|"warn", file, line, msg}.
## "error" = vai quebrar algo (marca de conflito, arquivo gigante). "warn" = regra do projeto.

const G = preload("res://addons/gpc_master_tool/gpc_git.gd")

## Arquivos de código/recurso do Godot cujo nome tem que ser snake_case em inglês.
const EXT_NOME: Array[String] = ["gd", "tscn", "tres", "gdshader", "gdshaderinc"]
## Arquivos de texto onde procuramos marcas de conflito.
const EXT_TEXTO: Array[String] = ["gd", "tscn", "tres", "gdshader", "gdshaderinc", "cfg", "godot", "csv", "md", "json", "import"]
## Palavras em português comuns em nomes de arquivo (nome tem que ser em inglês).
const PALAVRAS_PT: Array[String] = ["carta", "cartas", "vida", "fundo", "loja", "teste", "inimigo", "inimigos",
		"mao", "baralho", "jogo", "botao", "botoes", "tela", "configuracoes", "idioma", "textos", "padrao",
		"mochila", "jornada", "acervo", "pacote", "pacotes", "compra", "compras", "efeito", "efeitos", "som",
		"sons", "raridade", "tabela", "sombra", "borda", "classe", "arte", "vitrine", "cena", "fogo", "gelo",
		"veneno", "dano", "golpe", "personagem", "habilidade", "habilidades", "barra", "numero", "estilo"]
## Arquivos que não são conferidos (este aqui tem os textos das regras dentro).
const IGNORAR: Array[String] = ["addons/gpc_master_tool/gpc_check.gd"]
## GitHub recusa arquivos acima de 100 MB; avisamos bem antes.
const MB_MAXIMO: int = 50

## Sintaxe do Godot 3 -> como fica no Godot 4.
const GODOT3: Array = [
	["^\\s*export\\b", "Godot 3 syntax: use @export"],
	["^\\s*onready\\b", "Godot 3 syntax: use @onready"],
	["^tool\\s*$", "Godot 3 syntax: use @tool"],
	["\\byield\\s*\\(", "Godot 3 syntax: use await"],
	["\\.instance\\(\\)", "Godot 3 syntax: use .instantiate()"],
	["\\bsetget\\b", "Godot 3 syntax: use set(v): / get: on the variable"],
	["\\b(KinematicBody2D|KinematicBody|Spatial)\\b", "Godot 3 class: use CharacterBody2D / CharacterBody3D / Node3D"],
	["connect\\(\\s*\"\\w+\"\\s*,\\s*self", "Godot 3 syntax: use signal.connect(callable)"],
]


static func run(repo: String) -> Array:
	var problemas: Array = []
	var regras: Array = []
	for r: Array in GODOT3:
		regras.append([RegEx.create_from_string(r[0]), r[1]])
	var var_sem_tipo: RegEx = RegEx.create_from_string("^\\s*(@\\w+(\\([^)]*\\))?\\s+)*var\\s+\\w+\\s*=")
	var func_sem_tipo: RegEx = RegEx.create_from_string("^\\s*(static\\s+)?func\\s+\\w+\\s*\\([^)]*\\)\\s*:")
	var conflito: RegEx = RegEx.create_from_string("^(<<<<<<<|>>>>>>>)( |$)")
	var nome_ok: RegEx = RegEx.create_from_string("^[a-z0-9_]+$")

	# Linhas adicionadas por arquivo: {caminho: [[numero, texto], ...]}
	var linhas: Dictionary = _linhas_novas(repo)
	for par: Array in G.status_lines(repo):
		var codigo: String = par[0]
		var caminho: String = par[1]
		if "D" in codigo:
			continue
		var completo: String = repo.path_join(caminho)
		var ext: String = caminho.get_extension()
		# Arquivo novo: todas as linhas contam.
		if codigo == "??" and ext in EXT_TEXTO and FileAccess.file_exists(completo):
			var todas: Array = []
			var n: int = 0
			for l: String in FileAccess.get_file_as_string(completo).split("\n"):
				n += 1
				todas.append([n, l])
			linhas[caminho] = todas

		# Nome do arquivo (só arquivos novos ou renomeados: os antigos já estão na lista de renomear).
		if ext in EXT_NOME and (codigo == "??" or "A" in codigo or "R" in codigo):
			var base: String = caminho.get_file().get_basename()
			if not nome_ok.search(base):
				problemas.append(_p("warn", caminho, 0, "File name must be snake_case (lowercase, no spaces or accents)"))
			else:
				for palavra: String in base.split("_"):
					if palavra in PALAVRAS_PT:
						problemas.append(_p("warn", caminho, 0, "File name looks Portuguese (\"%s\"): file names are in English" % palavra))
						break

		# Tamanho
		if FileAccess.file_exists(completo):
			var f: FileAccess = FileAccess.open(completo, FileAccess.READ)
			if f and f.get_length() > MB_MAXIMO * 1024 * 1024:
				problemas.append(_p("error", caminho, 0, "File is %d MB: GitHub refuses files over 100 MB" % (f.get_length() / 1048576)))

	for caminho: String in linhas:
		if caminho in IGNORAR:
			continue
		var ext: String = caminho.get_extension()
		for item: Array in linhas[caminho]:
			var n: int = item[0]
			var texto: String = item[1]
			if conflito.search(texto):
				problemas.append(_p("error", caminho, n, "Leftover merge conflict marker"))
				continue
			if ext != "gd":
				continue
			var sem_comentario: String = texto.split("#")[0] if not "\"" in texto else texto
			if var_sem_tipo.search(sem_comentario):
				problemas.append(_p("warn", caminho, n, "Variable without type: use  var x: int = …  or  :="))
			if func_sem_tipo.search(sem_comentario) and not "->" in sem_comentario:
				problemas.append(_p("warn", caminho, n, "Function without return type: add  -> void  (or the type)"))
			for r: Array in regras:
				if (r[0] as RegEx).search(sem_comentario):
					problemas.append(_p("warn", caminho, n, r[1]))
	return problemas


## Texto curto para o registro: "scripts/card.gd:12  Variable without type…"
static func describe(p: Dictionary) -> String:
	var onde: String = p.file + (":%d" % p.line if p.line > 0 else "")
	return "%s  %s" % [onde, p.msg]


static func _p(sev: String, arquivo: String, linha: int, msg: String) -> Dictionary:
	return {"sev": sev, "file": arquivo, "line": linha, "msg": msg}


## Linhas adicionadas nos arquivos já rastreados (git diff contra o último commit).
static func _linhas_novas(repo: String) -> Dictionary:
	var resultado: Dictionary = {}
	var atual: String = ""
	var numero: int = 0
	var cabecalho: RegEx = RegEx.create_from_string("^@@ -\\d+(,\\d+)? \\+(\\d+)(,\\d+)? @@")
	for linha: String in G.run(repo, ["diff", "-U0", "--no-color", "--no-ext-diff", "HEAD"]).out.split("\n"):
		linha = linha.trim_suffix("\r")
		if linha.begins_with("+++ "):
			atual = linha.substr(6) if linha.begins_with("+++ b/") else ""
			if atual != "" and atual.get_extension() in EXT_TEXTO:
				resultado[atual] = []
			else:
				atual = ""
			continue
		if atual == "":
			continue
		var m: RegExMatch = cabecalho.search(linha)
		if m:
			numero = m.get_string(2).to_int()
		elif linha.begins_with("+"):
			resultado[atual].append([numero, linha.substr(1)])
			numero += 1
	return resultado
