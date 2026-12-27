class_name TelaPapel
extends CanvasLayer
## Base das telas de papel: pausa o jogo, solta o mouse e fecha com Esc ou B.

signal fechou

const SONS := "res://assets/sons/"

var jornada: Jornada
var raiz: Control
## Falso quando a tela exige uma escolha (recibo).
var pode_fechar := true

var _som := AudioStreamPlayer.new()


func _init(da_jornada: Jornada) -> void:
	jornada = da_jornada
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fundo := ColorRect.new()
	fundo.color = Color(0.05, 0.03, 0.02, 0.62)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	raiz = Control.new()
	raiz.set_anchors_preset(Control.PRESET_CENTER)
	raiz.offset_left = -960
	raiz.offset_right = 960
	raiz.offset_top = -540
	raiz.offset_bottom = 540
	add_child(raiz)
	add_child(_som)


func abrir() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	jornada.mostrar_hud(false)
	tocar("papel", -6.0)
	montar()


## Cada tela desenha a sua.
func montar() -> void:
	pass


func fechar() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	jornada.mostrar_hud(true)
	fechou.emit()
	queue_free()


## Fecha a tela, cobre com a cortina e só então faz a mudança.
func fechar_e(texto: String, acao: Callable) -> void:
	var j := jornada
	fechar()
	j.com_cortina(texto, acao)


func tocar(nome: String, volume := -3.0) -> void:
	_som.stream = load(SONS + nome + ".wav")
	_som.volume_db = volume
	_som.play()


func _exit_tree() -> void:
	_som.stop()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if pode_fechar:
			fechar()


func por(no: Control, x: float, y: float, largura: float, altura: float) -> Control:
	no.position = Vector2(x, y)
	no.size = Vector2(largura, altura)
	no.custom_minimum_size = Vector2(largura, altura)
	raiz.add_child(no)
	return no


static func limpar(no: Node) -> void:
	for f in no.get_children():
		no.remove_child(f)
		f.queue_free()


static func dica_fechar() -> String:
	return "B  voltar" if Controles.usando_controle else "Esc  voltar"
