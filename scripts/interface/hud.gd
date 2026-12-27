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

## Marcadas com * só existem na pista de teste e no passeio livre; com +, só na carreira.
const AJUDA := [
	["+H", "Buzinar: serviço, oficina, bomba, apoio, achado", "D-pad dir."], ["+Tab / T", "Mapa e troca de veículo", "Pausa > Mapa"], ["+Backspace", "Pedir resgate", "Back"],
	["W / S", "Acelerar / frear e ré", "RT / LT"], ["A / D", "Virar", "Analógico esq."],
	["Espaço", "Freio de mão", "A"], ["Q", "Tração em todas as rodas", "X"], ["E", "Bloqueio de diferencial", "B"],
	["R", "Reduzida (quase parado)", "D-pad cima"], ["Shift / Ctrl", "Marcha + / −", "RB / LB"],
	["G", "Câmbio automático / manual", "D-pad esq."], ["C", "Câmera externa / cabine", "Y"],
	["Mouse", "Olhar e zoom", "Analógico dir."], ["F / H", "Farol / buzina", "D-pad baixo / dir."],
	["V", "Guincho: mirar, prender, soltar", "Apertar R"], ["X / Z", "Recolher / soltar cabo", "Apertar L / D-pad baixo"],
	["B", "Sapata: ancorar para guinchar", "Pausa > Sapata"], ["*K", "Trocar ou recolher a carga", "—"], ["+K", "Recolher a carga caída", "—"], ["L", "Apertar as cintas", "—"],
	["*N", "Mudar a hora do dia", "—"], ["*M", "Mudar o tempo: seco, garoa, temporal", "—"], ["*Backspace", "Desvirar o caminhão", "Back"],
	["*T", "Trocar de veículo", "Na pausa"], ["*1 a 9", "Ir para um lugar", "—"], ["F3 / F5", "Painel de física / recarregar", "—"],
	["*F6", "Alisar o chão (apaga os sulcos)", "—"],
	["Esc", "Pausa", "Start"]]

var caminhao: Caminhao
## Só na carreira (scripts/mundo/jornada.gd).
var jornada: Jornada

var _painel: Control
var _avisos: Array[Dictionary] = []
var _titulo := ""
var _dica := ""
var _tempo_titulo := 0.0
var _mostra_ajuda := false
var _lembrete := 9.0
var _dinheiro_antes := 0
var _tempo_dinheiro := 0.0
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
	if caminhao != null and is_instance_valid(caminhao) and caminhao.avisou.is_connected(avisar):
		caminhao.avisou.disconnect(avisar)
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
	_tempo_dinheiro = maxf(0.0, _tempo_dinheiro - dt)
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
	_desenhar_avaria(tela)
	_desenhar_guincho(tela)
	_desenhar_avisos(tela)
	if jornada != null:
		_desenhar_jornada(tela)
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
	var maximo := tr.rpm_max()
	var teto := ceilf((maximo + 100.0) / 500.0) * 500.0
	var frac := clampf(tr.rpm / teto, 0.0, 1.0)
	_painel.draw_arc(c, raio, lerpf(a0, a1, maximo * 0.9 / teto), a1, 24, Color(VERMELHO, 0.75), 5.0, true)
	var cor := CREME if tr.rpm < maximo * 0.88 else VERMELHO
	if tr.rpm > maximo * 0.39 and tr.rpm < maximo * 0.72:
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

	var itens := [[tr.texto_tracao(), tr.quatro_por_quatro, VERDE], ["BLOQUEIO", tr.bloqueio, AMBAR],
		["REDUZIDA", tr.reduzida, AMBAR], ["SAPATA" if caminhao.ancorado else "FREIO", caminhao.ancorado or caminhao.cmd_freio_mao, VERMELHO]]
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


## Mecânica avariada: só aparece quando há o que consertar.
func _desenhar_avaria(tela: Vector2) -> void:
	if caminhao.avaria < 0.01:
		return
	var cor := AMBAR if caminhao.avaria < 0.5 else VERMELHO
	_escrever("MECÂNICA  −%d%%" % roundi(caminhao.avaria * 100.0), Vector2(tela.x - 344.0, tela.y - 364.0 if caminhao.carroceria.tipo != "" else tela.y - 262.0), 21, cor, F_FORTE, HORIZONTAL_ALIGNMENT_RIGHT, 250)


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
		if g.tem_alvo():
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
			texto = "V  prender: %s" % g.nome_alvo() if g.alvo_livre \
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
		fixo = "Sem combustível" if jornada == null else "Sem combustível: peça resgate na pausa"
	elif caminhao.global_basis.y.y < 0.35:
		fixo = "Tombou! %s %s" % ["Back" if Controles.usando_controle else "Backspace", "desvira" if jornada == null else "chama o resgate"]
	if fixo != "":
		_escrever(fixo, Vector2(tela.x * 0.5, tela.y - 160), 34, VERMELHO, F_FORTE, HORIZONTAL_ALIGNMENT_CENTER, 900)


## Para onde ir (seta pela rota marcada), o quanto falta, a carga avariada e o convite para buzinar.
func _desenhar_jornada(tela: Vector2) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _mostra_ajuda:
		return
	var levando := Carreira.atual != ""
	var socorrido := jornada.socorrido()
	var c := Vector2(92, 92)
	_painel.draw_circle(c, 40.0, Color(0.05, 0.035, 0.03, 0.42))
	var aqui := Vector2(caminhao.global_position.x, caminhao.global_position.z)
	var rumo := (jornada.proximo - aqui).angle() - Vector2(-camera.global_basis.z.x, -camera.global_basis.z.z).angle() - PI * 0.5
	var f := Vector2.from_angle(rumo)
	var lado := f.orthogonal()
	_painel.draw_colored_polygon(PackedVector2Array([c + f * 27.0, c - f * 17.0 + lado * 17.0, c - f * 8.0, c - f * 17.0 - lado * 17.0]),
		TERRA if levando else CREME)
	_escrever(jornada.nome_alvo(), Vector2(148, 88), 32, CREME, F_FORTE)
	var falta := "%d m" % snappedi(roundi(jornada.falta), 10) if jornada.falta < 1000.0 else ("%.1f km" % (jornada.falta / 1000.0)).replace(".", ",")
	if jornada.falta > 20.0:
		_escrever(falta, Vector2(148, 120), 25, Color(CREME, 0.8))
	if Carreira.dano > 0.02:
		_escrever("avaria %d%%" % roundi(Carreira.dano * 100.0), Vector2(250, 120), 25, AMBAR if Carreira.dano < 0.4 else VERMELHO)
	if socorrido != null:
		var falta_ := jornada.falta_socorro()
		_escrever("Falta: %s" % ", ".join(falta_) if not falta_.is_empty() else "Pronto: solte o cabo e buzine", Vector2(54, 160), 25, AMBAR if not falta_.is_empty() else VERDE, F_FORTE)
	if _dinheiro_antes != Carreira.dinheiro:
		_dinheiro_antes = Carreira.dinheiro
		_tempo_dinheiro = 5.0
	if _tempo_dinheiro > 0.0:
		_escrever(Carreira.reais(Carreira.dinheiro), Vector2(54, 200), 30, Color(CREME if Carreira.dinheiro >= 0 else VERMELHO, minf(1.0, _tempo_dinheiro)), F_FORTE)
	if jornada.zona == Jornada.Zona.APOIO or caminhao.avaria > 0.0:
		_escrever("%d %s   %d L no galão" % [Carreira.pecas(), "peça" if Carreira.pecas() == 1 else "peças", roundi(Carreira.galao())], Vector2(48, tela.y - 84), 24, Color(CREME, 0.85), F_FORTE)
	var convite := jornada.convite()
	if convite != "":
		var p := Vector2(tela.x * 0.5, tela.y - 112.0)
		var largura := F_FORTE.get_string_size(convite, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var tecla := ("D-pad dir." if Controles.usando_controle else "H") if jornada.pode_interagir() and convite.begins_with("Buzine") else ""
		var tl := F_FORTE.get_string_size(tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 24.0 if tecla != "" else 0.0
		_painel.draw_style_box(_fundo, Rect2(p.x - (largura + tl) * 0.5 - 26.0, p.y - 40.0, largura + tl + 52.0 + (12.0 if tecla != "" else 0.0), 62.0))
		var x := p.x - (largura + tl) * 0.5
		if tecla != "":
			_painel.draw_rect(Rect2(x, p.y - 28.0, tl, 38.0), CREME)
			_painel.draw_string(F_FORTE, Vector2(x + 12.0, p.y + 1.0), tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("2b1a12"))
			x += tl + 14.0
		_escrever(convite, Vector2(x, p.y + 2.0), 30, CREME, F_FORTE)


func _desenhar_ajuda(tela: Vector2) -> void:
	var linhas := AJUDA.filter(func(l: Array) -> bool:
		return not (l[0] as String).begins_with("+" if jornada == null else "*"))
	var alt := linhas.size() * 32.0 + 96.0
	var r := Rect2(44, (tela.y - alt) * 0.5, 720, alt)
	_painel.draw_rect(r, Color(0.05, 0.035, 0.03, 0.78))
	_escrever("CONTROLES", r.position + Vector2(28, 50), 34, TERRA, F_FORTE)
	var y := r.position.y + 90.0
	for linha: Array in linhas:
		_escrever((linha[0] as String).trim_prefix("+").trim_prefix("*"), Vector2(r.position.x + 28, y), 24, CREME, F_FORTE)
		_escrever(linha[1], Vector2(r.position.x + 170, y), 24, Color(CREME, 0.85))
		_escrever(linha[2], Vector2(r.end.x - 28, y), 22, Color(CREME, 0.55), F_MEDIA, HORIZONTAL_ALIGNMENT_RIGHT, 240)
		y += 32.0
