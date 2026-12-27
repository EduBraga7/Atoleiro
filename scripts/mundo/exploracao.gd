class_name Exploracao
extends Node3D
## O que o mapa esconde: neblina que abre rodando, mirantes, caixotes com peça ou dinheiro e veículos largados no mato.

var _terreno: Terreno
var _construcoes: Construcoes
var _comboio: Comboio
var _lugares := {}
var _lado := 0.0
## Lugar -> corpo do caixote ou da sucata que ainda está lá.
var _corpos := {}
var _p := {}


func ligar(terreno: Terreno, construcoes: Construcoes, comboio: Comboio, carcacas: Dictionary) -> void:
	_terreno = terreno
	_construcoes = construcoes
	_comboio = comboio
	_lugares = terreno.dados["lugares"]
	_lado = terreno.lado * terreno.celula
	for chave: String in ["raio_estrada", "raio_mirante", "premio_mirante", "raio_achar"]:
		_p[chave] = Carreira.numero("exploracao", chave)
	for id: String in _lugares:
		if Carreira.achados.has(id):
			continue
		var l: Dictionary = _lugares[id]
		var t := comboio.no_chao(l["x"], l["z"], l["rumo"])
		t.origin.y -= 0.12
		match l["tipo"] as String:
			"esconderijo":
				# Meio enterrado e torto: ninguém arrumou isto aqui.
				t = t * Transform3D(Basis(Vector3.BACK, 0.05) * Basis(Vector3.RIGHT, 0.04), Vector3(0.0, -0.05, 0.0))
				_corpos[id] = construcoes.avulso("caixote", t)
			"carcaca":
				var c := carcaca(id)
				if c[0] == "veiculo":
					comboio.por_outro(id, c[1], c[2], t.translated(Vector3.UP * 0.12), carcacas.get(id, {"diesel": 0.0, "avaria": 1.0, "sujeira": 0.85}))
				else:
					var corpo := Patio.parado(c[1], c[2], 0.9)
					# Afundada de um lado.
					corpo.transform = t * Transform3D(Basis(Vector3.BACK, 0.09) * Basis(Vector3.RIGHT, -0.05), Vector3(0.0, -0.22, 0.0))
					add_child(corpo)
					_corpos[id] = corpo


static func carcaca(lugar: String) -> Array:
	return Carreira.valor("carcacas", lugar.trim_prefix("c_"))


## [tipo, valor, bilhete] do que há num esconderijo ou numa sucata.
static func premio(lugar: String) -> Array:
	return carcaca(lugar)[3] if lugar.begins_with("c_") else Carreira.valor("esconderijos", lugar.trim_prefix("e_"))


## Chamado algumas vezes por segundo. Devolve [título, frase] para o HUD, ou vazio.
func olhar(aqui: Vector2) -> Array:
	Carreira.desvendar(aqui, _p["raio_estrada"], _lado)
	for id: String in _lugares:
		var l: Dictionary = _lugares[id]
		var d := aqui.distance_to(Vector2(l["x"], l["z"]))
		if l["tipo"] == "mirante" and d < float(l["raio"]) and not Carreira.achados.has(id):
			return _subir(id)
		if d < (_p["raio_achar"] as float) and not Carreira.conhecidos.has(id) and l["tipo"] in ["esconderijo", "carcaca", "mirante"]:
			Carreira.conhecidos.append(id)
			if l["tipo"] == "carcaca" and not Carreira.achados.has(id):
				return ["Tem um veículo largado por aqui", "Marcado no mapa"]
			if l["tipo"] == "esconderijo" and not Carreira.achados.has(id):
				return ["Tem alguma coisa escondida por aqui", "Marcado no mapa"]
	return []


func _subir(id: String) -> Array:
	var l: Dictionary = _lugares[id]
	var alto := Vector2(l["x"], l["z"])
	Carreira.achados.append(id)
	Carreira.desvendar(alto, _p["raio_mirante"], _lado)
	var n := _marcar(alto, _p["raio_mirante"])
	Carreira.pagar(-int(_p["premio_mirante"]))
	return [l["nome"], "%s. O jornal pagou %s pela vista" % ["%d %s no mapa" % [n, "lugar novo" if n == 1 else "lugares novos"] if n > 0 else "Mapa aberto",
		Carreira.reais(int(_p["premio_mirante"]))]]


## Marca no mapa o que há de escondido num raio. Devolve quantos eram novidade.
func _marcar(onde: Vector2, raio: float) -> int:
	var n := 0
	for id: String in _lugares:
		var l: Dictionary = _lugares[id]
		if l["tipo"] in ["esconderijo", "carcaca"] and onde.distance_to(Vector2(l["x"], l["z"])) < raio and not Carreira.conhecidos.has(id):
			Carreira.conhecidos.append(id)
			n += 1
	return n


## Caixote ou sucata fechada ao alcance ("" = nada).
func ao_alcance(aqui: Vector2) -> String:
	for id: String in _corpos:
		var l: Dictionary = _lugares[id]
		if aqui.distance_to(Vector2(l["x"], l["z"])) < float(l["raio"]):
			return id
	return ""


## Abre e fica com o que tem dentro. Devolve [título, bilhete, o que ganhou].
func abrir(id: String) -> Array:
	var c := premio(id)
	Carreira.achados.append(id)
	if id.begins_with("e_"):
		(_corpos[id] as Node).queue_free()
	_corpos.erase(id)
	var ganho := ""
	var titulo := "Achado"
	match c[0] as String:
		"melhoria":
			titulo = Carreira.melhoria(c[1], "nome")
			Carreira.achados.append("melhoria_" + c[1])
			ganho = "%s. Agora toda oficina instala, por conta de cada veículo." % Carreira.melhoria(c[1], "resumo")
		"dinheiro":
			titulo = Carreira.reais(c[1])
			Carreira.pagar(-int(c[1]))
			ganho = "Direto para o bolso."
		"pecas":
			var n := Carreira.por_pecas(c[1])
			titulo = "Peças de conserto"
			ganho = "%d a bordo." % n if n == int(c[1]) else "%d couberam a bordo; as outras valeram %s." % [n, Carreira.reais(_vender(int(c[1]) - n))]
		"diesel":
			titulo = "Diesel"
			var tr := (_comboio.frota[Carreira.veiculo] as Caminhao).transmissao
			var no_galao := Carreira.por_no_galao(c[1])
			var no_tanque := minf(float(c[1]) - no_galao, tr.tanque() - tr.combustivel)
			tr.combustivel += no_tanque
			ganho = "%d L nos galões e %d L no tanque." % [roundi(no_galao), roundi(no_tanque)]
		"mapa":
			titulo = "Um mapa"
			var l: Dictionary = _lugares[id]
			var onde := Vector2(l["x"], l["z"])
			Carreira.desvendar(onde, c[1], _lado)
			ganho = "Neblina aberta e %d lugares marcados." % _marcar(onde, c[1])
	Carreira.mudou.emit()
	return [titulo, c[2], ganho]


static func _vender(n: int) -> int:
	var preco := n * int(Carreira.valor("apoio", "preco_peca"))
	Carreira.pagar(-preco)
	return preco


## Estado das carcaças que ainda não são de ninguém, para guardar.
func carcacas() -> Dictionary:
	var d := {}
	for k: String in _comboio.outros:
		if k.begins_with("c_"):
			d[k] = Comboio.guardar(_comboio.outros[k])
	return d
