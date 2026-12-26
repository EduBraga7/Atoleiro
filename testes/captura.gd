extends Node
## Tira fotos da pista para revisar o visual.
##   godot --path . res://testes/captura.tscn -- pasta nome:ponto:hora:giro:inclina:dist[:sujeira[:avanco]] ...
## ponto = índice em pista.json (com "+metros" para adiantar); "cab" em dist usa a câmera de cabine. "menu" fotografa o menu.


func _ready() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	# Sem GPU cada quadro custa segundos: rode com --fixed-fps 10, assim cada quadro
	# desenhado avança 0,1 s de jogo (12 passos de física) sem mudar o passo da física.
	Engine.max_physics_steps_per_frame = 60
	var args := OS.get_cmdline_user_args()
	var pasta := args[0]
	var pista: Node3D = null
	for i in range(1, args.size()):
		var c := args[i].split(":")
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
		pista.set("hora", int(c[2]))
		pista.call("_aplicar_hora")
		var caminhao := pista.get_node("Caminhao") as Caminhao
		# "2+15" = ponto 2, 15 m adiante.
		var onde := c[1].split("+")
		pista.call("_ir_para", int(onde[0]))
		if onde.size() > 1:
			var t := caminhao.global_transform
			t.origin -= t.basis.z * float(onde[1])
			t.origin.y = (pista.get_node("Terreno") as Terreno).altura(t.origin.x, t.origin.z) + 0.1
			caminhao.reposicionar(t)
			(pista.get_node("Camera") as CameraJogo).encaixar()
		caminhao.cmd_acelerar = 0.0
		caminhao.sujeira = float(c[6]) if c.size() > 6 else 0.0
		caminhao.molhado = caminhao.sujeira
		var camera := pista.get_node("Camera") as CameraJogo
		camera.cabine = c[5] == "cab"
		if not camera.cabine:
			camera.set("_distancia", float(c[5]))
			camera.set("_dist_real", float(c[5]))
		(pista.get_node("Debug") as PainelDebug).mostrar(c.size() > 8)
		var quadros := 5
		if c.size() > 7 and float(c[7]) > 0.0:
			caminhao.transmissao.quatro_por_quatro = true
			caminhao.transmissao.bloqueio = true
			caminhao.cmd_acelerar = 0.8
			quadros = maxi(5, int(float(c[7]) * 10.0))
		camera.set("_giro", caminhao.global_rotation.y + deg_to_rad(float(c[3])))
		camera.set("_inclina", deg_to_rad(float(c[4])))
		camera.set("_parado", -100.0)
		await _foto("%s/%s.png" % [pasta, c[0]], quadros)
	get_tree().quit()


func _abrir_pista() -> Node3D:
	var pista := (load("res://cenas/pista.tscn") as PackedScene).instantiate() as Node3D
	add_child(pista)
	var amb := (pista.get_node("Ambiente") as WorldEnvironment).environment
	# Reflexo do céu em baixa: calcular em alta sem GPU leva minutos.
	amb.sky.radiance_size = Sky.RADIANCE_SIZE_32
	(pista.get_node("Caminhao") as Caminhao).jogador = false
	# Para achar o que pesa: ATOLEIRO_SEM="Capim,Arvores,sombra,nevoa,ssr,ssao"
	for nome in OS.get_environment("ATOLEIRO_SEM").split(",", false):
		match nome:
			"sombra": (pista.get_node("Sol") as DirectionalLight3D).shadow_enabled = false
			"nevoa": amb.volumetric_fog_enabled = false
			"ssr": amb.ssr_enabled = false
			"ssao": amb.ssao_enabled = false
			_: (pista.get_node(nome) as Node3D).hide()
	return pista


func _foto(arquivo: String, quadros: int) -> void:
	for k in quadros:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(arquivo)
	print("foto %s (%d s)" % [arquivo, Time.get_ticks_msec() / 1000])


## Mostra quanto cada elemento custa, desligando um por vez.
func _medir() -> void:
	var pista := (load("res://cenas/pista.tscn") as PackedScene).instantiate()
	add_child(pista)
	(pista.get_node("Caminhao") as Caminhao).jogador = false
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
