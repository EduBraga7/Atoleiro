class_name Ancoragens
extends StaticBody3D
## Postes de aço chumbados em concreto: ponto firme de guincho onde não há árvore.

const ALTURA_ARGOLA := 0.75
const RAIO := 0.09

var pontos := PackedVector3Array()


func criar(lista: Array) -> void:
	collision_layer = Terreno.CAMADA_OBSTACULO
	collision_mask = 0
	var poste := CylinderShape3D.new()
	poste.radius = 0.12
	poste.height = 1.0
	var base := BoxShape3D.new()
	base.size = Vector3(0.92, 0.4, 0.92)
	for a: Array in lista:
		var pos := Vector3(a[0], a[1], a[2])
		var giro := Basis(Vector3.UP, deg_to_rad(a[3]))
		pontos.append(pos + Vector3.UP * ALTURA_ARGOLA)
		for forma: Array in [[poste, 0.5], [base, 0.0]]:
			var colisao := CollisionShape3D.new()
			colisao.shape = forma[0]
			colisao.transform = Transform3D(giro, pos + Vector3.UP * (forma[1] as float))
			add_child(colisao)
		if DisplayServer.get_name() != "headless":
			var no := MeshInstance3D.new()
			no.mesh = Objetos.malha("Ancora")
			no.transform = Transform3D(giro, pos)
			add_child(no)
