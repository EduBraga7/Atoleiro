class_name Caminhao
extends RigidBody3D
## Corpo do caminhão: lê comandos, junta rodas e transmissão e aplica as forças.
## Serve para qualquer veículo: medidas e número de eixos vêm da ficha dele (config/veiculos/).
## Frente = -Z. Origem no chão, no meio entre os eixos.

signal avisou(texto: String)
## Na carreira, desvirar é serviço pago: quem ouve abre a tela de resgate.
signal pediu_resgate
## Trocou de veículo e já está com as peças do novo.
signal montou

const GRUPO := &"caminhao"
const DENSIDADE_AGUA := 1000.0

## Falso nos testes e na câmera do menu: os comandos vêm de fora.
@export var jogador := true

# Comandos (0 a 1; volante de -1 esquerda a 1 direita).
var cmd_acelerar := 0.0
var cmd_frear := 0.0
var cmd_volante := 0.0
var cmd_freio_mao := false

var transmissao := Transmissao.new()
var rodas: Array[Roda] = []
var farol := false
var freando := false
var angulo_volante := 0.0
var velocidade := 0.0
var profundidade_agua := 0.0
## 0 limpo, 1 coberto de barro (visual).
var sujeira := 0.0
var molhado := 0.0

var _terreno: Terreno
var _freios := PackedFloat32Array()
var _formas: Array[CollisionShape3D] = []
var _pressao_freio := 0.0
var _sentido := 1
## Recém-colocado no lugar: fica no freio até o primeiro comando, mesmo em ladeira.
var _estacionado := false
var _d := {}
var _f := {}
var _barra_d := 0.0
var _barra_t := 0.0
var _arrasto_ar := 0.0
var _agua := {}
var _altura_admissao := 1.2
var _entre_eixos := 4.0
var _enterrado := 0.0

@onready var guincho: Guincho = $Guincho
@onready var carroceria: Carroceria = $Carroceria


func _enter_tree() -> void:
	add_to_group(GRUPO)


func _ready() -> void:
	can_sleep = false
	continuous_cd = false
	# O amortecimento padrão do Godot (0,1/s) seria um arrasto fantasma de milhares de newtons.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.0
	collision_layer = 4
	collision_mask = Terreno.CAMADA_CHAO | Terreno.CAMADA_OBSTACULO | VolumeCarga.CAMADA
	# O mais recente do grupo: numa troca de cena o antigo ainda pode estar na árvore.
	for no in get_tree().get_nodes_in_group(Terreno.GRUPO):
		if not no.is_queued_for_deletion():
			_terreno = no as Terreno
	guincho.definir_terreno(_terreno)
	guincho.avisou.connect(func(t: String) -> void: avisou.emit(t))
	carroceria.avisou.connect(func(t: String) -> void: avisou.emit(t))
	carroceria.mudou.connect(_pesar)
	transmissao.avisou.connect(func(t: String) -> void: avisou.emit(t))
	_montar()
	Config.vestiu.connect(_montar)
	Config.recarregada.connect(_configurar)
	transmissao.encher_tanque()


## Monta rodas e colisão do veículo em uso no lugar das do anterior.
func _montar() -> void:
	guincho.soltar()
	for no: Node in rodas + _formas:
		remove_child(no)
		no.queue_free()
	rodas.clear()
	_formas.clear()
	for eixo: Array in Config.ficha("eixos"):
		for lado: float in [-1.0, 1.0]:
			var r := Roda.new()
			r.dianteira = rodas.size() < 2
			r.esquerda = lado < 0.0
			r.position = Vector3(lado * float(eixo[1]), 0.0, eixo[0])
			add_child(r)
			rodas.append(r)
	_freios.resize(rodas.size())
	_freios.fill(0.0)
	var tras := 0.0
	for i in range(2, rodas.size()):
		tras += rodas[i].position.z / (rodas.size() - 2)
	_entre_eixos = absf(tras - rodas[0].position.z)
	for c: Array in Config.ficha("colisoes"):
		var caixa := BoxShape3D.new()
		caixa.size = Vector3(c[3], c[4], c[5])
		var forma := CollisionShape3D.new()
		forma.shape = caixa
		forma.position = Vector3(c[0], c[1], c[2])
		add_child(forma)
		_formas.append(forma)
	angulo_volante = 0.0
	guincho.montar()
	carroceria.montar()
	_configurar()
	for r in rodas:
		r.zerar()
	montou.emit()


func _configurar() -> void:
	_pesar()
	_arrasto_ar = Config.numero("chassi", "arrasto_ar")
	_barra_d = Config.numero("suspensao", "barra_dianteira")
	_barra_t = Config.numero("suspensao", "barra_traseira")
	_altura_admissao = Config.numero("motor", "altura_admissao")
	for chave in Config.chaves("direcao"):
		_d[chave] = Config.numero("direcao", chave)
	for chave in Config.chaves("freio"):
		_f[chave] = Config.numero("freio", chave)
	for chave in Config.chaves("agua"):
		_agua[chave] = Config.numero("agua", chave)
	for r in rodas:
		r.configurar(get_rid())
	transmissao.configurar()


## Massa, centro de gravidade e inércia do caminhão com a carga amarrada.
func _pesar() -> void:
	var soma := carroceria.somar(Config.numero("chassi", "massa"),
		Vector3(0, Config.numero("chassi", "cg_altura"), Config.numero("chassi", "cg_z")),
		Vector3(Config.numero("chassi", "inercia_arfagem"), Config.numero("chassi", "inercia_guinada"),
			Config.numero("chassi", "inercia_rolagem")))
	mass = soma[0]
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = soma[1]
	inertia = soma[2]


func velocidade_kmh() -> float:
	return velocidade * 3.6


func _unhandled_input(evento: InputEvent) -> void:
	if not jogador or evento.is_echo():
		return
	if evento.is_action_pressed("tracao"):
		transmissao.alternar_tracao()
	elif evento.is_action_pressed("bloqueio"):
		transmissao.alternar_bloqueio()
	elif evento.is_action_pressed("reduzida"):
		transmissao.alternar_reduzida(velocidade_kmh())
	elif evento.is_action_pressed("cambio_modo"):
		transmissao.automatico = not transmissao.automatico
		avisou.emit("Câmbio automático" if transmissao.automatico else "Câmbio manual")
	elif evento.is_action_pressed("marcha_mais"):
		_trocar_manual(1)
	elif evento.is_action_pressed("marcha_menos"):
		_trocar_manual(-1)
	elif evento.is_action_pressed("farol"):
		# No controle o mesmo botão solta cabo enquanto o guincho está preso.
		if not (guincho.preso and evento is InputEventJoypadButton):
			farol = not farol
	elif evento.is_action_pressed("guincho"):
		guincho.acionar()
	elif evento.is_action_pressed("guincho_recolher") and guincho.mirando:
		guincho.cancelar_mira()
	elif evento.is_action_pressed("carga"):
		carroceria.acionar()
	elif evento.is_action_pressed("cintas"):
		carroceria.apertar()


func _trocar_manual(passo: int) -> void:
	if transmissao.automatico:
		transmissao.automatico = false
		avisou.emit("Câmbio manual")
	transmissao.trocar(transmissao.marcha + passo)


func _physics_process(dt: float) -> void:
	var estado := PhysicsServer3D.body_get_direct_state(get_rid())
	if estado == null or _terreno == null:
		return
	if jogador:
		cmd_acelerar = Input.get_action_strength("acelerar")
		cmd_frear = Input.get_action_strength("frear")
		cmd_volante = Input.get_axis("esquerda", "direita")
		cmd_freio_mao = Input.is_action_pressed("freio_mao")
		guincho.comando = Input.get_axis("guincho_soltar", "guincho_recolher")
		if Controles.usando_controle and guincho.preso and Input.is_action_pressed("farol"):
			guincho.comando = -1.0
	velocidade = estado.linear_velocity.dot(-estado.transform.basis.z)

	_virar(dt)
	var pedal := _pedais(dt)

	for r in rodas:
		r.medir(estado, _terreno, dt)
	for i in range(0, rodas.size(), 2):
		_barra(rodas[i], rodas[i + 1], _barra_d if i == 0 else _barra_t)
	for r in rodas:
		r.preparar_pneu(dt)
	transmissao.potencia_extra = guincho.potencia()
	transmissao.passo(rodas, pedal, _sentido, _freios, velocidade,
		profundidade_agua > _altura_admissao, dt)
	for r in rodas:
		r.aplicar(estado, Transmissao.SUBPASSOS, dt, mass)

	guincho.aplicar(estado, transmissao.combustivel > 0.0 and not transmissao.afogado, dt)
	carroceria.acompanhar(estado, dt)
	_forcas_da_agua(estado)
	var v := estado.linear_velocity
	estado.apply_central_force(-v * v.length() * _arrasto_ar)
	_sujar(dt)
	_salvar_do_chao(dt)


## Se uma pancada empurrar o caminhão para baixo do terreno, as rodas não acham mais o chão
## e ele ficaria preso ali: de pé, sem nenhuma roda apoiada e enterrado, volta para cima.
func _salvar_do_chao(dt: float) -> void:
	var p := global_position
	var preso := global_basis.y.y > 0.5 and p.y < _terreno.altura(p.x, p.z) - 0.35
	for r in rodas:
		preso = preso and not r.no_chao
	_enterrado = _enterrado + dt if preso else 0.0
	if _enterrado > 0.4:
		_enterrado = 0.0
		desvirar()


func _virar(dt: float) -> void:
	var rapido := clampf(absf(velocidade_kmh()) / _d["velocidade_alta_kmh"], 0.0, 1.0)
	var maximo := deg_to_rad(lerpf(_d["angulo_max_graus"], _d["angulo_alta_graus"], sqrt(rapido)))
	var alvo := -cmd_volante * maximo
	var enterrada := minf(1.0, (rodas[0].afundamento + rodas[1].afundamento) * 1.5)
	var voltando := absf(alvo) < absf(angulo_volante) or alvo * angulo_volante < 0.0
	var taxa: float = _d["velocidade_retorno"] if voltando else _d["velocidade_giro"]
	taxa *= 1.0 - enterrada * _d["peso_na_lama"]
	angulo_volante = move_toward(angulo_volante, alvo, deg_to_rad(taxa) * dt)
	# Ackermann: a roda de dentro vira mais, senão as duas brigam na curva fechada.
	if absf(angulo_volante) < 0.001:
		rodas[0].angulo = angulo_volante
		rodas[1].angulo = angulo_volante
		return
	var raio_curva := _entre_eixos / tan(angulo_volante)
	for i in 2:
		rodas[i].angulo = atan(_entre_eixos / (raio_curva + rodas[i].position.x))


## Traduz os comandos em pedal do motor e freios. No automático, S freia e depois dá ré.
func _pedais(dt: float) -> float:
	var pedal := cmd_acelerar
	var freio := cmd_frear
	if transmissao.automatico:
		if cmd_acelerar > 0.05:
			if velocidade < -0.7:
				freio = maxf(freio, cmd_acelerar)
				pedal = 0.0
			else:
				_sentido = 1
		elif cmd_frear > 0.05 and velocidade < 0.7:
			_sentido = -1
			pedal = cmd_frear
			freio = 0.0
	elif transmissao.marcha == 0:
		pedal = cmd_acelerar
	# Sem comando, segura sozinho quando está quase parado ou voltando para trás na ladeira.
	var solto := cmd_acelerar < 0.05 and cmd_frear < 0.05 and not guincho.puxando()
	_estacionado = _estacionado and solto
	var segurar := solto and (_estacionado or absf(velocidade) < 0.4 or velocidade * _sentido < 0.0)
	freando = freio > 0.05
	_pressao_freio = move_toward(_pressao_freio, freio, dt / _f["tempo_resposta"])
	var frente: float = _pressao_freio * _f["torque_dianteiro"]
	var tras: float = _pressao_freio * _f["torque_traseiro"]
	if cmd_freio_mao or segurar:
		tras += _f["torque_estacionamento"]
		if segurar:
			frente += _f["torque_dianteiro"]
	_freios[0] = frente
	_freios[1] = frente
	for i in range(2, _freios.size()):
		_freios[i] = tras
	return pedal


func _barra(e: Roda, d: Roda, rigidez: float) -> void:
	if not (e.no_chao or d.no_chao):
		return
	var f := (e.compressao - d.compressao) * rigidez
	e.somar_carga(f)
	d.somar_carga(-f)


func _forcas_da_agua(estado: PhysicsDirectBodyState3D) -> void:
	var t := estado.transform
	profundidade_agua = 0.0
	var assoalho: float = _agua["altura_assoalho"]
	var origem := t.origin
	var centro := t * estado.center_of_mass_local
	for r in rodas:
		var p := t * Vector3(r.position.x, 0.0, r.position.z)
		var fundo := _terreno.nivel_agua - p.y
		if fundo <= 0.0 or not _terreno.tem_agua(p.x, p.z):
			continue
		profundidade_agua = maxf(profundidade_agua, fundo)
		var v := estado.linear_velocity + estado.angular_velocity.cross(p - centro)
		# Cada canto leva a sua parte da área molhada: empurra e gira o caminhão de verdade.
		var arrasto: float = 0.5 * DENSIDADE_AGUA * _agua["arrasto"] * _agua["largura_por_roda"] * minf(fundo, 2.5)
		var horizontal := Vector3(v.x, 0.0, v.z)
		estado.apply_force(-horizontal * horizontal.length() * arrasto, p + Vector3.UP * fundo * 0.5 - origem)
		if fundo > assoalho:
			var volume: float = (fundo - assoalho) * _agua["base_por_roda"]
			var empuxo: float = volume * DENSIDADE_AGUA * 9.81 * _agua["flutuacao"]
			estado.apply_force(Vector3.UP * (empuxo - v.y * 1500.0), p + Vector3.UP * assoalho - origem)


func _sujar(dt: float) -> void:
	var jogando := 0.0
	for r in rodas:
		if r.no_chao and r.piso.lama > 0.1:
			jogando += (absf(r.escorrega_long) * 0.6 + absf(velocidade) * 0.25) * r.piso.lama
	sujeira = minf(1.0, sujeira + jogando * dt * 0.012)
	if profundidade_agua > 0.4:
		sujeira = maxf(0.0, sujeira - dt * 0.03 * (1.0 + absf(velocidade)))
		molhado = 1.0
	elif jogando > 0.1:
		molhado = minf(1.0, molhado + dt * 0.3)
	else:
		molhado = maxf(0.0, molhado - dt / 60.0)


## Coloca o caminhão parado em outro lugar.
func reposicionar(destino: Transform3D) -> void:
	var estado := PhysicsServer3D.body_get_direct_state(get_rid())
	estado.transform = destino
	estado.linear_velocity = Vector3.ZERO
	estado.angular_velocity = Vector3.ZERO
	global_transform = destino
	transmissao.zerar()
	guincho.soltar()
	carroceria.zerar_tranco()
	angulo_volante = 0.0
	_sentido = 1
	_estacionado = true
	for r in rodas:
		r.zerar()
	reset_physics_interpolation()


## Põe de pé no mesmo lugar, mantendo a direção.
func desvirar() -> void:
	var frente := -global_basis.z
	frente.y = 0.0
	if frente.length() < 0.1:
		frente = global_basis.y
		frente.y = 0.0
	var p := global_position
	p.y = _terreno.altura(p.x, p.z) + 0.4
	# Acompanha a encosta: de pé "a prumo" num barranco ele tombaria de novo.
	var cima := _terreno.normal(p.x, p.z).lerp(Vector3.UP, 0.3).normalized()
	reposicionar(Transform3D(Basis.looking_at(frente.normalized(), cima), p))
	avisou.emit("Caminhão desvirado")
