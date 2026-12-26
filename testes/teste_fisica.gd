extends Node
## Testes de física sem janela. Rode todos ou só alguns:
##   godot --headless --fixed-fps 120 --path . res://testes/teste_fisica.tscn [-- nome ...]

var _casos := ["parado", "arrancada", "frenagem", "curva", "ladeira", "lama_rasa_4x2", "lama_funda_4x2",
	"lama_funda_4x4", "lama_funda_afobado", "pedras", "subida", "paredao_4x2", "paredao_4x4", "vau_fundo",
	"tombar", "volta", "sulco"]
var _falhas := 0
var _mundo: Node3D
var _terreno: Terreno
var _c: Caminhao
var _dados: Dictionary


func _ready() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	_dados = JSON.parse_string(FileAccess.get_file_as_string("res://assets/terreno/pista/pista.json"))
	var pedidos := Array(OS.get_cmdline_user_args())
	_rastro = pedidos.has("--rastro")
	pedidos.erase("--rastro")
	for caso: String in (pedidos if not pedidos.is_empty() else _casos):
		_mundo = Node3D.new()
		add_child(_mundo)
		_terreno = Terreno.new()
		_mundo.add_child(_terreno)
		var pedras := Pedras.new()
		_mundo.add_child(pedras)
		pedras.criar(_dados["pedras"])
		_c = (load("res://cenas/caminhao.tscn") as PackedScene).instantiate()
		_c.jogador = false
		_mundo.add_child(_c)
		await get_tree().physics_frame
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


func _seguir(alvos: Array, limite: float, kmh: float, gas_max := 1.0) -> float:
	var t := 0.0
	var parado := 0.0
	for alvo: Vector2 in alvos:
		while true:
			var p := _c.global_transform.affine_inverse() * Vector3(alvo.x, _c.global_position.y, alvo.y)
			if Vector2(p.x, p.z).length() < 4.0:
				break
			_c.cmd_volante = clampf(atan2(p.x, -p.z) * 2.2, -1.0, 1.0)
			var falta := kmh - _c.velocidade_kmh()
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
	_conferir(t < 0.0, "lama funda em 4x2 atola (%.1f s, fundo %.0f cm)" % [t, _fundo() * 100])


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
	# Mesa inclinável: gira a gravidade devagar até o caminhão sair do lugar. Aderência alta para
	# medir o ponto de tombar, não o de escorregar.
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
		var g := Vector3.DOWN * cos(deg_to_rad(a)) + lado * sin(deg_to_rad(a))
		PhysicsServer3D.area_set_param(espaco, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, g)
		await get_tree().physics_frame
	_conferir(a > 30.0 and a < 50.0, "tomba com %.0f° de inclinação lateral" % a)
	# Assim que ele deita, volta a gravidade e zera o embalo: a mesa inclinada o faria descer o
	# pasto derrapando e capotar de volta, e aqui só interessa se ele fica deitado.
	for i in 600:
		await get_tree().physics_frame
		if absf(_c.global_basis.x.y) > 0.9:
			break
	PhysicsServer3D.area_set_param(espaco, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3.DOWN)
	_c.linear_velocity = Vector3.ZERO
	_c.angular_velocity = Vector3.ZERO
	Config.recarregar()
	await _esperar(2.0)
	_conferir(_c.global_basis.y.y < 0.5, "tombado fica tombado (%.2f)" % _c.global_basis.y.y)
	_c.desvirar()
	await _esperar(2.0)
	_conferir(_c.global_basis.y.dot(_terreno.normal(_c.global_position.x, _c.global_position.z)) > 0.9, "desvirar põe de pé (%.2f em %s)" % [_c.global_basis.y.y, _c.global_position])


func _t_volta() -> void:
	_por(30, 96.5, -90)
	_config(true, true, false)
	var rota := [Vector2(62, 96), Vector2(92, 84), Vector2(104, 58), Vector2(103, 32), Vector2(101, 8), Vector2(94, -18)]
	rota.append_array(FUNDA)
	rota.append_array([Vector2(14, -80), Vector2(-10, -88), Vector2(-28, -90), Vector2(-46, -80), Vector2(-54, -62),
		Vector2(-54, -48), Vector2(-54, -34), Vector2(-56, -14), Vector2(-62, 0), Vector2(-74, 5), Vector2(-88, 7),
		Vector2(-101, 11), Vector2(-113, 24), Vector2(-112, 48), Vector2(-103, 62), Vector2(-88, 67), Vector2(-74, 72),
		Vector2(-52, 84), Vector2(-28, 93), Vector2(0, 96)])
	var t := await _seguir(rota, 300, 14)
	_conferir(t > 0.0, "volta completa em 4x4 (%.0f s) %s" % [t, _c.global_position])
	print("       diesel gasto: %.1f L" % (120.0 - _c.transmissao.combustivel))


func _t_sulco() -> void:
	# Passa uma vez, mede o rastro, passa de novo: tem que ficar e tem que piorar.
	var fundos: Array[float] = []
	for vez in 3:
		_ir(1)
		_config(true, true, false)
		await _esperar(1.0)
		await _seguir([Vector2(103, 32), Vector2(102, 18), Vector2(100.5, 3)], 40, 14)
		var maior := 0.0
		var centro := 0.0
		for k in 60:
			var x := 98.0 + k * 0.125
			maior = maxf(maior, _terreno.sulcos.fundo(x, 16.0))
			centro = minf(centro, _terreno.sulcos.fundo(x, 16.0))
		fundos.append(maior)
		if vez == 0:
			_conferir(centro < -0.01, "barro sobe na beira do sulco (%.1f cm)" % (-centro * 100))
	_conferir(fundos[0] > 0.04, "sulco fica no chão (%.0f cm)" % (fundos[0] * 100))
	_conferir(fundos[2] > fundos[0] * 1.1, "cada passagem piora: %s cm" % [fundos.map(func(f: float) -> String: return "%.0f" % (f * 100))])
	_terreno.sulcos.alisar()
	_conferir(_terreno.sulcos.fundo(102, 16) == 0.0, "alisar limpa o chão")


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
