class_name TelaCooperativa
extends TelaPapel
## Balcão da cooperativa: quadro de fretes com escolha de rota no mapa, oficina e bomba de diesel.

const ABAS := ["Fretes", "Oficina", "Bomba"]
const NOMES_TEMPO := ["tempo firme", "garoa", "temporal"]
const NOMES_HORA := ["De manhã", "Ao meio-dia", "Fim de tarde", "De noite"]

var _aba := 0
var _escolhida := ""
var _conteudo: VBoxContainer
var _dinheiro: Label
var _abas: Array[Button] = []
var _mapa: MapaVale


func montar() -> void:
	var folha := Papel.folha(40)
	por(folha, 60, 50, 850, 980)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	folha.add_child(v)
	var topo := HBoxContainer.new()
	v.add_child(topo)
	var titulo := Papel.texto("COOPERATIVA DO VALE", 42, Papel.TINTA, Papel.F_TITULO)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(titulo)
	_dinheiro = Papel.texto("", 38, Papel.TINTA, Papel.F_FORTE)
	topo.add_child(_dinheiro)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	v.add_child(fila)
	for i in ABAS.size():
		var b := Papel.botao(ABAS[i], _ir_para.bind(i), 27, 50)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(b)
		_abas.append(b)
	_conteudo = VBoxContainer.new()
	_conteudo.add_theme_constant_override("separation", 9)
	v.add_child(_conteudo)
	_mapa = MapaVale.new()
	por(_mapa, 950, 80, 910, 910)
	por(Papel.texto(dica_fechar() + "     " + ("LB / RB  trocar de aba" if Controles.usando_controle else "Q / E  trocar de aba"), 24,
		Color(0.92, 0.87, 0.76, 0.75)), 950, 1005, 910, 40)
	_escolhida = Carreira.atual
	if _escolhida == "":
		# A mais nova ainda não feita; com tudo feito, a primeira.
		_escolhida = Carreira.lista("entrega")[0]
		for id in Carreira.lista("entrega"):
			if Carreira.liberada(id) and Carreira.vezes(id) == 0:
				_escolhida = id
	_ir_para(0)


func _unhandled_input(evento: InputEvent) -> void:
	var passo := 0
	if evento is InputEventJoypadButton:
		if evento.is_action_pressed("marcha_mais"):
			passo = 1
		elif evento.is_action_pressed("marcha_menos"):
			passo = -1
	elif evento.is_action_pressed("bloqueio"):
		passo = 1
	elif evento.is_action_pressed("tracao"):
		passo = -1
	if passo != 0:
		get_viewport().set_input_as_handled()
		_ir_para(posmod(_aba + passo, ABAS.size()))
		return
	super(evento)


func _ir_para(aba: int) -> void:
	_aba = aba
	for i in _abas.size():
		Papel.marcar_aba(_abas[i], i == aba)
	_refazer()


func _refazer() -> void:
	limpar(_conteudo)
	_dinheiro.text = Carreira.reais(Carreira.dinheiro)
	_dinheiro.add_theme_color_override("font_color", Papel.TERRA if Carreira.dinheiro < 0 else Papel.TINTA)
	var foco: Button = [_fretes, _oficina, _bomba][_aba].call()
	if foco == null:
		foco = _abas[_aba]
	foco.grab_focus.call_deferred()


# ------------------------------------------------------------------ fretes

func _fretes() -> Button:
	var foco: Button = null
	if Carreira.atual == "":
		for id in Carreira.lista("entrega"):
			var aberta := Carreira.liberada(id)
			var n := Carreira.vezes(id)
			var carga := _carga(id)
			var b := Papel.cartao([
				[Carreira.entrega(id, "nome"), 31, true, false],
				["%s  ·  %s" % [Carreira.entrega(id, "destino"), carga] if aberta else "Abre depois da entrega anterior", 23, false, false],
				[Carreira.reais(Carreira.frete(id)) if aberta else "—", 33, true, true],
				["feita %d×" % n if n > 0 else "", 21, false, true]], _escolher.bind(id), 82)
			b.disabled = not aberta
			if id == _escolhida:
				Papel.marcar_item(b)
			_conteudo.add_child(b)
	else:
		_conteudo.add_child(Papel.texto("EM ANDAMENTO", 24, Papel.TERRA, Papel.F_FORTE))
		_conteudo.add_child(Papel.linha(Carreira.entrega(_escolhida, "nome"), Carreira.reais(Carreira.frete(_escolhida)), 32, Papel.TINTA, Papel.F_FORTE))
	_conteudo.add_child(Papel.risco())
	_conteudo.add_child(Papel.texto("%s: “%s”" % [Carreira.entrega(_escolhida, "quem"), Carreira.entrega(_escolhida, "recado")], 25, Papel.TINTA, Papel.F_MEDIA, true))
	var hora: String = NOMES_HORA[int(Carreira.entrega(_escolhida, "hora"))]
	_conteudo.add_child(Papel.texto("%s, %s." % [hora, NOMES_TEMPO[int(Carreira.entrega(_escolhida, "tempo"))]], 25, Papel.TERRA, Papel.F_FORTE))
	_conteudo.add_child(Papel.texto("ESCOLHA A ROTA E CARREGUE" if Carreira.atual == "" else "ROTA MARCADA NO MAPA", 24, Papel.TINTA_FRACA, Papel.F_FORTE))
	var rotas: Array = Carreira.entrega(_escolhida, "rotas")
	for i in rotas.size():
		var r: Array = rotas[i]
		var pontos := _tracar(i)
		var risco: String = ["risco baixo", "risco médio", "risco alto"][int(r[3]) - 1]
		var marcada := Carreira.atual != "" and Carreira.rota == i
		var b := Papel.cartao([[str(r[0]) + ("   (marcada)" if marcada else ""), 29, true, false], [r[4], 22, false, false],
			["%d m  ·  ~%d L" % [snappedi(roundi(Estradas.comprimento(pontos)), 10), r[2]], 25, true, true], [risco, 22, false, true]],
			_carregar.bind(i), 80)
		b.focus_entered.connect(_mostrar_rota.bind(i))
		_conteudo.add_child(b)
		if foco == null or marcada:
			foco = b
	if Carreira.atual != "":
		_conteudo.add_child(Papel.botao("Devolver a carga  (%s)" % Carreira.reais(-int(Carreira.valor("resgate", "desistir"))),
			func() -> void: fechar_e("Devolvendo a carga", jornada.desistir), 26, 54))
	_mostrar_rota(Carreira.rota if Carreira.atual != "" else 0)
	return foco


func _carga(id: String) -> String:
	var c := jornada.caminhao().carroceria
	return "%s t" % ("%.1f" % (c.peso_de(Carreira.entrega(id, "carga")) / 1000.0)).replace(".", ",")


func _tracar(i: int) -> PackedVector2Array:
	return jornada.estradas.caminho(jornada.cooperativa(), _destino(), jornada.trechos(_escolhida, i))


func _destino() -> Vector2:
	return Vector2(float(Carreira.entrega(_escolhida, "x")), float(Carreira.entrega(_escolhida, "z")))


func _mostrar_rota(i: int) -> void:
	_mapa.destino = _destino()
	_mapa.rota = _tracar(i)


func _escolher(id: String) -> void:
	_escolhida = id
	tocar("papel", -10.0)
	_refazer()


func _carregar(i: int) -> void:
	if Carreira.atual != "":
		jornada.marcar_rota(i)
		tocar("papel", -10.0)
		_refazer()
		return
	fechar_e("Carregando o caminhão", jornada.aceitar.bind(_escolhida, i))


# ------------------------------------------------------------------ oficina

func _oficina() -> Button:
	var foco: Button = null
	_conteudo.add_child(Papel.texto("Serviço à vista: na oficina não tem fiado.", 25, Papel.TINTA_FRACA))
	for id in Carreira.lista("melhoria"):
		_conteudo.add_child(Papel.risco())
		_conteudo.add_child(Papel.texto(Carreira.melhoria(id, "nome"), 36, Papel.TINTA, Papel.F_FORTE))
		_conteudo.add_child(Papel.texto(Carreira.melhoria(id, "texto"), 25, Papel.TINTA, Papel.F_MEDIA, true))
		_conteudo.add_child(Papel.texto(Carreira.melhoria(id, "resumo"), 26, Papel.VERDE, Papel.F_FORTE))
		var preco := int(Carreira.melhoria(id, "preco"))
		var frase := "Instalar por %s" % Carreira.reais(preco)
		if Carreira.tem(id):
			frase = "Instalado"
		elif Carreira.dinheiro < preco:
			frase = "%s  (faltam %s)" % [Carreira.reais(preco), Carreira.reais(preco - Carreira.dinheiro)]
		var b := Papel.botao(frase, _comprar.bind(id), 28, 56)
		b.disabled = Carreira.tem(id) or Carreira.dinheiro < preco
		_conteudo.add_child(b)
		if foco == null and not b.disabled:
			foco = b
	return foco


func _comprar(id: String) -> void:
	if Carreira.comprar(id):
		tocar("catraca")
		jornada.salvar_ja()
		_refazer()


# ------------------------------------------------------------------ bomba

func _bomba() -> Button:
	var tr := jornada.caminhao().transmissao
	var cabe := tr.tanque() - tr.combustivel
	_conteudo.add_child(Papel.texto("Diesel a %s o litro. Aqui a gente anota no caderno se precisar." % ("R$ %.2f" % Carreira.numero("economia", "preco_diesel")).replace(".", ","),
		25, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	_conteudo.add_child(Papel.linha("No tanque", "%d de %d L" % [roundi(tr.combustivel), roundi(tr.tanque())], 34, Papel.TINTA, Papel.F_FORTE))
	var barra := Control.new()
	barra.custom_minimum_size.y = 34
	var fracao := tr.fracao_combustivel()
	barra.draw.connect(func() -> void:
		barra.draw_rect(Rect2(0, 0, barra.size.x, 26), Color(Papel.TINTA, 0.12))
		barra.draw_rect(Rect2(0, 0, barra.size.x * fracao, 26), Papel.TERRA if fracao < 0.2 else Papel.TINTA)
		for i in range(1, 4):
			barra.draw_line(Vector2(barra.size.x * i / 4.0, 0), Vector2(barra.size.x * i / 4.0, 26), Color("ece0c2"), 2.0))
	_conteudo.add_child(barra)
	var foco: Button = null
	for litros: float in [cabe, 20.0]:
		if litros > cabe or cabe < 1.0:
			continue
		var preco := Carreira.preco_diesel(litros)
		var b := Papel.botao("%s  +%d L por %s" % ["Encher:" if litros == cabe else "Só um pouco:", roundi(litros), Carreira.reais(preco)],
			_abastecer.bind(litros))
		b.disabled = not Carreira.pode_fiado(preco)
		_conteudo.add_child(b)
		if foco == null and not b.disabled:
			foco = b
	_conteudo.add_child(Papel.risco())
	_conteudo.add_child(Papel.texto("QUANTO GASTA A IDA", 24, Papel.TINTA_FRACA, Papel.F_FORTE))
	for id in Carreira.lista("entrega"):
		if Carreira.liberada(id) and (Carreira.atual == "" or Carreira.atual == id):
			for r: Array in Carreira.entrega(id, "rotas"):
				_conteudo.add_child(Papel.linha("%s: %s" % [Carreira.entrega(id, "destino"), (r[0] as String).to_lower()], "~%d L" % r[2], 26))
	if cabe < 1.0:
		_conteudo.add_child(Papel.texto("Tanque cheio.", 30, Papel.VERDE, Papel.F_FORTE))
	elif foco == null:
		_conteudo.add_child(Papel.texto("O caderno encheu: entregue alguma coisa primeiro.", 26, Papel.TERRA, Papel.F_FORTE, true))
	return foco


func _abastecer(litros: float) -> void:
	jornada.abastecer(litros)
	tocar("caixa", -8.0)
	_refazer()
