class_name Clima
extends Node3D
## Hora do dia, chuva e o que muda com elas: luz, céu, neblina, chão molhado, riscos de chuva,
## relâmpago, vento e os sons de fora.

const NOITE := 3
const HORAS := [
	{"nome": "Manhã com neblina", "sol": Vector3(-24, 62, 0), "cor": Color(1.0, 0.89, 0.75), "luz": 2.3, "ceu": 1.15, "nevoa": 0.0028, "volume": 0.0042, "noite": 0.0},
	{"nome": "Meio-dia", "sol": Vector3(-58, 30, 0), "cor": Color(1.0, 0.96, 0.90), "luz": 2.3, "ceu": 1.05, "nevoa": 0.0014, "volume": 0.0, "noite": 0.0},
	{"nome": "Fim de tarde", "sol": Vector3(-9, -118, 0), "cor": Color(1.0, 0.64, 0.36), "luz": 2.4, "ceu": 1.35, "nevoa": 0.0030, "volume": 0.006, "noite": 0.5},
	{"nome": "Noite", "sol": Vector3(-38, 140, 0), "cor": Color(0.55, 0.68, 1.0), "luz": 0.55, "ceu": 0.19, "nevoa": 0.0030, "volume": 0.006, "noite": 1.0},
]
const TEMPOS := [["Tempo firme", 0.0], ["Garoa", 0.4], ["Temporal", 1.0]]
const SEGUNDOS_VIRAR := 9.0
const NEVOA_SECA := Color(0.66, 0.70, 0.71)
const NEVOA_CHUVA := Color(0.47, 0.51, 0.54)
const SONS := "res://assets/sons/"
const RISCOS := 5200
const RESPINGOS := 1700
const CAIXA := Vector3(26, 14, 26)
const JANELA_RESPINGO := 18.0
## Cabine no referencial do caminhão: centro e meia medida.
const CABINE := Vector3(0, 1.95, -0.35)
const CABINE_MEIA := Vector3(1.1, 0.9, 0.95)

@export var sol: DirectionalLight3D
@export var ambiente: WorldEnvironment

var hora := 0:
	set(v):
		hora = v
		_pintar()
## Índice em TEMPOS.
var tempo := 0
var intensidade := 0.0

var _terreno: Terreno
var _caminhao: Caminhao
var _camera: CameraJogo
var _luzes: Array[Light3D] = []
var _com_visual := false
var _riscos: MultiMeshInstance3D
var _respingos: MultiMeshInstance3D
var _mat_risco: ShaderMaterial
var _ceu: ShaderMaterial
var _sons := {}
var _rio: PackedVector2Array
var _som_rio: AudioStreamPlayer3D
var _relampago := 12.0
var _clarao := 0.0
var _cfg := {}


func seguir(caminhao: Caminhao) -> void:
	_caminhao = caminhao


func ligar(terreno: Terreno, caminhao: Caminhao, camera: CameraJogo, luzes: Array[Light3D]) -> void:
	_terreno = terreno
	_caminhao = caminhao
	_camera = camera
	_luzes = luzes
	_com_visual = DisplayServer.get_name() != "headless"
	Config.recarregada.connect(_ler_config)
	_ler_config()
	if not _com_visual:
		return
	_ceu = ambiente.environment.sky.sky_material as ShaderMaterial
	_criar_chuva()
	for nome: String in ["ambiente", "noite", "chuva", "chuva_cabine"]:
		_sons[nome] = _laco(nome, AudioStreamPlayer.new())
	for i in 3:
		var t := AudioStreamPlayer.new()
		t.stream = load("%strovao_%d.wav" % [SONS, i])
		t.bus = AudioCaminhao.MUNDO
		add_child(t)
		_sons["trovao_%d" % i] = t
	for p: Array in terreno.dados.get("rio", []):
		_rio.append(Vector2(p[0], p[1]))
	if not _rio.is_empty():
		_som_rio = _laco("agua", AudioStreamPlayer3D.new()) as AudioStreamPlayer3D
		_som_rio.unit_size = 9.0
		_som_rio.max_distance = 75.0
		_som_rio.pitch_scale = 0.8
		_som_rio.volume_db = -8.0
	_pintar()


func proximo_tempo() -> String:
	tempo = (tempo + 1) % TEMPOS.size()
	return TEMPOS[tempo][0]


## Vai direto ao estado, sem esperar o tempo virar (fotos e testes).
func fixar(indice: int) -> void:
	tempo = indice
	intensidade = TEMPOS[indice][1]
	_terreno.molhado = clampf(intensidade * 1.6, 0.0, 1.0)
	_pintar()


func _exit_tree() -> void:
	for som: Node in _sons.values():
		som.call("stop")
	if _som_rio != null:
		_som_rio.stop()


func _ler_config() -> void:
	for chave in Config.chaves("chuva"):
		_cfg[chave] = Config.numero("chuva", chave)


func _physics_process(dt: float) -> void:
	if _terreno == null:
		return
	intensidade = move_toward(intensidade, TEMPOS[tempo][1], dt / SEGUNDOS_VIRAR)
	if intensidade > 0.02:
		_terreno.molhado = move_toward(_terreno.molhado, minf(1.0, intensidade * 1.6), dt * intensidade / (_cfg["encharca_s"] as float))
		_caminhao.molhado = minf(1.0, _caminhao.molhado + dt * intensidade * 0.15)
		_caminhao.sujeira = maxf(0.0, _caminhao.sujeira - dt * intensidade * (_cfg["lava_sujeira"] as float))
	else:
		_terreno.molhado = move_toward(_terreno.molhado, 0.0, dt / (_cfg["seca_s"] as float))


func _process(dt: float) -> void:
	if not _com_visual or _terreno == null:
		return
	if intensidade > 0.0 or _clarao > 0.0:
		_trovejar(dt)
	if not is_equal_approx(intensidade, TEMPOS[tempo][1]) or _clarao > 0.0:
		_pintar()
	RenderingServer.global_shader_parameter_set("molhado", _terreno.molhado)
	_riscos.visible = intensidade > 0.02
	_respingos.visible = _riscos.visible
	if _riscos.visible:
		_mat_risco.set_shader_parameter("cabine",
			Transform3D(Basis.IDENTITY, -CABINE) * _caminhao.get_global_transform_interpolated().affine_inverse())
	_ouvir()


func _pintar() -> void:
	if not _com_visual:
		return
	var h: Dictionary = HORAS[hora]
	var i := intensidade
	sol.rotation_degrees = h["sol"]
	sol.light_color = (h["cor"] as Color).lerp(Color(0.80, 0.87, 0.95), i * 0.7)
	# À noite a nuvem tapa menos: escuro total não deixa dirigir.
	sol.light_energy = (h["luz"] as float) * (1.0 - i * (0.5 if hora == NOITE else 0.8)) + _clarao * 1.6
	# Céu fechado não tem disco de sol para espelhar na poça.
	sol.light_specular = 1.0 - i * 0.9
	var amb := ambiente.environment
	var ceu: float = h["ceu"] * lerpf(1.0, 0.9 if hora == NOITE else 0.95, i)
	amb.background_energy_multiplier = ceu
	_camera.claridade = ceu * 0.34
	amb.fog_light_energy = ceu
	amb.fog_light_color = NEVOA_SECA.lerp(NEVOA_CHUVA, i)
	amb.fog_density = (h["nevoa"] as float) + i * 0.0052
	var volume: float = h["volume"] + i * 0.004
	amb.volumetric_fog_enabled = volume > 0.0 and Qualidade.atual()["nevoa"]
	amb.volumetric_fog_density = volume
	_ceu.set_shader_parameter("carregado", smoothstep(0.0, 0.7, i) * 0.96)
	_ceu.set_shader_parameter("clarao", _clarao * (0.5 if hora != NOITE else 4.0))
	var noite := clampf((h["noite"] as float) + i * 0.45, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("noite", noite)
	RenderingServer.global_shader_parameter_set("chuva", i)
	RenderingServer.global_shader_parameter_set("vento", 1.0 + i * 1.1)
	var acende := smoothstep(0.3, 0.7, noite)
	for luz in _luzes:
		luz.visible = acende > 0.0 and not luz.has_meta("apagada")
		luz.light_energy = float(luz.get_meta("forca")) * acende
	if _riscos != null:
		_riscos.multimesh.visible_instance_count = int(RISCOS * minf(1.0, i * 1.1))
		_respingos.multimesh.visible_instance_count = int(RESPINGOS * minf(1.0, i * 1.3))


func _trovejar(dt: float) -> void:
	_clarao = maxf(0.0, _clarao - dt * 3.5)
	if intensidade < 0.8:
		return
	_relampago -= dt
	if _relampago > 0.0:
		return
	relampejar(randf_range(0.5, 1.0))


## Raio na hora marcada: `forca` de 0 (longe) a 1 (em cima).
func relampejar(forca: float) -> void:
	_relampago = randf_range(9.0, 26.0)
	if not _com_visual:
		return
	_clarao = forca
	# Quanto mais fraco o clarão, mais longe caiu e mais o trovão demora.
	var som: AudioStreamPlayer = _sons["trovao_%d" % (0 if _clarao > 0.85 else randi_range(1, 2))]
	som.volume_db = lerpf(-14.0, -3.0, _clarao) - (6.0 if _camera.cabine else 0.0)
	get_tree().create_timer((1.0 - _clarao) * 6.0 + 0.3).timeout.connect(som.play)


func _ouvir() -> void:
	var dentro := _camera.cabine and _camera.is_processing()
	var escuro := 1.0 if hora == NOITE else 0.0
	_volume("ambiente", (1.0 - escuro) * (1.0 - intensidade * 0.85) * (0.4 if dentro else 1.0), -14.0)
	_volume("noite", escuro * (1.0 - intensidade * 0.8) * (0.4 if dentro else 1.0), -15.0)
	_volume("chuva", intensidade * (0.22 if dentro else 1.0), -9.0)
	_volume("chuva_cabine", intensidade if dentro else 0.0, -8.0)
	if _som_rio == null:
		return
	var c := get_viewport().get_camera_3d()
	if c == null:
		return
	var p := Vector2(c.global_position.x, c.global_position.z)
	var melhor := _rio[0]
	for i in range(1, _rio.size()):
		# A lista emenda o Rio do Barreiro com o Rio Preto: o salto entre os dois não é rio.
		if _rio[i].distance_squared_to(_rio[i - 1]) > 3600.0:
			continue
		var q := Geometry2D.get_closest_point_to_segment(p, _rio[i - 1], _rio[i])
		if q.distance_squared_to(p) < melhor.distance_squared_to(p):
			melhor = q
	_som_rio.global_position = Vector3(melhor.x, _terreno.nivel_agua, melhor.y)


func _volume(nome: String, quanto: float, pico_db: float) -> void:
	(_sons[nome] as AudioStreamPlayer).volume_db = pico_db + linear_to_db(maxf(quanto, 0.0001))


func _laco(nome: String, tocador: Node) -> Node:
	var som := load(SONS + nome + ".wav") as AudioStreamWAV
	# Cópia: o mesmo arquivo toca sem laço em outro lugar.
	som = som.duplicate() as AudioStreamWAV
	som.loop_mode = AudioStreamWAV.LOOP_FORWARD
	som.loop_end = int(som.get_length() * som.mix_rate)
	tocador.set("stream", som)
	tocador.set("bus", AudioCaminhao.MUNDO)
	tocador.set("volume_db", -80.0)
	add_child(tocador)
	tocador.call("play")
	return tocador


func _criar_chuva() -> void:
	_mat_risco = ShaderMaterial.new()
	_mat_risco.shader = preload("res://shaders/chuva.gdshader")
	_mat_risco.set_shader_parameter("caixa", CAIXA)
	_mat_risco.set_shader_parameter("cabine_meia", CABINE_MEIA)
	_riscos = _nuvem(RISCOS, CAIXA, _mat_risco)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/respingo.gdshader")
	m.set_shader_parameter("janela", JANELA_RESPINGO)
	_respingos = _nuvem(RESPINGOS, Vector3(JANELA_RESPINGO, 0, JANELA_RESPINGO), m)


func _nuvem(quantas: int, area: Vector3, m: ShaderMaterial) -> MultiMeshInstance3D:
	_terreno.ligar_material(m)
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 6
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = quantas
	for i in quantas:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(sorte.randf(), sorte.randf(), sorte.randf()) * area))
	var no := MultiMeshInstance3D.new()
	no.multimesh = mm
	no.material_override = m
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	no.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 200, 1200))
	no.hide()
	add_child(no)
	return no
