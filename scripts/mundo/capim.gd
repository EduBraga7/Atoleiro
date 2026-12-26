class_name Capim
extends MultiMeshInstance3D
## Touceiras de capim numa janela que acompanha o foco (posição resolvida no shader).

const LAMINAS := 12

@export var quantidade := 26000
@export var janela := 70.0

var foco: Node3D

var _material: ShaderMaterial


func criar(terreno: Terreno, material: ShaderMaterial) -> void:
	_material = material
	material.set_shader_parameter("mapa_altura", terreno.textura_altura)
	material.set_shader_parameter("mapa_controle", terreno.textura_controle)
	material.set_shader_parameter("sulcos", terreno.sulcos.textura)
	material.set_shader_parameter("lado_metros", terreno.lado * terreno.celula)
	material.set_shader_parameter("lado_amostras", float(terreno.lado))
	material.set_shader_parameter("janela", janela)
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _touceira(sorte)
	mm.instance_count = quantidade
	for i in quantidade:
		var base := Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3.ONE * sorte.randf_range(0.8, 1.2))
		mm.set_instance_transform(i, Transform3D(base,
			Vector3(sorte.randf() * janela, 0.0, sorte.randf() * janela)))
	multimesh = mm
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-500, -20, -500), Vector3(1000, 80, 1000))


func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _material == null:
		return
	# Centro um pouco à frente da câmera: capim atrás dela é desperdício.
	var frente := -camera.global_basis.z
	var p := camera.global_position + Vector3(frente.x, 0.0, frente.z).normalized() * janela * 0.3
	_material.set_shader_parameter("centro", Vector2(p.x, p.z))
	if is_instance_valid(foco):
		_material.set_shader_parameter("caminhao", foco.global_position)


func _touceira(sorte: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for folha in LAMINAS:
		var a := sorte.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		var lado := Vector3(-dir.z, 0.0, dir.x)
		var alt := sorte.randf_range(0.22, 0.52)
		var tomba := sorte.randf_range(0.10, 0.34)
		var larg := sorte.randf_range(0.008, 0.015)
		var pe := dir * sorte.randf_range(0.02, 0.26)
		for s in 4:
			var t := s / 3.0
			var c := pe + dir * tomba * t * t + Vector3.UP * alt * (t - 0.18 * t * t)
			var w := larg * (1.0 - t * t * 0.96)
			for q: float in [-1.0, 1.0]:
				st.set_normal((dir + lado * q * 0.5).normalized())
				st.set_uv(Vector2(q * 0.5 + 0.5, t))
				st.add_vertex(c + lado * w * q)
		for s in 3:
			var b := n + s * 2
			for ind: int in [b, b + 1, b + 2, b + 2, b + 1, b + 3]:
				st.add_index(ind)
		n += 8
	return st.commit()
