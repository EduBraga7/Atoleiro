class_name Papel
extends RefCounted
## Peças das telas de papel (cooperativa, recibo, mapa, resgate): folha, textos e botões impressos.

const TINTA := Color("2b1a12")
const TINTA_FRACA := Color(0.17, 0.10, 0.07, 0.66)
const TERRA := Color("a13f1c")
const VERDE := Color("45602a")
const LINHA := Color(0.17, 0.10, 0.07, 0.28)
const F_TITULO := preload("res://assets/fontes/alfa_slab_one.woff2")
const F_FORTE := preload("res://assets/fontes/barlow_condensed_700.woff2")
const F_MEDIA := preload("res://assets/fontes/barlow_condensed_500.woff2")
const FUNDO := preload("res://assets/texturas/papel.png")


static func folha(margem := 44) -> PanelContainer:
	var p := PanelContainer.new()
	var estilo := StyleBoxTexture.new()
	estilo.texture = FUNDO
	estilo.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	estilo.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	estilo.set_content_margin_all(margem)
	p.add_theme_stylebox_override("panel", estilo)
	# Sombra num painel atrás: StyleBoxTexture não tem sombra própria.
	p.draw.connect(func() -> void:
		for i in 6:
			p.draw_rect(Rect2(Vector2.ZERO, p.size).grow(0.5), Color(0.2, 0.12, 0.07, 0.10), false, 1.0 + i))
	return p


static func texto(frase: String, tam: int, cor := TINTA, fonte: Font = F_MEDIA, quebra := false) -> Label:
	var l := Label.new()
	l.text = frase
	l.add_theme_font_override("font", fonte)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if quebra:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Texto à esquerda e valor à direita, com pontinhos de nota fiscal no meio.
static func linha(nome: String, valor: String, tam := 28, cor := TINTA, fonte: Font = F_MEDIA) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(texto(nome, tam, cor, fonte))
	var meio := Control.new()
	meio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meio.draw.connect(func() -> void:
		var x := 4.0
		while x < meio.size.x:
			meio.draw_circle(Vector2(x, meio.size.y * 0.72), 1.4, LINHA)
			x += 9.0)
	h.add_child(meio)
	h.add_child(texto(valor, tam, cor, F_FORTE))
	return h


static func risco() -> ColorRect:
	var r := ColorRect.new()
	r.color = LINHA
	r.custom_minimum_size.y = 2
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _caixa(fundo: Color, borda: Color, grossura: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = borda
	s.set_border_width_all(grossura)
	s.set_corner_radius_all(3)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


## Botão impresso: borda fina, e bloco de tinta quando em foco.
static func botao(frase: String, acao: Callable, tam := 28, altura := 60) -> Button:
	var b := Button.new()
	b.text = frase
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = altura
	b.add_theme_font_override("font", F_FORTE)
	b.add_theme_font_size_override("font_size", tam)
	var foco := _caixa(TERRA, TINTA, 2)
	b.add_theme_stylebox_override("normal", _caixa(Color(1, 1, 1, 0.16), Color(TINTA, 0.55), 2))
	b.add_theme_stylebox_override("disabled", _caixa(Color(0, 0, 0, 0.03), Color(TINTA, 0.2), 2))
	for estado: String in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(estado, foco)
	b.add_theme_color_override("font_color", TINTA)
	b.add_theme_color_override("font_disabled_color", Color(TINTA, 0.4))
	for estado: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(estado, Color("f4e9cd"))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			b.grab_focus())
	b.pressed.connect(acao)
	return b


## Aba aberta: bloco de tinta.
static func marcar_aba(b: Button, aberta: bool) -> void:
	b.add_theme_stylebox_override("normal", _caixa(TINTA, TINTA, 2) if aberta else _caixa(Color(1, 1, 1, 0.16), Color(TINTA, 0.55), 2))
	b.add_theme_color_override("font_color", Color("f4e9cd") if aberta else TINTA)


## Item escolhido na lista: tarja grossa à esquerda.
static func marcar_item(b: Button) -> void:
	var s := _caixa(Color(TERRA, 0.10), TERRA, 2)
	s.border_width_left = 12
	b.add_theme_stylebox_override("normal", s)


## Botão de várias linhas: `partes` = [[texto, tamanho, forte, à direita]...]; as cores seguem o foco.
static func cartao(partes: Array, acao: Callable, altura: int) -> Button:
	var b := botao("", acao, 28, altura)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for lado: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + lado, 20)
	b.add_child(m)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	var textos: Array[Label] = []
	for direita: bool in [false, true]:
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -2)
		if not direita:
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		for p: Array in partes:
			if p[3] != direita or p[0] == "":
				continue
			var l := texto(p[0], p[1], TINTA, F_FORTE if p[2] else F_MEDIA)
			if direita:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v.add_child(l)
			textos.append(l)
	var pintar := func() -> void:
		for l in textos:
			var cor := Color(TINTA, 0.4) if b.disabled else (Color("f4e9cd") if b.has_focus() else TINTA)
			l.add_theme_color_override("font_color", cor)
	b.focus_entered.connect(pintar)
	b.focus_exited.connect(pintar)
	b.ready.connect(pintar)
	b.set_meta("pintar", pintar)
	return b


## Carimbo torto, com a tinta falhada de quem bate com pressa.
static func carimbo(frase: String, cor := TERRA, tam := 58) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var largura := F_TITULO.get_string_size(frase, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		c.draw_set_transform(Vector2.ZERO, deg_to_rad(-9.0))
		var r := Rect2(-largura * 0.5 - 24, -tam * 0.95, largura + 48, tam * 1.4)
		c.draw_rect(r, Color(cor, 0.72), false, 6.0)
		c.draw_rect(r.grow(-9.0), Color(cor, 0.6), false, 2.0)
		c.draw_string(F_TITULO, Vector2(-largura * 0.5, 0), frase, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(cor, 0.78))
		var sorte := RandomNumberGenerator.new()
		sorte.seed = 1400
		for i in 90:
			c.draw_circle(r.position + Vector2(sorte.randf() * r.size.x, sorte.randf() * r.size.y),
				sorte.randf_range(0.6, 2.6), Color(0.92, 0.87, 0.75, 0.75)))
	return c
