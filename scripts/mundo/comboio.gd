class_name Comboio
extends Node3D
## Todos os veículos que existem de verdade no mapa: a frota do jogador, os atolados dos outros e as carcaças.
## Cada um é um Caminhao inteiro; parado e sem motorista, dorme e não custa física.

const CENA := preload("res://cenas/caminhao.tscn")

## id da frota -> Caminhao. Atolados e carcaças ficam em `outros`, pela chave de quem os criou.
var frota := {}
var outros := {}

var _terreno: Terreno
var _amarras: Amarras


func ligar(terreno: Terreno, amarras: Amarras) -> void:
	_terreno = terreno
	_amarras = amarras


## O veículo que já veio na cena passa a ser o da frota.
func adotar(id: String, c: Caminhao) -> void:
	frota[id] = c
	_preparar(c)
	c.melhorias = Carreira.frota[id]["melhorias"]


func por_da_frota(id: String, onde: Transform3D, estado := {}) -> Caminhao:
	var c := _criar(Carreira.fichas[id], onde)
	c.melhorias = Carreira.frota[id]["melhorias"]
	frota[id] = c
	aplicar(c, estado)
	return c


func por_outro(chave: String, veiculo: String, pintura: String, onde: Transform3D, estado := {}) -> Caminhao:
	var c := _criar(Ficha.new(veiculo), onde, pintura)
	outros[chave] = c
	aplicar(c, estado)
	return c


## Carcaça consertada muda de dono sem sair do lugar.
func passar_para_frota(chave: String, id: String) -> Caminhao:
	var antes: Caminhao = outros[chave]
	var onde := antes.global_transform
	var estado := guardar(antes)
	tirar(chave)
	return por_da_frota(id, onde, estado)


func tirar(chave: String) -> void:
	if outros.has(chave):
		var c: Caminhao = outros[chave]
		if c.rebocador != null:
			c.rebocador.soltar()
		outros.erase(chave)
		remove_child(c)
		c.queue_free()


func _criar(ficha: Ficha, onde: Transform3D, pintura := "") -> Caminhao:
	var c := CENA.instantiate() as Caminhao
	c.ficha = ficha
	c.pintura = pintura
	c.jogador = false
	c.transform = onde
	add_child(c)
	_preparar(c)
	c.reposicionar(onde)
	return c


func _preparar(c: Caminhao) -> void:
	c.guincho.amarras = _amarras
	c.descansa = true
	c.desgasta = true
	c.carroceria.troca_livre = false


## Lugar no chão, acompanhando a encosta.
func no_chao(x: float, z: float, rumo: float) -> Transform3D:
	var frente := Basis(Vector3.UP, deg_to_rad(rumo)) * Vector3.FORWARD
	return Transform3D(Basis.looking_at(frente, _terreno.normal(x, z)), Vector3(x, _terreno.altura(x, z) + 0.12, z))


## Todos, do mais perto ao mais longe, sem contar `menos`.
func perto(onde: Vector3, alcance: float, menos: Caminhao) -> Array[Caminhao]:
	var lista: Array[Caminhao] = []
	for c: Caminhao in frota.values() + outros.values():
		if c != menos and c.global_position.distance_to(onde) < alcance:
			lista.append(c)
	lista.sort_custom(func(a: Caminhao, b: Caminhao) -> bool:
		return a.global_position.distance_squared_to(onde) < b.global_position.distance_squared_to(onde))
	return lista


func chave_de(c: Caminhao) -> String:
	var k: Variant = outros.find_key(c)
	return k if k != null else ""


# ------------------------------------------------------------------ para guardar

static func guardar(c: Caminhao) -> Dictionary:
	var tr := c.transmissao
	return {"onde": Carroceria.em_numeros(c.global_transform), "diesel": tr.combustivel, "avaria": c.avaria, "sujeira": c.sujeira,
		"tracao": [tr.quatro_por_quatro, tr.bloqueio, tr.reduzida, tr.automatico], "farol": c.farol, "sapata": c.ancorado, "carga": c.carroceria.estado()}


## Só o que o estado traz: o resto fica como veio de fábrica.
static func aplicar(c: Caminhao, e: Dictionary) -> void:
	var tr := c.transmissao
	if e.has("diesel"):
		tr.combustivel = minf(float(e["diesel"]), tr.tanque())
	c.avaria = float(e.get("avaria", 0.0))
	c.sujeira = float(e.get("sujeira", 0.0))
	c.farol = e.get("farol", false)
	if e.has("tracao"):
		var t: Array = e["tracao"]
		tr.quatro_por_quatro = t[0]
		tr.bloqueio = t[1]
		tr.reduzida = t[2]
		tr.automatico = t[3]
	if e.has("carga"):
		c.carroceria.restaurar(e["carga"])
	if e.get("sapata", false):
		c.alternar_sapata()
