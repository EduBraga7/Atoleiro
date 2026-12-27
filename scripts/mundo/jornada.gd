class_name Jornada
extends Node3D
## A carreira acontecendo no vale: cooperativa, oficina, bombas, descarga, avaria, resgate e salvamento.
## As regras de dinheiro ficam em Carreira; as telas chamam as funções daqui.

enum Zona { NENHUMA, COOPERATIVA, DESTINO, OFICINA, BOMBA }

const PASSO_FIRME := 8.0
const FIRMES := 60
## Lama (0 a 1) até onde o chão ainda conta como firme: um pouco acima da que a chuva cria.
const LAMA_FIRME := 0.22

var zona := Zona.NENHUMA
## Qual bomba, quando a zona é BOMBA.
var bomba := ""
var estradas: Estradas
## O que falta até o destino (ou até a cooperativa), pela estrada.
var falta := 0.0
var proximo := Vector2.ZERO

var _terreno: Terreno
var _caminhao: Caminhao
var _clima: Clima
var _camera: CameraJogo
var _hud: Hud
var _mudar_hora: Callable
var _baliza: Baliza
var _cortina: Cortina
var _e := {}
## id -> [lugar, raio]
var _bombas := {}
var _firmes: Array[Transform3D] = []
var _espera_rota := 0.0
var _espera_gravar := 0.0
var _estava_parado := false


## `mudar_hora` recebe o índice da hora do dia (scripts/mundo/pista.gd).
func ligar(terreno: Terreno, caminhao: Caminhao, clima: Clima, camera: CameraJogo, hud: Hud, mudar_hora: Callable) -> void:
	_terreno = terreno
	_caminhao = caminhao
	_clima = clima
	_camera = camera
	_hud = hud
	_mudar_hora = mudar_hora
	add_to_group(Carreira.GRUPO_SALVAR)
	for chave: String in ["raio_zona", "parado_kmh", "gravar_a_cada_s"]:
		_e[chave] = Carreira.numero("economia", chave)
	_e["oficina"] = Carreira.numero("oficina", "raio")
	for id in Carreira.lista("bomba"):
		_bombas[id] = [_lugar("bomba_" + id), Carreira.numero("bomba_" + id, "raio")]
	for chave: String in ["limite_g", "por_segundo", "pancada"]:
		_e[chave] = Carreira.numero("avaria", chave)
	estradas = Estradas.new(terreno.dados["rotas"], Carreira.valor("cooperativa", "asfalto"))
	caminhao.carroceria.troca_livre = false
	caminhao.carroceria.bateu.connect(_quebrar)
	caminhao.pediu_resgate.connect(abrir_resgate)
	if DisplayServer.get_name() != "headless":
		_baliza = Baliza.new()
		add_child(_baliza)
		_cortina = Cortina.new()
		add_child(_cortina)
	if hud != null:
		hud.jornada = self
	if Carreira.mundo.is_empty():
		_por_na_cooperativa()
		caminhao.transmissao.combustivel = Carreira.numero("economia", "diesel_inicial")
		_amanhecer()
		salvar_ja()
	else:
		_restaurar(Carreira.mundo)
	_marcar_destino()


# ------------------------------------------------------------------ o dia a dia

func _physics_process(dt: float) -> void:
	if _caminhao == null:
		return
	var aqui := _aqui()
	var parado := absf(_caminhao.velocidade_kmh()) < (_e["parado_kmh"] as float)
	zona = _zona_em(aqui)
	_estava_parado = parado
	_anotar_firme(aqui)
	if Carreira.atual != "":
		var b := _caminhao.carroceria
		var passou := b.trepidacao - (_e["limite_g"] as float)
		if passou > 0.0 and b.fragilidade > 0.0:
			Carreira.dano = minf(1.0, Carreira.dano + passou * b.fragilidade * (_e["por_segundo"] as float) * dt)
	_espera_rota -= dt
	if _espera_rota <= 0.0:
		_espera_rota = 0.5
		_refazer_rota(aqui)
	_espera_gravar += dt
	if _espera_gravar > (_e["gravar_a_cada_s"] as float):
		_guardar(false)


func _zona_em(aqui: Vector2) -> Zona:
	if Carreira.atual != "" and aqui.distance_to(destino()) < (_e["raio_zona"] as float):
		return Zona.DESTINO
	if aqui.distance_to(_lugar("oficina")) < (_e["oficina"] as float):
		return Zona.OFICINA
	for id: String in _bombas:
		if aqui.distance_to(_bombas[id][0]) < (_bombas[id][1] as float):
			bomba = id
			return Zona.BOMBA
	if aqui.distance_to(cooperativa()) < (_e["raio_zona"] as float) * 1.5:
		return Zona.COOPERATIVA
	return Zona.NENHUMA


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_echo():
		return
	if evento.is_action_pressed("interagir") and pode_interagir():
		get_viewport().set_input_as_handled()
		match zona:
			Zona.COOPERATIVA:
				_abrir(TelaCooperativa.new(self))
			Zona.OFICINA:
				_abrir(TelaOficina.new(self))
			Zona.BOMBA:
				_abrir(TelaBomba.new(self, bomba))
			_:
				_descarregar()
	elif evento.is_action_pressed("mapa"):
		get_viewport().set_input_as_handled()
		abrir_mapa()


func pode_interagir() -> bool:
	return zona != Zona.NENHUMA and _estava_parado and _caminhao.global_basis.y.y > 0.6


## Texto do convite no HUD ("" = nada a fazer aqui).
func convite() -> String:
	if zona == Zona.NENHUMA or _caminhao.global_basis.y.y < 0.6:
		return ""
	if not _estava_parado:
		return "Pare o caminhão para %s" % ["descarregar" if zona == Zona.DESTINO else "ser atendido"]
	if zona == Zona.DESTINO and _caminhao.carroceria.a_bordo() == 0:
		return "A carga ficou pelo caminho"
	return "Buzine para %s" % {Zona.COOPERATIVA: "chamar a cooperativa", Zona.DESTINO: "descarregar", Zona.OFICINA: "chamar o Nivaldo",
		Zona.BOMBA: "abastecer"}[zona]


func _aqui() -> Vector2:
	return Vector2(_caminhao.global_position.x, _caminhao.global_position.z)


func _lugar(secao: String) -> Vector2:
	return Vector2(Carreira.numero(secao, "x"), Carreira.numero(secao, "z"))


func cooperativa() -> Vector2:
	return _lugar("cooperativa")


func destino() -> Vector2:
	return _lugar("entrega_" + Carreira.atual) if Carreira.atual != "" else cooperativa()


func mostrar_hud(sim: bool) -> void:
	if _hud != null:
		_hud.visible = sim


func caminhao() -> Caminhao:
	return _caminhao


## Trechos da rota marcada, ou vazio.
func trechos(id: String, rota: int) -> Array:
	var rotas: Array = Carreira.entrega(id, "rotas")
	return rotas[clampi(rota, 0, rotas.size() - 1)][1]


func rota_atual() -> PackedVector2Array:
	return estradas.caminho(_aqui(), destino(), trechos(Carreira.atual, Carreira.rota) if Carreira.atual != "" else [])


func _refazer_rota(aqui: Vector2) -> void:
	var pontos := rota_atual()
	falta = aqui.distance_to(pontos[0]) + Estradas.comprimento(pontos)
	if aqui.distance_to(destino()) < 25.0:
		falta = aqui.distance_to(destino())
	proximo = Estradas.adiante(pontos, aqui, 28.0)


## Guarda por onde o caminhão passou em chão bom: é para lá que o resgate leva.
func _anotar_firme(aqui: Vector2) -> void:
	if _caminhao.global_basis.y.y < 0.96 or _caminhao.profundidade_agua > 0.0:
		return
	if not _firmes.is_empty() and Vector2(_firmes[-1].origin.x, _firmes[-1].origin.z).distance_to(aqui) < PASSO_FIRME:
		return
	for r in _caminhao.rodas:
		if not r.no_chao or r.piso.lama > LAMA_FIRME:
			return
	_firmes.append(_caminhao.global_transform)
	if _firmes.size() > FIRMES:
		_firmes.pop_front()


func _quebrar(forca: float, _onde: Vector3) -> void:
	if Carreira.atual != "" and forca > (_e["pancada"] as float):
		Carreira.dano = minf(1.0, Carreira.dano + forca * _caminhao.carroceria.fragilidade / maxi(1, _caminhao.carroceria.total()))


# ------------------------------------------------------------------ entregas

func aceitar(id: String, rota: int) -> void:
	Carreira.aceitar(id, rota, _caminhao.transmissao.combustivel)
	_por_na_cooperativa()
	_caminhao.carroceria.carregar(Carreira.entrega(id, "carga"))
	_mudar_hora.call(int(Carreira.entrega(id, "hora")))
	_clima.fixar(int(Carreira.entrega(id, "tempo")))
	_marcar_destino()
	_guardar(false)
	if _hud != null:
		_hud.anunciar(Carreira.entrega(id, "nome"), "Destino: %s" % Carreira.entrega(id, "destino"))


## Fecha a entrega e devolve o recibo já pago; vazio se não há o que entregar.
func entregar() -> Dictionary:
	var b := _caminhao.carroceria
	if Carreira.atual == "" or zona != Zona.DESTINO or b.a_bordo() == 0:
		return {}
	var conta := Carreira.recibo(b.a_bordo(), b.total(), _caminhao.transmissao.combustivel)
	conta["primeira"] = Carreira.vezes(Carreira.atual) == 0
	var faltava := not Carreira.todas_feitas()
	Carreira.concluir(conta)
	conta["fim"] = faltava and Carreira.todas_feitas()
	b.carregar("")
	_marcar_destino()
	_guardar(true)
	return conta


func desistir() -> void:
	Carreira.desistir()
	_caminhao.carroceria.carregar("")
	_marcar_destino()
	_guardar(false)


func marcar_rota(rota: int) -> void:
	Carreira.rota = rota
	_espera_rota = 0.0


## Dorme na boleia e acorda na cooperativa: gasta o diesel da volta e a chuva passa.
func dormir() -> void:
	var tr := _caminhao.transmissao
	tr.combustivel = maxf(minf(tr.combustivel, 5.0), tr.combustivel - diesel_volta())
	_por_na_cooperativa()
	_amanhecer()
	_guardar(true)


## Litros da volta, no apetite do veículo em uso.
func diesel_volta() -> float:
	return Carreira.numero("economia", "diesel_volta") * float(Config.ficha("consumo"))


## Compra ou pega na garagem: o outro veículo sai pronto do pátio da oficina. Falso se não deu.
func usar_veiculo(id: String) -> bool:
	_anotar_veiculo()
	if not (Carreira.trocar(id) if Carreira.possui(id) else Carreira.comprar_veiculo(id)):
		return false
	var guardado: Dictionary = Carreira.frota[id]
	var tr := _caminhao.transmissao
	tr.combustivel = minf(guardado["diesel"], tr.tanque())
	tr.quatro_por_quatro = false
	tr.bloqueio = false
	tr.reduzida = false
	_caminhao.sujeira = guardado["sujeira"]
	_por_em("oficina")
	_guardar(true)
	if _hud != null:
		_hud.anunciar(Config.ficha("nome"), Config.ficha("classe"))
	return true


## Passa o que mudou rodando (tanque e barro) para a ficha do veículo na frota.
func _anotar_veiculo() -> void:
	var v: Dictionary = Carreira.frota[Carreira.veiculo]
	v["diesel"] = _caminhao.transmissao.combustivel
	v["sujeira"] = _caminhao.sujeira


func abastecer(litros: float, onde: String) -> void:
	var tr := _caminhao.transmissao
	var cabe := minf(litros, tr.tanque() - tr.combustivel)
	tr.combustivel += cabe
	if Carreira.atual != "":
		Carreira.diesel_posto += cabe
	Carreira.pagar(Carreira.preco_diesel(cabe, onde))
	_guardar(false)


func _por_na_cooperativa() -> void:
	_por_em("cooperativa")


func _por_em(secao: String) -> void:
	var p := _lugar(secao)
	_caminhao.reposicionar(Transform3D(Basis(Vector3.UP, deg_to_rad(Carreira.numero(secao, "rumo"))),
		Vector3(p.x, _terreno.altura(p.x, p.y) + 0.12, p.y)))
	_firmes.clear()
	if _camera != null:
		_camera.encaixar()


func _amanhecer() -> void:
	_mudar_hora.call(0)
	_clima.fixar(0)


func _marcar_destino() -> void:
	_espera_rota = 0.0
	if _baliza == null:
		return
	_baliza.visible = Carreira.atual != ""
	if Carreira.atual != "":
		# A vaga fica alinhada com a chegada da estrada.
		var d := destino()
		var pontos := estradas.caminho(cooperativa(), d, trechos(Carreira.atual, Carreira.rota))
		var antes := pontos[maxi(0, pontos.size() - 4)]
		_baliza.montar(_terreno, d.x, d.y, atan2(antes.x - d.x, antes.y - d.y))


# ------------------------------------------------------------------ resgate

func resgatar(tipo: String) -> void:
	Carreira.pagar_resgate(custo_resgate(tipo))
	match tipo:
		"desvirar":
			_caminhao.desvirar()
		"galao":
			var tr := _caminhao.transmissao
			var litros := minf(Carreira.numero("resgate", "galao_litros"), tr.tanque() - tr.combustivel)
			tr.combustivel += litros
			if Carreira.atual != "":
				Carreira.diesel_posto += litros
		"estrada":
			_caminhao.carroceria.recolher()
			var t: Variant = _ultimo_firme()
			if t == null:
				_por_na_cooperativa()
			else:
				_caminhao.reposicionar(t)
				_caminhao.desvirar()
				if _camera != null:
					_camera.encaixar()
		"cooperativa":
			_caminhao.carroceria.recolher()
			_por_na_cooperativa()
	_guardar(false)


func custo_resgate(tipo: String) -> int:
	if tipo == "galao":
		return int(Carreira.valor("resgate", "galao_taxa")) + Carreira.preco_diesel(Carreira.numero("resgate", "galao_litros"))
	return int(Carreira.valor("resgate", tipo))


## Devolve Transform3D ou null.
func _ultimo_firme() -> Variant:
	var aqui := _aqui()
	var longe := Carreira.numero("resgate", "distancia_min")
	for i in range(_firmes.size() - 1, -1, -1):
		if Vector2(_firmes[i].origin.x, _firmes[i].origin.z).distance_to(aqui) > longe:
			return _firmes[i]
	return null


# ------------------------------------------------------------------ telas

func abrir_resgate() -> void:
	_abrir(TelaResgate.new(self))


func abrir_mapa() -> void:
	_abrir(TelaMapa.new(self))


func _abrir(tela: TelaPapel) -> void:
	add_child(tela)
	tela.abrir()


func _descarregar() -> void:
	if _caminhao.carroceria.a_bordo() == 0:
		return
	var conta := {}
	await com_cortina("Descarregando", func() -> void: conta.merge(entregar()))
	if not conta.is_empty():
		_abrir(TelaRecibo.new(self, conta))


## Escurece, faz a troca com a tela preta e clareia.
func com_cortina(texto: String, acao: Callable) -> void:
	if _cortina == null:
		acao.call()
		return
	await _cortina.cobrir(texto)
	acao.call()
	await _cortina.descobrir()


# ------------------------------------------------------------------ salvamento

## Chamado ao sair para o menu ou fechar o jogo.
func salvar_ja() -> void:
	_guardar(true)


func _guardar(com_chao: bool) -> void:
	_espera_gravar = 0.0
	var tr := _caminhao.transmissao
	_anotar_veiculo()
	Carreira.mundo = {
		"caminhao": Carroceria.em_numeros(_caminhao.global_transform), "diesel": tr.combustivel,
		"tracao": [tr.quatro_por_quatro, tr.bloqueio, tr.reduzida, tr.automatico], "farol": _caminhao.farol,
		"sujeira": _caminhao.sujeira, "carga": _caminhao.carroceria.estado(),
		"hora": _clima.hora, "tempo": _clima.tempo, "molhado": _terreno.molhado,
		"firmes": _firmes.slice(-12).map(Carroceria.em_numeros)}
	if not Carreira.salvar() and _hud != null:
		_hud.avisar("Não consegui salvar o jogo")
	if com_chao and not _terreno.sulcos.gravar(Carreira.arquivo + ".chao"):
		push_warning("Os sulcos não foram guardados")


func _restaurar(m: Dictionary) -> void:
	_mudar_hora.call(int(m["hora"]))
	_clima.fixar(int(m["tempo"]))
	_terreno.molhado = float(m["molhado"])
	_terreno.sulcos.ler(Carreira.arquivo + ".chao")
	_caminhao.reposicionar(Carroceria.de_numeros(m["caminhao"]))
	_caminhao.carroceria.restaurar(m["carga"])
	var tr := _caminhao.transmissao
	tr.combustivel = float(m["diesel"])
	var tracao: Array = m["tracao"]
	tr.quatro_por_quatro = tracao[0]
	tr.bloqueio = tracao[1]
	tr.reduzida = tracao[2]
	tr.automatico = tracao[3]
	_caminhao.farol = m["farol"]
	_caminhao.sujeira = float(m["sujeira"])
	for n: Array in m["firmes"]:
		_firmes.append(Carroceria.de_numeros(n))
	if _camera != null:
		_camera.encaixar()
