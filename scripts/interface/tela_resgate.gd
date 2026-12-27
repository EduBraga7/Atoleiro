class_name TelaResgate
extends TelaPapel
## Chamar o Tião do reboque: desvirar, rebocar, diesel ou devolver a carga. Paga-se até fiado.


func montar() -> void:
	var folha := Papel.folha()
	por(folha, 560, 90, 800, 860)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	folha.add_child(v)
	v.add_child(Papel.texto("TIÃO REBOQUES", 52, Papel.TINTA, Papel.F_TITULO))
	v.add_child(Papel.texto("Atolou, tombou ou secou o tanque? Eu busco. Se não tiver na hora, anoto.", 27, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	v.add_child(Papel.risco())
	var c := jornada.caminhao()
	var tombado := c.global_basis.y.y < 0.75
	var cheio := c.transmissao.combustivel > c.transmissao.tanque() - 1.0
	var itens := [
		["desvirar", "Pôr de pé aqui mesmo", "" if tombado else "O caminhão já está de pé", tombado],
		["mecanico", "Mecânico na estrada", "Conserta o bastante para rodar" if c.avaria > 0.3 else "O motor está bom", c.avaria > 0.3],
		["estrada", "Rebocar até a estrada firme", "Volta ao último trecho bom, com a carga por perto", true],
		["cooperativa", "Rebocar até a cooperativa", "O caminho todo, com a carga por perto", true],
		["galao", "Trazer %d L de diesel" % int(Carreira.valor("resgate", "galao_litros")), "Tanque cheio" if cheio else "Entrega no lugar", not cheio]]
	if Carreira.atual != "":
		itens.append(["desistir", "Desistir do serviço", "Ele volta para o quadro", true])
	var primeiro: Button = null
	for i: Array in itens:
		var tipo: String = i[0]
		var custo := int(Carreira.valor("resgate", "desistir")) if tipo == "desistir" else jornada.custo_resgate(tipo)
		var b := Papel.cartao([[i[1], 30, true, false], [i[2], 23, false, false], [Carreira.reais(custo), 32, true, true]],
			_pedir.bind(tipo), 88)
		b.disabled = not i[3]
		v.add_child(b)
		if primeiro == null and not b.disabled:
			primeiro = b
	v.add_child(Papel.risco())
	v.add_child(Papel.linha("Dinheiro", Carreira.reais(Carreira.dinheiro), 30, Papel.TERRA if Carreira.dinheiro < 0 else Papel.TINTA, Papel.F_FORTE))
	por(Papel.texto(dica_fechar(), 26, Color(0.92, 0.87, 0.76, 0.7)), 560, 1016, 400, 40)
	primeiro.grab_focus.call_deferred()


func _pedir(tipo: String) -> void:
	if tipo == "desistir":
		fechar_e("Desfazendo o combinado", jornada.desistir)
	else:
		fechar_e("O Tião está a caminho", jornada.resgatar.bind(tipo))
