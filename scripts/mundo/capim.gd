class_name Capim
extends MultiMeshInstance3D
## Touceiras de capim numa janela que acompanha o foco (posição resolvida no shader).

## Perto: janela pequena com lâmina fina e curva. Longe: menos lâminas, mais largas e retas.
const LAMINAS_PERTO := 15
const LAMINAS_LONGE := 9
const PERTO := 26.0
const QUANTAS_PERTO := 13500

@export var quantidade := 26000
@export var janela := 70.0

var foco: Node3D

var _perto: MultiMeshInstance3D
var _material: ShaderMaterial
var _material_perto: ShaderMaterial


func criar(terreno: Terreno, material: ShaderMaterial) -> void:
	_material = material
	_material_perto = material.duplicate() as ShaderMaterial
	_perto = MultiMeshInstance3D.new()
	add_child(_perto)
	_semear(_perto, terreno, _material_perto, PERTO, QUANTAS_PERTO, LAMINAS_PERTO, 5, Vector2(0.0035, 0.0075))
	_semear(self, terreno, material, janela, quantidade, LAMINAS_LONGE, 3, Vector2(0.008, 0.013))


## Fração das touceiras que é desenhada.
func densidade(fracao: float) -> void:
	for no: MultiMeshInstance3D in [self, _perto]:
		if no != null and no.multimesh != null:
			no.multimesh.visible_instance_count = int(no.multimesh.instance_count * fracao)


func _semear(no: MultiMeshInstance3D, terreno: Terreno, material: ShaderMaterial, lado: float, quantas: int, laminas: int, cortes: int, larguras: Vector2) -> void:
	terreno.ligar_material(material)
	material.set_shader_parameter("janela", lado)
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _touceira(sorte, laminas, cortes, larguras)
	mm.instance_count = quantas
	for i in quantas:
		var base := Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3.ONE * sorte.randf_range(0.8, 1.2))
		mm.set_instance_transform(i, Transform3D(base,
			Vector3(sorte.randf() * lado, 0.0, sorte.randf() * lado)))
	no.multimesh = mm
	no.material_override = material
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var meio := terreno.tamanho() * 0.5
	no.custom_aabb = AABB(Vector3(-meio, -20, -meio), Vector3(meio * 2.0, 260, meio * 2.0))


func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _material == null:
		return
	# Centro um pouco à frente da câmera: capim atrás dela é desperdício.
	var frente := -camera.global_basis.z
	frente.y = 0.0
	frente = frente.normalized()
	for par: Array in [[_material, janela], [_material_perto, PERTO]]:
		var p := camera.global_position + frente * (par[1] as float) * 0.3
		(par[0] as ShaderMaterial).set_shader_parameter("centro", Vector2(p.x, p.z))
		if is_instance_valid(foco):
			(par[0] as ShaderMaterial).set_shader_parameter("caminhao", foco.global_position)


func _touceira(sorte: RandomNumberGenerator, laminas: int, cortes: int, larguras: Vector2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for folha in laminas:
		var a := sorte.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		var lado := Vector3(-dir.z, 0.0, dir.x)
		var alt := sorte.randf_range(0.16, 0.50)
		var tomba := sorte.randf_range(0.08, 0.40)
		var larg := sorte.randf_range(larguras.x, larguras.y)
		var pe := dir * sorte.randf_range(0.0, 0.24)
		for s in cortes:
			var t := float(s) / (cortes - 1)
			var c := pe + dir * tomba * t * t + Vector3.UP * alt * (t - 0.18 * t * t)
			var w := larg * (1.0 - t * t * 0.96)
			for q: float in [-1.0, 1.0]:
				st.set_normal((dir + lado * q * 0.5).normalized())
				st.set_uv(Vector2(q * 0.5 + 0.5, t))
				st.add_vertex(c + lado * w * q)
		for s in cortes - 1:
			var b := n + s * 2
			for ind: int in [b, b + 1, b + 2, b + 2, b + 1, b + 3]:
				st.add_index(ind)
		n += cortes * 2
	return st.commit()
