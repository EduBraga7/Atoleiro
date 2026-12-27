class_name Arvores
extends Node3D
## Mata em três níveis de detalhe, com colisão só no tronco.
##
## Perto: malha cheia. Meia distância: malha leve, que também faz a sombra de todas. Longe: placa
## com foto. A troca é por árvore, no shader; os blocos só decidem o que nem vai para a placa.

## Lado do bloco (m). MultiMesh só é descartado inteiro: blocos pequenos poupam sombra e tela.
const BLOCO := 40.0
const FOLGA_BLOCO := BLOCO * 0.71 + 6.0
const PERTO := Vector2(36.0, 44.0)
const MEIO := Vector2(96.0, 110.0)
const MODELOS := "res://assets/modelos/mata.glb"
const MEDIDAS := "res://assets/modelos/mata.json"
## Espécies que não seguram cabo (bananeira e pé de café).
const MOLES := [6, 8]
## Pé de café: arbusto de lavoura, sem tronco que pare um caminhão e sem foto para longe.
const CAFE := 8
## Raio do tronco à altura do para-choque e quanto ele foge da raiz (m, em escala 1).
const RAIOS: Array[float] = [0.27, 0.58, 0.60, 0.25, 0.16, 0.17, 0.13, 0.17, 0.0]
const DESVIOS: Array[Vector2] = [Vector2(0.15, -0.08), Vector2(0.14, -0.28), Vector2(-0.09, 0.30), Vector2(0.12, 0.0),
	Vector2(0.07, -0.05), Vector2(-0.03, -0.08), Vector2.ZERO, Vector2(0.05, 0.0), Vector2.ZERO]
## Blocos com malha: nascem ao chegar perto e somem com folga, para não piscar na divisa.
const NASCE := MEIO.y + FOLGA_BLOCO
const MORRE := NASCE + 45.0
const REVISAO := 0.15

@export var material_folha: ShaderMaterial
@export var material_longe: ShaderMaterial
## Um por espécie, na ordem de mata.json.
@export var materiais_tronco: Array[ShaderMaterial]
@export var material_galho: ShaderMaterial
@export var material_palmito: ShaderMaterial


static func _tronco(a: Array) -> Vector3:
	var d := DESVIOS[int(a[5])].rotated(-deg_to_rad(a[4])) * float(a[3])
	return Vector3(float(a[0]) + d.x, a[1], float(a[2]) + d.y)


## O guincho prende no tronco, na altura de quem amarra a cinta.
static func ligar_guincho(amarras: Amarras, lista: Array) -> void:
	var pontos: Array[PackedVector3Array] = []
	for i in RAIOS.size():
		pontos.append(PackedVector3Array())
	for a: Array in lista:
		if not MOLES.has(int(a[5])):
			pontos[int(a[5])].append(_tronco(a) + Vector3.UP * Guincho.ALTURA_ARVORE)
	for i in RAIOS.size():
		amarras.somar(pontos[i], RAIOS[i], true)


var _blocos := {}
var _malhas := {}
## bloco -> nós dele, enquanto está perto.
var _vivos := {}
var _fila: Array[Vector2i] = []
var _espera := 0.0


func criar(lista: Array) -> void:
	# Um corpo por quadra: a cada forma nova o Jolt remonta o corpo todo.
	for a: Array in lista:
		var k := ColisaoPerto.chave(a[0], a[2])
		if not _blocos.has(k):
			_blocos[k] = []
		(_blocos[k] as Array).append(a)
	var colisao := ColisaoPerto.new()
	colisao.preparar(_blocos, _colidir)
	add_child(colisao)
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_desenhar()


static func _colidir(corpo: StaticBody3D, lista: Array) -> void:
	for a: Array in lista:
		var tipo := int(a[5])
		if tipo == CAFE:
			continue
		var forma := CylinderShape3D.new()
		forma.radius = RAIOS[tipo] * float(a[3])
		forma.height = 5.0
		var dono := corpo.create_shape_owner(corpo)
		corpo.shape_owner_add_shape(dono, forma)
		corpo.shape_owner_set_transform(dono, Transform3D(Basis.IDENTITY, _tronco(a) + Vector3.UP * 2.3))


static func _lugar(a: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(a[4])).scaled(Vector3.ONE * float(a[3])), Vector3(a[0], a[1], a[2]))


func _desenhar() -> void:
	var medidas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MEDIDAS))
	var especies: Array = medidas["especies"] + ["Cafe"]
	var cena := (load(MODELOS) as PackedScene).instantiate()
	# Malha do nível com os materiais já na faixa de distância certa.
	var nada := Vector2(-2.0, -1.0)
	for i in especies.size():
		_malhas[i] = [_vestir(cena, "%s_0" % especies[i], i, nada, PERTO), _vestir(cena, "%s_1" % especies[i], i, PERTO, MEIO),
			_vestir(cena, "%s_1" % especies[i], i, nada, MEIO)]
	cena.free()
	var todas: Array[Array] = []
	for i in especies.size():
		todas.append([])
	for k: Vector2i in _blocos:
		for a: Array in _blocos[k]:
			todas[int(a[5])].append(_lugar(a))
	for i in CAFE:
		if not todas[i].is_empty():
			por_longe(todas[i], i, MEIO)


## Perto da câmera nascem os blocos com malha; os que ficaram longe saem. Um por quadro, para não engasgar.
func _process(dt: float) -> void:
	_espera -= dt
	if not _fila.is_empty():
		_nascer(_fila.pop_front())
	if _espera > 0.0:
		return
	_espera = REVISAO
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var aqui := Vector2(camera.global_position.x, camera.global_position.z)
	var n := ceili(NASCE / BLOCO)
	var c := ColisaoPerto.chave(aqui.x, aqui.y)
	var novos: Array[Vector2i] = []
	for x in range(c.x - n, c.x + n + 1):
		for z in range(c.y - n, c.y + n + 1):
			var k := Vector2i(x, z)
			if _blocos.has(k) and not _vivos.has(k) and _centro(k).distance_to(aqui) < NASCE:
				novos.append(k)
	novos.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _centro(a).distance_squared_to(aqui) < _centro(b).distance_squared_to(aqui))
	# Muita coisa faltando é chegada nova (começo ou troca de veículo), com a tela coberta: faz já.
	if novos.size() > 24:
		for k in novos:
			_nascer(k)
		novos.clear()
	_fila = novos
	for k: Vector2i in _vivos.keys():
		if _centro(k).distance_to(aqui) > MORRE:
			for no: Node in _vivos[k]:
				no.queue_free()
			_vivos.erase(k)


static func _centro(k: Vector2i) -> Vector2:
	return (Vector2(k) + Vector2(0.5, 0.5)) * BLOCO


func _nascer(k: Vector2i) -> void:
	if _vivos.has(k):
		return
	var por_tipo := {}
	for a: Array in _blocos[k]:
		var t := int(a[5])
		if not por_tipo.has(t):
			por_tipo[t] = []
		(por_tipo[t] as Array).append(_lugar(a))
	var nos := []
	for t: int in por_tipo:
		var lugares: Array = por_tipo[t]
		var meio := _centro(k)
		var origem := Vector3(meio.x, (lugares[0] as Transform3D).origin.y, meio.y)
		var m: Array = _malhas[t]
		nos.append(_por(m[0], lugares, origem, 0.0, PERTO.y + FOLGA_BLOCO, SHADOW_CASTING_SETTING_OFF))
		nos.append(_por(m[1], lugares, origem, maxf(0.0, PERTO.x - FOLGA_BLOCO), MEIO.y + FOLGA_BLOCO, SHADOW_CASTING_SETTING_OFF))
		nos.append(_por(m[2], lugares, origem, 0.0, MEIO.y + FOLGA_BLOCO, SHADOW_CASTING_SETTING_SHADOWS_ONLY))
	_vivos[k] = nos


const SHADOW_CASTING_SETTING_OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const SHADOW_CASTING_SETTING_SHADOWS_ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Placas com foto. Também serve à serra em volta do mapa, onde só existe este nível.
func por_longe(lugares: Array, especie: int, entra: Vector2) -> void:
	var medidas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MEDIDAS))
	var nome: String = medidas["especies"][especie]
	var placa := QuadMesh.new()
	placa.size = Vector2.ONE
	var mat := material_longe.duplicate() as ShaderMaterial
	mat.set_shader_parameter("linha", float(especie))
	mat.set_shader_parameter("quadro", float(medidas["medidas"][nome]["quadro"]))
	mat.set_shader_parameter("entra", entra)
	placa.material = mat
	var no := _por(placa, lugares, Vector3.ZERO, 0.0, 0.0, SHADOW_CASTING_SETTING_OFF)
	no.custom_aabb = AABB(Vector3(-2600, -20, -2600), Vector3(5200, 420, 5200))


func _por(malha: Mesh, lugares: Array, origem: Vector3, ini: float, fim: float, sombra: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malha
	mm.instance_count = lugares.size()
	for j in lugares.size():
		var t: Transform3D = lugares[j]
		t.origin -= origem
		mm.set_instance_transform(j, t)
	var no := MultiMeshInstance3D.new()
	no.multimesh = mm
	no.position = origem
	no.visibility_range_begin = ini
	no.visibility_range_end = fim
	no.cast_shadow = sombra as GeometryInstance3D.ShadowCastingSetting
	add_child(no)
	return no


func _vestir(cena: Node, nome: String, especie: int, entra: Vector2, sai: Vector2) -> Mesh:
	var malha := (cena.get_node(nome) as MeshInstance3D).mesh.duplicate() as Mesh
	for s in malha.get_surface_count():
		var tipo := malha.surface_get_material(s).resource_name
		var base := materiais_tronco[especie]
		if tipo == "Folha":
			base = material_folha
		elif tipo == "Galho":
			base = material_galho
		elif tipo == "PalmitoVerde":
			base = material_palmito
		var mat := base.duplicate() as ShaderMaterial
		mat.set_shader_parameter("entra", entra)
		mat.set_shader_parameter("sai", sai)
		malha.surface_set_material(s, mat)
	return malha
