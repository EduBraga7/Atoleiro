class_name MapaPapel
extends Control
## O mapa de papel da serra: neblina, nomes, lugares, rota marcada a lápis de cera, veículos e destino.
## Aproxima com a roda do mouse e anda arrastando; quem abre a tela diz o que mais há para mostrar.

signal clicou(onde: Vector2)

const IMAGEM := preload("res://assets/texturas/mapa_serra.webp")
const RUIDO := preload("res://assets/texturas/ruido.png")
const CERA := Color(0.72, 0.13, 0.06)
const CREME := Color("f0e4c4")
const AZUL := Color("1f4e63")
const ZOOM_MAX := 5.0
const ARRASTO := 7.0
## Nomes que não são lugar de parar. [nome, lugar (m)]
const PAISAGEM := [["Rio Barreiro", Vector2(-408, 560)], ["Serra do Jacu", Vector2(-240, -900)], ["Brejão", Vector2(640, 470)],
	["Represa do Jacu", Vector2(700, -330)], ["Chapada", Vector2(130, -640)], ["Vilarejo", Vector2(-330, 440)], ["São Bento da Serra", Vector2(175, 90)]]

var jornada: Jornada
## Metros de um lado do mapa.
var metros := 2048.0
var centro := Vector2.ZERO:
	set(v):
		centro = _limitar(v)
		_arrumar()
## 1 = o mapa inteiro cabe na altura da janela.
var zoom := 1.0:
	set(v):
		zoom = v
		_encaixar()
var rota := PackedVector2Array():
	set(v):
		rota = v
		_redesenhar()
var destino := Vector2.INF:
	set(v):
		destino = v
		_redesenhar()
## Falso nas telas de balcão, onde o mapa é só ilustração.
var livre := false

var _folha := TextureRect.new()
var _nevoa := TextureRect.new()
var _tinta := Control.new()
var _apertou := Vector2.INF
var _arrastou := false


func _init(da_jornada: Jornada) -> void:
	jornada = da_jornada
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	for t: TextureRect in [_folha, _nevoa]:
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
	_folha.texture = IMAGEM
	_folha.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var casas := ImageTexture.create_from_image(Image.create_from_data(Carreira.CASAS, Carreira.CASAS, false, Image.FORMAT_L8, Carreira.nevoa))
	_nevoa.texture = casas
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/nevoa_mapa.gdshader")
	m.set_shader_parameter("visto", casas)
	m.set_shader_parameter("ruido", RUIDO)
	_nevoa.material = m
	_tinta.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tinta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tinta.draw.connect(_desenhar)
	add_child(_tinta)


func _ready() -> void:
	resized.connect(_encaixar)
	_encaixar()


## Metros -> pixels de tela, com o zoom de agora.
func _escala() -> float:
	return size.y / metros * zoom


## O papel nunca descola da borda da janela.
func _limitar(p: Vector2) -> Vector2:
	if size.y < 1.0:
		return p
	var folga := ((Vector2.ONE * metros * _escala() - size) * 0.5 / _escala()).max(Vector2.ZERO)
	return p.clamp(-folga, folga)


## Mudou o zoom ou a janela: o centro tem outro limite.
func _encaixar() -> void:
	centro = centro


func _arrumar() -> void:
	if size.y < 1.0:
		return
	var lado := metros * _escala()
	for t: TextureRect in [_folha, _nevoa]:
		t.size = Vector2.ONE * lado
		t.position = size * 0.5 - (centro + Vector2.ONE * metros * 0.5) * _escala()
	_redesenhar()


func _redesenhar() -> void:
	_tinta.queue_redraw()


func no_papel(p: Vector2) -> Vector2:
	return size * 0.5 + (p - centro) * _escala()


func no_chao(p: Vector2) -> Vector2:
	return centro + (p - size * 0.5) / _escala()


## Enquadra uma lista de pontos.
func enquadrar(pontos: PackedVector2Array, folga := 130.0) -> void:
	if pontos.is_empty():
		return
	var r := Rect2(pontos[0], Vector2.ZERO)
	for p in pontos:
		r = r.expand(p)
	r = r.grow(folga)
	zoom = clampf(minf(size.x / r.size.x, size.y / r.size.y) * metros / size.y, maxf(1.0, size.x / size.y), ZOOM_MAX * 0.7)
	centro = r.get_center()


func aproximar(fator: float, em := Vector2.INF) -> void:
	var p := em if em != Vector2.INF else size * 0.5
	var fixo := no_chao(p)
	zoom = clampf(zoom * fator, maxf(1.0, size.x / size.y), ZOOM_MAX)
	centro += fixo - no_chao(p)


func andar(passo: Vector2) -> void:
	centro += passo / _escala()


func _gui_input(evento: InputEvent) -> void:
	if not livre:
		return
	if evento is InputEventMouseButton:
		var b := evento as InputEventMouseButton
		if b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			aproximar(1.18, b.position)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			aproximar(1.0 / 1.18, b.position)
		elif b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				_apertou = b.position
				_arrastou = false
			elif _apertou != Vector2.INF:
				if not _arrastou:
					clicou.emit(no_chao(b.position))
				_apertou = Vector2.INF
	elif evento is InputEventMouseMotion and _apertou != Vector2.INF:
		var m := evento as InputEventMouseMotion
		_arrastou = _arrastou or m.position.distance_to(_apertou) > ARRASTO
		if _arrastou:
			andar(-m.relative)


# ------------------------------------------------------------------ desenho

func _desenhar() -> void:
	_tinta.draw_rect(Rect2(Vector2.ZERO, size), Color(0.20, 0.12, 0.07, 0.65), false, 3.0)
	if rota.size() > 1:
		var pts := PackedVector2Array()
		for p in rota:
			pts.append(no_papel(p))
		_tinta.draw_polyline(pts, Color(CERA, 0.28), 14.0, true)
		_tinta.draw_polyline(pts, Color(CERA, 0.92), 5.0, true)
	for n: Array in PAISAGEM:
		if Carreira.vista(n[1], metros):
			_nome(n[0], no_papel(n[1]), 23, Color(Papel.TINTA, 0.62), Papel.F_MEDIA)
	var nomes: Array = []
	for id: String in jornada.lugares:
		_lugar(id, jornada.lugares[id], nomes)
	# Nome que cairia em cima de outro desce uma linha; sem lugar, fica de fora até o zoom abrir espaço.
	nomes.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	var ocupado: Array[Rect2] = []
	for n: Array in nomes:
		var tam := Papel.F_FORTE.get_string_size(n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, n[2])
		for linha in 2:
			var p: Vector2 = n[1] + Vector2(0, linha * 25.0)
			var r := Rect2(p - Vector2(tam.x * 0.5, n[2]), Vector2(tam.x, n[2] + 2.0))
			if not ocupado.any(func(o: Rect2) -> bool: return o.intersects(r)):
				ocupado.append(r)
				_nome(n[0], p, n[2])
				break
	_outros()
	if destino != Vector2.INF:
		var d := no_papel(destino)
		_tinta.draw_circle(d, 15.0, CERA, true, -1.0, true)
		_tinta.draw_circle(d, 10.0, CREME, true, -1.0, true)
		_tinta.draw_circle(d, 5.0, CERA, true, -1.0, true)
	if jornada.marca() != Vector2.INF:
		_alfinete(no_papel(jornada.marca()))
	_veiculo(jornada.caminhao(), true)


func _lugar(id: String, l: Dictionary, nomes: Array) -> void:
	var onde := Vector2(l["x"], l["z"])
	var p := no_papel(onde)
	if not Rect2(Vector2.ZERO, size).grow(30.0).has_point(p):
		return
	var achado := Carreira.achados.has(id)
	match l["tipo"] as String:
		"base":
			_disco(p, 15.0, Papel.TERRA)
			_tinta.draw_colored_polygon(PackedVector2Array([p + Vector2(-8, 7), p + Vector2(-8, -1), p + Vector2(0, -9), p + Vector2(8, -1), p + Vector2(8, 7)]), CREME)
			nomes.append([l["nome"], p + Vector2(0, 36), 25])
		"oficina":
			if Carreira.vista(onde, metros):
				p = _afastar(id, p)
				_disco(p, 12.0, Color("4b4a44"))
				var porca := PackedVector2Array()
				for i in 6:
					porca.append(p + Vector2.from_angle(i * TAU / 6.0) * 8.5)
				_tinta.draw_colored_polygon(porca, CREME)
				_tinta.draw_circle(p, 3.6, Color("4b4a44"), true, -1.0, true)
				if zoom > 1.9:
					nomes.append([l["nome"], p + Vector2(0, 30), 21])
		"bomba":
			if Carreira.vista(onde, metros):
				p = _afastar(id, p)
				_disco(p, 12.0, AZUL)
				_tinta.draw_circle(p + Vector2(0, 2.5), 5.0, CREME, true, -1.0, true)
				_tinta.draw_colored_polygon(PackedVector2Array([p + Vector2(-4.4, 0.2), p + Vector2(0, -8.5), p + Vector2(4.4, 0.2)]), CREME)
				if zoom > 1.9:
					nomes.append([l["nome"], p + Vector2(0, 30), 21])
		"mirante":
			_disco(p, 11.0, Color("45602a") if achado else Color("8a7a55"))
			_tinta.draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 5), p + Vector2(0, -7), p + Vector2(7, 5)]), CREME)
			if achado and zoom > 1.6:
				nomes.append([l["nome"], p + Vector2(0, 29), 20])
		"esconderijo":
			if achado:
				_tinta.draw_circle(p, 4.0, Color(Papel.TINTA, 0.35), true, -1.0, true)
			elif Carreira.conhecidos.has(id):
				_letra(p, "?", Color("a8751a"))
		"carcaca":
			if Carreira.conhecidos.has(id) and not achado:
				_letra(p, "!", Color("6d3b22"))


## Oficina e bomba ficam coladas à base: na vista geral, um pouco para o lado dela.
func _afastar(id: String, p: Vector2) -> Vector2:
	for base: String in jornada.lugares:
		var l: Dictionary = jornada.lugares[base]
		if l["tipo"] == "base":
			var b := no_papel(Vector2(l["x"], l["z"]))
			if b.distance_to(p) < 30.0:
				return b + (Vector2(30, -4) if jornada.lugares[id]["tipo"] == "oficina" else Vector2(-30, -4))
	return p


func _outros() -> void:
	for id: String in jornada.comboio.frota:
		if id != Carreira.veiculo:
			_veiculo(jornada.comboio.frota[id], false)
	if jornada.socorrido() != null:
		var s := jornada.socorrido().global_position
		_letra(no_papel(Vector2(s.x, s.z)), "S", CERA)


func _veiculo(c: Caminhao, dirigido: bool) -> void:
	var p := no_papel(Vector2(c.global_position.x, c.global_position.z))
	var cor := Color(c.ficha.medida("pintura") as String)
	if not dirigido:
		_disco(p, 12.0, cor)
		var letra: String = (c.ficha.medida("nome") as String).left(1)
		_tinta.draw_string(Papel.F_FORTE, p + Vector2(-20, 6.5), letra, HORIZONTAL_ALIGNMENT_CENTER, 40, 19, CREME)
		return
	var frente := Vector2(-c.global_basis.z.x, -c.global_basis.z.z).normalized()
	var lado := frente.orthogonal()
	_tinta.draw_circle(p, 17.0, CREME, true, -1.0, true)
	_tinta.draw_arc(p, 17.0, 0, TAU, 32, cor.darkened(0.15), 3.5, true)
	_tinta.draw_colored_polygon(PackedVector2Array([p + frente * 13.0, p - frente * 8.0 + lado * 8.5, p - frente * 4.0, p - frente * 8.0 - lado * 8.5]),
		cor.darkened(0.15))


func _disco(p: Vector2, r: float, cor: Color) -> void:
	_tinta.draw_circle(p + Vector2(1.5, 2.5), r + 2.0, Color(0, 0, 0, 0.30), true, -1.0, true)
	_tinta.draw_circle(p, r + 2.0, CREME, true, -1.0, true)
	_tinta.draw_circle(p, r, cor, true, -1.0, true)


func _letra(p: Vector2, letra: String, cor: Color) -> void:
	_disco(p, 12.0, cor)
	_tinta.draw_string(Papel.F_FORTE, p + Vector2(-20, 7.5), letra, HORIZONTAL_ALIGNMENT_CENTER, 40, 22, CREME)


func _alfinete(p: Vector2) -> void:
	_tinta.draw_line(p, p + Vector2(5, -20), Papel.TINTA, 2.5, true)
	_tinta.draw_circle(p + Vector2(5, -25), 9.0, CREME, true, -1.0, true)
	_tinta.draw_circle(p + Vector2(5, -25), 7.0, Color("c98a1e"), true, -1.0, true)


func _nome(texto: String, p: Vector2, tam: int, cor := Papel.TINTA, fonte: Font = Papel.F_FORTE) -> void:
	var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	p.x = clampf(p.x - largura * 0.5, 10.0, size.x - largura - 10.0)
	_tinta.draw_string_outline(fonte, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 8, Color(0.93, 0.87, 0.72, 0.85))
	_tinta.draw_string(fonte, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)
