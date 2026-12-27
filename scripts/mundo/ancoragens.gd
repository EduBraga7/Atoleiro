class_name Ancoragens
extends Node3D
## Postes de aço chumbados em concreto: ponto firme de guincho onde não há árvore.

const ALTURA_ARGOLA := 0.75
const RAIO := 0.09

var pontos := PackedVector3Array()


func criar(lista: Array) -> void:
	var poste := CylinderShape3D.new()
	poste.radius = 0.12
	poste.height = 1.0
	var base := BoxShape3D.new()
	base.size = Vector3(0.92, 0.4, 0.92)
	for a: Array in lista:
		var pos := Vector3(a[0], a[1], a[2])
		var corpo := StaticBody3D.new()
		corpo.collision_layer = Terreno.CAMADA_OBSTACULO
		corpo.collision_mask = 0
		corpo.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(a[3])), pos)
		pontos.append(pos + Vector3.UP * ALTURA_ARGOLA)
		for forma: Array in [[poste, 0.5], [base, 0.0]]:
			var colisao := CollisionShape3D.new()
			colisao.shape = forma[0]
			colisao.position.y = forma[1]
			corpo.add_child(colisao)
		if DisplayServer.get_name() != "headless":
			var no := MeshInstance3D.new()
			no.mesh = Objetos.malha("Ancora")
			no.visibility_range_end = 260.0
			corpo.add_child(no)
		add_child(corpo)
