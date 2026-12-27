class_name TelaRecibo
extends TelaPapel
## Nota de entrega: frete, descontos, gastos do caminho e o que entrou no bolso.

var _conta: Dictionary


func _init(da_jornada: Jornada, conta: Dictionary) -> void:
	super(da_jornada)
	_conta = conta
	pode_fechar = false


func montar() -> void:
	var id: String = _conta["id"]
	var folha := Papel.folha(52)
	por(folha, 540, 70, 840, 940)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	folha.add_child(v)
	v.add_child(Papel.texto("SOCORRO PRESTADO" if Carreira.e_socorro(id) else "NOTA DE ENTREGA", 52, Papel.TINTA, Papel.F_TITULO))
	v.add_child(Papel.texto("%s  ·  %s" % [Carreira.entrega(id, "nome"), Carreira.entrega(id, "quem")], 27, Papel.TINTA_FRACA))
	v.add_child(Papel.risco())
	v.add_child(Papel.linha("Combinado" if Carreira.e_socorro(id) else "Frete combinado", Carreira.reais(_conta["frete"])))
	if int(_conta["perdidos"]) > 0:
		v.add_child(Papel.linha("Faltou %d %s" % [_conta["perdidos"], "volume" if int(_conta["perdidos"]) == 1 else "volumes"],
			Carreira.reais(-int(_conta["perda"])), 28, Papel.TERRA))
	if int(_conta["avaria"]) > 0:
		v.add_child(Papel.linha("Carga avariada (%d%%)" % roundi(float(_conta["dano"]) * 100.0), Carreira.reais(-int(_conta["avaria"])), 28, Papel.TERRA))
	elif int(_conta["perdidos"]) == 0 and not Carreira.e_socorro(id):
		v.add_child(Papel.linha("Carga inteira e sem avaria", "✓" if Papel.F_FORTE.has_char(0x2713) else "OK", 28, Papel.VERDE))
	v.add_child(Papel.risco())
	v.add_child(Papel.linha("RECEBIDO", Carreira.reais(_conta["total"]), 42, Papel.TINTA, Papel.F_FORTE))
	v.add_child(Papel.linha("Dinheiro agora", Carreira.reais(Carreira.dinheiro), 28))
	var gasto := "Diesel do caminho: %d L" % roundi(_conta["diesel"])
	if int(_conta["resgates"]) > 0:
		gasto += "   ·   Reboque: %s" % Carreira.reais(_conta["resgates"])
	v.add_child(Papel.texto(gasto, 25, Papel.TINTA_FRACA))
	var espaco := Control.new()
	espaco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(espaco)
	v.add_child(Papel.texto("“%s”" % Carreira.entrega(id, "obrigado"), 29, Papel.TINTA, Papel.F_MEDIA, true))
	var novos: Array = _conta["novos"]
	if _conta["fim"]:
		v.add_child(Papel.texto("A serra inteira está atendida. Os fretes continuam nos quadros, e a estrada só piora.", 27, Papel.VERDE, Papel.F_FORTE, true))
	elif not novos.is_empty():
		var onde := {}
		for n: String in novos:
			onde[Carreira.valor("quadro_" + (Carreira.entrega(n, "de") as String), "nome")] = true
		v.add_child(Papel.texto("Serviço novo em: %s." % ", ".join(onde.keys()), 27, Papel.VERDE, Papel.F_FORTE, true))
	var seguir := Papel.botao("Seguir dirigindo", fechar)
	v.add_child(seguir)
	v.add_child(Papel.botao("Dormir na boleia e acordar na cooperativa  (−%d L)" % roundi(jornada.diesel_volta()),
		func() -> void: fechar_e("Dormindo na boleia", jornada.dormir)))
	seguir.grab_focus.call_deferred()
	var carimbo := Papel.carimbo("SALVO" if Carreira.e_socorro(id) else "ENTREGUE")
	raiz.add_child(carimbo)
	carimbo.position = Vector2(1110, 590)
	carimbo.pivot_offset = Vector2.ZERO
	carimbo.scale = Vector2(2.2, 2.2)
	carimbo.modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(0.5)
	t.tween_callback(tocar.bind("carimbo"))
	t.tween_property(carimbo, "modulate:a", 1.0, 0.06)
	t.parallel().tween_property(carimbo, "scale", Vector2.ONE, 0.13).set_ease(Tween.EASE_IN)
	t.tween_interval(0.35)
	t.tween_callback(tocar.bind("caixa", -8.0))
