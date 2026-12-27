class_name Guincho
extends Node3D
## Guincho de cabo: prende em árvore ou ancoragem e puxa o caminhão pelo para-choque.
##
## O cabo é uma mola que só puxa. O motor encurta o cabo e perde velocidade conforme a força,
## até parar na força máxima. Acima do freio do tambor o cabo escorrega em vez de arrebentar.

signal avisou(texto: String)
signal prendeu
signal soltou

const ALTURA_ARVORE := 0.95
const LADOS := 6
const TRECHOS := 24
const RAIO_CABO := 0.013
## De longe o cabo real sumiria entre dois pixels: raio mínimo por metro de distância da câmera.
const RAIO_POR_METRO := 0.0011

## +1 recolhe, -1 solta. Vem do jogador ou do teste.
var comando := 0.0
var preso := false
var mirando := false
## Ponto escolhido na mira (-1 = nenhum ao alcance) e se há linha livre até ele.
var alvo := -1
var alvo_livre := false
var ponto := Vector3.ZERO
var comprimento := 0.0
var distancia := 0.0
var tensao := 0.0
## Velocidade do cabo (m/s): positiva recolhendo. Para o som.
var velocidade_cabo := 0.0
var escorregando := false

var _caminhao: Caminhao
var _terreno: Terreno
var _pontos := PackedVector3Array()
var _raios := PackedFloat32Array()
var _arvores := PackedByteArray()
## Saída do cabo na frente e, para quem atolou de ré, na travessa de trás. Da ficha do veículo.
var _frente := Vector3.ZERO
var _tras := Vector3.ZERO
var _tambor := Vector3.ZERO
var _saida := Vector3.ZERO
var _p := {}
var _consulta := PhysicsRayQueryParameters3D.new()
var _cabo: MeshInstance3D
var _malha := ImmediateMesh.new()
var _gancho: MeshInstance3D
var _cinta: MeshInstance3D
var _espera_mira := 0.0
var _olho := Vector3.ZERO


func _ready() -> void:
	_caminhao = get_parent() as Caminhao
	_consulta.collision_mask = Terreno.CAMADA_OBSTACULO
	Config.recarregada.connect(_configurar)
	_configurar()
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_criar_visual()


func montar() -> void:
	_frente = Config.ponto("guincho_frente")
	_tras = Config.ponto("guincho_tras")
	_tambor = Config.ponto("tambor")
	_saida = _frente


func _configurar() -> void:
	for chave in Config.chaves("guincho"):
		_p[chave] = Config.numero("guincho", chave)


func definir_terreno(terreno: Terreno) -> void:
	_terreno = terreno


func adicionar_pontos(lista: PackedVector3Array, raio: float, arvore: bool) -> void:
	for p in lista:
		_pontos.append(p)
		_raios.append(raio)
		_arvores.append(1 if arvore else 0)


func total_pontos() -> int:
	return _pontos.size()


func forca_max() -> float:
	return _p["forca_max"]


func alcance() -> float:
	return _p["comprimento_max"]


## Puxando de verdade: o freio automático do caminhão precisa soltar.
func puxando() -> bool:
	return preso and comando > 0.0


func posicao_alvo() -> Vector3:
	return _pontos[alvo]


func alvo_e_arvore() -> bool:
	return _arvores[alvo] == 1


## Botão único: abre a mira, prende no alvo ou solta o cabo.
func acionar() -> void:
	if preso:
		soltar()
		avisou.emit("Cabo solto")
	elif not mirando:
		mirando = true
		_espera_mira = 0.0
		_escolher_alvo()
		if alvo < 0:
			avisou.emit("Nenhuma árvore ou ancoragem a %d m" % int(alcance()))
			mirando = false
	elif alvo < 0:
		mirando = false
	elif prender(alvo):
		mirando = false
	else:
		avisou.emit("Tem obstáculo no caminho do cabo")


func cancelar_mira() -> void:
	mirando = false
	alvo = -1


func soltar() -> void:
	if preso:
		soltou.emit()
	preso = false
	mirando = false
	alvo = -1
	tensao = 0.0
	velocidade_cabo = 0.0
	escorregando = false


## Ponto mais perto do caminhão, a até `limite` metros. -1 se não houver.
func mais_perto(limite: float) -> int:
	var melhor := -1
	var menor := limite
	for i in _pontos.size():
		var d := _pontos[i].distance_to(_caminhao.global_position)
		if d < menor:
			menor = d
			melhor = i
	return melhor


func prender(indice: int) -> bool:
	var t := _caminhao.global_transform
	_saida = _escolher_saida(_pontos[indice])
	var origem := t * _saida
	var fim := _amarrar(indice, origem)
	var d := origem.distance_to(fim)
	if d > alcance() or not _linha_livre(origem, fim):
		return false
	ponto = fim
	alvo = indice
	distancia = d
	comprimento = d + 0.1
	tensao = 0.0
	velocidade_cabo = 0.0
	preso = true
	prendeu.emit()
	avisou.emit("Cabo preso na %s" % ("árvore" if _arvores[indice] == 1 else "ancoragem"))
	return true


func _escolher_saida(destino: Vector3) -> Vector3:
	var local := _caminhao.global_transform.affine_inverse() * destino
	return _frente if local.z < 0.0 else _tras


## O cabo encosta na face do tronco virada para o caminhão.
func _amarrar(indice: int, origem: Vector3) -> Vector3:
	var p := _pontos[indice]
	var dir := origem - p
	dir.y = 0.0
	return p + dir.normalized() * (_raios[indice] + 0.03)


## Pedra e tronco barram o cabo; no chão ele pode encostar de leve, como na crista de um barranco.
func _linha_livre(a: Vector3, b: Vector3) -> bool:
	for i in range(1, 20):
		var p := a.lerp(b, i / 20.0)
		if _terreno.altura(p.x, p.z) - p.y > (_p["encosta_chao"] as float):
			return false
	_consulta.from = a
	_consulta.to = b
	var r := _caminhao.get_world_3d().direct_space_state.intersect_ray(_consulta)
	# Bater a menos de 0,6 m do fim é o próprio tronco.
	return r.is_empty() or (r["position"] as Vector3).distance_to(b) < 0.6


## Alvo da mira: o ponto ao alcance mais perto do centro da tela.
func _escolher_alvo() -> void:
	var camera := get_viewport().get_camera_3d()
	alvo = -1
	if camera == null:
		return
	var centro := _caminhao.global_position
	var olhar := -camera.global_basis.z
	var melhor := INF
	var limite := alcance() + 3.0
	for i in _pontos.size():
		var p := _pontos[i]
		if absf(p.x - centro.x) > limite or absf(p.z - centro.z) > limite:
			continue
		var origem := _caminhao.global_transform * _escolher_saida(p)
		var d := origem.distance_to(p)
		if d > alcance() or d < (_p["distancia_min"] as float) + 0.5:
			continue
		var ate := p - camera.global_position
		var angulo := olhar.angle_to(ate)
		if angulo > 0.75:
			continue
		var nota := angulo + d * 0.004
		if nota < melhor:
			melhor = nota
			alvo = i
	if alvo >= 0:
		var o := _caminhao.global_transform * _escolher_saida(_pontos[alvo])
		alvo_livre = _linha_livre(o, _amarrar(alvo, o))


## Força do passo. Chamado pelo caminhão, depois das rodas.
func aplicar(estado: PhysicsDirectBodyState3D, motor_vivo: bool, dt: float) -> void:
	if mirando:
		_espera_mira -= dt
		if _espera_mira <= 0.0:
			_espera_mira = 0.1
			_escolher_alvo()
	if not preso:
		return
	var origem := estado.transform * _saida
	var ate := ponto - origem
	distancia = ate.length()
	var dir := ate / maxf(distancia, 0.01)
	var forca: float = _p["forca_max"]
	var rigidez: float = _p["rigidez"]

	var quer := 0.0
	if comando > 0.0 and distancia > (_p["distancia_min"] as float):
		quer = (_p["velocidade"] as float) * maxf(0.0, 1.0 - tensao / forca)
		quer *= 1.0 if motor_vivo else (_p["sem_motor"] as float)
		# Cabo bambo não faz força: recolhe rápido até esticar.
		if comprimento > distancia + 0.05:
			quer *= 3.0
	elif comando < 0.0:
		quer = -(_p["velocidade_solta"] as float)
	velocidade_cabo = move_toward(velocidade_cabo, quer * absf(comando), dt * 4.0)
	comprimento = clampf(comprimento - velocidade_cabo * dt, 0.5, alcance() + 1.0)

	var estica := distancia - comprimento
	escorregando = false
	if estica <= 0.0:
		tensao = 0.0
		return
	var braco := origem - estado.transform.origin
	var centro := estado.transform * estado.center_of_mass_local
	var v := estado.linear_velocity + estado.angular_velocity.cross(origem - centro)
	tensao = maxf(0.0, rigidez * estica - (_p["amortecimento"] as float) * v.dot(dir))
	var teto := forca * (_p["freio"] as float)
	if tensao > teto:
		escorregando = true
		tensao = teto
		comprimento = maxf(comprimento, distancia - teto / rigidez)
	estado.apply_force(dir * tensao, braco)


## Potência tirada do motor (kW), para o consumo.
func potencia() -> float:
	return (_p["potencia_kw"] as float) * clampf(tensao / forca_max(), 0.05, 1.0) if puxando() else 0.0


func _criar_visual() -> void:
	var aco := StandardMaterial3D.new()
	aco.albedo_color = Color(0.36, 0.36, 0.37)
	aco.metallic = 0.75
	aco.roughness = 0.42
	_cabo = MeshInstance3D.new()
	_cabo.mesh = _malha
	_cabo.material_override = aco
	_cabo.top_level = true
	_cabo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cabo)
	_gancho = MeshInstance3D.new()
	_gancho.mesh = Objetos.malha("Gancho")
	_gancho.top_level = true
	_gancho.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_gancho)
	# Cinta larga em volta do tronco: é assim que se prende sem ferir a árvore.
	var faixa := CylinderMesh.new()
	faixa.cap_top = false
	faixa.cap_bottom = false
	faixa.height = 0.10
	faixa.top_radius = 1.0
	faixa.bottom_radius = 1.0
	faixa.radial_segments = 28
	var tecido := StandardMaterial3D.new()
	tecido.albedo_color = Color("b8641c")
	tecido.roughness = 0.9
	tecido.cull_mode = BaseMaterial3D.CULL_DISABLED
	faixa.material = tecido
	_cinta = MeshInstance3D.new()
	_cinta.mesh = faixa
	_cinta.top_level = true
	_cinta.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cinta)


func _process(_dt: float) -> void:
	_cabo.visible = preso
	_gancho.visible = preso
	_cinta.visible = preso and _arvores[alvo] == 1
	if not preso:
		return
	var t := _caminhao.get_global_transform_interpolated()
	var a := t * _saida
	var d := a.distance_to(ponto)
	var folga := maxf(0.0, comprimento - d)
	# Barriga: parábola com o comprimento que sobra; esticado resta só o peso do cabo.
	var barriga := sqrt(folga * d * 0.375) + 0.004 * d / (1.0 + tensao / 4000.0)
	var treme := 0.0
	if tensao > 30000.0:
		treme = 0.006 * sin(Time.get_ticks_msec() * 0.19) * minf(1.0, tensao / forca_max())
	var camera := get_viewport().get_camera_3d()
	_olho = camera.global_position if camera != null else a
	_malha.clear_surfaces()
	_malha.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if _saida == _frente:
		_tubo(t * _tambor, a)
	var fim := ponto + (a - ponto).normalized() * 0.2
	var antes := a
	for i in range(1, TRECHOS + 1):
		var k := i / float(TRECHOS)
		var p := a.lerp(fim, k)
		var arco := 4.0 * k * (1.0 - k)
		p.y += treme * arco - barriga * arco
		if _terreno != null:
			p.y = maxf(p.y, _terreno.altura(p.x, p.z) + RAIO_CABO)
		_tubo(antes, p)
		antes = p
	_malha.surface_end()
	var dir := (ponto - a).normalized()
	_gancho.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), fim)
	if _cinta.visible:
		var r := _raios[alvo] + 0.012
		_cinta.global_transform = Transform3D(Basis.from_scale(Vector3(r, 1.0, r)), _pontos[alvo])


func _tubo(a: Vector3, b: Vector3) -> void:
	var dir := b - a
	if dir.length_squared() < 0.000001:
		return
	dir = dir.normalized()
	var x := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	var y := x.cross(dir)
	var ra := maxf(RAIO_CABO, a.distance_to(_olho) * RAIO_POR_METRO)
	var rb := maxf(RAIO_CABO, b.distance_to(_olho) * RAIO_POR_METRO)
	for i in LADOS:
		var n0 := x * cos(TAU * i / LADOS) + y * sin(TAU * i / LADOS)
		var n1 := x * cos(TAU * (i + 1) / LADOS) + y * sin(TAU * (i + 1) / LADOS)
		for q: Array in [[n0, a, ra], [n0, b, rb], [n1, a, ra], [n1, a, ra], [n0, b, rb], [n1, b, rb]]:
			_malha.surface_set_normal(q[0])
			_malha.surface_add_vertex((q[1] as Vector3) + (q[0] as Vector3) * (q[2] as float))
