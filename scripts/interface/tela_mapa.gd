class_name TelaMapa
extends TelaPapel
## Mapa aberto no volante: o serviço em andamento, onde está cada veículo e troca de volante, e o que falta explorar.

const PASSO_TECLA := 900.0

var _na_frota := false
var _mapa: MapaPapel


func _init(da_jornada: Jornada, na_frota := false) -> void:
	super(da_jornada)
	_na_frota = na_frota


func montar() -> void:
	_mapa = MapaPapel.new(jornada)
	_mapa.livre = true
	por(_mapa, 800, 40, 1080, 960)
	_mapa.zoom = 1.9
	var c := jornada.caminhao()
	_mapa.centro = Vector2(c.global_position.x, c.global_position.z)
	_mapa.rota = jornada.rota_atual()
	_mapa.destino = jornada.alvo() if Carreira.atual != "" and jornada.marca() == Vector2.INF else Vector2.INF
	_mapa.clicou.connect(_espetar)
	var folha := Papel.folha(36)
	por(folha, 40, 40, 730, 960)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	folha.add_child(v)
	_servico(v)
	v.add_child(Papel.risco())
	v.add_child(Papel.linha("VEÍCULOS", "%d na frota" % Carreira.frota.size(), 26, Papel.TERRA, Papel.F_FORTE))
	var foco: Button = null
	for id in Config.veiculos():
		if not jornada.comboio.frota.has(id):
			continue
		var b := _cartao_veiculo(id)
		v.add_child(b)
		if foco == null or (_na_frota and id != Carreira.veiculo and foco.get_meta("veiculo") == Carreira.veiculo):
			foco = b
	v.add_child(Papel.risco())
	_explorar(v)
	var dica := "%s     Roda do mouse  zoom     Arraste ou WASD  andar     Clique  marcar um ponto" % dica_fechar()
	if Controles.usando_controle:
		dica = "%s     LB / RB  zoom     Analógico dir.  andar     Y  marcar o meio" % dica_fechar()
	por(Papel.texto(dica, 24, Color(0.92, 0.87, 0.76, 0.75)), 800, 1014, 1080, 40)
	foco.grab_focus.call_deferred()


func _servico(v: VBoxContainer) -> void:
	if Carreira.atual == "":
		v.add_child(Papel.texto("Sem serviço marcado", 38, Papel.TINTA, Papel.F_FORTE))
		var novos: Array[String] = []
		for base in Carreira.lista("quadro"):
			var n := Carreira.do_quadro(base).filter(func(id: String) -> bool: return Carreira.disponivel(id) and Carreira.vezes(id) == 0).size()
			if n > 0:
				novos.append("%s (%d)" % [Carreira.valor("quadro_" + base, "nome"), n])
		v.add_child(Papel.texto("Serviço novo em: %s." % ", ".join(novos) if not novos.is_empty() else "A serra toda está atendida. Os quadros continuam com frete repetido.",
			25, Papel.TINTA, Papel.F_MEDIA, true))
		return
	var id := Carreira.atual
	v.add_child(Papel.linha(Carreira.entrega(id, "nome"), Carreira.reais(Carreira.frete(id)), 34, Papel.TINTA, Papel.F_FORTE))
	v.add_child(Papel.texto("%s  ·  %s  ·  %s" % [Carreira.entrega(id, "destino"), Carreira.entrega(id, "quem"), distancia(jornada.falta)], 24, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	if Carreira.levando != "":
		v.add_child(Papel.texto("A carga está no %s%s." % [Config.ficha("nome", Carreira.levando), ", com você" if Carreira.levando == Carreira.veiculo else ""], 25))
	else:
		var falta := jornada.falta_socorro()
		v.add_child(Papel.texto("Falta: %s." % ", ".join(falta) if not falta.is_empty() else "Está pronto: solte o cabo e buzine ao lado para receber.", 25, Papel.TERRA, Papel.F_FORTE, true))


static func distancia(m: float) -> String:
	return "%d m" % snappedi(roundi(m), 10) if m < 1000.0 else ("%.1f km" % (m / 1000.0)).replace(".", ",")


func _cartao_veiculo(id: String) -> Button:
	var c: Caminhao = jornada.comboio.frota[id]
	var aqui := id == Carreira.veiculo
	var estado: Array[String] = ["%d L" % roundi(c.transmissao.combustivel)]
	if c.avaria > 0.0:
		estado.append("avaria %d%%" % roundi(c.avaria * 100.0))
	if c.carroceria.tipo != "":
		estado.append(c.carroceria.nome.to_lower())
	if c.guincho.preso:
		estado.append("no cabo")
	if c.ancorado:
		estado.append("com sapata")
	var longe := Vector2(c.global_position.x, c.global_position.z).distance_to(Vector2(jornada.caminhao().global_position.x, jornada.caminhao().global_position.z))
	var b := Papel.cartao([[Config.ficha("nome", id), 29, true, false], ["%s  ·  %s" % [Config.ficha("classe", id), ", ".join(estado)], 21, false, false],
		["Ao volante" if aqui else "Dirigir", 25, true, true], ["" if aqui else "a " + distancia(longe), 21, false, true]], _dirigir.bind(id), 66)
	b.set_meta("veiculo", id)
	if aqui:
		Papel.marcar_item(b)
	b.focus_entered.connect(func() -> void: _mapa.centro = Vector2(c.global_position.x, c.global_position.z))
	return b


func _dirigir(id: String) -> void:
	if id == Carreira.veiculo:
		fechar()
	else:
		fechar_e("Trocando de volante", jornada.dirigir.bind(id))


func _explorar(v: VBoxContainer) -> void:
	var total := {"mirante": [0, 0], "esconderijo": [0, 0], "carcaca": [0, 0]}
	for id: String in jornada.lugares:
		var tipo: String = jornada.lugares[id]["tipo"]
		if total.has(tipo):
			total[tipo][1] += 1
			total[tipo][0] += 1 if Carreira.achados.has(id) else 0
	v.add_child(Papel.linha("Serra conhecida", "%d%%" % roundi(Carreira.explorado() * 100.0), 26, Papel.TINTA, Papel.F_FORTE))
	v.add_child(Papel.linha("Mirantes", "%d de %d" % total["mirante"], 24))
	v.add_child(Papel.linha("Esconderijos", "%d de %d" % total["esconderijo"], 24))
	v.add_child(Papel.linha("Veículos largados", "%d de %d" % total["carcaca"], 24))


func _espetar(onde: Vector2) -> void:
	var tinha := jornada.marca()
	jornada.marcar(Vector2.INF if tinha != Vector2.INF and tinha.distance_to(onde) < 45.0 else onde)
	tocar("papel", -12.0)
	_mapa.rota = jornada.rota_atual()
	_mapa.destino = jornada.alvo() if Carreira.atual != "" and jornada.marca() == Vector2.INF else Vector2.INF


func _process(dt: float) -> void:
	if _mapa == null:
		return
	var passo := Input.get_vector("olhar_esquerda", "olhar_direita", "olhar_cima", "olhar_baixo")
	for t: Array in [[KEY_W, Vector2.UP], [KEY_S, Vector2.DOWN], [KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT]]:
		if Input.is_physical_key_pressed(t[0]):
			passo += t[1]
	if passo != Vector2.ZERO:
		_mapa.andar(passo.limit_length() * PASSO_TECLA * dt)


## Antes dos botões: o Tab, que também abre o mapa, passaria o foco adiante em vez de fechar.
func _input(evento: InputEvent) -> void:
	if evento.is_action_pressed("mapa") or evento.is_action_pressed("veiculo"):
		get_viewport().set_input_as_handled()
		fechar()


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventJoypadButton and evento.is_pressed():
		match (evento as InputEventJoypadButton).button_index:
			JOY_BUTTON_LEFT_SHOULDER:
				_mapa.aproximar(1.0 / 1.35)
			JOY_BUTTON_RIGHT_SHOULDER:
				_mapa.aproximar(1.35)
			JOY_BUTTON_Y:
				_espetar(_mapa.centro)
	elif evento is InputEventKey and evento.is_pressed():
		var tecla := (evento as InputEventKey).keycode
		if tecla in [KEY_PLUS, KEY_EQUAL, KEY_KP_ADD]:
			_mapa.aproximar(1.35)
		elif tecla in [KEY_MINUS, KEY_KP_SUBTRACT]:
			_mapa.aproximar(1.0 / 1.35)
	super(evento)
