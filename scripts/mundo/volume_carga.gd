class_name VolumeCarga
extends RigidBody3D
## Um volume de carga solto: na carroceria sem cinta, ou caído no chão.

signal bateu(forca: float, onde: Vector3)

const CAMADA := 8

## Caminhão de onde saiu: bater nele não conta como batida.
var dono: Node3D
var _antes := Vector3.ZERO
var _espera := 0.4


func preparar(massa: float, forma: Shape3D, giro_forma: Basis, atrito: float, malha: Mesh) -> void:
	mass = massa
	collision_layer = CAMADA
	collision_mask = Terreno.CAMADA_CHAO | Terreno.CAMADA_OBSTACULO | 4 | CAMADA
	var material := PhysicsMaterial.new()
	material.friction = atrito
	physics_material_override = material
	angular_damp = 0.3
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	colisao.basis = giro_forma
	add_child(colisao)
	if malha != null:
		var visual := MeshInstance3D.new()
		visual.mesh = malha
		add_child(visual)


func _physics_process(dt: float) -> void:
	_espera -= dt
	var tranco := (linear_velocity - _antes).length()
	_antes = linear_velocity
	if tranco > 0.9 and _espera <= 0.0:
		_espera = 0.18
		bateu.emit(clampf(tranco / 4.0, 0.1, 1.0), global_position)
