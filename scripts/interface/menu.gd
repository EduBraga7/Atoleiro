extends Node3D
## Menu inicial: o caminhão parado na pista e a câmera rodando devagar em volta.

var _tempo := 0.0

@onready var _camera: Camera3D = $Camera
@onready var _pista: Node3D = $Pista


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var caixa := $Interface/Caixa as VBoxContainer
	for item: Array in [["Pista de teste", _jogar], ["Tela cheia", _tela], ["Sair", func() -> void: get_tree().quit()]]:
		caixa.add_child(BotaoMenu.criar(item[0], item[1]))
	(caixa.get_child(0) as Button).grab_focus()
	_camera.make_current()


func _process(dt: float) -> void:
	_tempo += dt
	var alvo := (_pista.get_node("Caminhao") as Node3D).global_position + Vector3(0, 1.35, 0)
	var a := -0.62 + sin(_tempo * 0.09) * 0.42
	var pos := alvo + Vector3(sin(a) * 7.6, 0.15 + sin(_tempo * 0.13) * 0.25, -cos(a) * 7.6)
	pos.y = maxf(pos.y, (_pista.get_node("Terreno") as Terreno).altura(pos.x, pos.z) + 0.6)
	_camera.look_at_from_position(pos, alvo, Vector3.UP)
	# Joga o caminhão para a direita: a esquerda é do texto.
	_camera.h_offset = -1.7


func _jogar() -> void:
	get_tree().change_scene_to_file("res://cenas/pista.tscn")


func _tela() -> void:
	var cheia := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if cheia else DisplayServer.WINDOW_MODE_FULLSCREEN)
