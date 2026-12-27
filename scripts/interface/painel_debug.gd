class_name PainelDebug
extends CanvasLayer
## F3: leitura da física em tempo real, forças desenhadas no mundo e ajuste ao vivo.

## seção, chave, mínimo, máximo, rótulo
const AJUSTES := [
	["chassi", "massa", 1000.0, 20000.0, "Massa (kg)"],
	["chassi", "cg_altura", 0.6, 1.9, "Altura do CG (m)"],
	["suspensao", "mola_dianteira", 10000.0, 250000.0, "Mola dianteira"],
	["suspensao", "mola_traseira", 10000.0, 250000.0, "Mola traseira"],
	["suspensao", "amortecedor_compressao", 1000.0, 25000.0, "Amortecedor comprime"],
	["suspensao", "amortecedor_extensao", 1000.0, 30000.0, "Amortecedor abre"],
	["suspensao", "barra_dianteira", 0.0, 80000.0, "Barra dianteira"],
	["suspensao", "barra_traseira", 0.0, 80000.0, "Barra traseira"],
	["roda", "aderencia", 0.4, 1.6, "Aderência geral"],
	["motor", "potencia", 0.4, 2.0, "Força do motor"],
	["direcao", "angulo_max_graus", 20.0, 48.0, "Ângulo da direção"],
	["direcao", "velocidade_giro", 15.0, 140.0, "Rapidez do volante"],
	["freio", "torque_dianteiro", 500.0, 30000.0, "Freio dianteiro"],
	["piso_lama", "pico", 0.2, 0.8, "Lama: aderência"],
	["lama", "pressao_fundo_kpa", 80.0, 600.0, "Lama: firmeza"],
	["lama", "cava", 0.0, 0.08, "Lama: cava ao patinar"],
	["lama", "arrasto", 20000.0, 300000.0, "Lama: arrasto"],
	["lama", "sulco_piora", 0.0, 1.0, "Sulco: piora por passada"],
	["lama", "sulco_parede", 0.0, 1.0, "Sulco: segura a roda"],
	["guincho", "forca_max", 20000.0, 250000.0, "Guincho: força (N)"],
	["guincho", "velocidade", 0.1, 2.0, "Guincho: velocidade (m/s)"],
	["carga", "cinta_resistencia", 0.1, 2.0, "Cinta: resistência"],
]

var caminhao: Caminhao

var _raiz: PanelContainer
var _texto: Label
var _rotulos := {}
var _linhas: MeshInstance3D
var _malha := ImmediateMesh.new()


func _ready() -> void:
	layer = 5
	_raiz = PanelContainer.new()
	_raiz.position = Vector2(24, 24)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.05, 0.035, 0.03, 0.82)
	estilo.set_content_margin_all(18)
	_raiz.add_theme_stylebox_override("panel", estilo)
	add_child(_raiz)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 5)
	_raiz.add_child(coluna)
	_texto = Label.new()
	var fonte := SystemFont.new()
	fonte.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "monospace"])
	_texto.add_theme_font_override("font", fonte)
	_texto.add_theme_font_size_override("font_size", 16)
	coluna.add_child(_texto)
	for ajuste: Array in AJUSTES:
		coluna.add_child(_criar_ajuste(ajuste))
	var botoes := HBoxContainer.new()
	coluna.add_child(botoes)
	# Grava em config/, que no jogo exportado está fechada dentro do executável.
	if OS.has_feature("editor"):
		_botao(botoes, "Gravar", func() -> void:
			if Config.gravar():
				caminhao.avisou.emit("Ajustes gravados"))
	_botao(botoes, "Desfazer (F5)", func() -> void: Config.recarregar())
	_linhas = MeshInstance3D.new()
	_linhas.mesh = _malha
	_linhas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_linhas.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	_linhas.material_override = m
	add_child(_linhas)
	Config.recarregada.connect(_atualizar_rotulos)
	_atualizar_rotulos()
	mostrar(false)


func mostrar(sim: bool) -> void:
	visible = sim
	_linhas.visible = sim
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), sim)
	set_process(sim)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if sim else Input.MOUSE_MODE_CAPTURED


func _botao(pai: Node, texto: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(acao)
	pai.add_child(b)


func _criar_ajuste(a: Array) -> Control:
	var linha := HBoxContainer.new()
	var nome := Label.new()
	nome.text = a[4]
	nome.custom_minimum_size.x = 190
	nome.add_theme_font_size_override("font_size", 15)
	linha.add_child(nome)
	var barra := HSlider.new()
	barra.min_value = a[2]
	barra.max_value = a[3]
	barra.step = ((a[3] as float) - (a[2] as float)) / 200.0
	barra.custom_minimum_size = Vector2(210, 18)
	barra.focus_mode = Control.FOCUS_NONE
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(barra)
	var valor := Label.new()
	valor.custom_minimum_size.x = 84
	valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	valor.add_theme_font_size_override("font_size", 15)
	linha.add_child(valor)
	barra.value_changed.connect(func(v: float) -> void: Config.definir(a[0], a[1], v))
	_rotulos["%s/%s" % [a[0], a[1]]] = [barra, valor]
	return linha


func _atualizar_rotulos() -> void:
	for chave: String in _rotulos:
		var v := Config.base(chave.get_slice("/", 0), chave.get_slice("/", 1))
		(_rotulos[chave][0] as HSlider).set_value_no_signal(v)
		(_rotulos[chave][1] as Label).text = String.num(v, 0 if absf(v) >= 100.0 else 3)


func _process(_dt: float) -> void:
	if caminhao == null:
		return
	var tr := caminhao.transmissao
	var t := "%d FPS   GPU %.1f ms   física %.2f ms   %d chamadas   %.1f mi triângulos\n" % [Engine.get_frames_per_second(),
		RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6]
	t += "vel %5.1f km/h   rpm %4d   torque %4d Nm   marcha %s%s\n" % [caminhao.velocidade_kmh(), int(tr.rpm),
		int(tr.torque_embreagem), tr.texto_marcha(), " red" if tr.reduzida else ""]
	var e := caminhao.global_basis.get_euler()
	t += "inclinação  frente %+.0f°  lado %+.0f°   água %.2f m\n\n" % [rad_to_deg(e.x), rad_to_deg(e.z), caminhao.profundidade_agua]
	t += "roda  piso     carga  mola  escorr.  afunda  sulco  tração  limite\n"
	var nomes := ["DE", "DD", "TE", "TD", "3E", "3D"]
	for i in caminhao.rodas.size():
		var r := caminhao.rodas[i]
		t += "%-4s  %-7s %5.1fkN  %3d%%  %5.1fm/s  %4.0fcm  %3.0fcm  %5.1fkN %5.1fkN\n" % [nomes[i],
			r.piso.nome() if r.no_chao else "ar", r.carga / 1000.0, int(100.0 * r.compressao / r.curso),
			r.escorrega_long, r.afundamento * 100.0, r.sulco * 100.0, r.forca_long / 1000.0, r.limite_aderencia / 1000.0]
	var g := caminhao.guincho
	var b := caminhao.carroceria
	t += "\nmassa %.1f t   CG %.2f m do chão, %+.2f m   " % [caminhao.mass / 1000.0, caminhao.center_of_mass.y, caminhao.center_of_mass.z]
	t += "cabo %s\n" % ("%.0f kN  %.1f de %.1f m" % [g.tensao / 1000.0, g.distancia, g.comprimento] if g.preso else "solto")
	if b.tipo != "":
		t += "carga %d amarrados, %d a bordo de %d   aperto %d%%   exigência %d%%\n" % [b.presos(), b.a_bordo(), b.total(),
			int(b.aperto * 100.0), int(b.exigencia * 100.0)]
	_texto.text = t
	_desenhar_forcas()


func _desenhar_forcas() -> void:
	_malha.clear_surfaces()
	_malha.surface_begin(Mesh.PRIMITIVE_LINES)
	for r in caminhao.rodas:
		if not r.no_chao:
			continue
		var usa := Vector2(r.forca_long, r.forca_lat).length() / maxf(r.limite_aderencia, 1.0)
		_linha(r.ponto, r.ponto + r.normal * r.carga * 0.00005, Color.WHITE)
		_linha(r.ponto, r.ponto + (r.frente * r.forca_long + r.lado * r.forca_lat) * 0.0001,
			Color.GREEN.lerp(Color.RED, clampf(usa, 0.0, 1.0)))
	var cg := caminhao.global_transform * caminhao.center_of_mass
	_linha(cg - Vector3.RIGHT * 0.3, cg + Vector3.RIGHT * 0.3, Color.YELLOW)
	_linha(cg - Vector3.UP * 1.5, cg + Vector3.UP * 0.3, Color.YELLOW)
	_malha.surface_end()


func _linha(a: Vector3, b: Vector3, cor: Color) -> void:
	_malha.surface_set_color(cor)
	_malha.surface_add_vertex(a)
	_malha.surface_set_color(cor)
	_malha.surface_add_vertex(b)
