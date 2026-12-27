class_name Baliza
extends Node3D
## Quatro estacas com pano vermelho e lampião: onde parar o caminhão para descarregar.

const MEIA_LARGURA := 3.3
const MEIO_COMPRIMENTO := 5.6

var _luzes: Array[OmniLight3D] = []


func montar(terreno: Terreno, x: float, z: float, rumo: float) -> void:
	for no in get_children():
		no.queue_free()
	_luzes.clear()
	var base := Basis(Vector3.UP, rumo)
	for i in 4:
		var lado := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(x, 0.0, z) + base * Vector3(lado * MEIA_LARGURA, 0.0, MEIO_COMPRIMENTO * (-1.0 if i < 2 else 1.0))
		p.y = terreno.altura(p.x, p.z)
		var no := MeshInstance3D.new()
		no.mesh = Objetos.malha("Baliza")
		# O pano sai para fora da vaga; cada estaca um pouco torta, fincada à mão.
		no.transform = Transform3D(base * Basis(Vector3.UP, 0.0 if lado > 0.0 else PI) * Basis(Vector3.RIGHT, 0.03 * sin(i * 2.4)), p)
		add_child(no)
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.62, 0.28)
		luz.omni_range = 6.0
		luz.omni_attenuation = 1.3
		luz.position = no.transform * Vector3(-0.125, 1.0, 0.0)
		add_child(luz)
		_luzes.append(luz)


func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for i in _luzes.size():
		_luzes[i].light_energy = 0.9 + 0.12 * sin(t * 9.0 + i * 2.0) + 0.08 * sin(t * 23.0 + i * 5.0)
