class_name ColisaoPerto
extends Node3D
## Colisão de coisas miúdas (troncos, pedras) só em volta dos veículos que estão rodando.
## Num mapa de 2 km são dezenas de milhares de formas: tudo de uma vez custaria memória e abertura.

const BLOCO := 40.0
## Blocos em volta de cada veículo (1 = 3 x 3, no mínimo 40 m para cada lado).
const VOLTA := 1
const GUARDA := 40

var _dados := {}
var _fazer: Callable
var _corpos := {}


static func chave(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / BLOCO), floori(z / BLOCO))


## `dados`: bloco -> lista. `fazer(corpo, lista)` põe as formas de um bloco.
func preparar(dados: Dictionary, fazer: Callable) -> void:
	_dados = dados
	_fazer = fazer
	process_physics_priority = -10


func _physics_process(_dt: float) -> void:
	for no: Node in get_tree().get_nodes_in_group(Caminhao.GRUPO):
		var v := no as Caminhao
		if not v.freeze:
			garantir(v.global_position)
	if _corpos.size() > GUARDA:
		_largar()


## Deixa pronto o que está em volta de um lugar.
func garantir(onde: Vector3) -> void:
	var c := chave(onde.x, onde.z)
	for x in range(c.x - VOLTA, c.x + VOLTA + 1):
		for z in range(c.y - VOLTA, c.y + VOLTA + 1):
			var k := Vector2i(x, z)
			if _corpos.has(k) or not _dados.has(k):
				continue
			var corpo := StaticBody3D.new()
			corpo.collision_layer = Terreno.CAMADA_OBSTACULO
			corpo.collision_mask = 0
			_fazer.call(corpo, _dados[k])
			add_child(corpo)
			_corpos[k] = corpo


func _largar() -> void:
	for k: Vector2i in _corpos.keys():
		var usado := false
		for no: Node in get_tree().get_nodes_in_group(Caminhao.GRUPO):
			var d := chave((no as Node3D).global_position.x, (no as Node3D).global_position.z) - k
			usado = usado or maxi(absi(d.x), absi(d.y)) <= VOLTA + 1
		if not usado:
			(_corpos[k] as Node).queue_free()
			_corpos.erase(k)
