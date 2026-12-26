extends Node3D
## Pista de teste: monta o cenário, liga caminhão, câmera e interface.

const HORAS := [
	{"nome": "Manhã com neblina", "sol": Vector3(-24, 62, 0), "cor": Color(1.0, 0.89, 0.75), "luz": 2.3, "ceu": 1.15, "nevoa": 0.0036, "volume": 0.0075},
	{"nome": "Meio-dia", "sol": Vector3(-58, 30, 0), "cor": Color(1.0, 0.96, 0.90), "luz": 2.3, "ceu": 1.05, "nevoa": 0.0014, "volume": 0.0},
	{"nome": "Fim de tarde", "sol": Vector3(-9, -118, 0), "cor": Color(1.0, 0.64, 0.36), "luz": 2.4, "ceu": 1.05, "nevoa": 0.0030, "volume": 0.006},
	{"nome": "Noite", "sol": Vector3(-38, 140, 0), "cor": Color(0.55, 0.68, 1.0), "luz": 0.42, "ceu": 0.10, "nevoa": 0.0030, "volume": 0.006},
]

@export var hora := 0
## No menu a pista é só cenário: sem HUD, sem comando e sem capturar o mouse.
@export var modo_menu := false

var _pontos: Array = []
var _perto := -1
var _ultimo := 0

@onready var terreno: Terreno = $Terreno
@onready var caminhao: Caminhao = $Caminhao
@onready var camera: CameraJogo = $Camera
@onready var hud: Hud = $Hud
@onready var debug: PainelDebug = $Debug
@onready var pausa: MenuPausa = $Pausa


func _ready() -> void:
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(terreno.pasta + "/pista.json"))
	_pontos = dados["pontos"]
	($Pedras as Pedras).criar(dados["pedras"])
	if DisplayServer.get_name() != "headless":
		($Horizonte as Horizonte).criar(terreno)
		($Capim as Capim).criar(terreno, ($Capim as Capim).material_override as ShaderMaterial)
		($Capim as Capim).foco = caminhao
		(terreno.get_node("Malha") as MalhaTerreno).foco = caminhao
		($Agua as Node3D).position.y = terreno.nivel_agua
		($Arvores as Arvores).criar(dados["arvores"])
	($Ancoragens as Ancoragens).criar(dados["ancoras"])
	caminhao.guincho.adicionar_pontos(Arvores.pontos_guincho(dados["arvores"]), Arvores.RAIO_TRONCO, true)
	caminhao.guincho.adicionar_pontos(($Ancoragens as Ancoragens).pontos, Ancoragens.RAIO, false)
	hud.ligar(caminhao)
	debug.caminhao = caminhao
	camera.alvo = caminhao
	_ir_para(0)
	_aplicar_hora()
	var ambiente := ($SomAmbiente as AudioStreamPlayer).stream as AudioStreamWAV
	ambiente.loop_mode = AudioStreamWAV.LOOP_FORWARD
	ambiente.loop_end = int(ambiente.get_length() * ambiente.mix_rate)
	($SomAmbiente as AudioStreamPlayer).play()
	if modo_menu:
		caminhao.jogador = false
		hud.hide()
		hud.set_process(false)
		camera.set_process(false)
		set_process_unhandled_input(false)
		camera.set_process_unhandled_input(false)
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	($SomAmbiente as AudioStreamPlayer).stop()
	Objetos.esquecer()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausa"):
		pausa.abrir()
	elif evento.is_action_pressed("debug"):
		debug.mostrar(not debug.visible)
	elif evento.is_action_pressed("recarregar"):
		hud.avisar("Física recarregada" if Config.recarregar() else "Erro em fisica.cfg (veja o console)")
	elif evento.is_action_pressed("desvirar"):
		caminhao.desvirar()
	elif evento.is_action_pressed("alisar"):
		terreno.sulcos.alisar()
		hud.avisar("Chão alisado")
	elif evento.is_action_pressed("hora"):
		hora = (hora + 1) % HORAS.size()
		_aplicar_hora()
		hud.avisar(HORAS[hora]["nome"])
	elif evento is InputEventKey and evento.is_pressed() and not evento.is_echo():
		var n := (evento as InputEventKey).physical_keycode - KEY_1
		if n >= 0 and n < _pontos.size():
			_ir_para(n)


func voltar_ao_ultimo() -> void:
	_ir_para(_ultimo)


func _ir_para(n: int) -> void:
	_ultimo = n
	_perto = n
	var p: Dictionary = _pontos[n]
	var x := float(p["x"])
	var z := float(p["z"])
	var base := Basis(Vector3.UP, deg_to_rad(p["rumo"]))
	caminhao.reposicionar(Transform3D(base, Vector3(x, terreno.altura(x, z) + 0.12, z)))
	camera.encaixar()
	hud.anunciar(p["nome"], p["dica"])


func _process(_dt: float) -> void:
	var pos := caminhao.global_position
	for i in _pontos.size():
		var p: Dictionary = _pontos[i]
		if i != _perto and Vector2(pos.x - p["x"], pos.z - p["z"]).length() < 6.0:
			_perto = i
			_ultimo = i
			hud.anunciar(p["nome"], p["dica"])
	var agua := ($Agua as MeshInstance3D).material_override as ShaderMaterial
	agua.set_shader_parameter("caminhao", pos)
	agua.set_shader_parameter("agito",
		clampf(caminhao.profundidade_agua * 2.0, 0.0, 1.0) * clampf(absf(caminhao.velocidade) / 3.0, 0.1, 1.0))


func _aplicar_hora() -> void:
	var h: Dictionary = HORAS[hora]
	var sol := $Sol as DirectionalLight3D
	sol.rotation_degrees = h["sol"]
	sol.light_color = h["cor"]
	sol.light_energy = h["luz"]
	var amb := ($Ambiente as WorldEnvironment).environment
	amb.background_energy_multiplier = h["ceu"]
	amb.fog_density = h["nevoa"]
	amb.fog_light_energy = h["ceu"]
	amb.volumetric_fog_enabled = h["volume"] > 0.0
	amb.volumetric_fog_density = h["volume"]
	caminhao.farol = hora == 3
