extends Node
## Fotografa o Tropeiro visto de cima, com fundo transparente: é o caminhão que o visitante dirige no site.
## Uso (com janela): godot --path . res://testes/caminhao_de_cima.tscn -- /caminho/saida.png

## Quanto do mundo cabe na foto, em metros (comprimento x largura).
const AREA := Vector2(8.0, 4.0)


func _ready() -> void:
	var foto := SubViewport.new()
	foto.size = Vector2i(960, 480)
	foto.transparent_bg = true
	foto.own_world_3d = true
	foto.msaa_3d = Viewport.MSAA_4X
	foto.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(foto)
	var amb := Environment.new()
	amb.background_mode = Environment.BG_CLEAR_COLOR
	amb.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.ambient_light_color = Color(0.86, 0.88, 0.95)
	amb.ambient_light_energy = 0.75
	amb.tonemap_mode = Environment.TONE_MAPPER_AGX
	amb.tonemap_exposure = 1.25
	var no_amb := WorldEnvironment.new()
	no_amb.environment = amb
	foto.add_child(no_amb)
	var sol := DirectionalLight3D.new()
	sol.light_color = Color(1.0, 0.86, 0.68)
	sol.light_energy = 1.8
	sol.shadow_enabled = true
	foto.add_child(sol)
	sol.look_at_from_position(Vector3(-3.0, 5.0, -3.0), Vector3.ZERO)
	var caminhao := VisualCaminhao.estatico("tropeiro", true, "", 0.0)
	# O modelo olha para -Z; na foto ele aponta para a direita (+X).
	caminhao.rotation.y = -PI / 2.0
	foto.add_child(caminhao)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = AREA.x
	foto.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 12.0, 0.0), Vector3.ZERO, Vector3.FORWARD)
	camera.make_current()
	for i in 12:
		await RenderingServer.frame_post_draw
	foto.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
