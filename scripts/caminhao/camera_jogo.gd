class_name CameraJogo
extends Camera3D
## Câmera externa livre (órbita, zoom, volta sozinha) e câmera de cabine.

@export var alvo: Caminhao:
	set(v):
		alvo = v
		if v != null and not v.montou.is_connected(_medir):
			v.montou.connect(_medir)
		if v != null and v.is_node_ready():
			_medir()
@export var sensibilidade := 0.0026

var cabine := false
## Luz do céu que entra pelos vidros e rebate dentro da cabine (o clima ajusta).
var claridade := 0.3

var _giro := 0.0
var _inclina := -0.22
var _distancia := 9.5
var _dist_real := 9.5
var _parado := 10.0
var _foco := Vector3.ZERO
var _cab_giro := 0.0
var _cab_inclina := -0.06
var _balanco := Vector3.ZERO
var _vel_antes := Vector3.ZERO
## Olho do motorista e altura do centro do veículo, da ficha dele.
var _olho := Vector3.ZERO
var _altura := 1.0
var _forma := SphereShape3D.new()
var _rebatida := OmniLight3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_forma.radius = 0.35
	near = 0.06
	far = 3000.0
	fov = 58.0
	_rebatida.position = Vector3(0.35, 0.0, 0.1)
	_rebatida.omni_range = 1.9
	_rebatida.omni_attenuation = 0.6
	_rebatida.light_specular = 0.0
	_rebatida.light_color = Color(0.86, 0.92, 1.0)
	_rebatida.hide()
	add_child(_rebatida)
	encaixar()


func _medir() -> void:
	if alvo == null or alvo.ficha == null:
		return
	_olho = alvo.ficha.ponto("olho")
	_distancia = alvo.ficha.medida("camera")
	_dist_real = _distancia
	_altura = _olho.y - 1.14


## Pula direto para trás do caminhão (ao iniciar ou teleportar).
func encaixar() -> void:
	if alvo == null:
		return
	_giro = alvo.global_rotation.y
	_foco = alvo.global_position + Vector3.UP * (_altura + 0.7)
	_parado = 10.0


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("camera"):
		cabine = not cabine
		_cab_giro = 0.0
		_cab_inclina = -0.06
	elif evento is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := (evento as InputEventMouseMotion).screen_relative * sensibilidade
		_olhar(-m.x, -m.y)
	elif evento is InputEventMouseButton and evento.is_pressed():
		var botao := (evento as InputEventMouseButton).button_index
		if botao == MOUSE_BUTTON_WHEEL_UP:
			_distancia = maxf(4.0, _distancia * 0.9)
		elif botao == MOUSE_BUTTON_WHEEL_DOWN:
			_distancia = minf(24.0, _distancia * 1.1)


func _olhar(x: float, y: float) -> void:
	if absf(x) + absf(y) < 0.00001:
		return
	if cabine:
		_cab_giro = clampf(_cab_giro + x, -2.6, 2.6)
		_cab_inclina = clampf(_cab_inclina + y, -0.9, 0.7)
	else:
		_giro = wrapf(_giro + x, -PI, PI)
		_inclina = clampf(_inclina + y, -1.35, 0.35)
		_parado = 0.0


func _process(dt: float) -> void:
	if alvo == null:
		return
	_rebatida.visible = cabine
	_rebatida.light_energy = claridade
	var olhar := Input.get_vector("olhar_esquerda", "olhar_direita", "olhar_cima", "olhar_baixo")
	_olhar(-olhar.x * 2.4 * dt, -olhar.y * 1.7 * dt)
	var t := alvo.get_global_transform_interpolated()
	if cabine:
		_na_cabine(t, dt)
	else:
		_por_fora(t, dt)


func _por_fora(t: Transform3D, dt: float) -> void:
	_parado += dt
	# Depois de um tempo sem mexer e andando, volta devagar para trás do caminhão.
	if _parado > 2.5 and absf(alvo.velocidade) > 1.2:
		var atras := t.basis.get_euler().y + (PI if alvo.velocidade < -1.2 else 0.0)
		var forca := clampf((_parado - 2.5) * 0.8, 0.0, 1.0) * clampf(absf(alvo.velocidade) / 6.0, 0.25, 1.0)
		_giro = lerp_angle(_giro, atras, 1.0 - exp(-1.9 * forca * dt))
		_inclina = lerpf(_inclina, -0.2, 1.0 - exp(-0.6 * forca * dt))
	var foco := t.origin + t.basis * Vector3(0.0, _altura, 0.2) + Vector3.UP * 0.75
	_foco.x = lerpf(_foco.x, foco.x, 1.0 - exp(-16.0 * dt))
	_foco.z = lerpf(_foco.z, foco.z, 1.0 - exp(-16.0 * dt))
	_foco.y = lerpf(_foco.y, foco.y, 1.0 - exp(-7.0 * dt))
	var base := Basis.from_euler(Vector3(_inclina, _giro, 0.0))
	var alcance := _livre(_foco, base.z, _distancia)
	# Encosta rápido no obstáculo, afasta devagar.
	_dist_real = minf(alcance, lerpf(_dist_real, alcance, 1.0 - exp(-3.0 * dt)))
	global_transform = Transform3D(base, _foco + base.z * _dist_real)
	fov = lerpf(fov, 56.0 + clampf(absf(alvo.velocidade), 0.0, 25.0) * 0.45, 1.0 - exp(-3.0 * dt))


func _livre(de: Vector3, direcao: Vector3, distancia: float) -> float:
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = _forma
	consulta.transform = Transform3D(Basis.IDENTITY, de)
	consulta.motion = direcao * distancia
	consulta.collision_mask = Terreno.CAMADA_CHAO | Terreno.CAMADA_OBSTACULO
	var r := get_world_3d().direct_space_state.cast_motion(consulta)
	return maxf(1.5, distancia * r[0]) if not r.is_empty() else distancia


func _na_cabine(t: Transform3D, dt: float) -> void:
	# O corpo do motorista atrasa em relação ao chassi: dá peso às pancadas.
	var vel := alvo.linear_velocity
	var acel := (vel - _vel_antes) / maxf(dt, 0.001)
	_vel_antes = vel
	var empurra := (t.basis.inverse() * -acel * 0.0032).limit_length(0.07)
	_balanco = _balanco.lerp(empurra, 1.0 - exp(-9.0 * dt))
	var base := t.basis * Basis.from_euler(Vector3(_cab_inclina, _cab_giro, -_balanco.x * 0.5))
	global_transform = Transform3D(base, t * (_olho + _balanco))
	fov = 68.0
