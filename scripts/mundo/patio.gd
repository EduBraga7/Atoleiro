class_name Patio
extends Node3D
## Veículos que não estão rodando, parados no pátio da oficina: os do jogador e os que estão à venda.

## Lugar do recado no para-brisa: [altura, z, inclinação do vidro em graus].
const VIDRO := {"tropeiro": [2.18, -1.25, 21.0], "mutuca": [1.60, -0.835, 20.0], "boiadeiro": [2.58, -3.735, 9.0]}

var _terreno: Terreno
var _feito := []


func ligar(terreno: Terreno) -> void:
	_terreno = terreno
	Config.vestiu.connect(_arrumar)
	Carreira.frota_mudou.connect(_arrumar)
	_arrumar()


func _arrumar() -> void:
	var fora := Config.veiculos().filter(func(id: String) -> bool: return id != Config.veiculo)
	var estado := [fora, Carreira.ativa, Carreira.frota.keys()]
	if estado == _feito:
		return
	_feito = estado
	for no in get_children():
		remove_child(no)
		no.queue_free()
	var vagas: Array = Carreira.valor("oficina", "vagas")
	for i in mini(vagas.size(), fora.size()):
		_estacionar(fora[i], vagas[i])


func _estacionar(id: String, vaga: Array) -> void:
	var x := float(vaga[0])
	var z := float(vaga[1])
	var corpo := StaticBody3D.new()
	corpo.collision_layer = Terreno.CAMADA_OBSTACULO
	corpo.collision_mask = 0
	corpo.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(vaga[2])), Vector3(x, _terreno.altura(x, z), z))
	add_child(corpo)
	for c: Array in Config.ficha("colisoes", id):
		_caixa(corpo, Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]))
	var raio := Config.de_outro(id, "roda", "raio")
	for eixo: Array in Config.ficha("eixos", id):
		_caixa(corpo, Vector3(0.0, raio, eixo[0]), Vector3(float(eixo[1]) * 2.0 + 0.3, raio * 1.9, raio * 1.6))
	if DisplayServer.get_name() == "headless":
		return
	corpo.add_child(VisualCaminhao.estatico(id, Carreira.ativa and (Carreira.frota.get(id, {}).get("melhorias", []) as Array).has("pneu")))
	if Carreira.ativa and not Carreira.possui(id):
		var v: Array = VIDRO[id]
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


func _caixa(corpo: StaticBody3D, centro: Vector3, tamanho: Vector3) -> void:
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	var forma := CollisionShape3D.new()
	forma.shape = caixa
	forma.position = centro
	corpo.add_child(forma)
