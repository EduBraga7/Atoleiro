class_name Hud
extends CanvasLayer
## HUD de direção: rotação, velocidade, marcha, tração, combustível e avisos.

const CREME := Color("eadfc2")
const APAGADO := Color(0.92, 0.87, 0.76, 0.42)
const TERRA := Color("d9793f")
const VERDE := Color("9cc46a")
const AMBAR := Color("f0b13c")
const VERMELHO := Color("e2503a")
const F_FORTE := preload("res://assets/fontes/barlow_condensed_700.woff2")
const F_MEDIA := preload("res://assets/fontes/barlow_condensed_500.woff2")

const AJUDA := [
	["W / S", "Acelerar / frear e ré", "RT / LT"], ["A / D", "Virar", "Analógico esq."],
	["Espaço", "Freio de mão", "A"], ["Q", "4x4", "X"], ["E", "Bloqueio de diferencial", "B"],
	["R", "Reduzida (quase parado)", "D-pad cima"], ["Shift / Ctrl", "Marcha + / −", "RB / LB"],
	["G", "Câmbio automático / manual", "D-pad esq."], ["C", "Câmera externa / cabine", "Y"],
	["Mouse", "Olhar e zoom", "Analógico dir."], ["F / H", "Farol / buzina", "D-pad baixo / dir."],
	["N", "Mudar a hora do dia", "—"], ["Backspace", "Desvirar o caminhão", "Back"],
	["1 a 9", "Ir para um obstáculo", "—"], ["F3 / F5", "Painel de física / recarregar", "—"],
	["Esc", "Pausa", "Start"]]

var caminhao: Caminhao

var _painel: Control
var _avisos: Array[Dictionary] = []
var _titulo := ""
var _dica := ""
var _tempo_titulo := 0.0
var _mostra_ajuda := false
var _lembrete := 9.0
var _fundo := StyleBoxFlat.new()


func _ready() -> void:
	_fundo.bg_color = Color(0.05, 0.035, 0.03, 0.42)
	_fundo.set_corner_radius_all(14)
	_painel = Control.new()
	_painel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.draw.connect(_desenhar)
	add_child(_painel)


func ligar(alvo: Caminhao) -> void:
	caminhao = alvo
	alvo.avisou.connect(avisar)


func avisar(texto: String) -> void:
	_avisos = _avisos.filter(func(a: Dictionary) -> bool: return a["texto"] != texto)
	_avisos.append({"texto": texto, "tempo": 2.6})
	if _avisos.size() > 3:
		_avisos.pop_front()


func anunciar(titulo: String, dica: String) -> void:
	_titulo = titulo
	_dica = dica
	_tempo_titulo = 6.0


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ajuda"):
		_mostra_ajuda = not _mostra_ajuda
		_lembrete = 0.0


func _process(dt: float) -> void:
	_tempo_titulo = maxf(0.0, _tempo_titulo - dt)
	_lembrete = maxf(0.0, _lembrete - dt)
	for a in _avisos:
		a["tempo"] -= dt
	_avisos = _avisos.filter(func(a: Dictionary) -> bool: return a["tempo"] > 0.0)
	_painel.queue_redraw()


func _escrever(texto: String, pos: Vector2, tam: int, cor: Color, fonte: Font = F_MEDIA,
		alinha := HORIZONTAL_ALIGNMENT_LEFT, largura := -1.0) -> void:
	var x := pos.x
	if alinha == HORIZONTAL_ALIGNMENT_CENTER:
		x -= largura * 0.5
	elif alinha == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= largura
	# Contorno difuso + sombra curta: legível sobre céu claro sem precisar de caixa.
	_painel.draw_string_outline(fonte, Vector2(x, pos.y), texto, alinha, largura, tam, 8, Color(0.05, 0.03, 0.02, cor.a * 0.35))
	_painel.draw_string(fonte, Vector2(x + 1.5, pos.y + 2), texto, alinha, largura, tam, Color(0, 0, 0, cor.a * 0.55))
	_painel.draw_string(fonte, Vector2(x, pos.y), texto, alinha, largura, tam, cor)


func _desenhar() -> void:
	if caminhao == null:
		return
	var tela := _painel.size
	_desenhar_mostrador(tela - Vector2(190, 178))
	_desenhar_avisos(tela)
	if _mostra_ajuda:
		_desenhar_ajuda(tela)
	elif _lembrete > 0.0:
		_escrever("F1  controles", Vector2(48, tela.y - 48), 24, Color(CREME, minf(1.0, _lembrete)))


func _desenhar_mostrador(c: Vector2) -> void:
	var tr := caminhao.transmissao
	var raio := 118.0
	var a0 := deg_to_rad(140.0)
	var a1 := deg_to_rad(400.0)
	_painel.draw_circle(c, raio + 26.0, Color(0.05, 0.035, 0.03, 0.42))
	_painel.draw_arc(c, raio, a0, a1, 72, APAGADO, 5.0, true)
	var teto := 3000.0
	var frac := clampf(tr.rpm / teto, 0.0, 1.0)
	_painel.draw_arc(c, raio, lerpf(a0, a1, 2500.0 / teto), a1, 24, Color(VERMELHO, 0.75), 5.0, true)
	var cor := CREME if tr.rpm < 2450.0 else VERMELHO
	if tr.rpm > 1100.0 and tr.rpm < 2000.0:
		cor = VERDE
	_painel.draw_arc(c, raio, a0, lerpf(a0, a1, maxf(frac, 0.004)), 64, cor, 9.0, true)
	for i in 7:
		var a := lerpf(a0, a1, i / 6.0)
		var d := Vector2(cos(a), sin(a))
		_painel.draw_line(c + d * (raio - 14.0), c + d * (raio - 6.0), Color(CREME, 0.6), 2.0, true)
	_escrever(str(roundi(absf(caminhao.velocidade_kmh()))), c + Vector2(0, 14), 78, CREME, F_FORTE,
		HORIZONTAL_ALIGNMENT_CENTER, 200)
	_escrever("km/h", c + Vector2(0, 40), 21, Color(CREME, 0.7), F_MEDIA, HORIZONTAL_ALIGNMENT_CENTER, 200)
	var marcha := tr.texto_marcha()
	var cor_m := AMBAR if tr.trocando > 0.0 else TERRA
	_escrever(marcha, c + Vector2(0, 98), 52, cor_m, F_FORTE, HORIZONTAL_ALIGNMENT_CENTER, 200)
	_escrever("AUTO" if tr.automatico else "MANUAL", c + Vector2(0, 122), 17, Color(CREME, 0.6), F_FORTE,
		HORIZONTAL_ALIGNMENT_CENTER, 200)

	var itens := [["4x4", tr.quatro_por_quatro, VERDE], ["BLOQUEIO", tr.bloqueio, AMBAR],
		["REDUZIDA", tr.reduzida, AMBAR], ["FREIO", caminhao.cmd_freio_mao, VERMELHO]]
	var y := c.y - 62.0
	_painel.draw_style_box(_fundo, Rect2(c.x - raio - 268.0, y - 38.0, 250.0, 190.0))
	for item: Array in itens:
		var ligado: bool = item[1]
		_escrever(item[0], Vector2(c.x - raio - 48.0, y), 25, item[2] if ligado else APAGADO, F_FORTE,
			HORIZONTAL_ALIGNMENT_RIGHT, 200)
		if ligado:
			_painel.draw_circle(Vector2(c.x - raio - 36.0, y - 8.0), 4.5, item[2])
		y += 34.0
	# Combustível
	var f := tr.fracao_combustivel()
	var barra := Rect2(c.x - raio - 248.0, y - 6.0, 200.0, 8.0)
	_painel.draw_rect(barra, APAGADO)
	_painel.draw_rect(Rect2(barra.position, Vector2(barra.size.x * f, barra.size.y)), CREME if f > 0.2 else VERMELHO)
	_escrever("DIESEL  %d L" % roundi(tr.combustivel), Vector2(c.x - raio - 48.0, y + 25.0), 19, Color(CREME, 0.75),
		F_MEDIA, HORIZONTAL_ALIGNMENT_RIGHT, 200)


func _desenhar_avisos(tela: Vector2) -> void:
	if _tempo_titulo > 0.0:
		var a := minf(1.0, _tempo_titulo)
		_escrever(_titulo.to_upper(), Vector2(tela.x * 0.5, 96), 54, Color(CREME, a), F_FORTE,
			HORIZONTAL_ALIGNMENT_CENTER, 1200)
		_escrever(_dica, Vector2(tela.x * 0.5, 134), 27, Color(CREME, a * 0.85), F_MEDIA,
			HORIZONTAL_ALIGNMENT_CENTER, 1200)
	var y := tela.y - 210.0
	for i in range(_avisos.size() - 1, -1, -1):
		var aviso := _avisos[i]
		_escrever(aviso["texto"], Vector2(tela.x * 0.5, y), 30, Color(CREME, minf(1.0, aviso["tempo"] * 2.0)), F_FORTE,
			HORIZONTAL_ALIGNMENT_CENTER, 900)
		y -= 40.0
	var fixo := ""
	if caminhao.transmissao.afogado:
		fixo = "Motor afogado: água acima da admissão"
	elif caminhao.transmissao.combustivel <= 0.0:
		fixo = "Sem combustível"
	elif caminhao.global_basis.y.y < 0.35:
		fixo = "Tombou! Backspace desvira"
	if fixo != "":
		_escrever(fixo, Vector2(tela.x * 0.5, tela.y - 150), 34, VERMELHO, F_FORTE, HORIZONTAL_ALIGNMENT_CENTER, 900)


func _desenhar_ajuda(tela: Vector2) -> void:
	var alt := AJUDA.size() * 34.0 + 96.0
	var r := Rect2(44, (tela.y - alt) * 0.5, 640, alt)
	_painel.draw_rect(r, Color(0.05, 0.035, 0.03, 0.78))
	_escrever("CONTROLES", r.position + Vector2(28, 50), 34, TERRA, F_FORTE)
	var y := r.position.y + 90.0
	for linha: Array in AJUDA:
		_escrever(linha[0], Vector2(r.position.x + 28, y), 24, CREME, F_FORTE)
		_escrever(linha[1], Vector2(r.position.x + 170, y), 24, Color(CREME, 0.85))
		_escrever(linha[2], Vector2(r.end.x - 28, y), 22, Color(CREME, 0.55), F_MEDIA, HORIZONTAL_ALIGNMENT_RIGHT, 220)
		y += 34.0
