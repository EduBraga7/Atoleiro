class_name VisualCaminhao
extends Node3D
## Liga o modelo 3D à física: materiais, rodas, eixos, volante, luzes e sujeira.
## Os nomes de material e de peça vêm de ferramentas/gerar_caminhao.py.

const MODELO := "res://assets/modelos/caminhao.glb"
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
	"Mostrador": [Color("e6dcc0"), 0.5, 0.0, 0.6, 0.0, 0.1],
}

var _caminhao: Caminhao
var _materiais := {}
var _cubos: Array[Node3D] = []
var _giros: Array[MeshInstance3D] = []
## As rodas do modelo ficam escondidas e servem de molde.
var _modelos_roda := {}
var _eixo_d: Node3D
var _eixo_t: Node3D
var _volante: Node3D
var _volante_base := Basis.IDENTITY
var _farois: Array[SpotLight3D] = []
var _luz_painel: OmniLight3D
var _luz_atras: OmniLight3D


func _ready() -> void:
	_caminhao = get_parent() as Caminhao
	if DisplayServer.get_name() == "headless":
		set_physics_process(false)
		set_process(false)
		return
	_criar_materiais()
	var modelo := (load(MODELO) as PackedScene).instantiate() as Node3D
	add_child(modelo)
	_vestir(modelo)
	for nome: String in ["RodaDianteira", "RodaTraseira", "RodaDianteiraLama", "RodaTraseiraLama"]:
		var molde := modelo.get_node(nome) as MeshInstance3D
		molde.hide()
		_modelos_roda[nome] = molde
	_eixo_d = modelo.get_node("EixoDianteiro")
	_eixo_t = modelo.get_node("EixoTraseiro")
	_volante = modelo.get_node("Volante")
	_volante_base = _volante.basis
	for i in 4:
		var cubo := Node3D.new()
		add_child(cubo)
		var giro := MeshInstance3D.new()
		cubo.add_child(giro)
		_cubos.append(cubo)
		_giros.append(giro)
	_calcar()
	Carreira.melhorou.connect(func(_id: String) -> void: _calcar())
	_criar_luzes()
	var relogios := Mostradores.new()
	relogios.caminhao = _caminhao
	add_child(relogios)


## Põe o pneu original ou o lameiro, conforme a oficina.
func _calcar() -> void:
	var fim := "Lama" if Carreira.ativa and Carreira.tem("pneu") else ""
	for i in 4:
		var origem := _modelos_roda[("RodaDianteira" if i < 2 else "RodaTraseira") + fim] as MeshInstance3D
		_giros[i].mesh = origem.mesh
		for s in origem.mesh.get_surface_count():
			_giros[i].set_surface_override_material(s, origem.get_surface_override_material(s))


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


func _criar_materiais() -> void:
	for nome: String in MATERIAIS:
		_materiais[nome] = criar_material(nome)
	var filete := _materiais["Filete"] as ShaderMaterial
	filete.set_shader_parameter("usa_textura", true)
	filete.set_shader_parameter("textura", load("res://assets/texturas/filete.png"))
	(_materiais["Pneu"] as ShaderMaterial).set_shader_parameter("barro_extra", 0.12)
	var vidro := StandardMaterial3D.new()
	vidro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidro.albedo_color = Color(0.05, 0.07, 0.065, 0.28)
	vidro.roughness = 0.04
	vidro.metallic_specular = 0.7
	vidro.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materiais["Vidro"] = vidro


func _vestir(raiz: Node) -> void:
	for no: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		var gira := no.name.begins_with("Roda")
		var eixo := no.name.begins_with("Eixo")
		var dentro := no.name == "Interior" or no.name == "Volante"
		for i in no.mesh.get_surface_count():
			var original := no.mesh.surface_get_material(i)
			var nome := original.resource_name if original != null else "Aco"
			var m: Material = _materiais.get(nome, _materiais["Aco"])
			if m is ShaderMaterial and (gira or eixo or dentro):
				# Variante por contexto: roda usa altura fixa; dentro da cabine quase não suja.
				var chave: String = nome + ("_roda" if gira else ("_eixo" if eixo else "_dentro"))
				if not _materiais.has(chave):
					var copia := m.duplicate() as ShaderMaterial
					copia.set_shader_parameter("peso_altura", 0.0)
					copia.set_shader_parameter("altura_base", 0.35 if gira else (0.5 if eixo else 3.0))
					_materiais[chave] = copia
				m = _materiais[chave]
			no.set_surface_override_material(i, m)


func _criar_luzes() -> void:
	for x: float in [-0.78, 0.78]:
		var f := SpotLight3D.new()
		f.position = Vector3(x, 1.23, -2.92)
		f.rotation_degrees = Vector3(-4.0, -x * 2.0, 0.0)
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
		add_child(f)
		_farois.append(f)
	_luz_painel = OmniLight3D.new()
	_luz_painel.position = Vector3(-0.42, 2.0, -0.72)
	_luz_painel.light_color = Color(1.0, 0.7, 0.4)
	_luz_painel.light_energy = 0.12
	_luz_painel.omni_range = 0.9
	_luz_painel.visible = false
	add_child(_luz_painel)
	_luz_atras = OmniLight3D.new()
	_luz_atras.position = Vector3(0.0, 0.9, 4.05)
	_luz_atras.light_color = Color(1.0, 0.12, 0.06)
	_luz_atras.omni_range = 4.0
	_luz_atras.visible = false
	add_child(_luz_atras)


func _physics_process(_dt: float) -> void:
	var centros: Array[Vector3] = []
	for i in 4:
		var r := _caminhao.rodas[i]
		var centro := r.position - Vector3(0.0, r.extensao, 0.0)
		centros.append(centro)
		var virada := PI if r.esquerda else 0.0
		_cubos[i].transform = Transform3D(Basis(Vector3.UP, r.angulo + virada), centro)
		# Roda andando para a frente (-Z) gira negativo em X; no lado virado, o contrário.
		_giros[i].basis = Basis(Vector3.RIGHT, r.rotacao if r.esquerda else -r.rotacao)
	_por_eixo(_eixo_d, centros[0], centros[1])
	_por_eixo(_eixo_t, centros[2], centros[3])
	_volante.basis = _volante_base * Basis(Vector3.UP, _caminhao.angulo_volante * 9.0)


func _por_eixo(eixo: Node3D, e: Vector3, d: Vector3) -> void:
	var inclina := atan2(d.y - e.y, d.x - e.x)
	eixo.transform = Transform3D(Basis(Vector3.BACK, inclina), (e + d) * 0.5)


func _process(_dt: float) -> void:
	RenderingServer.global_shader_parameter_set("sujeira_caminhao", _caminhao.sujeira)
	RenderingServer.global_shader_parameter_set("molhado_caminhao", _caminhao.molhado)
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


func _acender(nome: String, cor: Color, forca: float) -> void:
	var m := _materiais.get(nome) as ShaderMaterial
	if m != null:
		m.set_shader_parameter("cor_luz", cor)
		m.set_shader_parameter("luz", forca)
