class_name Jornada
extends Node3D
## A carreira acontecendo no mapa: quadros de serviço, oficinas, bombas, descarga, socorro, achados, resgate e salvamento.
## As regras de dinheiro ficam em Carreira; os veículos, em Comboio; o que está escondido, em Exploracao.
## As telas chamam as funções daqui.

enum Zona { NENHUMA, QUADRO, DESTINO, OFICINA, BOMBA, RECEBER, ACHADO, APOIO }

const PASSO_FIRME := 8.0
const FIRMES := 60
const FIRMES_GUARDADOS := 12
## Lama (0 a 1) até onde o chão ainda conta como firme: um pouco acima da que a chuva cria.
const LAMA_FIRME := 0.22
const SOCORRIDO := "socorro"
## Distância (m) entre um veículo e outro ao pôr no chão.
const ESPACO := 6.0

var zona := Zona.NENHUMA
## Qual quadro, oficina, bomba ou esconderijo, conforme a zona.
var lugar := ""
## Veículo parado ao lado, quando a zona é APOIO.
var ao_lado: Caminhao
var lugares := {}
var estradas: Estradas
var comboio := Comboio.new()
var exploracao := Exploracao.new()
## O que falta até o alvo, pela estrada.
var falta := 0.0
var proximo := Vector2.ZERO

var _terreno: Terreno
var _caminhao: Caminhao
var _clima: Clima
var _construcoes: Construcoes
var _hud: Hud
var _mudar_hora: Callable
## Recebe o Caminhao que o jogador passa a dirigir (scripts/mundo/pista.gd liga câmera e HUD nele).
var _entregar_volante: Callable
var _baliza: Baliza
var _cortina: Cortina
var _e := {}
## Veículo -> por onde passou em chão bom. É para lá que o resgate leva.
var _firmes := {}
var _espera_rota := 0.0
var _espera_olhar := 0.0
var _espera_gravar := 0.0
var _estava_parado := false


## `mudar_hora` recebe o índice da hora do dia; `entregar_volante`, o Caminhao dirigido.
func ligar(terreno: Terreno, caminhao: Caminhao, clima: Clima, construcoes: Construcoes, amarras: Amarras, hud: Hud, mudar_hora: Callable,
		entregar_volante: Callable) -> void:
	_terreno = terreno
	_caminhao = caminhao
	_clima = clima
	_construcoes = construcoes
	_hud = hud
	_mudar_hora = mudar_hora
	_entregar_volante = entregar_volante
	lugares = terreno.dados["lugares"]
	add_to_group(Carreira.GRUPO_SALVAR)
	for chave: String in ["raio_zona", "parado_kmh", "gravar_a_cada_s"]:
		_e[chave] = Carreira.numero("economia", chave)
	for chave: String in ["limite_g", "por_segundo", "pancada"]:
		_e[chave] = Carreira.numero("avaria", chave)
	for chave: String in ["alcance", "livre_a", "avaria_max", "carcaca_max"]:
		_e[chave] = Carreira.numero("apoio", chave)
	estradas = Estradas.new(terreno.dados["rotas"], terreno.dados["tipos_via"], Carreira.valor("estrada", "peso"), Carreira.valor("estrada", "litros_km"))
	if DisplayServer.get_name() != "headless":
		_baliza = Baliza.new()
		add_child(_baliza)
		_cortina = Cortina.new()
		add_child(_cortina)
	if hud != null:
		hud.jornada = self
	add_child(comboio)
	comboio.ligar(terreno, amarras)
	comboio.adotar(Carreira.veiculo, caminhao)
	var nova := Carreira.mundo.is_empty()
	_por_frota()
	add_child(exploracao)
	exploracao.ligar(terreno, construcoes, comboio, Carreira.mundo.get("carcacas", {}))
	_abrir_obras()
	Carreira.frota_mudou.connect(_ligar_frota)
	_ligar_frota()
	if nova:
		_amanhecer()
		salvar_ja()
	else:
		_restaurar(Carreira.mundo)
	_marcar_destino()


## Cada um onde ficou; quem não tem lugar guardado, na garagem da cooperativa.
func _por_frota() -> void:
	var vagas: Array = Carreira.valor("garagem", "vagas")
	var vaga := 0
	for id: String in Carreira.frota:
		var estado: Dictionary = Carreira.frota[id]["estado"]
		var onde: Transform3D
		if estado.has("onde"):
			onde = Carroceria.de_numeros(estado["onde"])
		elif id == Carreira.veiculo:
			onde = _no_lugar("cooperativa")
		else:
			var v: Array = vagas[vaga % vagas.size()]
			vaga += 1
			onde = comboio.no_chao(v[0], v[1], v[2])
		if id == Carreira.veiculo:
			_caminhao.reposicionar(onde)
			Comboio.aplicar(_caminhao, estado)
		else:
			comboio.por_da_frota(id, onde, estado).largar()
		_firmes[id] = (estado.get("firmes", []) as Array).map(Carroceria.de_numeros)
	_entregar_volante.call(_caminhao)


## Pancada na carga e pedido de resgate de cada veículo da frota.
func _ligar_frota() -> void:
	for id: String in comboio.frota:
		var c: Caminhao = comboio.frota[id]
		if not c.pediu_resgate.is_connected(abrir_resgate):
			c.pediu_resgate.connect(abrir_resgate)
			c.carroceria.bateu.connect(_quebrar.bind(id))


# ------------------------------------------------------------------ o dia a dia

func _physics_process(dt: float) -> void:
	if _caminhao == null:
		return
	var aqui := _aqui()
	_estava_parado = absf(_caminhao.velocidade_kmh()) < (_e["parado_kmh"] as float)
	_ver_zona(aqui)
	_anotar_firme(aqui)
	if Carreira.levando != "":
		var b := (comboio.frota[Carreira.levando] as Caminhao).carroceria
		var passou := b.trepidacao - (_e["limite_g"] as float)
		if passou > 0.0 and b.fragilidade > 0.0:
			Carreira.dano = minf(1.0, Carreira.dano + passou * b.fragilidade * (_e["por_segundo"] as float) * dt)
	_espera_rota -= dt
	if _espera_rota <= 0.0:
		_espera_rota = 0.5
		_refazer_rota(aqui)
	_espera_olhar -= dt
	if _espera_olhar <= 0.0:
		_espera_olhar = 0.4
		var novidade := exploracao.olhar(aqui)
		if not novidade.is_empty() and _hud != null:
			_hud.anunciar(novidade[0], novidade[1])
	_espera_gravar += dt
	if _espera_gravar > (_e["gravar_a_cada_s"] as float):
		_guardar(false)


func _ver_zona(aqui: Vector2) -> void:
	zona = Zona.NENHUMA
	lugar = ""
	ao_lado = null
	if Carreira.levando == Carreira.veiculo and aqui.distance_to(destino()) < (_e["raio_zona"] as float):
		zona = Zona.DESTINO
		return
	if socorro_pronto() and aqui.distance_to(_plano(socorrido())) < (_e["alcance"] as float) * 1.5:
		zona = Zona.RECEBER
		return
	for id: String in lugares:
		var l: Dictionary = lugares[id]
		var tipo: String = l["tipo"]
		if (tipo == "oficina" or tipo == "bomba" or tipo == "base") and aqui.distance_to(Vector2(l["x"], l["z"])) < float(l["raio"]):
			lugar = id
			zona = {"oficina": Zona.OFICINA, "bomba": Zona.BOMBA, "base": Zona.QUADRO}[tipo]
			return
	lugar = exploracao.ao_alcance(aqui)
	if lugar != "":
		zona = Zona.ACHADO
		return
	var perto := comboio.perto(_caminhao.global_position, _e["alcance"], _caminhao)
	if not perto.is_empty():
		zona = Zona.APOIO
		ao_lado = perto[0]


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_echo():
		return
	if evento.is_action_pressed("interagir") and pode_interagir():
		get_viewport().set_input_as_handled()
		interagir()
	elif evento.is_action_pressed("mapa"):
		get_viewport().set_input_as_handled()
		abrir_mapa()
	elif evento.is_action_pressed("veiculo"):
		get_viewport().set_input_as_handled()
		abrir_frota()


func interagir() -> void:
	match zona:
		Zona.QUADRO:
			_abrir(TelaQuadro.new(self, lugar))
		Zona.OFICINA:
			_abrir(TelaOficina.new(self, lugar))
		Zona.BOMBA:
			_abrir(TelaBomba.new(self, lugar))
		Zona.ACHADO:
			var achado := exploracao.abrir(lugar)
			_guardar(false)
			_abrir(TelaAchado.new(self, achado))
		Zona.APOIO:
			_abrir(TelaApoio.new(self, ao_lado))
		Zona.RECEBER, Zona.DESTINO:
			_receber()


func pode_interagir() -> bool:
	return zona != Zona.NENHUMA and _estava_parado and _caminhao.global_basis.y.y > 0.6


## Texto do convite no HUD ("" = nada a fazer aqui).
func convite() -> String:
	if zona == Zona.NENHUMA or _caminhao.global_basis.y.y < 0.6:
		return ""
	if not _estava_parado:
		if zona == Zona.APOIO or zona == Zona.ACHADO:
			return ""
		return "Pare para %s" % ["descarregar" if zona == Zona.DESTINO else "ser atendido"]
	if zona == Zona.DESTINO and _caminhao.carroceria.a_bordo() == 0:
		return "A carga ficou pelo caminho"
	match zona:
		Zona.QUADRO:
			return "Buzine para ver os serviços"
		Zona.DESTINO:
			return "Buzine para descarregar"
		Zona.OFICINA:
			return "Buzine para chamar o mecânico"
		Zona.BOMBA:
			return "Buzine para abastecer"
		Zona.RECEBER:
			return "Buzine para receber"
		Zona.ACHADO:
			return "Buzine para abrir" if lugar.begins_with("e_") else "Buzine para revirar a sucata"
	return "Buzine para atender: %s" % nome_de(ao_lado)


func nome_de(c: Caminhao) -> String:
	var chave := comboio.chave_de(c)
	var nome: String = c.ficha.medida("nome")
	if chave == SOCORRIDO:
		return Carreira.entrega(Carreira.atual, "quem")
	return "%s abandonado" % nome if chave.begins_with("c_") else nome


static func _plano(p: Caminhao) -> Vector2:
	return Vector2(p.global_position.x, p.global_position.z)


func _aqui() -> Vector2:
	return _plano(_caminhao)


func onde_fica(id: String) -> Vector2:
	var l: Dictionary = lugares[id]
	return Vector2(l["x"], l["z"])


func cooperativa() -> Vector2:
	return onde_fica("cooperativa")


## Onde termina um serviço: a descarga ou o atolado.
func fim_de(id: String) -> Vector2:
	return onde_fica(Carreira.entrega(id, "onde" if Carreira.e_socorro(id) else "para"))


func destino() -> Vector2:
	return fim_de(Carreira.atual) if Carreira.atual != "" else cooperativa()


## Para onde a seta aponta: a marca feita no mapa, o destino, ou o caminhão carregado que ficou para trás.
func alvo() -> Vector2:
	if marca() != Vector2.INF:
		return marca()
	if Carreira.levando != "" and Carreira.levando != Carreira.veiculo:
		return _plano(comboio.frota[Carreira.levando])
	if socorrido() != null:
		return _plano(socorrido())
	return destino()


func nome_alvo() -> String:
	if marca() != Vector2.INF:
		return "Marca no mapa"
	if Carreira.atual == "":
		return "Cooperativa"
	if Carreira.levando != "" and Carreira.levando != Carreira.veiculo:
		return "%s, com a carga" % Config.ficha("nome", Carreira.levando)
	return Carreira.entrega(Carreira.atual, "destino")


## Alfinete que o jogador espeta no mapa. INF = nenhum.
func marca() -> Vector2:
	var m: Array = Carreira.mundo.get("marca", [])
	return Vector2(m[0], m[1]) if m.size() == 2 else Vector2.INF


func marcar(onde: Vector2) -> void:
	Carreira.mundo["marca"] = [] if onde == Vector2.INF else [onde.x, onde.y]
	_espera_rota = 0.0


func mostrar_hud(sim: bool) -> void:
	if _hud != null:
		_hud.visible = sim


func caminhao() -> Caminhao:
	return _caminhao


## Trechos preferidos de uma rota do quadro.
func trechos(id: String, rota: int) -> Array:
	var rotas: Array = Carreira.entrega(id, "rotas")
	return rotas[clampi(rota, 0, rotas.size() - 1)][1]


## Do ponto de partida do serviço até o fim, pela rota.
func tracar(id: String, rota: int) -> PackedVector2Array:
	return estradas.caminho(onde_fica(Carreira.entrega(id, "de")), fim_de(id), trechos(id, rota))


func rota_atual() -> PackedVector2Array:
	var pela_rota := Carreira.atual != "" and marca() == Vector2.INF and (Carreira.levando in ["", Carreira.veiculo])
	return estradas.caminho(_aqui(), alvo(), trechos(Carreira.atual, Carreira.rota) if pela_rota else [])


func _refazer_rota(aqui: Vector2) -> void:
	if marca() != Vector2.INF and aqui.distance_to(marca()) < 15.0:
		marcar(Vector2.INF)
	var pontos := rota_atual()
	falta = aqui.distance_to(pontos[0]) + Estradas.comprimento(pontos)
	if aqui.distance_to(alvo()) < 25.0:
		falta = aqui.distance_to(alvo())
	proximo = Estradas.adiante(pontos, aqui, 28.0)


## Guarda por onde o veículo passou em chão bom: é para lá que o resgate leva.
func _anotar_firme(aqui: Vector2) -> void:
	if _caminhao.global_basis.y.y < 0.96 or _caminhao.profundidade_agua > 0.0:
		return
	var lista: Array = _firmes[Carreira.veiculo]
	if not lista.is_empty() and Vector2(lista[-1].origin.x, lista[-1].origin.z).distance_to(aqui) < PASSO_FIRME:
		return
	if not _em_chao_firme(_caminhao):
		return
	lista.append(_caminhao.global_transform)
	if lista.size() > FIRMES:
		lista.pop_front()


static func _em_chao_firme(c: Caminhao) -> bool:
	for r in c.rodas:
		if not r.no_chao or r.piso.lama > LAMA_FIRME:
			return false
	return true


func _quebrar(forca: float, _onde: Vector3, id: String) -> void:
	if Carreira.levando == id and forca > (_e["pancada"] as float):
		var b := (comboio.frota[id] as Caminhao).carroceria
		Carreira.dano = minf(1.0, Carreira.dano + forca * b.fragilidade / maxi(1, b.total()))


# ------------------------------------------------------------------ volante

## Troca de veículo sem sair do lugar: o outro fica parado onde está, com carga, cabo e sapata.
func dirigir(id: String) -> bool:
	if id == Carreira.veiculo or not comboio.frota.has(id):
		return false
	_caminhao.largar()
	Carreira.dirigir(id)
	_caminhao = comboio.frota[id]
	_caminhao.assumir()
	_entregar_volante.call(_caminhao)
	_espera_rota = 0.0
	_marcar_destino()
	_guardar(false)
	if _hud != null:
		_hud.anunciar(Config.ficha("nome"), Config.ficha("classe"))
	return true


## Compra na oficina: o veículo que estava à venda ali vira seu, no mesmo lugar, e você sai com ele.
func comprar_veiculo(id: String) -> bool:
	var vaga: Array = Patio.a_venda().get(id, [])
	if vaga.is_empty() or not Carreira.comprar_veiculo(id):
		return false
	_firmes[id] = []
	comboio.por_da_frota(id, comboio.no_chao(vaga[0], vaga[1], vaga[2]), Carreira.frota[id]["estado"]).largar()
	_ligar_frota()
	dirigir(id)
	_guardar(true)
	return true


## Carcaça que já anda passa para a frota.
func _adotar_carcaca(chave: String) -> void:
	var id: String = Exploracao.carcaca(chave)[1]
	Carreira.achados.append(chave)
	Carreira.ganhar_veiculo(id, 0.0)
	_firmes[id] = []
	comboio.passar_para_frota(chave, id).largar()
	_ligar_frota()
	if _hud != null:
		_hud.anunciar("%s é seu!" % Config.ficha("nome", id), "Entrou para a frota. Passe para o volante dele no mapa")


# ------------------------------------------------------------------ socorro

## Avaria (0 a 1) que uma peça tira deste veículo.
static func conserto_por_peca(c: Caminhao) -> float:
	return Carreira.numero("apoio", "conserta") * c.ficha.numero("apoio", "rende")


## Quantas peças faltam para uma carcaça voltar a andar.
func pecas_para_andar(c: Caminhao) -> int:
	return maxi(0, ceili((c.avaria - (_e["carcaca_max"] as float) - 0.005) / conserto_por_peca(c)))


## Gasta uma peça para consertar outro veículo, ou o próprio.
func consertar(c: Caminhao) -> bool:
	if c.avaria <= 0.0 or not Carreira.usar_peca():
		return false
	c.avaria = maxf(0.0, c.avaria - conserto_por_peca(c))
	if c.avaria < 0.02:
		c.avaria = 0.0
	_ver_carcaca(c)
	_guardar(false)
	return true


## Dos galões e, se for pouco, do próprio tanque (que nunca fica abaixo de 5 L). Devolve quanto passou.
func passar_diesel(c: Caminhao, litros: float) -> float:
	var cabem := minf(litros, c.transmissao.tanque() - c.transmissao.combustivel)
	var foi := Carreira.tirar_do_galao(cabem)
	if c != _caminhao:
		var do_tanque := clampf(_caminhao.transmissao.combustivel - 5.0, 0.0, cabem - foi)
		_caminhao.transmissao.combustivel -= do_tanque
		foi += do_tanque
	c.transmissao.combustivel += foi
	_ver_carcaca(c)
	_guardar(false)
	return foi


func diesel_disponivel(c: Caminhao) -> float:
	return Carreira.galao() + (maxf(0.0, _caminhao.transmissao.combustivel - 5.0) if c != _caminhao else 0.0)


func _ver_carcaca(c: Caminhao) -> void:
	var chave := comboio.chave_de(c)
	if chave.begins_with("c_") and c.avaria <= (_e["carcaca_max"] as float) + 0.005 and c.transmissao.combustivel >= 5.0:
		_adotar_carcaca(chave)


## O atolado do serviço em andamento, ou null.
func socorrido() -> Caminhao:
	return comboio.outros.get(SOCORRIDO)


## O que ainda falta para dar o socorro por feito; vazio = pronto.
func falta_socorro() -> Array[String]:
	var c := socorrido()
	var lista: Array[String] = []
	if c == null:
		return lista
	if _plano(c).distance_to(destino()) < (_e["livre_a"] as float) or not _em_chao_firme(c):
		lista.append("pôr em chão firme")
	if c.avaria > (_e["avaria_max"] as float) or (c.avaria > 0.0 and float(Carreira.entrega_ou(Carreira.atual, "avaria", 0.0)) > 0.0 and c.avaria >= float(Carreira.entrega(Carreira.atual, "avaria"))):
		lista.append("consertar")
	if c.transmissao.combustivel < 8.0:
		lista.append("dar diesel")
	if c.global_basis.y.y < 0.8:
		lista.append("desvirar")
	return lista


func socorro_pronto() -> bool:
	return socorrido() != null and falta_socorro().is_empty() and socorrido().rebocador == null and socorrido().velocidade_total() < 0.6


func _por_atolado(estado := {}) -> void:
	var id := Carreira.atual
	var l: Dictionary = lugares[Carreira.entrega(id, "onde")]
	var veiculo: String = Carreira.entrega(id, "veiculo")
	var onde := comboio.no_chao(l["x"], l["z"], l["rumo"])
	if estado.is_empty():
		estado = {"diesel": Carreira.entrega_ou(id, "diesel", 25.0), "avaria": Carreira.entrega_ou(id, "avaria", 0.0), "sujeira": 0.8}
	else:
		onde = Carroceria.de_numeros(estado["onde"])
	var c := comboio.por_outro(SOCORRIDO, veiculo, Carreira.entrega(id, "pintura"), onde, estado)
	c.desgasta = false
	if not estado.has("carga"):
		c.carroceria.carregar(Carreira.entrega_ou(id, "carga", ""))
	c.farol = true


# ------------------------------------------------------------------ serviços

func aceitar(id: String, rota: int) -> void:
	Carreira.aceitar(id, rota, _caminhao.transmissao.combustivel)
	_mudar_hora.call(int(Carreira.entrega(id, "hora")))
	_clima.fixar(int(Carreira.entrega(id, "tempo")))
	if Carreira.e_socorro(id):
		_por_atolado()
	else:
		_por_no_lugar(Carreira.entrega(id, "de"))
		_caminhao.carroceria.carregar(Carreira.entrega(id, "carga"))
	marcar(Vector2.INF)
	_marcar_destino()
	_guardar(false)
	if _hud != null:
		_hud.anunciar(Carreira.entrega(id, "nome"), ("Vá até: %s" if Carreira.e_socorro(id) else "Destino: %s") % Carreira.entrega(id, "destino"))


## Fecha o serviço e devolve o recibo já pago; vazio se não há o que entregar.
func entregar() -> Dictionary:
	var conta: Dictionary
	if zona == Zona.RECEBER:
		conta = Carreira.recibo(1, 1, _caminhao.transmissao.combustivel)
	else:
		var b := _caminhao.carroceria
		if Carreira.levando != Carreira.veiculo or zona != Zona.DESTINO or b.a_bordo() == 0:
			return {}
		conta = Carreira.recibo(b.a_bordo(), b.total(), _caminhao.transmissao.combustivel)
		b.carregar("")
	conta["primeira"] = Carreira.vezes(Carreira.atual) == 0
	var faltava := not Carreira.todas_feitas()
	conta["novos"] = Carreira.concluir(conta)
	conta["fim"] = faltava and Carreira.todas_feitas()
	comboio.tirar(SOCORRIDO)
	_abrir_obras()
	_marcar_destino()
	_guardar(true)
	return conta


func desistir() -> void:
	if Carreira.levando != "":
		(comboio.frota[Carreira.levando] as Caminhao).carroceria.carregar("")
	Carreira.desistir()
	comboio.tirar(SOCORRIDO)
	_marcar_destino()
	_guardar(false)


func marcar_rota(rota: int) -> void:
	Carreira.rota = rota
	_espera_rota = 0.0


## Dorme na boleia e acorda na cooperativa: gasta o diesel da volta e a chuva passa.
func dormir() -> void:
	var tr := _caminhao.transmissao
	tr.combustivel = maxf(minf(tr.combustivel, 5.0), tr.combustivel - diesel_volta())
	_por_no_lugar("cooperativa")
	_amanhecer()
	_guardar(true)


## Litros da volta, no apetite do veículo em uso.
func diesel_volta() -> float:
	return Carreira.numero("economia", "diesel_volta") * float(Config.ficha("consumo"))


## Na bomba. `no_galao`: enche os galões de socorro em vez do tanque.
func abastecer(litros: float, onde: String, no_galao := false) -> void:
	var tr := _caminhao.transmissao
	var cabem := minf(litros, tr.tanque() - tr.combustivel)
	if no_galao:
		cabem = Carreira.por_no_galao(litros)
	else:
		tr.combustivel += cabem
		if Carreira.atual != "":
			Carreira.diesel_posto += cabem
	Carreira.pagar(Carreira.preco_diesel(cabem, onde))
	_guardar(false)


func custo_conserto() -> int:
	return ceili(_caminhao.avaria * 100.0 * Carreira.numero("apoio", "mao_de_obra") * float(Config.ficha("preco_melhoria")))


## Oficina: conserta tudo no veículo em uso.
func consertar_na_oficina() -> void:
	Carreira.pagar(custo_conserto())
	_caminhao.avaria = 0.0
	_guardar(false)


func comprar_pecas(n: int) -> void:
	Carreira.pagar(Carreira.por_pecas(n) * int(Carreira.valor("apoio", "preco_peca")))
	_guardar(false)


## Transform livre em volta de um lugar do mapa: não nasce em cima de outro veículo nem de parede.
func _no_lugar(id: String, menos: Caminhao = null) -> Transform3D:
	var l: Dictionary = lugares[id]
	var base := Basis(Vector3.UP, deg_to_rad(l["rumo"]))
	for passo: Vector2 in [Vector2.ZERO, Vector2(0, 9), Vector2(0, -9), Vector2(5, 0), Vector2(-5, 0), Vector2(5, 9), Vector2(-5, 9), Vector2(5, -9), Vector2(-5, -9), Vector2(0, 18)]:
		var p := Vector3(l["x"], 0.0, l["z"]) + base * Vector3(passo.x, 0.0, passo.y)
		p.y = _terreno.altura(p.x, p.z)
		var livre := comboio.perto(p, ESPACO, menos).is_empty() and _terreno.normal(p.x, p.z).y > 0.985
		if livre and (passo == Vector2.ZERO or _sem_parede(p, base)):
			return comboio.no_chao(p.x, p.z, l["rumo"])
	return comboio.no_chao(l["x"], l["z"], l["rumo"])


func _sem_parede(p: Vector3, base: Basis) -> bool:
	var consulta := PhysicsShapeQueryParameters3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(3.2, 2.4, 8.5)
	consulta.shape = caixa
	consulta.transform = Transform3D(base, p + Vector3.UP * 1.8)
	consulta.collision_mask = Terreno.CAMADA_OBSTACULO
	return get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty()


func _por_no_lugar(id: String) -> void:
	_caminhao.reposicionar(_no_lugar(id, _caminhao))
	(_firmes[Carreira.veiculo] as Array).clear()
	_entregar_volante.call(_caminhao)


func _amanhecer() -> void:
	_mudar_hora.call(0)
	_clima.fixar(0)


func _abrir_obras() -> void:
	_construcoes.mostrar_obras(Carreira.obras)
	estradas.fechar(_terreno.dados["obras"], Carreira.obras)


func _marcar_destino() -> void:
	_espera_rota = 0.0
	if _baliza == null:
		return
	_baliza.visible = Carreira.levando != ""
	if Carreira.levando != "":
		# A vaga fica alinhada com a chegada da estrada.
		var d := destino()
		var pontos := tracar(Carreira.atual, Carreira.rota)
		var antes := pontos[maxi(0, pontos.size() - 4)]
		_baliza.montar(_terreno, d.x, d.y, atan2(antes.x - d.x, antes.y - d.y))


# ------------------------------------------------------------------ resgate

func resgatar(tipo: String) -> void:
	Carreira.pagar_resgate(custo_resgate(tipo))
	match tipo:
		"desvirar":
			_caminhao.desvirar()
		"mecanico":
			_caminhao.avaria = minf(_caminhao.avaria, 0.3)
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
				_por_no_lugar("cooperativa")
			else:
				_caminhao.reposicionar(t)
				_caminhao.desvirar()
				_entregar_volante.call(_caminhao)
		"cooperativa":
			_caminhao.carroceria.recolher()
			_por_no_lugar("cooperativa")
	_guardar(false)


func custo_resgate(tipo: String) -> int:
	if tipo == "galao":
		return int(Carreira.valor("resgate", "galao_taxa")) + Carreira.preco_diesel(Carreira.numero("resgate", "galao_litros"))
	return int(Carreira.valor("resgate", tipo))


## Devolve Transform3D ou null.
func _ultimo_firme() -> Variant:
	var aqui := _aqui()
	var longe := Carreira.numero("resgate", "distancia_min")
	var lista: Array = _firmes[Carreira.veiculo]
	for i in range(lista.size() - 1, -1, -1):
		if Vector2(lista[i].origin.x, lista[i].origin.z).distance_to(aqui) > longe:
			return lista[i]
	return null


# ------------------------------------------------------------------ telas

func abrir_resgate() -> void:
	_abrir(TelaResgate.new(self))


func abrir_mapa() -> void:
	_abrir(TelaMapa.new(self))


## O mesmo mapa, com o foco na lista de veículos.
func abrir_frota() -> void:
	_abrir(TelaMapa.new(self, true))


func _abrir(tela: TelaPapel) -> void:
	add_child(tela)
	tela.abrir()


## Chamado da tela de apoio, ao lado do socorrido.
func receber_socorro() -> void:
	if socorro_pronto():
		zona = Zona.RECEBER
		_receber()


func _receber() -> void:
	if zona == Zona.DESTINO and _caminhao.carroceria.a_bordo() == 0:
		return
	var conta := {}
	await com_cortina("Descarregando" if zona == Zona.DESTINO else "Aperto de mão", func() -> void: conta.merge(entregar()))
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
	for id: String in comboio.frota:
		var estado := Comboio.guardar(comboio.frota[id])
		estado["firmes"] = (_firmes[id] as Array).slice(-FIRMES_GUARDADOS).map(Carroceria.em_numeros)
		Carreira.frota[id]["estado"] = estado
	Carreira.mundo = {"hora": _clima.hora, "tempo": _clima.tempo, "molhado": _terreno.molhado, "carcacas": exploracao.carcacas(),
		"socorro": Comboio.guardar(socorrido()) if socorrido() != null else {}, "marca": Carreira.mundo.get("marca", [])}
	if not Carreira.salvar() and _hud != null:
		_hud.avisar("Não consegui salvar o jogo")
	if com_chao and not _terreno.sulcos.gravar(Carreira.arquivo + ".chao"):
		push_warning("Os sulcos não foram guardados")


func _restaurar(m: Dictionary) -> void:
	_mudar_hora.call(int(m["hora"]))
	_clima.fixar(int(m["tempo"]))
	_terreno.molhado = float(m["molhado"])
	_terreno.sulcos.ler(Carreira.arquivo + ".chao")
	# A hora acende o farol de noite; quem manda é o que ficou guardado.
	_caminhao.farol = Carreira.frota[Carreira.veiculo]["estado"].get("farol", false)
	if Carreira.atual != "" and Carreira.e_socorro(Carreira.atual):
		_por_atolado(m.get("socorro", {}))
