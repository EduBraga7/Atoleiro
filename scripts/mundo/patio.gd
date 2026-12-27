class_name Patio
extends Node3D
## Veículos à venda, parados no pátio das oficinas. Comprou, ele sai daqui e vira um Caminhao de verdade no mesmo lugar.
## No passeio livre, os que não estão rodando.

## Lugar do recado no para-brisa: [altura, z, inclinação do vidro em graus].
const VIDRO := {"tropeiro": [2.18, -1.25, 21.0], "mutuca": [1.60, -0.835, 20.0], "boiadeiro": [2.58, -3.735, 9.0], "cascudo": [2.26, -2.005, 17.0]}

var _terreno: Terreno
var _feito := []


func ligar(terreno: Terreno) -> void:
	_terreno = terreno
	Config.vestiu.connect(_arrumar)
	Carreira.frota_mudou.connect(_arrumar)
	_arrumar()


## Veículo à venda -> onde está [x, z, rumo].
static func a_venda() -> Dictionary:
	var lista := {}
	for oficina in Carreira.lista("oficina"):
		var vagas: Array = Carreira.valor("oficina_" + oficina, "vagas")
		var vende: Array = Carreira.valor("oficina_" + oficina, "vende")
		for i in mini(vagas.size(), vende.size()):
			if not (Carreira.ativa and Carreira.possui(vende[i])):
				lista[vende[i]] = vagas[i]
	return lista


func _arrumar() -> void:
	var parados := a_venda()
	if not Carreira.ativa:
		parados.erase(Config.veiculo)
	if parados.keys() == _feito and get_child_count() > 0:
		return
	_feito = parados.keys()
	for no in get_children():
		remove_child(no)
		no.queue_free()
	for id: String in parados:
		var v: Array = parados[id]
		var corpo := parado(id)
		corpo.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(v[2])), Vector3(v[0], _terreno.altura(v[0], v[1]), v[1]))
		add_child(corpo)
		if Carreira.ativa and DisplayServer.get_name() != "headless":
			_anunciar(corpo, id)


## Corpo parado com as medidas e o desenho de um veículo.
static func parado(id: String, pintura := "", sujo := 0.06) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.collision_layer = Terreno.CAMADA_OBSTACULO
	corpo.collision_mask = 0
	for c: Array in Config.ficha("colisoes", id):
		_caixa(corpo, Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]))
	var raio := Config.de_outro(id, "roda", "raio")
	for eixo: Array in Config.ficha("eixos", id):
		_caixa(corpo, Vector3(0.0, raio, eixo[0]), Vector3(float(eixo[1]) * 2.0 + 0.3, raio * 1.9, raio * 1.6))
	if DisplayServer.get_name() != "headless":
		corpo.add_child(VisualCaminhao.estatico(id, false, pintura, sujo))
	return corpo


func _anunciar(corpo: Node3D, id: String) -> void:
	var v: Array = VIDRO.get(id, [])
	if v.is_empty():
		return
	var recado := Label3D.new()
	recado.text = "VENDE-SE\n%s" % Carreira.reais(Carreira.preco_veiculo(id))
	recado.font = Construcoes.FONTE
	recado.font_size = 64
	recado.outline_size = 0
	recado.line_spacing = -14.0
	recado.pixel_size = 0.0024
	recado.modulate = Color(0.93, 0.92, 0.88)
	recado.shaded = true
	recado.double_sided = false
	recado.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	recado.visibility_range_end = 60.0
	recado.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -deg_to_rad(v[2])), Vector3(0.0, v[0], v[1]))
	corpo.add_child(recado)


static func _caixa(corpo: StaticBody3D, centro: Vector3, tamanho: Vector3) -> void:
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	var forma := CollisionShape3D.new()
	forma.shape = caixa
	forma.position = centro
	corpo.add_child(forma)
