class_name AudioCaminhao
extends Node3D
## Som do caminhão. O motor cruza laços por rotação e por esforço; o resto segue a física.

const PASTA := "res://assets/sons/"
const ROTACOES: Array[int] = [650, 1000, 1450, 1950, 2500]

var _caminhao: Caminhao
var _motor_leve: Array[AudioStreamPlayer3D] = []
var _motor_forca: Array[AudioStreamPlayer3D] = []
var _lacos := {}
var _volume := {}
var _pancadas: Array[AudioStreamPlayer3D] = []
var _rangidos: Array[AudioStreamPlayer3D] = []
var _engate: AudioStreamPlayer3D
var _freio_ar: AudioStreamPlayer3D
var _impacto: AudioStreamPlayer3D
var _buzina: AudioStreamPlayer3D
var _esforco := 0.0
var _espera_pancada := 0.0
var _espera_rangido := 2.0
var _freava := false
var _vel_antes := Vector3.ZERO


func _ready() -> void:
	_caminhao = get_parent() as Caminhao
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	for r in ROTACOES:
		_motor_leve.append(_criar("motor_%d_leve" % r, true, Vector3(0, 1.2, -2)))
		_motor_forca.append(_criar("motor_%d_forca" % r, true, Vector3(0, 1.2, -2)))
	for nome: String in ["lama", "terra", "asfalto", "derrapagem", "agua"]:
		_lacos[nome] = _criar(nome, true, Vector3(0, 0.4, 0.5))
		_volume[nome] = 0.0
	for i in 3:
		_pancadas.append(_criar("suspensao_%d" % i, false, Vector3(0, 0.7, 0)))
		_rangidos.append(_criar("rangido_%d" % i, false, Vector3(0, 1.2, 1.5)))
	_engate = _criar("engate", false, Vector3(0, 0.9, -0.8))
	_freio_ar = _criar("freio_ar", false, Vector3(0, 0.8, 0.5))
	_impacto = _criar("impacto", false, Vector3(0, 1, 0))
	_buzina = _criar("buzina", true, Vector3(0, 2.8, -0.6))
	_buzina.stop()
	_caminhao.transmissao.trocou_marcha.connect(func() -> void: _tocar(_engate, 0.45))


func _criar(nome: String, laco: bool, onde: Vector3) -> AudioStreamPlayer3D:
	var som := load(PASTA + nome + ".wav") as AudioStreamWAV
	if laco:
		som.loop_mode = AudioStreamWAV.LOOP_FORWARD
		som.loop_begin = 0
		som.loop_end = int(som.get_length() * som.mix_rate)
	var tocador := AudioStreamPlayer3D.new()
	tocador.stream = som
	tocador.position = onde
	tocador.unit_size = 9.0
	tocador.max_distance = 300.0
	tocador.attenuation_filter_cutoff_hz = 20500.0
	tocador.volume_db = -80.0 if laco else 0.0
	add_child(tocador)
	if laco:
		tocador.play(randf() * som.get_length())
	return tocador


func _tocar(t: AudioStreamPlayer3D, volume: float, tom: float = 1.0) -> void:
	t.volume_db = linear_to_db(clampf(volume, 0.001, 1.4))
	t.pitch_scale = tom * randf_range(0.94, 1.06)
	t.play()


func _process(dt: float) -> void:
	_tocar_motor(dt)
	_tocar_pneus(dt)
	_tocar_eventos(dt)


func _tocar_motor(dt: float) -> void:
	var tr := _caminhao.transmissao
	var carga := clampf(maxf(tr.torque_embreagem, 0.0) / 650.0, 0.0, 1.0)
	_esforco = lerpf(_esforco, clampf(carga * 0.8 + tr.acelerador * 0.35, 0.0, 1.0), 1.0 - exp(-10.0 * dt))
	var rpm := maxf(tr.rpm, 300.0)
	var vivo := clampf((tr.rpm - 150.0) / 300.0, 0.0, 1.0)
	for i in ROTACOES.size():
		var base := float(ROTACOES[i])
		var peso := 0.0
		if rpm <= base:
			var antes := float(ROTACOES[i - 1]) if i > 0 else 0.0
			peso = 1.0 if i == 0 else clampf((rpm - antes) / (base - antes), 0.0, 1.0)
		else:
			peso = 1.0 if i == ROTACOES.size() - 1 else \
				clampf((ROTACOES[i + 1] - rpm) / (ROTACOES[i + 1] - base), 0.0, 1.0)
		peso = sqrt(peso) * vivo
		_ajustar(_motor_leve[i], peso * sqrt(1.0 - _esforco) * 0.55, rpm / base)
		# Motor perto de "morrer" com carga: tom cai um pouco e fica mais pesado.
		_ajustar(_motor_forca[i], peso * sqrt(_esforco) * 0.85, rpm / base * (1.0 - 0.02 * _esforco))


func _tocar_pneus(dt: float) -> void:
	var alvo := {"lama": 0.0, "terra": 0.0, "asfalto": 0.0, "derrapagem": 0.0, "agua": 0.0}
	var giro_max := 0.0
	for r in _caminhao.rodas:
		if not r.no_chao:
			continue
		var roda := absf(r.velocidade_long)
		var desliza := sqrt(r.escorrega_long * r.escorrega_long + r.escorrega_lat * r.escorrega_lat)
		var mov := clampf(roda / 9.0, 0.0, 1.0)
		var patina := clampf((desliza - 0.4) / 6.0, 0.0, 1.0)
		giro_max = maxf(giro_max, desliza)
		var p := r.piso
		if p.agua > 0.05:
			alvo["agua"] += 0.3 * clampf((roda + desliza * 0.4) / 4.0, 0.0, 1.0)
		var seco := 1.0 - clampf(p.agua * 3.0, 0.0, 1.0)
		alvo["lama"] += clampf(p.lama * 3.0, 0.0, 1.0) * (mov * 0.16 + patina * 0.34) * seco
		alvo["terra"] += (1.0 - p.asfalto) * (1.0 - clampf(p.lama * 2.0, 0.0, 1.0)) * (mov * 0.15 + patina * 0.25) * seco
		alvo["asfalto"] += p.asfalto * mov * 0.12
		alvo["derrapagem"] += p.asfalto * patina * 0.3
	for nome: String in alvo:
		_volume[nome] = lerpf(_volume[nome], alvo[nome], 1.0 - exp(-9.0 * dt))
		var tom := 0.8 + 0.35 * clampf(absf(_caminhao.velocidade) / 18.0, 0.0, 1.0)
		if nome == "lama":
			tom = 0.85 + 0.35 * clampf(giro_max / 8.0, 0.0, 1.0)
		_ajustar(_lacos[nome], _volume[nome], tom)


func _tocar_eventos(dt: float) -> void:
	_espera_pancada -= dt
	_espera_rangido -= dt
	var pior := 0.0
	var torcao := 0.0
	for i in 4:
		var r := _caminhao.rodas[i]
		pior = maxf(pior, r.pancada)
		torcao += absf(r.compressao - _caminhao.rodas[i ^ 1].compressao)
	if pior > 700000.0 and _espera_pancada <= 0.0:
		_tocar(_pancadas.pick_random(), clampf(pior / 4000000.0, 0.08, 0.8))
		_espera_pancada = 0.13
	if torcao > 0.12 and absf(_caminhao.velocidade) > 0.2 and _espera_rangido <= 0.0:
		_tocar(_rangidos.pick_random(), clampf(torcao * 0.9, 0.08, 0.4))
		_espera_rangido = randf_range(0.6, 2.2)
	if _freava and not _caminhao.freando:
		_tocar(_freio_ar, 0.3)
	_freava = _caminhao.freando
	var v := _caminhao.linear_velocity
	if (v - _vel_antes).length() > 1.8 and _vel_antes.length() > 1.0:
		_tocar(_impacto, clampf((v - _vel_antes).length() / 6.0, 0.2, 1.0))
	_vel_antes = v
	if Input.is_action_pressed("buzina") and _caminhao.jogador:
		if not _buzina.playing:
			_buzina.volume_db = -4.0
			_buzina.play()
	elif _buzina.playing:
		_buzina.stop()


func _ajustar(t: AudioStreamPlayer3D, volume: float, tom: float) -> void:
	t.volume_db = linear_to_db(maxf(volume, 0.0001))
	t.pitch_scale = clampf(tom, 0.3, 2.5)
