extends Node
## Tira fotos da pista para revisar o visual.
##   godot --path . res://testes/captura.tscn -- pasta nome:ponto:hora[g|c]:giro:inclina:dist[:sujeira[:avanco]] ...
## Mapa: ATOLEIRO_MAPA=vale (padrão) ou pista. "M/x/y/z/ax/ay/az" em dist: câmera e alvo no mapa, y acima do chão.
## ponto = índice em pista.json (com "+metros" para adiantar); "cab" em dist usa a câmera de cabine. "menu" fotografa o menu.


func _ready() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	# Sem GPU cada quadro custa segundos: rode com --fixed-fps 10, assim cada quadro
	# desenhado avança 0,1 s de jogo (12 passos de física) sem mudar o passo da física.
	Engine.max_physics_steps_per_frame = 60
	var args := OS.get_cmdline_user_args()
	var pasta := args[0]
	# ATOLEIRO_VEICULO=mutuca|boiadeiro troca de caminhão.
	if OS.get_environment("ATOLEIRO_VEICULO") != "":
		Config.vestir(OS.get_environment("ATOLEIRO_VEICULO"))
	var pista: Node3D = null
	for i in range(1, args.size()):
		var c := args[i].split(":")
		if c[0] == "abertura":
			await _abertura(pasta, c.slice(1))
			continue
		if c[0] == "prologo":
			await _prologo(pasta, c.slice(1))
			continue
		if c[0] == "medir":
			await _medir()
			continue
		if c[0] == "menu":
			if pista:
				pista.queue_free()
				pista = null
				await get_tree().process_frame
			var menu := (load("res://cenas/menu.tscn") as PackedScene).instantiate()
			add_child(menu)
			await _foto(pasta + "/menu.png", 12)
			menu.queue_free()
			await get_tree().process_frame
			continue
		if pista == null:
			pista = _abrir_pista()
		# "3c" = noite com temporal, "0g" = manhã com garoa.
		pista.set("hora", int(c[2].left(1)))
		pista.call("_aplicar_hora")
		(pista.get_node("Caminhao") as Caminhao).farol = c[2].begins_with("3")
		(pista.get_node("Clima") as Clima).fixar(2 if c[2].ends_with("c") else (1 if c[2].ends_with("g") else 0))
		var caminhao := pista.get_node("Caminhao") as Caminhao
		var camera := pista.get_node("Camera") as CameraJogo
		# "=" fica onde está: várias vistas do mesmo trajeto.
		if c[1] != "=":
			await _levar(pista, caminhao, c)
		camera.encaixar()
		var livre := c[5].begins_with("L") or c[5].begins_with("M")
		camera.set_process(not livre)
		if livre:
			# "L/x/y/z/ax/ay/az": câmera e alvo em metros, no eixo do caminhão (frente -z).
			var n := Array(c[5].split("/")).slice(1).map(func(v: String) -> float: return float(v))
			var eixo := Transform3D(Basis(Vector3.UP, caminhao.global_rotation.y), caminhao.global_position)
			var de := Vector3(n[0], n[1], n[2])
			var para := Vector3(n[3], n[4], n[5])
			if c[5].begins_with("M"):
				var chao := pista.get_node("Terreno") as Terreno
				eixo = Transform3D.IDENTITY
				de.y += chao.altura(de.x, de.z)
				para.y += chao.altura(para.x, para.z)
			camera.global_position = eixo * de
			camera.look_at(eixo * para)
			camera.fov = 56.0
			# Longe do caminhão o detalhe do chão e do capim segue a câmera.
			var livre_foco: Node3D = camera if c[5].begins_with("M") else caminhao
			(pista.get_node("Terreno/Malha") as MalhaTerreno).foco = livre_foco
			(pista.get_node("Capim") as Capim).foco = livre_foco
			(pista.get_node("Rasteiras") as Rasteiras).foco = livre_foco
		camera.cabine = c[5] == "cab"
		if not camera.cabine and not livre:
			camera.set("_distancia", float(c[5]))
			camera.set("_dist_real", float(c[5]))
		(pista.get_node("Debug") as PainelDebug).mostrar(c.size() > 8)
		# ATOLEIRO_LIMPA=1 tira o painel: é assim que saem as fotos das fichas dos veículos.
		(pista.get_node("Hud") as CanvasLayer).visible = OS.get_environment("ATOLEIRO_LIMPA") == ""
		camera.set("_giro", caminhao.global_rotation.y + deg_to_rad(float(c[3])))
		camera.set("_inclina", deg_to_rad(float(c[4])))
		camera.set("_parado", -100.0)
		await _foto("%s/%s.png" % [pasta, c[0]], 5 if c[1] != "=" else 3)
	# Desmonta o mapa antes: fechar com ele montado às vezes trava o motor na saída.
	Controles.sair()


func _levar(pista: Node3D, caminhao: Caminhao, c: PackedStringArray) -> void:
	# "2+15" = ponto 2, 15 m adiante.
	var onde := c[1].split("+")
	pista.call("_ir_para", int(onde[0]))
	if onde.size() > 1:
		var t := caminhao.global_transform
		t.origin -= t.basis.z * float(onde[1])
		t.origin.y = (pista.get_node("Terreno") as Terreno).altura(t.origin.x, t.origin.z) + 0.1
		caminhao.reposicionar(t)
	caminhao.cmd_acelerar = 0.0
	# ATOLEIRO_CARGA=sacas|telhas|toras|gerador; ATOLEIRO_GUINCHO=n prende na ancoragem n; "mira" abre a mira.
	caminhao.carroceria.carregar(OS.get_environment("ATOLEIRO_CARGA"))
	if c.size() > 7 and float(c[7]) > 0.0:
		caminhao.transmissao.quatro_por_quatro = true
		caminhao.transmissao.bloqueio = true
		caminhao.transmissao.reduzida = true
		await _dirigir(caminhao, float(c[7]))
	caminhao.sujeira = float(c[6]) if c.size() > 6 else 0.0
	caminhao.molhado = caminhao.sujeira
	# ATOLEIRO_AVARIA=0.6 mostra o vapor do capô.
	caminhao.avaria = float(OS.get_environment("ATOLEIRO_AVARIA")) if OS.has_environment("ATOLEIRO_AVARIA") else 0.0
	# Poucos quadros por foto: o vapor já nasce com dois segundos de subida.
	(caminhao.get_node("Visual").get("_vapor") as GPUParticles3D).preprocess = 2.0
	if OS.get_environment("ATOLEIRO_GUINCHO") != "":
		var g := caminhao.guincho
		if OS.get_environment("ATOLEIRO_GUINCHO") == "mira":
			g.mirando = true
		else:
			# Na pista as árvores entram primeiro na lista de pontos.
			var n := (pista.get_node("Ancoragens") as Ancoragens).pontos.size()
			var i: int = g.amarras.pontos.size() - n + int(OS.get_environment("ATOLEIRO_GUINCHO"))
			print("guincho: %s, %.1f m, de %s" % [g.prender(i), g.distancia, g.get("_saida")])
			g.comando = 1.0
			await _esperar_parado(12)
	if OS.get_environment("ATOLEIRO_SOLTA") != "":
		caminhao.carroceria.soltar_cintas()
		caminhao.apply_torque_impulse(-caminhao.global_basis.z * float(OS.get_environment("ATOLEIRO_SOLTA")))
		await _esperar_parado(35)


func _esperar_parado(quadros: int) -> void:
	get_viewport().disable_3d = true
	for i in quadros:
		await get_tree().process_frame
	get_viewport().disable_3d = false


func _mapa() -> PackedScene:
	var nome := OS.get_environment("ATOLEIRO_MAPA")
	return load("res://cenas/%s.tscn" % ("serra" if nome == "" else nome))


const ROTA: Array[Vector2] = [Vector2(62, 96), Vector2(92, 84), Vector2(104, 58), Vector2(103, 32), Vector2(102, 18),
	Vector2(100.5, 3), Vector2(94, -18), Vector2(88, -28), Vector2(80, -40), Vector2(69, -50), Vector2(58, -58), Vector2(46, -65),
	Vector2(34, -71), Vector2(14, -80), Vector2(-10, -88), Vector2(-28, -90), Vector2(-46, -80), Vector2(-54, -62)]


## Anda sozinho pela rota com o 3D desligado: sem GPU, desenhar o trajeto levaria minutos.
func _dirigir(c: Caminhao, segundos: float) -> void:
	get_viewport().disable_3d = true
	for i in int(segundos * 10.0):
		var alvo := Vector3.ZERO
		for p in ROTA:
			alvo = c.global_transform.affine_inverse() * Vector3(p.x, c.global_position.y, p.y)
			if alvo.z < -4.0 and alvo.length() < 32.0:
				break
		c.cmd_volante = clampf(atan2(alvo.x, -alvo.z) * 2.2, -1.0, 1.0)
		c.cmd_acelerar = clampf((9.0 - c.velocidade_kmh()) * 0.2, 0.0, 0.7)
		await get_tree().process_frame
	c.cmd_volante = 0.0
	c.cmd_acelerar = 0.0
	c.cmd_freio_mao = true
	for i in 10:
		await get_tree().process_frame
	c.cmd_freio_mao = false
	get_viewport().disable_3d = false
	print("dirigiu (%d s)" % [Time.get_ticks_msec() / 1000])


func _abrir_pista() -> Node3D:
	var pista := _mapa().instantiate() as Node3D
	add_child(pista)
	var amb := (pista.get_node("Ambiente") as WorldEnvironment).environment
	# Reflexo do céu em baixa: calcular em alta sem GPU leva minutos.
	amb.sky.radiance_size = Sky.RADIANCE_SIZE_32
	(pista.get_node("Caminhao") as Caminhao).jogador = false
	(pista.get_node("Caminhao") as Caminhao).encenado = true
	# Para achar o que pesa: ATOLEIRO_SEM="Capim,Arvores,Hud,sombra,nevoa,ssr,ssao"
	for nome in OS.get_environment("ATOLEIRO_SEM").split(",", false):
		match nome:
			"sombra": (pista.get_node("Sol") as DirectionalLight3D).shadow_enabled = false
			"nevoa": amb.volumetric_fog_enabled = false
			"ssr": amb.ssr_enabled = false
			"ssao": amb.ssao_enabled = false
			_: pista.get_node(nome).set("visible", false)
	return pista


## Fotografa a abertura nos segundos pedidos: abertura:2.4:3.6:6
func _abertura(pasta: String, instantes: PackedStringArray) -> void:
	var cena := (load("res://cenas/abertura.tscn") as PackedScene).instantiate() as Abertura
	cena.parada = true
	add_child(cena)
	for t in instantes:
		# Alguns quadros antes do instante, andando, para o barro já estar no ar.
		for k in 3:
			cena.call("_situar", float(t) - (2 - k) * 0.1)
			await RenderingServer.frame_post_draw
		await _foto("%s/abertura_%s.png" % [pasta, t], 1)
	cena.queue_free()


## Fotografa o prólogo nos segundos pedidos, em ordem crescente: prologo:4:12:45
func _prologo(pasta: String, instantes: PackedStringArray) -> void:
	var pista := _abrir_pista()
	(pista.get_node("Hud") as CanvasLayer).hide()
	pista.call("_vigiar", false)
	var cena := Prologo.new()
	cena.parado = true
	pista.add_child(cena)
	cena.ligar(pista.get_node("Terreno"), pista.get_node("Caminhao"), pista.get_node("Clima"), pista.get_node("Camera"),
		Callable(pista, "mudar_hora"), Callable(pista, "_focar"))
	# A cena é da carreira nova: nenhuma obra pronta.
	(pista.get_node("Construcoes") as Construcoes).mostrar_obras([])
	for texto in instantes:
		var t := float(texto)
		# Só o que muda a foto: um embalo antes do plano do caminhão, nada antes de um plano parado.
		var antes := cena.corte(cena.plano_em(t)) - 4.0
		cena.instante = maxf(cena.instante, maxf(antes, Prologo.PARTIDA) if t > Prologo.PARTIDA + 4.0 else t - 0.5)
		get_viewport().disable_3d = true
		while cena.instante < t - 0.15:
			cena.avancar(0.1)
			await get_tree().process_frame
		get_viewport().disable_3d = false
		while cena.instante < t - 0.01:
			cena.avancar(0.1)
			await RenderingServer.frame_post_draw
		await _foto("%s/prologo_%s.png" % [pasta, texto], 1)
	pista.queue_free()
	await get_tree().process_frame


func _foto(arquivo: String, quadros: int) -> void:
	for k in quadros:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(arquivo)
	print("DESENHO chamadas %d, triangulos %.2f M, memoria de video %.0f MB" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	print("foto %s (%d s)" % [arquivo, Time.get_ticks_msec() / 1000])


## Mostra quanto cada elemento custa, desligando um por vez.
func _medir() -> void:
	var pista := _mapa().instantiate()
	add_child(pista)
	(pista.get_node("Caminhao") as Caminhao).jogador = false
	(pista.get_node("Caminhao") as Caminhao).encenado = true
	var amb := (pista.get_node("Ambiente") as WorldEnvironment).environment
	for k in 3:
		await RenderingServer.frame_post_draw
		print("inicial %d: %d ms" % [k, Time.get_ticks_msec()])
	print("tudo: %d ms" % await _tempo())
	for nome: String in ["Capim", "Arvores", "Horizonte", "Agua", "Terreno", "Pedras", "Caminhao"]:
		(pista.get_node(nome) as Node3D).hide()
		print("sem %s: %d ms" % [nome, await _tempo()])
		(pista.get_node(nome) as Node3D).show()
	for prop: String in ["volumetric_fog_enabled", "ssr_enabled", "ssao_enabled", "glow_enabled"]:
		amb.set(prop, false)
		print("sem %s: %d ms" % [prop, await _tempo()])
		amb.set(prop, true)
	(pista.get_node("Sol") as Light3D).shadow_enabled = false
	print("sem sombra: %d ms" % await _tempo())


func _tempo() -> int:
	await RenderingServer.frame_post_draw
	var t := Time.get_ticks_msec()
	await RenderingServer.frame_post_draw
	return Time.get_ticks_msec() - t
