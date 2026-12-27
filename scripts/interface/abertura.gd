class_name Abertura
extends Node3D
## Abertura do jogo: o caminhão passa no barro e o pneu deixa o nome do autor; depois o motor usado e o menu.
## O menu carrega por trás. Qualquer tecla, clique ou botão pula.

const MENU := "res://cenas/menu.tscn"
const CREME := Color("eadfc2")
const FUNDO := Color(0.055, 0.035, 0.027)
const BARRO := preload("res://shaders/intro_barro.gdshader")
const CEU := preload("res://shaders/intro_ceu.gdshader")
const SOM := preload("res://assets/sons/abertura.wav")
const GODOT := preload("res://assets/texturas/intro/godot.png")

## Roteiro, em segundos. O som (gerar_sons.py) foi composto nestes tempos: mudou aqui, muda lá.
const T_NOME := 3.7
const T_APAGA := 7.0
const T_GODOT := 7.6
const T_FIM := 10.0
## Metros por segundo do caminhão e onde a roda de trás está em T_NOME (fim da última letra).
const PASSO := 3.2
const X_NOME := 1.45
const ENTRE_EIXOS := 4.0
const RAIO := 0.52
const AFUNDA := 0.065

## Instante, posição e alvo da câmera.
const CAMERA: Array = [
	[0.0, Vector3(2.9, 0.42, 2.75), Vector3(-3.4, 0.95, 0.2)],
	[1.5, Vector3(2.0, 0.40, 2.65), Vector3(-1.6, 0.80, 0.4)],
	[2.7, Vector3(1.2, 0.50, 2.70), Vector3(-0.9, 0.35, 1.0)],
	[3.7, Vector3(0.9, 0.95, 3.15), Vector3(0.35, 0.10, 1.0)],
	[5.3, Vector3(0.0, 2.95, 2.95), Vector3(0.0, 0.0, 0.98)],
	[7.2, Vector3(0.0, 3.10, 3.02), Vector3(0.0, 0.0, 0.98)]]

## Só a cena, sem andar, sem som e sem carregar o menu: para fotografar.
var parada := false

## Passa por cima da troca de cena: a cortina abre já no menu.
var _capa := CanvasLayer.new()
var _preto := ColorRect.new()
var _um_jogo: Label
var _motor := Control.new()
var _aviso: Label
var _som := AudioStreamPlayer.new()
var _camera := Camera3D.new()
var _caminhao: Node3D
var _pneus: Array[Node3D] = []
var _fases := PackedFloat32Array()
var _chao: Array[ShaderMaterial] = []
var _barro: Array[GPUParticles3D] = []
var _lanterna: OmniLight3D
var _tempo := 0.0
var _saindo := false
## Carrega o menu. Thread própria: o carregador paralelo do Godot 4.8 também deixa objetos presos na saída.
var _linha := Thread.new()


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_montar_mundo()
	_montar_capa()
	_situar(0.0)
	# O menu traz a serra inteira: carrega enquanto a abertura passa.
	if not parada:
		# Os scripts antes e nesta linha: compilados na outra, o Godot deixa objetos presos na saída.
		load("res://scripts/interface/menu.gd")
		for classe in ProjectSettings.get_global_class_list():
			load(classe["path"] as String)
		_linha.start(func() -> Resource: return load(MENU))
		_som.play()


## Janela fechada no meio: a linha tem de terminar antes de sumir.
func _exit_tree() -> void:
	get_viewport().disable_3d = false
	if _linha.is_started():
		_linha.wait_to_finish()


func _montar_mundo() -> void:
	var ceu := Sky.new()
	var mat_ceu := ShaderMaterial.new()
	mat_ceu.shader = CEU
	mat_ceu.set_shader_parameter("ruido", load("res://assets/texturas/ruido.png"))
	ceu.sky_material = mat_ceu
	ceu.radiance_size = Sky.RADIANCE_SIZE_256
	var amb := Environment.new()
	amb.background_mode = Environment.BG_SKY
	amb.sky = ceu
	amb.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	amb.ambient_light_energy = 1.2
	amb.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	amb.tonemap_mode = Environment.TONE_MAPPER_AGX
	amb.tonemap_exposure = 1.45
	amb.ssao_enabled = true
	amb.ssao_radius = 0.35
	amb.glow_enabled = true
	amb.glow_intensity = 0.5
	amb.glow_bloom = 0.04
	amb.fog_enabled = true
	amb.fog_light_color = Color(0.34, 0.27, 0.23)
	amb.fog_light_energy = 0.45
	amb.fog_density = 0.022
	amb.fog_sky_affect = 0.12
	amb.volumetric_fog_enabled = true
	amb.volumetric_fog_density = 0.012
	amb.volumetric_fog_albedo = Color(0.8, 0.72, 0.62)
	amb.volumetric_fog_length = 32.0
	var no_amb := WorldEnvironment.new()
	no_amb.environment = amb
	add_child(no_amb)

	# Sol ainda atrás do morro, baixo e de trás: é ele que desenha o relevo do barro.
	var sol := DirectionalLight3D.new()
	sol.light_color = Color(1.0, 0.74, 0.50)
	sol.light_energy = 1.7
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 24.0
	sol.look_at_from_position(Vector3(-5.0, 2.7, -4.6), Vector3.ZERO)
	add_child(sol)

	_por_chao(Vector2(11.0, 5.6), Vector2i(720, 366), Vector2.ZERO)
	_por_chao(Vector2(90.0, 90.0), Vector2i(360, 360), Vector2(5.45, 2.75))
	_por_caminhao()
	_camera.fov = 34.0
	_camera.near = 0.05
	add_child(_camera)
	_camera.make_current()


func _por_chao(lado: Vector2, divisoes: Vector2i, buraco: Vector2) -> void:
	var malha := PlaneMesh.new()
	malha.size = lado
	malha.subdivide_width = divisoes.x
	malha.subdivide_depth = divisoes.y
	var mat := ShaderMaterial.new()
	mat.shader = BARRO
	for par: Array in [["lama_cor", "pisos/lama_cor"], ["lama_det", "pisos/lama_det"], ["ruido", "ruido"], ["nome", "intro/nome"]]:
		mat.set_shader_parameter(par[0], load("res://assets/texturas/%s.png" % par[1]))
	mat.set_shader_parameter("buraco", buraco)
	mat.set_shader_parameter("raio", RAIO)
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.material_override = mat
	no.extra_cull_margin = 1.0
	add_child(no)
	_chao.append(mat)


func _por_caminhao() -> void:
	_caminhao = VisualCaminhao.estatico("tropeiro", true, "", 0.42)
	# O modelo olha para -Z; aqui ele cruza a tela para +X.
	_caminhao.rotation.y = -PI / 2.0
	add_child(_caminhao)
	for no in _caminhao.get_children():
		if no.name.begins_with("Pneu"):
			_pneus.append(no)
			_fases.append((no as Node3D).rotation.x)
			var malha := no as MeshInstance3D
			for s in malha.mesh.get_surface_count():
				var mat := malha.get_surface_override_material(s) as ShaderMaterial
				mat.set_shader_parameter("sujeira", 0.75)
				mat.set_shader_parameter("molhado", 0.8)
	_acender()
	for lado: float in [-1.0, 1.0]:
		var f := SpotLight3D.new()
		f.position = Vector3(0.78 * lado, 1.23, -2.95)
		f.rotation_degrees = Vector3(-5.0, -lado * 2.0, 0.0)
		f.light_color = Color(1.0, 0.86, 0.66)
		f.light_energy = 14.0
		f.spot_range = 26.0
		f.spot_angle = 30.0
		f.light_volumetric_fog_energy = 1.6
		f.shadow_enabled = lado > 0.0
		_caminhao.add_child(f)
	_lanterna = OmniLight3D.new()
	_lanterna.position = Vector3(0.0, 0.9, 4.05)
	_lanterna.light_color = Color(1.0, 0.12, 0.06)
	_lanterna.light_energy = 0.3
	_lanterna.omni_range = 4.5
	_caminhao.add_child(_lanterna)
	for eixo: float in [-ENTRE_EIXOS * 0.5, ENTRE_EIXOS * 0.5]:
		_barro.append(_respingo(eixo))


## O modelo parado vem apagado: acende a lente do farol, a lanterna e as luzes de teto.
func _acender() -> void:
	var luzes := {"Farol": [Color(1.0, 0.9, 0.72), 9.0], "Lanterna": [Color(1.0, 0.05, 0.02), 1.2], "Pisca": [Color(1.0, 0.4, 0.05), 0.8]}
	for no: MeshInstance3D in _caminhao.find_children("*", "MeshInstance3D", true, false):
		for i in no.mesh.get_surface_count():
			var de_fabrica := no.mesh.surface_get_material(i)
			var luz: Array = luzes.get(de_fabrica.resource_name if de_fabrica != null else "", [])
			if not luz.is_empty():
				var mat := no.get_surface_override_material(i) as ShaderMaterial
				mat.set_shader_parameter("cor_luz", luz[0])
				mat.set_shader_parameter("luz", luz[1])


## Barro que a garra arranca e joga para trás.
func _respingo(eixo: float) -> GPUParticles3D:
	var gota := SphereMesh.new()
	gota.radius = 0.5
	gota.height = 0.8
	gota.radial_segments = 8
	gota.rings = 5
	var cor := StandardMaterial3D.new()
	cor.albedo_color = Color("3a1c10")
	cor.roughness = 0.25
	gota.material = cor
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.20, 0.04, 0.10)
	m.direction = Vector3(0.15, 0.75, 1.0)
	m.spread = 28.0
	m.initial_velocity_min = 0.6
	m.initial_velocity_max = 3.0
	m.gravity = Vector3(0.0, -9.8, 0.0)
	m.scale_min = 0.008
	m.scale_max = 0.034
	var p := GPUParticles3D.new()
	p.process_material = m
	p.draw_pass_1 = gota
	p.amount = 90
	p.lifetime = 0.7
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 5, 12))
	p.position = Vector3(1.0, 0.06, eixo + 0.34)
	_caminhao.add_child(p)
	return p


func _montar_capa() -> void:
	_capa.layer = 30
	_capa.process_mode = Node.PROCESS_MODE_ALWAYS
	_preto.color = FUNDO
	_preto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_preto)

	_um_jogo = Papel.texto("UM JOGO DE", 46, CREME, Papel.F_FORTE)
	_um_jogo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_um_jogo.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_um_jogo.offset_top = -196.0
	_um_jogo.offset_bottom = -140.0
	_um_jogo.modulate.a = 0.0
	_um_jogo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_um_jogo.add_theme_constant_override("shadow_offset_y", 2)
	_capa.add_child(_um_jogo)

	_motor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_motor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_motor.modulate.a = 0.0
	_capa.add_child(_motor)
	var feito := Papel.texto("FEITO COM", 26, Color(CREME, 0.75), Papel.F_FORTE)
	feito.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feito.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	feito.offset_top = -224.0
	feito.offset_bottom = -184.0
	_motor.add_child(feito)
	var logo := TextureRect.new()
	logo.texture = GODOT
	logo.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_motor.add_child(logo)

	_aviso = Papel.texto("", 26, Color(CREME, 0.6))
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_aviso.offset_left = 120.0
	_aviso.offset_top = -80.0
	_capa.add_child(_aviso)
	_som.stream = SOM
	_capa.add_child(_som)
	add_child(_capa)


func _process(dt: float) -> void:
	if _saindo or parada:
		return
	# Travada de carregamento não pode comer um pedaço da cena.
	_tempo += minf(dt, 0.1)
	if absf(_som.get_playback_position() - _tempo) > 0.15 and _som.playing:
		_som.seek(_tempo)
	_situar(_tempo)
	if _tempo >= T_FIM:
		_ir_ao_menu(false)


## A cena inteira é função do tempo: dá para fotografar qualquer instante.
func _situar(t: float) -> void:
	var tras := X_NOME + PASSO * (t - T_NOME)
	for mat in _chao:
		mat.set_shader_parameter("x_tras", tras)
		mat.set_shader_parameter("x_frente", tras + ENTRE_EIXOS)
	var balanco := sin(t * 5.1) * 0.006 + sin(t * 8.7 + 1.0) * 0.004
	_caminhao.position = Vector3(tras + ENTRE_EIXOS * 0.5, -AFUNDA + balanco, 0.0)
	_caminhao.rotation = Vector3(0.0, -PI / 2.0, 0.0) + Vector3(sin(t * 4.3) * 0.008, 0.0, sin(t * 3.1 + 0.6) * 0.007)
	for i in _pneus.size():
		# Roda para a frente gira negativo em X; a da esquerda está virada e gira ao contrário.
		var gira := tras / RAIO
		_pneus[i].rotation.x = _fases[i] + (gira if _pneus[i].name.ends_with("E") else -gira)
	for p in _barro:
		p.emitting = t < T_NOME + 1.5
	_mirar(t)
	var claro := smoothstep(0.1, 1.3, t) * (1.0 - smoothstep(T_APAGA, T_APAGA + 0.5, t))
	_preto.color.a = 1.0 - claro
	# Tudo preto: não desenha o 3D, e a máquina fica para carregar o menu.
	get_viewport().disable_3d = t > T_APAGA + 0.5
	_um_jogo.modulate.a = smoothstep(4.5, 5.3, t) * (1.0 - smoothstep(T_APAGA - 0.2, T_APAGA + 0.3, t))
	_motor.modulate.a = smoothstep(T_GODOT, T_GODOT + 0.5, t) * (1.0 - smoothstep(T_FIM - 0.5, T_FIM - 0.05, t))


func _mirar(t: float) -> void:
	var i := 0
	while i < CAMERA.size() - 2 and t > float(CAMERA[i + 1][0]):
		i += 1
	var a: Array = CAMERA[maxi(i - 1, 0)]
	var b: Array = CAMERA[i]
	var c: Array = CAMERA[i + 1]
	var d: Array = CAMERA[mini(i + 2, CAMERA.size() - 1)]
	var ate: float = c[0] - b[0]
	var f := clampf((t - float(b[0])) / ate, 0.0, 1.0)
	var antes: float = a[0] - b[0] if i > 0 else -ate
	var depois: float = d[0] - b[0] if i + 2 < CAMERA.size() else ate * 2.0
	var olho := (b[1] as Vector3).cubic_interpolate_in_time(c[1], a[1], d[1], f, ate, antes, depois)
	var alvo := (b[2] as Vector3).cubic_interpolate_in_time(c[2], a[2], d[2], f, ate, antes, depois)
	_camera.look_at_from_position(olho, alvo, Vector3.UP)


func _input(evento: InputEvent) -> void:
	var aperto := (evento is InputEventKey or evento is InputEventMouseButton or evento is InputEventJoypadButton) and evento.is_pressed() and not evento.is_echo()
	if aperto and not _saindo:
		get_viewport().set_input_as_handled()
		_ir_ao_menu(true)


func _ir_ao_menu(pulou: bool) -> void:
	_saindo = true
	if pulou:
		var t := create_tween().set_parallel()
		t.tween_property(_preto, "color:a", 1.0, 0.25)
		t.tween_property(_um_jogo, "modulate:a", 0.0, 0.2)
		t.tween_property(_motor, "modulate:a", 0.0, 0.2)
		t.tween_property(_som, "volume_db", -60.0, 0.6)
		await t.finished
	_preto.color.a = 1.0
	_aviso.text = "Abrindo a estrada..."
	while _linha.is_alive():
		await get_tree().process_frame
	var menu := _linha.wait_to_finish() as PackedScene
	# A capa sai da cena para continuar cobrindo enquanto o menu monta o mundo.
	_capa.reparent(get_tree().root)
	_descobrir(_capa, _preto, _aviso, _som)
	get_tree().change_scene_to_packed(menu)


## Estática porque a abertura já saiu da árvore quando isto termina.
static func _descobrir(capa: CanvasLayer, preto: ColorRect, aviso: Label, som: AudioStreamPlayer) -> void:
	var arvore := capa.get_tree()
	await arvore.scene_changed
	# Os primeiros quadros do menu engasgam montando a mata: ficam por baixo da capa.
	for i in 6:
		await arvore.process_frame
	aviso.hide()
	var t := capa.create_tween()
	t.tween_property(preto, "color:a", 0.0, 1.1).set_trans(Tween.TRANS_SINE)
	await t.finished
	if som.playing and som.volume_db > -30.0:
		await som.finished
	capa.queue_free()
