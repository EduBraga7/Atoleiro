class_name Estradas
extends RefCounted
## Malha de estradas do mapa: acha o caminho até um lugar, de preferência pelos trechos marcados.

## Ponta de estrada a até isto (m) de outra é a mesma encruzilhada; no meio do caminho, só se quase se tocam.
const ENCRUZILHADA := 15.0
const CRUZA := 5.0
## Trecho evitado pesa isto a mais: só entra se não houver outro jeito. O preferido pesa menos.
const DESVIO := 40.0
const PREFERE := 0.22

var _grafo := AStar2D.new()
var _trecho_de: Array[String] = []
## Onde o ponto fica no trecho dele: 0 no começo, 1 no fim.
var _fracao := PackedFloat32Array()
var _tipos := {}
## Peso de cada tipo de estrada ao escolher, e litros por km do Tropeiro carregado.
var _pesos := {}
var _litros := {}
var _fechadas := {}


func _init(rotas: Dictionary, tipos: Dictionary, pesos: Dictionary, litros: Dictionary) -> void:
	_tipos = tipos
	_pesos = pesos
	_litros = litros
	var casas := {}
	for nome: String in rotas:
		for i in (rotas[nome] as Array).size():
			var id := _trecho_de.size()
			var p := Vector2(rotas[nome][i][0], rotas[nome][i][1])
			_trecho_de.append(nome)
			_fracao.append(float(i) / maxi(1, (rotas[nome] as Array).size() - 1))
			_grafo.add_point(id, p)
			if i > 0:
				_grafo.connect_points(id - 1, id)
			var casa := Vector2i((p / ENCRUZILHADA).floor())
			if not casas.has(casa):
				casas[casa] = []
			casas[casa].append(id)
	for i in _trecho_de.size():
		var ponta := i == 0 or i == _trecho_de.size() - 1 or _trecho_de[i - 1] != _trecho_de[i] or _trecho_de[i + 1] != _trecho_de[i]
		var p := _grafo.get_point_position(i)
		# O mais próximo de cada outra estrada.
		var perto := {}
		for casa in _em_volta(Vector2i((p / ENCRUZILHADA).floor())):
			for j: int in casas.get(casa, []):
				var d := p.distance_to(_grafo.get_point_position(j))
				var outra := _trecho_de[j]
				if outra != _trecho_de[i] and d < (ENCRUZILHADA if ponta else CRUZA) and (not perto.has(outra) or d < float(perto[outra][1])):
					perto[outra] = [j, d]
		for outra: String in perto:
			_grafo.connect_points(i, perto[outra][0])


static func _em_volta(c: Vector2i) -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for x in range(-1, 2):
		for z in range(-1, 2):
			lista.append(c + Vector2i(x, z))
	return lista


## Estradas interrompidas: nome -> obra que falta. Por elas não se passa.
func fechar(quais: Dictionary, prontas: Array) -> void:
	_fechadas = {}
	for nome: String in quais:
		if not prontas.has(quais[nome]):
			_fechadas[nome] = true


## Do lugar ao destino. `trechos` = estradas preferidas; "-nome" evita; "longa/0.6" = só o pedaço depois de 60% dela
## (é como se marca a chegada pelo outro lado).
func caminho(de: Vector2, ate: Vector2, trechos := []) -> PackedVector2Array:
	var desde := {}
	var evita := {}
	for t: String in trechos:
		if t.begins_with("-"):
			evita[t.substr(1)] = true
		else:
			desde[t.get_slice("/", 0)] = float(t.get_slice("/", 1)) if t.contains("/") else 0.0
	for i in _trecho_de.size():
		var nome := _trecho_de[i]
		var peso: float = _pesos.get(_tipos.get(nome, "terra"), 1.0)
		if _fechadas.has(nome) and _fracao[i] > 0.03 and _fracao[i] < 0.97:
			peso = DESVIO * 10.0
		elif evita.has(nome) or (desde.has(nome) and _fracao[i] < float(desde[nome])):
			peso = DESVIO
		elif desde.has(nome):
			peso = PREFERE
		_grafo.set_point_weight_scale(i, peso)
	var pontos := _grafo.get_point_path(_grafo.get_closest_point(de), _grafo.get_closest_point(ate))
	pontos.append(ate)
	return _sem_farpas(pontos)


## Diesel do Tropeiro para este caminho; os outros multiplicam pelo "consumo" da ficha.
func litros(pontos: PackedVector2Array) -> float:
	var soma := 0.0
	for i in range(1, pontos.size()):
		var tipo: String = _tipos.get(_trecho_de[_grafo.get_closest_point(pontos[i])], "terra")
		soma += pontos[i - 1].distance_to(pontos[i]) * 0.001 * float(_litros[tipo])
	return soma


## Na forquilha a malha passa do ponto e volta: tira esse bico.
static func _sem_farpas(pontos: PackedVector2Array) -> PackedVector2Array:
	var i := 1
	while i < pontos.size() - 1:
		var a := pontos[i] - pontos[i - 1]
		var b := pontos[i + 1] - pontos[i]
		if a.length() < 0.5 or (a.normalized().dot(b.normalized()) < -0.25 and minf(a.length(), b.length()) < ENCRUZILHADA):
			pontos.remove_at(i)
			i = maxi(1, i - 1)
		else:
			i += 1
	return pontos


## Direção para seguir agora: o ponto da rota uns `adiante` metros à frente.
static func adiante(pontos: PackedVector2Array, de: Vector2, metros: float) -> Vector2:
	var andou := 0.0
	var antes := de
	for p in pontos:
		andou += antes.distance_to(p)
		antes = p
		if andou >= metros:
			return p
	return antes


static func comprimento(pontos: PackedVector2Array) -> float:
	var soma := 0.0
	for i in range(1, pontos.size()):
		soma += pontos[i - 1].distance_to(pontos[i])
	return soma
