extends Node
## Tira fotos da pista para revisar o visual.
##   godot --path . res://testes/captura.tscn -- pasta nome:ponto:hora:giro:inclina:dist[:sujeira[:avanco]] ...
## ponto = índice em pista.json; "cab" em dist usa a câmera de cabine. "menu" fotografa o menu.


func _ready() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	var args := OS.get_cmdline_user_args()
	var pasta := args[0]
	for i in range(1, args.size()):
		var c := args[i].split(":")
		if c[0] == "medir":
			await _medir()
			continue
		if c[0] == "menu":
			var menu := (load("res://cenas/menu.tscn") as PackedScene).instantiate()
			add_child(menu)
			await _foto(pasta + "/menu.png", 30)
			menu.queue_free()
			continue
		var pista := (load("res://cenas/pista.tscn") as PackedScene).instantiate()
		pista.set("hora", int(c[2]))
		add_child(pista)
		# Para achar o que pesa: ATOLEIRO_SEM="Capim,Arvores,sombra,nevoa,ssr,ssao"
		var sem := OS.get_environment("ATOLEIRO_SEM").split(",", false)
		var amb := (pista.get_node("Ambiente") as WorldEnvironment).environment
		# Reflexo do céu em baixa: calcular em alta sem GPU leva minutos.
		amb.sky.radiance_size = Sky.RADIANCE_SIZE_32
		for nome in sem:
			match nome:
				"sombra": (pista.get_node("Sol") as DirectionalLight3D).shadow_enabled = false
				"nevoa": amb.volumetric_fog_enabled = false
				"ssr": amb.ssr_enabled = false
				"ssao": amb.ssao_enabled = false
				_: (pista.get_node(nome) as Node3D).hide()
		var caminhao := pista.get_node("Caminhao") as Caminhao
		caminhao.jogador = false
		pista.call("_ir_para", int(c[1]))
		var camera := pista.get_node("Camera") as CameraJogo
		if c.size() > 6:
			caminhao.sujeira = float(c[6])
			caminhao.molhado = float(c[6])
		if c.size() > 7:
			caminhao.transmissao.quatro_por_quatro = true
			caminhao.transmissao.bloqueio = true
			caminhao.cmd_acelerar = 0.8
			RenderingServer.render_loop_enabled = false
			for k in int(float(c[7]) * 120.0):
				await get_tree().physics_frame
		camera.set("_giro", caminhao.global_rotation.y + deg_to_rad(float(c[3])))
		camera.set("_inclina", deg_to_rad(float(c[4])))
		camera.set("_parado", -100.0)
		if c[5] == "cab":
			camera.cabine = true
		else:
			camera.set("_distancia", float(c[5]))
			camera.set("_dist_real", float(c[5]))
		if c.size() > 8:
			(pista.get_node("Debug") as PainelDebug).mostrar(true)
		await _foto("%s/%s.png" % [pasta, c[0]], 60)
		pista.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _foto(arquivo: String, quadros: int) -> void:
	# Simula sem desenhar e só desenha os últimos quadros: sem GPU cada um custa segundos.
	# Precisa de --fixed-fps 60. Partículas só avançam em quadro desenhado (ATOLEIRO_QUADROS maior).
	RenderingServer.render_loop_enabled = false
	for k in quadros:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	var finais := int(OS.get_environment("ATOLEIRO_QUADROS")) if OS.has_environment("ATOLEIRO_QUADROS") else 3
	for k in finais:
		await RenderingServer.frame_post_draw
		print("quadro ", Time.get_ticks_msec())
		if OS.has_environment("ATOLEIRO_TEMPO"):
			print("quadro %d em %d ms" % [k, Time.get_ticks_msec()])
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
