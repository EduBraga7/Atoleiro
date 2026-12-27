extends Node
## Filma os planos do trailer em quadros soltos; ferramentas/montar_trailer.py junta com a trilha.
##   godot --path . --fixed-fps 24 --resolution 1920x1080 res://testes/trailer.tscn -- pasta [plano ...]
## TRAILER_LEVE=1: sem placa de vídeo (sombra menor, sem neblina nem reflexo de tela).
## TRAILER_PROVA=1: só um quadro do meio de cada plano, para conferir o enquadramento.

## Câmera: VIA = plantada na beira da estrada, `em` metros adiante de onde o veículo está ao começar o plano; JUNTO = presa ao
## veículo; CABINE = a do jogo. Eixos: x direita, y altura, z trás.
enum { VIA, JUNTO, CABINE }
## Segundos rodando antes de filmar, para o embalo, a mola e o barro já estarem no lugar.
const EMBALO := 2.0
## Quadros desenhados e jogados fora: a mata e o capim em volta do lugar novo aparecem aos poucos.
const AQUECE := 4
const PLANOS := {
	"neblina": {"dur": 3.0, "carga": "sacas", "via": "longa", "de": 34, "ate": 60, "kmh": 30, "hora": 0, "cam": VIA, "em": 27.0,
		"olho": [Vector3(2.7, 0.8, 0), Vector3(3.1, 1.3, 0)], "alvo": [Vector3(0, 1.5, 0), Vector3(0, 1.5, 0)], "fov": [38, 42], "sujeira": 0.25},
	"cabine": {"dur": 1.5, "via": "curta", "de": 13, "ate": 0, "kmh": 24, "hora": 0, "tempo": 1, "cam": CABINE, "sujeira": 0.4},
	"roda": {"dur": 3.0, "carga": "sacas", "via": "curta", "de": 38, "ate": 28, "kmh": 34, "hora": 0, "tempo": 1, "cam": JUNTO, "patina": true,
		"olho": [Vector3(-2.7, 0.55, 3.9), Vector3(-2.5, 0.5, 3.4)], "alvo": [Vector3(-1.0, 0.45, 1.6), Vector3(-1.0, 0.5, 1.2)], "fov": [46, 42], "sujeira": 0.7},
	"vau": {"dur": 3.0, "carga": "telhas", "via": "curta", "de": 26, "ate": 12, "kmh": 20, "hora": 0, "tempo": 1, "cam": VIA, "em": 21.0,
		"olho": [Vector3(3.6, 0.8, 0), Vector3(3.2, 0.7, 0)], "alvo": [Vector3(0, 1.1, 0), Vector3(0, 1.2, 0)], "fov": [40, 46], "sujeira": 0.5},
	"brejao": {"dur": 1.5, "veiculo": "carcara", "via": "brejao", "de": 57, "ate": 80, "kmh": 22, "hora": 0, "tempo": 2, "cam": JUNTO,
		"olho": [Vector3(3.9, 1.0, -6.6), Vector3(3.6, 1.1, -6.2)], "alvo": [Vector3(0, 1.3, -1), Vector3(0, 1.3, -1)], "fov": [50, 48], "sujeira": 0.9},
	"trilha": {"dur": 1.5, "veiculo": "carrapato", "via": "antena", "de": 8, "ate": 45, "kmh": 30, "hora": 2, "cam": JUNTO,
		"olho": [Vector3(-2.2, 1.0, -4.2), Vector3(-2.6, 1.1, -3.6)], "alvo": [Vector3(0, 0.9, 0), Vector3(0, 0.9, 0)], "fov": [50, 52], "sujeira": 0.4},
	"toras": {"dur": 1.5, "veiculo": "boiadeiro", "carga": "toras", "via": "serra", "de": 30, "ate": 70, "kmh": 30, "hora": 1, "cam": VIA, "em": 17.0,
		"olho": [Vector3(-3.4, 1.0, 0), Vector3(-3.4, 1.4, 0)], "alvo": [Vector3(0, 1.8, 0), Vector3(0, 1.8, 0)], "fov": [48, 44], "sujeira": 0.3},
	"pedreira": {"dur": 1.5, "veiculo": "cascudo", "carga": "cascalho", "via": "serra", "de": 96, "ate": 122, "kmh": 28, "hora": 1, "cam": JUNTO,
		"olho": [Vector3(-3.8, 0.8, -6.4), Vector3(-3.6, 1.2, -6.8)], "alvo": [Vector3(0, 1.6, -0.5), Vector3(0, 1.6, -0.5)], "fov": [52, 50], "sujeira": 0.35},
	"trator": {"dur": 1.5, "veiculo": "jatoba", "via": "fazenda_rio", "de": 4, "ate": 40, "kmh": 24, "hora": 2, "cam": JUNTO,
		"olho": [Vector3(3.0, 0.9, -5.0), Vector3(2.6, 1.1, -5.3)], "alvo": [Vector3(0, 1.2, -0.3), Vector3(0, 1.2, -0.3)], "fov": [48, 46], "sujeira": 0.5},
	"noite": {"dur": 1.5, "veiculo": "mutuca", "via": "rua_direita", "de": 3, "ate": 28, "kmh": 34, "hora": 3, "tempo": 1, "cam": VIA, "em": 21.0,
		"olho": [Vector3(2.7, 0.7, 0), Vector3(2.7, 0.9, 0)], "alvo": [Vector3(0, 0.9, 0), Vector3(0, 0.9, 0)], "fov": [46, 42], "sujeira": 0.2},
	"guincho": {"dur": 3.0, "carga": "toras", "via": "curta", "de": 31, "ate": 20, "kmh": 8, "hora": 2, "cam": JUNTO, "patina": true, "guincho": 30.0,
		"olho": [Vector3(3.8, 0.8, -8.0), Vector3(3.2, 0.9, -7.0)], "alvo": [Vector3(0, 1.3, -1.5), Vector3(0, 1.3, -1.5)], "fov": [50, 46], "sujeira": 0.95},
	"chegada": {"dur": 3.0, "carga": "sacas", "via": "longa", "de": 9, "ate": 0, "kmh": 30, "hora": 0, "cam": VIA, "em": 30.0,
		"olho": [Vector3(-3.6, 0.9, 0), Vector3(-4.2, 1.8, 0)], "alvo": [Vector3(0, 1.7, 0), Vector3(0, 1.5, 0)], "fov": [32, 48], "sujeira": 0.7},
	"final": {"dur": 3.0, "carga": "caixas", "via": "longa", "de": 70, "ate": 95, "kmh": 26, "hora": 2, "cam": JUNTO, "farol": true,
		"olho": [Vector3(-2.3, 0.9, -7.4), Vector3(-1.2, 0.8, -6.2)], "alvo": [Vector3(0, 1.5, -1), Vector3(0, 1.55, -1)], "fov": [44, 40], "sujeira": 0.85},
}

var _pista: Node3D
var _terreno: Terreno
var _c: Caminhao
var _camera := Camera3D.new()
var _leve := OS.get_environment("TRAILER_LEVE") != ""
var _caminho := PackedVector2Array()
var _proximo := 1
var _kmh := 0.0
var _rodando := false
var _tripe := Transform3D.IDENTITY


func _ready() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	Engine.max_physics_steps_per_frame = 60
	var args := Array(OS.get_cmdline_user_args())
	var pasta: String = args.pop_front()
	_pista = (load("res://cenas/serra.tscn") as PackedScene).instantiate()
	add_child(_pista)
	_terreno = _pista.get_node("Terreno")
	_c = _pista.get_node("Caminhao")
	_c.jogador = false
	_c.encenado = true
	(_pista.get_node("Hud") as CanvasLayer).hide()
	_pista.call("_vigiar", false)
	_pista.set_process(false)
	_camera.near = 0.1
	_camera.far = 3000.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	if _leve:
		_aliviar()
	for nome: String in (args if not args.is_empty() else PLANOS.keys()):
		await _filmar(pasta, nome)
	_pista.queue_free()
	await get_tree().process_frame
	get_tree().quit()


## Sem placa de vídeo a sombra leva dois terços do quadro, quase tudo em folha.
func _aliviar() -> void:
	get_viewport().mesh_lod_threshold = 3.0
	var amb := (_pista.get_node("Ambiente") as WorldEnvironment).environment
	amb.sky.radiance_size = Sky.RADIANCE_SIZE_32
	amb.volumetric_fog_enabled = false
	amb.ssr_enabled = false
	amb.ssao_enabled = false
	RenderingServer.directional_shadow_atlas_set_size(1024, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	var sol := _pista.get_node("Sol") as DirectionalLight3D
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = 60.0
	for no in _terreno.get_node("Malha").find_children("*", "MeshInstance3D", true, false):
		(no as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _filmar(pasta: String, nome: String) -> void:
	var p: Dictionary = PLANOS[nome]
	_rodando = false
	Config.vestir(p.get("veiculo", "tropeiro"))
	_tracar(p)
	_c.reposicionar(_largada())
	_c.carroceria.carregar(p.get("carga", ""))
	_c.transmissao.encher_tanque()
	_c.sujeira = p["sujeira"]
	(_pista.get_node("Clima") as Clima).fixar(p.get("tempo", 0))
	_pista.call("mudar_hora", p["hora"])
	if _leve:
		(_pista.get_node("Ambiente") as WorldEnvironment).environment.volumetric_fog_enabled = false
	_c.farol = p.get("farol", p["hora"] == Clima.NOITE)
	var jogo := _pista.get_node("Camera") as CameraJogo
	jogo.cabine = p["cam"] == CABINE
	jogo.set_process(jogo.cabine)
	(jogo if jogo.cabine else _camera).make_current()
	_pista.call("_focar", _c)
	get_viewport().disable_3d = true
	for k in 30:
		await get_tree().physics_frame
	_embalar()
	_rodando = true
	var dt := get_process_delta_time()
	var antes := EMBALO
	while antes > dt * AQUECE:
		await get_tree().process_frame
		antes -= dt
	if p.has("em"):
		_tripe = _beira(p["em"])
	if p.has("guincho"):
		_rodando = false
		_enganchar(p["guincho"])
		_c.guincho.comando = 1.0
	get_viewport().disable_3d = false
	for k in AQUECE:
		_enquadrar(p, 0.0)
		await RenderingServer.frame_post_draw
	var total := int(roundf((p["dur"] as float) / dt))
	var prova := OS.get_environment("TRAILER_PROVA") != ""
	var inicio := Time.get_ticks_msec()
	if prova:
		get_viewport().disable_3d = true
	for k in total:
		var f := float(k) / total
		if prova and k == total / 2 - 2:
			get_viewport().disable_3d = false
		_enquadrar(p, f)
		await RenderingServer.frame_post_draw
		if prova and k == total / 2:
			break
		if not prova:
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [pasta, nome, k], 0.95)
	if prova:
		get_viewport().get_texture().get_image().save_jpg("%s/prova_%s.jpg" % [pasta, nome], 0.9)
	_c.guincho.comando = 0.0
	printerr("plano %s: %d quadros em %d s, %.0f km/h" % [nome, total, (Time.get_ticks_msec() - inicio) / 1000, _c.velocidade_kmh()])


# ------------------------------------------------------------------ o caminho

func _tracar(p: Dictionary) -> void:
	_caminho.clear()
	_proximo = 1
	_kmh = p["kmh"]
	var via: Array = _terreno.dados["rotas"][p["via"]]
	var de: int = p["de"]
	var ate: int = p["ate"]
	for i in range(de, ate + signi(ate - de), signi(ate - de)):
		_caminho.append(Vector2(via[i][0], via[i][1]))
	_c.transmissao.quatro_por_quatro = not p.has("patina")
	_c.transmissao.reduzida = _kmh < 25.0
	_c.transmissao.bloqueio = _kmh < 25.0


func _largada() -> Transform3D:
	var a := _caminho[0]
	var d := _caminho[1] - a
	return Transform3D(Basis.looking_at(Vector3(d.x, 0.0, d.y), _terreno.normal(a.x, a.y)), Vector3(a.x, _terreno.altura(a.x, a.y) + 0.12, a.y))


## Lugar e rumo da estrada `adiante` metros à frente do veículo.
func _beira(adiante: float) -> Transform3D:
	var aqui := Vector2(_c.global_position.x, _c.global_position.z)
	for i in range(_proximo, _caminho.size()):
		var passo := aqui.distance_to(_caminho[i])
		if passo >= adiante or i == _caminho.size() - 1:
			var d := aqui.direction_to(_caminho[i])
			var p := aqui + d * adiante
			return Transform3D(Basis.looking_at(Vector3(d.x, 0.0, d.y)), Vector3(p.x, 0.0, p.y))
		adiante -= passo
		aqui = _caminho[i]
	return _largada()


## Já sai na velocidade do plano, com as rodas girando junto.
func _embalar() -> void:
	var v := _kmh / 3.6 * 0.9
	_c.linear_velocity = -_c.global_basis.z * v
	for r in _c.rodas:
		r.giro = v / r.raio
	_c.relevar()
	_c.carroceria.zerar_tranco()


## Prende o cabo na amarra mais reta à frente que ele alcança sem nada no meio, até `limite` metros.
func _enganchar(limite: float) -> void:
	var candidatas := []
	for i in _c.guincho.amarras.pontos.size():
		var daqui := _c.to_local(_c.guincho.amarras.pontos[i])
		if daqui.length() < limite and daqui.length() > 7.0 and daqui.z < 0.0:
			candidatas.append([absf(atan2(daqui.x, -daqui.z)), i])
	candidatas.sort()
	for c: Array in candidatas:
		if _c.guincho.prender(c[1]):
			return
	push_error("trailer: nenhuma amarra livre à frente")


func _physics_process(_dt: float) -> void:
	if _c == null:
		return
	_c.cmd_freio_mao = not _rodando and not _c.guincho.preso
	if not _rodando or _proximo >= _caminho.size():
		_c.cmd_acelerar = 0.0
		_c.cmd_volante = 0.0
		return
	var inversa := _c.global_transform.affine_inverse()
	var alvo := Vector3.ZERO
	while _proximo < _caminho.size():
		alvo = inversa * Vector3(_caminho[_proximo].x, _c.global_position.y, _caminho[_proximo].y)
		if Vector2(alvo.x, alvo.z).length() > 6.0 and alvo.z < 0.0:
			break
		_proximo += 1
	var rumo := atan2(alvo.x, -alvo.z)
	var falta := _kmh * clampf(1.35 - absf(rumo) * 1.5, 0.45, 1.0) - _c.velocidade_kmh()
	_c.cmd_volante = clampf(rumo * 1.8, -1.0, 1.0)
	_c.cmd_acelerar = clampf(falta * 0.2, 0.0, 0.95)
	_c.cmd_frear = clampf(-falta * 0.08 - 0.1, 0.0, 1.0) if _c.velocidade > 1.0 else 0.0


# ------------------------------------------------------------------ a câmera

func _enquadrar(p: Dictionary, f: float) -> void:
	if p["cam"] == CABINE:
		return
	var olho := (p["olho"][0] as Vector3).lerp(p["olho"][1], f)
	var alvo := (p["alvo"][0] as Vector3).lerp(p["alvo"][1], f)
	var t := _c.get_global_transform_interpolated()
	var eixo := Transform3D(Basis(Vector3.UP, t.basis.get_euler().y), t.origin)
	match p["cam"]:
		VIA:
			olho = _tripe * olho
			olho.y = _terreno.altura(olho.x, olho.z) + lerpf(p["olho"][0].y, p["olho"][1].y, f)
		JUNTO:
			olho = eixo * olho
	olho.y = maxf(olho.y, maxf(_terreno.altura(olho.x, olho.z), _terreno.nivel_agua) + 0.3)
	_camera.fov = lerpf(p["fov"][0], p["fov"][1], f)
	_camera.look_at_from_position(olho, eixo * alvo, Vector3.UP)
