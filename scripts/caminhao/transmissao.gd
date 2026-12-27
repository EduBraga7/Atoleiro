class_name Transmissao
extends RefCounted
## Motor, embreagem, câmbio, caixa de transferência e diferenciais.
##
## Embreagem e bloqueios são resolvidos por troca de impulso (velocidade relativa / inércia),
## o que é estável em qualquer marcha, inclusive na primeira reduzida.

signal avisou(texto: String)
signal trocou_marcha

const SUBPASSOS := 4
const RPM := 9.5493

var rpm := 650.0
var marcha := 1
var automatico := true
var reduzida := false
var quatro_por_quatro := false
var bloqueio := false
## Acelerador já com o atraso do motor.
var acelerador := 0.0
## Quanto do torque disponível está sendo pedido (0 a 1), para som e consumo.
var esforco := 0.0
var torque_motor := 0.0
var torque_embreagem := 0.0
var trocando := 0.0
var combustivel := 120.0
var afogado := false
## Potência que outro equipamento (guincho) tira do motor (kW), só para o consumo.
var potencia_extra := 0.0
## Fração do torque que a mecânica entrega (1 = inteira); com 0 o motor não pega.
var saude := 1.0

var _curva_rpm: PackedFloat32Array
var _curva_torque: PackedFloat32Array
var _torque_pico := 0.0
var _marchas: PackedFloat32Array
var _p := {}
var _espera := 0.0
var _giro_motor := 68.0
## Eixos do veículo: muda o nome da tração (4x4, 6x6).
var _eixos := 2
## Rodas dos eixos que esterçam: só puxam com a tração ligada.
var frentes := 2
## Falso no 6x4: a frente não puxa nunca.
var tem_dianteira := true


func configurar(ficha: Ficha) -> void:
	_curva_rpm = ficha.lista("motor", "curva_rpm")
	_curva_torque = ficha.lista("motor", "curva_torque")
	_torque_pico = 0.0
	for t in _curva_torque:
		_torque_pico = maxf(_torque_pico, t)
	tem_dianteira = ficha.medida("tracao_dianteira")
	quatro_por_quatro = quatro_por_quatro and tem_dianteira
	_marchas = ficha.lista("transmissao", "marchas")
	for secao: String in ["motor", "transmissao", "combustivel"]:
		for chave in Config.chaves(secao):
			var v: Variant = ficha.valor(secao, chave)
			if v is float or v is int:
				_p[chave] = ficha.numero(secao, chave)


func encher_tanque() -> void:
	combustivel = _p["tanque_litros"]


func tanque() -> float:
	return _p["tanque_litros"]


func fracao_combustivel() -> float:
	return combustivel / (_p["tanque_litros"] as float)


func vivo() -> bool:
	return combustivel > 0.0 and not afogado and saude > 0.0


func zerar() -> void:
	marcha = 1
	trocando = 0.0
	_giro_motor = (_p["marcha_lenta_rpm"] as float) / RPM
	rpm = _p["marcha_lenta_rpm"]


func texto_marcha() -> String:
	if marcha < 0:
		return "R"
	return "N" if marcha == 0 else str(marcha)


## "4x4", "6x6"... ligada; "4x2", "6x4" desligada.
func texto_tracao(ligada := true) -> String:
	return "%dx%d" % [_eixos * 2, (_eixos if ligada and tem_dianteira else _eixos - frentes / 2) * 2]


func rpm_max() -> float:
	return _p["rpm_max"]


func relacao_total(m: int = marcha) -> float:
	if m == 0:
		return 0.0
	var r: float = -(_p["re"] as float) if m < 0 else _marchas[m - 1]
	return r * (_p["diferencial"] as float) * ((_p["reduzida"] as float) if reduzida else 1.0)


func alternar_reduzida(kmh: float) -> void:
	if absf(kmh) > (_p["reduzida_kmh_max"] as float):
		avisou.emit("Devagar! Reduzida só engata abaixo de %d km/h" % int(_p["reduzida_kmh_max"]))
		return
	reduzida = not reduzida
	trocando = _p["tempo_troca"]
	avisou.emit("Reduzida engatada" if reduzida else "Marcha normal")
	trocou_marcha.emit()


func alternar_tracao() -> void:
	if not tem_dianteira:
		avisou.emit("Este é %s: a frente não puxa" % texto_tracao(false))
		return
	quatro_por_quatro = not quatro_por_quatro
	avisou.emit("Tração " + texto_tracao(quatro_por_quatro))


func alternar_bloqueio() -> void:
	bloqueio = not bloqueio
	avisou.emit("Diferencial bloqueado" if bloqueio else "Diferencial livre")


func trocar(para: int) -> void:
	para = clampi(para, -1, _marchas.size())
	if para == marcha:
		return
	marcha = para
	trocando = _p["tempo_troca"]
	_espera = _p["espera_entre_trocas"]
	trocou_marcha.emit()


func torque_disponivel(rotacao_rpm: float) -> float:
	var n := _curva_rpm.size()
	if rotacao_rpm <= _curva_rpm[0]:
		return _curva_torque[0] * maxf(0.0, rotacao_rpm / _curva_rpm[0]) * (_p["potencia"] as float) * saude
	for i in range(1, n):
		if rotacao_rpm < _curva_rpm[i]:
			var f := (rotacao_rpm - _curva_rpm[i - 1]) / (_curva_rpm[i] - _curva_rpm[i - 1])
			return lerpf(_curva_torque[i - 1], _curva_torque[i], f) * (_p["potencia"] as float) * saude
	return 0.0


## Pico da curva, com as melhorias.
func torque_maximo() -> float:
	return _torque_pico * (_p["potencia"] as float)


## Avança motor e rodas. `sentido`: 1 frente, -1 ré (só usado no automático).
func passo(rodas: Array[Roda], pedal: float, sentido: int, freios: PackedFloat32Array,
		velocidade: float, agua_no_motor: bool, dt: float) -> void:
	acelerador = move_toward(acelerador, pedal, dt / (_p["tempo_acelerador"] as float))
	trocando = maxf(0.0, trocando - dt)
	_espera = maxf(0.0, _espera - dt)
	afogado = agua_no_motor
	var tem_forca := vivo()
	if automatico:
		_escolher_marcha(rodas, sentido, velocidade)

	var h := dt / SUBPASSOS
	var relacao := relacao_total() if trocando <= 0.0 else 0.0
	var inercia_motor: float = _p["inercia"]
	var lenta: float = (_p["marcha_lenta_rpm"] as float) / RPM
	var maximo: float = (_p["rpm_max"] as float) / RPM
	var eficiencia: float = _p["eficiencia"]
	var acoplado := quatro_por_quatro
	# O eixo da frente só puxa com a tração ligada; os de trás, sempre.
	var primeira := 0 if acoplado else frentes
	var puxam := rodas.size() - primeira
	_eixos = rodas.size() / 2
	var inercia_saida := 0.0
	for i in range(primeira, rodas.size()):
		inercia_saida += rodas[i].inercia
	var soma_motor := 0.0
	var soma_embreagem := 0.0

	for s in SUBPASSOS:
		var giro_saida := 0.0
		for i in range(primeira, rodas.size()):
			giro_saida += rodas[i].giro / puxam

		# Motor
		var atual := _giro_motor * RPM
		var t_motor := 0.0
		if tem_forca:
			t_motor = torque_disponivel(atual) * acelerador
			if _giro_motor < lenta:
				t_motor += minf((lenta - _giro_motor) * 90.0, 350.0)
			if _giro_motor > maximo:
				t_motor = 0.0
		var atrito := (_p["atrito"] as float) + (_p["atrito_por_1000rpm"] as float) * atual / 1000.0
		# A curva de torque já é líquida: o atrito só aparece quando se tira o pé.
		if tem_forca:
			atrito *= 1.0 - acelerador
		if _giro_motor <= 0.5:
			atrito = 0.0
		_giro_motor = maxf(0.0, _giro_motor + (t_motor - atrito) * h / inercia_motor)

		# Embreagem: cola conforme a rotação; abaixo da lenta ela solta e o motor não morre.
		var t_saida := 0.0
		var t_emb := 0.0
		if relacao != 0.0:
			var giro_entrada := giro_saida * relacao
			var ref := maxf(_giro_motor, giro_entrada) * RPM
			var cola := smoothstep(_p["embreagem_inicio_rpm"], _p["embreagem_fim_rpm"], ref)
			var teto := (_p["embreagem_torque"] as float) * (_p["potencia"] as float) * cola
			var inversa := 1.0 / inercia_motor + relacao * relacao / inercia_saida
			t_emb = clampf((_giro_motor - giro_entrada) / inversa / h * 0.8, -teto, teto)
			_giro_motor = maxf(0.0, _giro_motor - t_emb * h / inercia_motor)
			t_saida = t_emb * relacao
			t_saida *= eficiencia if t_emb > 0.0 else 1.0 / eficiencia
		soma_motor += t_motor
		soma_embreagem += t_emb

		# Diferenciais: torque igual para as rodas; os bloqueios igualam o giro depois.
		for i in rodas.size():
			rodas[i].girar(t_saida / puxam if i >= primeira else 0.0, freios[i], h)
		if bloqueio:
			for i in range(primeira, rodas.size(), 2):
				_igualar(rodas[i], rodas[i + 1], _p["bloqueio"])
		# A caixa de transferência amarra os eixos; sem ela, o bloqueio amarra só os dois de trás.
		if acoplado:
			_igualar_eixos(rodas, 0, _p["acoplamento_4x4"])
		elif bloqueio and _eixos - frentes / 2 > 1:
			_igualar_eixos(rodas, frentes, _p["bloqueio"])

	rpm = _giro_motor * RPM
	torque_motor = soma_motor / SUBPASSOS
	torque_embreagem = soma_embreagem / SUBPASSOS
	esforco = clampf(torque_motor / maxf(torque_disponivel(rpm), 1.0), 0.0, 1.0)
	_consumir(tem_forca, absf(velocidade) * dt, dt)


func _igualar(a: Roda, b: Roda, forca: float) -> void:
	var troca := (a.giro - b.giro) * 0.5 * forca
	a.giro -= troca
	b.giro += troca


func _igualar_eixos(r: Array[Roda], primeira: int, forca: float) -> void:
	var soma := 0.0
	var inercia := 0.0
	for i in range(primeira, r.size()):
		soma += r[i].giro * r[i].inercia
		inercia += r[i].inercia
	var alvo := soma / inercia
	for i in range(primeira, r.size(), 2):
		var troca := (alvo - (r[i].giro + r[i + 1].giro) * 0.5) * forca
		r[i].giro += troca
		r[i + 1].giro += troca


func _escolher_marcha(rodas: Array[Roda], sentido: int, velocidade: float) -> void:
	if sentido < 0:
		if marcha != -1:
			trocar(-1)
		return
	if marcha < 1:
		trocar(1)
		return
	if trocando > 0.0 or _espera > 0.0:
		return
	# Decide pela velocidade do caminhão, não pelo giro da roda: patinando, a roda gira muito e
	# o caminhão não anda; subir marcha só tiraria força.
	var entrada := absf(velocidade) / rodas[-1].raio * relacao_total() * RPM
	var subir := lerpf(_p["subir_rpm_leve"], _p["subir_rpm"], acelerador)
	var descer: float = lerpf(_p["descer_rpm"], (_p["descer_rpm"] as float) + 280.0, acelerador)
	if marcha < _marchas.size() and entrada > subir:
		var depois := entrada * relacao_total(marcha + 1) / relacao_total()
		# Folga sobre a rotação de descer, senão o câmbio fica caçando marcha.
		if depois > descer + 80.0:
			trocar(marcha + 1)
			return
	if marcha > 1 and entrada < descer:
		var alvo := marcha - 1
		# Perdeu muito embalo: pula direto para a marcha que serve.
		while alvo > 1 and entrada * relacao_total(alvo) / relacao_total() < descer * 0.85:
			alvo -= 1
		trocar(alvo)


func _consumir(ligado: bool, metros: float, dt: float) -> void:
	if not ligado:
		return
	var kw := maxf(0.0, torque_motor * _giro_motor) / 1000.0 + potencia_extra
	var litros_hora := (_p["marcha_lenta_lh"] as float) + kw * (_p["litros_por_kwh"] as float)
	combustivel = maxf(0.0, combustivel - litros_hora * (_p["escala"] as float) * dt / 3600.0
		- metros * (_p["litros_por_100m"] as float) * 0.01)
