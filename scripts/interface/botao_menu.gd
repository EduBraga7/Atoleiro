class_name BotaoMenu
extends RefCounted
## Botão de texto dos menus: sem caixa, com um traço de tinta quando em foco.


static func criar(texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(430, 62)
	b.add_theme_font_override("font", preload("res://assets/fontes/barlow_condensed_700.woff2"))
	b.add_theme_font_size_override("font_size", 38)
	var vazio := StyleBoxFlat.new()
	vazio.bg_color = Color(0, 0, 0, 0)
	vazio.content_margin_left = 20
	var foco := vazio.duplicate() as StyleBoxFlat
	foco.bg_color = Color(0.62, 0.23, 0.10, 0.9)
	foco.border_color = Color("eadfc2")
	foco.border_width_left = 6
	b.add_theme_stylebox_override("normal", vazio)
	b.add_theme_stylebox_override("hover", foco)
	b.add_theme_stylebox_override("focus", foco)
	b.add_theme_stylebox_override("pressed", foco)
	for estado: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(estado, Color("eadfc2"))
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(acao)
	return b
