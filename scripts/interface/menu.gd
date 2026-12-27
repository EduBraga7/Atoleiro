extends Node3D
## Menu inicial: o caminhão parado na cooperativa e a câmera rodando devagar em volta.

const FRASE := "A entrega é fácil. O difícil é a estrada."

var _tempo := 0.0

@onready var _camera: Camera3D = $Camera
@onready var _pista: Node3D = $Pista
@onready var _caixa: VBoxContainer = $Interface/Caixa
@onready var _frase: Label = $Interface/Frase


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Carreira.desativar()
	_montar()
	_camera.make_current()


func _montar() -> void:
	var itens: Array = []
	if Carreira.existe():
		itens.append(["Continuar", _continuar])
	itens += [["Nova carreira", _nova], [MenuPausa.texto_veiculo(), _veiculo], ["Passeio livre", _livre.bind("res://cenas/serra.tscn")],
		["Pista de teste", _livre.bind("res://cenas/pista.tscn")], ["Rever o prólogo", _rever], [Qualidade.texto(), _qualidade], ["Tela cheia", _tela],
		["Sair", Controles.sair]]
	_listar(itens)


func _listar(itens: Array) -> void:
	for b in _caixa.get_children():
		_caixa.remove_child(b)
		b.queue_free()
	for item: Array in itens:
		_caixa.add_child(BotaoMenu.criar(item[0], item[1]))
	(_caixa.get_child(0) as Button).grab_focus()


func _continuar() -> void:
	if Carreira.carregar():
		_abrir("res://cenas/serra.tscn")
	else:
		_frase.text = "O jogo salvo está estragado. Comece uma nova carreira."


## Já existe carreira salva: pergunta antes de apagar.
func _nova() -> void:
	if Carreira.existe():
		_frase.text = "Começar de novo apaga a carreira salva."
		_listar([["Voltar", _desistir_nova], ["Apagar e começar", _comecar]])
	else:
		_comecar()


func _desistir_nova() -> void:
	_frase.text = FRASE
	_montar()


func _comecar() -> void:
	Carreira.apagar()
	Carreira.nova()
	Prologo.pedido = Prologo.NOVA_CARREIRA
	_abrir("res://cenas/serra.tscn")


func _rever() -> void:
	Prologo.pedido = Prologo.REVER
	Prologo.veiculo_antes = Config.veiculo
	Config.vestir(Config.PADRAO)
	_livre("res://cenas/serra.tscn")


func _livre(cena: String) -> void:
	Carreira.desativar()
	_abrir(cena)


## Vale para o passeio livre e a pista de teste; a carreira usa a frota dela.
func _veiculo() -> void:
	_pista.call("trocar_veiculo")
	(get_viewport().gui_get_focus_owner() as Button).text = MenuPausa.texto_veiculo()


func _process(dt: float) -> void:
	_tempo += dt
	var alvo := (_pista.get_node("Caminhao") as Node3D).global_position + Vector3(0, 1.35, 0)
	var a := -0.62 + sin(_tempo * 0.09) * 0.42
	var longe := 7.6 * lerpf(1.0, float(Config.ficha("camera")) / 9.5, 0.75)
	var pos := alvo + Vector3(sin(a) * longe, 0.15 + sin(_tempo * 0.13) * 0.25, -cos(a) * longe)
	pos.y = maxf(pos.y, (_pista.get_node("Terreno") as Terreno).altura(pos.x, pos.z) + 0.6)
	_camera.look_at_from_position(pos, alvo, Vector3.UP)
	# Joga o caminhão para a direita: a esquerda é do texto.
	_camera.h_offset = -1.7


func _abrir(cena: String) -> void:
	_caixa.hide()
	_frase.text = "Abrindo a estrada..."
	# Dois quadros para o aviso aparecer antes de o carregamento prender a tela.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(cena)


func _qualidade() -> void:
	Qualidade.proxima(get_tree())
	(get_viewport().gui_get_focus_owner() as Button).text = Qualidade.texto()


func _tela() -> void:
	var cheia := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if cheia else DisplayServer.WINDOW_MODE_FULLSCREEN)
