@tool
extends Control
## Ícone de estado do GPC, desenhado por código (nítido em qualquer tamanho).
## GIRANDO = bolinhas girando (trabalhando). Os outros entram com um "pulinho".

enum Modo { NADA, GIRANDO, OK, ERRO, NOVIDADE, AVISO }

const COR_GIRANDO: Color = Color("ffe135")
const COR_OK: Color = Color("81c995")
const COR_ERRO: Color = Color("f28b82")
const COR_NOVIDADE: Color = Color("ffe135")
const COR_AVISO: Color = Color("fcad70")
const COR_NADA: Color = Color(1, 1, 1, 0.3)

var modo: Modo = Modo.NADA:
	set(v):
		if v != modo:
			modo = v
			_pop = 0.0
			queue_redraw()

var _t: float = 0.0
var _pop: float = 1.0


func _process(delta: float) -> void:
	_t += delta
	if _pop < 1.0:
		_pop = minf(1.0, _pop + delta * 3.0)
	if modo == Modo.GIRANDO or _pop < 1.0:
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5 - 2.0
	match modo:
		Modo.GIRANDO:
			# 8 bolinhas; a "cabeça" dá a volta e as outras vão apagando atrás dela.
			var cabeca: float = fmod(_t * 11.0, 8.0)
			for i: int in 8:
				var atras: float = fmod(cabeca - i + 8.0, 8.0)
				var a: float = 1.0 - atras / 8.0
				var pos: Vector2 = c + Vector2.from_angle(TAU * i / 8.0 - PI * 0.5) * r * 0.72
				draw_circle(pos, r * 0.15 * (0.55 + 0.45 * a), Color(COR_GIRANDO, 0.2 + 0.8 * a), true, -1.0, true)
		Modo.OK:
			var s: float = r * _escala_pop()
			_circulo(c, s, COR_OK)
			draw_polyline(PackedVector2Array([c + Vector2(-0.42, 0.02) * s, c + Vector2(-0.12, 0.32) * s,
					c + Vector2(0.44, -0.28) * s]), COR_OK, 2.5, true)
		Modo.ERRO:
			var s: float = r * _escala_pop()
			_circulo(c, s, COR_ERRO)
			draw_line(c + Vector2(-0.32, -0.32) * s, c + Vector2(0.32, 0.32) * s, COR_ERRO, 2.5, true)
			draw_line(c + Vector2(0.32, -0.32) * s, c + Vector2(-0.32, 0.32) * s, COR_ERRO, 2.5, true)
		Modo.NOVIDADE:
			var s: float = r * _escala_pop()
			# A seta balança de leve para chamar atenção.
			var dy: float = sin(_t * 4.0) * 0.06 * s if _pop >= 1.0 else 0.0
			_circulo(c, s, COR_NOVIDADE)
			draw_line(c + Vector2(0, -0.45 * s + dy), c + Vector2(0, 0.38 * s + dy), COR_NOVIDADE, 2.5, true)
			draw_polyline(PackedVector2Array([c + Vector2(-0.32 * s, 0.08 * s + dy), c + Vector2(0, 0.4 * s + dy),
					c + Vector2(0.32 * s, 0.08 * s + dy)]), COR_NOVIDADE, 2.5, true)
			queue_redraw()
		Modo.AVISO:
			var s: float = r * _escala_pop()
			_circulo(c, s, COR_AVISO)
			draw_line(c + Vector2(0, -0.45) * s, c + Vector2(0, 0.1) * s, COR_AVISO, 2.8, true)
			draw_circle(c + Vector2(0, 0.36) * s, 2.0, COR_AVISO, true, -1.0, true)
		_:
			draw_circle(c, r * 0.3, COR_NADA, true, -1.0, true)


func _circulo(c: Vector2, raio: float, cor: Color) -> void:
	draw_circle(c, raio, Color(cor, 0.16), true, -1.0, true)
	draw_arc(c, raio, 0.0, TAU, 40, cor, 2.0, true)


## Entra pequeno, passa um pouco do tamanho e assenta (ease out back).
func _escala_pop() -> float:
	var t: float = _pop - 1.0
	var c1: float = 1.70158
	return lerpf(0.55, 1.0, 1.0 + (c1 + 1.0) * t * t * t + c1 * t * t)
