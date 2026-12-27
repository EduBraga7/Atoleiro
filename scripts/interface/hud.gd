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
	["V", "Guincho: mirar, prender, soltar", "Apertar R"], ["X / Z", "Recolher / soltar cabo", "Apertar L / D-pad baixo"],
	["K", "Trocar ou recolher a carga", "—"], ["L", "Apertar as cintas", "—"],
	["N", "Mudar a hora do dia", "—"], ["M", "Mudar o tempo: seco, garoa, temporal", "—"], ["Backspace", "Desvirar o caminhão", "Back"],
	["1 a 9", "Ir para um obstáculo", "—"], ["F3 / F5", "Painel de física / recarregar", "—"],
	["F6", "Alisar o chão (apaga os sulcos)", "—"],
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
	_desenhar_carga(tela)
	_desenhar_guincho(tela)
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


## Carga: quantos volumes a bordo e o aperto das cintas.
func _desenhar_carga(tela: Vector2) -> void:
	var b := caminhao.carroceria
	if b.tipo == "":
		return
	var caixa := Rect2(tela.x - 576.0, tela.y - 348.0, 250.0, 88.0)
	_painel.draw_style_box(_fundo, caixa)
	var direita := caixa.end.x - 18.0
	var falta := b.total() - b.a_bordo()
	_escrever(b.nome.to_upper(), Vector2(direita, caixa.position.y + 29.0), 21, CREME if falta == 0 else AMBAR, F_FORTE,
		HORIZONTAL_ALIGNMENT_RIGHT, 220)
	_escrever("%d/%d   %s t" % [b.a_bordo(), b.total(), ("%.1f" % (b.massa_a_bordo() / 1000.0)).replace(".", ",")],
		Vector2(direita, caixa.position.y + 53.0), 20, Color(CREME, 0.8), F_MEDIA, HORIZONTAL_ALIGNMENT_RIGHT, 220)
	var barra := Rect2(caixa.position.x + 18.0, caixa.end.y - 20.0, 214.0, 6.0)
	_painel.draw_rect(barra, APAGADO)
	var solta := b.presos() < b.total()
	if solta:
		if falta < b.total() and fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.6:
			_painel.draw_rect(barra, VERMELHO)
		return
	var cor := VERDE if b.aperto > 0.6 else (AMBAR if b.aperto > 0.3 else VERMELHO)
	if b.exigencia > 0.75:
		cor = VERMELHO
	_painel.draw_rect(Rect2(barra.position, Vector2(barra.size.x * b.aperto, barra.size.y)), cor)


func _desenhar_guincho(tela: Vector2) -> void:
	var g := caminhao.guincho
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if g.mirando:
		var texto := "Olhe para uma árvore ou ancoragem"
		if g.alvo >= 0:
			var onde := g.posicao_alvo()
			if not camera.is_position_behind(onde):
				# O HUD desenha em coordenadas da tela virtual; a câmera responde em pixels dela também.
				var p := camera.unproject_position(onde)
				var cor := VERDE if g.alvo_livre else VERMELHO
				_painel.draw_arc(p, 26.0, 0.0, TAU, 40, Color(0.05, 0.03, 0.02, 0.5), 7.0, true)
				_painel.draw_arc(p, 26.0, 0.0, TAU, 40, cor, 3.5, true)
				_painel.draw_circle(p, 4.0, cor)
				_escrever("%d m" % roundi(onde.distance_to(caminhao.global_position)), p + Vector2(0, -38), 25, cor, F_FORTE,
					HORIZONTAL_ALIGNMENT_CENTER, 200)
			texto = "V  prender na %s" % ("árvore" if g.alvo_e_arvore() else "ancoragem") if g.alvo_livre \
				else "Obstáculo no caminho do cabo"
			if Controles.usando_controle:
				texto = texto.replace("V  ", "Analógico direito  ")
		_escrever(texto, Vector2(tela.x * 0.5, tela.y - 96.0), 28, CREME, F_FORTE, HORIZONTAL_ALIGNMENT_CENTER, 900)
		_escrever("Cancelar: %s" % ("analógico esquerdo" if Controles.usando_controle else "X"),
			Vector2(tela.x * 0.5, tela.y - 62.0), 21, Color(CREME, 0.7), F_MEDIA, HORIZONTAL_ALIGNMENT_CENTER, 900)
		return
	if not g.preso:
		return
	var c := Vector2(tela.x * 0.5, tela.y - 74.0)
	_painel.draw_style_box(_fundo, Rect2(c.x - 230.0, c.y - 40.0, 460.0, 92.0))
	var uso := clampf(g.tensao / g.forca_max(), 0.0, 1.3)
	var cor_uso := VERDE if uso < 0.6 else (AMBAR if uso < 0.95 else VERMELHO)
	_escrever("GUINCHO", Vector2(c.x - 208.0, c.y - 10.0), 23, TERRA, F_FORTE)
	_escrever("%s m" % ("%.1f" % g.distancia).replace(".", ","), Vector2(c.x, c.y - 10.0), 23, CREME, F_FORTE,
		HORIZONTAL_ALIGNMENT_CENTER, 160)
	_escrever("%s t" % ("%.1f" % (g.tensao / 9810.0)).replace(".", ","), Vector2(c.x + 208.0, c.y - 10.0), 23, cor_uso, F_FORTE,
		HORIZONTAL_ALIGNMENT_RIGHT, 160)
	_painel.draw_rect(Rect2(c.x - 208.0, c.y + 2.0, 416.0, 8.0), APAGADO)
	_painel.draw_rect(Rect2(c.x - 208.0, c.y + 2.0, 416.0 * minf(uso, 1.0), 8.0), cor_uso)
	var dica := "Aperte L: recolher    D-pad baixo: soltar cabo    Aperte R: desprender" if Controles.usando_controle \
		else "X  recolher     Z  soltar cabo     V  desprender"
	_escrever(dica, Vector2(c.x, c.y + 38.0), 20, Color(CREME, 0.8), F_MEDIA, HORIZONTAL_ALIGNMENT_CENTER, 450)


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
		_escrever(fixo, Vector2(tela.x * 0.5, tela.y - 160), 34, VERMELHO, F_FORTE, HORIZONTAL_ALIGNMENT_CENTER, 900)


func _desenhar_ajuda(tela: Vector2) -> void:
	var alt := AJUDA.size() * 32.0 + 96.0
	var r := Rect2(44, (tela.y - alt) * 0.5, 720, alt)
	_painel.draw_rect(r, Color(0.05, 0.035, 0.03, 0.78))
	_escrever("CONTROLES", r.position + Vector2(28, 50), 34, TERRA, F_FORTE)
	var y := r.position.y + 90.0
	for linha: Array in AJUDA:
		_escrever(linha[0], Vector2(r.position.x + 28, y), 24, CREME, F_FORTE)
		_escrever(linha[1], Vector2(r.position.x + 170, y), 24, Color(CREME, 0.85))
		_escrever(linha[2], Vector2(r.end.x - 28, y), 22, Color(CREME, 0.55), F_MEDIA, HORIZONTAL_ALIGNMENT_RIGHT, 240)
		y += 32.0
