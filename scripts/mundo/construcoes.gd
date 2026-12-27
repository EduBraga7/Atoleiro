class_name Construcoes
extends Node3D
## Casas, ponte, postes, cercas e placas do mapa. As caixas de colisão e as lâmpadas vêm prontas de
## ferramentas/gerar_construcoes.py.

const MODELOS := "res://assets/modelos/construcoes.glb"
const DADOS := "res://assets/modelos/construcoes.json"
const PISOS := "res://assets/texturas/pisos/"
const FONTE := preload("res://assets/fontes/alfa_slab_one.woff2")
const FONTE_FINA := preload("res://assets/fontes/barlow_condensed_700.woff2")
const SHADER := preload("res://shaders/construcao.gdshader")
const SHADER_LUZ := preload("res://shaders/luz_casa.gdshader")

## textura, escala (1/m), tinta, pintado, gasto, normal, barro no pé, limo, metal, telhas
const MATERIAIS := {
	"Reboco": ["reboco", 0.45, Color(1, 1, 1), 1.0, 0.22, 0.6, 1.0, 0.25, 0.0, false],
	"Tijolo": ["tijolo", 0.75, Color(1, 1, 1), 0.0, 0.0, 1.0, 0.8, 0.25, 0.0, false],
	"Tabua": ["tabua", 0.55, Color(1, 1, 1), 0.0, 0.0, 1.0, 0.7, 0.35, 0.0, false],
	"Pintada": ["tabua", 0.55, Color(1, 1, 1), 1.0, 0.65, 0.5, 0.4, 0.05, 0.0, false],
	"TelhaBarro": ["telha", 1.1, Color(1.05, 1.0, 0.95), 0.0, 0.0, 0.5, 0.0, 0.55, 0.0, true],
	"Zinco": ["zinco", 0.5, Color(1, 1, 1), 0.0, 0.0, 0.5, 0.3, 0.1, 0.6, false],
	"Cimento": ["pedra", 0.55, Color(1.10, 1.18, 1.26), 0.0, 0.0, 0.35, 0.9, 0.4, 0.0, false],
	"Ferro": ["pedra", 1.2, Color(1, 1, 1), 1.0, 0.0, 0.15, 0.4, 0.0, 0.5, false],
	"Mourao": ["casca", 0.7, Color(1.0, 0.98, 0.95), 0.0, 0.0, 0.9, 0.8, 0.45, 0.0, false],
	"Fibra": ["pedra", 0.5, Color(1, 1, 1), 1.0, 0.0, 0.05, 0.0, 0.1, 0.0, false],
	"Juta": ["juta", 2.6, Color(1, 1, 1), 0.0, 0.0, 0.9, 0.0, 0.0, 0.0, false],
}
## Cal, azul-claro, amarelo, rosa, verde-água e ocre: as cores de casa do interior.
const PAREDES: Array[Color] = [Color(0.88, 0.86, 0.80), Color(0.56, 0.70, 0.75), Color(0.86, 0.72, 0.42),
	Color(0.80, 0.56, 0.48), Color(0.62, 0.74, 0.60), Color(0.90, 0.87, 0.78), Color(0.78, 0.60, 0.38)]
const CAIADAS := ["capela", "posto", "galpao", "venda", "vereda", "oficina", "bomba", "matriz", "coreto", "casarao", "estacao", "torre_radio",
	"vertedouro", "olaria", "tapera", "barreira"]
const TINTA_ESCURA := Color(0.10, 0.05, 0.03)
const TINTA_AZUL := Color(0.06, 0.16, 0.30)
const TINTA_CLARA := Color(0.90, 0.86, 0.74)
## texto, lugar, tamanho do pixel, cor. "%s" vira o preço do litro naquele lugar.
const LETREIROS := {
	"galpao": [["COOPERATIVA DO VALE", Vector3(0, 4.85, -5.47), 0.0072, TINTA_CLARA]],
	"venda": [["SECOS E MOLHADOS", Vector3(0, 3.86, -2.72), 0.0052, TINTA_AZUL]],
	"posto": [["POSTO DE SAÚDE", Vector3(0, 2.84, -4.31), 0.0028, TINTA_AZUL]],
	"escritorio": [["BALANÇA E NOTAS", Vector3(0.6, 2.62, -2.52), 0.0026, TINTA_AZUL]],
	"vereda": [["POSTO VEREDA", Vector3(0, 5.50, -6.62), 0.0092, TINTA_CLARA], ["VEREDA", Vector3(-7.7, 4.38, -6.69), 0.0050, TINTA_CLARA],
		["24 HORAS", Vector3(-7.7, 3.90, -6.69), 0.0030, TINTA_CLARA], ["DIESEL", Vector3(-7.7, 3.30, -6.68), 0.0042, TINTA_AZUL],
		["%s", Vector3(-7.7, 2.86, -6.68), 0.0062, TINTA_ESCURA], ["ÓLEO  ·  FILTRO  ·  CAFÉ", Vector3(0, 2.62, 3.09), 0.0026, TINTA_AZUL]],
	"bomba": [["DIESEL  %s", Vector3(0, 2.42, -1.16), 0.0030, TINTA_AZUL]],
	"oficina": [["OFICINA DO NIVALDO", Vector3(2.75, 4.88, -4.77), 0.0085, TINTA_CLARA],
		["MECÂNICA · SOLDA · PNEU", Vector3(-5.5, 4.88, -4.77), 0.0032, TINTA_CLARA], ["BORRACHARIA", Vector3(9.6, 3.35, -8.65), 0.0034, TINTA_ESCURA]],
	"serraria": [["SERRARIA DO TONHO", Vector3(0, 4.15, -6.03), 0.0092, TINTA_CLARA]],
	"estacao": [["JACU", Vector3(0, 4.72, -0.72), 0.0090, TINTA_AZUL]],
	"cavalete": [["PONTE CAÍDA", Vector3(0, 1.52, -0.20), 0.0032, TINTA_ESCURA]],
}
## O mesmo prédio em outro lugar tem outro dono: lugar do mapa -> tipo -> frase do primeiro letreiro.
const LETREIRO_DO_LUGAR := {
	"cidade": {"galpao": "ARMAZÉM SÃO BENTO", "venda": "EMPÓRIO CENTRAL"},
	"igreja": {"venda": "EMPÓRIO CENTRAL"},
	"hospital": {"posto": "HOSPITAL SÃO BENTO", "venda": "EMPÓRIO CENTRAL"},
	"oficina_cidade": {"oficina": "OFICINA DA PRAÇA"},
	"oficina_serraria": {"oficina": "BARRACÃO DE SOLDA"},
	"tulha": {"galpao": "FAZENDA BOA VISTA"},
	"curral": {"galpao": "FAZENDA BOA VISTA"},
	"porto": {"venda": "PEIXE E GELO"},
	"pier": {"venda": "PEIXE E GELO"},
}
const SOMBRA_ATE := 150.0
## Até onde cada tamanho de construção é desenhado (m): placa some antes de casa, torre se vê de longe.
const VER_PEQUENO := 260.0
const VER_MEDIO := 700.0

var luzes: Array[Light3D] = []

var _lugares: Dictionary = {}
var _info := {}
var _malhas := {}
## Peças que só existem antes ou depois de uma obra: {nos: Array[Node3D], corpo, ate, desde}
var _de_obra: Array[Dictionary] = []


func criar(dados: Dictionary) -> void:
	if not dados.has("construcoes"):
		return
	_lugares = dados.get("lugares", {})
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DADOS))
	var com_visual := DisplayServer.get_name() != "headless"
	var malhas := _carregar() if com_visual else {}
	_info = info
	_malhas = malhas
	var postes: Array = []
	for linha: Array in dados["postes"]:
		for p: Array in linha:
			postes.append({"tipo": "poste", "x": p[0], "y": p[1], "z": p[2], "rumo": p[3]})
	var i := 0
	for c: Dictionary in dados["construcoes"] + postes:
		var tipo: String = c["tipo"]
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(c["rumo"])), Vector3(c["x"], c["y"], c["z"]))
		var corpo := _colidir(info[tipo]["caixas"], t)
		var antes := get_child_count()
		if com_visual:
			_desenhar(malhas[tipo], tipo, t, i, info[tipo]["luzes"], c)
		if c.has("ate") or c.has("desde"):
			var nos: Array[Node3D] = []
			for k in range(antes, get_child_count()):
				nos.append(get_child(k) as Node3D)
			_de_obra.append({"nos": nos, "corpo": corpo, "ate": c.get("ate", ""), "desde": c.get("desde", "")})
		i += 1
	mostrar_obras([])
	if com_visual:
		_cercar(dados["cercas"], malhas["mourao"])
		_fiar(dados["postes"])


## Ponte consertada, barreira removida: troca o que se vê e o que se bate conforme as obras prontas.
func mostrar_obras(prontas: Array) -> void:
	for d in _de_obra:
		var existe: bool = (d["ate"] == "" or not prontas.has(d["ate"])) and (d["desde"] == "" or prontas.has(d["desde"]))
		(d["corpo"] as StaticBody3D).collision_layer = Terreno.CAMADA_OBSTACULO if existe else 0
		for no: Node3D in d["nos"]:
			if no is Light3D:
				if existe:
					no.remove_meta("apagada")
				else:
					no.set_meta("apagada", true)
				no.visible = no.visible and existe
			else:
				no.visible = existe


## Um objeto a mais, fora dos dados do mapa. Devolve o corpo, com o desenho dentro.
func avulso(tipo: String, t: Transform3D) -> StaticBody3D:
	var corpo := _colidir(_info[tipo]["caixas"], t)
	if not _malhas.is_empty():
		var no := MeshInstance3D.new()
		no.mesh = _malhas[tipo]
		no.visibility_range_end = VER_PEQUENO
		corpo.add_child(no)
	return corpo


func _colidir(caixas: Array, t: Transform3D) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.collision_layer = Terreno.CAMADA_OBSTACULO
	corpo.collision_mask = 0
	corpo.transform = t
	for c: Array in caixas:
		var forma := BoxShape3D.new()
		forma.size = Vector3(c[1][0], c[1][1], c[1][2])
		var dono := corpo.create_shape_owner(corpo)
		corpo.shape_owner_add_shape(dono, forma)
		corpo.shape_owner_set_transform(dono, Transform3D(Basis(Vector3.UP, deg_to_rad(c[2])), Vector3(c[0][0], c[0][1], c[0][2])))
	add_child(corpo)
	return corpo


func _desenhar(malha: Mesh, tipo: String, t: Transform3D, i: int, lampadas: Array, c: Dictionary) -> void:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.transform = t
	no.set_instance_shader_parameter("parede", PAREDES[0] if CAIADAS.has(tipo) else PAREDES[(i * 5 + 3) % PAREDES.size()])
	var porte := malha.get_aabb().size.length()
	if porte < 34.0:
		no.visibility_range_end = VER_PEQUENO if porte < 6.0 else VER_MEDIO
	add_child(no)
	var acende := true
	if tipo == "poste":
		# Poste de estrada não tem lâmpada: só os que ficam perto de casa.
		acende = _perto_de_casa(t.origin)
		no.set_instance_shader_parameter("acesa", 1.0 if acende else 0.0)
	if acende:
		for l: Array in lampadas:
			_acender(t * Vector3(l[0], l[1], l[2]), l[3], tipo == "poste")
	var troca: Dictionary = LETREIRO_DO_LUGAR.get(_lugar_perto(t.origin), {})
	var primeiro := true
	for d: Array in LETREIROS.get(tipo, []):
		var frase: String = troca.get(tipo, d[0]) if primeiro else d[0]
		primeiro = false
		if frase.contains("%s"):
			frase = frase % ("R$ %.2f" % Carreira.preco_litro(_lugar_perto(t.origin, "bomba"))).replace(".", ",")
		_escrever(t, frase, d[1], d[2], FONTE, d[3])
	if c.has("texto"):
		var linhas := (c["texto"] as String).split("|")
		var duas := linhas.size() > 1 and linhas[1] != ""
		var grande := minf(0.0034, 1.72 / (linhas[0].length() * 38.0))
		_escrever(t, linhas[0], Vector3(0, 1.56 if duas else 1.49, -0.095), grande, FONTE, TINTA_ESCURA)
		if duas:
			_escrever(t, linhas[1], Vector3(0, 1.24, -0.095), 0.0030, FONTE_FINA, TINTA_ESCURA)


func _lugar_perto(p: Vector3, tipo := "") -> String:
	var melhor := ""
	var menor := 60.0
	for id: String in _lugares:
		var l: Dictionary = _lugares[id]
		if l["tipo"] == tipo or (tipo == "" and ["base", "oficina", "bomba", "ponto"].has(l["tipo"])):
			var d := Vector2(p.x - l["x"], p.z - l["z"]).length()
			if d < menor:
				menor = d
				melhor = id
	return melhor


func _perto_de_casa(p: Vector3) -> bool:
	for no in get_children():
		if no is MeshInstance3D and p.distance_to((no as MeshInstance3D).position) < 26.0 and (no as MeshInstance3D).mesh.get_aabb().size.x > 5.0:
			return true
	return false


func _escrever(t: Transform3D, texto: String, onde: Vector3, pixel: float, fonte: Font, cor: Color) -> void:
	var r := Label3D.new()
	r.text = texto
	r.font = fonte
	r.font_size = 64
	r.outline_size = 0
	r.pixel_size = pixel
	r.modulate = cor
	r.shaded = true
	r.double_sided = false
	r.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	r.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	r.visibility_range_end = 90.0
	r.transform = t * Transform3D(Basis(Vector3.UP, PI), onde)
	add_child(r)


func _acender(p: Vector3, alcance: float, de_rua: bool) -> void:
	var luz: Light3D
	if de_rua:
		var s := SpotLight3D.new()
		s.spot_range = alcance
		s.spot_angle = 68.0
		s.spot_attenuation = 1.2
		s.rotation_degrees.x = -90.0
		luz = s
	else:
		var o := OmniLight3D.new()
		o.omni_range = alcance
		o.omni_attenuation = 1.4
		luz = o
	luz.position = p
	luz.light_color = Color(1.0, 0.72, 0.42)
	luz.light_specular = 0.4
	luz.set_meta("forca", 5.0 if de_rua else 1.7)
	luz.distance_fade_enabled = true
	luz.distance_fade_begin = 90.0
	luz.distance_fade_length = 30.0
	luz.hide()
	add_child(luz)
	luzes.append(luz)


## Mourões a cada 2,6 m e três fios de arame.
func _cercar(cercas: Array, malha: Mesh) -> void:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 8
	var pedacos := {}
	var fita := Fita.new()
	for cerca: Array in cercas:
		var antes := Vector3.ZERO
		for k in cerca.size():
			var p := Vector3(cerca[k][0], cerca[k][1], cerca[k][2])
			var torto := Basis.from_euler(Vector3(sorte.randf_range(-0.06, 0.06), sorte.randf() * TAU, sorte.randf_range(-0.06, 0.06)))
			var qual := Vector2i(floori(p.x / 128.0), floori(p.z / 128.0))
			if not pedacos.has(qual):
				pedacos[qual] = [] as Array[Transform3D]
			(pedacos[qual] as Array[Transform3D]).append(Transform3D(torto.scaled(Vector3.ONE * sorte.randf_range(0.9, 1.1)), p))
			if k > 0:
				for alt: float in [0.45, 0.85, 1.22]:
					fita.fio(antes + Vector3.UP * alt, p + Vector3.UP * alt, 0.03, 0.0022, 3)
			antes = p
	for lugares: Array[Transform3D] in pedacos.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malha
		mm.instance_count = lugares.size()
		for k in lugares.size():
			mm.set_instance_transform(k, lugares[k])
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		no.visibility_range_end = 340.0
		add_child(no)
	add_child(fita.no())


func _fiar(postes: Array) -> void:
	var fita := Fita.new()
	for linha: Array in postes:
		for k in range(1, linha.size()):
			var a: Array = linha[k - 1]
			var b: Array = linha[k]
			var ta := Transform3D(Basis(Vector3.UP, deg_to_rad(a[3])), Vector3(a[0], a[1], a[2]))
			var tb := Transform3D(Basis(Vector3.UP, deg_to_rad(b[3])), Vector3(b[0], b[1], b[2]))
			for z: float in [-0.82, -0.3, 0.3, 0.82]:
				var iso := Vector3(-0.13, 7.52, z)
				fita.fio(ta * iso, tb * iso, 0.75, 0.007, 10)
	add_child(fita.no())


func _carregar() -> Dictionary:
	var materiais := {}
	for nome: String in MATERIAIS:
		var d: Array = MATERIAIS[nome]
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("mapa_cor", load("%s%s_cor.png" % [PISOS, d[0]]))
		m.set_shader_parameter("mapa_det", load("%s%s_det.png" % [PISOS, d[0]]))
		var campos := ["escala", "tinta", "pintado", "gasto", "forca_normal", "barro", "limo", "metal", "telhas"]
		for k in campos.size():
			m.set_shader_parameter(campos[k], d[k + 1])
		materiais[nome] = m
	for nome: String in ["Janela", "Lampada"]:
		var m := ShaderMaterial.new()
		m.shader = SHADER_LUZ
		m.set_shader_parameter("lampada", nome == "Lampada")
		materiais[nome] = m
	var malhas := {}
	var cena := (load(MODELOS) as PackedScene).instantiate()
	for no in cena.get_children():
		var malha := (no as MeshInstance3D).mesh.duplicate() as Mesh
		for s in malha.get_surface_count():
			malha.surface_set_material(s, materiais[malha.surface_get_material(s).resource_name])
		malhas[String(no.name)] = malha
	cena.free()
	return malhas


## Junta muitos fios numa malha só, no formato que shaders/fio.gdshader espera.
class Fita:
	var _v := PackedVector3Array()
	var _n := PackedVector3Array()
	var _uv := PackedVector2Array()
	var _i := PackedInt32Array()

	func fio(a: Vector3, b: Vector3, barriga: float, raio: float, partes: int) -> void:
		var base := _v.size()
		for k in partes + 1:
			var t := float(k) / partes
			var p := a.lerp(b, t) - Vector3.UP * barriga * 4.0 * t * (1.0 - t)
			var d := (b - a) - Vector3.UP * barriga * 4.0 * (1.0 - 2.0 * t)
			for lado: float in [-1.0, 1.0]:
				_v.append(p)
				_n.append(d.normalized())
				_uv.append(Vector2(lado, raio))
			if k > 0:
				var q := base + k * 2
				_i.append_array([q - 2, q - 1, q, q, q - 1, q + 1])

	func no() -> MeshInstance3D:
		var dados := []
		dados.resize(Mesh.ARRAY_MAX)
		dados[Mesh.ARRAY_VERTEX] = _v
		dados[Mesh.ARRAY_NORMAL] = _n
		dados[Mesh.ARRAY_TEX_UV] = _uv
		dados[Mesh.ARRAY_INDEX] = _i
		var malha := ArrayMesh.new()
		if not _v.is_empty():
			malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
		var saida := MeshInstance3D.new()
		saida.mesh = malha
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/fio.gdshader")
		saida.material_override = m
		saida.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return saida
