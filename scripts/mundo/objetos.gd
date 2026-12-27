class_name Objetos
extends RefCounted
## Modelos de carga, ancoragem e gancho, já com os materiais do jogo.
## Os nomes vêm de ferramentas/gerar_objetos.py.

const MODELO := "res://assets/modelos/objetos.glb"
const PISOS := "res://assets/texturas/pisos/"
const SHADER_CARGA := preload("res://shaders/carga.gdshader")

## textura, escala, tinta, força da normal, variação entre peças, barro no pé
const TEXTURADOS := {
	"Juta": ["juta", 2.6, Color(1, 1, 1), 0.9, 0.0, 0.0],
	"Telha": ["telha", 1.6, Color(1, 1, 1), 0.5, 1.0, 0.0],
	"Casca": ["casca", 0.9, Color(0.95, 0.95, 0.95), 1.1, 0.0, 0.0],
	"Saco": ["juta", 3.4, Color(2.1, 2.3, 2.6), 0.5, 0.0, 0.0],
	"Kraft": ["reboco", 1.3, Color(0.66, 0.50, 0.34), 0.35, 0.6, 0.0],
	"Tijolo": ["telha", 2.2, Color(1.05, 0.92, 0.85), 0.6, 1.0, 0.0],
	"Brita": ["pedra", 1.4, Color(0.95, 1.02, 1.1), 0.9, 1.0, 0.0],
	"Concreto": ["pedra", 0.8, Color(1.15, 1.25, 1.38), 0.35, 0.0, 1.0],
}

static var _malhas := {}


static func malha(nome: String) -> Mesh:
	if _malhas.is_empty():
		_carregar()
	return _malhas[nome]


## Variável estática só some depois do motor: sem isto o jogo fecha acusando recurso preso.
static func esquecer() -> void:
	_malhas.clear()


## Vidro do lampião: brilha sozinho, mais de noite (a luz de verdade é da baliza).
static func _chama() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.78, 0.45)
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission = Color(1.0, 0.55, 0.18)
	m.emission_energy_multiplier = 1.6
	return m


static func _carregar() -> void:
	var materiais := {}
	for m: String in TEXTURADOS:
		var d: Array = TEXTURADOS[m]
		var mat := ShaderMaterial.new()
		mat.shader = SHADER_CARGA
		mat.set_shader_parameter("mapa_cor", load("%s%s_cor.png" % [PISOS, d[0]]))
		mat.set_shader_parameter("mapa_det", load("%s%s_det.png" % [PISOS, d[0]]))
		mat.set_shader_parameter("escala", d[1])
		mat.set_shader_parameter("tinta", d[2])
		mat.set_shader_parameter("forca_normal", d[3])
		mat.set_shader_parameter("variacao", d[4])
		mat.set_shader_parameter("barro_pe", d[5])
		materiais[m] = mat
	var cena := (load(MODELO) as PackedScene).instantiate()
	for no in cena.get_children():
		if not no is MeshInstance3D:
			continue
		var copia := (no as MeshInstance3D).mesh.duplicate() as Mesh
		for s in copia.get_surface_count():
			var original := copia.surface_get_material(s)
			var nome := original.resource_name if original != null else "Aco"
			if not materiais.has(nome):
				if nome == "Chama":
					materiais[nome] = _chama()
				else:
					# Volume no alto da carroceria: a origem dele fica bem acima do barro.
					materiais[nome] = VisualCaminhao.criar_material(nome, 1.4)
			copia.surface_set_material(s, materiais[nome])
		_malhas[String(no.name)] = copia
	cena.free()
