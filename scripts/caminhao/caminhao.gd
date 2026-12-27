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
## Mudou de pneu.
signal calcou
## Parou de simular (true) ou voltou.
signal dormiu(sim: bool)
## Bateu de verdade em alguma coisa. forca: 0 (encostão) a 1 (o mais forte que se ouve); onde: lugar no mundo.
signal bateu(forca: float, onde: Vector3)

const GRUPO := &"caminhao"
const CAMADA := 4
const DENSIDADE_AGUA := 1000.0
## Largado e parado por este tempo (s), sai da conta da física.
const SONO := 2.5
## Pontos de contato lidos por passo: dá para o chassi inteiro deitado no chão.
const CONTATOS := 24

## Falso nos testes e na câmera do menu: os comandos vêm de fora.
@export var jogador := true
## Dirigido por roteiro (prólogo, fotos): tem gente na cabine, mas o teclado não manda.
var encenado := false
## Números deste veículo. Sem uma própria, usa a do veículo dirigido.
var ficha: Ficha
## Cor no lugar da de fábrica ("" = de fábrica).
var pintura := ""
var melhorias: Array = []:
	set(v):
		melhorias = v
		calcou.emit()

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
## Meio dos eixos que não esterçam (z) e quantas rodas esterçam.
var _tras := 2.0
var _frentes := 2
var _enterrado := 0.0
var _parado_ha := 0.0

## Mecânica: 0 inteira, 1 quebrada. Tira torque e, no fim, o motor não pega.
var avaria := 0.0:
	set(v):
		avaria = clampf(v, 0.0, 1.0)
		transmissao.saude = 0.0 if avaria >= 1.0 else 1.0 - avaria * _perda
## A mecânica quebra com pancada (só na carreira).
var desgasta := false
var _perda := 0.0
## [mecanica] já com as melhorias deste veículo.
var _m := {}
var _motor := Vector3.ZERO
## A pancada em curso: o pico já contado e quanto falta para a próxima ser outra.
var _pico := 0.0
var _mesma_batida := 0.0
## Recém-colocado no lugar ou com a carga recém-amarrada: contato de encaixe não é batida.
var _imune := 0.0

## Guincho de outro veículo preso neste. O motorista de cá ajuda a sair.
var rebocador: Guincho
## Freio automático liberado (sendo rebocado).
var solto := false
## Pode dormir quando para (os veículos largados no mapa).
var descansa := false
var dormindo := false
## Sapata cravada no chão: segura o veículo enquanto ele puxa outro.
var ancorado := false
var _sapata := {}
var _ancora := Vector3.ZERO

@onready var guincho: Guincho = $Guincho
@onready var carroceria: Carroceria = $Carroceria


func _enter_tree() -> void:
	add_to_group(GRUPO)
	# Antes do _ready dos filhos, que já perguntam pela ficha.
	if ficha == null:
		ficha = Config.atual


func _ready() -> void:
	can_sleep = false
	continuous_cd = false
	# O amortecimento padrão do Godot (0,1/s) seria um arrasto fantasma de milhares de newtons.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.0
	collision_layer = CAMADA
	collision_mask = Terreno.CAMADA_CHAO | Terreno.CAMADA_OBSTACULO | VolumeCarga.CAMADA | CAMADA
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	contact_monitor = true
	max_contacts_reported = CONTATOS
	# O mais recente do grupo: numa troca de cena o antigo ainda pode estar na árvore.
	for no in get_tree().get_nodes_in_group(Terreno.GRUPO):
		if not no.is_queued_for_deletion():
			_terreno = no as Terreno
	guincho.definir_terreno(_terreno)
	guincho.avisou.connect(func(t: String) -> void: avisou.emit(t))
	carroceria.avisou.connect(func(t: String) -> void: avisou.emit(t))
	carroceria.mudou.connect(_pesar)
	carroceria.amarrou.connect(relevar)
	transmissao.avisou.connect(func(t: String) -> void: avisou.emit(t))
	_montar()
	ficha.vestiu.connect(_montar)
	ficha.recarregada.connect(_configurar)
	transmissao.encher_tanque()


## Monta rodas e colisão do veículo em uso no lugar das do anterior.
func _montar() -> void:
	guincho.soltar()
	for no: Node in rodas + _formas:
		remove_child(no)
		no.queue_free()
	rodas.clear()
	_formas.clear()
	# Terceiro número do eixo: 1 se ele esterça. Sem ele, só o primeiro.
	for eixo: Array in ficha.medida("eixos"):
		var vira: bool = eixo[2] > 0 if eixo.size() > 2 else rodas.is_empty()
		for lado: float in [-1.0, 1.0]:
			var r := Roda.new()
			r.dianteira = vira
			r.esquerda = lado < 0.0
			r.position = Vector3(lado * float(eixo[1]), 0.0, eixo[0])
			add_child(r)
			rodas.append(r)
	_freios.resize(rodas.size())
	_freios.fill(0.0)
	_tras = 0.0
	_frentes = rodas.reduce(func(n: int, r: Roda) -> int: return n + (1 if r.dianteira else 0), 0)
	for i in range(_frentes, rodas.size()):
		_tras += rodas[i].position.z / (rodas.size() - _frentes)
	_entre_eixos = absf(_tras - rodas[0].position.z)
	transmissao.frentes = _frentes
	for c: Array in ficha.medida("colisoes"):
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
	_arrasto_ar = ficha.numero("chassi", "arrasto_ar")
	_barra_d = ficha.numero("suspensao", "barra_dianteira")
	_barra_t = ficha.numero("suspensao", "barra_traseira")
	_altura_admissao = ficha.numero("motor", "altura_admissao")
	for chave in Config.chaves("direcao"):
		_d[chave] = ficha.numero("direcao", chave)
	for chave in Config.chaves("freio"):
		_f[chave] = ficha.numero("freio", chave)
	for chave in Config.chaves("agua"):
		_agua[chave] = ficha.numero("agua", chave)
	for r in rodas:
		r.configurar(get_rid(), ficha)
	transmissao.configurar(ficha)
	for chave in Config.chaves("mecanica"):
		_m[chave] = ficha.numero("mecanica", chave)
	_perda = _m["perda"]
	_motor = ficha.ponto("motor")
	for chave in Config.chaves("sapata"):
		_sapata[chave] = ficha.numero("sapata", chave)


## Massa, centro de gravidade e inércia do caminhão com a carga amarrada.
func _pesar() -> void:
	var soma := carroceria.somar(ficha.numero("chassi", "massa"),
		Vector3(0, ficha.numero("chassi", "cg_altura"), ficha.numero("chassi", "cg_z")),
		Vector3(ficha.numero("chassi", "inercia_arfagem"), ficha.numero("chassi", "inercia_guinada"),
			ficha.numero("chassi", "inercia_rolagem")))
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
	elif evento.is_action_pressed("ancorar"):
		alternar_sapata()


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
	if rebocador != null and not jogador:
		_ser_puxado()

	_virar(dt)
	var pedal := _pedais(dt)

	for r in rodas:
		r.medir(estado, _terreno, dt)
	for i in range(0, rodas.size(), 2):
		_barra(rodas[i], rodas[i + 1], _barra_d if rodas[i].dianteira else _barra_t)
	for r in rodas:
		r.preparar_pneu(dt)
	transmissao.potencia_extra = guincho.potencia()
	transmissao.passo(rodas, pedal, _sentido, _freios, velocidade,
		profundidade_agua > _altura_admissao, dt)
	for r in rodas:
		r.aplicar(estado, Transmissao.SUBPASSOS, dt, mass)

	guincho.aplicar(estado, transmissao.vivo(), dt)
	if ancorado:
		_segurar_na_sapata(estado)
	carroceria.acompanhar(estado, dt)
	_forcas_da_agua(estado)
	var v := estado.linear_velocity
	estado.apply_central_force(-v * v.length() * _arrasto_ar)
	_sujar(dt)
	_salvar_do_chao(dt)
	_cochilar(dt)


## Contatos do último passo. A mecânica só sofre com o que encostou de verdade na lataria ou no chassi:
## roda é raio, não corpo, então buraco, sulco e fim de curso da mola nunca chegam aqui.
func _integrate_forces(estado: PhysicsDirectBodyState3D) -> void:
	_imune = maxf(0.0, _imune - estado.step)
	_mesma_batida = maxf(0.0, _mesma_batida - estado.step)
	if _mesma_batida <= 0.0:
		_pico = 0.0
	# Em impulso por quilo, que é quanto a pancada mudou a velocidade (m/s): vale igual para jipe e para 8x8.
	var pior := 0.0
	var onde := Vector3.ZERO
	var normal := Vector3.ZERO
	# Os pontos de um mesmo par de peças vêm seguidos e dividem o choque: somam. Pares diferentes
	# contam cada um a pancada inteira: vale o maior.
	var soma := 0.0
	var peca := -1
	var outro := 0
	for i in estado.get_contact_count():
		if estado.get_contact_local_shape(i) != peca or estado.get_contact_collider_id(i) != outro:
			peca = estado.get_contact_local_shape(i)
			outro = estado.get_contact_collider_id(i)
			soma = 0.0
		var n := estado.get_contact_local_normal(i)
		# Só a parte de frente do choque: raspar de lado numa parede é atrito, não pancada.
		var impulso := absf(estado.get_contact_impulse(i).dot(n))
		if impulso <= 0.0 or _da_carga(estado.get_contact_collider_object(i)):
			continue
		soma += impulso
		# No relevo cada triângulo devolve o choque inteiro e a soma passaria da conta: ninguém perde mais
		# velocidade do que a com que chegou.
		var chegada := absf((estado.get_contact_local_velocity_at_position(i) - estado.get_contact_collider_velocity_at_position(i)).dot(n))
		var golpe := minf(soma / mass, chegada)
		if golpe > pior:
			pior = golpe
			onde = estado.get_contact_local_position(i)
			normal = n
	if pior > (_m["toque_min"] as float) and pior > _pico and _imune <= 0.0:
		_bater(estado, pior, onde, normal)


## A carga deste caminhão, solta na carroceria ou caída do lado, não conta como obstáculo.
func _da_carga(quem: Object) -> bool:
	return quem is VolumeCarga and (quem as VolumeCarga).dono == self


## `golpe` em m/s. Dentro da mesma batida só soma o que passou do pico já contado.
func _bater(estado: PhysicsDirectBodyState3D, golpe: float, onde: Vector3, normal: Vector3) -> void:
	var minimo: float = _m["impacto_min"]
	var dano := maxf(0.0, golpe - minimo) - maxf(0.0, _pico - minimo)
	var nova := _pico == 0.0
	_pico = golpe
	if nova:
		_mesma_batida = _m["espera_s"]
	var volta := estado.transform.affine_inverse()
	var aqui := volta * onde
	if nova:
		bateu.emit(clampf(golpe / (_m["impacto_forte"] as float), 0.0, 1.0), onde)
	if not desgasta or dano <= 0.0:
		return
	var antes := avaria
	avaria = minf(maxf(antes, _m["avaria_teto"]), antes + dano * (_m["por_impacto"] as float) * peso_do_lugar(aqui, volta.basis * normal))
	if avaria - antes >= (_m["avisa_acima"] as float):
		avisou.emit("Batida %s: mecânica −%d%%" % [_lado_da_batida(aqui, volta.basis * normal), roundi(avaria * 100.0)])


## Quanto uma pancada dói conforme onde pega (coordenadas do veículo): cada direção tem o seu peso, misturados
## pelo rumo do choque, e quanto mais perto do motor, pior.
func peso_do_lugar(aqui: Vector3, normal: Vector3) -> float:
	var d := _rumo_da_batida(aqui, normal)
	var peso := d.x * d.x * (_m["zona_lado"] as float)
	peso += d.y * d.y * (_m["zona_teto" if d.y > 0.0 else "zona_fundo"] as float)
	peso += d.z * d.z * (_m["zona_frente" if d.z < 0.0 else "zona_traseira"] as float)
	var longe := aqui.distance_to(_motor) / (_m["motor_raio"] as float)
	return peso * (1.0 + (_m["motor_extra"] as float) * exp(-longe * longe))


## Do veículo para o obstáculo, seja qual for o lado da normal que a física devolveu.
func _rumo_da_batida(aqui: Vector3, normal: Vector3) -> Vector3:
	return normal if normal.dot(aqui - center_of_mass) > 0.0 else -normal


func _lado_da_batida(aqui: Vector3, normal: Vector3) -> String:
	var d := _rumo_da_batida(aqui, normal)
	var a := d.abs()
	if a.y > a.x and a.y > a.z:
		return "no teto" if d.y > 0.0 else "por baixo"
	if a.z > a.x:
		return "de frente" if d.z < 0.0 else "na traseira"
	return "de lado"


## Acabou de ser posto num lugar ou de amarrar a carga: deixa passar os contatos de encaixe por um instante.
func relevar() -> void:
	_imune = _m["carencia_s"]


## Veículo que ninguém dirige dorme quando para. Quem mexer nele chama acordar().
func _cochilar(dt: float) -> void:
	if not descansa or jogador or rebocador != null or guincho.preso or velocidade_total() > 0.12:
		_parado_ha = 0.0
		return
	_parado_ha += dt
	if _parado_ha > SONO and carroceria.assentada():
		dormir()


## Tem alguém no banco? Frota parada e carcaça ficam com a cabine vazia.
func tem_motorista() -> bool:
	return jogador or encenado


## O jogador desceu: fica no freio de mão, com o cabo como estiver.
func largar() -> void:
	jogador = false
	cmd_acelerar = 0.0
	cmd_frear = 0.0
	cmd_volante = 0.0
	cmd_freio_mao = true
	guincho.comando = 0.0
	guincho.cancelar_mira()


func assumir() -> void:
	acordar()
	jogador = true
	cmd_freio_mao = false


func velocidade_total() -> float:
	return linear_velocity.length() + angular_velocity.length()


func dormir() -> void:
	if dormindo:
		return
	dormindo = true
	cmd_acelerar = 0.0
	cmd_frear = 0.0
	freando = false
	velocidade = 0.0
	freeze = true
	set_physics_process(false)
	dormiu.emit(true)


func acordar() -> void:
	_parado_ha = 0.0
	if not dormindo:
		return
	dormindo = false
	freeze = false
	set_physics_process(true)
	dormiu.emit(false)


## Quem está no volante do atolado: solta o freio, aponta as rodas para o cabo e ajuda com o motor.
func _ser_puxado() -> void:
	var ate := global_transform.affine_inverse() * rebocador.saida_no_mundo()
	var de_frente := rebocador.preso_na_frente
	var sentido := 1.0 if de_frente else -1.0
	var torto := atan2(ate.x, -ate.z) if de_frente else atan2(ate.x, ate.z)
	var esticado := rebocador.tensao > rebocador.forca_max() * 0.04
	cmd_freio_mao = false
	cmd_volante = clampf(torto * 2.2, -1.0, 1.0) if absf(torto) < 1.3 else 0.0
	cmd_acelerar = 0.0
	cmd_frear = 0.0
	solto = esticado
	if not esticado:
		# Cabo bambo: freia de leve para não bater em quem puxa.
		if absf(velocidade) > 0.6:
			if velocidade > 0.0:
				cmd_frear = 0.3
			else:
				cmd_acelerar = 0.3
		return
	if transmissao.vivo() and absf(velocidade) < 1.6:
		transmissao.quatro_por_quatro = transmissao.tem_dianteira
		transmissao.bloqueio = true
		transmissao.reduzida = true
		if sentido > 0.0:
			cmd_acelerar = 0.55
		elif velocidade < 0.7:
			cmd_frear = 0.55


func alternar_sapata() -> void:
	if (_sapata["forca"] as float) <= 0.0:
		avisou.emit("Este veículo não tem sapata de ancoragem")
	elif ancorado:
		ancorado = false
		avisou.emit("Sapata recolhida")
	elif absf(velocidade_kmh()) > 1.5 or global_basis.y.y < 0.8:
		avisou.emit("Pare no plano para cravar a sapata")
	else:
		ancorado = true
		_ancora = global_position
		avisou.emit("Sapata cravada")


func forca_sapata() -> float:
	return _sapata["forca"]


## Mola no plano entre o veículo e o ponto cravado. Passou da força, a sapata ara o chão junto.
func _segurar_na_sapata(estado: PhysicsDirectBodyState3D) -> void:
	var falta := _ancora - estado.transform.origin
	falta.y = 0.0
	var teto: float = _sapata["forca"]
	var rigidez: float = _sapata["rigidez"]
	if falta.length() > teto / rigidez:
		falta = falta.normalized() * teto / rigidez
		_ancora = estado.transform.origin + falta
	var v := estado.linear_velocity
	v.y = 0.0
	estado.apply_force((falta * rigidez - v * (_sapata["amortecimento"] as float)).limit_length(teto * 1.2),
		estado.transform.basis * Vector3(0.0, 0.15, 0.0))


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
	# Ackermann: cada roda aponta para o mesmo centro da curva, na linha dos eixos que não viram.
	if absf(angulo_volante) < 0.001:
		for i in _frentes:
			rodas[i].angulo = angulo_volante
		return
	var raio_curva := _entre_eixos / tan(angulo_volante)
	for i in _frentes:
		rodas[i].angulo = atan((_tras - rodas[i].position.z) / (raio_curva + rodas[i].position.x))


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
	var largado := cmd_acelerar < 0.05 and cmd_frear < 0.05 and not guincho.puxando() and not solto
	_estacionado = _estacionado and largado
	var segurar := largado and (_estacionado or absf(velocidade) < 0.4 or velocidade * _sentido < 0.0)
	freando = freio > 0.05
	_pressao_freio = move_toward(_pressao_freio, freio, dt / _f["tempo_resposta"])
	var frente: float = _pressao_freio * _f["torque_dianteiro"]
	var tras: float = _pressao_freio * _f["torque_traseiro"]
	if cmd_freio_mao or segurar:
		tras += _f["torque_estacionamento"]
		if segurar:
			frente += _f["torque_dianteiro"]
	for i in _freios.size():
		_freios[i] = frente if i < _frentes else tras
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
		var fundo := _terreno.agua_em(p.x, p.z) - p.y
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
	acordar()
	var estado := PhysicsServer3D.body_get_direct_state(get_rid())
	estado.transform = destino
	estado.linear_velocity = Vector3.ZERO
	estado.angular_velocity = Vector3.ZERO
	global_transform = destino
	transmissao.zerar()
	guincho.soltar()
	if rebocador != null:
		rebocador.soltar()
	ancorado = false
	relevar()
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
	avisou.emit("Veículo desvirado")
