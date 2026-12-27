class_name MenuPausa
extends CanvasLayer
## Pausa: continuar, voltar ao último ponto, menu.

signal voltar_ponto

var _caixa: VBoxContainer
var _jornada: Jornada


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
	_caixa = caixa
	_montar()


func _montar() -> void:
	for b in _caixa.get_children():
		if b is Button:
			b.queue_free()
			_caixa.remove_child(b)
	var itens: Array = [["Continuar", fechar]]
	if _jornada != null:
		itens += [["Mapa", _abrir_tela.bind("abrir_mapa")], ["Pedir resgate", _abrir_tela.bind("abrir_resgate")]]
		# No controle não sobra botão para a sapata: ela mora aqui.
		if _jornada.caminhao().forca_sapata() > 0.0:
			itens.insert(2, ["Recolher a sapata" if _jornada.caminhao().ancorado else "Cravar a sapata", _sapata])
	else:
		itens += [["Voltar ao último ponto", _voltar], [texto_veiculo(), _veiculo]]
	itens += [[Qualidade.texto(), _qualidade], ["Salvar e ir ao menu" if _jornada != null else "Menu inicial", _menu],
		["Salvar e sair" if _jornada != null else "Sair do jogo", Controles.sair]]
	for item: Array in itens:
		_caixa.add_child(BotaoMenu.criar(item[0], item[1]))


## Na carreira a pausa ganha mapa e resgate.
func ligar(jornada: Jornada) -> void:
	_jornada = jornada
	_montar()


static func texto_veiculo() -> String:
	return "Veículo: %s" % Config.ficha("nome")


## Só fora da carreira: na carreira quem troca é a oficina.
func _veiculo() -> void:
	get_parent().call("trocar_veiculo")
	(get_viewport().gui_get_focus_owner() as Button).text = texto_veiculo()


func _sapata() -> void:
	fechar()
	_jornada.caminhao().alternar_sapata()


func _abrir_tela(qual: String) -> void:
	fechar()
	_jornada.call(qual)


func abrir() -> void:
	# O veículo pode ter mudado pela tecla T.
	_montar()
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
	get_tree().call_group(Carreira.GRUPO_SALVAR, "salvar_ja")
	Carreira.desativar()
	get_tree().change_scene_to_file("res://cenas/menu.tscn")
