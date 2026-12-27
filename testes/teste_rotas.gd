extends "res://testes/teste_fisica.gd"
## Dirige sozinho pelas estradas do Vale do Barreiro e compara as rotas.
##   godot --headless --fixed-fps 120 --path . res://testes/teste_rotas.tscn [-- nome ...]


func _init() -> void:
	_mapa = "res://assets/terreno/vale"
	_casos = ["longa", "longa_volta", "longa_temporal", "curta_4x2", "curta_4x4", "curta_temporal", "subida_4x2", "subida_4x4",
		"posto", "atalho", "pontos"]


## Leva de uma ponta à outra. Devolve [segundos ou -1, litros].
func _levar(nome: String, kmh: float, limite: float, volta := false, carga := "sacas") -> Array:
	var rota: Array = (_dados["rotas"][nome] as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	if volta:
		rota.reverse()
	var d: Vector2 = rota[1] - rota[0]
	_por(rota[0].x, rota[0].y, rad_to_deg(atan2(-d.x, -d.y)))
	await _esperar(1.0)
	if carga != "":
		_c.carroceria.carregar(carga)
	await _esperar(1.0)
	var antes := _c.transmissao.combustivel
	var t := await _seguir(rota.slice(1), limite, kmh)
	var litros := antes - _c.transmissao.combustivel
	print("       %s: %.0f s, %.2f L, em %s" % [nome, t, litros, _c.global_position.round()])
	return [t, litros]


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
	var r := await _levar("curta", 16, 240)
	print("       curta no temporal: %s" % ["passou" if r[0] > 0.0 else "pede guincho"])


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
	var r := await _levar("atalho", 16, 200)
	print("       atalho do brejo: %s" % ["passou" if r[0] > 0.0 else "pede guincho"])


## Nenhum ponto de partida pode nascer dentro de árvore, cerca ou parede.
func _t_pontos() -> void:
	for i in (_dados["pontos"] as Array).size():
		_ir(i)
		await _esperar(1.5)
		var p: Dictionary = _dados["pontos"][i]
		var fugiu := Vector2(_c.global_position.x - float(p["x"]), _c.global_position.z - float(p["z"])).length()
		_conferir(fugiu < 0.3 and _c.global_basis.y.y > 0.9 and _c.linear_velocity.length() < 0.2,
			"%s: caminhão para em pé no lugar (%.2f m)" % [p["nome"], fugiu])
