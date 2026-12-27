class_name Rasteiras
extends Node3D
## Plantas baixas da mata, semeadas em blocos em volta da câmera a partir do mapa de cobertura.
## O sorteio de cada bloco é sempre o mesmo: quem volta ao lugar acha as mesmas plantas.

const MODELOS := "res://assets/modelos/rasteiras.glb"
const NOMES: Array[String] = ["Samambaia", "SamambaiaBaixa", "Caete", "Anturio", "Muda"]
const ALCANCE := 50.0
const BLOCO := 24.0
## Uma tentativa de planta a cada tantos metros.
const PASSO := 1.45
const FOLGA := BLOCO * 0.71
const REVISAO := 0.12

@export var material: ShaderMaterial

var foco: Node3D

var _terreno: Terreno
var _malhas: Array[Mesh] = []
var _vivos := {}
var _fila: Array[Vector2i] = []
var _espera := 0.0


## Parada até ter terreno: sem janela ninguém chama `criar`.
func _ready() -> void:
	set_process(false)


func criar(terreno: Terreno) -> void:
	if not terreno.dados.has("lugares"):
		return
	set_process(true)
	_terreno = terreno
	terreno.ligar_material(material)
	material.set_shader_parameter("alcance", ALCANCE)
	var cena := (load(MODELOS) as PackedScene).instantiate()
	for nome in NOMES:
		_malhas.append((cena.get_node(nome) as MeshInstance3D).mesh)
	cena.free()


func _process(dt: float) -> void:
	if is_instance_valid(foco):
		material.set_shader_parameter("caminhao", foco.global_position)
	if not _fila.is_empty():
		_semear(_fila.pop_front())
	_espera -= dt
	var camera := get_viewport().get_camera_3d()
	if _espera > 0.0 or camera == null:
		return
	_espera = REVISAO
	var aqui := Vector2(camera.global_position.x, camera.global_position.z)
	var n := ceili((ALCANCE + FOLGA) / BLOCO)
	var c := Vector2i((aqui / BLOCO).floor())
	var novos: Array[Vector2i] = []
	for x in range(c.x - n, c.x + n + 1):
		for z in range(c.y - n, c.y + n + 1):
			var k := Vector2i(x, z)
			if not _vivos.has(k) and _centro(k).distance_to(aqui) < ALCANCE + FOLGA:
				novos.append(k)
	novos.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _centro(a).distance_squared_to(aqui) < _centro(b).distance_squared_to(aqui))
	if novos.size() > 16:
		for k in novos:
			_semear(k)
		novos.clear()
	_fila = novos
	for k: Vector2i in _vivos.keys():
		if _centro(k).distance_to(aqui) > ALCANCE + FOLGA + 20.0:
			for no: Node in _vivos[k]:
				no.queue_free()
			_vivos.erase(k)


static func _centro(k: Vector2i) -> Vector2:
	return (Vector2(k) + Vector2(0.5, 0.5)) * BLOCO


func _semear(k: Vector2i) -> void:
	if _vivos.has(k):
		return
	var sorte := RandomNumberGenerator.new()
	sorte.seed = hash(k)
	var por_tipo: Array[Array] = [[], [], [], [], []]
	var n := int(BLOCO / PASSO)
	for i in n:
		for j in n:
			var x := (k.x + (i + sorte.randf()) / n) * BLOCO
			var z := (k.y + (j + sorte.randf()) / n) * BLOCO
			var q := sorte.randf()
			var giro := sorte.randf() * TAU
			var esc := sorte.randf_range(0.75, 1.35)
			var c := _terreno.cobertura(x, z)
			if sorte.randf() > pow(c.y / 255.0, 1.3) * 0.92:
				continue
			var y := _terreno.altura(x, z)
			if y < _terreno.agua_em(x, z) + 0.3 or _terreno.normal(x, z).y < 0.64:
				continue
			por_tipo[_qual(c, q)].append(Transform3D(Basis(Vector3.UP, giro).scaled(Vector3.ONE * esc), Vector3(x, y - 0.03, z)))
	var nos := []
	for t in NOMES.size():
		if por_tipo[t].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _malhas[t]
		mm.instance_count = por_tipo[t].size()
		for i in por_tipo[t].size():
			mm.set_instance_transform(i, por_tipo[t][i])
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		no.material_override = material
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(no)
		nos.append(no)
	_vivos[k] = nos


## Caetê e antúrio no encharcado, muda na beira de mata, samambaia no escuro.
static func _qual(c: Vector4i, q: float) -> int:
	if c.w > 76:
		return 2 if q < 0.6 else 3
	if c.x < 160:
		return 4 if q < 0.38 else (1 if q < 0.7 else 0)
	return 0 if q < 0.40 else (1 if q < 0.66 else (2 if q < 0.78 else (3 if q < 0.90 else 4)))
