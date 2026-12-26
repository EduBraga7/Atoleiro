class_name Arvores
extends StaticBody3D
## Árvores em MultiMesh, com colisão só no tronco.

## Lado do bloco (m). MultiMesh só é descartado inteiro: blocos pequenos poupam sombra e tela.
const BLOCO := 36.0
const MODELOS := "res://assets/modelos/arvores.glb"

const RAIO_TRONCO := 0.24

@export var material_casca: Material
@export var material_folha: Material


## Onde o guincho prende: o tronco na altura de quem amarra a cinta.
static func pontos_guincho(lista: Array) -> PackedVector3Array:
	var saida := PackedVector3Array()
	for a: Array in lista:
		saida.append(Vector3(a[0], float(a[1]) + Guincho.ALTURA_ARVORE, a[2]))
	return saida


func criar(lista: Array) -> void:
	collision_layer = Terreno.CAMADA_OBSTACULO
	collision_mask = 0
	var cena := (load(MODELOS) as PackedScene).instantiate()
	var tronco := CylinderShape3D.new()
	tronco.radius = RAIO_TRONCO
	tronco.height = 5.0
	var blocos := {}
	for a: Array in lista:
		var base := Basis(Vector3.UP, deg_to_rad(a[4])).scaled(Vector3.ONE * float(a[3]))
		var pos := Vector3(a[0], a[1], a[2])
		var chave := Vector3i(floori(pos.x / BLOCO), floori(pos.z / BLOCO), int(a[5]))
		if not blocos.has(chave):
			blocos[chave] = []
		(blocos[chave] as Array).append(Transform3D(base, pos))
		var colisao := CollisionShape3D.new()
		colisao.shape = tronco
		colisao.position = pos + Vector3.UP * 2.3
		add_child(colisao)
	var malhas: Array[Mesh] = []
	for i in 3:
		var malha := (cena.get_node("Arvore%d" % i) as MeshInstance3D).mesh.duplicate() as Mesh
		for s in malha.get_surface_count():
			var original := malha.surface_get_material(s)
			var folha := original != null and original.resource_name == "Folha"
			malha.surface_set_material(s, material_folha if folha else material_casca)
		malhas.append(malha)
	cena.free()
	for chave: Vector3i in blocos:
		var lugares: Array = blocos[chave]
		var origem := Vector3((chave.x + 0.5) * BLOCO, 0.0, (chave.y + 0.5) * BLOCO)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malhas[chave.z]
		mm.instance_count = lugares.size()
		for j in lugares.size():
			var t: Transform3D = lugares[j]
			t.origin -= origem
			mm.set_instance_transform(j, t)
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		no.position = origem
		add_child(no)
