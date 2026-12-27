extends Node3D
## Um mapa (pista de teste ou a serra): monta o cenário, liga caminhão, câmera e interface.

@export var hora := 0
## No menu a pista é só cenário: sem HUD, sem comando e sem capturar o mouse.
@export var modo_menu := false

var _pontos: Array = []
var _perto := -1
var _ultimo := 0
var _jornada: Jornada
var _aguas: Array[ShaderMaterial] = []
## Onde um cabo pode ser preso no mapa.
var amarras := Amarras.new()

@onready var terreno: Terreno = $Terreno
@onready var caminhao: Caminhao = $Caminhao
@onready var camera: CameraJogo = $Camera
@onready var hud: Hud = $Hud
@onready var clima: Clima = $Clima
@onready var debug: PainelDebug = $Debug
@onready var pausa: MenuPausa = $Pausa


func _ready() -> void:
	var dados := terreno.dados
	_pontos = dados["pontos"]
	($Pedras as Pedras).criar(dados["pedras"])
	if DisplayServer.get_name() != "headless":
		($Horizonte as Horizonte).criar(terreno)
		($Capim as Capim).criar(terreno, ($Capim as Capim).material_override as ShaderMaterial)
		($Rasteiras as Rasteiras).criar(terreno)
		($Agua as Node3D).position.y = terreno.nivel_agua
		_aguas.append(($Agua as MeshInstance3D).material_override as ShaderMaterial)
		_encher_lagos()
	var plantas: Array = dados["arvores"]
	for p: Array in dados.get("cafe", []):
		plantas.append(p + [Arvores.CAFE])
	($Arvores as Arvores).criar(plantas)
	if DisplayServer.get_name() != "headless":
		($Horizonte as Horizonte).plantar($Arvores as Arvores)
	($Ancoragens as Ancoragens).criar(dados["ancoras"])
	Arvores.ligar_guincho(amarras, plantas)
	amarras.somar(($Ancoragens as Ancoragens).pontos, Ancoragens.RAIO, false)
	caminhao.guincho.amarras = amarras
	($Construcoes as Construcoes).criar(dados)
	if dados.has("construcoes"):
		var patio := Patio.new()
		add_child(patio)
		patio.ligar(terreno)
	clima.ligar(terreno, caminhao, camera, ($Construcoes as Construcoes).luzes)
	assumir(caminhao)
	if not Carreira.ativa:
		_ir_para(0)
	_aplicar_hora()
	caminhao.farol = hora == Clima.NOITE
	add_to_group(Qualidade.GRUPO)
	ajustar_qualidade()
	if modo_menu:
		caminhao.jogador = false
		hud.hide()
		hud.set_process(false)
		camera.set_process(false)
		set_process_unhandled_input(false)
		camera.set_process_unhandled_input(false)
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Prologo.pedido != Prologo.NAO:
		_contar_prologo()
	else:
		_comecar()


## Entrega o mapa ao jogador.
func _comecar() -> void:
	if Carreira.ativa:
		_jornada = Jornada.new()
		add_child(_jornada)
		_jornada.ligar(terreno, caminhao, clima, $Construcoes, amarras, hud, mudar_hora, assumir)
		pausa.ligar(_jornada)
	else:
		# No passeio livre as obras já estão prontas: o mapa todo aberto.
		var obras: Dictionary = terreno.dados.get("obras", {})
		($Construcoes as Construcoes).mostrar_obras(obras.values())


## A história antes da carreira. O chão marcado, o barro e o farol são da cena: o jogo começa limpo.
func _contar_prologo() -> void:
	var rever := Prologo.pedido == Prologo.REVER
	Prologo.pedido = Prologo.NAO
	hud.hide()
	_vigiar(false)
	var prologo := Prologo.new()
	add_child(prologo)
	prologo.ligar(terreno, caminhao, clima, camera, mudar_hora, _focar)
	prologo.rodar()
	await prologo.acabou
	if rever:
		await prologo.encerrar()
		Config.vestir(Prologo.veiculo_antes)
		get_tree().change_scene_to_file("res://cenas/menu.tscn")
		return
	terreno.sulcos.alisar()
	var tr := caminhao.transmissao
	tr.quatro_por_quatro = false
	tr.bloqueio = false
	tr.reduzida = false
	tr.encher_tanque()
	caminhao.molhado = 0.0
	clima.fixar(0)
	mudar_hora(0)
	camera.cabine = false
	caminhao.assumir()
	_vigiar(true)
	_focar(caminhao)
	_comecar()
	camera.make_current()
	camera.encaixar()
	hud.show()
	prologo.descobrir()


## Teclas, nome dos lugares e câmera do jogo: param enquanto a cena manda.
func _vigiar(sim: bool) -> void:
	set_process_unhandled_input(sim)
	camera.set_process_unhandled_input(sim)
	camera.set_process(sim)
	hud.set_process(sim)


## Câmera, HUD, clima e detalhe do chão passam a seguir este veículo.
func assumir(c: Caminhao) -> void:
	caminhao = c
	hud.ligar(c)
	debug.caminhao = c
	camera.alvo = c
	camera.encaixar()
	clima.seguir(c)
	_focar(c)


## Nó em volta do qual o chão e as plantas ganham detalhe.
func _focar(no: Node3D) -> void:
	if DisplayServer.get_name() != "headless":
		($Capim as Capim).foco = no
		(terreno.get_node("Malha") as MalhaTerreno).foco = no
		($Rasteiras as Rasteiras).foco = no


## Represa: outra altura de água, parada e mais limpa que a do rio.
func _encher_lagos() -> void:
	for l in terreno.lagos:
		var r: Rect2 = l[0]
		var no := ($Agua as MeshInstance3D).duplicate() as MeshInstance3D
		var plano := PlaneMesh.new()
		plano.size = r.size
		no.mesh = plano
		no.position = Vector3(r.get_center().x, l[1], r.get_center().y)
		var agua := no.material_override.duplicate() as ShaderMaterial
		agua.set_shader_parameter("corrente", Vector2(0.09, 0.05))
		agua.set_shader_parameter("cor_rasa", Color(0.25, 0.25, 0.15))
		agua.set_shader_parameter("cor_funda", Color(0.05, 0.085, 0.075))
		no.material_override = agua
		add_child(no)
		_aguas.append(agua)


func ajustar_qualidade() -> void:
	var q := Qualidade.atual()
	var tela := get_viewport()
	tela.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q["escala"] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	tela.scaling_3d_scale = q["escala"]
	RenderingServer.directional_shadow_atlas_set_size(q["sombra"], false)
	($Sol as DirectionalLight3D).directional_shadow_max_distance = q["sombra_ate"]
	var amb := ($Ambiente as WorldEnvironment).environment
	amb.ssr_enabled = q["ssr"]
	amb.ssao_enabled = q["ssao"]
	($Capim as Capim).densidade(q["capim"])
	_aplicar_hora()


func _exit_tree() -> void:
	Objetos.esquecer()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausa"):
		pausa.abrir()
	elif evento.is_action_pressed("debug"):
		debug.mostrar(not debug.visible)
	elif evento.is_action_pressed("recarregar"):
		hud.avisar("Física recarregada" if Config.recarregar() else "Erro em fisica.cfg (veja o console)")
	elif evento.is_action_pressed("desvirar"):
		if _jornada != null:
			caminhao.pediu_resgate.emit()
		else:
			caminhao.desvirar()
	elif _jornada != null:
		# Teletransporte, hora e tempo na mão são da pista de teste e do passeio livre.
		return
	elif evento.is_action_pressed("alisar"):
		terreno.sulcos.alisar()
		hud.avisar("Chão alisado")
	elif evento.is_action_pressed("hora"):
		mudar_hora((hora + 1) % Clima.HORAS.size())
		hud.avisar(Clima.HORAS[hora]["nome"])
	elif evento.is_action_pressed("tempo"):
		hud.avisar(clima.proximo_tempo())
	elif evento.is_action_pressed("veiculo"):
		trocar_veiculo()
	elif evento is InputEventKey and evento.is_pressed() and not evento.is_echo():
		var n := (evento as InputEventKey).physical_keycode - KEY_1
		if n >= 0 and n < _pontos.size():
			_ir_para(n)


func mudar_hora(nova: int) -> void:
	hora = nova
	_aplicar_hora()
	caminhao.farol = hora == Clima.NOITE


## Pista de teste e passeio livre: o próximo veículo, no mesmo ponto, de tanque cheio.
func trocar_veiculo() -> void:
	var ids := Config.veiculos()
	Config.vestir(ids[(ids.find(Config.veiculo) + 1) % ids.size()])
	caminhao.transmissao.encher_tanque()
	caminhao.sujeira = 0.0
	_ir_para(_ultimo)
	hud.anunciar(Config.ficha("nome"), Config.ficha("classe"))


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
		if i != _perto and absf(pos.x - p["x"]) < 6.0 and Vector2(pos.x - p["x"], pos.z - p["z"]).length() < 6.0:
			_perto = i
			_ultimo = i
			hud.anunciar(p["nome"], p["dica"])
	var agito := clampf(caminhao.profundidade_agua * 2.0, 0.0, 1.0) * clampf(absf(caminhao.velocidade) / 3.0, 0.1, 1.0)
	for agua in _aguas:
		agua.set_shader_parameter("caminhao", pos)
		agua.set_shader_parameter("agito", agito)


func _aplicar_hora() -> void:
	clima.hora = hora
