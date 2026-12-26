class_name Roda
extends Node3D
## Uma roda: suspensão por leque de raios, afundamento na lama e força do pneu.
##
## Suspensão: 7 ângulos x 2 fileiras de raios verticais. Cada raio diz até onde a circunferência
## do pneu poderia descer; vale o mais restritivo. Isso faz o pneu "abraçar" pedras e degraus,
## o que um raio só no centro não faz.
##
## Pneu: a banda é uma mola que se deforma enquanto agarra e escorrega ao passar do limite.
## A mesma conta serve parado na ladeira (sem escorrer) e a 80 km/h (rigidez em curva).

const FOLGA_ACIMA := 0.75
const ANGULOS: Array[float] = [-1.31, -0.87, -0.44, 0.0, 0.44, 0.87, 1.31]
## Raios a menos disto (m) do mais restritivo dividem o contato; evita o ponto de apoio pular.
const FAIXA_CONTATO := 0.04

@export var dianteira := false
@export var esquerda := false

# --- Ajustes (config/fisica.cfg)
var raio := 0.52
var largura := 0.3
var inercia := 17.0
var curso := 0.36
var _mola := 0.0
var _progressiva := 0.0
var _amort_compressao := 0.0
var _amort_extensao := 0.0
var _batente := 0.0
var _forca_max := 0.0
var _descida_max := 0.0
var _rigidez := 0.0
var _relaxamento := 0.5
var _amortecimento := 0.0
var _sensib_carga := 0.0
var _carga_ref := 1.0
var _aderencia := 1.0
var _perda_barro := 0.0
var _limpeza := 1.0
var _lama := {}
var _agua_aderencia := 1.0

# --- Estado
var angulo := 0.0
var giro := 0.0
## Giro acumulado, para o visual.
var rotacao := 0.0
var extensao := 0.0
var compressao := 0.0
var no_chao := false
var no_obstaculo := false
var ponto := Vector3.ZERO
var normal := Vector3.UP
var carga := 0.0
var afundamento := 0.0
var afundamento_base := 0.0
## Barro grudado no pneu (0 a 1).
var barro := 0.0
var piso := AmostraPiso.new()
## Velocidade de escorregamento (m/s): longitudinal e lateral.
var escorrega_long := 0.0
var escorrega_lat := 0.0
var limite_aderencia := 0.0
var forca_long := 0.0
var forca_lat := 0.0
var forca_arrasto := 0.0
## Pancada da suspensão neste passo (N/s, só para som).
var pancada := 0.0

var frente := Vector3.FORWARD
var lado := Vector3.RIGHT
var velocidade_long := 0.0
var velocidade_lat := 0.0

var _def_long := 0.0
var _def_lat := 0.0
var _rigidez_atual := 0.0
var _pico := 0.0
var _deslizando := 0.0
var _soma_long := 0.0
var _soma_lat := 0.0
var _carga_mola := 0.0
var _raio_consulta := PhysicsRayQueryParameters3D.new()
var _dist: PackedFloat32Array
var _acerto: Array[Dictionary] = []
var _seno: PackedFloat32Array
var _cosseno: PackedFloat32Array


func _init() -> void:
	_dist.resize(ANGULOS.size() * 2)
	_acerto.resize(ANGULOS.size() * 2)
	for a in ANGULOS:
		_seno.append(sin(a))
		_cosseno.append(cos(a))


func configurar(corpo: RID) -> void:
	var eixo := "dianteira" if dianteira else "traseira"
	raio = Config.numero("roda", "raio")
	largura = Config.numero("roda", "largura_" + eixo)
	inercia = Config.numero("roda", "inercia_" + eixo)
	curso = Config.numero("suspensao", "curso")
	_mola = Config.numero("suspensao", "mola_" + eixo)
	_progressiva = Config.numero("suspensao", "progressiva_" + eixo)
	_amort_compressao = Config.numero("suspensao", "amortecedor_compressao")
	_amort_extensao = Config.numero("suspensao", "amortecedor_extensao")
	_batente = Config.numero("suspensao", "batente")
	_forca_max = Config.numero("suspensao", "forca_max")
	_descida_max = Config.numero("suspensao", "descida_max")
	_rigidez = Config.numero("roda", "rigidez")
	_relaxamento = Config.numero("roda", "relaxamento")
	_amortecimento = Config.numero("roda", "amortecimento")
	_sensib_carga = Config.numero("roda", "sensib_carga")
	_carga_ref = Config.numero("roda", "carga_referencia")
	_aderencia = Config.numero("roda", "aderencia")
	_perda_barro = Config.numero("roda", "perda_com_barro")
	_limpeza = Config.numero("roda", "limpeza_metros")
	for chave in Config.chaves("lama"):
		_lama[chave] = Config.numero("lama", chave)
	_agua_aderencia = Config.numero("agua", "aderencia")
	position.y = Config.numero("suspensao", "ancora_altura")
	_raio_consulta.collision_mask = Terreno.CAMADA_CHAO | Terreno.CAMADA_OBSTACULO
	_raio_consulta.exclude = [corpo]


func zerar() -> void:
	giro = 0.0
	extensao = curso * 0.5
	afundamento = 0.0
	afundamento_base = 0.0
	carga = 0.0
	_def_long = 0.0
	_def_lat = 0.0


## Mede o chão e calcula a carga da mola. Não aplica força.
func medir(estado: PhysicsDirectBodyState3D, terreno: Terreno, dt: float) -> void:
	var t := estado.transform
	var cima := t.basis.y
	var ancora := t * position
	var base := t.basis.rotated(cima, angulo)
	var dir_frente := -base.z
	var dir_lado := base.x
	var alcance := FOLGA_ACIMA + curso + raio + 0.05
	var menor := INF
	var n := ANGULOS.size()
	var espaco := estado.get_space_state()

	for i in n * 2:
		var a := i % n
		var desvio := dir_frente * (_seno[a] * raio) + dir_lado * (largura * (0.36 if i < n else -0.36))
		var origem := ancora + desvio + cima * FOLGA_ACIMA
		_raio_consulta.from = origem
		_raio_consulta.to = origem - cima * alcance
		var r := espaco.intersect_ray(_raio_consulta)
		_acerto[i] = r
		if r.is_empty():
			_dist[i] = INF
			continue
		var d := (origem - (r["position"] as Vector3)).dot(cima) - FOLGA_ACIMA - raio * _cosseno[a]
		_dist[i] = d
		menor = minf(menor, d)

	var antes := carga
	if menor == INF:
		_no_ar(dt)
		pancada = 0.0
		return

	var soma := 0.0
	var p := Vector3.ZERO
	var nm := Vector3.ZERO
	var obstaculo := 0.0
	for i in n * 2:
		var peso := 1.0 - (_dist[i] - menor) / FAIXA_CONTATO
		if peso <= 0.0:
			continue
		peso *= peso
		var r: Dictionary = _acerto[i]
		soma += peso
		p += (r["position"] as Vector3) * peso
		# Em chão liso vale a normal da superfície; em quina de pedra, a radial do pneu.
		var superficie := r["normal"] as Vector3
		var radial := cima * _cosseno[i % n] - dir_frente * _seno[i % n]
		nm += superficie.lerp(radial, smoothstep(0.93, 0.75, superficie.dot(radial))) * peso
		if r["collider"] != terreno:
			obstaculo += peso
	ponto = p / soma
	normal = nm.normalized()
	no_obstaculo = obstaculo > soma * 0.5

	terreno.amostrar(ponto, no_obstaculo, piso)
	var alvo := menor + afundamento
	extensao = maxf(minf(alvo, extensao + _descida_max * dt), -0.06)
	no_chao = alvo <= curso and extensao >= alvo - 0.005
	if not no_chao:
		_no_ar(dt)
		pancada = 0.0
		return

	compressao = curso - maxf(extensao, 0.0)
	var vel := _velocidade(estado, ponto)
	var alinhado := maxf(normal.dot(cima), 0.35)
	var vel_compressao := clampf(-vel.dot(normal) / alinhado, -4.0, 4.0)
	var amort := _amort_compressao if vel_compressao > 0.0 else _amort_extensao
	_carga_mola = _mola * compressao + _progressiva * compressao * compressao + amort * vel_compressao
	if alvo < 0.0:
		# Borracha do batente: devolve menos da metade da energia, senão o caminhão quica.
		_carga_mola += -alvo * _batente * (1.0 if vel_compressao > 0.0 else 0.4)
	carga = clampf(_carga_mola / alinhado, 0.0, _forca_max)
	pancada = maxf(0.0, carga - antes) / dt

	# Base do contato, no plano do chão.
	frente = (dir_frente - normal * dir_frente.dot(normal)).normalized()
	lado = frente.cross(normal)
	velocidade_long = vel.dot(frente)
	velocidade_lat = vel.dot(lado)


## Barra estabilizadora: transfere carga entre os lados do eixo.
func somar_carga(extra: float) -> void:
	if no_chao:
		carga = clampf(carga + extra, 0.0, _forca_max)


func _no_ar(dt: float) -> void:
	no_chao = false
	no_obstaculo = false
	extensao = minf(extensao + _descida_max * dt, curso)
	compressao = curso - extensao
	carga = 0.0
	afundamento = maxf(0.0, afundamento - dt)
	_def_long = 0.0
	_def_lat = 0.0
	velocidade_long = 0.0
	velocidade_lat = 0.0
	limite_aderencia = 0.0


## Afundamento e aderência do passo. Depois disto vêm os subpassos de giro.
func preparar_pneu(dt: float) -> void:
	_soma_long = 0.0
	_soma_lat = 0.0
	forca_arrasto = 0.0
	if not no_chao:
		return
	var vel := absf(velocidade_long)
	var desliza := absf(giro * raio - velocidade_long)
	var prof := piso.profundidade_lama
	if prof > 0.01:
		# Pressão do pneu no barro: carga sobre a área de contato, que cresce ao afundar.
		var area := largura * (0.42 + minf(afundamento, 0.4) * 0.8)
		var pressao_kpa := carga / area / 1000.0
		afundamento_base = prof * clampf(pressao_kpa / (_lama["pressao_fundo_kpa"] as float), 0.0, 1.0)
		var falta := afundamento_base - afundamento
		if falta > 0.0:
			afundamento += falta * minf(1.0, dt * ((_lama["assentamento"] as float) + vel * 1.5))
		else:
			# Sair do buraco custa distância: só rodando para chão novo a roda sobe.
			afundamento += falta * minf(1.0, vel * dt / (_lama["saida_metros"] as float))
		afundamento += (_lama["cava"] as float) * desliza * dt * minf(carga / _carga_ref, 1.5)
		afundamento = minf(afundamento, prof)
	else:
		afundamento_base = 0.0
		afundamento = maxf(0.0, afundamento - (vel * 0.8 + 0.05) * dt)

	# Barro no pneu: gruda na lama, sai rodando no firme e na água.
	if piso.lama > 0.1 and piso.agua < 0.1:
		barro = minf(1.0, barro + (vel + desliza) * dt * 0.4)
	else:
		var taxa := 4.0 if piso.agua > 0.1 else 1.0
		barro = maxf(0.0, barro - (vel + desliza) * dt * taxa / _limpeza)

	var fator := _aderencia
	fator *= 1.0 - _sensib_carga * log(maxf(carga, 500.0) / _carga_ref) / log(2.0)
	fator *= 1.0 - _perda_barro * barro * (1.0 - piso.lama)
	if piso.agua > 0.05:
		fator *= _agua_aderencia
	if afundamento > 0.0:
		fator *= lerpf(1.0, _lama["aderencia_enterrada"], minf(1.0, afundamento / 0.5))
	_pico = piso.pico * fator
	_deslizando = piso.deslizando * fator
	_rigidez_atual = _rigidez * piso.rigidez
	limite_aderencia = _pico * carga

	forca_arrasto = _calcular_arrasto(vel)


func _calcular_arrasto(vel: float) -> float:
	if afundamento < 0.005:
		return 0.0
	# Empurrar barro + subir a parede do próprio buraco + eixo arrastando.
	var f := (_lama["arrasto"] as float) * largura * afundamento * afundamento
	f *= 1.0 + (_lama["arrasto_velocidade"] as float) * vel
	f += carga * maxf(0.0, afundamento - afundamento_base) / (_lama["saida_metros"] as float) * 0.5
	f += maxf(0.0, afundamento - (_lama["vao_eixo"] as float)) * (_lama["arrasto_eixo"] as float)
	return f


## Um subpasso de giro: torque do motor, freio (Coulomb) e reação do pneu.
func girar(torque: float, torque_freio: float, h: float) -> void:
	var fx := 0.0
	var resistencia := torque_freio + 15.0
	if no_chao and carga > 1.0:
		var vs := giro * raio - velocidade_long
		var vl := -velocidade_lat
		var renova := 1.0 + absf(giro) * raio * h / _relaxamento
		_def_long = (_def_long + vs * h) / renova
		_def_lat = (_def_lat + vl * h) / renova
		fx = _rigidez_atual * _def_long + _amortecimento * vs
		var fy := _rigidez_atual * _def_lat + _amortecimento * vl
		var modulo := sqrt(fx * fx + fy * fy)
		var escorrega := sqrt(vs * vs + vl * vl)
		var limite := (_deslizando + (_pico - _deslizando) * exp(-escorrega * 0.8)) * carga
		if modulo > limite:
			var corte := limite / modulo
			fx *= corte
			fy *= corte
			# A banda não acumula mais deformação do que aguenta.
			var teto := limite / _rigidez_atual
			var def := sqrt(_def_long * _def_long + _def_lat * _def_lat)
			if def > teto:
				_def_long *= teto / def
				_def_lat *= teto / def
		_soma_long += fx
		_soma_lat += fy
		escorrega_long = vs
		escorrega_lat = vl
		resistencia += piso.rolamento * carga * raio
	else:
		escorrega_long = 0.0
		escorrega_lat = 0.0
	giro += (torque - fx * raio) * h / inercia
	var trava := resistencia * h / inercia
	if absf(giro) <= trava:
		giro = 0.0
	else:
		giro -= signf(giro) * trava


## Aplica no corpo a soma do passo.
func aplicar(estado: PhysicsDirectBodyState3D, subpassos: int, dt: float, massa: float) -> void:
	rotacao = fmod(rotacao + giro * dt, TAU)
	if not no_chao:
		forca_long = 0.0
		forca_lat = 0.0
		return
	forca_long = _soma_long / subpassos
	forca_lat = _soma_lat / subpassos
	var f := normal * carga + frente * forca_long + lado * forca_lat
	if forca_arrasto > 0.0:
		# Atrito nunca pode inverter o movimento: limita pelo que para a roda neste passo.
		var teto := massa * 0.1 / dt
		f -= frente * clampf(forca_arrasto * signf(velocidade_long),
			-absf(velocidade_long) * teto, absf(velocidade_long) * teto)
		f -= lado * clampf(forca_arrasto * 1.5 * signf(velocidade_lat),
			-absf(velocidade_lat) * teto, absf(velocidade_lat) * teto)
	estado.apply_force(f, ponto - estado.transform.origin)


func _velocidade(estado: PhysicsDirectBodyState3D, p: Vector3) -> Vector3:
	var centro := estado.transform * estado.center_of_mass_local
	return estado.linear_velocity + estado.angular_velocity.cross(p - centro)
