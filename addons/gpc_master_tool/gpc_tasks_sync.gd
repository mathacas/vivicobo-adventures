@tool
extends RefCounted
## Sync automático do board (GPC Tasks), sem IA e sem tocar no seu código.
##
## Onde ficam as tarefas:
## - Macro: .gpc/tasks/<id>.json (e shots/). Sincronizam com o GitHub.
## - Interno (equipe de IA): .gpc/internal/<id>.json. Nunca saem deste computador.
##
## Como sincroniza:
## - As tarefas Macro vivem num branch próprio, "gpc-tasks" (órfão: só tem .gpc/tasks).
##   O main fica só com código; o sync NUNCA mexe no seu HEAD, índice, branch ou arquivos
##   de código (nada de pull/stash/checkout no projeto).
## - O branch é montado numa pasta escondida (git worktree em user://gpc_tasks_sync/...),
##   que guarda a última versão sincronizada (a "base"). Cada sync:
##   1. busca o gpc-tasks do GitHub;
##   2. copia para a pasta escondida as tarefas que você mudou e faz um commit;
##   3. junta com o que o outro mandou (merge do git; conflito resolvido aqui, ver merge_item);
##   4. envia (push só do gpc-tasks);
##   5. traz de volta para .gpc/tasks o que chegou do outro.
## - Arquivo que sumiu do disco sem ser apagado pelo painel VOLTA (para não perder dado).
##   Apagar de verdade = pelo painel, ou o id na lista "deleted" do .gpc/sync.json.
##
## Bloqueia (rede): chame de dentro de uma Thread, com a trava do gpc_git.gd.

const G = preload("res://addons/gpc_master_tool/gpc_git.gd")
const Store = preload("res://addons/gpc_master_tool/gpc_tasks_store.gd")

const BRANCH_PADRAO: String = "gpc-tasks"
## Ajustes no Project Settings (Advanced): gpc_tasks/sync/...
const AJUSTE_AUTO: String = "gpc_tasks/sync/auto_sync"
const AJUSTE_MINUTOS: String = "gpc_tasks/sync/pull_minutes"
const AJUSTE_ESPERA: String = "gpc_tasks/sync/debounce_seconds"
const AJUSTE_BRANCH: String = "gpc_tasks/sync/branch"

## Sync automático: sem janela de login (se pedir senha, falha rápido e só avisa) e sem
## ficar parado em internet lenta.
const NAO_INTERATIVO: Array = ["-c", "credential.interactive=never", "-c", "core.askPass=",
		"-c", "http.lowSpeedLimit=1000", "-c", "http.lowSpeedTime=15"]
## A pasta escondida não converte fim de linha (o JSON fica igual byte a byte).
const SEM_CRLF: Array = ["-c", "core.autocrlf=false"]
const TENTATIVAS: int = 3


# ---------- Ajustes ----------

## Registra os ajustes (aparecem em Project Settings > Advanced). Não grava no project.godot
## enquanto ficarem no padrão.
static func registrar_ajustes() -> void:
	_ajuste(AJUSTE_AUTO, true, TYPE_BOOL, PROPERTY_HINT_NONE, "")
	_ajuste(AJUSTE_MINUTOS, 3.0, TYPE_FLOAT, PROPERTY_HINT_RANGE, "0.5,60,0.5")
	_ajuste(AJUSTE_ESPERA, 5.0, TYPE_FLOAT, PROPERTY_HINT_RANGE, "1,60,1")
	_ajuste(AJUSTE_BRANCH, BRANCH_PADRAO, TYPE_STRING, PROPERTY_HINT_NONE, "")


static func _ajuste(nome: String, padrao: Variant, tipo: int, dica: int, texto: String) -> void:
	if not ProjectSettings.has_setting(nome):
		ProjectSettings.set_setting(nome, padrao)
	ProjectSettings.set_initial_value(nome, padrao)
	ProjectSettings.add_property_info({"name": nome, "type": tipo, "hint": dica, "hint_string": texto})


static func auto_ligado() -> bool:
	return bool(ProjectSettings.get_setting(AJUSTE_AUTO, true))


static func minutos() -> float:
	return maxf(float(ProjectSettings.get_setting(AJUSTE_MINUTOS, 3.0)), 0.5)


static func espera() -> float:
	return maxf(float(ProjectSettings.get_setting(AJUSTE_ESPERA, 5.0)), 1.0)


static func branch() -> String:
	var b: String = str(ProjectSettings.get_setting(AJUSTE_BRANCH, BRANCH_PADRAO)).strip_edges()
	return b if b != "" else BRANCH_PADRAO


# ---------- Pasta escondida ----------

## Uma por projeto (o caminho do repo vira um código curto).
static func pasta_wt(repo: String) -> String:
	return ProjectSettings.globalize_path("user://gpc_tasks_sync").path_join(repo.simplify_path().to_lower().md5_text().left(10))


static func _w(w: String, args: Array) -> Dictionary:
	return G.run(w, SEM_CRLF + args)


## Remoto usado: o do upstream do branch atual, senão "origin", senão o primeiro.
static func remoto(repo: String) -> String:
	var up: String = G.out(repo, ["rev-parse", "--abbrev-ref", "@{u}"])
	var barra: int = up.find("/")
	var lista: PackedStringArray = G.out(repo, ["remote"]).split("\n", false)
	if barra > 0 and up.substr(0, barra) in lista:
		return up.substr(0, barra)
	if "origin" in lista:
		return "origin"
	return lista[0].strip_edges() if not lista.is_empty() else ""


static func ref_remota(rem: String) -> String:
	return "refs/remotes/%s/%s" % [rem, branch()]


# ---------- Sync ----------

## Sincroniza as tarefas Macro. interativo = pode abrir janela de login (botão manual).
## Devolve {ok, estado, message, out, trouxe (bool: chegou coisa do outro), enviou (int)}.
## estado: "synced" | "offline" | "auth" | "error" | "local" (sem GitHub) | "nogit"
static func sync(repo: String, interativo: bool) -> Dictionary:
	if not Store.has_git(repo):
		return {"ok": false, "estado": "nogit", "message": "This project has no git yet."}
	var rem: String = remoto(repo)
	if rem == "":
		return {"ok": true, "estado": "local", "message": "No GitHub set up: tasks stay on this computer."}
	var rede: Array = [] if interativo else NAO_INTERATIVO
	var ref: String = ref_remota(rem)
	var ultimo: Dictionary = {}
	for tentativa: int in TENTATIVAS:
		var f: Dictionary = G.run(repo, rede + ["fetch", "--quiet", "--no-tags", rem,
				"+refs/heads/%s:%s" % [branch(), ref]])
		var tem_remoto: bool = f.code == 0
		if not tem_remoto:
			var baixo: String = f.out.to_lower()
			if "couldn't find remote ref" in baixo or "could not find remote ref" in baixo:
				# Ninguém criou o branch ainda (ou foi apagado): este sync cria.
				G.run(repo, ["update-ref", "-d", ref])
			else:
				return _falha_rede(f.out)
		var preparo: Dictionary = _preparar_wt(repo, tem_remoto, ref)
		var w: String = preparo.w
		if w == "":
			return {"ok": false, "estado": "error", "message": "Couldn't prepare the hidden board folder."}
		var foto: Dictionary = _local_para_wt(repo, w, preparo.nova)
		var enviou: int = _commit_local(repo, w)
		if tem_remoto:
			var j: Dictionary = _juntar(w, ref)
			if not j.ok:
				return {"ok": false, "estado": "error", "message": "Couldn't merge the boards.", "out": j.get("out", "")}
		var head: String = G.out(w, ["rev-parse", "HEAD"])
		var la: String = G.out(repo, ["rev-parse", "--verify", "--quiet", ref]) if tem_remoto else ""
		if head != la:
			var p: Dictionary = G.run(w, rede + ["push", "--quiet", rem, "HEAD:refs/heads/" + branch()])
			if p.code != 0:
				var baixo: String = p.out.to_lower()
				var recusado: bool = "rejected" in baixo or "fetch first" in baixo or "non-fast-forward" in baixo
				if recusado and tentativa < TENTATIVAS - 1:
					continue  # o outro enviou bem agora: busca e junta de novo
				# O que já chegou do outro vale localmente mesmo sem enviar o seu.
				var trouxe_falha: bool = _wt_para_local(repo, w, foto)
				ultimo = _falha_rede(p.out)
				ultimo.trouxe = trouxe_falha
				return ultimo
			G.run(repo, ["update-ref", ref, head])
		var trouxe: bool = _wt_para_local(repo, w, foto)
		return {"ok": true, "estado": "synced", "trouxe": trouxe, "enviou": enviou,
				"message": "Synced." if enviou == 0 else "Sent %d change(s)." % enviou}
	return ultimo if not ultimo.is_empty() else {"ok": false, "estado": "error", "message": "Couldn't sync."}


static func _falha_rede(saida: String) -> Dictionary:
	var baixo: String = saida.to_lower()
	var login: bool = "authentication" in baixo or "could not read username" in baixo \
			or "could not read password" in baixo or "403" in baixo or "401" in baixo \
			or "permission denied" in baixo or "terminal prompts disabled" in baixo
	if login:
		return {"ok": false, "estado": "auth", "out": saida, "message": "No GitHub login for the board."}
	return {"ok": false, "estado": "offline", "out": saida, "message": "No internet. Saved here; sends later."}


## Cria (ou conserta) a pasta escondida. Devolve {w: caminho ("" se não deu), nova: true se
## acabou de ser criada a partir do GitHub (primeiro sync deste clone)}.
static func _preparar_wt(repo: String, tem_remoto: bool, ref: String) -> Dictionary:
	var w: String = pasta_wt(repo)
	if DirAccess.dir_exists_absolute(w) and G.run(w, ["rev-parse", "--verify", "--quiet", "HEAD"]).code == 0 \
			and G.out(w, ["rev-parse", "--show-toplevel"]).simplify_path().to_lower() == w.simplify_path().to_lower():
		return {"w": w, "nova": false}
	# Não existe ou quebrou (ex.: projeto mudou de pasta): refaz do zero.
	_apagar_recursivo(w)
	G.run(repo, ["worktree", "prune"])
	DirAccess.make_dir_recursive_absolute(w.get_base_dir())
	if tem_remoto:
		if G.run(repo, SEM_CRLF + ["worktree", "add", "--detach", w, ref]).code != 0:
			return {"w": "", "nova": false}
		return {"w": w, "nova": true}
	# Primeiro do time: começa um branch vazio (órfão) e o primeiro commit leva tudo.
	if G.run(repo, ["worktree", "add", "--detach", "--no-checkout", w, "HEAD"]).code != 0:
		return {"w": "", "nova": false}
	_w(w, ["read-tree", "--empty"])
	DirAccess.make_dir_recursive_absolute(w.path_join(Store.DIR))
	_copiar_tudo(Store.dir_path(repo), w.path_join(Store.DIR))
	_w(w, ["add", "-A", "--", Store.DIR])
	var arvore: String = G.out(w, ["write-tree"])
	var commit: String = G.out(w, ["commit-tree", arvore, "-m", "Tasks: start board"])
	if commit.length() < 40 or _w(w, ["update-ref", "--no-deref", "HEAD", commit]).code != 0:
		return {"w": "", "nova": false}
	return {"w": w, "nova": false}


## Copia as tarefas Macro do projeto para a pasta escondida (só o que você mudou).
## Devolve a "foto" do projeto neste momento: caminho relativo -> bytes.
## nova = primeiro sync deste clone: as cópias locais podem ser velhas (vieram do main), então a
## base de cada uma é a versão do main deste clone (HEAD), e não a pasta escondida:
## - igual à base e sumiu do branch -> foi apagada lá: não volta;
## - mudou dos dois lados -> merge campo a campo (merge_item, com ⚠ se bater).
static func _local_para_wt(repo: String, w: String, nova: bool = false) -> Dictionary:
	var origem: String = Store.dir_path(repo)
	var destino: String = w.path_join(Store.DIR)
	var no_main: Dictionary = {}
	if nova:
		for linha: String in G.out(repo, ["ls-tree", "-r", "--name-only", "HEAD", "--", Store.DIR]).split("\n", false):
			no_main[linha.strip_edges().trim_prefix(Store.DIR + "/")] = true
	var foto: Dictionary = {}
	for rel: String in _arquivos(origem):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(origem.path_join(rel))
		foto[rel] = bytes
		var alvo: String = destino.path_join(rel)
		var existe: bool = FileAccess.file_exists(alvo)
		var dela: PackedByteArray = FileAccess.get_file_as_bytes(alvo) if existe else PackedByteArray()
		if existe and dela == bytes:
			continue
		if nova and no_main.has(rel):
			var json: bool = rel.get_extension() == "json"
			var base: Variant = Store.parse(G.run(repo, ["show", "HEAD:%s/%s" % [Store.DIR, rel]]).out) if json else null
			var local: Variant = Store.parse(bytes.get_string_from_utf8()) if json else null
			if not existe:
				# Apagada no branch: só manda de volta se você mudou depois do main.
				if not json or base == null or _mesma(local, base):
					continue
			elif json and base is Dictionary and local is Dictionary:
				var remota: Variant = Store.parse(dela.get_string_from_utf8())
				if _mesma(local, base):
					continue  # você não mexeu: vale a do branch
				if remota is Dictionary:
					_gravar(alvo, Store.to_json(merge_item(base, local, remota)).to_utf8_buffer())
					continue
			elif not json:
				continue  # print de tela: fica o do branch
		elif existe and rel.get_extension() == "json" and _quando(bytes) < _quando(dela):
			# Cópia velha: a versão sincronizada é mais nova, então não sobrescreve.
			continue
		_gravar(alvo, bytes)
	var apagadas: Array = Store.deleted_ids(repo)
	for rel: String in _arquivos(destino):
		if not foto.has(rel) and _id_de(rel) in apagadas:
			DirAccess.remove_absolute(destino.path_join(rel))
	return foto


## Commit das suas mudanças na pasta escondida. Devolve quantas tarefas mudaram.
static func _commit_local(repo: String, w: String) -> int:
	_w(w, ["add", "-A", "--", Store.DIR])
	var nomes: PackedStringArray = G.out(w, ["diff", "--cached", "--name-only"]).split("\n", false)
	var ids: Dictionary = {}
	for n: String in nomes:
		if n.begins_with(Store.DIR):
			ids[_id_de(n.strip_edges())] = true
	if ids.is_empty():
		return 0
	var msg: String = "Tasks: %d change(s) by %s" % [ids.size(), G.user_name(repo)]
	if _w(w, ["commit", "--quiet", "--no-verify", "-m", msg]).code != 0:
		return 0
	return ids.size()


## Junta com o que veio do GitHub. Conflito (os dois mexeram na mesma tarefa) é resolvido
## campo a campo (merge_item), sem perder nada.
static func _juntar(w: String, ref: String) -> Dictionary:
	if G.run(w, ["merge-base", "--is-ancestor", ref, "HEAD"]).code == 0:
		return {"ok": true}  # nada de novo lá
	var m: Dictionary = _w(w, ["merge", "--no-edit", "--no-verify", "--allow-unrelated-histories",
			"-m", "Tasks: merge board", ref])
	if m.code == 0:
		return {"ok": true}
	var pendentes: Dictionary = {}  # caminho -> {1,2,3 -> arquivo temporário}
	for linha: String in G.out(w, ["ls-files", "-u"]).split("\n", false):
		var partes: PackedStringArray = linha.split("\t")
		if partes.size() == 2:
			pendentes[partes[1].strip_edges()] = true
	if pendentes.is_empty():
		_w(w, ["merge", "--abort"])
		return {"ok": false, "out": m.out}
	for caminho: String in pendentes:
		var versoes: Array = _versoes(w, caminho)  # [base, minha, dele] em bytes (ou null)
		var minha: Variant = versoes[1]
		var dele: Variant = versoes[2]
		var alvo: String = w.path_join(caminho)
		if minha == null or dele == null:
			# Apagada de um lado e mudada do outro: fica a mudada.
			_gravar(alvo, minha if minha != null else dele)
		elif caminho.get_extension() == "json":
			var b: Variant = Store.parse(versoes[0].get_string_from_utf8()) if versoes[0] != null else null
			var a: Variant = Store.parse((minha as PackedByteArray).get_string_from_utf8())
			var c: Variant = Store.parse((dele as PackedByteArray).get_string_from_utf8())
			if a is Dictionary and c is Dictionary:
				_gravar(alvo, Store.to_json(merge_item(b, a, c)).to_utf8_buffer())
			else:
				_gravar(alvo, dele if c is Dictionary else minha)
		else:
			# Print de tela: fica o dele, e o seu é guardado ao lado.
			_gravar(alvo, dele)
			var minha_copia: String = caminho.get_basename() + "_mine." + caminho.get_extension()
			_gravar(w.path_join(minha_copia), minha)
			_w(w, ["add", "--", minha_copia])
		_w(w, ["add", "--", caminho])
	var c: Dictionary = _w(w, ["commit", "--quiet", "--no-edit", "--no-verify"])
	if c.code != 0:
		_w(w, ["merge", "--abort"])
		return {"ok": false, "out": c.out}
	return {"ok": true}


## As 3 versões de um arquivo em conflito: [base, minha, dele] (bytes ou null).
static func _versoes(w: String, caminho: String) -> Array:
	var r: Array = [null, null, null]
	# Grava cada versão num arquivo temporário (bytes exatos, sem passar pela saída de texto).
	var linha: String = G.out(w, ["checkout-index", "--stage=all", "--temp", "--", caminho])
	var partes: PackedStringArray = linha.split("\t")
	if partes.is_empty():
		return r
	var temps: PackedStringArray = partes[0].split(" ", false)
	for i: int in mini(temps.size(), 3):
		if temps[i] != ".":
			var tmp: String = w.path_join(temps[i])
			r[i] = FileAccess.get_file_as_bytes(tmp)
			DirAccess.remove_absolute(tmp)
	return r


## Junta duas versões da mesma tarefa (regras combinadas com o Warflin):
## - comments: união por id (nunca perde comentário);
## - campo mudado só de um lado: fica essa mudança;
## - campo mudado dos dois lados: ganha o updated_at maior (empate = o dele/remoto), e o
##   valor que perdeu fica em "conflicts" (o painel mostra ⚠ e deixa escolher).
## base pode ser null (tarefa criada dos dois lados): aí ganha a mais nova, sem conflito.
static func merge_item(base: Variant, minha: Dictionary, dele: Dictionary) -> Dictionary:
	var dele_ganha: bool = float(dele.get("updated_at", 0)) >= float(minha.get("updated_at", 0))
	var ganha: Dictionary = dele if dele_ganha else minha
	var perde: Dictionary = minha if dele_ganha else dele
	var r: Dictionary = {}
	var perdidos: Dictionary = {}
	var chaves: Dictionary = {}
	for k: Variant in minha.keys() + dele.keys():
		chaves[k] = true
	# A side without the seal (old addon) does not know the new fields: for them it never counts as a
	# change, so the sealed side's value stays (1.2 item 4).
	var sem_selo_minha: bool = not Store.has_seal(minha) and Store.has_seal(dele)
	var sem_selo_dele: bool = not Store.has_seal(dele) and Store.has_seal(minha)
	for k: String in chaves:
		if k in ["comments", "conflicts", "updated_at", "updated_by", "commits", "scope", Store.FMT_KEY]:
			continue
		var a: Variant = minha.get(k)
		var c: Variant = dele.get(k)
		if Store.is_new_field(k) and (sem_selo_minha or sem_selo_dele):
			r[k] = c if sem_selo_minha else a
			continue
		if a == c:
			r[k] = a
			continue
		if base is Dictionary:
			var b: Variant = base.get(k)
			if a == b:
				r[k] = c
				continue
			if c == b:
				r[k] = a
				continue
		r[k] = ganha.get(k)
		if base is Dictionary and perde.has(k):
			perdidos[k] = perde.get(k)
	# Comentários: união por id, em ordem de data.
	var por_id: Dictionary = {}
	for lista: Variant in [minha.get("comments", []), dele.get("comments", [])]:
		for com: Variant in lista:
			if com is Dictionary and not por_id.has(str(com.get("id", ""))):
				por_id[str(com.get("id", ""))] = com
	var comentarios: Array = por_id.values()
	comentarios.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.get("at", 0)) < float(y.get("at", 0)))
	r.comments = comentarios
	# Conflitos: os que já existiam dos dois lados + o novo.
	var conflitos: Array = []
	var vistos: Dictionary = {}
	for lista: Variant in [minha.get("conflicts", []), dele.get("conflicts", [])]:
		for x: Variant in lista:
			var chave: String = JSON.stringify(x)
			if not vistos.has(chave):
				vistos[chave] = true
				conflitos.append(x)
	if not perdidos.is_empty():
		conflitos.append({"at": int(perde.get("updated_at", 0)), "author": str(perde.get("updated_by", "")),
				"fields": perdidos})
	r.conflicts = conflitos
	r.updated_at = int(maxf(float(minha.get("updated_at", 0)), float(dele.get("updated_at", 0))))
	r.updated_by = str(ganha.get("updated_by", ""))
	return r


## Traz para o projeto o que mudou na pasta escondida (o que chegou do outro).
## Nunca sobrescreve um arquivo que você mudou DURANTE o sync (fica para o próximo).
static func _wt_para_local(repo: String, w: String, foto: Dictionary) -> bool:
	var origem: String = w.path_join(Store.DIR)
	var destino: String = Store.dir_path(repo)
	var trouxe: bool = false
	var na_wt: Dictionary = {}
	for rel: String in _arquivos(origem):
		na_wt[rel] = true
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(origem.path_join(rel))
		var alvo: String = destino.path_join(rel)
		var agora: Variant = FileAccess.get_file_as_bytes(alvo) if FileAccess.file_exists(alvo) else null
		if agora == bytes:
			continue
		if agora != foto.get(rel):
			continue  # mexeram nele enquanto sincronizava
		if agora != null and rel.get_extension() == "json":
			bytes = rescue_bytes(bytes, agora)
		_gravar(alvo, bytes)
		trouxe = true
	for rel: String in foto:
		if na_wt.has(rel):
			continue
		var alvo: String = destino.path_join(rel)
		if FileAccess.file_exists(alvo) and FileAccess.get_file_as_bytes(alvo) == foto[rel]:
			DirAccess.remove_absolute(alvo)  # o outro apagou (e você não mexeu)
			trouxe = true
	# Apagadas que já saíram do branch: tira da lista.
	var apagadas: Array = Store.deleted_ids(repo)
	var restam: Array = apagadas.filter(func(id: String) -> bool:
		return na_wt.has(id + ".json") or FileAccess.file_exists(Store.dir_path(repo).path_join(id + ".json")))
	if restam.size() != apagadas.size():
		Store.set_deleted_ids(repo, restam)
	return trouxe


# ---------- Estado (sem rede) ----------

## Tarefas Macro com mudança ainda não enviada (sem git: compara com a pasta escondida).
## -1 = ainda não sincronizou nenhuma vez.
static func pendentes(repo: String) -> int:
	var w: String = pasta_wt(repo)
	var destino: String = w.path_join(Store.DIR)
	if not DirAccess.dir_exists_absolute(destino):
		return -1
	var origem: String = Store.dir_path(repo)
	var ids: Dictionary = {}
	for rel: String in _arquivos(origem):
		var alvo: String = destino.path_join(rel)
		if not FileAccess.file_exists(alvo) or FileAccess.get_file_as_bytes(alvo) != FileAccess.get_file_as_bytes(origem.path_join(rel)):
			ids[_id_de(rel)] = true
	for id: String in Store.deleted_ids(repo):
		if FileAccess.file_exists(destino.path_join(id + ".json")):
			ids[id] = true
	return ids.size()


## Commits feitos na pasta escondida que ainda não chegaram no GitHub (ex.: sem internet).
static func nao_enviados(repo: String) -> int:
	var w: String = pasta_wt(repo)
	if not DirAccess.dir_exists_absolute(w):
		return 0
	var rem: String = remoto(repo)
	if rem == "":
		return 0
	var ref: String = ref_remota(rem)
	if G.run(repo, ["rev-parse", "--verify", "--quiet", ref]).code != 0:
		return int(G.out(w, ["rev-list", "--count", "HEAD"]))
	return int(G.out(w, ["rev-list", "--count", ref + "..HEAD"]))


## "Assinatura" das pastas de tarefas (nomes + datas): muda quando alguém grava de fora.
static func assinatura(repo: String) -> String:
	var partes: PackedStringArray = []
	for pasta: String in [Store.dir_path(repo), Store.internal_path(repo)]:
		for rel: String in _arquivos(pasta):
			partes.append("%s:%d" % [rel, FileAccess.get_modified_time(pasta.path_join(rel))])
	partes.append(str(Store.deleted_ids(repo)))
	return "|".join(partes)


# ---------- Arquivos ----------

## Arquivos de uma pasta de tarefas: <id>.json e shots/<arquivo>. Caminhos relativos.
static func _arquivos(pasta: String) -> Array[String]:
	var r: Array[String] = []
	if not DirAccess.dir_exists_absolute(pasta):
		return r
	for f: String in DirAccess.get_files_at(pasta):
		if f.get_extension() == "json":
			r.append(f)
	var shots: String = pasta.path_join(Store.SHOTS)
	if DirAccess.dir_exists_absolute(shots):
		for f: String in DirAccess.get_files_at(shots):
			if f.get_extension() in ["jpg", "png"]:
				r.append(Store.SHOTS + "/" + f)
	return r


static func _id_de(rel: String) -> String:
	return rel.get_file().get_basename().trim_suffix("_mine")


## Duas versões da mesma tarefa têm o mesmo conteúdo? (ignora espaços e ordem dos campos)
static func _mesma(a: Variant, b: Variant) -> bool:
	if not (a is Dictionary and b is Dictionary):
		return false
	return Store.to_json(a) == Store.to_json(b)


## A task file arriving (`incoming`) over the local one (`local`): when an old addon wrote it (no seal)
## over a sealed local version, the new fields come back from the local one (Store.rescue).
## Otherwise the incoming bytes as they are.
static func rescue_bytes(incoming: PackedByteArray, local: PackedByteArray) -> PackedByteArray:
	var chegou: Variant = Store.parse(incoming.get_string_from_utf8())
	var aqui: Variant = Store.parse(local.get_string_from_utf8())
	if chegou is Dictionary and aqui is Dictionary and Store.rescue(chegou, aqui):
		return Store.to_json(chegou).to_utf8_buffer()
	return incoming


## updated_at de um JSON de tarefa (0 se não der para ler).
static func _quando(bytes: PackedByteArray) -> float:
	var d: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	return float(d.get("updated_at", 0)) if d is Dictionary else 0.0


static func _gravar(caminho: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(caminho.get_base_dir())
	var f: FileAccess = FileAccess.open(caminho, FileAccess.WRITE)
	if f:
		f.store_buffer(bytes)
		f.close()


static func _copiar_tudo(origem: String, destino: String) -> void:
	for rel: String in _arquivos(origem):
		_gravar(destino.path_join(rel), FileAccess.get_file_as_bytes(origem.path_join(rel)))


## Apaga uma pasta inteira, inclusive arquivos ocultos (o ".git" do worktree).
static func _apagar_recursivo(pasta: String) -> void:
	var dir: DirAccess = DirAccess.open(pasta)
	if dir == null:
		return
	dir.include_hidden = true
	for sub: String in dir.get_directories():
		_apagar_recursivo(pasta.path_join(sub))
	for arquivo: String in dir.get_files():
		# Os objetos do git são somente-leitura no Windows: libera antes de apagar.
		FileAccess.set_read_only_attribute(pasta.path_join(arquivo), false)
		DirAccess.remove_absolute(pasta.path_join(arquivo))
	DirAccess.remove_absolute(pasta)
