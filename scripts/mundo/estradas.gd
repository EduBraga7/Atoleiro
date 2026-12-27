class_name Estradas
extends RefCounted
## Malha de estradas do vale: acha o caminho até um lugar, de preferência pelos trechos marcados.

## Duas pontas mais perto que isto (m) são a mesma encruzilhada.
const ENCRUZILHADA := 15.0
## Trecho fora da rota marcada pesa isto a mais: só entra se não houver outro jeito.
const DESVIO := 40.0

var _grafo := AStar2D.new()
var _trecho_de: Array[String] = []
## Onde o ponto fica no trecho dele: 0 no começo, 1 no fim.
var _fracao := PackedFloat32Array()


func _init(rotas: Dictionary, asfalto: Array) -> void:
	_somar("asfalto", asfalto)
	for nome: String in rotas:
		_somar(nome, rotas[nome])
	# Cada ponta se liga ao ponto mais próximo de outra estrada.
	for i in _trecho_de.size():
		var ponta := i == 0 or i == _trecho_de.size() - 1 or _trecho_de[i - 1] != _trecho_de[i] or _trecho_de[i + 1] != _trecho_de[i]
		if not ponta:
			continue
		var perto := -1
		var menor := ENCRUZILHADA
		for j in _trecho_de.size():
			var d := _grafo.get_point_position(i).distance_to(_grafo.get_point_position(j))
			if _trecho_de[j] != _trecho_de[i] and d < menor:
				menor = d
				perto = j
		if perto >= 0:
			_grafo.connect_points(i, perto)


func _somar(nome: String, pontos: Array) -> void:
	for i in pontos.size():
		var id := _trecho_de.size()
		_trecho_de.append(nome)
		_fracao.append(float(i) / maxi(1, pontos.size() - 1))
		_grafo.add_point(id, Vector2(pontos[i][0], pontos[i][1]))
		if i > 0:
			_grafo.connect_points(id - 1, id)


## Do lugar ao destino. `trechos` vazio = o caminho mais curto por estrada boa.
## "longa/0.6" = só o pedaço da longa depois de 60%: é como se marca a chegada pelo outro lado.
func caminho(de: Vector2, ate: Vector2, trechos: Array) -> PackedVector2Array:
	var desde := {}
	for t: String in trechos:
		desde[t.get_slice("/", 0)] = float(t.get_slice("/", 1)) if t.contains("/") else 0.0
	for i in _trecho_de.size():
		var nome := _trecho_de[i]
		var peso := 1.0
		if nome != "asfalto":
			if trechos.is_empty():
				peso = 4.0 if nome == "atalho" or nome == "curta" else 1.0
			elif _fracao[i] < float(desde.get(nome, INF)):
				peso = DESVIO
		_grafo.set_point_weight_scale(i, peso)
	var pontos := _grafo.get_point_path(_grafo.get_closest_point(de), _grafo.get_closest_point(ate))
	pontos.append(ate)
	return _sem_farpas(pontos)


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
