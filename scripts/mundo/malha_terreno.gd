class_name MalhaTerreno
extends Node3D
## Malha do chão em anéis de detalhe (clipmap) que acompanha um foco.
##
## Todos os anéis andam juntos em passos de 4 m (duas células do anel mais grosso), então nunca
## desalinham; o shader funde a borda de cada anel com o próximo, sem degrau nem buraco.

const CELULAS := 224
const NIVEIS := 5
const CELULA_FINA := 0.125
const PASSO := 4.0

var foco: Node3D

var _material: ShaderMaterial


func preparar(material: ShaderMaterial) -> void:
	_material = material
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for nivel in NIVEIS:
		for quadrante in 4:
			var no := MeshInstance3D.new()
			no.mesh = _criar_quadrante(nivel, quadrante)
			no.material_override = material
			# A altura vem do shader: a caixa de corte precisa cobrir o relevo todo.
			var caixa := no.mesh.get_aabb()
			caixa.position.y = -6.0
			caixa.size.y = 40.0
			no.custom_aabb = caixa
			# Os anéis distantes não projetam sombra útil e custariam caro nas cascatas.
			no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if nivel < 4 \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(no)


func _process(_dt: float) -> void:
	var alvo := Vector3.ZERO
	if is_instance_valid(foco):
		alvo = foco.get_global_transform_interpolated().origin
	else:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			alvo = camera.global_position
	global_position = Vector3(floorf(alvo.x / PASSO) * PASSO, 0.0, floorf(alvo.z / PASSO) * PASSO)
	_material.set_shader_parameter("centro", Vector2(alvo.x, alvo.z))


func _criar_quadrante(nivel: int, quadrante: int) -> ArrayMesh:
	var c := CELULA_FINA * pow(2.0, nivel)
	var meio := CELULAS / 2
	var x0 := -meio if quadrante % 2 == 0 else 0
	var z0 := -meio if quadrante < 2 else 0
	var furo := CELULAS / 4 if nivel > 0 else 0
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var largura := meio + 1
	for j in largura:
		for i in largura:
			verts.append(Vector3((x0 + i) * c, 0.0, (z0 + j) * c))
			uvs.append(Vector2(c, meio * c))
	for j in meio:
		for i in meio:
			var gx := x0 + i
			var gz := z0 + j
			if furo > 0 and gx >= -furo and gx < furo and gz >= -furo and gz < furo:
				continue
			var a := j * largura + i
			indices.append_array([a, a + 1, a + largura, a + 1, a + largura + 1, a + largura])
	var dados := []
	dados.resize(Mesh.ARRAY_MAX)
	dados[Mesh.ARRAY_VERTEX] = verts
	dados[Mesh.ARRAY_TEX_UV] = uvs
	dados[Mesh.ARRAY_INDEX] = indices
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
	return malha
