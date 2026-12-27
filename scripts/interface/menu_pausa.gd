class_name MenuPausa
extends CanvasLayer
## Pausa: continuar, voltar ao último ponto, menu.

signal voltar_ponto


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var fundo := ColorRect.new()
	fundo.color = Color(0.05, 0.03, 0.02, 0.66)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var caixa := VBoxContainer.new()
	caixa.position = Vector2(150, 330)
	caixa.add_theme_constant_override("separation", 10)
	add_child(caixa)
	var titulo := Label.new()
	titulo.text = "PAUSA"
	titulo.add_theme_font_override("font", preload("res://assets/fontes/alfa_slab_one.woff2"))
	titulo.add_theme_font_size_override("font_size", 76)
	titulo.add_theme_color_override("font_color", Color("eadfc2"))
	caixa.add_child(titulo)
	for item: Array in [["Continuar", fechar], ["Voltar ao último ponto", _voltar], [Qualidade.texto(), _qualidade], ["Menu inicial", _menu],
			["Sair do jogo", Controles.sair]]:
		caixa.add_child(BotaoMenu.criar(item[0], item[1]))


func abrir() -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(find_children("*", "Button", true, false)[0] as Button).grab_focus()


func fechar() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(evento: InputEvent) -> void:
	if visible and evento.is_action_pressed("pausa"):
		get_viewport().set_input_as_handled()
		fechar()


func _voltar() -> void:
	fechar()
	voltar_ponto.emit()


func _qualidade() -> void:
	Qualidade.proxima(get_tree())
	(get_viewport().gui_get_focus_owner() as Button).text = Qualidade.texto()


func _menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://cenas/menu.tscn")
