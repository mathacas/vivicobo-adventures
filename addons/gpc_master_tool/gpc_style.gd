@tool
extends RefCounted
## Visual compartilhado de TODAS as ferramentas GPC (Git, Tasks e as próximas).
## Mudou aqui, muda em todas: assim elas ficam sempre padronizadas.
## Uso: const S = preload("res://addons/gpc_master_tool/gpc_style.gd")  ->  S.button(...)

# ---------- Cores ----------
## Cor primária: botões principais.
const PRIMARY: Color = Color("ffe135")
const PRIMARY_TEXT: Color = Color("1a1420")
## Cor da aba de cada ferramenta.
const TAB_GIT: Color = Color("ffe135")
const TAB_TASKS: Color = Color("6fdc8c")

const BG: Color = Color(0.06, 0.05, 0.09)
const CARD: Color = Color(1, 1, 1, 0.035)
const FIELD: Color = Color(0, 0, 0, 0.18)
const TEXT: Color = Color(1, 1, 1, 0.92)
const TEXT_DIM: Color = Color(1, 1, 1, 0.45)
const OK: Color = Color("81c995")
const ERROR: Color = Color("f28b82")
const WARN: Color = Color("fcad70")
const INFO: Color = Color("8ab4f8")

# ---------- Formas ----------
const RADIUS: int = 6  ## botões e campos
const RADIUS_CARD: int = 10  ## cartões e caixas
const GAP: int = 12  ## espaço entre blocos
const PAD: int = 12  ## margem da borda do painel


## Caixa arredondada. left >= 0 desenha uma faixa colorida grossa só na esquerda.
static func box(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0,
		radius: int = RADIUS, left: int = -1, margin: int = 10) -> StyleBoxFlat:
	var b: StyleBoxFlat = StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(border_w)
	if left >= 0:
		b.border_width_left = left
	b.set_corner_radius_all(radius)
	b.content_margin_left = margin + 2
	b.content_margin_right = margin + 2
	b.content_margin_top = margin - 2
	b.content_margin_bottom = margin - 2
	b.anti_aliasing = true
	return b


## Fallback of the panel tone when the editor theme can't be read (tests, scripts).
const PANEL_FALLBACK: Color = Color("1d2229")


## The editor's darker panel tone (the one behind the top menu bar), read from the editor theme so
## it follows the user's theme. Outside the editor (tests) it is PANEL_FALLBACK.
static func panel_color() -> Color:
	if Engine.is_editor_hint():
		var tema: Theme = EditorInterface.get_editor_theme()
		if tema:
			for nome: String in ["dark_color_2", "dark_color_1"]:
				if tema.has_color(nome, "Editor"):
					return tema.get_color(nome, "Editor")
			if tema.has_color("base_color", "Editor"):
				return tema.get_color("base_color", "Editor").darkened(0.3)
	return PANEL_FALLBACK


## A step above the panel (status header, QA strip, alert): a little lighter.
static func raised_color() -> Color:
	return panel_color().lerp(Color.WHITE, 0.035)


## A step below the panel (log, file list): a little darker.
static func sunken_color() -> Color:
	return panel_color().darkened(0.22)


## Flat box: no rounding, optional hairline on one side (bottom = the state line of the header).
static func flat(bg: Color, margin_x: int = PAD, margin_y: int = 8) -> StyleBoxFlat:
	var b: StyleBoxFlat = StyleBoxFlat.new()
	b.bg_color = bg
	b.content_margin_left = margin_x
	b.content_margin_right = margin_x
	b.content_margin_top = margin_y
	b.content_margin_bottom = margin_y
	return b


## Panel background of a tool: the editor's dark panel tone, flat. `pad` = inner margin
## (0 when the tool lays out its own edge-to-edge header).
static func setup_panel(panel: PanelContainer, pad: int = PAD) -> void:
	panel.add_theme_stylebox_override("panel", flat(panel_color(), pad, pad))


## Botão. primary = amarelo cheio (ação principal); senão, escuro com contorno.
static func button(text: String, action: Callable, primary: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 36 if primary else 32)
	if action.is_valid():
		b.pressed.connect(action)
	if primary:
		paint_button(b, PRIMARY, PRIMARY, PRIMARY_TEXT)
		b.add_theme_font_size_override("font_size", 14)
	else:
		paint_button(b, Color(1, 1, 1, 0.06), Color(0, 0, 0, 0), TEXT)
	return b


## Botão pequeno (setas, ações dentro de cartões).
static func small_button(text: String, action: Callable, tooltip: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tooltip
	b.custom_minimum_size = Vector2(28, 24)
	b.add_theme_font_size_override("font_size", 12)
	if action.is_valid():
		b.pressed.connect(action)
	paint_button(b, Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), TEXT_DIM, 4)
	return b


static func paint_button(b: Button, bg: Color, border: Color, fg: Color, margin: int = 10) -> void:
	b.add_theme_stylebox_override("normal", box(bg, border, 1, RADIUS, -1, margin))
	b.add_theme_stylebox_override("hover", box(bg.lightened(0.15), border.lightened(0.2), 1, RADIUS, -1, margin))
	b.add_theme_stylebox_override("pressed", box(bg.darkened(0.15), border, 1, RADIUS, -1, margin))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), Color(border, 0.6), 1, RADIUS, -1, margin))
	b.add_theme_stylebox_override("disabled", box(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.06), 1, RADIUS, -1, margin))
	for nome: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(nome, fg)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3))


const HoldButton = preload("res://addons/gpc_master_tool/gpc_hold_button.gd")
## Fill of a hold-to-confirm button (destructive action).
const HOLD_FILL: Color = ERROR


## Hold-to-confirm button (destructive: overwrites work). `action` runs once the hold completes.
static func hold_button(text: String, action: Callable, tip: String = "", hold_time: float = 1.0) -> HoldButton:
	var b := HoldButton.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(0, 32)
	b.hold_time = hold_time
	b.fill_color = HOLD_FILL
	paint_button(b, Color(1, 1, 1, 0.06), Color(HOLD_FILL, 0.5), HOLD_FILL)
	if action.is_valid():
		b.confirmed.connect(action)
	return b


static func line_edit(placeholder: String) -> LineEdit:
	var e: LineEdit = LineEdit.new()
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(0, 34)
	e.add_theme_stylebox_override("normal", box(FIELD, Color(1, 1, 1, 0.06), 1))
	e.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), PRIMARY, 1))
	e.add_theme_stylebox_override("read_only", box(Color(0, 0, 0, 0.15), Color(1, 1, 1, 0.05), 1))
	return e


static func option_button(items: Array) -> OptionButton:
	var o: OptionButton = OptionButton.new()
	for item: Variant in items:
		o.add_item(str(item))
	o.custom_minimum_size = Vector2(0, 32)
	paint_button(o, FIELD, Color(1, 1, 1, 0.06), TEXT)
	return o


static func label(text: String, size: int = 13, color: Color = TEXT) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Título pequeno em maiúsculas que separa as seções (RECEIVE, SEND...).
static func section(text: String) -> Label:
	return label(text.to_upper(), 10, Color(1, 1, 1, 0.38))


## Caixa escura para listas e registros.
static func well() -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(1, 1, 1, 0.02), Color(0, 0, 0, 0), 0, RADIUS_CARD))
	return p


## Flat sunken box (log, file list): darker than the panel, no rounding.
static func sunken() -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(sunken_color(), 8, 6))
	return p


# ---------- File kinds (GPC Git changes list) ----------
## Tag text and color of each file kind. `config` = a path of tools/git/config_paths.txt.
const FILE_KINDS: Dictionary = {
	"scene": {"tag": "scene", "color": Color("8ab4f8")},
	"script": {"tag": "script", "color": Color("81c995")},
	"shader": {"tag": "shader", "color": Color("78d9ec")},
	"resource": {"tag": "res", "color": Color("d7aefb")},
	"image": {"tag": "image", "color": Color("fcad70")},
	"aseprite": {"tag": "ase", "color": Color("f6aea9")},
	"audio": {"tag": "audio", "color": Color("fdd663")},
	"font": {"tag": "font", "color": Color("e8eaed")},
	"config": {"tag": "config", "color": Color("ffe135")},
	"data": {"tag": "data", "color": Color("a8c7fa")},
	"doc": {"tag": "doc", "color": Color("a9b1bd")},
	"task": {"tag": "task", "color": Color("6fdc8c")},
	"other": {"tag": "file", "color": Color(1, 1, 1, 0.5)},
}


## Kind of a repo file by its path (see FILE_KINDS).
static func file_kind(path: String) -> String:
	if path.begins_with(".gpc/tasks/"):
		return "task"
	match path.get_extension().to_lower():
		"tscn", "scn":
			return "scene"
		"gd", "cs", "sh":
			return "script"
		"gdshader", "gdshaderinc", "shader":
			return "shader"
		"tres", "res":
			return "resource"
		"png", "jpg", "jpeg", "webp", "svg", "bmp":
			return "image"
		"aseprite", "ase":
			return "aseprite"
		"wav", "ogg", "mp3":
			return "audio"
		"ttf", "otf", "woff", "woff2", "fnt":
			return "font"
		"cfg", "godot", "import", "uid", "ini":
			return "config"
		"json", "csv", "txt", "hex":
			return "data"
		"md":
			return "doc"
	return "other"


## Bolinha com as iniciais da pessoa, numa cor fixa para cada nome.
## Avatar redondo: a foto (se tiver; já vem recortada em círculo pelo gpc_avatars.gd)
## ou as iniciais na cor da pessoa.
static func avatar(name: String, size: float = 26.0, foto: Texture2D = null) -> Control:
	if foto:
		var img: TextureRect = TextureRect.new()
		img.texture = foto
		img.custom_minimum_size = Vector2(size, size)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.tooltip_text = name
		return img
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cor: Color = Color.from_hsv(float(abs(name.hash()) % 360) / 360.0, 0.45, 0.85)
	var b: StyleBoxFlat = box(Color(cor, 0.25), cor, 1, int(size / 2.0), -1, 0)
	p.add_theme_stylebox_override("panel", b)
	var l: Label = label(initials(name), 11, cor)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


static func initials(name: String) -> String:
	var partes: PackedStringArray = name.strip_edges().split(" ", false)
	if partes.is_empty():
		return "?"
	if partes.size() == 1:
		return partes[0].substr(0, 2).to_upper()
	return (partes[0].substr(0, 1) + partes[-1].substr(0, 1)).to_upper()


## "now", "5m ago", "3h ago", "2d ago".
static func ago(unix: float) -> String:
	var s: int = int(Time.get_unix_time_from_system() - unix)
	if s < 60:
		return "now"
	if s < 3600:
		return "%dm ago" % (s / 60)
	if s < 86400:
		return "%dh ago" % (s / 3600)
	return "%dd ago" % (s / 86400)


# ---------- GPC Tasks: test cards, decisions and checklist (GT2) ----------
# Visual pieces only; the panel logic (patch / set_check, columns) lives in the dock.
# Colors follow the DS semantic tokens: ok green, bug orange, fixed blue (info), no red.

## Test state colors (`test.state`).
const TEST_TO_TEST: Color = Color(1, 1, 1, 0.55)  ## neutral
const TEST_BUG: Color = WARN  ## orange
const TEST_FIXED: Color = INFO  ## blue: fixed, test again
const TEST_OK: Color = OK
## Header color of the derived "To test" column.
const COLUMN_TO_TEST: Color = Color("ffd166")
## Decision answer colors.
const DECISION_YES: Color = OK
const DECISION_NO: Color = ERROR
## Progress bar track.
const PROGRESS_TRACK: Color = Color(1, 1, 1, 0.08)

const TEST_STATES: Dictionary = {
	"to_test": {"text": "To test", "color": TEST_TO_TEST, "icon": "○"},
	"bug": {"text": "Bug", "color": TEST_BUG, "icon": "!"},
	"fixed": {"text": "Fixed, test again", "color": TEST_FIXED, "icon": "↻"},
	"ok": {"text": "OK", "color": TEST_OK, "icon": "✓"},
}
## Checklist marks in the notes: "- [ ] ", "- [x] ", "- [!] ", "- [~] ".
const CHECK_MARKS: Dictionary = {
	" ": {"glyph": "☐", "color": TEXT_DIM, "tip": "To do"},
	"x": {"glyph": "☑", "color": TEST_OK, "tip": "OK"},
	"!": {"glyph": "!", "color": TEST_BUG, "tip": "Bug"},
	"~": {"glyph": "↻", "color": TEST_FIXED, "tip": "Fixed, test again"},
}
## Decision button texts per `decision.options`: [positive, negative], with the answer keys.
const DECISION_OPTIONS: Dictionary = {
	"yes_no": [{"answer": "yes", "text": "Yes"}, {"answer": "no", "text": "No"}],
	"do_skip": [{"answer": "do", "text": "Do it"}, {"answer": "skip", "text": "Not needed"}],
}


static func test_state_color(state: String) -> Color:
	return TEST_STATES.get(state, TEST_STATES.to_test).color


## Card background with a left stripe in the test state color (same anatomy as the other cards).
static func test_card_box(state: String) -> StyleBoxFlat:
	var cor: Color = test_state_color(state)
	var bg: Color = CARD if state == "to_test" else Color(cor, 0.07)
	return box(bg, cor, 0, RADIUS, 3, 8)


## Card background for a decision: neutral while open, green/red tint once answered.
static func decision_card_box(answer: String) -> StyleBoxFlat:
	if answer == "":
		return box(CARD, INFO, 0, RADIUS, 3, 8)
	var cor: Color = DECISION_YES if answer in ["yes", "do"] else DECISION_NO
	return box(Color(cor, 0.07), cor, 0, RADIUS, 3, 8)


## Small pill with the test state ("! Bug", "↻ Fixed, test again", round shown when > 1).
static func state_chip(state: String, round_n: int = 0) -> PanelContainer:
	var info: Dictionary = TEST_STATES.get(state, TEST_STATES.to_test)
	var cor: Color = info.color
	var p: PanelContainer = PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b: StyleBoxFlat = box(Color(cor, 0.16), Color(cor, 0.5), 1, 9, -1, 0)
	b.content_margin_left = 7
	b.content_margin_right = 7
	b.content_margin_top = 1
	b.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", b)
	var txt: String = "%s %s" % [info.icon, info.text]
	if round_n > 1:
		txt += "  #%d" % round_n
	p.add_child(label(txt, 11, cor))
	return p


## Big filled decision button (green positive / red negative). `chosen` = this is the answer;
## the other button of an answered card should be passed `dimmed = true`.
static func decision_button(text: String, action: Callable, positive: bool,
		chosen: bool = false, dimmed: bool = false) -> Button:
	var cor: Color = DECISION_YES if positive else DECISION_NO
	var b: Button = Button.new()
	b.text = ("✓ " + text) if chosen else text
	b.custom_minimum_size = Vector2(0, 36)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 14)
	if action.is_valid():
		b.pressed.connect(action)
	if chosen:
		paint_button(b, cor, cor, PRIMARY_TEXT)
	elif dimmed:
		paint_button(b, Color(1, 1, 1, 0.03), Color(cor, 0.25), Color(cor, 0.45))
	else:
		paint_button(b, Color(cor, 0.14), Color(cor, 0.7), cor)
	return b


## Test action button (OK green / Bug orange), same size as the decision buttons.
static func test_button(text: String, action: Callable, color: Color) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if action.is_valid():
		b.pressed.connect(action)
	paint_button(b, Color(color, 0.14), Color(color, 0.7), color)
	return b


## The two scene buttons of a test card: "Open" (in the editor) and "▶ Run" (plays the scene).
static func scene_buttons(scene_path: String, on_open: Callable, on_run: Callable) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	var abrir: Button = small_button("Open", on_open, "Open in the editor: " + scene_path)
	var rodar: Button = small_button("▶ Run", on_run, "Run the scene: " + scene_path)
	paint_button(rodar, Color(TEST_OK, 0.12), Color(TEST_OK, 0.45), TEST_OK, 4)
	h.add_child(abrir)
	h.add_child(rodar)
	return h


## One checklist line: mark toggle ([ ]<->[x]), text, and a bug button that marks [!].
## `mark` is the char between the brackets: " ", "x", "!" or "~".
static func check_row(mark: String, text: String, on_toggle: Callable, on_bug: Callable) -> HBoxContainer:
	var info: Dictionary = CHECK_MARKS.get(mark, CHECK_MARKS[" "])
	var cor: Color = info.color
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var toggle: Button = Button.new()
	toggle.text = info.glyph
	toggle.tooltip_text = info.tip
	toggle.custom_minimum_size = Vector2(24, 22)
	toggle.add_theme_font_size_override("font_size", 13)
	if on_toggle.is_valid():
		toggle.pressed.connect(on_toggle)
	paint_button(toggle, Color(cor, 0.1), Color(cor, 0.4), cor, 2)
	h.add_child(toggle)
	var l: Label = label(text, 12, TEXT_DIM if mark == "x" else TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	var bug: Button = small_button("🐞", on_bug, "Mark this item as a bug")
	if mark == "!":
		paint_button(bug, Color(TEST_BUG, 0.2), Color(TEST_BUG, 0.6), TEST_BUG, 4)
	h.add_child(bug)
	return h


## Checklist progress: a thin bar plus "2/3" (and "!1" in orange when there are bugs).
## Bar color: orange with a bug, green when complete, blue otherwise.
static func check_progress(done: int, total: int, bugs: int = 0) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var cor: Color = TEST_BUG if bugs > 0 else (TEST_OK if total > 0 and done >= total else INFO)
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxi(total, 1)
	bar.value = done
	bar.custom_minimum_size = Vector2(0, 6)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", box(PROGRESS_TRACK, Color(0, 0, 0, 0), 0, 3, -1, 0))
	bar.add_theme_stylebox_override("fill", box(cor, Color(0, 0, 0, 0), 0, 3, -1, 0))
	h.add_child(bar)
	h.add_child(label("%d/%d" % [done, total], 11, cor))
	if bugs > 0:
		h.add_child(label("!%d" % bugs, 11, TEST_BUG))
	return h


## "answered by mathacas, 5m ago" line under an answered decision or a test result.
static func answered_by(who: String, unix: float) -> Label:
	return label("%s · %s" % [who, ago(unix)], 10, TEXT_DIM)


static func now_hhmm() -> String:
	return Time.get_time_string_from_system().substr(0, 5)


## Deixa o controle encolher com o painel: texto cortado com "…" (o texto inteiro vai no
## tooltip, se ainda não tiver um). Use em botões e listas que ficam em painéis laterais.
static func shrink(c: Control) -> Control:
	if c is OptionButton:
		(c as OptionButton).fit_to_longest_item = false
	if c is Button:
		var b: Button = c as Button
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if b.tooltip_text == "":
			b.tooltip_text = b.text
	elif c is Label:
		var l: Label = c as Label
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return c
