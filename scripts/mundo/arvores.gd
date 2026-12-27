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
const BANANEIRA := 6
## Raio do tronco à altura do para-choque e quanto ele foge da raiz (m, em escala 1).
const RAIOS: Array[float] = [0.27, 0.58, 0.60, 0.25, 0.16, 0.17, 0.13]
const DESVIOS: Array[Vector2] = [Vector2(0.15, -0.08), Vector2(0.14, -0.28), Vector2(-0.09, 0.30), Vector2(0.12, 0.0),
	Vector2(0.07, -0.05), Vector2(-0.03, -0.08), Vector2.ZERO]

@export var material_folha: ShaderMaterial
@export var material_longe: ShaderMaterial
## Um por espécie, na ordem de mata.json.
@export var materiais_tronco: Array[ShaderMaterial]
@export var material_galho: ShaderMaterial
@export var material_palmito: ShaderMaterial


static func _tronco(a: Array) -> Vector3:
	var d := DESVIOS[int(a[5])].rotated(-deg_to_rad(a[4])) * float(a[3])
	return Vector3(float(a[0]) + d.x, a[1], float(a[2]) + d.y)


## O guincho prende no tronco, na altura de quem amarra a cinta. Bananeira não segura nada.
static func ligar_guincho(guincho: Guincho, lista: Array) -> void:
	var pontos: Array[PackedVector3Array] = []
	for i in RAIOS.size():
		pontos.append(PackedVector3Array())
	for a: Array in lista:
		pontos[int(a[5])].append(_tronco(a) + Vector3.UP * Guincho.ALTURA_ARVORE)
	for i in RAIOS.size():
		if i != BANANEIRA:
			guincho.adicionar_pontos(pontos[i], RAIOS[i], true)


func criar(lista: Array) -> void:
	var blocos := {}
	# Um corpo por quadra: a cada forma nova o Jolt remonta o corpo todo, e com três mil troncos num
	# só o mapa demorava segundos a mais para abrir.
	var corpos := {}
	for a: Array in lista:
		var esc := float(a[3])
		var tipo := int(a[5])
		var pos := Vector3(a[0], a[1], a[2])
		var chave := Vector3i(floori(pos.x / BLOCO), floori(pos.z / BLOCO), tipo)
		if not blocos.has(chave):
			blocos[chave] = []
		(blocos[chave] as Array).append(Transform3D(Basis(Vector3.UP, deg_to_rad(a[4])).scaled(Vector3.ONE * esc), pos))
		var forma := CylinderShape3D.new()
		forma.radius = RAIOS[tipo] * esc
		forma.height = 5.0
		# Dono de forma em vez de nó: são milhares de troncos.
		var quadra := Vector2i(chave.x, chave.y)
		if not corpos.has(quadra):
			var novo := StaticBody3D.new()
			novo.collision_layer = Terreno.CAMADA_OBSTACULO
			novo.collision_mask = 0
			add_child(novo)
			corpos[quadra] = novo
		var corpo: StaticBody3D = corpos[quadra]
		var dono := corpo.create_shape_owner(corpo)
		corpo.shape_owner_add_shape(dono, forma)
		corpo.shape_owner_set_transform(dono, Transform3D(Basis.IDENTITY, _tronco(a) + Vector3.UP * 2.3))
	if DisplayServer.get_name() == "headless":
		return
	_desenhar(blocos)


func _desenhar(blocos: Dictionary) -> void:
	var medidas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MEDIDAS))
	var especies: Array = medidas["especies"]
	var cena := (load(MODELOS) as PackedScene).instantiate()
	# Malha do nível com os materiais já na faixa de distância certa.
	var perto: Array[Mesh] = []
	var meio: Array[Mesh] = []
	var sombra: Array[Mesh] = []
	var nada := Vector2(-2.0, -1.0)
	for i in especies.size():
		perto.append(_vestir(cena, "%s_0" % especies[i], i, nada, PERTO))
		meio.append(_vestir(cena, "%s_1" % especies[i], i, PERTO, MEIO))
		sombra.append(_vestir(cena, "%s_1" % especies[i], i, nada, MEIO))
	cena.free()
	for chave: Vector3i in blocos:
		var lugares: Array = blocos[chave]
		var origem := Vector3((chave.x + 0.5) * BLOCO, (lugares[0] as Transform3D).origin.y, (chave.y + 0.5) * BLOCO)
		var t := chave.z
		_por(perto[t], lugares, origem, 0.0, PERTO.y + FOLGA_BLOCO, SHADOW_CASTING_SETTING_OFF)
		_por(meio[t], lugares, origem, maxf(0.0, PERTO.x - FOLGA_BLOCO), MEIO.y + FOLGA_BLOCO, SHADOW_CASTING_SETTING_OFF)
		_por(sombra[t], lugares, origem, 0.0, MEIO.y + FOLGA_BLOCO, SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	for i in especies.size():
		var todas := []
		for chave: Vector3i in blocos:
			if chave.z == i:
				todas.append_array(blocos[chave])
		if not todas.is_empty():
			por_longe(todas, i, MEIO)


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
	no.custom_aabb = AABB(Vector3(-900, -20, -900), Vector3(1800, 260, 1800))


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
