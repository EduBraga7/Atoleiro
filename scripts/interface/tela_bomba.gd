class_name TelaBomba
extends TelaBalcao
## Bomba de diesel: encher o tanque e os galões de socorro.

var _bomba := ""


func _init(da_jornada: Jornada, bomba: String) -> void:
	super(da_jornada)
	_bomba = bomba


func montar() -> void:
	titulo = (Carreira.valor("bomba_" + _bomba, "nome") as String).to_upper()
	paginas = [_pagina]
	super()
	var mapa := MapaPapel.new(jornada)
	por(mapa, 950, 80, 910, 910)
	if Carreira.atual != "":
		mapa.rota = jornada.rota_atual()
		mapa.destino = jornada.alvo()
		mapa.enquadrar(mapa.rota)
	ir_para(0)


func _pagina() -> Button:
	var tr := jornada.caminhao().transmissao
	var cabe := tr.tanque() - tr.combustivel
	_conteudo.add_child(Papel.texto(Carreira.valor("bomba_" + _bomba, "frase"), 26, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	_conteudo.add_child(Papel.risco())
	_conteudo.add_child(Papel.linha("Diesel, o litro", ("R$ %.2f" % Carreira.preco_litro(_bomba)).replace(".", ","), 34, Papel.TINTA, Papel.F_FORTE))
	_conteudo.add_child(Papel.linha("No tanque do %s" % Config.ficha("nome"), "%d de %d L" % [roundi(tr.combustivel), roundi(tr.tanque())], 30))
	_conteudo.add_child(_medidor(tr.fracao_combustivel()))
	var foco: Button = null
	for litros: float in [cabe, 50.0, 20.0]:
		if litros > cabe or cabe < 1.0:
			continue
		var preco := Carreira.preco_diesel(litros, _bomba)
		var b := Papel.botao("%s  +%d L por %s" % ["Encher o tanque:" if litros == cabe else "Só um pouco:", roundi(litros), Carreira.reais(preco)],
			_abastecer.bind(litros))
		b.disabled = not Carreira.pode_fiado(preco)
		_conteudo.add_child(b)
		if foco == null and not b.disabled:
			foco = b
	if cabe < 1.0:
		_conteudo.add_child(Papel.texto("Tanque cheio. Boa viagem!", 30, Papel.VERDE, Papel.F_FORTE))
	elif foco == null:
		_conteudo.add_child(Papel.texto("O caderno encheu: entregue alguma coisa primeiro.", 26, Papel.TERRA, Papel.F_FORTE, true))
	_conteudo.add_child(Papel.risco())
	var leva := Carreira.cabe_galao()
	var falta := leva - Carreira.galao()
	_conteudo.add_child(Papel.linha("Galões de socorro", "%d de %d L" % [roundi(Carreira.galao()), roundi(leva)], 30, Papel.TINTA, Papel.F_FORTE))
	_conteudo.add_child(Papel.texto("Diesel para pôr no tanque de outro veículo, onde ele estiver.", 25, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	if falta >= 1.0:
		var preco := Carreira.preco_diesel(falta, _bomba)
		var b := Papel.botao("Encher os galões: +%d L por %s" % [roundi(falta), Carreira.reais(preco)], _abastecer.bind(falta, true))
		b.disabled = not Carreira.pode_fiado(preco)
		_conteudo.add_child(b)
		if foco == null and not b.disabled:
			foco = b
	_conteudo.add_child(Papel.risco())
	if Carreira.atual != "":
		var pontos := jornada.rota_atual()
		_conteudo.add_child(Papel.linha("Daqui até %s" % jornada.nome_alvo(), "%s  ·  ~%d L" % [TelaMapa.distancia(Estradas.comprimento(pontos)),
			roundi(jornada.estradas.litros(pontos) * float(Config.ficha("consumo")))], 27, Papel.TINTA, Papel.F_FORTE))
	return foco


func _medidor(fracao: float) -> Control:
	var barra := Control.new()
	barra.custom_minimum_size.y = 34
	barra.draw.connect(func() -> void:
		barra.draw_rect(Rect2(0, 0, barra.size.x, 26), Color(Papel.TINTA, 0.12))
		barra.draw_rect(Rect2(0, 0, barra.size.x * fracao, 26), Papel.TERRA if fracao < 0.2 else Papel.TINTA)
		for i in range(1, 4):
			barra.draw_line(Vector2(barra.size.x * i / 4.0, 0), Vector2(barra.size.x * i / 4.0, 26), Color("ece0c2"), 2.0))
	return barra


func _abastecer(litros: float, no_galao := false) -> void:
	jornada.abastecer(litros, _bomba, no_galao)
	tocar("caixa", -8.0)
	_refazer()
