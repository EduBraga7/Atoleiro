class_name Pedras
extends StaticBody3D
## Pedras soltas da pista: um corpo só, colisão convexa por pedra e MultiMesh por modelo.

const MODELOS := "res://assets/modelos/pedras.glb"

@export var material: Material


func criar(lista: Array) -> void:
	collision_layer = Terreno.CAMADA_OBSTACULO
	collision_mask = 0
	var malhas: Array[Mesh] = []
	var formas: Array[ConvexPolygonShape3D] = []
	var cena := (load(MODELOS) as PackedScene).instantiate()
	for i in 4:
		var malha := (cena.get_node("Pedra%d" % i) as MeshInstance3D).mesh
		malhas.append(malha)
		formas.append(malha.create_convex_shape(true, true))
	cena.free()

	var por_modelo: Array[Array] = [[], [], [], []]
	for p: Array in lista:
		var esc := float(p[3])
		var base := Basis.from_euler(Vector3(deg_to_rad(p[5]), deg_to_rad(p[4]), 0.0))
		var modelo := int(p[6])
		var t := Transform3D(base, Vector3(p[0], p[1], p[2]))
		var colisao := CollisionShape3D.new()
		# Forma em tamanho real em vez de nó com escala: mais barato e sem aviso do Jolt.
		var forma := ConvexPolygonShape3D.new()
		var pontos := formas[modelo].points
		for i in pontos.size():
			pontos[i] *= esc
		forma.points = pontos
		colisao.shape = forma
		colisao.transform = t
		add_child(colisao)
		por_modelo[modelo].append(Transform3D(base.scaled(Vector3.ONE * esc), t.origin))

	for i in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malhas[i]
		mm.instance_count = por_modelo[i].size()
		for j in por_modelo[i].size():
			mm.set_instance_transform(j, por_modelo[i][j])
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		no.material_override = material
		add_child(no)
