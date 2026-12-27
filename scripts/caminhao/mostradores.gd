class_name Mostradores
extends Node3D
## Conta-giros e velocímetro do painel, desenhados numa textura e colados no modelo.

const F_FORTE := preload("res://assets/fontes/barlow_condensed_700.woff2")
const LADO := 256.0
const TINTA := Color("2a2019")

var caminhao: Caminhao

var _janela: SubViewport
var _tela: Control
var _material: StandardMaterial3D


func _ready() -> void:
	_janela = SubViewport.new()
	_janela.size = Vector2i(int(LADO) * 2, int(LADO))
	_janela.disable_3d = true
	_janela.transparent_bg = true
	_janela.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_janela)
	_tela = Control.new()
	_tela.size = Vector2(_janela.size)
	_tela.draw.connect(_desenhar)
	_janela.add_child(_tela)
	_material = StandardMaterial3D.new()
	_material.albedo_texture = _janela.get_texture()
	_material.roughness = 0.35
	_material.emission_enabled = true
	_material.emission_texture = _janela.get_texture()
	_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	# Lugar e tamanho dos relógios no painel de cada modelo.
	var lugares: Array = caminhao.ficha.medida("relogios")
	for i in 2:
		var malha := ArrayMesh.new()
		var quadro := QuadMesh.new()
		quadro.size = Vector2.ONE * float(caminhao.ficha.medida("relogio"))
		var dados := quadro.get_mesh_arrays()
		# Cada relógio usa metade da textura.
		var uv: PackedVector2Array = dados[Mesh.ARRAY_TEX_UV]
		for k in uv.size():
			uv[k].x = (uv[k].x + i) * 0.5
		dados[Mesh.ARRAY_TEX_UV] = uv
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
		var no := MeshInstance3D.new()
		no.mesh = malha
		no.material_override = _material
		no.position = Config.em_ponto(lugares[i])
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(no)


func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d() as CameraJogo
	if camera == null or not camera.cabine or camera.alvo != caminhao:
		return
	# Só redesenha quando alguém está olhando para o painel.
	_janela.render_target_update_mode = SubViewport.UPDATE_ONCE
	_material.emission = Color(1.0, 0.72, 0.4) if caminhao.farol else Color.BLACK
	_material.emission_energy_multiplier = 0.35
	_tela.queue_redraw()


func _desenhar() -> void:
	if caminhao == null:
		return
	var maximo := caminhao.transmissao.rpm_max() / 100.0
	var teto := ceilf((maximo + 1.0) / 5.0) * 5.0
	_relogio(0, caminhao.transmissao.rpm / 100.0, teto, 5.0, "RPM x100", maximo * 0.9)
	_relogio(1, absf(caminhao.velocidade_kmh()), 100.0, 20.0, "km/h", 1000.0)


func _relogio(i: int, valor: float, teto: float, passo: float, nome: String, vermelho: float) -> void:
	var c := Vector2(LADO * (i + 0.5), LADO * 0.5)
	var r := LADO * 0.485
	var a0 := deg_to_rad(135.0)
	var volta := deg_to_rad(270.0)
	_tela.draw_circle(c, r, Color("e6dcc0"), true, -1.0, true)
	if vermelho < teto:
		_tela.draw_arc(c, r * 0.90, a0 + volta * vermelho / teto, a0 + volta, 20, Color("b8371f"), 10.0, true)
	var n := roundi(teto / passo)
	for k in n * 5 + 1:
		var d := Vector2.from_angle(a0 + volta * k / (n * 5.0))
		var maior := k % 5 == 0
		_tela.draw_line(c + d * r * (0.80 if maior else 0.87), c + d * r * 0.95, TINTA, 4.0 if maior else 2.0, true)
		if maior:
			_tela.draw_string(F_FORTE, c + d * r * 0.62 + Vector2(-20, 9), str(roundi(k * passo / 5.0)),
				HORIZONTAL_ALIGNMENT_CENTER, 40, 27, TINTA)
	_tela.draw_string(F_FORTE, c + Vector2(-50, r * 0.72), nome, HORIZONTAL_ALIGNMENT_CENTER, 100, 20, TINTA)
	var p := Vector2.from_angle(a0 + volta * clampf(valor / teto, 0.0, 1.02))
	_tela.draw_line(c - p * r * 0.16, c + p * r * 0.80, Color("b8371f"), 6.0, true)
	_tela.draw_circle(c, 13.0, TINTA, true, -1.0, true)
