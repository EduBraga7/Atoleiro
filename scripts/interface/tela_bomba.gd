class_name TelaBomba
extends TelaBalcao
## Bomba de diesel: encher o tanque e conferir quanto cada estrada gasta.

var _bomba := ""


func _init(da_jornada: Jornada, bomba: String) -> void:
	super(da_jornada)
	_bomba = bomba


func montar() -> void:
	titulo = (Carreira.valor("bomba_" + _bomba, "nome") as String).to_upper()
	paginas = [_pagina]
	super()
	var mapa := MapaVale.new()
	por(mapa, 950, 80, 910, 910)
	var c := jornada.caminhao()
	mapa.caminhao = Vector2(c.global_position.x, c.global_position.z)
	mapa.frente = Vector2(-c.global_basis.z.x, -c.global_basis.z.z).normalized()
	if Carreira.atual != "":
		mapa.rota = jornada.rota_atual()
		mapa.destino = jornada.destino()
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
	_conteudo.add_child(Papel.texto("QUANTO GASTA A IDA, SAINDO DA COOPERATIVA", 24, Papel.TINTA_FRACA, Papel.F_FORTE))
	for id in Carreira.lista("entrega"):
		if Carreira.liberada(id) and Carreira.cabe(id) and (Carreira.atual == "" or Carreira.atual == id):
			for r: Array in Carreira.entrega(id, "rotas"):
				_conteudo.add_child(Papel.linha("%s: %s" % [Carreira.entrega(id, "destino"), (r[0] as String).to_lower()],
					"~%d L" % roundi(float(r[2]) * float(Config.ficha("consumo"))), 25))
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


func _abastecer(litros: float) -> void:
	jornada.abastecer(litros, _bomba)
	tocar("caixa", -8.0)
	_refazer()
