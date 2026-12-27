class_name Guincho
extends Node3D
## Guincho de cabo: prende em árvore, ancoragem ou no gancho de outro veículo e puxa pelo para-choque.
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
## Ponto escolhido na mira: índice em `amarras` (-1 = nenhum) ou um veículo, pela frente ou por trás.
var alvo := -1
var veiculo: Caminhao
var preso_na_frente := true
## Há linha livre até o alvo?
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
## Troncos e ancoragens do mapa, os mesmos para todos os veículos.
var amarras := Amarras.new()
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
	_caminhao.ficha.recarregada.connect(_configurar)
	_configurar()
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_criar_visual()


func montar() -> void:
	_frente = _caminhao.ficha.ponto("guincho_frente")
	_tras = _caminhao.ficha.ponto("guincho_tras")
	_tambor = _caminhao.ficha.ponto("tambor")
	_saida = _frente


func _configurar() -> void:
	for chave in Config.chaves("guincho"):
		_p[chave] = _caminhao.ficha.numero("guincho", chave)


func definir_terreno(terreno: Terreno) -> void:
	_terreno = terreno


func forca_max() -> float:
	return _p["forca_max"]


func alcance() -> float:
	return _p["comprimento_max"]


## Puxando de verdade: o freio automático do caminhão precisa soltar.
func puxando() -> bool:
	return preso and comando > 0.0


func tem_alvo() -> bool:
	return alvo >= 0 or is_instance_valid(veiculo)


func posicao_alvo() -> Vector3:
	return amarras.pontos[alvo] if veiculo == null else veiculo.global_transform * veiculo.guincho.gancho(preso_na_frente)


func alvo_e_arvore() -> bool:
	return veiculo == null and alvo >= 0 and amarras.arvores[alvo] == 1


func nome_alvo() -> String:
	return veiculo.ficha.medida("nome") if veiculo != null else ("árvore" if alvo_e_arvore() else "ancoragem")


## Onde outro veículo prende o cabo dele neste (no eixo deste veículo).
func gancho(na_frente: bool) -> Vector3:
	return _frente if na_frente else _tras


func saida_no_mundo() -> Vector3:
	return _caminhao.global_transform * _saida


## Botão único: abre a mira, prende no alvo ou solta o cabo.
func acionar() -> void:
	if preso:
		soltar()
		avisou.emit("Cabo solto")
	elif not mirando:
		mirando = true
		_espera_mira = 0.0
		_escolher_alvo()
		if not tem_alvo():
			avisou.emit("Nada para prender o cabo a %d m" % int(alcance()))
			mirando = false
	elif not tem_alvo():
		mirando = false
	elif prender_em(veiculo, preso_na_frente) if veiculo != null else prender(alvo):
		mirando = false
	else:
		avisou.emit("Tem obstáculo no caminho do cabo")


func cancelar_mira() -> void:
	mirando = false
	alvo = -1
	veiculo = null


func soltar() -> void:
	if preso:
		soltou.emit()
	if is_instance_valid(veiculo) and veiculo.rebocador == self:
		veiculo.rebocador = null
		veiculo.solto = false
		veiculo.cmd_volante = 0.0
	veiculo = null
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
	for i in amarras.perto(_caminhao.global_position, limite):
		var d := amarras.pontos[i].distance_to(_caminhao.global_position)
		if d < menor:
			menor = d
			melhor = i
	return melhor


func prender(indice: int) -> bool:
	var t := _caminhao.global_transform
	_saida = _escolher_saida(amarras.pontos[indice])
	var origem := t * _saida
	var fim := _amarrar(indice, origem)
	var d := origem.distance_to(fim)
	if d > alcance() or not _linha_livre(origem, fim):
		return false
	veiculo = null
	alvo = indice
	_engatar(fim, d)
	avisou.emit("Cabo preso na %s" % nome_alvo())
	return true


## Prende no gancho da frente ou de trás de outro veículo.
func prender_em(outro: Caminhao, na_frente: bool) -> bool:
	var fim := outro.global_transform * outro.guincho.gancho(na_frente)
	_saida = _escolher_saida(fim)
	var origem := _caminhao.global_transform * _saida
	var d := origem.distance_to(fim)
	if d > alcance() or outro.rebocador != null or not _linha_livre(origem, fim):
		return false
	alvo = -1
	veiculo = outro
	preso_na_frente = na_frente
	outro.acordar()
	outro.rebocador = self
	_engatar(fim, d)
	avisou.emit("Cabo preso: %s" % nome_alvo())
	return true


func _engatar(fim: Vector3, d: float) -> void:
	ponto = fim
	distancia = d
	comprimento = d + 0.1
	tensao = 0.0
	velocidade_cabo = 0.0
	preso = true
	prendeu.emit()


func _escolher_saida(destino: Vector3) -> Vector3:
	var local := _caminhao.global_transform.affine_inverse() * destino
	return _frente if local.z < 0.0 else _tras


## O cabo encosta na face do tronco virada para o caminhão.
func _amarrar(indice: int, origem: Vector3) -> Vector3:
	var p := amarras.pontos[indice]
	var dir := origem - p
	dir.y = 0.0
	return p + dir.normalized() * (amarras.raios[indice] + 0.03)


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
	veiculo = null
	if camera == null:
		return
	var melhor := INF
	for i in amarras.perto(_caminhao.global_position, alcance() + 3.0):
		var nota := _nota(amarras.pontos[i], camera)
		if nota < melhor:
			melhor = nota
			alvo = i
	for no in get_tree().get_nodes_in_group(Caminhao.GRUPO):
		var outro := no as Caminhao
		if outro == _caminhao or outro.global_position.distance_to(_caminhao.global_position) > alcance() + 8.0:
			continue
		for na_frente: bool in [true, false]:
			# Na dúvida, o veículo: quem mira perto dele quer rebocar, não a árvore de trás.
			var nota := _nota(outro.global_transform * outro.guincho.gancho(na_frente), camera) - 0.14
			if nota < melhor:
				melhor = nota
				alvo = -1
				veiculo = outro
				preso_na_frente = na_frente
	if veiculo != null:
		var fim := posicao_alvo()
		alvo_livre = _linha_livre(_caminhao.global_transform * _escolher_saida(fim), fim)
	elif alvo >= 0:
		var o := _caminhao.global_transform * _escolher_saida(amarras.pontos[alvo])
		alvo_livre = _linha_livre(o, _amarrar(alvo, o))


## Quanto menor, mais no centro da tela. INF = fora do alcance ou da vista.
func _nota(p: Vector3, camera: Camera3D) -> float:
	var d := (_caminhao.global_transform * _escolher_saida(p)).distance_to(p)
	if d > alcance() or d < (_p["distancia_min"] as float) + 0.5:
		return INF
	var angulo := (-camera.global_basis.z).angle_to(p - camera.global_position)
	return angulo + d * 0.004 if angulo < 0.75 else INF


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
	var outro: PhysicsDirectBodyState3D = null
	if veiculo != null:
		if not is_instance_valid(veiculo) or not veiculo.is_inside_tree():
			veiculo = null
			soltar()
			return
		outro = PhysicsServer3D.body_get_direct_state(veiculo.get_rid())
		ponto = outro.transform * veiculo.guincho.gancho(preso_na_frente)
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
	if outro != null:
		v -= outro.linear_velocity + outro.angular_velocity.cross(ponto - outro.transform * outro.center_of_mass_local)
	tensao = maxf(0.0, rigidez * estica - (_p["amortecimento"] as float) * v.dot(dir))
	var teto := forca * (_p["freio"] as float)
	if tensao > teto:
		escorregando = true
		tensao = teto
		comprimento = maxf(comprimento, distancia - teto / rigidez)
	estado.apply_force(dir * tensao, braco)
	if outro != null:
		outro.apply_force(-dir * tensao, ponto - outro.transform.origin)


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
	_cinta.visible = preso and alvo_e_arvore()
	if not preso:
		return
	var t := _caminhao.get_global_transform_interpolated()
	var a := t * _saida
	if veiculo != null:
		ponto = veiculo.get_global_transform_interpolated() * veiculo.guincho.gancho(preso_na_frente)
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
		var r := amarras.raios[alvo] + 0.012
		_cinta.global_transform = Transform3D(Basis.from_scale(Vector3(r, 1.0, r)), amarras.pontos[alvo])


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
