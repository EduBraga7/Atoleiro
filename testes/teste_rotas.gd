extends "res://testes/teste_fisica.gd"
## Dirige sozinho por todas as estradas do mapa: quais passam, quais atolam e quais só no guincho.
##   godot --headless --fixed-fps 120 --path . res://testes/teste_rotas.tscn [-- nome ...]


func _init() -> void:
	_manso = true
	_mapa = "res://assets/terreno/serra"
	_casos = ["longa", "longa_volta", "longa_temporal", "curta_4x2", "curta_4x4", "curta_temporal", "subida_4x2", "subida_4x4",
		"posto", "atalho", "pontos", "barreira",
		"via:norte", "via:rua_direita", "via:porto", "via:olaria", "via:leste", "via:serraria", "via:serra", "via:barragem", "via:beira_lago",
		"via:eucalipto", "via:olaria_serra", "via:represa", "via:chapada", "via:estacao", "via:vau_norte", "via:cruzeiro", "via:ilha",
		"via:ilha_oeste", "brejo:sul", "brejo:brejao", "brejo:volta_brejo"]


## Leva de uma ponta à outra. Devolve [segundos ou -1, litros].
func _levar(nome: String, kmh: float, limite: float, volta := false, carga := "sacas") -> Array:
	var rota: Array = (_dados["rotas"][nome] as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	if volta:
		rota.reverse()
	# Larga do segundo ponto: no primeiro, a traseira fica fora da estrada e pode nascer dentro do barranco.
	rota = rota.slice(1)
	var d: Vector2 = rota[1] - rota[0]
	# Assentado na encosta, como o jogo faz: a prumo numa ladeira ele nasceria com a traseira enterrada.
	_c.reposicionar(Transform3D(Basis.looking_at(Vector3(d.x, 0.0, d.y), _terreno.normal(rota[0].x, rota[0].y)),
		Vector3(rota[0].x, _terreno.altura(rota[0].x, rota[0].y) + 0.15, rota[0].y)))
	await _esperar(1.0)
	if carga != "":
		_c.carroceria.carregar(carga)
	await _esperar(1.0)
	# Avaria de carreira ligada: estrada ruim não pode cobrar conserto de quem não bateu.
	_c.desgasta = true
	_c.avaria = 0.0
	var antes := _c.transmissao.combustivel
	var t := await _seguir(rota.slice(1), limite, kmh)
	var litros := antes - _c.transmissao.combustivel
	print("       %s: %.0f s, %.2f L, avaria %.1f%%, em %s" % [nome, t, litros, _c.avaria * 100.0, _c.global_position.round()])
	return [t, litros]


## Atolou: prende no ponto mais longe à frente, puxa e continua. Devolve quantas puxadas, ou -1 se não saiu.
func _com_guincho(nome: String) -> int:
	var rota: Array = (_dados["rotas"][nome] as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	var r := await _levar(nome, 16, 200)
	var vezes := 0
	while r[0] < 0.0:
		vezes += 1
		if vezes > 12 or _c.global_basis.y.y < 0.5:
			return -1
		var g := _c.guincho
		var melhor := -1
		var longe := 7.0
		var nota := 0.0
		# Como quem enxerga a estrada: o ponto que puxa ao longo dela, não o que joga o caminhão no mato.
		var adiante := _adiante(rota, 22.0)
		for i in g.amarras.pontos.size():
			var local := _c.global_transform.affine_inverse() * g.amarras.pontos[i]
			var d := Vector2(local.x, local.z).length()
			var n := d - 1.6 * _distancia_da_rota(rota, g.amarras.pontos[i]) - 0.4 * Vector2(g.amarras.pontos[i].x, g.amarras.pontos[i].z).distance_to(adiante)
			if d > 7.0 and d < 40.0 and local.z < 0.0 and absf(local.x) < -local.z * 0.7 and (melhor < 0 or n > nota) and g.prender(i):
				melhor = i
				longe = d
				nota = n
				g.soltar()
		if melhor < 0:
			print("       sem ponto de guincho à frente em %s" % _c.global_position)
			return -1
		g.prender(melhor)
		var de := _c.global_position
		_c.cmd_volante = 0.0
		_c.cmd_acelerar = 0.35
		# Só o bastante para sair do buraco: puxar até o fim leva para dentro do mato.
		await _puxar(70.0, maxf(4.0, longe - 12.0))
		g.soltar()
		print("       puxada %d: cabo de %.0f m, andou %.0f m, agora em %s, lama %.2f" % [vezes, longe, de.distance_to(_c.global_position), _c.global_position.round(), _c.rodas[0].piso.lama])
		# Retoma no primeiro ponto da estrada que ficou à frente.
		var aqui := Vector2(_c.global_position.x, _c.global_position.z)
		var k := 0
		for i in rota.size():
			if (rota[i] as Vector2).distance_to(aqui) < (rota[k] as Vector2).distance_to(aqui):
				k = i
		r[0] = await _seguir(rota.slice(mini(k + 1, rota.size() - 1)), 200, 16)
	return vezes


func _mais_perto(rota: Array, p: Vector2) -> int:
	var k := 0
	for i in rota.size():
		if (rota[i] as Vector2).distance_to(p) < (rota[k] as Vector2).distance_to(p):
			k = i
	return k


func _adiante(rota: Array, metros: float) -> Vector2:
	var aqui := Vector2(_c.global_position.x, _c.global_position.z)
	for i in range(_mais_perto(rota, aqui), rota.size()):
		if (rota[i] as Vector2).distance_to(aqui) > metros:
			return rota[i]
	return rota[-1]


func _distancia_da_rota(rota: Array, p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	return (rota[_mais_perto(rota, q)] as Vector2).distance_to(q)


func _t_longa() -> void:
	_config(false, false, false)
	var r := await _levar("longa", 30, 240)
	_conferir(r[0] > 0.0, "rota longa passa carregado em 4x2, pela ponte (%.0f s, %.2f L)" % r)


func _t_longa_volta() -> void:
	_config(false, false, false)
	var r := await _levar("longa", 30, 240, true)
	_conferir(r[0] > 0.0, "rota longa passa também na volta (%.0f s, %.2f L)" % r)


func _t_longa_temporal() -> void:
	_terreno.molhado = 1.0
	_config(true, false, false)
	var r := await _levar("longa", 24, 300)
	_conferir(r[0] > 0.0, "rota longa passa no temporal com 4x4 (%.0f s, %.2f L)" % r)


func _t_curta_4x2() -> void:
	_config(false, false, false)
	var r := await _levar("curta", 22, 160)
	_conferir(r[0] < 0.0, "rota curta atola quem vai de 4x2")


func _t_curta_4x4() -> void:
	_config(true, true, true)
	var r := await _levar("curta", 16, 240)
	_conferir(r[0] > 0.0, "rota curta passa com 4x4, bloqueio e reduzida (%.0f s, %.2f L)" % r)


func _t_curta_temporal() -> void:
	_terreno.molhado = 1.0
	_config(true, true, true)
	var vezes := await _com_guincho("curta")
	_conferir(vezes > 0, "curta no temporal só com guincho (%d puxadas)" % vezes)


func _t_subida_4x2() -> void:
	_config(false, false, false)
	var r := await _levar("subida", 20, 160)
	print("       subida da capela em 4x2: %s" % ["passou" if r[0] > 0.0 else "não sobe"])


func _t_subida_4x4() -> void:
	_config(true, true, true)
	var r := await _levar("subida", 16, 240)
	_conferir(r[0] > 0.0, "subida da capela com 4x4 e reduzida (%.0f s, %.2f L)" % r)


func _t_posto() -> void:
	_config(true, true, false)
	var r := await _levar("posto", 18, 200)
	_conferir(r[0] > 0.0, "estrada do posto com 4x4 (%.0f s, %.2f L)" % r)


func _t_atalho() -> void:
	_config(true, true, true)
	var vezes := await _com_guincho("atalho")
	_conferir(vezes > 0, "atalho do brejo só com guincho (%d puxadas)" % vezes)


## Estradas da serra, da cidade e da represa: quanto custa cada uma e se passa sem guincho.
func _t_via(nome: String) -> void:
	var tipo: String = _dados["tipos_via"][nome]
	_obras((_dados["obras"] as Dictionary).values())
	# O 8x8 com tudo bloqueado não vira: quem o dirige só bloqueia para sair do buraco.
	_config(tipo != "rua", tipo == "ruim" or tipo == "trilha", (tipo == "ruim" or tipo == "trilha") and _c.rodas.size() < 8)
	var kmh: float = {"rua": 30.0, "terra": 26.0, "ruim": 16.0, "trilha": 14.0}[tipo]
	var r := await _levar(nome, kmh, 420.0)
	_conferir(r[0] > 0.0, "%s (%s): %.0f s, %.2f L" % [nome, tipo, r[0], r[1]])
	_conferir(_c.avaria == 0.0, "%s sem bater em nada: avaria %.1f%%" % [nome, _c.avaria * 100.0])


func _obras(prontas: Array) -> void:
	for no in _mundo.get_children():
		if no is Construcoes:
			(no as Construcoes).mostrar_obras(prontas)


func _t_barreira() -> void:
	_obras([])
	_config(true, true, true)
	var r := await _levar("volta_lago", 24, 200.0)
	_conferir(r[0] < 0.0, "a queda de barreira fecha a volta do lago")


## Estrada em que se espera atolar: tem de dar para sair no guincho.
func _t_brejo(nome: String) -> void:
	_config(true, true, true)
	var vezes := await _com_guincho(nome)
	_conferir(vezes >= 0, "%s dá para vencer no guincho (%d puxadas)" % [nome, vezes])


## Nenhum ponto de partida pode nascer dentro de árvore, cerca ou parede.
func _t_pontos() -> void:
	for i in (_dados["pontos"] as Array).size():
		_ir(i)
		await _esperar(1.5)
		var p: Dictionary = _dados["pontos"][i]
		var fugiu := Vector2(_c.global_position.x - float(p["x"]), _c.global_position.z - float(p["z"])).length()
		_conferir(fugiu < 0.3 and _c.global_basis.y.y > 0.9 and _c.linear_velocity.length() < 0.2,
			"%s: caminhão para em pé no lugar (%.2f m)" % [p["nome"], fugiu])
