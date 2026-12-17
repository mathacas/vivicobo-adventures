@tool
extends Node
## Fotos da equipe (as do GitHub), para o GPC Tasks.
##
## O repositório é privado, então a API do GitHub não responde sem login. Mas o GitHub
## tem um endereço público que devolve a foto de perfil pelo e-mail usado nos commits:
##   https://avatars.githubusercontent.com/u/e?email=<email>&s=64
## (o e-mail de cada pessoa vem do próprio git log). Sem login e sem token.
##
## - Baixa uma de cada vez, sem travar o editor (HTTPRequest).
## - Recorta em círculo e guarda em user://gpc_avatars/ (fora do projeto, não vai pro Git).
## - Busca de novo depois de DIAS_VALIDADE; quem não tem foto é lembrado por 1 dia.
## - Sem internet ou sem foto: quem chama mostra as iniciais (gpc_style.avatar).

## Uma foto nova chegou: redesenhe o que mostra essa pessoa.
signal foto_chegou(email: String)

const PASTA: String = "user://gpc_avatars"
const TAMANHO: int = 64
const DIAS_VALIDADE: float = 7.0
const URL: String = "https://avatars.githubusercontent.com/u/e?email=%s&s=%d"

var _texturas: Dictionary = {}  ## email -> Texture2D
var _sem_foto: Dictionary = {}  ## email -> true (já tentou: não tem foto)
var _fila: Array[String] = []
var _baixando: String = ""
var _http: HTTPRequest


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(PASTA)
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_baixou)


## Foto redonda da pessoa, ou null (ainda baixando, sem foto ou sem e-mail).
## Na primeira vez pede para baixar; quando chegar, emite foto_chegou.
func foto(email: String) -> Texture2D:
	email = email.strip_edges().to_lower()
	if email == "" or _sem_foto.has(email):
		return null
	if _texturas.has(email):
		return _texturas[email]
	var arquivo: String = _arquivo(email)
	var marca_sem_foto: String = arquivo + ".none"
	if FileAccess.file_exists(marca_sem_foto) and _idade_dias(marca_sem_foto) < 1.0:
		_sem_foto[email] = true
		return null
	if FileAccess.file_exists(arquivo):
		var img: Image = Image.load_from_file(arquivo)
		if img and not img.is_empty():
			_texturas[email] = ImageTexture.create_from_image(img)
			if _idade_dias(arquivo) > DIAS_VALIDADE:
				_pedir(email)  # mostra a antiga e atualiza por trás
			return _texturas[email]
	_pedir(email)
	return null


func _pedir(email: String) -> void:
	if email == _baixando or email in _fila:
		return
	_fila.append(email)
	_proximo()


func _proximo() -> void:
	if _baixando != "" or _fila.is_empty() or not is_inside_tree():
		return
	_baixando = _fila.pop_front()
	var erro: Error = _http.request(URL % [_baixando.uri_encode(), TAMANHO])
	if erro != OK:
		_baixando = ""
		_proximo()


func _baixou(resultado: int, codigo: int, _cabecalhos: PackedStringArray, corpo: PackedByteArray) -> void:
	var email: String = _baixando
	_baixando = ""
	var img: Image = null
	if resultado == HTTPRequest.RESULT_SUCCESS and codigo == 200:
		img = _ler_imagem(corpo)
	if img:
		img = _redonda(img)
		img.save_png(_arquivo(email))
		_texturas[email] = ImageTexture.create_from_image(img)
		_sem_foto.erase(email)
		foto_chegou.emit(email)
	elif resultado == HTTPRequest.RESULT_SUCCESS:
		# Respondeu, mas sem foto (e-mail sem conta no GitHub): não tenta de novo hoje.
		_sem_foto[email] = true
		var f: FileAccess = FileAccess.open(_arquivo(email) + ".none", FileAccess.WRITE)
		if f:
			f.close()
	# Sem internet: não marca nada; tenta de novo na próxima vez que o quadro pedir.
	_proximo()


## PNG ou JPEG (o GitHub manda os dois), pelos primeiros bytes.
static func _ler_imagem(corpo: PackedByteArray) -> Image:
	if corpo.size() < 4:
		return null
	var img: Image = Image.new()
	var erro: Error = ERR_FILE_UNRECOGNIZED
	if corpo[0] == 0x89 and corpo[1] == 0x50:
		erro = img.load_png_from_buffer(corpo)
	elif corpo[0] == 0xFF and corpo[1] == 0xD8:
		erro = img.load_jpg_from_buffer(corpo)
	elif corpo[0] == 0x47 and corpo[1] == 0x49:
		return null  # GIF: o Godot não lê; fica com as iniciais
	return img if erro == OK and not img.is_empty() else null


## Recorta em círculo (borda suave), no tamanho padrão.
static func _redonda(img: Image) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != TAMANHO or img.get_height() != TAMANHO:
		img.resize(TAMANHO, TAMANHO, Image.INTERPOLATE_BILINEAR)
	var centro: float = TAMANHO * 0.5
	for y: int in TAMANHO:
		for x: int in TAMANHO:
			var d: float = Vector2(x + 0.5 - centro, y + 0.5 - centro).length()
			var a: float = clampf(centro - d, 0.0, 1.0)
			if a < 1.0:
				var c: Color = img.get_pixel(x, y)
				c.a *= a
				img.set_pixel(x, y, c)
	return img


## Círculo da cor da pessoa (a mesma das iniciais), para o dropdown de quem não tem foto.
static func circulo(nome: String) -> ImageTexture:
	var img: Image = Image.create(TAMANHO, TAMANHO, false, Image.FORMAT_RGBA8)
	img.fill(cor_de(nome))
	return ImageTexture.create_from_image(_redonda(img))


## Mesma cor do gpc_style.avatar (pelo nome).
static func cor_de(nome: String) -> Color:
	return Color.from_hsv(float(abs(nome.hash()) % 360) / 360.0, 0.45, 0.85)


static func _arquivo(email: String) -> String:
	return PASTA.path_join(email.md5_text() + ".png")


static func _idade_dias(arquivo: String) -> float:
	return (Time.get_unix_time_from_system() - FileAccess.get_modified_time(arquivo)) / 86400.0
