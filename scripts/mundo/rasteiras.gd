class_name Rasteiras
extends Node3D
## Plantas baixas da mata, prontas do gerador em blocos: aqui só se monta o MultiMesh.

const MODELOS := "res://assets/modelos/rasteiras.glb"
const ALCANCE := 50.0
const FLOATS := 12

@export var material: ShaderMaterial

var foco: Node3D


func criar(terreno: Terreno) -> void:
	if not terreno.dados.has("rasteiras"):
		set_process(false)
		return
	var info: Dictionary = terreno.dados["rasteiras"]
	var numeros := Terreno.ler_mapa(terreno.pasta + "/rasteiras.bin", int(info["total"]) * FLOATS * 4).to_float32_array()
	terreno.ligar_material(material)
	material.set_shader_parameter("alcance", ALCANCE)
	var malhas: Array[Mesh] = []
	var cena := (load(MODELOS) as PackedScene).instantiate()
	for nome: String in info["nomes"]:
		malhas.append((cena.get_node(nome) as MeshInstance3D).mesh)
	cena.free()
	var folga := float(info["bloco"]) * 0.71
	for g: Array in info["grupos"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malhas[int(g[2])]
		mm.instance_count = int(g[4])
		mm.buffer = numeros.slice(int(g[3]) * FLOATS, (int(g[3]) + int(g[4])) * FLOATS)
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		no.material_override = material
		no.visibility_range_end = ALCANCE + folga
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(no)


func _process(_dt: float) -> void:
	if is_instance_valid(foco):
		material.set_shader_parameter("caminhao", foco.global_position)
