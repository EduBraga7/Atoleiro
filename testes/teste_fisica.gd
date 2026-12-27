extends Node
## Testes de física sem janela. Rode todos ou só alguns:
##   godot --headless --fixed-fps 120 --path . res://testes/teste_fisica.tscn [-- [--veiculo=mutuca] nome ...]

var _casos := ["parado", "arrancada", "frenagem", "curva", "ladeira", "lama_rasa_4x2", "lama_funda_4x2",
	"lama_funda_4x4", "lama_funda_afobado", "pedras", "subida", "paredao_4x2", "paredao_4x4", "vau_fundo",
	"tombar", "volta", "sulco",
	"guincho_atolado", "guincho_paredao", "guincho_limites", "reboque", "sapata", "carga_peso", "carga_toras", "carga_gerador", "carga_estrada", "carga_lama",
	"avaria_cintas", "avaria_irregular", "avaria_batida", "motorista"]
var _falhas := 0
var _mapa := "res://assets/terreno/pista"
var _mundo: Node3D
var _terreno: Terreno
var _c: Caminhao
var _dados: Dictionary


func _ready() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	_dados = JSON.parse_string(FileAccess.get_file_as_string(_mapa + "/pista.json"))
	var pedidos := Array(OS.get_cmdline_user_args())
	_rastro = pedidos.has("--rastro")
	pedidos.erase("--rastro")
	for p: String in pedidos.duplicate():
		if p.begins_with("--veiculo="):
			Config.vestir(p.trim_prefix("--veiculo="))
			pedidos.erase(p)
	for caso: String in (pedidos if not pedidos.is_empty() else _casos):
		_mundo = Node3D.new()
		add_child(_mundo)
		_terreno = Terreno.new()
		_terreno.pasta = _mapa
		_mundo.add_child(_terreno)
		var pedras := Pedras.new()
		_mundo.add_child(pedras)
		pedras.criar(_dados["pedras"])
		_c = (load("res://cenas/caminhao.tscn") as PackedScene).instantiate()
		_c.jogador = false
		_mundo.add_child(_c)
		var ancoras := Ancoragens.new()
		_mundo.add_child(ancoras)
		ancoras.criar(_dados["ancoras"])
		_c.guincho.amarras.somar(ancoras.pontos, Ancoragens.RAIO, false)
		Arvores.ligar_guincho(_c.guincho.amarras, _dados["arvores"])
		if _dados.has("construcoes"):
			var casas := Construcoes.new()
			_mundo.add_child(casas)
			casas.criar(_dados)
			var mata := Arvores.new()
			_mundo.add_child(mata)
			mata.criar(_dados["arvores"])
		_c.avisou.connect(func(t: String) -> void: print("       aviso: " + t))
		await get_tree().physics_frame
		# "via:serra" chama _t_via("serra").
		var partes := caso.split(":")
		if partes.size() > 1:
			await call("_t_" + partes[0], partes[1])
		else:
			await call("_t_" + caso)
		_mundo.queue_free()
		await get_tree().process_frame
	print("FALHAS: %d" % _falhas)
	get_tree().quit(1 if _falhas > 0 else 0)


func _conferir(ok: bool, texto: String) -> void:
	print(("ok     " if ok else "FALHA  ") + texto)
	if not ok:
		_falhas += 1


func _ir(ponto: int) -> void:
	var p: Dictionary = _dados["pontos"][ponto]
	_por(p["x"], p["z"], p["rumo"])


func _por(x: float, z: float, rumo: float) -> void:
	var h := _terreno.altura(x, z)
	_c.reposicionar(Transform3D(Basis(Vector3.UP, deg_to_rad(rumo)), Vector3(x, h + 0.15, z)))


func _esperar(s: float) -> void:
	for i in int(s * 120.0):
		await get_tree().physics_frame


## Dirige por uma lista de pontos. Devolve o tempo, ou -1 se empacou ou estourou o limite.
var _rastro := false
## Tira o pé na curva fechada, como motorista de verdade.
var _manso := false


func _seguir(alvos: Array, limite: float, kmh: float, gas_max := 1.0) -> float:
	var t := 0.0
	var parado := 0.0
	for alvo: Vector2 in alvos:
		while true:
			var p := _c.global_transform.affine_inverse() * Vector3(alvo.x, _c.global_position.y, alvo.y)
			# Passou ao lado do ponto: segue para o próximo em vez de dar a volta.
			if Vector2(p.x, p.z).length() < (9.0 if _manso and p.z > -1.0 else 4.0):
				break
			_c.cmd_volante = clampf(atan2(p.x, -p.z) * 2.2, -1.0, 1.0)
			var falta := kmh * (clampf(1.35 - absf(atan2(p.x, -p.z)) * 1.5, 0.45, 1.0) if _manso else 1.0) - _c.velocidade_kmh()
			_c.cmd_acelerar = clampf(falta * 0.2, 0.0, gas_max)
			_c.cmd_frear = clampf(-falta * 0.08 - 0.1, 0.0, 1.0) if _c.velocidade > 1.0 else 0.0
			await get_tree().physics_frame
			t += 1.0 / 120.0
			if _rastro and fmod(t, 1.0) < 1.0 / 120.0:
				var tr := _c.transmissao
				print("       %4.0fs %5.1f km/h m%s %4d rpm emb %4d | %s" % [t, _c.velocidade_kmh(), tr.texto_marcha(), tr.rpm,
					tr.torque_embreagem, " ".join(_c.rodas.map(func(r: Roda) -> String: return "%s %.0fkN s%.1f a%.2f f%.0f" % [
					r.piso.nome() if r.no_chao else "ar", r.carga / 1000, r.escorrega_long, r.afundamento, r.forca_long / 1000]))])
			parado = parado + 1.0 / 120.0 if absf(_c.velocidade) < 0.15 else 0.0
			if parado > 9.0 or t > limite or _c.global_basis.y.y < 0.3:
				return -1.0
	_c.cmd_volante = 0.0
	return t


func _t_parado() -> void:
	_ir(0)
	await _esperar(4.0)
	var p := _c.global_position
	var maior := 0.0
	for i in 240:
		await get_tree().physics_frame
		maior = maxf(maior, _c.linear_velocity.length() + _c.angular_velocity.length())
	_conferir(maior < 0.02, "parado não treme (%.4f)" % maior)
	_conferir(p.distance_to(_c.global_position) < 0.01, "parado não escorre")
	var soma := 0.0
	for r in _c.rodas:
		soma += r.carga
	_conferir(absf(soma - _c.mass * 9.81) < 900.0, "molas seguram o peso (%.1f de %.1f kN)" % [soma / 1000, _c.mass * 0.00981])
	print("       compressão: %s  altura %.3f" % [_c.rodas.map(func(r: Roda) -> String: return "%.2f" % r.compressao),
		p.y - _terreno.altura(p.x, p.z)])


func _t_arrancada() -> void:
	_por(-20, 95.3, -90)
	await _esperar(1.5)
	var t := 0.0
	var marcas := {}
	_c.cmd_acelerar = 1.0
	var x0 := _c.global_position.x
	while t < 14.0 and _c.global_position.x < 62.0:
		await get_tree().physics_frame
		t += 1.0 / 120.0
		if _rastro and fmod(t, 0.5) < 1.0 / 120.0:
			var tr := _c.transmissao
			print("       %4.1fs %5.1f km/h m%s %4d rpm emb %4d freio %.1f  pos %s long %s normal_x %.0f lat %s" % [t, _c.velocidade_kmh(), tr.texto_marcha(), tr.rpm, tr.torque_embreagem, _c._pressao_freio, _c.global_position,
				_c.rodas.map(func(r: Roda) -> int: return int(r.forca_long)), _c.rodas.reduce(func(a: float, r: Roda) -> float: return a + r.normal.x * r.carga, 0.0),
				_c.rodas.map(func(r: Roda) -> int: return int(r.forca_lat))])
		for v: int in [10, 20, 30, 40, 50]:
			if not marcas.has(v) and _c.velocidade_kmh() >= v:
				marcas[v] = "%.1fs/%s" % [t, _c.transmissao.texto_marcha()]
	print("       km/h: %s em %.0f m" % [marcas, _c.global_position.x - x0])
	_conferir(marcas.has(30), "chega a 30 km/h")


func _t_frenagem() -> void:
	_por(-20, 95.3, -90)
	await _esperar(1.0)
	_c.cmd_acelerar = 1.0
	while _c.velocidade_kmh() < 38.0 and _c.global_position.x < 45.0:
		await get_tree().physics_frame
	var v := _c.velocidade
	var p := _c.global_position
	_c.cmd_acelerar = 0.0
	_c.cmd_frear = 1.0
	var bico := 0.0
	while _c.velocidade > 0.75:
		await get_tree().physics_frame
		bico = minf(bico, rad_to_deg(_c.global_basis.get_euler().x))
	var d := _c.global_position.distance_to(p)
	_conferir(d > v * v / 22.0 and d < v * v / 6.0, "freia de %.0f km/h em %.1f m, mergulho %.1f°" % [v * 3.6, d, bico])


func _t_curva() -> void:
	_por(-20, 95.3, -90)
	await _esperar(1.0)
	_c.cmd_acelerar = 0.8
	while _c.velocidade_kmh() < 32.0 and _c.global_position.x < 40.0:
		await get_tree().physics_frame
	_c.cmd_acelerar = 0.15
	_c.cmd_volante = 1.0
	var rola := 0.0
	var lat := 0.0
	for i in 200:
		await get_tree().physics_frame
		rola = maxf(rola, absf(rad_to_deg(_c.global_basis.get_euler().z)))
		lat = maxf(lat, absf(_c.angular_velocity.y * _c.velocidade))
	_conferir(rola > 1.5 and rola < 14.0, "curva fechada a 32 km/h inclina %.1f° (%.1f m/s2)" % [rola, lat])


func _t_ladeira() -> void:
	_por(-40, -86, 60)
	await _esperar(3.0)
	var p := _c.global_position
	await _esperar(3.0)
	_conferir(p.distance_to(_c.global_position) < 0.05, "segura parado na subida (%.3f m)" % p.distance_to(_c.global_position))


func _config(q: bool, b: bool, r: bool) -> void:
	_c.transmissao.quatro_por_quatro = q
	_c.transmissao.bloqueio = b
	_c.transmissao.reduzida = r


func _fundo() -> float:
	var m := 0.0
	for r in _c.rodas:
		m = maxf(m, r.afundamento)
	return m


func _t_lama_rasa_4x2() -> void:
	_ir(1)
	_config(false, false, false)
	await _esperar(1.0)
	var t := await _seguir([Vector2(103, 32), Vector2(102, 18), Vector2(100.5, 3), Vector2(97, -10)], 40, 18)
	_conferir(t > 0.0, "lama rasa em 4x2 passa (%.1f s)" % t)


const FUNDA := [Vector2(88, -28), Vector2(80, -40), Vector2(69, -50), Vector2(58, -58), Vector2(46, -65), Vector2(34, -71)]


func _t_lama_funda_4x2() -> void:
	_ir(2)
	_config(false, false, false)
	await _esperar(1.0)
	var t := await _seguir(FUNDA, 60, 14)
	# Trator de roda alta e quase sem peso por palmo de pneu passa até assim.
	_conferir(t < 0.0 or _sem_carroceria(), "lama funda em 4x2 atola (%.1f s, fundo %.0f cm)" % [t, _fundo() * 100])


func _t_lama_funda_4x4() -> void:
	_ir(2)
	_config(true, true, true)
	await _esperar(1.0)
	var t := await _seguir(FUNDA, 90, 8, 0.6)
	_conferir(t > 0.0, "lama funda em 4x4+bloqueio+reduzida, leve, passa (%.1f s, fundo %.0f cm)" % [t, _fundo() * 100])


func _t_lama_funda_afobado() -> void:
	# Parar no meio e enfiar o pé: tem que cavar.
	_ir(2)
	_config(true, false, false)
	await _seguir([FUNDA[0], FUNDA[1], FUNDA[2]], 30, 12)
	_c.cmd_acelerar = 0.0
	_c.cmd_freio_mao = true
	await _esperar(2.0)
	_c.cmd_freio_mao = false
	var antes := _fundo()
	_c.cmd_acelerar = 1.0
	var p := _c.global_position
	await _esperar(6.0)
	print("       andou %.1f m, afundou de %.0f para %.0f cm" % [p.distance_to(_c.global_position), antes * 100, _fundo() * 100])
	_conferir(_fundo() > antes + 0.02 or p.distance_to(_c.global_position) > 8.0, "patinar cava")


func _t_pedras() -> void:
	_ir(3)
	_config(true, true, true)
	await _esperar(1.0)
	var t := await _seguir([Vector2(12, -81), Vector2(0, -85), Vector2(-14, -89.5)], 90, 6, 0.7)
	_conferir(t > 0.0, "passa nas pedras com 4x4 e reduzida (%.1f s)" % t)


func _t_subida() -> void:
	_ir(4)
	_config(true, false, false)
	await _esperar(1.0)
	var t := await _seguir([Vector2(-28, -90), Vector2(-46, -80), Vector2(-54, -62), Vector2(-54, -48)], 60, 25)
	_conferir(t > 0.0, "subida longa em 4x4 (%.1f s)" % t)


func _t_paredao_4x2() -> void:
	_ir(8)
	_config(false, false, false)
	await _esperar(1.0)
	var t := await _seguir([Vector2(-14, -18), Vector2(-24.5, -29), Vector2(-36, -40), Vector2(-46, -47)], 40, 12)
	print("       paredão em 4x2: %s (%.1f s)" % ["subiu" if t > 0 else "não subiu", t])


func _t_paredao_4x4() -> void:
	_ir(8)
	_config(true, true, true)
	await _esperar(1.0)
	var t := await _seguir([Vector2(-14, -18), Vector2(-24.5, -29), Vector2(-36, -40), Vector2(-46, -47)], 60, 8)
	_conferir(t > 0.0, "paredão em 4x4 e reduzida (%.1f s)" % t)


func _t_vau_fundo() -> void:
	_ir(5)
	_config(true, false, false)
	await _esperar(1.0)
	var t := await _seguir([Vector2(-74, 5), Vector2(-88, 7), Vector2(-101, 11), Vector2(-112, 24)], 40, 12)
	_conferir(t > 0.0, "atravessa o vau fundo (%.1f s)" % t)


func _t_tombar() -> void:
	var a := await _inclinar()
	_conferir(a > 30.0 and a < 50.0, "tomba com %.0f° de inclinação lateral" % a)
	# Assim que ele deita, volta a gravidade e zera o embalo: a mesa inclinada o faria descer o
	# pasto derrapando e capotar de volta, e aqui só interessa se ele fica deitado.
	for i in 600:
		await get_tree().physics_frame
		if absf(_c.global_basis.x.y) > 0.9:
			break
	PhysicsServer3D.area_set_param(_c.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3.DOWN)
	_c.linear_velocity = Vector3.ZERO
	_c.angular_velocity = Vector3.ZERO
	Config.recarregar()
	await _esperar(2.0)
	_conferir(_c.global_basis.y.y < 0.6, "tombado fica tombado (%.2f)" % _c.global_basis.y.y)
	_c.desvirar()
	await _esperar(2.0)
	_conferir(_c.global_basis.y.dot(_terreno.normal(_c.global_position.x, _c.global_position.z)) > 0.9, "desvirar põe de pé (%.2f em %s)" % [_c.global_basis.y.y, _c.global_position])


## Mesa inclinável: gira a gravidade devagar até o caminhão sair do lugar e devolve o ângulo.
## Aderência alta para medir o ponto de tombar, não o de escorregar.
func _inclinar() -> float:
	Config.definir("roda", "aderencia", 3.0)
	_ir(0)
	_c.cmd_freio_mao = true
	await _esperar(2.0)
	var espaco := _c.get_world_3d().space
	var rolagem := _c.global_basis.get_euler().z
	var lado := _c.global_basis.x
	var a := 0.0
	while a < 70.0 and absf(_c.global_basis.get_euler().z - rolagem) < deg_to_rad(28.0):
		a += 5.0 / 120.0
		PhysicsServer3D.area_set_param(espaco, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR,
			Vector3.DOWN * cos(deg_to_rad(a)) + lado * sin(deg_to_rad(a)))
		await get_tree().physics_frame
	return a


func _normalizar() -> void:
	PhysicsServer3D.area_set_param(_c.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3.DOWN)
	Config.recarregar()


func _t_volta() -> void:
	_por(30, 96.5, -90)
	_config(true, true, false)
	var rota := [Vector2(62, 96), Vector2(92, 84), Vector2(104, 58), Vector2(103, 32), Vector2(101, 8), Vector2(94, -18)]
	rota.append_array(FUNDA)
	rota.append_array([Vector2(14, -80), Vector2(-10, -88), Vector2(-28, -90), Vector2(-46, -80), Vector2(-54, -62),
		Vector2(-54, -48), Vector2(-54, -34), Vector2(-56, -14), Vector2(-62, 0), Vector2(-74, 5), Vector2(-88, 7),
		Vector2(-101, 11), Vector2(-113, 24), Vector2(-112, 48), Vector2(-103, 62), Vector2(-88, 67), Vector2(-74, 72),
		Vector2(-52, 84), Vector2(-28, 93), Vector2(0, 96)])
	_c.transmissao.encher_tanque()
	var cheio := _c.transmissao.combustivel
	var t := await _seguir(rota, 300, 14)
	_conferir(t > 0.0, "volta completa em 4x4 (%.0f s) %s" % [t, _c.global_position])
	print("       diesel gasto: %.1f L" % (cheio - _c.transmissao.combustivel))


func _t_sulco() -> void:
	# Passa uma vez, mede o rastro, passa de novo: tem que ficar e tem que piorar.
	var fundos: Array[float] = []
	var leve := 1.0
	for vez in 3:
		_ir(1)
		_config(true, true, false)
		await _esperar(1.0)
		await _seguir([Vector2(103, 32), Vector2(102, 18), Vector2(100.5, 3)], 40, 14)
		var maior := 0.0
		var centro := 0.0
		if vez == 0:
			# Quem pesa pouco marca pouco.
			leve = clampf(_c.mass / 1750.0, 0.6, 1.0)
		for k in 60:
			var x := 98.0 + k * 0.125
			maior = maxf(maior, _terreno.sulcos.fundo(x, 16.0))
			centro = minf(centro, _terreno.sulcos.fundo(x, 16.0))
		fundos.append(maior)
		if vez == 0:
			_conferir(centro < -0.005 * leve, "barro sobe na beira do sulco (%.1f cm)" % (-centro * 100))
	_conferir(fundos[0] > 0.04 * leve, "sulco fica no chão (%.0f cm)" % (fundos[0] * 100))
	_conferir(fundos[2] > fundos[0] * 1.02, "cada passagem piora: %s cm" % [fundos.map(func(f: float) -> String: return "%.1f" % (f * 100))])
	_terreno.sulcos.alisar()
	_conferir(_terreno.sulcos.fundo(102, 16) == 0.0, "alisar limpa o chão")


func _ancora(x: float, z: float) -> int:
	for i in (_dados["ancoras"] as Array).size():
		var a: Array = _dados["ancoras"][i]
		if Vector2(a[0] - x, a[2] - z).length() < 2.0:
			return i
	return -1


func _puxar(segundos: float, perto: float) -> float:
	var t := 0.0
	var g := _c.guincho
	g.comando = 1.0
	while t < segundos and g.preso and g.distancia > perto:
		await get_tree().physics_frame
		t += 1.0 / 120.0
		if _rastro and fmod(t, 1.0) < 1.0 / 120.0:
			print("       %3.0fs dist %.1f cabo %.1f tensão %.0f kN vel %.2f m/s fundo %.0f cm" % [t, g.distancia, g.comprimento, g.tensao / 1000, _c.velocidade, _fundo() * 100])
	g.comando = 0.0
	return t


func _t_guincho_atolado() -> void:
	# Atola em 4x2 no meio do atoleiro; sem ajuda das rodas, só o cabo tem que tirar.
	_ir(2)
	_config(false, false, false)
	await _esperar(1.0)
	await _seguir(FUNDA, 60, 14)
	_c.cmd_acelerar = 1.0
	await _esperar(4.0)
	_c.cmd_acelerar = 0.0
	_c.cmd_volante = 0.0
	await _esperar(1.0)
	var fundo := _fundo()
	var g := _c.guincho
	var i := _ancora(55.2, -53.3)
	_conferir(g.prender(i), "atolado a %.0f cm, cabo prende a %.1f m" % [fundo * 100, g.distancia])
	var p := _c.global_position
	var t := await _puxar(60.0, 3.5)
	_conferir(p.distance_to(_c.global_position) > 4.0, "guincho tira do atoleiro (%.1f m em %.0f s)" % [p.distance_to(_c.global_position), t])
	g.soltar()


func _t_guincho_paredao() -> void:
	# O paredão não sobe em 4x2. Com o cabo na ancoragem do alto, sobe.
	_ir(8)
	_config(false, false, true)
	await _esperar(1.0)
	await _seguir([Vector2(-14, -18), Vector2(-24.5, -29)], 14, 6)
	var g := _c.guincho
	var alto := _ancora(-28.3, -38.7)
	_conferir(g.prender(alto), "alcança a ancoragem do alto (%.1f m)" % g.distancia)
	var y := _c.global_position.y
	var t := await _puxar(90.0, 6.0)
	_conferir(_c.global_position.y > y + 3.0, "sobe %.1f m puxado pelo cabo em %.0f s" % [_c.global_position.y - y, t])
	# Parado no cabo, o freio do tambor segura o caminhão pendurado.
	var p := _c.global_position
	if _rastro:
		for i in 6:
			await _esperar(0.5)
			print("       desceu %s, tensão %.1f kN, dist %.2f cabo %.2f, rumo %.1f" % [_c.global_position - p, g.tensao / 1000.0, g.distancia, g.comprimento, _c.global_rotation_degrees.y])
	await _esperar(3.0)
	_conferir(_c.global_position.y > p.y - 0.3, "tambor segura na rampa (%.2f m)" % (_c.global_position.y - p.y))


func _t_guincho_limites() -> void:
	_ir(2)
	await _esperar(1.0)
	var g := _c.guincho
	var i := _ancora(78.0, -50.4)
	_conferir(g.prender(i), "prende (%.1f m)" % g.distancia)
	# Freio de mão contra o cabo: a força para no limite, sem explodir.
	Config.definir("roda", "aderencia", 6.0)
	_c.cmd_freio_mao = true
	var maior := 0.0
	g.comando = 1.0
	for k in 1200:
		await get_tree().physics_frame
		maior = maxf(maior, g.tensao)
	_conferir(maior > minf(30000.0, _c.mass * 7.0) and maior <= g.forca_max() * 1.31, "força do cabo respeita o limite (%.0f kN)" % (maior / 1000))
	Config.recarregar()
	g.comando = 0.0
	_c.cmd_freio_mao = false
	# Acelerar contra o cabo esticado: segura.
	await _esperar(1.0)
	_c.cmd_frear = 1.0
	await _esperar(5.0)
	_conferir(g.distancia < g.comprimento + 0.6, "ré com cabo preso não passa do comprimento (%.1f de %.1f m)" % [g.distancia, g.comprimento])
	_c.cmd_frear = 0.0
	_ir(0)
	await _esperar(0.1)
	_conferir(not g.preso, "reposicionar solta o cabo")


## O apoio em cena: o Tropeiro carregado atolou em 4x2; este veículo para no firme, prende nele e puxa.
func _t_reboque() -> void:
	var socorro := _c
	_ir(1)
	await _esperar(1.0)
	var atolado := (load("res://cenas/caminhao.tscn") as PackedScene).instantiate() as Caminhao
	atolado.jogador = false
	atolado.ficha = Ficha.new("tropeiro")
	_mundo.add_child(atolado)
	_c = atolado
	_ir(2)
	_config(false, false, false)
	atolado.carroceria.carregar("sacas")
	await _esperar(1.0)
	await _seguir([FUNDA[0], FUNDA[1], FUNDA[2]], 30, 14)
	atolado.cmd_acelerar = 1.0
	await _esperar(3.0)
	atolado.cmd_acelerar = 0.0
	atolado.cmd_volante = 0.0
	_c = socorro
	# De volta à margem firme por onde ele entrou, a uns 16 m, de frente para ele.
	var alvo := Vector2(atolado.global_position.x, atolado.global_position.z)
	var firme := Vector2(93, -20)
	var rumo := atan2(firme.x - alvo.x, firme.y - alvo.y)
	socorro.reposicionar(Transform3D(Basis(Vector3.UP, rumo), Vector3(firme.x, _terreno.altura(firme.x, firme.y) + 0.1, firme.y)))
	await _esperar(1.0)
	socorro.cmd_freio_mao = true
	if socorro.forca_sapata() > 0.0:
		socorro.alternar_sapata()
	var preso := socorro.guincho.prender_em(atolado, false)
	var aqui := socorro.global_position
	var la := atolado.global_position
	var maior := 0.0
	if preso:
		socorro.guincho.comando = 1.0
		for i in 4800:
			await get_tree().physics_frame
			maior = maxf(maior, socorro.guincho.tensao)
	var saiu := la.distance_to(atolado.global_position)
	# O jipe é pequeno para isso: basta não explodir. Os outros têm de mover o caminhão.
	_conferir(preso and (saiu > 4.0 or socorro.mass < 1500.0), "puxa o Tropeiro carregado: ele andou %.1f m, eu escorreguei %.1f m, cabo a %.0f kN" % [saiu, aqui.distance_to(socorro.global_position), maior / 1000.0])


func _t_sapata() -> void:
	if _c.forca_sapata() <= 0.0:
		return print("       não tem sapata")
	_ir(0)
	await _esperar(1.0)
	_c.alternar_sapata()
	var p := _c.global_position
	for i in 240:
		_c.apply_central_force(_c.global_basis.z * _c.forca_sapata() * 0.8)
		await get_tree().physics_frame
	_conferir(_c.ancorado and p.distance_to(_c.global_position) < 0.5, "sapata segura 80%% da força (%.2f m)" % p.distance_to(_c.global_position))


func _sem_carroceria() -> bool:
	return float(Config.ficha("carga_max")) <= 0.0


func _t_carga_peso() -> void:
	_ir(0)
	if _sem_carroceria():
		_conferir(Carroceria.TIPOS.all(func(t: String) -> bool: return Carroceria.lugares(t).is_empty()), "não leva carga nenhuma")
		return
	await _esperar(1.0)
	var vazio := _c.center_of_mass
	var b := _c.carroceria
	for tipo: String in Carroceria.TIPOS:
		if b.lugares(tipo).is_empty():
			continue
		b.carregar(tipo)
		await _esperar(3.0)
		var soma := 0.0
		for r in _c.rodas:
			soma += r.carga
		_conferir(absf(soma - _c.mass * 9.81) < 2500.0 and _c.center_of_mass.y > vazio.y,
			"%s: %.1f t, CG sobe %.0f cm e recua %.0f cm, molas %s" % [b.nome, _c.mass / 1000, (_c.center_of_mass.y - vazio.y) * 100,
			(_c.center_of_mass.z - vazio.z) * 100, _c.rodas.map(func(r: Roda) -> String: return "%.2f" % r.compressao)])
	b.carregar("")
	_conferir(absf(_c.mass - Config.numero("chassi", "massa")) < 1.0, "esvaziar devolve o peso")


func _t_carga_toras() -> void:
	if Carroceria.lugares("toras").is_empty():
		return print("       não leva toras")
	# Inclina até tombar: tomba antes que vazio, a cinta cede e as toras vão para o chão.
	_c.carroceria.carregar("toras")
	var a := await _inclinar()
	_conferir(a > 30.0 and a < 46.5, "com toras tomba antes: %.0f°" % a)
	await _esperar(1.5)
	_normalizar()
	await _esperar(3.0)
	var b := _c.carroceria
	_conferir(b.presos() == 0, "tombado, a cinta arrebenta")
	_conferir(b.a_bordo() < b.total(), "carga cai: %d de %d a bordo" % [b.a_bordo(), b.total()])
	_c.desvirar()
	await _esperar(3.0)
	b.acionar()
	await _esperar(1.0)
	_conferir(b.presos() > 0, "recolhe %d de %d" % [b.presos(), b.total()])


func _t_carga_gerador() -> void:
	if Carroceria.lugares("gerador").is_empty():
		return print("       não leva gerador")
	_c.carroceria.carregar("gerador")
	var a := await _inclinar()
	_normalizar()
	_conferir(a < 40.0, "gerador alto e pesado: tomba com %.0f°" % a)


func _t_carga_estrada() -> void:
	if _sem_carroceria():
		return
	# Guiando com cuidado a cinta aguenta; solta, a carga anda e pesa por contato.
	_ir(0)
	var b := _c.carroceria
	b.carregar("sacas")
	await _esperar(1.0)
	var t := await _seguir([Vector2(62, 96), Vector2(92, 84), Vector2(104, 58), Vector2(103, 32)], 60, 25)
	_conferir(t > 0.0 and b.presos() == b.total(), "asfalto e lama rasa a 25 km/h: cintas em %.0f%%" % (b.aperto * 100))
	_c.cmd_acelerar = 0.0
	_ir(0)
	b.soltar_cintas()
	await _esperar(2.0)
	var soma := 0.0
	for r in _c.rodas:
		soma += r.carga
	_conferir(b.a_bordo() == b.total() and absf(soma - (_c.mass + b.total() * 240.0) * 9.81) < 3500.0,
		"soltas e paradas ficam a bordo e pesam (%.1f kN)" % (soma / 1000))
	var p := _c.global_position
	await _esperar(2.0)
	_conferir(p.distance_to(_c.global_position) < 0.05, "carga solta não empurra o caminhão parado")
	b.apertar()
	_conferir(b.presos() == b.total(), "apertar amarra de novo onde está")
	# Curva no limite com carga solta: conta quantas escapam, só informativo.
	b.soltar_cintas()
	_c.cmd_acelerar = 1.0
	await _esperar(4.5)
	_c.cmd_volante = 1.0
	await _esperar(3.0)
	print("       curva forte sem cinta: %d a bordo" % b.a_bordo())


func _t_carga_lama() -> void:
	if Carroceria.lugares("telhas").is_empty():
		return print("       não leva telhas")
	# Com 3 t a lama funda cobra mais do que vazio: tem que afundar mais.
	_c.carroceria.carregar("telhas")
	_ir(2)
	_config(true, true, true)
	await _esperar(1.0)
	var maior := 0.0
	var t := 0.0
	_c.cmd_acelerar = 0.6
	while t < 25.0 and _c.global_position.distance_to(Vector3(69, 0, -50)) > 5.0:
		var p := _c.global_transform.affine_inverse() * Vector3(69, 0, -50)
		_c.cmd_volante = clampf(atan2(p.x, -p.z) * 2.0, -1, 1)
		_c.cmd_acelerar = clampf((8.0 - _c.velocidade_kmh()) * 0.2, 0.0, 0.6)
		await get_tree().physics_frame
		t += 1.0 / 120.0
		maior = maxf(maior, _fundo())
	_conferir(maior > 0.24, "3 t de telha afundam mais: %.0f cm em %.0f s, cintas %.0f%%" % [maior * 100, t, _c.carroceria.aperto * 100])


## Não é aprovado/reprovado: tabela para calibrar a lama. Parte parado no meio do atoleiro.
func _t_matriz_lama() -> void:
	for caso: Array in [["4x2", false, false, false], ["4x2+bloq", false, true, false], ["4x4", true, false, false],
			["4x4+bloq", true, true, false], ["4x4+bloq+red", true, true, true]]:
		for pe: float in [0.5, 1.0]:
			_por(80, -40, 50)
			_config(caso[1], caso[2], caso[3])
			await _esperar(2.0)
			var p := _c.global_position
			var pior := 0.0
			for i in 1200:
				_c.cmd_acelerar = pe
				await get_tree().physics_frame
				pior = maxf(pior, _fundo())
			print("       %-13s pé %.2f: anda %5.1f m em 10 s, afunda até %.0f cm" % [caso[0], pe, p.distance_to(_c.global_position), pior * 100])
			_c.cmd_acelerar = 0.0


## Solta, reaperta (L) e recolhe (K) várias vezes, até com o caminhão ainda balançando: mexer no peso não é bater.
func _t_avaria_cintas() -> void:
	var b := _c.carroceria
	_c.desgasta = true
	if _sem_carroceria():
		# Sem carga para amarrar, sobra trocar o peso na mão.
		_ir(0)
		await _esperar(1.0)
		for i in 6:
			_c.call("_pesar")
			await _esperar(0.1)
		_conferir(_c.avaria == 0.0, "refazer o peso não estraga nada")
		return
	for tipo: String in ["sacas", "caixas", "toras", "gerador"]:
		if Carroceria.lugares(tipo).is_empty():
			continue
		_ir(0)
		b.carregar(tipo)
		await _esperar(2.0)
		var sacode := 0.0
		for vez in 6:
			b.soltar_cintas()
			# Empurrão de lado e para cima: a carga sai do lugar e o caminhão balança quando a cinta fecha.
			for v: Carroceria.Volume in b.get("_volumes"):
				v.corpo.linear_velocity += _c.global_basis * Vector3(0.7, 1.0, 0.4 if vez % 2 == 0 else -0.4)
			await _esperar(0.12 * vez)
			b.apertar()
			for i in 90:
				await get_tree().physics_frame
				sacode = maxf(sacode, b.trepidacao)
		_conferir(_c.avaria == 0.0 and b.presos() > 0, "%s: 6 reapertos com a carga solta, avaria %.1f%%" % [b.nome, _c.avaria * 100.0])
		_conferir(sacode < 0.3, "%s: reapertar não sacode a carga (%.2f g)" % [b.nome, sacode])
		b.soltar_cintas()
		for v: Carroceria.Volume in b.get("_volumes"):
			v.corpo.global_position += _c.global_basis.x * 4.0
		await _esperar(1.5)
		sacode = 0.0
		b.acionar()
		for i in 240:
			await get_tree().physics_frame
			sacode = maxf(sacode, b.trepidacao)
		_conferir(_c.avaria == 0.0 and sacode < 0.3 and b.presos() == b.total(), "%s: recolher do chão, avaria %.1f%%, sacode %.2f g" % [b.nome, _c.avaria * 100.0, sacode])
	b.carregar("")


## Lama, sulco, pedra, ladeira, queda nas quatro rodas, sapata e guincho: suspensão trabalha, mecânica não sofre.
func _t_avaria_irregular() -> void:
	_c.desgasta = true
	_ir(1)
	_config(true, true, false)
	await _esperar(1.0)
	await _seguir([Vector2(103, 32), Vector2(102, 18), Vector2(100.5, 3), Vector2(97, -10)], 40, 20)
	_conferir(_c.avaria == 0.0, "lama e sulco a 20 km/h: avaria %.1f%%" % (_c.avaria * 100.0))
	_c.avaria = 0.0
	_ir(4)
	await _esperar(1.0)
	await _seguir([Vector2(-28, -90), Vector2(-46, -80), Vector2(-54, -62), Vector2(-54, -48)], 60, 25)
	_conferir(_c.avaria == 0.0, "subida de terra a 25 km/h: avaria %.1f%%" % (_c.avaria * 100.0))
	_c.avaria = 0.0
	_ir(3)
	_config(true, true, true)
	await _esperar(1.0)
	await _seguir([Vector2(12, -81), Vector2(0, -85), Vector2(-14, -89.5)], 90, 6, 0.7)
	_conferir(_c.avaria == 0.0, "pedras em reduzida: avaria %.1f%%" % (_c.avaria * 100.0))
	_c.avaria = 0.0
	# Uma cabeçada de ponte: cai de meio metro nas quatro rodas.
	_ir(0)
	await _esperar(0.5)
	var t := _c.global_transform
	t.origin.y += 0.5
	_c.reposicionar(t)
	await _esperar(2.0)
	_conferir(_c.avaria == 0.0, "cair de meio metro nas rodas: avaria %.1f%%" % (_c.avaria * 100.0))
	_c.avaria = 0.0
	if _c.forca_sapata() > 0.0:
		_c.alternar_sapata()
	_c.cmd_freio_mao = true
	for i in 6:
		_c.apply_central_impulse(_c.global_basis.z * _c.mass * (1.3 if i % 2 == 0 else -1.3))
		await _esperar(0.4)
	_conferir(_c.avaria == 0.0, "tranco de sapata e guincho: avaria %.1f%%" % (_c.avaria * 100.0))


## Muro de concreto parado; o veículo chega embalado, de frente ou de ré. Devolve a avaria.
func _bater(kmh: float, de_re := false) -> float:
	_por(-20, 95.3, -90)
	await _esperar(1.0)
	_c.avaria = 0.0
	var sentido := 1.0 if de_re else -1.0
	var ponta := 0.0
	for c: Array in _c.ficha.medida("colisoes"):
		ponta = maxf(ponta, float(c[2]) * sentido + float(c[5]) * 0.5)
	var muro := StaticBody3D.new()
	muro.collision_layer = Terreno.CAMADA_OBSTACULO
	var forma := CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	(forma.shape as BoxShape3D).size = Vector3(8.0, 6.0, 1.0)
	muro.add_child(forma)
	_mundo.add_child(muro)
	muro.global_transform = Transform3D(_c.global_basis, _c.global_position + _c.global_basis.z * sentido * (ponta + 1.3))
	# Um fio de pé: sem comando nenhum ele freia sozinho antes de chegar.
	_c.cmd_acelerar = 0.0 if de_re else 0.05
	_c.cmd_frear = 0.06 if de_re else 0.0
	_c.linear_velocity = _c.global_basis.z * sentido * kmh / 3.6
	for r in _c.rodas:
		r.giro = -sentido * kmh / 3.6 / r.raio
	await _esperar(1.0)
	_c.cmd_acelerar = 0.0
	_c.cmd_frear = 0.0
	await _esperar(1.5)
	muro.queue_free()
	await get_tree().physics_frame
	return _c.avaria


func _t_avaria_batida() -> void:
	_c.desgasta = true
	var batidas: Array[float] = []
	_c.bateu.connect(func(forca: float, _onde: Vector3) -> void: batidas.append(forca))
	var danos: Array[float] = []
	for kmh: float in [3.0, 10.0, 20.0, 40.0]:
		danos.append(await _bater(kmh))
	print("       de frente a 3, 10, 20 e 40 km/h: %s, %d sons" % [danos.map(func(d: float) -> String: return "%.1f%%" % (d * 100.0)), batidas.size()])
	_conferir(danos[0] == 0.0, "encostar devagar não estraga")
	_conferir(danos[1] > 0.02 and danos[1] < 0.15, "a 10 km/h estraga pouco (%.1f%%)" % (danos[1] * 100.0))
	# Acima do limiar o dano cresce em linha reta com a força: 40 km/h dói pouco mais que o dobro de 20.
	var razao := danos[3] / maxf(danos[2], 0.001)
	_conferir(danos[2] > danos[1] * 1.7 and razao > 1.7 and razao < 3.2, "proporcional à pancada (40 km/h = %.1f x 20 km/h)" % razao)
	var re := await _bater(20.0, true)
	_conferir(re > 0.0 and re < danos[2] * 0.6, "de ré castiga menos a mecânica (%.1f%%)" % (re * 100.0))
	_c.ficha.vestir(_c.ficha.id, Carreira.melhoria("protetor", "efeitos"))
	var com := await _bater(20.0)
	_conferir(com > 0.0 and com < danos[2] * 0.4, "com peito de aço sobra um terço (%.1f%%)" % (com * 100.0))
	_c.ficha.vestir(_c.ficha.id)
	# Capotar: cai de teto no chão.
	_ir(0)
	await _esperar(1.0)
	_c.avaria = 0.0
	batidas.clear()
	var t := _c.global_transform
	_c.reposicionar(Transform3D(t.basis * Basis(Vector3.BACK, PI), t.origin + Vector3.UP * 4.2))
	await _esperar(3.0)
	_conferir(_c.avaria > 0.02 and _c.avaria < 0.6 and not batidas.is_empty(), "cair de teto conta (%.1f%%, %d pancadas)" % [_c.avaria * 100.0, batidas.size()])
	# Deitado e parado, o peso no chão não é batida.
	var antes := _c.avaria
	await _esperar(4.0)
	_conferir(_c.avaria == antes, "tombado e parado não piora")


## Mãos no aro e braço sem esticar com o volante de um lado ao outro, e cabine vazia sem ninguém dirigindo.
func _t_motorista() -> void:
	_c.jogador = true
	var com := _c.tem_motorista()
	_c.jogador = false
	_conferir(com and not _c.tem_motorista(), "motorista só com alguém dirigindo")
	var modelo := VisualCaminhao.estatico(_c.ficha.id, false)
	_c.add_child(modelo)
	var volante := modelo.get_node("Volante") as MeshInstance3D
	var m := Motorista.new()
	_c.add_child(m)
	m.montar(_c, modelo, volante, volante.basis)
	var pior := m.folga()
	var maximo := deg_to_rad(_c.ficha.numero("direcao", "angulo_max_graus"))
	for i in 720:
		_c.angulo_volante = maximo * sin(i * TAU / 360.0)
		m.animar(1.0 / 60.0)
		pior = Vector2(maxf(pior.x, m.folga().x), maxf(pior.y, m.folga().y))
	_conferir(pior.x < 0.06, "mãos no aro (saem no máximo %.0f mm ao trocar a pega)" % (pior.x * 1000.0))
	_conferir(pior.y < 0.035, "braços alcançam o volante (falta no máximo %.0f mm)" % (pior.y * 1000.0))
	_c.angulo_volante = 0.0
	m.queue_free()
	modelo.queue_free()
