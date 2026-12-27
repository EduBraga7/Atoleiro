class_name VisualCaminhao
extends Node3D
## Liga o modelo 3D à física: materiais, rodas, eixos, volante, luzes e sujeira.
## Os nomes de material e de peça são contrato com os geradores em ferramentas/ (gerar_caminhao.py e irmãos).

const MODELOS := "res://assets/modelos/%s.glb"
const SHADER := preload("res://shaders/lataria.gdshader")

## cor, rugosidade, metal, verniz, veio, desgaste
const MATERIAIS := {
	"Pintura": [Color("1f4e63"), 0.42, 0.0, 0.85, 0.0, 0.25],
	"Creme": [Color("d9c99f"), 0.45, 0.0, 0.6, 0.0, 0.3],
	"Borracha": [Color("1c1b1a"), 0.8, 0.0, 0.0, 0.0, 0.2],
	"Pneu": [Color("201e1c"), 0.88, 0.0, 0.0, 0.0, 0.3],
	"Aco": [Color("2b2c2e"), 0.55, 0.35, 0.0, 0.0, 0.5],
	"Cromo": [Color("c9c9c6"), 0.16, 1.0, 0.0, 0.0, 0.3],
	"Madeira": [Color("7a5030"), 0.75, 0.0, 0.0, 1.0, 0.4],
	"Filete": [Color("ffffff"), 0.5, 0.0, 0.25, 0.0, 0.4],
	"Farol": [Color("e8e6dc"), 0.06, 0.1, 1.0, 0.0, 0.0],
	"Lanterna": [Color("7a0c0a"), 0.12, 0.0, 1.0, 0.0, 0.0],
	"Pisca": [Color("c65a10"), 0.12, 0.0, 1.0, 0.0, 0.0],
	"Re": [Color("d8d8d4"), 0.12, 0.0, 1.0, 0.0, 0.0],
	"Interior": [Color("4a3527"), 0.8, 0.0, 0.0, 0.0, 0.3],
	"Banco": [Color("6d3b22"), 0.6, 0.0, 0.1, 0.0, 0.5],
	"Placa": [Color("b9bab6"), 0.4, 0.2, 0.0, 0.0, 0.2],
	"Espelho": [Color("6f7678"), 0.03, 1.0, 0.0, 0.0, 0.0],
	"Amarelo": [Color("c98a1e"), 0.45, 0.0, 0.5, 0.0, 0.4],
	"Miolo": [Color("b98a58"), 0.8, 0.0, 0.0, 0.6, 0.3],
	"Vidro": [Color("10171a"), 0.08, 0.0, 0.8, 0.0, 0.0],
	"Pano": [Color("b3341c"), 0.9, 0.0, 0.0, 0.0, 0.0],
	"Tomate": [Color("a51d10"), 0.3, 0.0, 0.5, 0.0, 0.0],
	"Folha": [Color("4c6a24"), 0.7, 0.0, 0.0, 0.0, 0.0],
	"Isopor": [Color("dadbd8"), 0.6, 0.0, 0.0, 0.0, 0.2],
	"Bronze": [Color("a8752f"), 0.34, 1.0, 0.0, 0.0, 0.5],
	"Verde": [Color("2c4a38"), 0.42, 0.0, 0.5, 0.0, 0.5],
	"Azul": [Color("245a86"), 0.45, 0.0, 0.5, 0.0, 0.6],
	"Lona": [Color("4b5136"), 0.88, 0.0, 0.0, 0.0, 0.2],
	"Mostrador": [Color("e6dcc0"), 0.5, 0.0, 0.6, 0.0, 0.1],
}

## Voltas do volante para cada ângulo da roda.
const VOLTAS := 9.0
const VAPOR := Color(0.86, 0.86, 0.84)
const FUMACA := Color(0.10, 0.09, 0.085)

var _caminhao: Caminhao
## Tudo que muda com o veículo mora aqui dentro.
var _raiz: Node3D
var _materiais := {}
var _sujo := -1.0
var _molhado := -1.0
var _cubos: Array[Node3D] = []
var _giros: Array[MeshInstance3D] = []
var _eixos: Array[Node3D] = []
var _centros := PackedVector3Array()
var _volante: MeshInstance3D
var _volante_base := Basis.IDENTITY
## Só nasce quando alguém pega o veículo: a frota parada fica com a cabine vazia.
var _motorista: Motorista
var _farois: Array[SpotLight3D] = []
var _luz_painel: OmniLight3D
var _luz_atras: OmniLight3D
## Vapor do capô com a mecânica avariada, e em que avaria ele começa e escurece.
var _vapor: GPUParticles3D
var _vapor_de := 1.0
var _fumaca_de := 1.0


func _ready() -> void:
	_caminhao = get_parent() as Caminhao
	set_physics_process(false)
	set_process(false)
	if DisplayServer.get_name() == "headless":
		return
	_caminhao.montou.connect(_montar)
	_caminhao.calcou.connect(_calcar)
	_caminhao.dormiu.connect(_descansar)


func _montar() -> void:
	if _raiz != null:
		_raiz.queue_free()
	_sujo = -1.0
	_cubos.clear()
	_giros.clear()
	_eixos.clear()
	_farois.clear()
	_motorista = null
	_raiz = Node3D.new()
	add_child(_raiz)
	var ficha := _caminhao.ficha
	_materiais = _criar_materiais(ficha.id)
	if _caminhao.pintura != "":
		for lugar: String in ["", "_roda", "_eixo", "_dentro"]:
			(_materiais["Pintura" + lugar] as ShaderMaterial).set_shader_parameter("cor", Color(_caminhao.pintura))
	var modelo := _abrir_modelo(ficha.id, _materiais)
	_raiz.add_child(modelo)
	_volante = modelo.get_node("Volante")
	_volante_base = _volante.basis
	_centros.resize(_caminhao.rodas.size())
	for i in _caminhao.rodas.size():
		var cubo := Node3D.new()
		_raiz.add_child(cubo)
		var giro := MeshInstance3D.new()
		cubo.add_child(giro)
		_cubos.append(cubo)
		_giros.append(giro)
	for i in _caminhao.rodas.size() / 2:
		_eixos.append(_eixo_do(modelo, _caminhao.rodas[i * 2].dianteira, i == 0 or _caminhao.rodas[i * 2 - 1].dianteira != _caminhao.rodas[i * 2].dianteira))
	_calcar()
	_criar_luzes()
	_criar_vapor()
	var relogios := Mostradores.new()
	relogios.caminhao = _caminhao
	_raiz.add_child(relogios)
	set_physics_process(true)
	set_process(true)


## O modelo traz um eixo da frente e um de trás; os outros são cópias.
static func _eixo_do(modelo: Node, dianteiro: bool, primeiro: bool) -> Node3D:
	var original := modelo.get_node("EixoDianteiro" if dianteiro else "EixoTraseiro") as Node3D
	if primeiro:
		return original
	var copia := original.duplicate() as Node3D
	modelo.add_child(copia)
	return copia


## Abre o modelo com os materiais do jogo. As rodas ficam escondidas e servem de molde.
static func _abrir_modelo(id: String, materiais: Dictionary) -> Node3D:
	var modelo := (load(MODELOS % Config.ficha("modelo", id)) as PackedScene).instantiate() as Node3D
	_vestir(modelo, materiais)
	for nome: String in ["RodaDianteira", "RodaTraseira", "RodaDianteiraLama", "RodaTraseiraLama"]:
		(modelo.get_node(nome) as Node3D).hide()
	return modelo


## Veículo parado no pátio da oficina ou largado no mato: só o modelo, apoiado nas molas, sem física nem luz.
static func estatico(id: String, lameiro: bool, pintura := "", sujo := 0.06) -> Node3D:
	var materiais := _criar_materiais(id)
	for m: Material in materiais.values():
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("sujeira", sujo)
	if pintura != "":
		(materiais["Pintura"] as ShaderMaterial).set_shader_parameter("cor", Color(pintura))
		(materiais["Pintura"] as ShaderMaterial).set_shader_parameter("desgaste", 1.0)
		(materiais["Pintura"] as ShaderMaterial).set_shader_parameter("verniz", 0.0)
	var modelo := _abrir_modelo(id, materiais)
	var eixos: Array = Config.ficha("eixos", id)
	# Vazio e parado, o cubo fica à altura do raio do pneu, menos o amasso da borracha.
	var altura := Config.de_outro(id, "roda", "raio") - 0.01
	var antes := false
	for i in eixos.size():
		var vira: bool = eixos[i][2] > 0 if (eixos[i] as Array).size() > 2 else i == 0
		_eixo_do(modelo, vira, i == 0 or vira != antes).position = Vector3(0.0, altura, eixos[i][0])
		for lado: float in [-1.0, 1.0]:
			var roda := MeshInstance3D.new()
			_por_pneu(roda, modelo, vira, lameiro)
			roda.name = "Pneu%d%s" % [i, "E" if lado < 0.0 else "D"]
			roda.position = Vector3(lado * float(eixos[i][1]), altura, eixos[i][0])
			roda.rotation = Vector3(float(i) * 0.7 + lado, 0.0 if lado > 0.0 else PI, 0.0)
			modelo.add_child(roda)
		antes = vira
	return modelo


static func _por_pneu(roda: MeshInstance3D, modelo: Node, dianteira: bool, lameiro: bool) -> void:
	var molde := modelo.get_node(("RodaDianteira" if dianteira else "RodaTraseira") + ("Lama" if lameiro else "")) as MeshInstance3D
	roda.mesh = molde.mesh
	for s in molde.mesh.get_surface_count():
		roda.set_surface_override_material(s, molde.get_surface_override_material(s))


## Põe o pneu original ou o lameiro, conforme a oficina.
func _calcar() -> void:
	if _raiz == null:
		return
	for i in _giros.size():
		_por_pneu(_giros[i], _raiz.get_child(0), _caminhao.rodas[i].dianteira, _caminhao.melhorias.has("pneu"))


## Material do caminhão pelo nome; as cargas usam os mesmos.
static func criar_material(nome: String, altura := 0.0) -> ShaderMaterial:
	var d: Array = MATERIAIS[nome]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("cor", d[0])
	m.set_shader_parameter("rugosidade", d[1])
	m.set_shader_parameter("metal", d[2])
	m.set_shader_parameter("verniz", d[3])
	m.set_shader_parameter("veio", d[4])
	m.set_shader_parameter("desgaste", d[5])
	m.set_shader_parameter("altura_base", altura)
	return m


static func _criar_materiais(id: String) -> Dictionary:
	var materiais := {}
	for nome: String in MATERIAIS:
		materiais[nome] = criar_material(nome)
	(materiais["Pintura"] as ShaderMaterial).set_shader_parameter("cor", Color(Config.ficha("pintura", id) as String))
	var filete := materiais["Filete"] as ShaderMaterial
	filete.set_shader_parameter("usa_textura", true)
	filete.set_shader_parameter("textura", load("res://assets/texturas/filete.png"))
	(materiais["Pneu"] as ShaderMaterial).set_shader_parameter("barro_extra", 0.12)
	var vidro := StandardMaterial3D.new()
	vidro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidro.albedo_color = Color(0.05, 0.07, 0.065, 0.28)
	vidro.roughness = 0.04
	vidro.metallic_specular = 0.7
	vidro.cull_mode = BaseMaterial3D.CULL_DISABLED
	materiais["Vidro"] = vidro
	# Variante por contexto: roda usa altura fixa; dentro da cabine quase não suja.
	for nome: String in MATERIAIS:
		if nome == "Vidro":
			continue
		for lugar: Array in [["_roda", 0.35], ["_eixo", 0.5], ["_dentro", 3.0]]:
			var copia := (materiais[nome] as ShaderMaterial).duplicate() as ShaderMaterial
			copia.set_shader_parameter("peso_altura", 0.0)
			copia.set_shader_parameter("altura_base", lugar[1])
			materiais[nome + (lugar[0] as String)] = copia
	return materiais


static func _vestir(raiz: Node, materiais: Dictionary) -> void:
	for no: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		var lugar := ""
		if no.name.begins_with("Roda"):
			lugar = "_roda"
		elif no.name.begins_with("Eixo"):
			lugar = "_eixo"
		elif no.name == "Interior" or no.name == "Volante":
			lugar = "_dentro"
		for i in no.mesh.get_surface_count():
			var original := no.mesh.surface_get_material(i)
			var nome := original.resource_name if original != null else "Aco"
			if not materiais.has(nome):
				nome = "Aco"
			no.set_surface_override_material(i, materiais[nome if nome == "Vidro" else nome + lugar])


func _criar_luzes() -> void:
	var lugar := _caminhao.ficha.ponto("farol")
	for lado: float in [-1.0, 1.0]:
		var f := SpotLight3D.new()
		f.position = Vector3(lugar.x * lado, lugar.y, lugar.z)
		f.rotation_degrees = Vector3(-4.0, -lado * 1.6, 0.0)
		f.light_color = Color(1.0, 0.86, 0.66)
		f.light_energy = 30.0
		f.spot_range = 75.0
		f.spot_angle = 31.0
		f.spot_angle_attenuation = 1.4
		f.spot_attenuation = 1.1
		f.light_volumetric_fog_energy = 1.6
		f.shadow_enabled = true
		f.shadow_bias = 0.05
		f.visible = false
		_raiz.add_child(f)
		_farois.append(f)
	_luz_painel = OmniLight3D.new()
	_luz_painel.position = _caminhao.ficha.ponto("olho") + Vector3(0.0, -0.14, -0.42)
	_luz_painel.light_color = Color(1.0, 0.7, 0.4)
	_luz_painel.light_energy = 0.12
	_luz_painel.omni_range = 0.9
	# Sem brilho: ela aparecia espelhada no para-brisa, como uma bolinha acesa na estrada.
	_luz_painel.light_specular = 0.0
	_luz_painel.visible = false
	_raiz.add_child(_luz_painel)
	_luz_atras = OmniLight3D.new()
	_luz_atras.position = _caminhao.ficha.ponto("lanterna")
	_luz_atras.light_color = Color(1.0, 0.12, 0.06)
	_luz_atras.omni_range = 4.0
	_luz_atras.visible = false
	_raiz.add_child(_luz_atras)


## Sai das frestas do capô (ponto `capo` da ficha). Fica solto no mundo: andando, vira rastro.
func _criar_vapor() -> void:
	_vapor_de = _caminhao.ficha.numero("mecanica", "vapor_de")
	_fumaca_de = _caminhao.ficha.numero("mecanica", "fumaca_de")
	var vao: Array = _caminhao.ficha.medida("capo_vao")
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(float(vao[0]) * 0.5, 0.03, float(vao[1]) * 0.5)
	m.direction = Vector3.UP
	m.spread = 18.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.3
	m.gravity = Vector3(0.25, 0.55, 0.1)
	m.damping_min = 0.2
	m.damping_max = 0.5
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -14.0
	m.angular_velocity_max = 14.0
	m.scale_min = 0.45
	m.scale_max = 0.9
	var cresce := Curve.new()
	cresce.max_value = 3.4
	cresce.add_point(Vector2(0.0, 0.5))
	cresce.add_point(Vector2(1.0, 3.4))
	var curva := CurveTexture.new()
	curva.curve = cresce
	m.scale_curve = curva
	var some := Gradient.new()
	some.set_color(0, Color(1, 1, 1, 0.0))
	some.set_color(1, Color(1, 1, 1, 0.0))
	some.add_point(0.08, Color(1, 1, 1, 0.95))
	some.add_point(0.45, Color(1, 1, 1, 0.55))
	var cor := GradientTexture1D.new()
	cor.gradient = some
	m.color_ramp = cor
	var nuvem := QuadMesh.new()
	nuvem.size = Vector2.ONE
	nuvem.material = EfeitosRodas.material_nuvem(VAPOR, 0.35)
	_vapor = GPUParticles3D.new()
	_vapor.process_material = m
	_vapor.draw_pass_1 = nuvem
	_vapor.amount = 110
	_vapor.lifetime = 2.8
	_vapor.local_coords = false
	_vapor.emitting = false
	_vapor.visibility_aabb = AABB(Vector3(-10, -3, -10), Vector3(20, 14, 20))
	_vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vapor.position = _caminhao.ficha.ponto("capo")
	_raiz.add_child(_vapor)


## Quanto pior a mecânica e mais fundo o pé, mais sai; perto do fim escurece de óleo queimado.
func _vaporizar() -> void:
	var a := _caminhao.avaria
	var tr := _caminhao.transmissao
	var quente := a >= _vapor_de and tr.vivo()
	_vapor.emitting = quente
	if not quente:
		return
	_vapor.amount_ratio = clampf(0.25 + 0.5 * inverse_lerp(_vapor_de, 1.0, a) + 0.35 * tr.acelerador, 0.0, 1.0)
	var m := (_vapor.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	m.albedo_color = VAPOR.lerp(FUMACA, smoothstep(_fumaca_de - 0.12, 0.95, a))


func _physics_process(_dt: float) -> void:
	for i in _cubos.size():
		var r := _caminhao.rodas[i]
		var centro := r.position - Vector3(0.0, r.extensao, 0.0)
		_centros[i] = centro
		var virada := PI if r.esquerda else 0.0
		_cubos[i].transform = Transform3D(Basis(Vector3.UP, r.angulo + virada), centro)
		# Roda andando para a frente (-Z) gira negativo em X; no lado virado, o contrário.
		_giros[i].basis = Basis(Vector3.RIGHT, r.rotacao if r.esquerda else -r.rotacao)
	for i in _eixos.size():
		_por_eixo(_eixos[i], _centros[i * 2], _centros[i * 2 + 1])
	_volante.basis = _volante_base * Basis(Vector3.UP, _caminhao.angulo_volante * VOLTAS)
	if _dt > 0.0 and _motorista != null and _motorista.visible:
		_motorista.sentir(_dt)


func _por_eixo(eixo: Node3D, e: Vector3, d: Vector3) -> void:
	var inclina := atan2(d.y - e.y, d.x - e.x)
	eixo.transform = Transform3D(Basis(Vector3.BACK, inclina), (e + d) * 0.5)


func _process(dt: float) -> void:
	_barrear()
	_dirigir(dt)
	_vaporizar()
	var ligado := _caminhao.farol
	for f in _farois:
		f.visible = ligado
	_luz_painel.visible = ligado
	var freio := _caminhao.freando
	var re := _caminhao.transmissao.marcha < 0
	_luz_atras.visible = ligado or freio
	_luz_atras.light_energy = 0.8 if freio else 0.15
	_acender("Farol", Color(1.0, 0.9, 0.72), 9.0 if ligado else 0.0)
	_acender("Lanterna", Color(1.0, 0.05, 0.02), 5.0 if freio else (1.2 if ligado else 0.0))
	_acender("Re", Color(1.0, 1.0, 0.95), 3.0 if re else 0.0)
	_acender("Pisca", Color(1.0, 0.4, 0.05), 0.8 if ligado else 0.0)
	_acender("Mostrador_dentro", Color(1.0, 0.75, 0.4), 0.5 if ligado else 0.0)


## Motorista no banco só com o veículo na mão de alguém.
func _dirigir(dt: float) -> void:
	var tem := _caminhao.tem_motorista()
	if tem and _motorista == null:
		_motorista = Motorista.new()
		_raiz.add_child(_motorista)
		_motorista.montar(_caminhao, _raiz.get_child(0) as Node3D, _volante, _volante_base)
	if _motorista == null:
		return
	_motorista.visible = tem
	if tem:
		_motorista.animar(dt)


## Barro e molhado são de cada veículo: só reescreve o material quando mudou de verdade.
func _barrear() -> void:
	if absf(_caminhao.sujeira - _sujo) < 0.004 and absf(_caminhao.molhado - _molhado) < 0.01:
		return
	_sujo = _caminhao.sujeira
	_molhado = _caminhao.molhado
	for m: Material in _materiais.values():
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("sujeira", _sujo)
			(m as ShaderMaterial).set_shader_parameter("molhado", _molhado)


func _descansar(sim: bool) -> void:
	if _raiz == null:
		return
	if sim:
		_physics_process(0.0)
		_process(0.0)
		_vapor.emitting = false
	set_physics_process(not sim)
	set_process(not sim)


func _acender(nome: String, cor: Color, forca: float) -> void:
	var m := _materiais.get(nome) as ShaderMaterial
	if m != null:
		m.set_shader_parameter("cor_luz", cor)
		m.set_shader_parameter("luz", forca)
