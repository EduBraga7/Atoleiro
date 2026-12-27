class_name TelaMapa
extends TelaPapel
## Mapa aberto no volante: onde estou, para onde vou e por qual estrada.


func montar() -> void:
	var mapa := MapaVale.new()
	por(mapa, 460, 40, 1000, 1000)
	var c := jornada.caminhao()
	mapa.caminhao = Vector2(c.global_position.x, c.global_position.z)
	mapa.frente = Vector2(-c.global_basis.z.x, -c.global_basis.z.z).normalized()
	mapa.rota = jornada.rota_atual()
	mapa.destino = jornada.destino()
	var frase := "Volta para a cooperativa" if Carreira.atual == "" else "%s\n%s" % [Carreira.entrega(Carreira.atual, "nome"),
		Carreira.entrega(Carreira.atual, "destino")]
	var l := Papel.texto("%s\n%d m pela estrada" % [frase, roundi(jornada.falta)], 30, Color("eadfc2"), Papel.F_FORTE, true)
	por(l, 60, 60, 370, 200)
	por(Papel.texto(dica_fechar(), 26, Color(0.92, 0.87, 0.76, 0.7)), 60, 990, 370, 40)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("mapa"):
		get_viewport().set_input_as_handled()
		fechar()
		return
	super(evento)
