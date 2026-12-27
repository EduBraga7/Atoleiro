class_name TelaCooperativa
extends TelaBalcao
## Balcão da cooperativa: quadro de fretes com escolha de rota no mapa.

const NOMES_TEMPO := ["tempo firme", "garoa", "temporal"]
const NOMES_HORA := ["De manhã", "Ao meio-dia", "Fim de tarde", "De noite"]

var _escolhida := ""
var _mapa: MapaVale


func montar() -> void:
	titulo = "COOPERATIVA DO VALE"
	paginas = [_fretes]
	super()
	_mapa = MapaVale.new()
	por(_mapa, 950, 80, 910, 910)
	_escolhida = Carreira.atual if Carreira.atual != "" else _sugerir()
	ir_para(0)


## A mais nova ainda não feita que cabe no veículo; senão, a primeira que couber.
func _sugerir() -> String:
	var ids := Carreira.lista("entrega")
	var servem := ids.filter(func(id: String) -> bool: return Carreira.liberada(id) and Carreira.cabe(id))
	var novas := servem.filter(func(id: String) -> bool: return Carreira.vezes(id) == 0)
	if not novas.is_empty():
		return novas[0]
	return servem[0] if not servem.is_empty() else ids[0]


func _fretes() -> Button:
	var foco: Button = null
	if Carreira.atual == "":
		for id in Carreira.lista("entrega"):
			var aberta := Carreira.liberada(id)
			var n := Carreira.vezes(id)
			var so := Carreira.exige(id)
			var embaixo := "Abre depois da entrega anterior"
			if so != "" and not aberta:
				embaixo = "Serviço extra: só com o veículo %s" % Config.ficha("nome", so)
			elif aberta:
				embaixo = "%s  ·  %s" % [Carreira.entrega(id, "destino"), _carga(id)]
			var b := Papel.cartao([
				[Carreira.entrega(id, "nome"), 31, true, false],
				[embaixo, 23, false, false],
				[Carreira.reais(Carreira.frete(id)) if aberta else "—", 33, true, true],
				["feita %d×" % n if n > 0 else "", 21, false, true]], _escolher.bind(id), 68)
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
	var cabe := Carreira.cabe(_escolhida)
	if cabe:
		_conteudo.add_child(Papel.texto("ESCOLHA A ROTA E CARREGUE" if Carreira.atual == "" else "ROTA MARCADA NO MAPA", 24, Papel.TINTA_FRACA, Papel.F_FORTE))
	else:
		_conteudo.add_child(Papel.texto("Não dá com o %s. Troque de veículo na oficina, do outro lado do asfalto." % Config.ficha("nome"), 25, Papel.TERRA, Papel.F_FORTE, true))
	var rotas: Array = Carreira.entrega(_escolhida, "rotas")
	for i in rotas.size():
		var r: Array = rotas[i]
		var pontos := _tracar(i)
		var risco: String = ["risco baixo", "risco médio", "risco alto"][int(r[3]) - 1]
		var marcada := Carreira.atual != "" and Carreira.rota == i
		var b := Papel.cartao([[str(r[0]) + ("   (marcada)" if marcada else ""), 29, true, false], [r[4], 22, false, false],
			["%d m  ·  ~%d L" % [snappedi(roundi(Estradas.comprimento(pontos)), 10), roundi(float(r[2]) * float(Config.ficha("consumo")))], 25, true, true], [risco, 22, false, true]],
			_carregar.bind(i), 72)
		b.disabled = not cabe
		b.focus_entered.connect(_mostrar_rota.bind(i))
		_conteudo.add_child(b)
		if cabe and (foco == null or marcada):
			foco = b
	if Carreira.atual != "":
		_conteudo.add_child(Papel.botao("Devolver a carga  (%s)" % Carreira.reais(-int(Carreira.valor("resgate", "desistir"))),
			func() -> void: fechar_e("Devolvendo a carga", jornada.desistir), 26, 54))
	else:
		var tr := jornada.caminhao().transmissao
		_conteudo.add_child(Papel.texto("%s, com %d L no tanque. Diesel é no Posto Vereda, do outro lado do asfalto." % [Config.ficha("nome"), roundi(tr.combustivel)],
			22, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	_mostrar_rota(Carreira.rota if Carreira.atual != "" else 0)
	return foco


func _carga(id: String) -> String:
	var kg := Carroceria.peso_de(Carreira.entrega(id, "carga"))
	return "não cabe" if not Carreira.cabe(id) else "%s t" % ("%.1f" % (kg / 1000.0)).replace(".", ",")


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
