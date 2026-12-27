class_name EfeitosRodas
extends Node3D
## Barro, poeira e água jogados pelas rodas.

var _caminhao: Caminhao
var _barro: Array[GPUParticles3D] = []
var _poeira: Array[GPUParticles3D] = []
var _agua: Array[GPUParticles3D] = []


func _ready() -> void:
	_caminhao = get_parent() as Caminhao
	set_physics_process(false)
	if DisplayServer.get_name() == "headless":
		return
	_caminhao.montou.connect(_criar_todas)
	_caminhao.dormiu.connect(func(sim: bool) -> void:
		set_physics_process(not sim)
		for p in _barro + _poeira + _agua:
			p.emitting = false
			p.visible = not sim)


## Um jogo de partículas por roda do veículo.
func _criar_todas() -> void:
	set_physics_process(true)
	for p in _barro + _poeira + _agua:
		p.queue_free()
	_barro.clear()
	_poeira.clear()
	_agua.clear()
	var torrao := _malha_torrao()
	var nuvem := QuadMesh.new()
	nuvem.size = Vector2.ONE
	nuvem.material = material_nuvem(Color(0.62, 0.36, 0.23), 0.5)
	var nevoa := QuadMesh.new()
	nevoa.size = Vector2.ONE
	nevoa.material = material_nuvem(Color(0.80, 0.78, 0.72), 0.6)
	for i in _caminhao.rodas.size():
		_barro.append(_criar(torrao, 150, 1.1, Vector2(0.010, 0.066), 9.0, 0.0))
		(_barro[i].process_material as ParticleProcessMaterial).particle_flag_align_y = true
		_poeira.append(_criar(nuvem, 26, 2.2, Vector2(0.7, 1.5), 0.25, 1.4))
		_agua.append(_criar(nevoa, 48, 0.8, Vector2(0.16, 0.5), 7.0, 1.2))


## Pelota de barro molhado: esticada no rumo do voo e toda irregular, para não parecer bolinha de perto.
func _malha_torrao() -> ArrayMesh:
	var bola := SphereMesh.new()
	bola.radius = 0.5
	bola.height = 1.0
	bola.radial_segments = 8
	bola.rings = 5
	var dados := bola.get_mesh_arrays()
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	for i in pontos.size():
		var p := pontos[i]
		var calombo := 1.0 + 0.26 * sin(p.x * 9.0 + p.y * 5.0) + 0.22 * sin(p.z * 11.0 - p.y * 7.0 + 1.3)
		pontos[i] = Vector3(p.x * 0.72 * calombo, p.y * 1.5 + 0.12 * sin(p.x * 8.0), p.z * 0.55 * calombo)
	dados[Mesh.ARRAY_VERTEX] = pontos
	var solta := ArrayMesh.new()
	solta.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
	var costura := SurfaceTool.new()
	costura.create_from(solta, 0)
	costura.generate_normals()
	var barro := StandardMaterial3D.new()
	barro.albedo_color = Color("3a1a0e")
	barro.roughness = 0.45
	costura.set_material(barro)
	return costura.commit()


## Nuvem macia que olha para a câmera: poeira, respingo e o vapor do capô.
static func material_nuvem(cor: Color, macio: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = cor
	m.albedo_texture = load("res://assets/texturas/nuvem.png")
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = macio
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _criar(malha: Mesh, qtd: int, vida: float, tamanho: Vector2, gravidade: float, cresce: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.18, 0.05, 0.12)
	m.direction = Vector3(0, 0.55, 1)
	m.spread = 22.0
	m.initial_velocity_min = 1.0
	m.initial_velocity_max = 4.0
	m.gravity = Vector3(0, -gravidade, 0)
	m.scale_min = tamanho.x
	m.scale_max = tamanho.y
	m.angle_min = -180.0
	m.angle_max = 180.0
	if cresce > 0.0:
		m.damping_min = 0.8
		m.damping_max = 1.6
		var curva := Curve.new()
		curva.max_value = 1.0 + cresce
		curva.add_point(Vector2(0, 0.35))
		curva.add_point(Vector2(1, 1.0 + cresce))
		var tex := CurveTexture.new()
		tex.curve = curva
		m.scale_curve = tex
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.0))
		g.set_color(1, Color(1, 1, 1, 0.0))
		g.add_point(0.12, Color(1, 1, 1, 0.42))
		g.add_point(0.45, Color(1, 1, 1, 0.22))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		m.color_ramp = gt
	p.process_material = m
	p.draw_pass_1 = malha
	p.amount = qtd
	p.lifetime = vida
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-8, -3, -8), Vector3(16, 8, 16))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.top_level = true
	add_child(p)
	return p


func _physics_process(_dt: float) -> void:
	for i in _barro.size():
		var r := _caminhao.rodas[i]
		var solta := r.no_chao
		var patina := absf(r.escorrega_long)
		var roda := absf(r.giro * r.raio)
		var agua := r.piso.agua if solta else 0.0
		var lama := clampf(r.piso.lama * 3.0, 0.0, 1.0) if solta else 0.0
		var seco := (1.0 - lama) * (1.0 - r.piso.asfalto) if solta and agua < 0.02 else 0.0
		# O barro sai para trás quando a roda empurra para a frente, e o contrário na ré.
		var sentido := signf(r.giro) if roda > 0.2 else 1.0
		_soltar(_barro[i], r, sentido, lama * clampf(patina / 4.0 + roda / 16.0, 0.0, 1.0) * float(agua < 0.15),
			clampf(roda * 0.75, 1.0, 9.0))
		_soltar(_poeira[i], r, sentido, seco * clampf(patina / 6.0 + maxf(roda - 2.0, 0.0) / 16.0, 0.0, 1.0),
			clampf(roda * 0.2, 0.3, 2.5))
		_soltar(_agua[i], r, sentido, float(agua > 0.03) * clampf(roda / 5.0, 0.0, 1.0),
			clampf(roda * 0.6, 0.8, 5.0), agua)


func _soltar(p: GPUParticles3D, r: Roda, sentido: float, forca: float, vel: float, sobe := 0.0) -> void:
	var ligado := forca > 0.03
	p.emitting = ligado
	if not ligado:
		return
	p.amount_ratio = clampf(forca, 0.05, 1.0)
	var m := p.process_material as ParticleProcessMaterial
	m.initial_velocity_min = vel * 0.35
	m.initial_velocity_max = vel
	var tras := -r.frente * sentido
	var base := Basis.looking_at(-tras, Vector3.UP) if absf(tras.y) < 0.98 else Basis.IDENTITY
	p.global_transform = Transform3D(base, r.ponto + tras * 0.28 + Vector3.UP * (0.08 + sobe))
