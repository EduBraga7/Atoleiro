class_name Motorista
extends Node3D
## Quem dirige: mãos no volante, pés nos pedais e o corpo sentindo o caminhão.
## O modelo vem de ferramentas/gerar_motorista.py; os nomes de osso e de material são contrato com ele.
## O lugar no banco, o tamanho e os pedais vêm da ficha do veículo (`motorista*`).

const MODELO := "res://assets/modelos/motorista.glb"
const TEXTURAS := "res://assets/texturas/motorista/%s_%s.png"
## cor, rugosidade, textura
const MATERIAIS := {
	"Camisa": [Color.WHITE, 0.9, "camisa"],
	"Camiseta": [Color("c9c7bd"), 0.92, ""],
	"Jeans": [Color.WHITE, 0.9, "jeans"],
	"Bota": [Color("6b452c"), 0.55, ""],
	"Pele": [Color.WHITE, 0.52, ""],
	"Cabelo": [Color.WHITE, 0.6, "cabelo"],
	"Olho": [Color.WHITE, 0.06, ""],
	"BoneBrim": [Color("1f4e63"), 0.85, "bone"],
	"BoneFrente": [Color.WHITE, 0.85, "bordado"],
	"Botao": [Color("d8cfb4"), 0.3, ""],
}
## Meia grossura do aro do volante sobre o raio dele (pecas_caminhao.volante).
const GROSSURA := 0.0145 / 0.2295
## Descanso das mãos acima do meio do aro, até onde elas acompanham o giro e onde voltam a pegar (rad).
const DESCANSO := 0.24
const ALCANCE := 0.80
const VOLTA_A_PEGAR := 0.45
const TEMPO_TROCA := 0.26
## Volante rápido demais: quanto a mão ainda vai além do alcance antes de escorregar no aro.
const ESCORREGA := 1.2
## Quanto o ombro avança para a mão chegar ao alto do aro (m).
const OMBRO := 0.09
## Câmera mais perto da cabeça do que isto está dentro dela.
const DENTRO := 0.40

var _caminhao: Caminhao
var _ossos: Skeleton3D
var _cabeca: MeshInstance3D
var _id := {}
var _solto := {}
## Volante no espaço do esqueleto (X direita, Y no plano do aro, Z para o motorista) e raio do meio do aro.
var _aro := Transform3D.IDENTITY
var _raio := 0.2
## Por mão (esquerda, direita): ângulo da pega preso ao aro, de onde saiu ao trocar e quanto já andou.
var _pega := PackedFloat32Array([0.0, 0.0])
var _saiu := PackedFloat32Array([0.0, 0.0])
var _troca := PackedFloat32Array([1.0, 1.0])
var _reto := 0.0
var _pes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _tempo := 0.0
## Corpo: ângulo e velocidade de arfagem e rolagem, como mola.
var _corpo := Vector2.ZERO
var _corpo_vel := Vector2.ZERO
var _olhar := 0.0
var _sente := Vector3.ZERO
var _vel_antes := Vector3.ZERO


func montar(caminhao: Caminhao, modelo: Node3D, volante: MeshInstance3D, base: Basis) -> void:
	_caminhao = caminhao
	name = "Motorista"
	var ficha := caminhao.ficha
	var tamanho := float(ficha.medida("motorista_tamanho"))
	transform = Transform3D(Basis.from_scale(Vector3.ONE * tamanho), ficha.ponto("motorista"))
	var boneco := (load(MODELO) as PackedScene).instantiate() as Node3D
	add_child(boneco)
	_ossos = boneco.find_children("*", "Skeleton3D", true, false)[0]
	_cabeca = _ossos.get_node("CabecaMalha")
	_vestir()
	for i in _ossos.get_bone_count():
		_id[_ossos.get_bone_name(i)] = i
		_solto[_ossos.get_bone_name(i)] = _ossos.get_bone_global_rest(i)
	var ate_ossos := (transform * _ate(boneco, _ossos)).affine_inverse()
	var eixo := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	_aro = ate_ossos * modelo.transform * Transform3D(base * eixo, volante.position)
	_aro.basis = _aro.basis.orthonormalized()
	_raio = volante.mesh.get_aabb().size.x * 0.5 * (1.0 - GROSSURA) / tamanho
	var p := ficha.ponto("motorista_pes")
	for i in 2:
		_pes[i] = ate_ossos * Vector3(ficha.ponto("motorista").x + (p.x if i == 1 else -p.x), p.y, p.z)
		_pega[i] = _descanso(i) - _giro()
	_vel_antes = caminhao.linear_velocity
	animar(0.0)


static func _ate(de: Node3D, no: Node3D) -> Transform3D:
	var t := no.transform
	while no != de:
		no = no.get_parent() as Node3D
		t = no.transform * t
	return t


func _vestir() -> void:
	var feitos := {}
	for malha: MeshInstance3D in _ossos.find_children("*", "MeshInstance3D", true, false):
		for i in malha.mesh.get_surface_count():
			var nome := malha.mesh.surface_get_material(i).resource_name
			if not feitos.has(nome):
				feitos[nome] = _material(MATERIAIS[nome])
			malha.set_surface_override_material(i, feitos[nome])


static func _material(d: Array) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = d[0]
	m.roughness = d[1]
	# A cor por vértice traz pele, desbotado do jeans e oclusão das dobras.
	m.vertex_color_use_as_albedo = true
	if d[2] != "":
		m.albedo_texture = load(TEXTURAS % [d[2], "cor"])
		m.normal_enabled = true
		m.normal_texture = load(TEXTURAS % [d[2], "nor"])
		m.roughness_texture = load(TEXTURAS % [d[2], "rug"])
		m.roughness = 1.0
	return m


func _giro() -> float:
	return _caminhao.angulo_volante * VisualCaminhao.VOLTAS


func _descanso(i: int) -> float:
	return DESCANSO if i == 1 else -DESCANSO


## Tranco e inclinação que o corpo sente. Roda no passo da física, onde a velocidade é exata.
func sentir(dt: float) -> void:
	var v := _caminhao.linear_velocity
	var a := (v - _vel_antes) / dt
	_vel_antes = v
	# Caminhão posto em outro lugar não é tranco.
	if a.length_squared() > 3600.0:
		return
	_sente = _sente.lerp(a * _caminhao.global_basis, 1.0 - exp(-14.0 * dt))


func animar(dt: float) -> void:
	_tempo += dt
	_balancar(dt)
	_segurar(dt)
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		var perto := camera.global_position.distance_to(_ossos.global_transform * _ossos.get_bone_global_pose(_id["Cabeca"]).origin) < DENTRO
		# Some da vista mas não do sol: a sombra do boné continua no painel.
		_cabeca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if perto else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Tronco vai com o tranco e com a ladeira; a cabeça tenta ficar em pé e olha para onde vira.
func _balancar(dt: float) -> void:
	var peso := Vector3.DOWN * _caminhao.global_basis
	var quer := Vector2(
		clampf(-_sente.z * 0.022 + peso.z * 0.16, -0.16, 0.10),
		clampf(_sente.x * 0.026 - peso.x * 0.22, -0.20, 0.20))
	_corpo_vel += ((quer - _corpo) * 70.0 - _corpo_vel * 9.0) * minf(dt, 0.03)
	_corpo += _corpo_vel * minf(dt, 0.03)
	var respira := sin(_tempo * 1.7) * 0.006
	var tronco: Transform3D = _solto["Tronco"]
	var gira := Basis.from_euler(Vector3(_corpo.x + respira, 0.0, _corpo.y))
	var leva := Transform3D(gira, tronco.origin) * Transform3D(Basis.IDENTITY, -tronco.origin)
	_ossos.set_bone_global_pose(_id["Tronco"], leva * tronco)
	var re := _caminhao.transmissao != null and _caminhao.transmissao.marcha < 0
	# De ré, olho no retrovisor.
	var alvo := 0.55 if re else clampf(_caminhao.angulo_volante * 0.7, -0.40, 0.40)
	_olhar = lerpf(_olhar, alvo, 1.0 - exp(-4.0 * dt))
	var cabeca: Transform3D = _solto["Cabeca"]
	var em_pe := Basis.from_euler(Vector3(-_corpo.x * 0.7 - peso.z * 0.25 + clampf(_sente.y * 0.006, -0.05, 0.05), _olhar, -_corpo.y * 0.7 + peso.x * 0.35))
	_ossos.set_bone_global_pose(_id["Cabeca"], Transform3D(gira * em_pe * cabeca.basis, leva * cabeca.origin))
	for i in 2:
		_perna(i)


func _segurar(dt: float) -> void:
	var giro := _giro()
	_reto = _reto + dt if absf(giro) < 0.15 else 0.0
	for i in 2:
		var meio := _descanso(i)
		var agora := _pega[i] + giro
		var fora := agora - meio
		if _troca[i] >= 1.0 and _troca[1 - i] >= 1.0:
			var quer := 0.0
			# Passou do que o braço alcança: solta e pega de novo do outro lado. Parou reto: volta ao descanso.
			if absf(fora) > ALCANCE:
				quer = meio - signf(fora) * VOLTA_A_PEGAR
			elif _reto > 0.7 and absf(fora) > 0.12:
				quer = meio
			if quer != 0.0:
				_saiu[i] = agora
				_troca[i] = 0.0
				_pega[i] = quer - giro
		if _troca[i] < 1.0:
			_troca[i] = minf(1.0, _troca[i] + dt / TEMPO_TROCA)
			agora = lerpf(_saiu[i], clampf(_pega[i] + giro, meio - ALCANCE, meio + ALCANCE), smoothstep(0.0, 1.0, _troca[i]))
		else:
			# Volante mais rápido que a mão: ela escorrega no aro.
			agora = clampf(agora, meio - ALCANCE * ESCORREGA, meio + ALCANCE * ESCORREGA)
			_pega[i] = agora - giro
		_braco(i, agora, sin(_troca[i] * PI) if _troca[i] < 1.0 else 0.0)


func _braco(i: int, angulo: float, solta: float) -> void:
	var l := "D" if i == 1 else "E"
	var lado := 1.0 if i == 1 else -1.0
	var pega: Transform3D = _solto["Pega" + l]
	var mao: Transform3D = _solto["Mao" + l]
	var no_aro := _aro * Transform3D(Basis(Vector3.BACK, angulo)) \
		* Transform3D(Basis.IDENTITY, Vector3(lado * (_raio + solta * 0.03), 0.0, solta * 0.045))
	# A pega do modelo já nasce nos eixos do aro: o que falta é levá-la do descanso dele para cá.
	var nova := no_aro * (Transform3D(_eixos_da_pega(pega), pega.origin).affine_inverse() * mao)
	var braco: Transform3D = _solto["Braco" + l]
	var ante: Transform3D = _solto["Antebraco" + l]
	var leva := _ossos.get_bone_global_pose(_id["Tronco"]) * (_solto["Tronco"] as Transform3D).affine_inverse()
	var ombro := leva * braco.origin
	var longe := ombro.distance_to(nova.origin) - 0.985 * (braco.origin.distance_to(ante.origin) + ante.origin.distance_to(mao.origin))
	ombro += (nova.origin - ombro).normalized() * clampf(longe, 0.0, OMBRO)
	_dobrar("Braco" + l, "Antebraco" + l, ombro, nova.origin, leva.basis * (ante.origin - (braco.origin + mao.origin) * 0.5), mao.origin)
	_ossos.set_bone_global_pose(_id["Mao" + l], nova)


## Para os testes: maior distância (m) da mão ao aro e o quanto o braço ficou curto.
func folga() -> Vector2:
	var pior := Vector2.ZERO
	for l: String in ["E", "D"]:
		var mao: Transform3D = _solto["Mao" + l]
		var nova := _ossos.get_bone_global_pose(_id["Mao" + l])
		var no_aro := _aro.affine_inverse() * (nova * (mao.affine_inverse() * (_solto["Pega" + l] as Transform3D).origin))
		var ante: Transform3D = _solto["Antebraco" + l]
		var falta := nova.origin.distance_to(_ossos.get_bone_global_pose(_id["Antebraco" + l]).origin) - mao.origin.distance_to(ante.origin)
		pior.x = maxf(pior.x, Vector2(Vector2(no_aro.x, no_aro.y).length() - _raio, no_aro.z).length() * scale.x)
		pior.y = maxf(pior.y, absf(falta) * scale.x)
	return pior


## Eixos do aro na pega do modelo: Y ao longo dele, Z para o motorista.
static func _eixos_da_pega(pega: Transform3D) -> Basis:
	return pega.basis.orthonormalized()


func _perna(i: int) -> void:
	var l := "D" if i == 1 else "E"
	var coxa: Transform3D = _solto["Coxa" + l]
	var canela: Transform3D = _solto["Canela" + l]
	var pe: Transform3D = _solto["Pe" + l]
	var abre := Vector3(_pes[i].x - pe.origin.x, 0.0, 0.0)
	_dobrar("Coxa" + l, "Canela" + l, coxa.origin, _pes[i], canela.origin - (coxa.origin + pe.origin) * 0.5 + abre, pe.origin)
	var pisa := 0.0
	if i == 1 and _caminhao.transmissao != null:
		pisa = -0.16 * _caminhao.transmissao.acelerador
	_ossos.set_bone_global_pose(_id["Pe" + l], Transform3D(Basis(Vector3.RIGHT, pisa) * pe.basis, _pes[i]))


## Dois ossos de `a` até `b`, com a junta para o lado de `polo`. `fim` é onde o segundo acaba no modelo solto.
func _dobrar(cima: String, baixo: String, a: Vector3, b: Vector3, polo: Vector3, fim: Vector3) -> void:
	var s1: Transform3D = _solto[cima]
	var s2: Transform3D = _solto[baixo]
	var l1 := s1.origin.distance_to(s2.origin)
	var l2 := s2.origin.distance_to(fim)
	var d := a.distance_to(b)
	var c := minf(d, (l1 + l2) * 0.998)
	var n := (b - a) / d
	var x := (l1 * l1 - l2 * l2 + c * c) / (2.0 * c)
	var junta := a + n * x + (polo - n * polo.dot(n)).normalized() * sqrt(maxf(l1 * l1 - x * x, 0.0))
	var solto_polo := s2.origin - (s1.origin + fim) * 0.5
	_ossos.set_bone_global_pose(_id[cima], Transform3D(_quadro(junta - a, polo) * _quadro(s2.origin - s1.origin, solto_polo).inverse() * s1.basis, a))
	_ossos.set_bone_global_pose(_id[baixo], Transform3D(_quadro(b - junta, polo) * _quadro(fim - s2.origin, solto_polo).inverse() * s2.basis, junta))


static func _quadro(eixo: Vector3, polo: Vector3) -> Basis:
	var y := eixo.normalized()
	var x := y.cross(polo).normalized()
	return Basis(x, y, x.cross(y))
