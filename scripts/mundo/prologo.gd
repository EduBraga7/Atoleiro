class_name Prologo
extends Node3D
## Cena que abre uma carreira nova: a rádio conta como a chuva fechou a serra enquanto o Tropeiro volta para a cooperativa.
## Acontece no mapa de verdade; o caminhão anda pela física do jogo, com um piloto simples no lugar do jogador.
## Tempos e falas em config/prologo.cfg; o som sai de ferramentas/gerar_prologo.py.

## Tudo preto: hora de arrumar o mundo para o jogo.
signal acabou

enum { NAO, NOVA_CARREIRA, REVER }

const ROTEIRO := "res://config/prologo.cfg"
const SOM := "res://assets/sons/prologo.ogg"
const CREME := Color("eadfc2")
const PRETO := Color(0.03, 0.02, 0.015)
## Altura das tarjas de cinema, em fração da tela.
const TARJA := 0.115
## Quem ainda não apertou nada vê a dica de pular por este tempo (s).
const DICA := 4.5
## Diferença (s) entre som e imagem que já se nota.
const DESCOMPASSO := 0.2

## Câmera: MUNDO = pontos do mapa, com y acima do chão; TRIPE = plantada no mapa, seguindo o caminhão com o
## olhar (alvo contado a partir dele); JUNTO = presa ao caminhão; CABINE = a do jogo. Olho e alvo: começo -> fim do plano.
enum { MUNDO, TRIPE, JUNTO, CABINE }
## plano: [tipo, olho, olho no fim, alvo, alvo no fim, abertura, abertura no fim, hora, tempo (Clima.TEMPOS)]
const PLANOS := {
	"torre": [MUNDO, Vector3(-846, 7, -300), Vector3(-852, 12, -304), Vector3(-882, 16.5, -343), Vector3(-882, 20, -343), 47.0, 43.0, 3, 2],
	"ponte": [MUNDO, Vector3(47, 4.6, -146), Vector3(50, 4.2, -145), Vector3(66, 3.2, -152), Vector3(66, 3.4, -153), 50.0, 46.0, 0, 2],
	"barreira": [MUNDO, Vector3(963, 1.7, -368), Vector3(963, 2.6, -365), Vector3(964.5, 1.2, -350), Vector3(964.5, 2.6, -350), 56.0, 52.0, 0, 2],
	"brejao": [MUNDO, Vector3(603.5, 1.1, 431), Vector3(600.5, 1.0, 432.5), Vector3(592.8, 1.7, 424), Vector3(592.8, 1.6, 424), 50.0, 46.0, 0, 1],
	"cidade": [MUNDO, Vector3(179, 9.5, 157), Vector3(178, 8.2, 150), Vector3(177, 6, 92), Vector3(177, 6.5, 92), 46.0, 44.0, 3, 1],
	"cabine": [CABINE, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 60.0, 56.0, 0, 1],
	"vau": [TRIPE, Vector3(-426, 2.0, 494), Vector3(-428.5, 1.8, 492), Vector3(0, 1.1, 0), Vector3(0, 1.2, 0), 42.0, 38.0, 0, 1],
	"roda": [JUNTO, Vector3(-2.7, 0.55, 3.9), Vector3(-2.5, 0.5, 3.4), Vector3(-1.0, 0.45, 1.6), Vector3(-1.0, 0.5, 1.2), 46.0, 42.0, 0, 1],
	"chegada": [TRIPE, Vector3(-590, 1.3, 599), Vector3(-594, 3.4, 602), Vector3(0, 1.7, 0), Vector3(0, 1.5, 0), 30.0, 56.0, 0, 0],
}
## Trecho de cada plano com o caminhão: velocidade (km/h) e [via, de, até] em pontos da via (negativo conta do fim).
const VIAGENS := {
	"cabine": [24.0, ["curta", 13, 0]],
	"vau": [19.0, ["curta", 27, 17]],
	"roda": [34.0, ["curta", 38, 29]],
	"chegada": [29.0, ["longa", 1, 0], ["asfalto", -1, -6]],
}
## Quando arranca (s), para já aparecer embalado no primeiro plano dele.
const PARTIDA := 29.5
## Acima disto (km/h) sai da reduzida e do bloqueio.
const DEVAGAR := 20.0

## Raios da noite da torre: [quando (s), força]. Só nos respiros da fala.
const RAIOS := [[2.5, 0.8], [2.8, 0.45], [7.9, 1.0], [8.25, 0.6]]
## Luz vermelha no alto da torre: altura (m) e período do pisca (s).
const FAROLETE := 35.1
const PISCA := 1.6

## Definido pelo menu antes de abrir o mapa; o mapa lê e zera.
static var pedido := NAO
## Veículo escolhido no menu, para devolver depois de rever: a cena é sempre do Tropeiro.
static var veiculo_antes := ""

## Só imagem, sem som e sem esperar o relógio: para fotografar (testes/captura.gd chama avancar).
var parado := false
## Instante da cena (s).
var instante := 0.0

var _terreno: Terreno
var _caminhao: Caminhao
var _clima: Clima
var _camera_jogo: CameraJogo
var _mudar_hora: Callable
var _focar: Callable
var _cfg := ConfigFile.new()
var _cortes := {}
var _falas: Array = []
## Volume dos sons do jogo na cena (dB), por plano, e quanto a fala os abaixa agora.
var _mundo := {}
var _abafa := 0.0
var _plano := ""
var _comeco := 0.0
var _termina := 0.0
var _caminho := PackedVector2Array()
var _proximo := 0
var _kmh := 0.0
var _rodando := false
var _fechou := false
var _raio := 0
## Quadros até o céu voltar a repartir a conta.
var _virada := 0
var _farolete := OmniLight3D.new()
var _brilho := StandardMaterial3D.new()
var _camera := Camera3D.new()
var _som := AudioStreamPlayer.new()
var _capa := CanvasLayer.new()
var _preto := ColorRect.new()
var _tarjas: Array[ColorRect] = []
var _legenda: Label
var _dica: Label
var _titulo: Label


func _init() -> void:
	if _cfg.load(ROTEIRO) != OK:
		push_error("Falha ao ler " + ROTEIRO)
	for nome in _cfg.get_section_keys("cortes"):
		_cortes[nome] = float(_cfg.get_value("cortes", nome))
	for nome in _cfg.get_section_keys("falas"):
		_falas.append(_cfg.get_value("falas", nome))
	for nome in _cfg.get_section_keys("mundo"):
		_mundo[nome] = float(_cfg.get_value("mundo", nome))


## Saiu da cena por qualquer caminho: o jogo volta a soar no volume dele.
func _exit_tree() -> void:
	_volume_do_mundo(0.0)


## `mudar_hora` recebe o índice da hora; `focar`, o nó em volta do qual o capim e o chão ganham detalhe.
func ligar(terreno: Terreno, caminhao: Caminhao, clima: Clima, camera_jogo: CameraJogo, mudar_hora: Callable, focar: Callable) -> void:
	_terreno = terreno
	_caminhao = caminhao
	_clima = clima
	_camera_jogo = camera_jogo
	_mudar_hora = mudar_hora
	_focar = focar
	_montar_capa()
	_camera.near = 0.1
	_camera.far = 3000.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_por_caminhao()
	_por_encalhado()
	_por_farolete()


## A torre já tem a lâmpada; de longe e na chuva ela só aparece com um halo em volta.
func _por_farolete() -> void:
	for c: Dictionary in _terreno.dados["construcoes"]:
		if c["tipo"] == "torre_radio":
			_farolete.position = Vector3(c["x"], float(c["y"]) + FAROLETE, c["z"])
	_farolete.light_color = Color(1.0, 0.12, 0.05)
	_farolete.omni_range = 16.0
	_farolete.light_volumetric_fog_energy = 6.0
	var halo := GradientTexture2D.new()
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(0.5, 0.0)
	halo.gradient = Gradient.new()
	halo.gradient.offsets = PackedFloat32Array([0.0, 0.10, 0.35, 1.0])
	halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
	_brilho.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brilho.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brilho.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_brilho.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_brilho.albedo_texture = halo
	var disco := MeshInstance3D.new()
	disco.mesh = QuadMesh.new()
	(disco.mesh as QuadMesh).size = Vector2.ONE * 3.2
	disco.material_override = _brilho
	disco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_farolete.add_child(disco)
	add_child(_farolete)


## O da patrulha, no lugar em que a carreira o esconde. Só de enfeite: some com a cena.
func _por_encalhado() -> void:
	var l: Dictionary = _terreno.dados["lugares"]["c_brejao"]
	var corpo := Patio.parado("carcara", "", 0.9)
	var frente := Basis(Vector3.UP, deg_to_rad(l["rumo"])) * Vector3.FORWARD
	corpo.transform = Transform3D(Basis.looking_at(frente, _terreno.normal(l["x"], l["z"])) * Basis(Vector3.BACK, 0.10) * Basis(Vector3.RIGHT, -0.07),
		Vector3(l["x"], _terreno.altura(l["x"], l["z"]) - 0.5, l["z"]))
	add_child(corpo)


func _por_caminhao() -> void:
	_tracar("cabine")
	_caminhao.jogador = false
	_caminhao.encenado = true
	_caminhao.reposicionar(_na_via())
	_caminhao.sujeira = 0.45
	_caminhao.cmd_freio_mao = true
	var tr := _caminhao.transmissao
	tr.automatico = true
	tr.quatro_por_quatro = true


## Instante em que um plano começa.
func corte(plano: String) -> float:
	return _cortes[plano]


## O plano no ar em `t`.
func plano_em(t: float) -> String:
	var nome := "torre"
	for plano: String in PLANOS:
		if t >= corte(plano):
			nome = plano
	return nome


func _tracar(plano: String) -> void:
	_caminho.clear()
	_proximo = 1
	var viagem: Array = VIAGENS[plano]
	_kmh = viagem[0]
	for trecho: Array in viagem.slice(1):
		var via: Array = _terreno.dados["rotas"][trecho[0]]
		for i in range(trecho[1], int(trecho[2]) - 1, -1):
			_caminho.append(Vector2(via[i][0], via[i][1]))


## Começo do trecho, acompanhando o chão e virado para o ponto seguinte.
func _na_via() -> Transform3D:
	var a := _caminho[0]
	var d := _caminho[1] - a
	return Transform3D(Basis.looking_at(Vector3(d.x, 0.0, d.y), _terreno.normal(a.x, a.y)), Vector3(a.x, _terreno.altura(a.x, a.y) + 0.12, a.y))


## Leva o caminhão embalado para outro trecho: mola, marcha e roda continuam como estavam, e o corte não mostra tranco.
func _transportar() -> void:
	var destino := _na_via()
	var estado := PhysicsServer3D.body_get_direct_state(_caminhao.get_rid())
	var antes := _caminhao.global_position
	destino.origin.y = _terreno.altura(destino.origin.x, destino.origin.z) + antes.y - _terreno.altura(antes.x, antes.z)
	estado.transform = destino
	# O atoleiro quase para o caminhão; o plano seguinte já o pega embalado.
	var embalo := maxf(_caminhao.velocidade, _kmh / 3.6 * 0.9)
	estado.linear_velocity = -destino.basis.z * embalo
	for roda in _caminhao.rodas:
		roda.giro = embalo / roda.raio
	estado.angular_velocity = Vector3.ZERO
	_caminhao.global_transform = destino
	_caminhao.relevar()
	_caminhao.carroceria.zerar_tranco()
	_caminhao.reset_physics_interpolation()


## Passa por todos os planos com a tela preta, para nenhum corte engasgar montando sombra e textura; depois começa.
func rodar() -> void:
	# A tela está preta e os planos passam correndo: nada do que soa agora faz sentido.
	_volume_do_mundo(-80.0)
	for nome: String in PLANOS:
		_abrir_plano(nome)
		_enquadrar(0.0)
		for i in 2:
			await get_tree().process_frame
			if _fechou:
				return
	_plano = ""
	_som.stream = load(SOM)
	_som.play()
	_dica.show()
	_rodando = true


func _process(dt: float) -> void:
	if not _rodando or parado or _fechou:
		return
	var passo := minf(dt, 0.1)
	# O som manda: quem engasga é a imagem, e ela alcança. Gravando vídeo (--write-movie) os dois já andam juntos.
	if _som.playing and not OS.has_feature("movie"):
		var falta := _som.get_playback_position() + AudioServer.get_time_since_last_mix() - instante
		if absf(falta) > DESCOMPASSO:
			passo = maxf(falta, 0.0)
	avancar(passo)


## A cena inteira anda por aqui.
func avancar(dt: float) -> void:
	instante += dt
	var t := instante
	var nome := plano_em(t)
	_virada -= 1
	if _virada == 0:
		_clima.ambiente.environment.sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	if nome != _plano:
		_abrir_plano(nome)
	_enquadrar(clampf(inverse_lerp(_comeco, _termina, t), 0.0, 1.0))
	var titulo: float = _cortes["titulo"]
	_preto.color.a = 1.0 - smoothstep(_cortes["torre"], (_cortes["torre"] as float) + 1.4, t) * (1.0 - smoothstep(titulo - 0.9, titulo - 0.15, t))
	_titulo.modulate.a = smoothstep(titulo, titulo + 0.12, t)
	_titulo.scale = Vector2.ONE * lerpf(1.0, 1.045, clampf((t - titulo) / 5.0, 0.0, 1.0))
	var aceso := smoothstep(0.35, 0.6, absf(fposmod(t / PISCA, 1.0) - 0.5) * 2.0)
	_farolete.light_energy = 5.0 * aceso
	_brilho.albedo_color = Color(1.0, 0.13, 0.06) * (0.15 + 1.6 * aceso)
	while _raio < RAIOS.size() and t >= (RAIOS[_raio][0] as float):
		_clima.relampejar(RAIOS[_raio][1])
		_raio += 1
	_dica.modulate.a = smoothstep(0.6, 1.2, t) * (1.0 - smoothstep(DICA, DICA + 0.6, t))
	_abaixar(dt)
	_legenda.text = ""
	for fala: Array in _falas:
		if t >= float(fala[0]) and t < float(fala[0]) + _duracao(fala[1]):
			_legenda.text = fala[1]
	if t > titulo + 0.6 and not _fechou and not parado:
		_fechou = true
		acabou.emit()


## O locutor manda: motor, chuva e água descem antes de ele abrir a boca e voltam quando acaba.
func _abaixar(dt: float) -> void:
	var fala := 0.0
	for f: Array in _falas:
		if instante >= float(f[0]) - (_mundo["antes"] as float) and instante < float(f[0]) + _duracao(f[1]):
			fala = _mundo["fala"]
	_abafa = lerpf(_abafa, fala, 1.0 - exp(-(_mundo["rapidez"] as float) * dt))
	# O volume do plano muda seco, junto com o corte: suave, o motor da cabine estouraria no primeiro instante.
	_volume_do_mundo((_mundo.get(_plano, 0.0) as float) + _abafa)


func _volume_do_mundo(db: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(AudioCaminhao.MUNDO), db)


## Tempo de leitura da legenda: o da fala, com folga para quem lê devagar.
static func _duracao(texto: String) -> float:
	return 1.6 + texto.length() * 0.058


func _abrir_plano(nome: String) -> void:
	_plano = nome
	_comeco = _cortes[nome]
	_termina = _cortes["titulo"]
	for outro: String in PLANOS:
		if (_cortes[outro] as float) > _comeco:
			_termina = minf(_termina, _cortes[outro])
	var p: Array = PLANOS[nome]
	if instante > PARTIDA and VIAGENS.has(nome) and nome != "cabine":
		_tracar(nome)
		_transportar()
	_camera_jogo.cabine = p[0] == CABINE
	_camera_jogo.set_process(p[0] == CABINE)
	(_camera_jogo if p[0] == CABINE else _camera).make_current()
	_focar.call(_camera if p[0] == MUNDO else _caminhao)
	# O corte troca a hora: a luz do céu tem de virar no mesmo quadro. Só nele: as nuvens andam, e o céu
	# inteiro recalculado a cada quadro custaria caro.
	_clima.ambiente.environment.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_virada = 2
	_mudar_hora.call(p[7])
	_caminhao.farol = true
	# No plano da roda ela tem de patinar: só a tração traseira empurra.
	_caminhao.transmissao.quatro_por_quatro = nome != "roda"
	if nome == "chegada":
		# O tempo abre na frente do jogador, com o chão ainda encharcado.
		_clima.tempo = p[8]
	else:
		_clima.fixar(p[8])


## Posição e rumo do caminhão, sem o balanço.
func _eixo() -> Transform3D:
	var t := _caminhao.get_global_transform_interpolated()
	return Transform3D(Basis(Vector3.UP, t.basis.get_euler().y), t.origin)


func _enquadrar(f: float) -> void:
	var p: Array = PLANOS[_plano]
	var olho := (p[1] as Vector3).lerp(p[2], f)
	var alvo := (p[3] as Vector3).lerp(p[4], f)
	_camera.fov = lerpf(p[5], p[6], f)
	match p[0]:
		MUNDO:
			olho.y += _terreno.altura(olho.x, olho.z)
			alvo.y += _terreno.altura(alvo.x, alvo.z)
		TRIPE:
			olho.y += _terreno.altura(olho.x, olho.z)
			alvo = _eixo() * alvo
		JUNTO:
			olho = _eixo() * olho
			alvo = _eixo() * alvo
		CABINE:
			return
	olho.y = maxf(olho.y, _terreno.altura(olho.x, olho.z) + 0.25)
	_camera.look_at_from_position(olho, alvo, Vector3.UP)


# ------------------------------------------------------------------ o piloto

func _physics_process(_dt: float) -> void:
	if _caminhao == null or _fechou:
		return
	if instante < PARTIDA or _proximo >= _caminho.size():
		_caminhao.cmd_acelerar = 0.0
		_caminhao.cmd_volante = 0.0
		_caminhao.cmd_freio_mao = true
		return
	_caminhao.cmd_freio_mao = false
	var inversa := _caminhao.global_transform.affine_inverse()
	var p := Vector3.ZERO
	while _proximo < _caminho.size():
		p = inversa * Vector3(_caminho[_proximo].x, _caminhao.global_position.y, _caminho[_proximo].y)
		if Vector2(p.x, p.z).length() > 6.0 and p.z < 0.0:
			break
		_proximo += 1
	var rumo := atan2(p.x, -p.z)
	var forte := _kmh < DEVAGAR or _plano == "roda"
	_caminhao.transmissao.reduzida = forte
	_caminhao.transmissao.bloqueio = forte
	var falta := _kmh * clampf(1.35 - absf(rumo) * 1.5, 0.45, 1.0) - _caminhao.velocidade_kmh()
	_caminhao.cmd_volante = clampf(rumo * 1.8, -1.0, 1.0)
	_caminhao.cmd_acelerar = clampf(falta * 0.2, 0.0, 0.9)
	_caminhao.cmd_frear = clampf(-falta * 0.08 - 0.1, 0.0, 1.0) if _caminhao.velocidade > 1.0 else 0.0


# ------------------------------------------------------------------ tela

func _montar_capa() -> void:
	_capa.layer = 30
	_capa.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_capa)
	for i in 2:
		var tarja := ColorRect.new()
		tarja.color = Color.BLACK
		tarja.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tarja.set_anchors_preset(Control.PRESET_FULL_RECT)
		tarja.anchor_top = 1.0 - TARJA if i == 1 else 0.0
		tarja.anchor_bottom = 1.0 if i == 1 else TARJA
		_capa.add_child(tarja)
		_tarjas.append(tarja)
	_legenda = _letra("", 34, Papel.F_MEDIA)
	_legenda.anchor_top = 1.0 - TARJA
	_legenda.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_legenda.add_theme_constant_override("shadow_offset_y", 2)
	_preto.color = PRETO
	_preto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_preto)
	_titulo = _letra("ATOLEIRO", 170, Papel.F_TITULO)
	_titulo.add_theme_color_override("font_shadow_color", Color(0.38, 0.13, 0.05))
	_titulo.add_theme_constant_override("shadow_offset_x", 5)
	_titulo.add_theme_constant_override("shadow_offset_y", 6)
	_titulo.modulate.a = 0.0
	_titulo.resized.connect(func() -> void: _titulo.pivot_offset = _titulo.size * 0.5)
	_dica = _letra("", 24, Papel.F_MEDIA)
	_dica.text = "Ⓐ pula" if Controles.usando_controle else "Espaço pula"
	_dica.anchor_bottom = TARJA
	_dica.offset_right = -48.0
	_dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dica.modulate.a = 0.0
	_dica.hide()
	_capa.add_child(_som)


func _letra(texto: String, tam: int, fonte: Font) -> Label:
	var l := Papel.texto(texto, tam, CREME, fonte)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_capa.add_child(l)
	return l


## Espaço, Enter, Esc ou o botão de baixo do controle pulam; qualquer outra tecla só lembra disso.
func _input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion or evento is InputEventJoypadMotion:
		return
	get_viewport().set_input_as_handled()
	if _fechou or not evento.is_pressed() or evento.is_echo():
		return
	if evento.is_action("ui_accept") or evento.is_action("ui_cancel") or evento.is_action("pausa"):
		_pular()
	elif _rodando and instante > DICA:
		var t := create_tween()
		t.tween_property(_dica, "modulate:a", 1.0, 0.2)
		t.tween_interval(2.0)
		t.tween_property(_dica, "modulate:a", 0.0, 0.5)


func _pular() -> void:
	_fechou = true
	var t := create_tween().set_parallel()
	t.tween_property(_preto, "color:a", 1.0, 0.3)
	t.tween_property(_legenda, "modulate:a", 0.0, 0.2)
	t.tween_property(_titulo, "modulate:a", 0.0, 0.2)
	t.tween_property(_som, "volume_db", -60.0, 0.5)
	await t.finished
	_som.stop()
	acabou.emit()


## O mundo está pronto: abre no jogo. O nome fica até o acorde final.
func descobrir() -> void:
	_clima.ambiente.environment.sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	await _ate_o_acorde()
	var t := create_tween().set_parallel()
	t.tween_property(_preto, "color:a", 0.0, 1.4).set_trans(Tween.TRANS_SINE)
	t.tween_property(_titulo, "modulate:a", 0.0, 0.9)
	t.tween_method(_volume_do_mundo, AudioServer.get_bus_volume_db(AudioServer.get_bus_index(AudioCaminhao.MUNDO)), 0.0, 1.4)
	for tarja in _tarjas:
		t.tween_property(tarja, "modulate:a", 0.0, 1.8)
	await t.finished
	if _som.playing:
		await _som.finished
	queue_free()


## Só rever: termina no nome do jogo, sem abrir o mapa.
func encerrar() -> void:
	await _ate_o_acorde()
	var t := create_tween().set_parallel()
	t.tween_property(_titulo, "modulate:a", 0.0, 0.9)
	t.tween_property(_som, "volume_db", -60.0, 1.2)
	await t.finished


func _ate_o_acorde() -> void:
	_legenda.hide()
	_dica.hide()
	while _som.playing and _som.get_playback_position() < (_cortes["fim"] as float):
		await get_tree().process_frame
