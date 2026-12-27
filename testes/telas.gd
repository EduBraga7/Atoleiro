extends Node
## Fotografa as telas da carreira. Com "3d" desenha o mundo atrás (lento sem GPU).
##   godot --path . --fixed-fps 10 res://testes/telas.tscn -- pasta [3d] tela ...
## telas: fretes, fretes_mutuca, oficina, veiculos, patio, bomba, andamento, mapa, resgate, quadro_cheio, noite, recibo, recibo_ruim, estrada, convite, tombado, ajuda, pausa, menu, menu_novo

var _mundo: Node3D
var _j: Jornada


func _ready() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	Engine.max_physics_steps_per_frame = 60
	var args := Array(OS.get_cmdline_user_args())
	var pasta: String = args.pop_front()
	var mundo_3d := args.has("3d")
	args.erase("3d")
	Carreira.arquivo = "user://telas_%d.json" % OS.get_process_id()
	for tela: String in args:
		# O preparo corre sem desenhar o mundo: sem GPU cada quadro custa segundos.
		get_viewport().disable_3d = true
		Carreira.apagar()
		Carreira.nova()
		if tela.begins_with("menu"):
			if tela == "menu_novo":
				Carreira.salvar()
			_mundo = (load("res://cenas/menu.tscn") as PackedScene).instantiate()
			(_mundo.get_node("Pista/Ambiente") as WorldEnvironment).environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
			add_child(_mundo)
			await _passar(3)
			if tela == "menu_novo":
				_mundo.call("_nova")
		else:
			await _preparar(tela)
		await _passar(4)
		get_viewport().disable_3d = not mundo_3d
		await _passar(4)
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, tela])
		print("foto %s (%d s)" % [tela, Time.get_ticks_msec() / 1000])
		get_tree().paused = false
		_mundo.queue_free()
		await get_tree().process_frame
	Carreira.apagar()
	Carreira.desativar()
	# Os sons do mapa levam alguns quadros para parar.
	await _passar(6)
	get_tree().quit()


func _passar(quadros: int) -> void:
	for i in quadros:
		await RenderingServer.frame_post_draw


func _preparar(tela: String) -> void:
	if tela in ["oficina", "veiculos", "bomba", "fretes_mutuca"]:
		Carreira.dinheiro = 3650
		Carreira.feitas = {"cafe": 1}
		Carreira.melhorias = ["pneu"]
	if tela in ["andamento", "recibo", "recibo_ruim", "estrada", "convite", "mapa"]:
		Carreira.feitas = {"cafe": 1}
	if tela in ["quadro_cheio", "noite"]:
		Carreira.feitas = {"cafe": 1, "telhas": 1}
		Carreira.melhorias = ["pneu", "motor", "guincho"]
	_mundo = (load("res://cenas/serra.tscn") as PackedScene).instantiate() as Node3D
	(_mundo.get_node("Ambiente") as WorldEnvironment).environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	add_child(_mundo)
	_j = _mundo.get("_jornada")
	var c := _j.caminhao()
	c.jogador = false
	await _passar(3)
	match tela:
		"noite":
			_j.aceitar("gerador", 0)
			_por(c, _j.destino() + Vector2(-9, -9))
			c.sujeira = 0.6
			await _passar(20)
		"fretes", "quadro_cheio":
			_j._abrir(TelaCooperativa.new(_j))
		"fretes_mutuca":
			Carreira.comprar_veiculo("mutuca")
			_j._abrir(TelaCooperativa.new(_j))
		"oficina", "veiculos":
			var t := TelaOficina.new(_j)
			_j._abrir(t)
			if tela == "veiculos":
				await _passar(2)
				t.ir_para(1)
		"patio":
			var cam := _mundo.get_node("Camera") as CameraJogo
			cam.set_process(false)
			cam.global_position = Vector3(-157.5, c.global_position.y + 1.7, 179.5)
			cam.look_at(Vector3(-155.1, c.global_position.y + 1.3, 187.8))
		"bomba":
			_j._abrir(TelaBomba.new(_j, "vereda"))
		"andamento":
			_j.aceitar("telhas", 0)
			_j._abrir(TelaCooperativa.new(_j))
		"mapa":
			_j.aceitar("cafe", 0)
			_por(c, Vector2(-150, 40))
			await _passar(10)
			_j.abrir_mapa()
		"estrada":
			_j.aceitar("cafe", 0)
			_por(c, Vector2(-158, 20))
			Carreira.dano = 0.12
		"resgate", "tombado":
			_j.aceitar("cafe", 0)
			c.reposicionar(c.global_transform.rotated_local(Vector3.BACK, 1.5).translated(Vector3.UP * 1.4))
			await _passar(10)
			if tela == "resgate":
				_j.abrir_resgate()
		"recibo", "recibo_ruim", "convite":
			_j.aceitar("cafe" if tela != "recibo_ruim" else "telhas", 0)
			_por(c, _j.destino())
			await _passar(10)
			if tela == "recibo_ruim":
				Carreira.dano = 0.34
				Carreira.resgates = 260
			if tela != "convite":
				_j._abrir(TelaRecibo.new(_j, _j.entregar()))
				await _passar(6)
		"ajuda":
			(_mundo.get_node("Hud") as Hud).set("_mostra_ajuda", true)
		"pausa":
			(_mundo.get_node("Pausa") as Node).call("abrir")


func _por(c: Caminhao, p: Vector2) -> void:
	var t := _mundo.get_node("Terreno") as Terreno
	var alvo := Estradas.adiante(_j.estradas.caminho(p, _j.destino(), _j.trechos(Carreira.atual, 0)), p, 12.0)
	c.reposicionar(Transform3D(Basis(Vector3.UP, atan2(p.x - alvo.x, p.y - alvo.y)), Vector3(p.x, t.altura(p.x, p.y) + 0.15, p.y)))
	(_mundo.get_node("Camera") as CameraJogo).encaixar()
