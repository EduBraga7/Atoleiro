class_name Cortina
extends CanvasLayer
## Tela preta curta para trocar carga, hora e lugar sem o jogador ver a emenda.

var _fundo := ColorRect.new()
var _texto: Label


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_fundo.color = Color(0.03, 0.02, 0.015)
	_fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fundo)
	_texto = Papel.texto("", 40, Color("eadfc2"), Papel.F_FORTE)
	_texto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fundo.add_child(_texto)


## Tecla apertada no escuro não pode abrir a pausa por baixo.
func _input(evento: InputEvent) -> void:
	if visible and get_tree().paused and not evento is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


## Com a cortina fechada o jogo fica parado.
func cobrir(texto: String) -> void:
	_texto.text = texto
	visible = true
	get_tree().paused = true
	await _ir(1.0, 0.35)
	await get_tree().create_timer(0.35, true, false, true).timeout


func descobrir() -> void:
	get_tree().paused = false
	await _ir(0.0, 0.5)
	visible = false


func _ir(ate: float, segundos: float) -> void:
	_fundo.modulate.a = 1.0 - ate
	var t := create_tween()
	t.tween_property(_fundo, "modulate:a", ate, segundos)
	await t.finished
