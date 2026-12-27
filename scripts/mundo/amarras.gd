class_name Amarras
extends RefCounted
## Tudo que segura um cabo de guincho parado no lugar: troncos e ancoragens do mapa inteiro.
## Em quadras, para a mira não percorrer dezenas de milhares de árvores a cada consulta.

const QUADRA := 16.0

var pontos := PackedVector3Array()
var raios := PackedFloat32Array()
var arvores := PackedByteArray()

var _quadras := {}


func somar(lista: PackedVector3Array, raio: float, arvore: bool) -> void:
	for p in lista:
		var k := Vector2i(floori(p.x / QUADRA), floori(p.z / QUADRA))
		if not _quadras.has(k):
			_quadras[k] = PackedInt32Array()
		(_quadras[k] as PackedInt32Array).append(pontos.size())
		pontos.append(p)
		raios.append(raio)
		arvores.append(1 if arvore else 0)


## Índices dos pontos a até `alcance` metros (na horizontal, com folga de uma quadra).
func perto(onde: Vector3, alcance: float) -> PackedInt32Array:
	var saida := PackedInt32Array()
	for x in range(floori((onde.x - alcance) / QUADRA), floori((onde.x + alcance) / QUADRA) + 1):
		for z in range(floori((onde.z - alcance) / QUADRA), floori((onde.z + alcance) / QUADRA) + 1):
			var k := Vector2i(x, z)
			if _quadras.has(k):
				saida.append_array(_quadras[k])
	return saida
