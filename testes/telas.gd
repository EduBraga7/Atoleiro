extends Node
## Fotografa as telas da carreira. Com "3d" desenha o mundo atrás (lento sem GPU).
##   godot --path . --fixed-fps 10 res://testes/telas.tscn -- pasta [3d] tela ...
## telas: inicio, quadro, quadro_cheio, quadro_cidade, andamento, oficina, oficina_conserto, oficina_veiculos, bomba, mapa, mapa_frota,
##   apoio, carcaca, achado, socorro, cabo, noite, estrada, convite, recibo, recibo_ruim, resgate, tombado, ajuda, pausa, menu, menu_novo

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


## Carreira já andada: dinheiro, serviços feitos, frota, achados e pedaços do mapa abertos.
func _andada() -> void:
	Carreira.dinheiro = 11850
	Carreira.feitas = {"cafe": 3, "vet": 1, "telhas": 2, "feira": 1, "remedio": 1, "gerador": 1, "toras": 1, "racao": 1, "leiteiro": 1}
	Carreira.por_pecas(4)
	for id: String in ["boiadeiro", "carrapato"]:
		Carreira.ganhar_veiculo(id, 40.0)
	Carreira.melhorias = ["pneu", "motor"]


func _preparar(tela: String) -> void:
	if tela not in ["quadro", "inicio", "ajuda", "pausa", "resgate", "tombado"]:
		_andada()
	if tela in ["apoio", "carcaca", "achado", "cabo"]:
		Carreira.dirigir("mutuca")
		Carreira.por_no_galao(20.0)
	_mundo = (load("res://cenas/serra.tscn") as PackedScene).instantiate() as Node3D
	(_mundo.get_node("Ambiente") as WorldEnvironment).environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	add_child(_mundo)
	_j = _mundo.get("_jornada")
	var c := _j.caminhao()
	c.jogador = false
	await _passar(3)
	match tela:
		"inicio":
			pass
		"noite":
			_j.aceitar("gerador", 0)
			_por(c, _j.destino() + Vector2(-9, -9))
			c.sujeira = 0.6
			await _passar(20)
		"quadro", "quadro_cheio":
			_j._abrir(TelaQuadro.new(_j, "cooperativa"))
		"quadro_cidade":
			_j._abrir(TelaQuadro.new(_j, "cidade"))
		"oficina", "oficina_conserto", "oficina_veiculos":
			c.avaria = 0.37
			var t := TelaOficina.new(_j, "oficina")
			_j._abrir(t)
			if tela != "oficina":
				await _passar(2)
				t.ir_para(1 if tela == "oficina_conserto" else 2)
		"bomba":
			_j._abrir(TelaBomba.new(_j, "vereda"))
		"andamento":
			_j.aceitar("telhas", 0)
			_j._abrir(TelaQuadro.new(_j, "cooperativa"))
		"mapa", "mapa_frota":
			for p: Vector2 in [Vector2(-270, 420), Vector2(-617, 240), Vector2(110, 140), Vector2(-150, -340), Vector2(330, 250), Vector2(50, 600)]:
				_j.exploracao.call("_marcar", p, 260.0)
			_j.aceitar("telhas", 0)
			_por(c, _j.onde_fica("bomba_vila") + Vector2(-60, 30))
			await _passar(10)
			if tela == "mapa":
				_j.abrir_mapa()
			else:
				_j.abrir_frota()
		"estrada":
			_j.aceitar("cafe", 0)
			_por(c, Vector2(-540, 560))
			Carreira.dano = 0.12
		"socorro", "cabo":
			_j.aceitar("vet", 0)
			var v := _j.socorrido()
			var frente := -v.global_basis.z
			c.reposicionar(v.global_transform.translated(frente * 13.0 + Vector3.UP * 0.4))
			await _passar(6)
			if tela == "cabo":
				c.alternar_sapata()
				c.guincho.prender_em(v, true)
			(_mundo.get_node("Camera") as CameraJogo).encaixar()
			await _passar(6)
		"apoio", "carcaca":
			var outro: Caminhao = _j.comboio.frota["tropeiro"]
			if tela == "carcaca":
				outro = _j.comboio.outros["c_olaria"]
			else:
				outro.avaria = 0.6
				outro.transmissao.combustivel = 4.0
			_j._abrir(TelaApoio.new(_j, outro))
		"achado":
			_j._abrir(TelaAchado.new(_j, _j.exploracao.abrir("e_norte")))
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
