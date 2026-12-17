@tool
extends Control
## Barrinha fina com um brilho correndo de um lado para o outro enquanto o GPC trabalha.
## Se ela está se mexendo, o painel não travou.
## Parada, ela mostra `linha` (a cor do estado no cabeçalho); sem `linha`, um traço apagado.

var cor: Color = Color("ffe135")
## Color drawn while idle (the state line of the status header). Transparent = faint track.
var linha: Color = Color(0, 0, 0, 0):
	set(v):
		linha = v
		queue_redraw()
var ativo: bool = false:
	set(v):
		ativo = v
		queue_redraw()

var _t: float = 0.0


func _process(delta: float) -> void:
	if ativo:
		_t += delta
		queue_redraw()


func _draw() -> void:
	if not ativo:
		draw_rect(Rect2(Vector2.ZERO, size), linha if linha.a > 0.0 else Color(1, 1, 1, 0.06))
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(cor, 0.18))
	var largura: float = size.x * 0.35
	var x: float = fmod(_t * 0.9, 1.0) * (size.x + largura) - largura
	var ini: float = maxf(x, 0.0)
	var fim: float = minf(x + largura, size.x)
	if fim > ini:
		draw_rect(Rect2(ini, 0, fim - ini, size.y), cor)
