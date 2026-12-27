class_name Pedras
extends Node3D
## Pedras soltas: colisão convexa só perto dos veículos e MultiMesh por modelo e por pedaço do mapa.

const MODELOS := "res://assets/modelos/pedras.glb"
## Lado do pedaço desenhado junto (m) e até onde a pedra ainda se vê.
const PEDACO := 128.0
const ALCANCE := 420.0

@export var material: Material

var _pontos: Array[PackedVector3Array] = []


func criar(lista: Array) -> void:
	var malhas: Array[Mesh] = []
	var cena := (load(MODELOS) as PackedScene).instantiate()
	for i in 4:
		var malha := (cena.get_node("Pedra%d" % i) as MeshInstance3D).mesh
		malhas.append(malha)
		_pontos.append(malha.create_convex_shape(true, true).points)
	cena.free()

	var blocos := {}
	var pedacos := {}
	for p: Array in lista:
		var k := ColisaoPerto.chave(p[0], p[2])
		if not blocos.has(k):
			blocos[k] = []
		(blocos[k] as Array).append(p)
		var q := Vector3i(floori(float(p[0]) / PEDACO), floori(float(p[2]) / PEDACO), int(p[6]))
		if not pedacos.has(q):
			pedacos[q] = []
		(pedacos[q] as Array).append(p)
	var colisao := ColisaoPerto.new()
	colisao.preparar(blocos, _colidir)
	add_child(colisao)
	if DisplayServer.get_name() == "headless":
		return
	for q: Vector3i in pedacos:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malhas[q.z]
		mm.instance_count = (pedacos[q] as Array).size()
		var meio := Vector3((q.x + 0.5) * PEDACO, pedacos[q][0][1], (q.y + 0.5) * PEDACO)
		for j in mm.instance_count:
			var p: Array = pedacos[q][j]
			mm.set_instance_transform(j, Transform3D(_base(p).scaled(Vector3.ONE * float(p[3])), Vector3(p[0], p[1], p[2]) - meio))
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		no.material_override = material
		no.position = meio
		no.visibility_range_end = ALCANCE
		add_child(no)


static func _base(p: Array) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(p[5]), deg_to_rad(p[4]), 0.0))


func _colidir(corpo: StaticBody3D, lista: Array) -> void:
	for p: Array in lista:
		# Forma em tamanho real em vez de nó com escala: mais barato e sem aviso do Jolt.
		var forma := ConvexPolygonShape3D.new()
		var pontos := _pontos[int(p[6])].duplicate()
		for i in pontos.size():
			pontos[i] *= float(p[3])
		forma.points = pontos
		var dono := corpo.create_shape_owner(corpo)
		corpo.shape_owner_add_shape(dono, forma)
		corpo.shape_owner_set_transform(dono, Transform3D(_base(p), Vector3(p[0], p[1], p[2])))
